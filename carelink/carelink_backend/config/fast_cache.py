"""Server-side caches that remove database round trips from the hot paths.

The database (Supabase) is far away, so every query costs a network round
trip. Two things are requested on almost every screen and change rarely:

1. Catalogues (doctors, medicines, categories, lab tests): cached as ready
   JSON. Any save or delete of a catalogue row bumps a version number, so the
   next request rebuilds the cache; nothing stale is ever served after an
   admin edit on this server.
2. Login token checks: a validated session is remembered for a short time
   (CARELINK_AUTH_CACHE_SECONDS, default 30 s). Logout, password change,
   profile switch and session expiry delete the session row, which removes
   it from the cache straight away.

With several server processes, set CARELINK_REDIS_URL so they share one
cache (otherwise each process keeps its own copy).
"""
import os

from django.core.cache import cache
from django.db.models.signals import post_delete, post_save
from django.dispatch import receiver

CATALOGUE_MODELS = {
    'doctors.Doctor', 'doctors.DoctorSlot',
    'medicines.Category', 'medicines.Medicine',
    'labs.LabTest', 'labs.DiagnosticCenter', 'labs.LabOffering', 'labs.LabWeeklySlot',
}
CATALOGUE_SECONDS = int(os.getenv('CARELINK_CATALOGUE_CACHE_SECONDS', '120'))
AUTH_SECONDS = int(os.getenv('CARELINK_AUTH_CACHE_SECONDS', '30'))
_VERSION_KEY = 'catalogue:version'


def catalogue_version():
    version = cache.get(_VERSION_KEY)
    if version is None:
        version = 1
        cache.add(_VERSION_KEY, version, None)
    return version


def bump_catalogue():
    try:
        cache.incr(_VERSION_KEY)
    except ValueError:
        cache.set(_VERSION_KEY, 2, None)


def cached_catalogue(request, build):
    """Return build() from the cache, keyed by host + path + query string.

    The host is part of the key because image links are absolute URLs.
    """
    query = '&'.join(sorted(request.META.get('QUERY_STRING', '').split('&')))
    key = f'catalogue:{catalogue_version()}:{request.scheme}://{request.get_host()}{request.path}?{query}'
    data = cache.get(key)
    if data is None:
        data = build()
        cache.set(key, data, CATALOGUE_SECONDS)
    return data


@receiver(post_save)
@receiver(post_delete)
def _catalogue_changed(sender, **kwargs):
    if sender._meta.label in CATALOGUE_MODELS:
        bump_catalogue()


# --- login token cache -----------------------------------------------------

def auth_key(token_digest):
    return f'auth:{token_digest}'


def cached_session(token_digest):
    return cache.get(auth_key(token_digest)) if AUTH_SECONDS > 0 else None


def remember_session(session):
    if AUTH_SECONDS > 0:
        cache.set(auth_key(session.token_digest), session, AUTH_SECONDS)


def forget_session(token_digest):
    cache.delete(auth_key(token_digest))


@receiver(post_delete, sender='patients.AccountSession')
def _session_deleted(sender, instance, **kwargs):
    forget_session(instance.token_digest)


@receiver(post_save, sender='patients.AccountSession')
def _session_saved(sender, instance, **kwargs):
    forget_session(instance.token_digest)


@receiver(post_save, sender='patients.FamilyMember')
@receiver(post_delete, sender='patients.FamilyMember')
def _family_changed(sender, instance, **kwargs):
    # Family links decide whether a profile session is valid: drop the
    # cached sessions of everyone involved.
    from patients.models import AccountSession
    users = [u for u in (instance.owner_id, instance.patient_id) if u]
    for digest_value in AccountSession.objects.filter(user_id__in=users).values_list('token_digest', flat=True):
        forget_session(digest_value)
    for digest_value in AccountSession.objects.filter(parent_session__user_id__in=users).values_list(
            'token_digest', flat=True):
        forget_session(digest_value)


def _user_saved(sender, instance, **kwargs):
    # Password, active flag or staff role changed: re-check that user's sessions.
    from patients.models import AccountSession
    for digest_value in AccountSession.objects.filter(user_id=instance.pk).values_list('token_digest', flat=True):
        forget_session(digest_value)
    for digest_value in AccountSession.objects.filter(parent_session__user_id=instance.pk).values_list(
            'token_digest', flat=True):
        forget_session(digest_value)


def _connect_user_signal():
    from django.contrib.auth import get_user_model
    post_save.connect(_user_saved, sender=get_user_model(), dispatch_uid='carelink-user-saved')


_connect_user_signal()


def _plain(data):
    """Serializer output -> plain JSON types (exactly what the client receives)."""
    import json
    from rest_framework.renderers import JSONRenderer
    return json.loads(JSONRenderer().render(data))


class CachedCatalogueMixin:
    """For DRF generic list/detail views of public catalogue data."""

    def list(self, request, *args, **kwargs):
        from rest_framework.response import Response
        return Response(cached_catalogue(request, lambda: _plain(super(CachedCatalogueMixin, self).list(
            request, *args, **kwargs).data)))

    def retrieve(self, request, *args, **kwargs):
        from rest_framework.response import Response
        return Response(cached_catalogue(request, lambda: _plain(super(CachedCatalogueMixin, self).retrieve(
            request, *args, **kwargs).data)))


# --- per-patient notification events ----------------------------------------
# The bell icon asks for these on every screen; they only change when one of
# the patient's bookings, orders or portal replies changes.
EVENT_MODELS = {'doctors.Appointment', 'labs.LabBooking', 'labs.LabReport',
                'medicines.MedicineOrder', 'portal.RequestUpdate'}


def _events_key(patient_id):
    return f'events:{patient_id}'


def cached_events(patient_id, build):
    key = _events_key(patient_id)
    data = cache.get(key)
    if data is None:
        data = build()
        cache.set(key, data, CATALOGUE_SECONDS)
    return data


@receiver(post_save)
@receiver(post_delete)
def _events_changed(sender, instance, **kwargs):
    if sender._meta.label not in EVENT_MODELS:
        return
    patient_id = getattr(instance, 'patient_id', None)
    if patient_id is None and sender._meta.label == 'labs.LabReport':
        from labs.models import LabBooking
        patient_id = LabBooking.objects.filter(pk=instance.booking_id).values_list('patient_id', flat=True).first()
    if patient_id:
        cache.delete(_events_key(patient_id))

"""Helpers shared by the admin API, notifications and patient history views."""
from .models import RequestUpdate


def update_data(update):
    return {
        'id': update.pk, 'status': update.status, 'message': update.message,
        'meeting_link': update.meeting_link or None,
        'by': (update.created_by.get_full_name().strip() or update.created_by.get_username())
        if update.created_by_id else 'CareLink team',
        'created_at': update.created_at.isoformat(),
    }


def updates_for(kind, reference, limit=10):
    rows = RequestUpdate.objects.filter(kind=kind, reference=reference).select_related('created_by')[:limit]
    return [update_data(u) for u in rows]


def latest_reply(kind, reference):
    """Newest admin message (and meeting link) for a patient-facing card."""
    rows = RequestUpdate.objects.filter(kind=kind, reference=reference).order_by('-created_at', '-pk')
    message = rows.exclude(message='').values_list('message', flat=True).first()
    link = rows.exclude(meeting_link='').values_list('meeting_link', flat=True).first()
    return {'admin_message': message or None, 'meeting_link': link or None}


def record(*, patient, kind, reference, status='', message='', meeting_link='', admin=None):
    if not (status or message or meeting_link):
        return None
    return RequestUpdate.objects.create(
        patient=patient, kind=kind, reference=reference, status=status or '',
        message=(message or '').strip()[:1000], meeting_link=(meeting_link or '').strip()[:500],
        created_by=admin if admin is not None and admin.is_authenticated else None,
    )

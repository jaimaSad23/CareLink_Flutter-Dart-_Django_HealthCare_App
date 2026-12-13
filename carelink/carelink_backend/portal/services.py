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


def latest_replies(kind, references):
    """latest_reply() for many requests in ONE query: {reference: {'admin_message', 'meeting_link'}}."""
    references = [r for r in references if r is not None]
    result = {r: {'admin_message': None, 'meeting_link': None} for r in references}
    if not references:
        return result
    rows = (RequestUpdate.objects.filter(kind=kind, reference__in=references)
            .exclude(message='', meeting_link='')
            .order_by('-created_at', '-pk').values_list('reference', 'message', 'meeting_link'))
    for reference, message, link in rows:
        entry = result.get(reference)
        if entry is None:
            continue
        if message and entry['admin_message'] is None:
            entry['admin_message'] = message
        if link and entry['meeting_link'] is None:
            entry['meeting_link'] = link
    return result


def record(*, patient, kind, reference, status='', message='', meeting_link='', admin=None):
    if not (status or message or meeting_link):
        return None
    return RequestUpdate.objects.create(
        patient=patient, kind=kind, reference=reference, status=status or '',
        message=(message or '').strip()[:1000], meeting_link=(meeting_link or '').strip()[:500],
        created_by=admin if admin is not None and admin.is_authenticated else None,
    )

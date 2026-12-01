"""Recurring Bangladesh-time schedules and concrete booking occurrences."""
from datetime import datetime, timedelta, timezone as tz

from django.utils import timezone
from django.utils.dateparse import parse_datetime

from .models import LabSlot, LabWeeklySlot

DHAKA = tz(timedelta(hours=6))
ACTIVE = ('pending', 'confirmed', 'processing', 'completed')


def next_occurrence(day_of_week, start_time, now=None):
    local = (now if now is not None else timezone.now()).astimezone(DHAKA)
    day = local.date() + timedelta(days=(day_of_week - local.isoweekday()) % 7)
    result = datetime.combine(day, start_time, tzinfo=DHAKA)
    if result <= local:
        result += timedelta(days=7)
    return result


def weekly_for_occurrence(slot):
    local = slot.starts_at.astimezone(DHAKA)
    return LabWeeklySlot.objects.filter(offering_id=slot.offering_id,
        day_of_week=local.isoweekday(), start_time=local.time(), active=True).first()


def effective_capacity(slot, weekly):
    # Existing dated rows can carry a lower, date-specific capacity.
    return min(slot.capacity, weekly.capacity)


class ScheduleConflict(Exception):
    pass


def resolve_weekly_slot(weekly_id, expected_start):
    """Inside an atomic transaction: validate the selected date and lock/create its occurrence."""
    if type(weekly_id) is not int or weekly_id <= 0 or not isinstance(expected_start, str):
        raise ScheduleConflict('Select a valid weekday and time.')
    try:
        expected = parse_datetime(expected_start)
    except (ValueError, OverflowError):
        expected = None
    weekly = LabWeeklySlot.objects.select_for_update().filter(pk=weekly_id, active=True).first()
    if weekly is None:
        raise ScheduleConflict('This weekly time is no longer available. Select another time.')
    starts_at = next_occurrence(weekly.day_of_week, weekly.start_time)
    if expected is None or timezone.is_naive(expected) or expected != starts_at:
        raise ScheduleConflict('The appointment date has changed. Refresh and select a time again.')
    slot, _ = LabSlot.objects.select_for_update().get_or_create(
        offering_id=weekly.offering_id, starts_at=starts_at,
        defaults={'capacity': weekly.capacity, 'active': True},
    )
    return slot

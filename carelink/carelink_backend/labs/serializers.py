from .models import LabBooking
from .scheduling import DHAKA, ACTIVE


def center_data(c):
    return {'id':c.pk,'name':c.name,'address':c.address,'is_sample':c.is_sample}


def test_data(t):
    return {'id':t.pk,'name':t.name,'category':t.category,'sample_type':t.sample_type,
            'description':t.description,'preparation':t.preparation,'report_hours':t.report_hours,
            'min_fee':str(t.min_fee) if t.min_fee is not None else None}


def offering_data(o):
    return {'id':o.pk,'center':center_data(o.center),'fee':str(o.fee),
            'home_collection':o.home_collection,'home_fee':str(o.home_fee)}


def slot_data(weekly, starts_at):
    return {'weekly_slot_id':weekly.pk, 'day_of_week':weekly.day_of_week,
            'start_time':weekly.start_time.isoformat(), 'starts_at':starts_at.isoformat()}


def booking_data(b, payment=None):
    o = b.slot.offering
    result = {'id':b.pk,'test_name':o.test.name,'center_name':o.center.name,
              'starts_at':b.slot.starts_at.astimezone(DHAKA).isoformat(),
              'collection_method':b.collection_method,'address':b.address,'fee':str(b.fee),
              'status':b.status,'status_label':b.get_status_display(),
              'has_report':b.status==LabBooking.Status.COMPLETED and bool(getattr(b,'_report_count',0)),
              'is_sample':o.center.is_sample,
              'day_of_week':b.slot.starts_at.astimezone(DHAKA).isoweekday()}
    reply = getattr(b, 'portal_reply', None)
    if reply is None:
        from portal.services import latest_reply
        reply = latest_reply('lab', b.pk)
    result.update(reply)
    if payment is not None:
        from payments.services import payment_receipt
        result.update(payment_receipt(payment))
    return result

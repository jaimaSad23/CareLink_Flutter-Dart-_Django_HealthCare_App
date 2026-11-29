from django.contrib.auth import get_user_model
from django.test import override_settings
from rest_framework.test import APITestCase
from .models import Medicine

@override_settings(DEBUG=True)
class FixedPatientTests(APITestCase):
    def setUp(self):
        user = get_user_model()
        self.patient = user.objects.create_user(pk=1, username="demo")
        self.other = user.objects.create_user(pk=2, username="other")
        Medicine.objects.create(patient=self.other, name="Other record", dosage_amount="as directed")

    def test_only_fixed_patient_and_no_token_required(self):
        res = self.client.get("/api/medication/medicines/")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["count"], 0)

    def test_other_patient_not_accessible(self):
        medicine = Medicine.objects.get(patient=self.other)
        res = self.client.delete(f"/api/medication/medicines/{medicine.pk}/")
        self.assertEqual(res.status_code, 404)
        self.assertTrue(Medicine.objects.filter(pk=medicine.pk).exists())

    @override_settings(DEBUG=False)
    def test_disabled_outside_debug(self):
        self.assertEqual(self.client.get("/api/medication/medicines/").status_code, 403)


from .services.gemini_service import ExtractedMedicineAI, clean_medicine
from django.test import SimpleTestCase

class ExtractionSafetyTests(SimpleTestCase):
    def test_missing_and_unclear_doses_stay_unknown(self):
        extracted = ExtractedMedicineAI(name="Demo", strength=None, form=None,
            dosage_amount="1 tablet", frequency_text=None, times_of_day=["morning"],
            food_instruction=None, duration_text=None, duration_days=None,
            instructions=None, unclear_fields=["dosage_amount", "times_of_day"])
        cleaned = clean_medicine(extracted)
        self.assertIsNone(cleaned["dosage_amount"])
        self.assertEqual(cleaned["times_of_day"], [])
        extracted.dosage_amount = None
        self.assertIsNone(clean_medicine(extracted)["dosage_amount"])

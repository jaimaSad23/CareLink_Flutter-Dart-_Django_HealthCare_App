from django.contrib.auth import get_user_model
from django.test import TestCase
from rest_framework.test import APIClient
from patients.authentication import issue_session
from patients.models import FamilyMember, PatientHealthProfile

class FamilySessionsTests(TestCase):
    def setUp(self):
        User = get_user_model()
        self.owner = User.objects.create_user(username='owner', password='Owner!123456', first_name='Owner')
        self.other = User.objects.create_user(username='other', password='Other!123456')
        self.member = FamilyMember.objects.create(owner=self.owner, full_name='Family Member', relationship='Child', height_cm=140, weight_kg=40)
        self.owner_token = issue_session(self.owner)['token']
        self.client = self.api(self.owner_token)
        self.path = f'/api/patient/profile/family/{self.member.pk}/switch/'

    def api(self, token):
        client = APIClient()
        client.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')
        return client

    def child(self):
        response = self.client.post(self.path, {}, format='json')
        self.assertEqual(response.status_code, 200, response.content)
        self.member.refresh_from_db()
        return self.api(response.data['token'])

    def test_other_owner_cannot_switch(self):
        response = self.api(issue_session(self.other)['token']).post(self.path, {}, format='json')
        self.assertEqual(response.status_code, 404)

    def test_profile_identity_and_parent_restrictions(self):
        child = self.child()
        self.assertFalse(self.member.patient.has_usable_password())
        self.assertEqual(child.get('/api/patient/me/').data['id'], self.member.patient_id)
        self.assertEqual(self.client.get('/api/patient/me/').data['id'], self.owner.pk)
        # The Family Care Hub loads in profile mode too, listing the owner's family.
        listing = child.get('/api/patient/profile/family/')
        self.assertEqual(listing.status_code, 200)
        self.assertEqual([r['id'] for r in listing.data['results']], [self.member.pk])
        self.assertTrue(listing.data['results'][0]['active'])
        self.assertFalse(self.client.get('/api/patient/profile/family/').data['results'][0]['active'])
        self.assertEqual(child.post('/api/patient/profile/password/', {}, format='json').status_code, 403)
        # Profile mode: a family profile may switch straight to another family profile.
        self.assertEqual(child.post(self.path, {}, format='json').status_code, 200)

    def test_owner_logout_revokes_dependent(self):
        child = self.child()
        self.assertEqual(self.client.post('/api/auth/logout/', {}, format='json').status_code, 204)
        self.assertEqual(child.get('/api/patient/me/').status_code, 401)

    def test_return_revokes_child_only(self):
        child = self.child()
        self.assertEqual(child.post('/api/patient/profile/family/return/', {}, format='json').status_code, 204)
        self.assertEqual(child.get('/api/patient/me/').status_code, 401)
        self.assertEqual(self.client.get('/api/patient/me/').status_code, 200)

    def test_profile_edits_are_isolated_and_synced(self):
        child = self.child()
        response = child.patch('/api/patient/me/', {'height_cm': '142'}, format='json')
        self.assertEqual(response.status_code, 200, response.content)
        self.member.refresh_from_db()
        self.assertEqual(float(self.member.height_cm), 142.0)
        self.assertFalse(PatientHealthProfile.objects.filter(patient=self.owner).exists())
        response = self.client.patch(f'/api/patient/profile/family/{self.member.pk}/', {'weight_kg': '42'}, format='json')
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(float(PatientHealthProfile.objects.get(patient=self.member.patient).weight_kg), 42.0)

    def test_reopen_does_not_create_new_identity(self):
        child = self.child()
        patient_id = self.member.patient_id
        child2 = self.child()
        self.member.refresh_from_db()
        self.assertEqual(self.member.patient_id, patient_id)
        self.assertEqual(child.get('/api/patient/me/').status_code, 401)
        self.assertEqual(child2.get('/api/patient/me/').status_code, 200)

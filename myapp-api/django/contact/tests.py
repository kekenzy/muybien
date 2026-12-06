from django.test import TestCase
from rest_framework.test import APIClient

from .models import ContactMessage

URL = '/v1/api/contact'
VALID = {
    'name': '山田 太郎',
    'email': 'taro@example.com',
    'subject': 'ご相談',
    'message': 'よろしくお願いします。',
}


class ContactPrivacyAgreementTests(TestCase):
    # 同意ありで受け付けるケースは lab.tests.ContactFormTests で確認している
    def setUp(self):
        self.client = APIClient()

    def test_rejects_without_agreement_field(self):
        response = self.client.post(URL, VALID, format='json')

        self.assertEqual(response.status_code, 400)
        self.assertIn('agree_privacy', response.data)
        self.assertEqual(ContactMessage.objects.count(), 0)

    def test_rejects_when_not_agreed(self):
        response = self.client.post(URL, {**VALID, 'agree_privacy': False}, format='json')

        self.assertEqual(response.status_code, 400)
        self.assertIn('agree_privacy', response.data)
        self.assertEqual(ContactMessage.objects.count(), 0)


class WorkIntakeClosedTests(TestCase):
    """WORK_INTAKE_ENABLED=false（本番の既定）では、お問い合わせ・顧客ポータルの API を出さない。"""

    def _reload_urls(self):
        import importlib

        from django.urls import clear_url_caches

        import core.urls

        importlib.reload(core.urls)
        clear_url_caches()

    def setUp(self):
        from django.test import override_settings

        self.override = override_settings(WORK_INTAKE_ENABLED=False)
        self.override.enable()
        self._reload_urls()
        self.client = APIClient()

    def tearDown(self):
        self.override.disable()
        self._reload_urls()

    def test_contact_is_not_found(self):
        res = self.client.post(URL, {**VALID, 'agree_privacy': True}, format='json')
        self.assertEqual(res.status_code, 404)
        self.assertEqual(ContactMessage.objects.count(), 0)

    def test_portal_is_not_found(self):
        self.assertEqual(self.client.get('/v1/api/portal/availability').status_code, 404)

    def test_lab_and_content_stay_open(self):
        self.assertEqual(self.client.get('/v1/api/site-content').status_code, 200)
        self.assertNotEqual(self.client.post('/v1/api/auth/login', {}, format='json').status_code, 404)

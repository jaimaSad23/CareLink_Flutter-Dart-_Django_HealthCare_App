import shutil
import tempfile
from pathlib import Path

from django.conf import settings
from django.test import TestCase, override_settings

SOURCE = Path(settings.MEDIA_ROOT) / 'medicine'


class MedicineImageTests(TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        shutil.copytree(SOURCE, Path(self.tmp) / 'medicine')
        self.override = override_settings(MEDIA_ROOT=self.tmp)
        self.override.enable()

    def tearDown(self):
        self.override.disable()
        shutil.rmtree(self.tmp)

    def test_all_photos_live_in_one_backend_folder(self):
        self.assertGreaterEqual(len([p for p in SOURCE.iterdir() if p.is_file()]), 30)

    def test_original_and_resized_photo(self):
        original = self.client.get('/media/medicine/napa-extend-665-mg.webp')
        self.assertEqual(original.status_code, 200)
        full = b''.join(original.streaming_content)
        small = self.client.get('/media/medicine/napa-extend-665-mg.webp?w=300')
        self.assertEqual(small.status_code, 200)
        self.assertEqual(small['Content-Type'], 'image/webp')
        body = b''.join(small.streaming_content)
        self.assertLess(len(body), len(full))
        from PIL import Image
        import io
        self.assertEqual(Image.open(io.BytesIO(body)).width, 320)
        again = self.client.get('/media/medicine/napa-extend-665-mg.webp?w=300',
                                HTTP_IF_NONE_MATCH=small['ETag'])
        self.assertEqual(again.status_code, 304)

    def test_rejects_paths_outside_folder(self):
        self.assertEqual(self.client.get('/media/medicine/..%2Fsettings.py').status_code, 404)
        self.assertEqual(self.client.get('/media/medicine/missing.webp').status_code, 404)

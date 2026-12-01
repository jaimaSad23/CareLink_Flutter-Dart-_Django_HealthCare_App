"""Isolated SQLite settings: never loads .env or contacts Supabase."""
SECRET_KEY = 'medicine-cart-isolated-tests'
DEBUG = True
ALLOWED_HOSTS = ['testserver', 'localhost']
ROOT_URLCONF = 'medicines.cart_test_urls'
INSTALLED_APPS = [
    'django.contrib.auth', 'django.contrib.contenttypes', 'rest_framework',
    'medicines', 'payments',
]
DATABASES = {'default': {'ENGINE': 'django.db.backends.sqlite3', 'NAME': ':memory:'}}
USE_TZ = True
DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'
MEDIA_URL = '/media/'

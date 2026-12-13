"""
WSGI config for config project.

It exposes the WSGI callable as a module-level variable named ``application``.

For more information on this file, see
https://docs.djangoproject.com/en/6.1/howto/deployment/wsgi/
"""

import os

from django.core.wsgi import get_wsgi_application

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')

application = get_wsgi_application()

# Load every URL route and view module now, so the first patient request after
# a (re)start is not slowed down by imports.
from django.urls import get_resolver  # noqa: E402

get_resolver().url_patterns

from whitenoise import WhiteNoise
from django.conf import settings

application = WhiteNoise(application)

application.add_files(
    str(settings.MEDIA_ROOT / 'medicine'),
    prefix='media/medicine/'
)
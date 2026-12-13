from django.apps import AppConfig


class PatientsConfig(AppConfig):
    default_auto_field = 'django.db.models.BigAutoField'
    name = 'patients'

    def ready(self):
        # Registers the cache-invalidation signals (catalogue + login tokens).
        from config import fast_cache  # noqa: F401

import logging
import time

logger = logging.getLogger("carelink.health")

from django.db import connection
from django.http import JsonResponse
from django.views.decorators.http import require_GET


@require_GET
def health(request):
    """GET /api/health/ — for uptime monitors and to check database latency."""
    started = time.perf_counter()
    try:
        with connection.cursor() as cursor:
            cursor.execute('SELECT 1')
            cursor.fetchone()
        database = 'ok'
        status = 200
    except Exception as exc:
        # Do not expose DSNs, credentials or database exception text in public health.
        logger.warning("Database health check failed (%s)", type(exc).__name__)
        database = 'unavailable'
        status = 503
    latency = round((time.perf_counter() - started) * 1000, 1)
    response = JsonResponse({'status': 'ok' if status == 200 else 'degraded', 'database': database,
                             'database_latency_ms': latency}, status=status)
    response['Cache-Control'] = 'no-store'
    return response

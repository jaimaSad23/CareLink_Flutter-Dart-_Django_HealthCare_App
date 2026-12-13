"""Project middleware."""
from django.middleware.gzip import GZipMiddleware


class ApiGZipMiddleware(GZipMiddleware):
    """Gzip JSON responses (doctor, medicine and lab lists shrink 5-10x on mobile data).

    Login/session responses and admin pages are left uncompressed: they carry
    secrets, and compressing secrets next to user input enables BREACH-style attacks.
    """

    SKIP = ('/api/auth/', '/portal/', '/admin/', '/api/admin/')

    def process_response(self, request, response):
        if request.path.startswith(self.SKIP):
            return response
        return super().process_response(request, response)


import logging
import time

from django.db import connection

logger = logging.getLogger('carelink.requests')


class RequestTimingMiddleware:
    """Adds a Server-Timing header (total time, database time, query count) to
    every response and logs slow requests, so slowness can be traced to the
    database, the network or the code. Visible in browser dev tools."""

    SLOW_MS = 800

    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        stats = {'count': 0, 'seconds': 0.0}

        def timed(execute, sql, params, many, context):
            started = time.perf_counter()
            try:
                return execute(sql, params, many, context)
            finally:
                stats['count'] += 1
                stats['seconds'] += time.perf_counter() - started

        started = time.perf_counter()
        with connection.execute_wrapper(timed):
            response = self.get_response(request)
        total_ms = (time.perf_counter() - started) * 1000
        db_ms = stats['seconds'] * 1000
        response['Server-Timing'] = (
            f'app;dur={total_ms:.0f}, db;dur={db_ms:.0f};desc="{stats["count"]} queries"')
        if total_ms > self.SLOW_MS:
            logger.warning('Slow request %s %s: %.0f ms (database %.0f ms, %d queries)',
                           request.method, request.path, total_ms, db_ms, stats['count'])
        return response

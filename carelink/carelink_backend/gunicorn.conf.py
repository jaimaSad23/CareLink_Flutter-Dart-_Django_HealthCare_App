"""Production server settings: `gunicorn -c gunicorn.conf.py config.wsgi`."""
import multiprocessing
import os

bind = os.getenv('CARELINK_BIND', '0.0.0.0:8000')
# I/O-bound app (database + AI calls): a few processes with threads each.
workers = int(os.getenv('CARELINK_WORKERS', min(multiprocessing.cpu_count() * 2 + 1, 9)))
threads = int(os.getenv('CARELINK_THREADS', 4))
worker_class = 'gthread'
# AI prescription analysis can take up to ~90 s.
timeout = 120
graceful_timeout = 30
keepalive = 5  # reuse the phone's connection between requests
max_requests = 2000
max_requests_jitter = 200
preload_app = True  # import Django once, start workers faster
accesslog = '-'
errorlog = '-'
loglevel = os.getenv('CARELINK_LOG_LEVEL', 'info').lower()

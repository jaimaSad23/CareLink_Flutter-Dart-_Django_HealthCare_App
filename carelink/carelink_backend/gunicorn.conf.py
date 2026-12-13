"""Production server settings (Render, Railway, a VPS...).

Start command:  gunicorn -c gunicorn.conf.py config.wsgi
(gunicorn also reads this file automatically when started in this folder.)

Defaults are sized for a small instance (512 MB RAM) and a Supabase pooler
that allows ~15 connections. Each process opens at most CARELINK_DB_POOL_MAX
database connections, so workers x pool max must stay below that limit.
"""
import os

# Render (and most hosts) tell the app which port to listen on in $PORT.
bind = os.getenv('CARELINK_BIND') or f"0.0.0.0:{os.getenv('PORT', '8000')}"

# A fixed, small number of processes. Never derive this from the CPU count:
# hosts report the CPUs of the whole machine, which starts too many
# processes for the instance's memory and the database's connection limit.
workers = int(os.getenv('CARELINK_WORKERS') or os.getenv('WEB_CONCURRENCY') or 2)
threads = int(os.getenv('CARELINK_THREADS', 4))
worker_class = 'gthread'

# AI prescription analysis can take up to ~90 s.
timeout = 120
graceful_timeout = 30
keepalive = 5  # reuse the phone's connection between requests
max_requests = 2000
max_requests_jitter = 200

# Each worker imports Django itself, so no database connection or pool is
# ever shared between processes.
preload_app = False

accesslog = '-'
errorlog = '-'
loglevel = os.getenv('CARELINK_LOG_LEVEL', 'info').lower()

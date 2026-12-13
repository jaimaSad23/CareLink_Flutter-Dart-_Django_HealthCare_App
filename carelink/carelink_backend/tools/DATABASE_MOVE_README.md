# Move CareLink PostgreSQL safely

The uploaded archive did not include a live database dump. It contains source, catalogue fixtures, medicine photos and the Bangladesh medicine reference CSV. Existing patient data cannot be reconstructed from those files. This tool copies the application's `public` PostgreSQL schema, including Django migrations, primary keys, existing accounts, family records, bookings, prescriptions, reports stored in the database, payments, and catalogue records, if those tables exist in that schema. It does not copy Supabase-managed schemas, object storage or external media. Do not use it for unrelated data in a shared public schema without reviewing the table list first.

## Choose the destination

- Local development: install PostgreSQL and create a **new empty** database on your backend computer (e.g. `carelink_local`). PostgreSQL is kept as the engine because booking/checkout relies on row-level locks; SQLite is not an equivalent replacement for concurrent healthcare booking.
- Shared APK / production: use a persistent PostgreSQL database in the same Oregon region as the Django service, then set Render `DATABASE_URL` to its internal connection string. Free Render web-service files are ephemeral. Do not store a live SQLite database inside a free Render deployment. Free Render Postgres also has a limited lifetime; check current plan terms.

## Copy procedure (Windows PowerShell)

1. Install PostgreSQL client tools (`psql`, `pg_dump`, `pg_restore`) of a version compatible with the source server (same major version or newer for pg_dump). Make sure the target database is empty and has required extensions if any. Pause patient/admin writes and background workers during final copy and cutover. Keep access to Supabase and its backups.
2. In the backend directory, set temporary environment variables by typing the URLs at prompts. Use the Supabase direct connection or session-mode pooler, **not transaction-mode pooler**. For a Render target, use its external URL from your Windows PC for the transfer. The values are not printed by the script, but native database tools receive them as process arguments; run only on a trusted computer. Never paste them in ChatGPT, commit them, or include the dump in the APK.

```powershell
$env:CARELINK_SOURCE_DATABASE_URL = Read-Host 'Supabase direct/session database URL'
$env:CARELINK_TARGET_DATABASE_URL = Read-Host 'NEW empty target PostgreSQL URL'
.\tools\Copy-CareLinkDatabase.ps1
```

If policy blocks the local script, review it and execute it using an approved PowerShell policy for your session. Any failure means **do not cut over**. Some Supabase-specific public schema objects may require manual migration; the script intentionally stops rather than dropping or skipping arbitrary objects. The dump can contain private medical and login data. Keep it outside shared folders and restrict access; it is ignored by the backend Git ignore file.

3. Test the target locally **before** changing `.env` or production settings:

```powershell
.\.venv\Scripts\Activate.ps1
$env:DATABASE_URL = $env:CARELINK_TARGET_DATABASE_URL
python manage.py check
python manage.py showmigrations
python manage.py migrate --plan
```

After reviewing the plan, apply pending migrations to the target and test with authorized accounts. Compare source/target records, verify reports and payment status, and check login, family switch, medication/cart and doctor/lab bookings. The row-count check is useful but not a complete data-integrity audit. For local PostgreSQL, SSL is disabled by default for loopback only; for other trusted private connections set `CARELINK_DB_SSL_REQUIRE=false` only when the provider requires it. Keep TLS enabled for internet connections. Set `CARELINK_DB_CONN_MAX_AGE=0` if your connection pooler requires short-lived connections.

4. When verified, switch the backend `.env` or Render `DATABASE_URL` to the new database. On Render use the same-region internal URL. Do not run the app with writes enabled against both copies; otherwise records can diverge. Do not delete Supabase until you have a verified backup and a tested recovery procedure. If you must roll back after accepting writes on the target, reconcile new records first.

5. Remove temporary environment variables from your terminal after finishing:

```powershell
Remove-Item Env:CARELINK_SOURCE_DATABASE_URL, Env:CARELINK_TARGET_DATABASE_URL, Env:DATABASE_URL -ErrorAction SilentlyContinue
```

The update itself does not migrate data or require switching database hosts. The existing `DATABASE_URL` is preserved. The backend continues to use live stock, appointments and records from its configured database. Faster fetching is expected from connection reuse and same-region hosting; actual latency/TPS must be measured on the deployed service.

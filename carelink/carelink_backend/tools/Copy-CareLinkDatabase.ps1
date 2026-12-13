# Copy the CareLink public PostgreSQL schema to a new, empty database.
# No source writes, no DROP, no automatic application cutover.
$ErrorActionPreference = 'Stop'
foreach ($exe in @('pg_dump', 'pg_restore', 'psql')) {
    if (-not (Get-Command $exe -ErrorAction SilentlyContinue)) { throw "Install PostgreSQL command-line tools and add $exe to PATH." }
}
$source = $env:CARELINK_SOURCE_DATABASE_URL
$target = $env:CARELINK_TARGET_DATABASE_URL
if (-not $source -or -not $target) { throw 'Set CARELINK_SOURCE_DATABASE_URL and CARELINK_TARGET_DATABASE_URL in this terminal only.' }
if ($source -eq $target) { throw 'Source and target must be different databases.' }
# Also compare connection targets when URLs differ only by credentials/options.
$su = [Uri]$source; $tu = [Uri]$target
if ($su.Host -eq $tu.Host -and $su.Port -eq $tu.Port -and $su.AbsolutePath -eq $tu.AbsolutePath) { throw 'Source and target refer to the same database.' }
$check = "SELECT count(*) FROM pg_class c JOIN pg_namespace n ON c.relnamespace=n.oid WHERE n.nspname='public' AND c.relkind IN ('r','p','v','m','f','S');"
$empty = & psql --no-password --dbname=$target -X -A -t -v ON_ERROR_STOP=1 -c $check
if ($LASTEXITCODE -ne 0 -or (($empty -join '').Trim() -ne '0')) { throw 'Target public schema is not empty or cannot be reached. Use a fresh database, not the current application database.' }
$backend = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $backend 'private_backups'
New-Item -ItemType Directory -Path $dir -Force | Out-Null
$tag = Get-Date -Format 'yyyyMMdd-HHmmss'
$dump = Join-Path $dir "carelink-$tag.dump"
$list = Join-Path $dir "carelink-$tag.list"
Write-Host 'Backing up the public schema; the source is read-only.'
& pg_dump --no-password --dbname=$source --format=custom --schema=public --no-owner --no-privileges --file=$dump
if ($LASTEXITCODE -ne 0) { throw 'Backup failed. Do not change DATABASE_URL.' }
$entries = & pg_restore --list $dump
if ($LASTEXITCODE -ne 0) { throw 'Cannot read backup.' }
# A fresh PostgreSQL database already has a public schema.
$entries | Where-Object { $_ -notmatch '^\s*\d+;\s+\d+\s+\d+\s+SCHEMA\s+-\s+public\s' } | Set-Content -Encoding ascii $list
Write-Host 'Restoring to the empty target in one transaction.'
& pg_restore --no-password --dbname=$target --no-owner --no-privileges --exit-on-error --single-transaction --use-list=$list $dump
if ($LASTEXITCODE -ne 0) { throw 'Restore failed. The application still uses its previous database.' }
# Compare the table list and exact row counts (source writes must be paused).
$countSql = @'
SELECT format('SELECT %L || chr(9) || count(*)::text FROM %I.%I;',tablename,schemaname,tablename)
FROM pg_tables WHERE schemaname='public' ORDER BY tablename
\gexec
'@
# psql reads SQL from stdin, not from interpolated connection secrets.
$sourceCounts = $countSql | & psql --no-password --dbname=$source -X -q -A -t -v ON_ERROR_STOP=1
if ($LASTEXITCODE -ne 0) { throw 'Could not verify source counts.' }
$targetCounts = $countSql | & psql --no-password --dbname=$target -X -q -A -t -v ON_ERROR_STOP=1
if ($LASTEXITCODE -ne 0) { throw 'Could not verify target counts.' }
if (Compare-Object @($sourceCounts) @($targetCounts)) { throw 'Source and target table counts differ. Do not switch the app yet.' }
Write-Host 'Public schema restored and table row counts match. Verify migrations, login, data and bookings on the target before switching production.'
Write-Host 'Keep the backup private. No connection settings have been changed automatically.'

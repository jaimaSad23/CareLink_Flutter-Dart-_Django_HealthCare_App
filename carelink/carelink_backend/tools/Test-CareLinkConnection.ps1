param([string]$BaseUrl = "http://127.0.0.1:8000")
$BaseUrl = $BaseUrl.TrimEnd('/')
$paths = @('/api/health/', '/api/categories/', '/api/medicines/', '/api/doctors/')
foreach ($path in $paths) {
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $response = Invoke-WebRequest -Uri "$BaseUrl$path" -UseBasicParsing -TimeoutSec 20 -ErrorAction Stop
        Write-Host ("{0} HTTP {1} ({2} ms)" -f $path, $response.StatusCode, $watch.ElapsedMilliseconds)
        if ($path -eq '/api/health/') { Write-Host $response.Content }
        if ($response.Headers['Server-Timing']) { Write-Host $response.Headers['Server-Timing'] }
    } catch {
        $status = $_.Exception.Response
        if ($status) { Write-Host ("{0} HTTP {1} ({2} ms)" -f $path, [int]$status.StatusCode, $watch.ElapsedMilliseconds) -ForegroundColor Yellow }
        else { Write-Host ("{0} connection failed or timed out ({1} ms)" -f $path, $watch.ElapsedMilliseconds) -ForegroundColor Red }
    }
}
Write-Host 'For USB Android: adb devices; adb reverse tcp:8000 tcp:8000; adb reverse --list'

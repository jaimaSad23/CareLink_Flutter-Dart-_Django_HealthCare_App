# Run from the extracted CareLink root. Only modifies Android notification settings.
# Existing application ID, Gradle plugins, Kotlin flags and app metadata are preserved.
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot 'carelink_patient\android'
$gradle = Join-Path $root 'app\build.gradle.kts'
$manifest = Join-Path $root 'app\src\main\AndroidManifest.xml'
if (!(Test-Path $gradle) -or !(Test-Path $manifest)) { throw 'Android project not found. Extract this ZIP into your existing carelink folder.' }
$g = Get-Content -Raw $gradle
$m = Get-Content -Raw $manifest
if ($g -match 'isCoreLibraryDesugaringEnabled\s*=\s*false') {
    $g = $g -replace 'isCoreLibraryDesugaringEnabled\s*=\s*false','isCoreLibraryDesugaringEnabled = true'
} elseif ($g -notmatch 'isCoreLibraryDesugaringEnabled\s*=\s*true') {
    if ($g -notmatch 'compileOptions\s*\{') { throw 'compileOptions not found; follow manual README instructions.' }
    $g = ([regex]'compileOptions\s*\{').Replace($g, "compileOptions {`r`n        isCoreLibraryDesugaringEnabled = true", 1)
}
if ($g -notmatch 'coreLibraryDesugaring\s*\(') {
    if ($g -match '(?m)^\s*dependencies\s*\{') {
        $g = ([regex]'(?m)^\s*dependencies\s*\{').Replace($g, "`r`ndependencies {`r`n    coreLibraryDesugaring(`"com.android.tools:desugar_jdk_libs:2.1.4`")",1)
    } else { $g += "`r`ndependencies {`r`n    coreLibraryDesugaring(`"com.android.tools:desugar_jdk_libs:2.1.4`")`r`n}`r`n" }
}
if ($m -notmatch '<application\b' -or $m -notmatch '</application>') { throw 'Unexpected Android manifest; follow manual README instructions.' }
$permissions = ''
foreach ($permission in @('POST_NOTIFICATIONS','RECEIVE_BOOT_COMPLETED')) {
    if ($m -notmatch ('android\.permission\.' + $permission)) { $permissions += "    <uses-permission android:name=`"android.permission.$permission`" />`r`n" }
}
if ($permissions) { $m = ([regex]'(?m)^\s*<application\b').Replace($m, "`r`n$permissions    <application",1) }
$receivers = ''
if ($m -notmatch 'com\.dexterous\.flutterlocalnotifications\.ScheduledNotificationReceiver') {
    $receivers += '        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />' + "`r`n"
}
if ($m -notmatch 'com\.dexterous\.flutterlocalnotifications\.ScheduledNotificationBootReceiver') {
    $bootReceiver = @'
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
'@
    $receivers += $bootReceiver + "`r`n"
}
if ($receivers) { $m = $m.Replace('</application>', "$receivers    </application>") }
# Validate XML before writing either file.
[xml]$xml = $m
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
Copy-Item $gradle "$gradle.$stamp.bak"
Copy-Item $manifest "$manifest.$stamp.bak"
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($gradle, $g, $utf8)
[System.IO.File]::WriteAllText($manifest, $m, $utf8)
Write-Host 'Medication Android notification setup complete. Original files backed up.' -ForegroundColor Green

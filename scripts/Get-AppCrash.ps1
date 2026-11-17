param([string]$Str_DeviceID = '')

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$str_Root = Split-Path $PSScriptRoot -Parent
$str_SDKProperty = Get-Content (Join-Path $str_Root 'android/local.properties') |
    Where-Object { $_.StartsWith('sdk.dir=') } | Select-Object -First 1
if (!$str_SDKProperty) { throw 'Android SDK path is missing from android/local.properties.' }
$str_SDK = $str_SDKProperty.Substring(8).Replace('\\', '\').Replace('\:', ':')
$str_ADB = Join-Path $str_SDK 'platform-tools/adb.exe'

function GetADBOutput([string[]]$Arr_Arguments) {
    $arr_Output = @(& $str_ADB @Arr_Arguments)
    if ($LASTEXITCODE -ne 0) { throw "ADB failed: $($Arr_Arguments -join ' ')" }
    return $arr_Output
}

$arr_Devices = @(GetADBOutput @('devices'))
$arr_Ready = @($arr_Devices | Where-Object { $_ -match '^\S+\s+device$' } |
    ForEach-Object { ($_ -split '\s+')[0] })
if (!$Str_DeviceID) {
    if ($arr_Ready.Count -ne 1) { throw 'Connect one authorized Android device, or pass -Str_DeviceID.' }
    $Str_DeviceID = $arr_Ready[0]
}
if ($Str_DeviceID -notin $arr_Ready) { throw 'The selected Android device is not authorized or connected.' }

$str_Output = Join-Path $str_Root ('build/crash-diagnostics/' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
New-Item -ItemType Directory -Path $str_Output | Out-Null
foreach ($str_Package in @('com.application.ddakgeuntwae', 'com.application.ddakgeuntwae.securitytest')) {
    $arr_Package = @(GetADBOutput @('-s', $Str_DeviceID, 'shell', 'dumpsys', 'package', $str_Package))
    $arr_Package | Select-String -Pattern 'versionCode=|versionName=|firstInstallTime=|lastUpdateTime=|installerPackageName=|initiatingPackageName=|codePath=|splitNames=|Unable to find|not found' |
        ForEach-Object { $_.Line } |
        Set-Content -LiteralPath (Join-Path $str_Output "$str_Package.txt") -Encoding UTF8
    GetADBOutput @('-s', $Str_DeviceID, 'shell', 'dumpsys', 'activity', 'exit-info', $str_Package) |
        Set-Content -LiteralPath (Join-Path $str_Output "$str_Package-exits.txt") -Encoding UTF8
}
# Preserve the existing crash buffer; do not clear logs or restart the app.
GetADBOutput @('-s', $Str_DeviceID, 'logcat', '-b', 'crash', '-d', '-v', 'threadtime') |
    Set-Content -LiteralPath (Join-Path $str_Output 'native-crash.log') -Encoding UTF8
GetADBOutput @('-s', $Str_DeviceID, 'logcat', '-d', '-t', '2000', '-v', 'threadtime', '-s',
    'AndroidRuntime:E', 'DEBUG:F', 'libc:F', 'flutter:I', 'ActivityManager:I', 'Camera:E') |
    Set-Content -LiteralPath (Join-Path $str_Output 'recent-runtime.log') -Encoding UTF8
Write-Host "Saved crash diagnostics: $str_Output"

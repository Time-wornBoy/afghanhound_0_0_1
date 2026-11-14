param([string]$Str_DeviceID = '')

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function InvokeChecked([string]$Str_Executable, [string[]]$Arr_Arguments) {
    & $Str_Executable @Arr_Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Command failed ($LASTEXITCODE): $Str_Executable $($Arr_Arguments -join ' ')"
    }
}

function GetProperty([string]$Str_Name, [string[]]$Arr_Lines) {
    $str_Prefix = $Str_Name + '='
    $str_Line = $Arr_Lines | Where-Object { $_.StartsWith($str_Prefix) } | Select-Object -First 1
    if (!$str_Line) { throw "Missing Android local property: $Str_Name" }
    return $str_Line.Substring($str_Prefix.Length).Replace('\\', '\').Replace('\:', ':')
}

function ValidateReleaseConstructors([string]$Str_MappingPath) {
    $str_Mapping = [IO.File]::ReadAllText($Str_MappingPath)
    # These classes are constructed through reflection or JNI in our dependencies.
    $dic_Required = [ordered]@{
        'androidx.work.impl.WorkDatabase_Impl' = ''
        'androidx.work.ArrayCreatingInputMerger' = ''
        'androidx.work.OverwritingInputMerger' = ''
        'com.google.mlkit.common.internal.CommonComponentRegistrar' = ''
        'com.google.mlkit.vision.common.internal.VisionCommonRegistrar' = ''
        'com.google.mlkit.vision.face.internal.FaceRegistrar' = ''
        'ai.onnxruntime.NodeInfo' = 'java.lang.String,ai.onnxruntime.ValueInfo'
        'ai.onnxruntime.TensorInfo' = 'long[],java.lang.String[],int'
        'ai.onnxruntime.OnnxTensor' = 'long,long,ai.onnxruntime.TensorInfo'
    }
    $arr_Missing = @(
        foreach ($str_Class in $dic_Required.Keys) {
            $str_Escaped = [regex]::Escape($str_Class)
            $obj_Block = [regex]::Match($str_Mapping,
                "(?m)^$str_Escaped -> ${str_Escaped}:\r?\n(?<Body>(?:[ \t#][^\r\n]*(?:\r?\n|$))*)")
            $str_Arguments = [regex]::Escape($dic_Required[$str_Class])
            # Do not accept an inlined superclass constructor as the class's own.
            $str_Constructor = "(?m)^\s+(?:\d+:\d+:)?void <init>\($str_Arguments\)(?::\d+(?::\d+)?)? -> <init>\s*$"
            if (!$obj_Block.Success -or $obj_Block.Groups['Body'].Value -notmatch $str_Constructor) {
                $str_Class
            }
        }
    )
    if ($arr_Missing.Count -gt 0) {
        throw "R8 removed or renamed required constructors: $($arr_Missing -join ', '). Installation blocked."
    }
    Write-Host "R8 constructor checks passed ($($dic_Required.Count) classes)."
}

$str_Root = Split-Path $PSScriptRoot -Parent
Push-Location $str_Root
try {
    $arr_Properties = Get-Content 'android/local.properties'
    $str_Flutter = Join-Path (GetProperty 'flutter.sdk' $arr_Properties) 'bin/flutter.bat'
    $str_SDK = GetProperty 'sdk.dir' $arr_Properties
    $str_ADB = Join-Path $str_SDK 'platform-tools/adb.exe'
    $obj_BuildTools = Get-ChildItem (Join-Path $str_SDK 'build-tools') -Directory |
        Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' } |
        Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
    if (!$obj_BuildTools) { throw 'Android build-tools are missing.' }
    $str_AAPT = Join-Path $obj_BuildTools.FullName 'aapt.exe'
    $arr_Devices = @(InvokeChecked $str_ADB @('devices'))
    $arr_Ready = @($arr_Devices | Where-Object { $_ -match '^\S+\s+device$' } |
        ForEach-Object { ($_ -split '\s+')[0] })
    if (!$Str_DeviceID) {
        if ($arr_Ready.Count -ne 1) { throw 'Connect one unlocked Android device, or pass -Str_DeviceID.' }
        $Str_DeviceID = $arr_Ready[0]
    }
    if ($Str_DeviceID -notin $arr_Ready) { throw 'The selected Android device is not authorized or connected.' }
    $str_ABI = (InvokeChecked $str_ADB @('-s', $Str_DeviceID, 'shell', 'getprop', 'ro.product.cpu.abi') | Out-String).Trim()
    $str_Target = switch ($str_ABI) {
        'arm64-v8a' { 'android-arm64' }
        'armeabi-v7a' { 'android-arm' }
        'x86_64' { 'android-x64' }
        default { throw "Unsupported device ABI: $str_ABI" }
    }

    Write-Host '[1/3] Running existing unit and widget tests...'
    InvokeChecked $str_Flutter @('test', '--no-pub')

    $str_RunID = [guid]::NewGuid().ToString('N')
    $str_Output = Join-Path $str_Root "build/release-validation/$str_RunID"
    New-Item -ItemType Directory -Path $str_Output | Out-Null
    $str_APK = Join-Path $str_Root 'build/app/outputs/flutter-apk/app-release.apk'
    if (Test-Path $str_APK) {
        Copy-Item -LiteralPath $str_APK -Destination (Join-Path $str_Output 'previous-release.apk')
    }

    Write-Host '[2/3] Building an isolated release test APK with R8 enabled...'
    InvokeChecked $str_Flutter @(
        'build', 'apk', '--release', '--no-pub', "--target-platform=$str_Target",
        '--target=integration_test/release_validation_test.dart',
        '--android-project-arg=securityTest=true', "--dart-define=RELEASE_VALIDATION_RUN_ID=$str_RunID"
    )
    $str_TestAPK = Join-Path $str_Output 'release-validation.apk'
    Copy-Item -LiteralPath $str_APK -Destination $str_TestAPK
    $str_Package = 'com.application.ddakgeuntwae.securitytest'
    $str_Badging = InvokeChecked $str_AAPT @('dump', 'badging', $str_TestAPK) | Out-String
    if ($str_Badging -notmatch "(?m)^package: name='$([regex]::Escape($str_Package))'") {
        throw 'The test APK is not isolated. Installation has been blocked.'
    }
    ValidateReleaseConstructors (Join-Path $str_Root 'build/app/outputs/mapping/release/mapping.txt')

    Write-Host '[3/3] Testing three models, encrypted storage and camera restart...'
    # adb install never uninstalls the attendance app on a signature mismatch.
    InvokeChecked $str_ADB @('-s', $Str_DeviceID, 'install', '-r', $str_TestAPK)
    InvokeChecked $str_ADB @('-s', $Str_DeviceID, 'shell', 'pm', 'grant', $str_Package, 'android.permission.CAMERA')
    InvokeChecked $str_ADB @('-s', $Str_DeviceID, 'shell', 'am', 'force-stop', $str_Package)
    $str_Launch = InvokeChecked $str_ADB @('-s', $Str_DeviceID, 'shell', 'am', 'start', '-W', '-n',
        "$str_Package/com.example.afghanhound_0_0_1.MainActivity") | Out-String
    if ($str_Launch -match 'Error:|Exception') { throw $str_Launch }
    $str_PID = (InvokeChecked $str_ADB @('-s', $Str_DeviceID, 'shell', 'pidof', $str_Package) | Out-String).Trim()
    if ($str_PID -notmatch '^\d+$') { throw 'The test app did not start.' }
    $str_Result = "RELEASE_VALIDATION:${str_RunID}:"
    $dt_Deadline = (Get-Date).AddMinutes(3)
    do {
        $str_Log = InvokeChecked $str_ADB @('-s', $Str_DeviceID, 'logcat', '-d', "--pid=$str_PID") | Out-String
        Set-Content -LiteralPath (Join-Path $str_Output 'device.log') -Value $str_Log -Encoding UTF8
        if ($str_Log.Contains($str_Result + 'FAIL')) { throw "Device tests failed. Log: $str_Output/device.log" }
        if ($str_Log.Contains($str_Result + 'PASS')) {
            Write-Host "PASS: Release validation completed. Log: $str_Output/device.log"
            Write-Host 'Next: verify attendance in the main app. Then build the AAB with --target=lib/main.dart.'
            return
        }
        if ($str_Log -match 'FATAL EXCEPTION|Fatal signal') { throw "Native crash. Log: $str_Output/device.log" }
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $dt_Deadline)
    throw "No test result received within three minutes. Log: $str_Output/device.log"
} finally {
    Pop-Location
}

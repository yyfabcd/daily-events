# Forward arguments to the workspace-local SDK without changing system PATH.
$flutterSdk = Join-Path $PSScriptRoot '.tools\flutter\bin\flutter.bat'
if (-not (Test-Path -LiteralPath $flutterSdk)) {
    throw 'Flutter SDK missing: see docs/开发进度.md'
}
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$androidSdk = Join-Path $PSScriptRoot '.tools\android-sdk'
if (Test-Path -LiteralPath $androidSdk) {
    $env:ANDROID_HOME = $androidSdk
    $env:ANDROID_SDK_ROOT = $androidSdk
}
# Prefer the existing JDK for this terminal process only.
if (-not $env:JAVA_HOME -and (Test-Path -LiteralPath 'D:\Development\Java\Jdk-25')) {
    $env:JAVA_HOME = 'D:\Development\Java\Jdk-25'
}
$env:GRADLE_USER_HOME = Join-Path $PSScriptRoot '.tools\gradle'
Push-Location (Join-Path $PSScriptRoot 'daily_events')
try {
    & $flutterSdk @args
    $flutterExitCode = $LASTEXITCODE
} finally {
    Pop-Location
}
exit $flutterExitCode

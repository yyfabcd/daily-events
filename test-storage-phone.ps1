param([Parameter(Mandatory = $true)][string]$DeviceId)
$ErrorActionPreference = 'Stop'
$flutterScript = Join-Path $PSScriptRoot 'flutter.ps1'
foreach ($phase in @('write', 'verify')) {
    & $flutterScript test integration_test/persistence_test.dart -d $DeviceId "--dart-define=PERSISTENCE_PHASE=$phase" --no-uninstall
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
# This is a separate app ID; production data is never part of test cleanup.
& $flutterScript test integration_test/deletion_test.dart -d $DeviceId --dart-define=PERSISTENCE_PHASE=delete --no-uninstall
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$testAdb = Join-Path $PSScriptRoot '.tools\android-sdk\platform-tools\adb.exe'
& $testAdb -s $DeviceId uninstall dev.local.daily_events.storage_test
exit $LASTEXITCODE

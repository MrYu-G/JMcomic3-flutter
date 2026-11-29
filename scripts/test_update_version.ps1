$ErrorActionPreference = 'Stop'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('jm-version-' + [guid]::NewGuid())
try {
  New-Item -ItemType Directory -Path "$fixture/scripts", "$fixture/ci", "$fixture/lib/assets", "$fixture/android" | Out-Null
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'update_version.ps1') -Destination "$fixture/scripts/update_version.ps1"
  [IO.File]::WriteAllText("$fixture/pubspec.yaml", "name: fixture`nversion: 1.2.3+4`n")
  [IO.File]::WriteAllText("$fixture/ci/version.code.txt", "v1.2.3+4`n")
  [IO.File]::WriteAllText("$fixture/ci/version.info.txt", @'
v1.2.3+4
Keep historical v1.0.0+1 compatibility notes.
Jmcomic3-arm64-v8a-v1.2.3+4.apk
Jmcomic3-armeabi-v7a-v1.2.3+4.apk
Jmcomic3-universal-v1.2.3+4.apk
Jmcomic3-windows-x64-v1.2.3+4.zip
'@)
  [IO.File]::WriteAllText("$fixture/android/local.properties", "sdk.dir=fixture-sdk`nflutter.versionName=1.2.3`nflutter.versionCode=4`n")
  & "$fixture/scripts/update_version.ps1" -Version '1.2.4+5'
  $notes = [IO.File]::ReadAllText("$fixture/ci/version.info.txt")
  if ([regex]::Matches($notes, 'v1\.2\.4\+5').Count -ne 5) { throw 'Release draft package versions were not synchronized' }
  if (!$notes.Contains('historical v1.0.0+1')) { throw 'Historical text changed' }
  if (![IO.File]::ReadAllText("$fixture/android/local.properties").Contains('sdk.dir=fixture-sdk')) { throw 'SDK configuration changed' }
  foreach ($path in @('lib/assets/version.txt', 'ci/version.code.txt')) {
    if ([IO.File]::ReadAllText((Join-Path $fixture $path)).Trim() -ne 'v1.2.4+5') { throw "Version mismatch: $path" }
  }
  Write-Host 'Version draft synchronization passed.'
} finally {
  $resolvedFixture = [IO.Path]::GetFullPath($fixture)
  $temporaryRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
  if (!$resolvedFixture.StartsWith($temporaryRoot, [StringComparison]::OrdinalIgnoreCase) -or
      !([IO.Path]::GetFileName($resolvedFixture).StartsWith('jm-version-'))) { throw 'Unexpected fixture cleanup path' }
  if (Test-Path -LiteralPath $resolvedFixture) { Remove-Item -LiteralPath $resolvedFixture -Recurse -Force }
}

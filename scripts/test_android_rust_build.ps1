$ErrorActionPreference = 'Stop'

# Exercise the real native-only wrapper and ELF sync against synthetic outputs.
# The fixture environment never loads SDKs, signing configuration or user stores.
$repoRoot = Split-Path -Parent $PSScriptRoot
$fixture = Join-Path $repoRoot ('build/checks/android-rust-build/' + [guid]::NewGuid().ToString('N'))
$fixtureScripts = Join-Path $fixture 'app/scripts'
$crate = Join-Path $fixture 'crate'
$launch = Join-Path $fixture 'launch'
$staging = Join-Path $launch 'relative staging'
New-Item -ItemType Directory -Force -Path $fixtureScripts, $crate, $launch | Out-Null
foreach ($name in @('build_android_rust.ps1', 'android_rust_build.ps1', 'sync_android_jnilibs.ps1', 'build_common.ps1')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $fixtureScripts
}
@'
param([string]$Target, [string]$RustBackendDir)
if ($Target -ne 'Android') { throw 'Expected Android environment.' }
$env:RUST_BACKEND_RUST_DIR = $RustBackendDir
$env:RUST_ANDROID_JNILIBS_SOURCE = Join-Path $PWD 'relative staging'
'@ | Set-Content -LiteralPath (Join-Path $fixtureScripts 'enter_build_env.ps1') -Encoding UTF8

$mockState = @{
    Calls = [Collections.Generic.List[object]]::new()
    FailedAbi = ''
    InvalidAbi = ''
    BuildSerial = 0
}
function cargo {
    $mockState.Calls.Add(@($args))
    if (($args[0..1] -join ' ') -ne 'ndk -t' -or $args[3] -ne '-o' -or
        ($args[5..8] -join ' ') -ne 'build --release --locked --lib') {
        throw "Unexpected cargo arguments: $args"
    }
    if ($PWD.Path -ne $crate) { throw 'Compilation did not enter the selected crate.' }
    $abiName = $args[2]
    $output = $args[4]
    if (-not [IO.Path]::IsPathRooted($output) -or $output -ne $staging) {
        throw "Staging was not resolved before changing directory: $output"
    }
    if ($abiName -eq $mockState.FailedAbi) {
        $global:LASTEXITCODE = 17
        return
    }
    $metadata = @{
        'arm64-v8a' = @(2, 183)
        'armeabi-v7a' = @(1, 40)
        'x86_64' = @(2, 62)
    }[$abiName]
    $header = [byte[]]@(0x7f, 0x45, 0x4c, 0x46, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    $header[4] = $metadata[0]
    $header[5] = 1
    $header[7] = ++$mockState.BuildSerial
    $header[18] = $metadata[1]
    if ($abiName -eq $mockState.InvalidAbi) { $header[18] = 0 }
    $outputAbi = Join-Path $output $abiName
    New-Item -ItemType Directory -Force -Path $outputAbi | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $outputAbi 'librust_lib_jasmine.so'), $header)
    $global:LASTEXITCODE = 0
}

$abis = @('arm64-v8a', 'armeabi-v7a', 'x86_64')
$destination = Join-Path $fixture 'app/android/app/src/main/jniLibs'
function Get-DestinationHashes {
    return @($abis | ForEach-Object {
        (Get-FileHash -LiteralPath (Join-Path $destination "$_/librust.so")).Hash
    }) -join ','
}
function Assert-FailedWithoutSync([string]$ExpectedMessage) {
    $before = Get-DestinationHashes
    $mockState.Calls.Clear()
    $failure = $null
    try {
        & (Join-Path $fixtureScripts 'build_android_rust.ps1') -RustBackendDir $crate -Abi $abis
    } catch { $failure = $_.Exception.Message }
    if (-not $failure -or $failure -notlike $ExpectedMessage) {
        throw "Unexpected failure: $failure (expected $ExpectedMessage)"
    }
    if ((Get-DestinationHashes) -ne $before) { throw 'A failed build/validation partially changed JNI inputs.' }
    if ($PWD.Path -ne $launch) { throw 'The caller directory was not restored after failure.' }
}

$savedCrate = $env:RUST_BACKEND_RUST_DIR
$savedStaging = $env:RUST_ANDROID_JNILIBS_SOURCE
$savedPartial = $env:RUST_ALLOW_PARTIAL_JNILIB_CHANGE
$savedExitCode = $global:LASTEXITCODE
Push-Location -LiteralPath $launch
try {
    $env:RUST_ALLOW_PARTIAL_JNILIB_CHANGE = 'true'
    . (Join-Path $fixtureScripts 'android_rust_build.ps1')
    Invoke-Jm3AndroidRustBuild -CrateDirectory $crate -OutputDirectory 'relative staging' -Abi @('x86_64')
    if ($PWD.Path -ne $launch) { throw 'Relative staging changed the caller directory.' }
    $mockState.Calls.Clear()
    & (Join-Path $fixtureScripts 'build_android_rust.ps1') -RustBackendDir $crate -Abi $abis
    if ($mockState.Calls.Count -ne 3) { throw 'Expected one compilation for each ABI.' }
    if ($PWD.Path -ne $launch) { throw 'The caller directory was not restored after success.' }
    foreach ($abiName in $abis) {
        $sourceHash = (Get-FileHash -LiteralPath (Join-Path $staging "$abiName/librust_lib_jasmine.so")).Hash
        $destHash = (Get-FileHash -LiteralPath (Join-Path $destination "$abiName/librust.so")).Hash
        if ($sourceHash -ne $destHash) { throw "Incorrect staged output for $abiName" }
    }
    $mockState.FailedAbi = 'armeabi-v7a'
    Assert-FailedWithoutSync '*Rust Android build failed: armeabi-v7a (17)*'
    if ($mockState.Calls.Count -ne 2) { throw 'Compilation continued after an ABI failed.' }
    $mockState.FailedAbi = ''
    $mockState.InvalidAbi = 'armeabi-v7a'
    Assert-FailedWithoutSync '*ABI mismatch*'
    if ($mockState.Calls.Count -ne 3) { throw 'Expected all builds before ELF validation.' }
    Write-Host 'Android Rust build checks passed: ABI outputs, locked flags, paths with spaces, directory restoration, build failure and invalid ELF isolation.'
} finally {
    Pop-Location
    $env:RUST_BACKEND_RUST_DIR = $savedCrate
    $env:RUST_ANDROID_JNILIBS_SOURCE = $savedStaging
    $env:RUST_ALLOW_PARTIAL_JNILIB_CHANGE = $savedPartial
    $global:LASTEXITCODE = $savedExitCode
}

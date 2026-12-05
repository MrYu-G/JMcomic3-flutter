[CmdletBinding()]
param(
    [ValidateSet('arm64-v8a', 'armeabi-v7a', 'x86_64')]
    [string[]]$Abi = @('arm64-v8a', 'armeabi-v7a'),
    [string]$RustBackendDir = ''
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'enter_build_env.ps1') -Target Android -RustBackendDir $RustBackendDir
. (Join-Path $PSScriptRoot 'android_rust_build.ps1')
Invoke-Jm3AndroidRustBuild -CrateDirectory $env:RUST_BACKEND_RUST_DIR `
    -OutputDirectory $env:RUST_ANDROID_JNILIBS_SOURCE -Abi $Abi
& (Join-Path $PSScriptRoot 'sync_android_jnilibs.ps1') -Source $env:RUST_ANDROID_JNILIBS_SOURCE -Abi $Abi

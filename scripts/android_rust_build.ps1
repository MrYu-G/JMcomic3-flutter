# Compile into staging only. Callers own source-snapshot checks and invoke
# sync_android_jnilibs.ps1 after every requested ABI has built successfully.
function Invoke-Jm3AndroidRustBuild {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$CrateDirectory,
        [Parameter(Mandatory)][string]$OutputDirectory,
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()]
        [ValidateSet('arm64-v8a', 'armeabi-v7a', 'x86_64')][string[]]$Abi
    )

    $crate = (Resolve-Path -LiteralPath $CrateDirectory -ErrorAction Stop).Path
    # Resolve relative paths in the caller's directory, before entering the crate.
    $staging = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
    Push-Location -LiteralPath $crate
    try {
        foreach ($abiName in $Abi) {
            & cargo ndk -t $abiName -o $staging build --release --locked --lib
            if ($LASTEXITCODE -ne 0) {
                throw "Rust Android build failed: $abiName ($LASTEXITCODE)"
            }
        }
    } finally {
        Pop-Location
    }
}

$ErrorActionPreference = 'Stop'
# Extract only the probe so this regression does not inspect/install toolchains.
$source = Join-Path $PSScriptRoot 'verify_build_env.ps1'
$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($source, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count) { throw $parseErrors[0] }
$probe = $ast.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Show-Tool' }, $true)
Invoke-Expression $probe.Extent.Text
$shell = (Get-Process -Id $PID).Path
foreach ($code in @(0, 7)) {
    $values = @(Show-Tool -Name $shell -Arguments @('-NoProfile', '-Command', "Write-Output 'synthetic version'; exit $code"))
    if ($values.Count -ne 1 -or $values[0] -isnot [bool]) { throw 'Tool probe polluted its Boolean result with log output' }
    if ($values[0] -ne ($code -eq 0)) { throw "Incorrect result for exit $code" }
}
$missing = @(Show-Tool -Name 'jmcomic3-synthetic-missing-executable')
if ($missing.Count -ne 1 -or $missing[0] -ne $false) { throw 'Missing tool accepted' }
Write-Host 'Tool probe result regressions passed (success, failure with output, missing command).'

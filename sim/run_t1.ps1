param([string]$IcarusBin)

$ErrorActionPreference = 'Stop'
$savedPath = $env:PATH
$projectRoot = Split-Path -Parent $PSScriptRoot
Push-Location -LiteralPath $projectRoot
try {
    if ($IcarusBin) {
        $toolPath = (Resolve-Path -LiteralPath $IcarusBin).Path
        $env:PATH = $toolPath + [IO.Path]::PathSeparator + $env:PATH
    }
    Get-Command iverilog, vvp -CommandType Application | Out-Null
    New-Item -ItemType Directory -Force build | Out-Null
    foreach ($top in 'tb_alu', 'tb_regfile', 'tb_imm_gen') {
        Write-Output "> iverilog -g2001 -s $top -o build/$top.vvp -f rtl.f sim/$top.v"
        & iverilog -g2001 -s $top -o "build/$top.vvp" -f rtl.f "sim/$top.v"
        if ($LASTEXITCODE -ne 0) { throw "Compilation failed for $top (exit $LASTEXITCODE)" }

        Write-Output "> vvp build/$top.vvp"
        & vvp "build/$top.vvp"
        if ($LASTEXITCODE -ne 0) { throw "Simulation failed for $top (exit $LASTEXITCODE)" }
    }
} finally {
    $env:PATH = $savedPath
    Pop-Location
}

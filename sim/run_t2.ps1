param([string]$IcarusBin)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location -LiteralPath $root
try {
    if ($IcarusBin) {
        $iverilog = Join-Path $IcarusBin 'iverilog.exe'
        $vvp = Join-Path $IcarusBin 'vvp.exe'
    } else {
        $iverilog = (Get-Command iverilog -CommandType Application).Source
        $vvp = (Get-Command vvp -CommandType Application).Source
    }
    New-Item -ItemType Directory -Force build | Out-Null
    foreach ($top in @('tb_cpu_smoke','tb_cpu_instructions','tb_cpu_sort')) {
        $source = "sim/$top.v"
        $output = "build/$top.vvp"
        Write-Output "> iverilog -g2001 -s $top -o $output -f rtl.f $source"
        & $iverilog -g2001 -s $top -o $output -f rtl.f $source
        if ($LASTEXITCODE -ne 0) { throw "Compilation failed: $top" }
        Write-Output "> vvp $output"
        & $vvp $output
        if ($LASTEXITCODE -ne 0) { throw "Simulation failed: $top" }
    }
} finally {
    Pop-Location
}
param([string]$IcarusBin)
$ErrorActionPreference='Stop';$root=Split-Path -Parent $PSScriptRoot;Push-Location $root
try {
 if($IcarusBin){$iverilog=Join-Path $IcarusBin 'iverilog.exe';$vvp=Join-Path $IcarusBin 'vvp.exe'}
 else{$iverilog=(Get-Command iverilog -CommandType Application).Source;$vvp=(Get-Command vvp -CommandType Application).Source}
 New-Item -ItemType Directory -Force build|Out-Null
 & $iverilog -g2001 -Wall -s tb_t3_app -o build/tb_t3_app.vvp -f rtl.f board/imem.v board/dmem_mmio.v board/de2_top.v sim/tb_t3_app.v
 if($LASTEXITCODE-ne 0){throw 'T3 compilation failed'}
 & $vvp build/tb_t3_app.vvp 2>&1 | Tee-Object -FilePath build/t3-test.log
 if($LASTEXITCODE-ne 0){throw 'T3 simulation failed'}
}finally{Pop-Location}

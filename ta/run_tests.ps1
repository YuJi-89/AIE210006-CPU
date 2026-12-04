<#
  AIE210006.02 CPU 项目：公开测试一键运行脚本（Windows）

  把 ta\ 文件夹放在提交包根目录（与 rtl.f 同级），然后双击 ta\run_tests.bat，
  或在 PowerShell 中运行：

    powershell -ExecutionPolicy Bypass -File ta\run_tests.ps1                       运行全部公开测试
    powershell -ExecutionPolicy Bypass -File ta\run_tests.ps1 -Only ta_tb_alu,ta_tb_cpu   只运行指定测试平台
    powershell -ExecutionPolicy Bypass -File ta\run_tests.ps1 -Vcd                  同时生成波形（ta_tb_cpu、ta_tb_bubble）
    powershell -ExecutionPolicy Bypass -File ta\run_tests.ps1 -TimeoutSec 120       单个测试平台的运行时间上限，默认 60 秒
    powershell -ExecutionPolicy Bypass -File ta\run_tests.ps1 -Root 路径            提交包根目录不是 ta\ 的上一级时指定

  编译产物、日志和波形都放在 ta\build\，可随时删除。
  全部测试通过时退出码为 0，否则为 1。
#>
param(
    [string[]]$Only,
    [switch]$Vcd,
    [int]$TimeoutSec = 60,
    [string]$Root
)

$ErrorActionPreference = 'Stop'

# ---------------- 测试平台与测试项 ----------------
$Tests = @(
    @{ Name = 'ta_tb_alu';     Vcd = $false; Items = @('alu_add','alu_sub','alu_and','alu_or','alu_slt','alu_undefined_op','alu_random') },
    @{ Name = 'ta_tb_regfile'; Vcd = $false; Items = @('rf_after_reset','rf_write_read','rf_three_ports','rf_x0','rf_we_low','rf_same_addr','rf_reset') },
    @{ Name = 'ta_tb_imm_gen'; Vcd = $false; Items = @('imm_i','imm_s','imm_b','imm_u','imm_j','imm_other_opcode') },
    @{ Name = 'ta_tb_cpu';     Vcd = $true;  Items = @('instr_addi','instr_add','instr_sub','instr_and','instr_or','instr_slt','instr_lw','instr_sw','instr_beq','instr_bne','instr_jal','instr_lui','ctrl_reset','ctrl_reset_we','ctrl_pause_hold','ctrl_pause_we','ctrl_resume') },
    @{ Name = 'ta_tb_bubble';  Vcd = $true;  Items = @('bubble_example','bubble_reversed','bubble_sorted','bubble_extremes','bubble_duplicates') }
)

# 评分项分组
$Groups = @(
    @{ Title = 'T1 CPU 部件（ALU、寄存器堆、立即数生成器）'; Match = '^(alu_|rf_|imm_)' },
    @{ Title = 'T2 12 条指令';  Match = '^instr_' },
    @{ Title = 'T2 复位与暂停'; Match = '^ctrl_' },
    @{ Title = 'T2 冒泡排序';   Match = '^bubble_' }
)

function Say([string]$Text, [string]$Color) {
    if ($Color) { Write-Host $Text -ForegroundColor $Color } else { Write-Host $Text }
}

# ---------------- 参数 ----------------
$TaDir = $PSScriptRoot
if (-not $Root) { $Root = Split-Path -Parent $TaDir }
if (-not (Test-Path -LiteralPath $Root -PathType Container)) {
    Say "找不到提交包根目录：$Root" Red; exit 2
}
$Root = (Resolve-Path -LiteralPath $Root).Path

# 通过 -File 传入时 "a,b" 是一个字符串，这里统一拆开
$OnlyNames = @()
foreach ($o in @($Only)) { if ($o) { $OnlyNames += ($o -split '[,\s]+' | Where-Object { $_ }) } }
$AllNames = $Tests | ForEach-Object { $_.Name }
foreach ($o in $OnlyNames) {
    if ($AllNames -notcontains $o) {
        Say "没有名为 $o 的测试平台。可选：$($AllNames -join ' ')" Red; exit 2
    }
}
$RunTests = @($Tests | Where-Object { $OnlyNames.Count -eq 0 -or $OnlyNames -contains $_.Name })

if ($TimeoutSec -le 0) { Say '-TimeoutSec 需要一个正整数（秒）' Red; exit 2 }

Set-Location -LiteralPath $Root
[Environment]::CurrentDirectory = $Root

# 测试平台路径尽量用相对于根目录的写法，并统一成正斜杠
$TaRel = (Resolve-Path -LiteralPath $TaDir -Relative) -replace '\\', '/'
if ($TaRel.StartsWith('./')) { $TaRel = $TaRel.Substring(2) }
$BuildRel = "$TaRel/build"
$BuildAbs = Join-Path $TaDir 'build'

Say 'AIE210006.02 CPU 项目 公开测试' White
Say "提交包根目录：$Root"
Say ''

# ---------------- 环境检查 ----------------
$fatal = $false
$Exe = @{}
foreach ($tool in 'iverilog', 'vvp') {
    $cmd = Get-Command $tool -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $Exe[$tool] = $cmd.Source }
    else {
        Say "找不到 $tool。请先安装 Icarus Verilog，安装时勾选加入 PATH，然后重新打开窗口（见 ta\README.md）。" Red
        $fatal = $true
    }
}
if (-not (Test-Path -LiteralPath (Join-Path $Root 'rtl.f') -PathType Leaf)) {
    Say '根目录下没有 rtl.f。请把 ta\ 放在与 rtl.f 同级的位置，或用 -Root 指定提交包根目录。' Red
    $fatal = $true
}
if ($fatal) { exit 2 }

New-Item -ItemType Directory -Force -Path $BuildAbs | Out-Null

# 后台运行命令，超时则结束进程，返回退出码和输出
function Invoke-Tool([string]$ExePath, [string[]]$ArgList, [int]$Limit, [string]$Tag) {
    $argString = ($ArgList | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $out = Join-Path $BuildAbs "$Tag.out.tmp"
    $err = Join-Path $BuildAbs "$Tag.err.tmp"
    $p = Start-Process -FilePath $ExePath -ArgumentList $argString -WorkingDirectory $Root `
                       -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    $null = $p.Handle   # 让 ExitCode 在进程结束后仍可读取
    $timedOut = $false
    if (-not $p.WaitForExit($Limit * 1000)) {
        $timedOut = $true
        try { $p.Kill() } catch { }
        $p.WaitForExit()
    }
    $lines = @()
    foreach ($f in $out, $err) {
        if (Test-Path -LiteralPath $f) {
            $lines += @(Get-Content -LiteralPath $f)
            Remove-Item -LiteralPath $f -Force
        }
    }
    $code = if ($timedOut) { -1 } else { $p.ExitCode }
    return [pscustomobject]@{ ExitCode = $code; TimedOut = $timedOut; Lines = $lines }
}

$ver = Invoke-Tool $Exe['iverilog'] @('-V') 10 'version'
if ($ver.Lines.Count -gt 0) { Say $ver.Lines[0] }
Say ''

# ---------------- rtl.f 预检查（只给警告，不阻止运行） ----------------
$warn = $false
foreach ($line in Get-Content -LiteralPath 'rtl.f') {
    $line = ($line -replace '#.*$', '') -replace '//.*$', ''
    foreach ($f in ($line -split '\s+' | Where-Object { $_ })) {
        if ($f.StartsWith('+') -or $f.StartsWith('-')) { continue }
        $norm = $f -replace '\\', '/'
        if ($norm -match '(^|/)ta/' -or $norm -match '(^|/)ta_[^/]*$') {
            Say "警告：rtl.f 列出了 $f。rtl.f 只应列出本组 RTL，不要包含 ta\ 下的测试平台。" Yellow
            $warn = $true; continue
        }
        if (-not (Test-Path -LiteralPath $f -PathType Leaf)) {
            Say "警告：rtl.f 中的 $f 不存在（路径应相对于提交包根目录）。" Yellow
            $warn = $true
        } elseif (Select-String -LiteralPath $f -Pattern '^\s*module\s+ta_' -Quiet) {
            Say "警告：$f 中有以 ta_ 开头的模块名。ta_ 前缀保留给助教测试平台，请改名。" Yellow
            $warn = $true
        }
    }
}
if ($warn) { Say '' }

# ---------------- 运行 ----------------
$Results = [ordered]@{}
$RunErrors = @()   # 超时或异常退出的测试平台

foreach ($t in $RunTests) {
    $name = $t.Name
    Say "==== $name ====" White
    $log = Join-Path $BuildAbs "$name.log"
    $vvpRel = "$BuildRel/$name.vvp"
    $vvpAbs = Join-Path $BuildAbs "$name.vvp"
    if (Test-Path -LiteralPath $vvpAbs) { Remove-Item -LiteralPath $vvpAbs -Force }

    # 编译
    $c = Invoke-Tool $Exe['iverilog'] @('-g2001', '-s', $name, '-o', $vvpRel, '-f', 'rtl.f', "$TaRel/tb/$name.v") 120 "$name.compile"
    if ($c.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $vvpAbs)) {
        Say "编译失败（iverilog 退出码 $($c.ExitCode)）：" Red
        $c.Lines | Select-Object -First 30 | ForEach-Object { Say "  $_" }
        if ($c.Lines.Count -gt 30) { Say "  ……完整信息见 $BuildRel/$name.log" }
        Set-Content -LiteralPath $log -Value $c.Lines -Encoding UTF8
        foreach ($it in $t.Items) { $Results[$it] = 'NOTRUN' }
        Say ''
        continue
    }

    # 运行
    $args2 = @($vvpRel, "+hex=$TaRel/programs/bubble.hex")
    if ($Vcd -and $t.Vcd) { $args2 += '+vcd' }
    $r = Invoke-Tool $Exe['vvp'] $args2 $TimeoutSec "$name.run"
    Set-Content -LiteralPath $log -Value (@($c.Lines) + @($r.Lines)) -Encoding UTF8

    # 打印测试平台输出（隐去不影响结果的提示行）
    foreach ($l in $r.Lines) {
        if ($l -match '\$finish called' -or $l -match 'Not enough words in the file' -or $l -match '^VCD info:') { continue }
        if     ($l.StartsWith('[PASS]'))  { Say "  $l" Green }
        elseif ($l.StartsWith('[FAIL]'))  { Say "  $l" Red }
        elseif ($l.StartsWith('SUMMARY')) { Say "  $l" DarkGray }
        else                              { Say "  $l" Yellow }
    }
    if ($r.TimedOut) {
        Say "  运行超过 $TimeoutSec 秒被终止。常见原因：组合逻辑环路，或设计在仿真中卡死。" Red
        $RunErrors += "$name（超过 $TimeoutSec 秒被终止）"
    } elseif ($r.ExitCode -ne 0) {
        Say "  vvp 异常退出（退出码 $($r.ExitCode)）。" Red
        $RunErrors += "$name（vvp 退出码 $($r.ExitCode)）"
    }

    foreach ($it in $t.Items) {
        $pat = '^\[(PASS|FAIL)\] ' + [regex]::Escape($it) + '( |$)'
        $hit = $r.Lines | Where-Object { $_ -match $pat } | Select-Object -First 1
        if (-not $hit) { $Results[$it] = 'NOTRUN' }
        elseif ($hit.StartsWith('[PASS]')) { $Results[$it] = 'PASS' }
        else { $Results[$it] = 'FAIL' }
    }

    $vcdFile = Join-Path $Root "$name.vcd"
    if ($Vcd -and $t.Vcd -and (Test-Path -LiteralPath $vcdFile)) {
        Move-Item -LiteralPath $vcdFile -Destination (Join-Path $BuildAbs "$name.vcd") -Force
        Say "  波形：$BuildRel/$name.vcd"
    }
    Say ''
}

# ---------------- 汇总 ----------------
Say '==== 汇总（公开测试） ====' White
foreach ($g in $Groups) {
    $keys = @($Results.Keys | Where-Object { $_ -match $g.Match })
    if ($keys.Count -eq 0) { continue }
    $pass = @($keys | Where-Object { $Results[$_] -eq 'PASS' }).Count
    $color = if ($pass -eq $keys.Count) { 'Green' } else { 'Red' }
    Write-Host ('  {0,3} / {1,-3}' -f $pass, $keys.Count) -ForegroundColor $color -NoNewline
    Write-Host " $($g.Title)"
}

$bad = @($Results.Keys | Where-Object { $Results[$_] -ne 'PASS' })
if ($bad.Count -gt 0) {
    Say ''
    Say '未通过的测试项：'
    foreach ($it in $bad) {
        if ($Results[$it] -eq 'FAIL') { Write-Host '  [FAIL]   ' -ForegroundColor Red -NoNewline }
        else                          { Write-Host '  [未运行] ' -ForegroundColor Yellow -NoNewline }
        Write-Host $it
    }
}

if ($RunErrors.Count -gt 0) {
    Say ''
    Say '运行异常的测试平台（即使上面的测试项都通过，也按未通过处理）：'
    foreach ($e in $RunErrors) {
        Write-Host '  [异常]   ' -ForegroundColor Red -NoNewline
        Write-Host $e
    }
}

Say ''
Say "日志：$BuildRel/<测试平台名>.log"
Say '说明：这里只统计公开测试。正式评分还包含隐藏测试，公开测试全部通过不代表满分。' DarkGray

if ($bad.Count -eq 0 -and $RunErrors.Count -eq 0) { exit 0 } else { exit 1 }

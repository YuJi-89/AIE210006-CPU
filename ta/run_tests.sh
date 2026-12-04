#!/usr/bin/env bash
# AIE210006.02 CPU 项目：公开测试一键运行脚本（macOS / Linux）
#
# 把 ta/ 文件夹放在提交包根目录（与 rtl.f 同级），然后在任意位置运行：
#   bash ta/run_tests.sh                 运行全部公开测试
#   bash ta/run_tests.sh -o ta_tb_alu    只运行指定测试平台（可写多个 -o）
#   bash ta/run_tests.sh --vcd           同时生成波形（ta_tb_cpu、ta_tb_bubble）
#   bash ta/run_tests.sh --timeout 120   单个测试平台的运行时间上限，默认 60 秒
#   bash ta/run_tests.sh --root 路径     提交包根目录不是 ta/ 的上一级时指定
#
# 编译产物、日志和波形都放在 ta/build/，可随时删除。
# 全部测试通过时退出码为 0，否则为 1。
#
# 兼容 macOS 自带的 bash 3.2。

set -u

# ---------------- 测试平台与测试项 ----------------
TESTS="ta_tb_alu ta_tb_regfile ta_tb_imm_gen ta_tb_cpu ta_tb_bubble"

items_of() {
    case "$1" in
        ta_tb_alu)     echo "alu_add alu_sub alu_and alu_or alu_slt alu_undefined_op alu_random" ;;
        ta_tb_regfile) echo "rf_after_reset rf_write_read rf_three_ports rf_x0 rf_we_low rf_same_addr rf_reset" ;;
        ta_tb_imm_gen) echo "imm_i imm_s imm_b imm_u imm_j imm_other_opcode" ;;
        ta_tb_cpu)     echo "instr_addi instr_add instr_sub instr_and instr_or instr_slt instr_lw instr_sw instr_beq instr_bne instr_jal instr_lui ctrl_reset ctrl_reset_we ctrl_pause_hold ctrl_pause_we ctrl_resume" ;;
        ta_tb_bubble)  echo "bubble_example bubble_reversed bubble_sorted bubble_extremes bubble_duplicates" ;;
    esac
}

has_vcd() { [ "$1" = ta_tb_cpu ] || [ "$1" = ta_tb_bubble ]; }

# 评分项分组：标题|测试项名前缀（正则）
GROUP_DEFS="T1 CPU 部件（ALU、寄存器堆、立即数生成器）|^(alu_|rf_|imm_)
T2 12 条指令|^instr_
T2 复位与暂停|^ctrl_
T2 冒泡排序|^bubble_"

# ---------------- 参数 ----------------
ROOT=""
ONLY=""
VCD=0
TIMEOUT=60

usage() { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; }

# 带值的参数缺少值时报错退出。用法：need_value "$@"
need_value() {
    if [ $# -lt 2 ] || [ -z "$2" ]; then
        echo "参数 $1 后面缺少取值。" >&2; usage >&2; exit 2
    fi
}

while [ $# -gt 0 ]; do
    case "$1" in
        -o|--only)    need_value "$@"; ONLY="$ONLY $2"; shift 2 ;;
        --vcd)        VCD=1; shift ;;
        -t|--timeout) need_value "$@"; TIMEOUT="$2"; shift 2 ;;
        -r|--root)    need_value "$@"; ROOT="$2"; shift 2 ;;
        -h|--help)    usage; exit 0 ;;
        *) echo "未知参数：$1" >&2; usage >&2; exit 2 ;;
    esac
done

case "$TIMEOUT" in ''|*[!0-9]*) echo "--timeout 需要一个正整数（秒）" >&2; exit 2 ;; esac
TIMEOUT=$((10#$TIMEOUT))   # 去掉前导 0，避免被当成八进制
if [ "$TIMEOUT" -le 0 ]; then echo "--timeout 需要一个正整数（秒）" >&2; exit 2; fi

if [ -t 1 ]; then
    C_OK=$'\033[32m'; C_BAD=$'\033[31m'; C_WARN=$'\033[33m'; C_DIM=$'\033[2m'; C_B=$'\033[1m'; C_0=$'\033[0m'
else
    C_OK=""; C_BAD=""; C_WARN=""; C_DIM=""; C_B=""; C_0=""
fi

TA_DIR=$(cd "$(dirname "$0")" && pwd)
[ -n "$ROOT" ] || ROOT=$(dirname "$TA_DIR")
if ! ROOT=$(cd "$ROOT" 2>/dev/null && pwd); then
    echo "${C_BAD}找不到提交包根目录：$ROOT${C_0}" >&2; exit 2
fi
cd "$ROOT" || exit 2

# 测试平台路径尽量用相对于根目录的写法
if [ "$ROOT/ta" -ef "$TA_DIR" ]; then TA=ta; else TA="$TA_DIR"; fi
BUILD="$TA/build"

# 校验 -o 的名字
if [ -n "$ONLY" ]; then
    for t in $ONLY; do
        case " $TESTS " in *" $t "*) ;; *)
            echo "${C_BAD}没有名为 $t 的测试平台。可选：$TESTS${C_0}" >&2; exit 2 ;;
        esac
    done
    RUN_TESTS=""
    for t in $TESTS; do case " $ONLY " in *" $t "*) RUN_TESTS="$RUN_TESTS $t" ;; esac; done
else
    RUN_TESTS="$TESTS"
fi

echo "${C_B}AIE210006.02 CPU 项目 公开测试${C_0}"
echo "提交包根目录：$ROOT"
echo

# ---------------- 环境检查 ----------------
fatal=0
for tool in iverilog vvp; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "${C_BAD}找不到 $tool。请先安装 Icarus Verilog，并确认它在 PATH 中（见 ta/README.md）。${C_0}"
        fatal=1
    fi
done
if [ ! -f rtl.f ]; then
    echo "${C_BAD}根目录下没有 rtl.f。请把 ta/ 放在与 rtl.f 同级的位置，或用 --root 指定提交包根目录。${C_0}"
    fatal=1
fi
[ $fatal -eq 0 ] || exit 2

echo "$(iverilog -V 2>&1 | head -n 1)"
echo

# ---------------- rtl.f 预检查（只给警告，不阻止运行） ----------------
warn=0
while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    line=${line%%#*}
    line=${line%%//*}
    for f in $line; do
        case "$f" in
            +*|-*) continue ;;
        esac
        case "$f" in
            ta/*|*/ta/*|ta_*|*/ta_*)
                echo "${C_WARN}警告：rtl.f 列出了 $f。rtl.f 只应列出本组 RTL，不要包含 ta/ 下的测试平台。${C_0}"; warn=1; continue ;;
        esac
        if [ ! -f "$f" ]; then
            echo "${C_WARN}警告：rtl.f 中的 $f 不存在（路径应相对于提交包根目录）。${C_0}"; warn=1
        elif grep -Eq '^[[:space:]]*module[[:space:]]+ta_' "$f"; then
            echo "${C_WARN}警告：$f 中有以 ta_ 开头的模块名。ta_ 前缀保留给助教测试平台，请改名。${C_0}"; warn=1
        fi
    done
done < rtl.f
[ $warn -eq 0 ] || echo

mkdir -p "$BUILD" || exit 2

# ---------------- 运行 ----------------
RESULTS="$BUILD/.results"
: > "$RESULTS"
RUN_ERRORS=""   # 超时或异常退出的测试平台，每行一条

# 后台运行命令，超时则结束进程。用法：run_limited 秒数 输出文件 命令...
run_limited() {
    local limit=$1 out=$2; shift 2
    "$@" > "$out" 2>&1 &
    local pid=$! ticks=0
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$ticks" -ge $((limit * 10)) ]; then
            kill "$pid" 2>/dev/null; sleep 1; kill -9 "$pid" 2>/dev/null
            wait "$pid" 2>/dev/null
            return 124
        fi
        sleep 0.1; ticks=$((ticks + 1))
    done
    wait "$pid"
}

for t in $RUN_TESTS; do
    echo "${C_B}==== $t ====${C_0}"
    log="$BUILD/$t.log"
    vvpf="$BUILD/$t.vvp"
    rm -f "$vvpf"

    # 编译
    run_limited 120 "$BUILD/$t.compile.log" iverilog -g2001 -s "$t" -o "$vvpf" -f rtl.f "$TA/tb/$t.v"
    rc=$?
    if [ $rc -ne 0 ] || [ ! -f "$vvpf" ]; then
        echo "${C_BAD}编译失败（iverilog 退出码 $rc）：${C_0}"
        head -n 30 "$BUILD/$t.compile.log" | sed 's/^/  /'
        n=$(wc -l < "$BUILD/$t.compile.log"); [ "$n" -gt 30 ] && echo "  ……完整信息见 $BUILD/$t.compile.log"
        for it in $(items_of "$t"); do echo "$it NOTRUN" >> "$RESULTS"; done
        cp "$BUILD/$t.compile.log" "$log"
        echo; continue
    fi

    # 运行
    set -- "$vvpf" "+hex=$TA/programs/bubble.hex"
    if [ $VCD -eq 1 ] && has_vcd "$t"; then set -- "$@" +vcd; fi
    run_limited "$TIMEOUT" "$BUILD/$t.run.log" vvp "$@"
    rc=$?
    { cat "$BUILD/$t.compile.log"; cat "$BUILD/$t.run.log"; } > "$log"

    # 打印测试平台输出（隐去不影响结果的提示行）
    while IFS= read -r l || [ -n "$l" ]; do
        l=${l%$'\r'}
        case "$l" in
            *'$finish called'*|*'Not enough words in the file'*|'VCD info:'*) continue ;;
            '[PASS]'*) echo "  ${C_OK}$l${C_0}" ;;
            '[FAIL]'*) echo "  ${C_BAD}$l${C_0}" ;;
            'SUMMARY'*) echo "  ${C_DIM}$l${C_0}" ;;
            *) echo "  ${C_WARN}$l${C_0}" ;;
        esac
    done < "$BUILD/$t.run.log"

    if [ $rc -eq 124 ]; then
        echo "  ${C_BAD}运行超过 ${TIMEOUT} 秒被终止。常见原因：组合逻辑环路，或设计在仿真中卡死。${C_0}"
        RUN_ERRORS="$RUN_ERRORS$t（超过 ${TIMEOUT} 秒被终止）
"
    elif [ $rc -ne 0 ]; then
        echo "  ${C_BAD}vvp 异常退出（退出码 $rc）。${C_0}"
        RUN_ERRORS="$RUN_ERRORS$t（vvp 退出码 $rc）
"
    fi

    for it in $(items_of "$t"); do
        if grep -Eq "^\[PASS\] $it( |\$)" "$BUILD/$t.run.log"; then st=PASS
        elif grep -Eq "^\[FAIL\] $it( |\$)" "$BUILD/$t.run.log"; then st=FAIL
        else st=NOTRUN; fi
        echo "$it $st" >> "$RESULTS"
    done

    if [ $VCD -eq 1 ] && has_vcd "$t" && [ -f "$t.vcd" ]; then
        mv -f "$t.vcd" "$BUILD/$t.vcd" && echo "  波形：$BUILD/$t.vcd"
    fi
    echo
done

# ---------------- 汇总 ----------------
echo "${C_B}==== 汇总（公开测试） ====${C_0}"
all_ok=1
printf '%s\n' "$GROUP_DEFS" | while IFS='|' read -r title pat; do
    total=$(grep -Ec "$pat" "$RESULTS")
    [ "$total" -gt 0 ] || continue
    pass=$(grep -E "$pat" "$RESULTS" | grep -c ' PASS$')
    if [ "$pass" -eq "$total" ]; then c=$C_OK; else c=$C_BAD; fi
    printf '  %s%3d / %-3d%s %s\n' "$c" "$pass" "$total" "$C_0" "$title"
done

bad=$(grep -v ' PASS$' "$RESULTS")
if [ -n "$bad" ]; then
    all_ok=0
    echo
    echo "未通过的测试项："
    printf '%s\n' "$bad" | while read -r it st; do
        if [ "$st" = FAIL ]; then echo "  ${C_BAD}[FAIL]${C_0}   $it"
        else echo "  ${C_WARN}[未运行]${C_0} $it"; fi
    done
fi

if [ -n "$RUN_ERRORS" ]; then
    all_ok=0
    echo
    echo "运行异常的测试平台（即使上面的测试项都通过，也按未通过处理）："
    printf '%s' "$RUN_ERRORS" | while IFS= read -r e; do echo "  ${C_BAD}[异常]${C_0}   $e"; done
fi

echo
echo "日志：$BUILD/<测试平台名>.log"
echo "${C_DIM}说明：这里只统计公开测试。正式评分还包含隐藏测试，公开测试全部通过不代表满分。${C_0}"
rm -f "$RESULTS" "$BUILD"/*.compile.log "$BUILD"/*.run.log

[ $all_ok -eq 1 ] && exit 0 || exit 1

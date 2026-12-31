#!/usr/bin/env bash
# 手动运行：bash test/bashlib/log_format_demo.sh
# 用于查看 log 模块与 die 的打印效果。
# stderr 会带 ANSI 颜色；日志文件保持纯文本。

DEMO_ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
. "$DEMO_ROOT/src/bashlib/log.sh" >/dev/null

LOG_LEVEL=4
DEMO_LOG=$(mktemp "${TMPDIR:-/tmp}/log_format_demo.XXXXXX")
LOG_FILE=$DEMO_LOG
trap 'rm -f "$DEMO_LOG"' EXIT

DEMO_SCALAR='hello world'
DEMO_EMPTY=''
DEMO_MULTILINE=$'line one\nline two\nline three\nline four'
DEMO_CHINESE='中文变量'
DEMO_SPECIAL=$'中文\n引号\' 双引号" 反斜杠\\ 星号* 问号? 方括号[x]\n第三行\t制表符\n第四行控制\x01'
declare -i DEMO_INT=42
declare -u DEMO_UPPER='upper case'
declare -l DEMO_LOWER='LOWER CASE'
declare -x DEMO_EXPORTED='exported value'
declare -r DEMO_READONLY='readonly value'
declare -rx DEMO_RO_EXPORTED='readonly exported value'
declare -ia DEMO_INT_ARR=(1 2 3)
declare -iA DEMO_INT_MAP=([one]=1 [two]=2)
declare -ra DEMO_RO_ARR=('locked one' $'locked two\nlocked three')
declare -rA DEMO_RO_MAP=([locked]='readonly map value' ['中文只读键']='中文只读值')
unset DEMO_UNSET

declare -a DEMO_ARR=()
DEMO_ARR[0]=$'zero\nzero second line'
DEMO_ARR[2]=$'two one\ntwo two\ntwo three'
DEMO_ARR[5]=$'five one\nfive two'
DEMO_ARR[9]=$'nine'

declare -A DEMO_MAP=()
DEMO_MAP[plain]='single'
DEMO_MAP['multi value']=$'v1\nv2\nv3\nv4'
DEMO_MAP[$'key\nline']='single'
DEMO_MAP[$'key\nline2']=$'v1\nv2\nv3'
DEMO_MAP['中文键']='中文值'
DEMO_MAP['特殊*?']=$'特殊值\n第二行\n第三行'

# 一个 x 树和一个扁平 xo 对象，用来覆盖 -x / -O。
declare -A DEMO_TREE=()
x_init DEMO_TREE "$X_TYPE_OBJ"
x_inserts DEMO_TREE '' \
    "{name}$X" 'demo-tree' \
    "{chinese}$X" '中文树' \
    "{special}$X" $'中文\n引号\' 双引号" 反斜杠\\ *?[x]\n第三行' \
    "{desc}$X" $'tree line one\ntree line two\ntree line three' \
    "{items}$X" "$X_VALUE_NULL_ARR" \
    "{items}$X[0]$X" 'first' \
    "{items}$X[1]$X" $'second\nline two' \
    "{items}$X[2]$X" "$X_VALUE_NULL_OBJ" \
    "{items}$X[2]$X{label}$X" 'nested object' \
    "{items}$X[2]$X{child}$X" "$X_VALUE_NULL_OBJ" \
    "{items}$X[2]$X{child}$X{level}$X" '4' \
    "{items}$X[2]$X{child}$X{note}$X" $'deep nested note\ndeeper line' \
    "{items}$X[3]$X" "$X_VALUE_NULL_ARR" \
    "{items}$X[3]$X[0]$X" $'nested array item\nnested second line' \
    "{meta}$X" "$X_VALUE_NULL_OBJ" \
    "{meta}$X{owner}$X" 'demo-owner' \
    "{meta}$X{deep}$X" "$X_VALUE_NULL_OBJ" \
    "{meta}$X{deep}$X{level}$X" '3' \
    "{meta}$X{deep}$X{note}$X" $'deep object line one\ndeep object line two'

declare -gA DemoObj=(
    ["{CLS}$X"]=Demo
    ["{SUP}$X"]=Base
    ["{FLT}$X"]=1
    ["{MIX}$X"]=''
    [name]='demo-object'
    [score]='42'
    [status]='ready'
    [chinese]='中文对象'
    [special]=$'中文\n引号\' 双引号" 反斜杠\\ *?[x]\n第三行'
    [description]=$'object line one\nobject line two\nobject line three'
)
XO_CLASS_FLAT_OBJ_VARS[DemoObj]=1
XO_CLASS_METHODS[Demo]=''
xo_init 1 >/dev/null 2>&1
xo_obj_born_named OBJ_demo Demo

demo_trace () {
    log_info -c -t 'trace' -- 'message with -c trace'
}

echo '=== 1. 级别、tag 和颜色（stderr） ===' >&2
log_dbg -t 'debug' -- 'debug message'
log_info -t 'info' -- 'info message'
log_warn -t 'warn' -- 'warn message'
log_err -t 'error' -- 'error message with default stack'

echo '=== 2. 变量格式（标量、空值、数组空洞、关联数组多行）===' >&2
log_info -t '中文|标签' -V 'DEMO_SCALAR DEMO_EMPTY DEMO_MULTILINE DEMO_CHINESE DEMO_SPECIAL DEMO_INT DEMO_UPPER DEMO_LOWER DEMO_EXPORTED DEMO_READONLY DEMO_RO_EXPORTED DEMO_ARR DEMO_INT_ARR DEMO_MAP DEMO_INT_MAP DEMO_RO_ARR DEMO_RO_MAP DEMO_UNSET bad-name' \
    -- '中文消息: *?[x] "引号"'

echo '=== 3. x 树和对象打印 ===' >&2
log_info -x DEMO_TREE -- 'x tree report'
log_info -O OBJ_demo -- 'object report'

echo '=== 4. -c 和 -- 短路 ===' >&2
demo_trace
log_info -- -q -V 'literal after --'

echo '=== 5. 输出路由：-Q 只写 stderr，-q 只写文件 ===' >&2
log_warn -Q -t 'stderr-only' -- 'this line is only on stderr'
log_info -q -t 'file-only' -- 'this line is only in the log file'

echo '=== 6. die 红色错误和调用栈 ===' >&2
die ERR 'manual failure for color demo'

echo
echo '=== 日志文件内容（无 ANSI 颜色）===' >&2
cat "$DEMO_LOG"

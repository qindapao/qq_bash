#!/usr/bin/env bash
# log.sh 行为测试。

. ../../src/bashlib/log.sh >/dev/null

FAILS=0
LOG_LEVEL=4
LOG_FILE=$(mktemp "${TMPDIR:-/tmp}/test_log.XXXXXX") || exit 1
ERR_FILE=$(mktemp "${TMPDIR:-/tmp}/test_log_err.XXXXXX") || exit 1
CUSTOM_LOG=$(mktemp "${TMPDIR:-/tmp}/test_log_custom.XXXXXX") || exit 1
CUSTOM_SPACE="${CUSTOM_LOG} space"
trap 'rm -f "$LOG_FILE" "$ERR_FILE" "$CUSTOM_LOG" "$CUSTOM_SPACE"' EXIT

clear_log () {
    : > "$LOG_FILE"
    : > "$ERR_FILE"
}

check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %s\n' "$label"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: want=<%q> got=<%q>\n' "$label" "$want" "$got"
    fi
}

check_contains () {
    local label=$1 needle=$2 content
    content=$(<"$LOG_FILE")
    if [[ "$content" == *"$needle"* ]] ; then
        printf '  ok   %s\n' "$label"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: missing <%s>\n' "$label" "$needle"
    fi
}

check_not_contains () {
    local label=$1 needle=$2 content
    content=$(<"$LOG_FILE")
    if [[ "$content" != *"$needle"* ]] ; then
        printf '  ok   %s\n' "$label"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: unexpected <%s>\n' "$label" "$needle"
    fi
}

check_err_contains () {
    local label=$1 needle=$2 content
    content=$(<"$ERR_FILE")
    if [[ "$content" == *"$needle"* ]] ; then
        printf '  ok   %s\n' "$label"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: missing stderr <%s>\n' "$label" "$needle"
    fi
}

check_file_empty () {
    local label=$1 content
    content=$(<"$LOG_FILE")
    check "$label" "" "$content"
}

check_line_count () {
    local label=$1 want=$2 got
    got=$(wc -l < "$LOG_FILE")
    check "$label" "$want" "$got"
}

check_err_empty () {
    local label=$1 content
    content=$(<"$ERR_FILE")
    check "$label" "" "$content"
}

check_path_contains () {
    local label=$1 path=$2 needle=$3 content
    content=$(<"$path")
    if [[ "$content" == *"$needle"* ]] ; then
        printf '  ok   %s\n' "$label"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: missing <%s>\n' "$label" "$needle"
    fi
}

check_reply_contains () {
    local label=$1 needle=$2
    if [[ "$REPLY" == *"$needle"* ]] ; then
        printf '  ok   %s\n' "$label"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: REPLY missing <%s>\n' "$label" "$needle"
    fi
}

expect_fail () {
    local label=$1
    shift
    if "$@" 2>"$ERR_FILE" ; then
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: expected failure\n' "$label"
        return 1
    fi
    printf '  ok   %s\n' "$label"
    return 0
}

test_basic_routing ()
{
    clear_log
    log_info -q -- 'hello'
    check_contains 'message written' 'hello'
    check_contains 'message level' '[INFO]'
    check_contains 'default tag' '[tag]'
    check_err_empty 'quiet suppresses stderr'

    clear_log
    log_info -q 'single message without --'
    check_contains 'single positional message parsed' 'single message without --'

    clear_log
    log_info -Q 'stderr only' 2>"$ERR_FILE"
    check_err_contains 'stderr default' 'stderr only'
    check_file_empty 'Q suppresses file'

    clear_log
    log_info -q -Q -- 'bad' 2>"$ERR_FILE"
    check_err_contains 'q and Q are mutually exclusive' 'mutually exclusive'
    check_file_empty 'mutually exclusive writes no file'

    clear_log
    log_info 'both' 2>"$ERR_FILE"
    check_err_contains 'normal stderr' 'both'
    check_contains 'normal file' 'both'

    clear_log
    log_info -q -f "$CUSTOM_LOG" 'custom path'
    check_path_contains 'custom file receives line' "$CUSTOM_LOG" 'custom path'
    check_file_empty 'custom path bypasses default file'

    clear_log
    log_info -q -f "$CUSTOM_SPACE" 'space path'
    check_path_contains 'custom path with space' "$CUSTOM_SPACE" 'space path'

    clear_log
    log_info -q first
    log_info -q second
    check_contains 'append first' 'first'
    check_contains 'append second' 'second'
}

test_message_and_shortcut ()
{
    clear_log
    log_info -q -- 'a' '' 'b'
    check_contains 'positional args join with spaces' '] a  b'
    check_line_count 'one message contributes one newline' 1

    clear_log
    log_info -q -- -q -Q -f x
    check_contains 'option-looking args after -- stay literal' '] -q -Q -f x'

    clear_log
    log_info -- -q -Q 2>"$ERR_FILE"
    check_contains 'first arg -- bypasses all option parsing' '] -q -Q'

    clear_log
    log_info -q -- -q -Q 2>"$ERR_FILE"
    check_contains 'q option before -- does not consume messages' '] -q -Q'

    clear_log
    log_info -q 'one' 'two'
    check_contains 'non-option positionals are parsed by opts_parse' '] one two'

    clear_log
    log_info -q -- ''
    check_contains 'empty message still logs a line' '] '
}

test_log_opts_parser ()
{
    local -A o=()
    local -a a=()

    log_opts o a -q -t api -V name -x tree -O obj -f '/tmp/a b' -- 'm1' 'm2'
    check 'parser q option' 1 "${o[q]-}"
    check 'parser tags option' 'api' "${o[t]-}"
    check 'parser V option' 'name' "${o[V]-}"
    check 'parser x option' 'tree' "${o[x]-}"
    check 'parser O option' 'obj' "${o[O]-}"
    check 'parser f option' '/tmp/a b' "${o[f]-}"
    check 'parser args length' 2 "${#a[@]}"
    check 'parser first arg' 'm1' "${a[0]-}"
    check 'parser second arg' 'm2' "${a[1]-}"

    log_opts o a -- -q -V x
    check 'first -- bypasses option parsing' 0 "${#o[@]}"
    check 'first -- keeps option words in args' 3 "${#a[@]}"
    check 'first -- arg 1' '-q' "${a[0]-}"
    check 'first -- arg 2' '-V' "${a[1]-}"
    check 'first -- arg 3' 'x' "${a[2]-}"

    log_opts o a -q -- -q -V x
    check 'options before -- still parse' 1 "${o[q]-}"
    check 'after -- remain positional' 3 "${#a[@]}"
}

test_log_opts_cache_override ()
{
    local -A o=()
    local -a a=()
    local spec='q| Q| c| f|: t|: x|: O|: V|:'
    local cache_id

    opts_cache_clear
    OPTS_CACHE_ENABLED=0
    log_opts o a -q -- 'cached'
    cache_id=${_OPTS_CACHE_IDS[$spec]-}
    if [[ -n "$cache_id" ]] ; then
        printf '  ok   log_opts local cache creates entry\n'
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL log_opts local cache creates entry\n'
    fi
    log_opts o a -q -- 'cached again'
    check 'log_opts local cache id stable' "$cache_id" \
        "${_OPTS_CACHE_IDS[$spec]-}"
    check 'log_opts leaves global cache disabled' 0 "${OPTS_CACHE_ENABLED}"
}

test_tags ()
{
    clear_log
    log_info -q -t 'api|auth' -- 'tagged'
    check_contains 'tag is single formatted string' '[api|auth]'

    clear_log
    log_info -q -t 'z|a' -- 'order'
    check_contains 'tag order preserved' '[z|a]'

    clear_log
    log_info -q 'untagged'
    check_contains 'untagged default' '[tag]'

    clear_log
    log_info -q -t 'a b' -- 'space tag'
    check_contains 'tag may contain space' '[a b]'

    clear_log
    log_info -q -t first -t second -- 'repeated tag'
    check_contains 'repeated t uses last value' '[second]'
}

test_levels ()
{
    local level want

    for level in 0 1 2 3 4 ; do
        LOG_LEVEL=$level
        clear_log
        log_err -q 'err'
        log_warn -q 'warn'
        log_info -q 'info'
        log_dbg -q 'dbg'

        if ((level >= 1)) ; then
            check_contains "level $level err" '[ERR ]'
        else
            check_not_contains "level $level no err" '[ERR ]'
        fi
        if ((level >= 2)) ; then
            check_contains "level $level warn" '[WARN]'
        else
            check_not_contains "level $level no warn" '[WARN]'
        fi
        if ((level >= 3)) ; then
            check_contains "level $level info" '[INFO]'
        else
            check_not_contains "level $level no info" '[INFO]'
        fi
        if ((level >= 4)) ; then
            check_contains "level $level dbg" '[DBG ]'
        else
            check_not_contains "level $level no dbg" '[DBG ]'
        fi
    done
    LOG_LEVEL=4
}

test_colors ()
{
    local esc=$'\033'

    clear_log
    log_info 'colored' 2>"$ERR_FILE"
    check_contains 'color message in file' 'colored'
    check_err_contains 'info stderr color' "${esc}[38;5;33m"
    check_err_contains 'stderr color reset' "${esc}[0m"
    check_not_contains 'file has no ANSI' "$esc"

    clear_log
    log_dbg -Q 'dbg' 2>"$ERR_FILE"
    check_err_contains 'dbg stderr color' "${esc}[38;5;45m"

    clear_log
    log_warn -Q 'warn' 2>"$ERR_FILE"
    check_err_contains 'warn stderr color' "${esc}[38;5;208m"

    clear_log
    log_err -Q 'err' 2>"$ERR_FILE"
    check_err_contains 'err stderr color' "${esc}[38;5;196m"

    clear_log
    die ERR 'die color' 2>"$ERR_FILE"
    check_err_contains 'die stderr color' "${esc}[38;5;196m"
    check_err_contains 'die stderr reset' "${esc}[0m"
}

test_variables ()
{
    local scalar='hello world' empty_scalar=''
    declare -a idx=('x y' 'z')
    declare -A map=([k]='v w')
    declare -a empty_idx=()
    declare -A empty_map=()
    unset missing

    clear_log
    log_info -q -V 'scalar empty_scalar idx map empty_idx empty_map missing bad-name' -- vars

    check_contains 'scalar formatting' 'scalar(-) = hello world'
    check_contains 'empty scalar formatting' 'empty_scalar(-) = '
    check_contains 'indexed array header' 'idx(a):'
    check_contains 'indexed array value' '    [0] = x y'
    check_contains 'indexed array second value' '    [1] = z'
    check_contains 'assoc header' 'map(A):'
    check_contains 'assoc key and value' '    [k] => v w'
    check_contains 'empty indexed header' 'empty_idx(a):'
    check_not_contains 'empty indexed not scalar' 'empty_idx(-) ='
    check_contains 'empty assoc header' 'empty_map(A):'
    check_not_contains 'empty assoc not scalar' 'empty_map(-) ='
    check_contains 'unset variable' 'missing(?) = <unset>'
    check_contains 'invalid variable name' 'bad-name(?) = <var name error>'

    clear_log
    log_info -q -V IFS -- ifs
    check_contains 'IFS target is readable' 'IFS(-) = '

    clear_log
    log_info -q -V scalar -V empty_scalar -- repeated
    check_contains 'repeated V uses last value' 'empty_scalar(-) = '
    check_not_contains 'repeated V drops earlier value' 'scalar(-) = hello world'
}

test_multiline_variables ()
{
    local s=$'line one\nline two'
    local -r ro='fixed'
    local -a arr=()
    arr[0]='zero'
    arr[2]=$'two one\ntwo two'
    arr[5]='five'
    local -A m_single=([plain]='single')
    local -A m_mvalue=([key]=$'line1\nline2')
    local -A m_mkey=([$'key\nline']='single')
    local -A m_mixed=([$'key\nline']=$'line1\nline2')

    clear_log
    log_info -q -V 's arr m_single m_mvalue m_mkey m_mixed ro' -- shapes

    check_contains 'scalar multiline' \
        $'s(-) = line one\n      |line two'
    check_contains 'array holes and multiline' \
        $'arr(a):\n    [0] = zero\n    [2] = two one\n         |two two\n    [5] = five'
    check_contains 'assoc single key/value' \
        $'m_single(A):\n    [plain] => single'
    check_contains 'assoc multiline value' \
        $'m_mvalue(A):\n    [key] => line1\n            |line2'
    check_contains 'assoc multiline key' \
        $'m_mkey(A):\n    [key\n    |line] => single'
    check_contains 'assoc multiline key/value' \
        $'m_mixed(A):\n    [key\n    |line] => line1\n             |line2'
    check_contains 'readonly scalar attr' 'ro(r) = fixed'
}

test_shadowing ()
{
    shadow_case () {
        local var='caller_var'
        local tag='caller_tag'
        local name='caller_name'
        local key='caller_key'
        local mode='caller_mode'
        local format='caller_format'
        log_info -q -V 'var tag name key mode format' -- shadow
    }

    clear_log
    shadow_case
    check_contains 'no shadow var' 'var(-) = caller_var'
    check_contains 'no shadow tag' 'tag(-) = caller_tag'
    check_contains 'no shadow name' 'name(-) = caller_name'
    check_contains 'no shadow key' 'key(-) = caller_key'
    check_contains 'no shadow mode' 'mode(-) = caller_mode'
    check_contains 'no shadow format' 'format(-) = caller_format'
}

test_trace ()
{
    trace_info () {
        log_info -q -c -- 'trace info'
    }
    trace_err () {
        log_err -q -- 'trace err'
    }
    no_trace () {
        log_info -q -- 'no trace'
    }
    trace_direct () {
        log_call_trace
    }

    clear_log
    trace_info
    check_contains 'info -c has trace' 'Call stack:'
    check_contains 'trace frame format' '  1: trace_info() at '
    check_contains 'trace contains caller' 'trace_info()'
    check_not_contains 'trace hides log_info' 'log_info()'
    check_not_contains 'trace hides _log' '_log()'

    clear_log
    trace_err
    check_contains 'err default trace' 'Call stack:'
    check_contains 'err trace contains caller' 'trace_err()'
    check_not_contains 'err trace hides log_err' 'log_err()'
    check_not_contains 'err trace hides _log' '_log()'

    clear_log
    log_err -- 'trace err dash' 2>"$ERR_FILE"
    check_contains 'err -- default trace' 'Call stack:'
    check_contains 'err -- trace caller' 'test_trace()'

    clear_log
    no_trace
    check_not_contains 'info without -c has no trace' 'Call stack:'

    trace_direct
    check_reply_contains 'direct log_call_trace contains caller' 'trace_direct()'
    if [[ "$REPLY" == *'log_call_trace()'* ]] ; then
        FAILS=$((FAILS + 1))
        printf '  FAIL direct trace includes itself\n'
    else
        printf '  ok   direct trace hides itself\n'
    fi
}

test_option_errors ()
{
    clear_log
    expect_fail 'unknown option' log_info -Z
    check_err_contains 'unknown option message' 'unknown option -Z'

    clear_log
    expect_fail 'missing short argument' log_info -f
    check_err_contains 'missing short argument message' 'requires an argument'

    clear_log
    expect_fail 'q Q conflict' log_info -q -Q -- 'bad'
    check_err_contains 'q Q conflict message' 'mutually exclusive'

}

test_x_and_object ()
{
    local expected_x expected_obj

    declare -A _log_test_tree=()
    x_init _log_test_tree "$X_TYPE_OBJ"
    x_inserts _log_test_tree '' "{b}$X" '2' "{a}$X" '1'
    expected_x=$(x_dump _log_test_tree '' 4 10)

    clear_log
    log_info -q -x _log_test_tree -- 'tree'
    check_contains 'x dump captured' "$expected_x"

    xo_init 1 || { FAILS=$((FAILS + 1)); printf '  FAIL xo_init\n'; return 1; }
    xo_obj_born_named OBJ_log_test Base || {
        FAILS=$((FAILS + 1))
        printf '  FAIL xo_obj_born_named\n'
        return 1
    }
    expected_obj=$(xo_call OBJ_log_test print)

    clear_log
    log_info -q -O OBJ_log_test -- 'object'
    check_contains 'object print captured' "$expected_obj"
}

test_basic_routing
test_message_and_shortcut
test_log_opts_parser
test_log_opts_cache_override
test_tags
test_levels
test_colors
test_variables
test_multiline_variables
test_shadowing
test_trace
test_option_errors
test_x_and_object

if ((FAILS)) ; then
    printf '%d assertion(s) failed\n' "$FAILS" >&2
    exit 1
fi
echo 'PASS: log module tests'

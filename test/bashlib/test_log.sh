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
    check_contains 'default tag' '[null]'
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

test_tags ()
{
    clear_log
    log_info -q -t api -t auth -- 'tagged'
    check_contains 'tags joined with pipe' '[api|auth]'

    clear_log
    log_info -q -t z -t a -- 'order'
    check_contains 'tag order preserved' '[z|a]'

    clear_log
    log_info -q 'untagged'
    check_contains 'untagged default' '[null]'

    clear_log
    expect_fail 'unsafe tag rejected' log_info -q -t 'a b' -- 'bad'
    check_err_contains 'unsafe tag error' 'requires a shell-safe value'
    check_file_empty 'unsafe tag writes no log'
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

test_variables ()
{
    local scalar='hello world' empty_scalar=''
    declare -a idx=('x y' 'z')
    declare -A map=([k]='v w')
    declare -a empty_idx=()
    declare -A empty_map=()
    unset missing

    clear_log
    log_info -q -V scalar -V empty_scalar -V idx -V map \
        -V empty_idx -V empty_map -V missing -V bad-name -- vars

    check_contains 'scalar formatting' "scalar = 'hello world'"
    check_contains 'empty scalar formatting' "empty_scalar = ''"
    check_contains 'indexed array header' 'idx:'
    check_contains 'indexed array value' "    [0] = 'x y'"
    check_contains 'indexed array second value' "    [1] = 'z'"
    check_contains 'assoc header' 'map:'
    check_contains 'assoc key and value' "    ['k'] => 'v w'"
    check_contains 'empty indexed header' 'empty_idx:'
    check_not_contains 'empty indexed not scalar' 'empty_idx ='
    check_contains 'empty assoc header' 'empty_map:'
    check_not_contains 'empty assoc not scalar' 'empty_map ='
    check_contains 'unset variable' 'missing = <unset>'
    check_contains 'invalid variable name' 'bad-name = <unset>'

    clear_log
    log_info -q -V IFS -- ifs
    check_contains 'IFS target is readable' 'IFS = '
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
        log_info -q -V var -V tag -V name -V key -V mode -V format -- shadow
    }

    clear_log
    shadow_case
    check_contains 'no shadow var' "var = 'caller_var'"
    check_contains 'no shadow tag' "tag = 'caller_tag'"
    check_contains 'no shadow name' "name = 'caller_name'"
    check_contains 'no shadow key' "key = 'caller_key'"
    check_contains 'no shadow mode' "mode = 'caller_mode'"
    check_contains 'no shadow format' "format = 'caller_format'"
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

    clear_log
    expect_fail 'unsafe V' log_info -q -V 'a b' -- 'bad'
    check_err_contains 'unsafe V message' 'requires a shell-safe value'

    clear_log
    expect_fail 'unsafe x' log_info -q -x 'a b' -- 'bad'
    check_err_contains 'unsafe x message' 'requires a shell-safe value'

    clear_log
    expect_fail 'unsafe O' log_info -q -O 'a b' -- 'bad'
    check_err_contains 'unsafe O message' 'requires a shell-safe value'
}

test_x_and_object ()
{
    local expected_x expected_obj

    declare -A _log_test_tree=()
    x_init _log_test_tree "$X_TYPE_OBJ"
    x_inserts _log_test_tree '' "{b}$X" '2' "{a}$X" '1'
    expected_x=$(x_dump _log_test_tree '' 4 15)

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
test_tags
test_levels
test_variables
test_shadowing
test_trace
test_option_errors
test_x_and_object

if ((FAILS)) ; then
    printf '%d assertion(s) failed\n' "$FAILS" >&2
    exit 1
fi
echo 'PASS: log module tests'

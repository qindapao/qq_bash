#!/usr/bin/env bash

. ../../src/bashlib/grammar.sh
. ../libs/test_utils.sh

# =========================================================

test_case1 ()
{
    # 场景：LC_ALL 被强设为 C，同时 LC_CTYPE 也被污染为 C。
    # LC_ALL 非空 → 先触发 LOCALE OVERRIDE 警告并返回，不再执行 probe。
    (
        export LC_ALL=C
        export LC_CTYPE=C
        local get_info=
        get_info=$(grammar_set_locale 2>&1)
        if [[ "$get_info" == *"LOCALE OVERRIDE DETECTED: LC_ALL is set to 'C'"* ]] ; then
            log_test 1 1
        else
            log_test 0 1 ; return 1
        fi
    )
}

test_case2 ()
{
    # 场景：没有 LC_ALL，但 LC_CTYPE 被污染成 C。
    # probe 失败。
    # LC_ALL 为空 → 走修复逻辑：export LC_COLLATE=C + 找到 UTF-8 locale 并 export LC_CTYPE。
    (
        unset LC_ALL LANG
        export LC_CTYPE=C
        grammar_set_locale 2>&1
        if [[ "$LC_CTYPE" == *"UTF"* && "$LC_COLLATE" == "C" ]] ; then
            log_test 1 2
        else
            log_test 0 2 ; return 1
        fi
    )
}

test_case3 ()
{
    # 场景：当前 locale 不是 UTF-8，但不能阻止后续寻找可用 UTF-8 locale。
    # probe 失败后应自动 fallback 到系统里存在的 UTF-8 locale。
    (
        unset LC_ALL LANG
        export LC_CTYPE=C LC_COLLATE=C

        grammar_set_locale >/dev/null 2>&1
        if [[ "$LC_CTYPE" == *"UTF"* && "$LC_COLLATE" == "C" ]] ; then
            log_test 1 3
        else
            log_test 0 3 ; return 1
        fi
    )
}

test_case4 ()
{
    (
        unset LC_ALL LANG
        # 用一个系统里一定存在的 locale 名
        # 如果 Bash 不认它，函数会自行修复，但不会报警告
        export LC_CTYPE="en_US.UTF-8"
        export LC_COLLATE="en_US.UTF-8"
        local get_info=
        grammar_set_locale 2>&1

        if [[ "$LC_COLLATE" == "C" ]] ; then
            log_test 1 4
        else
            log_test 0 4 ; return 1
        fi
    )
}

test_case5 ()
{
    # 场景：LC_ALL=""（空字符串），等同于未设置。
    # LC_CTYPE=C 让 probe 失败。
    # 不应触发 LC_ALL 警告，应正常修复。
    (
        export LC_ALL=""
        unset LANG
        export LC_CTYPE=C
        grammar_set_locale 2>&1
        if [[ "$LC_CTYPE" == *"UTF"* && "$LC_COLLATE" == "C" ]] ; then
            log_test 1 5
        else
            log_test 0 5 ; return 1
        fi
    )
}

test_case6 ()
{
    # 场景：系统里没有任何 UTF-8 locale。
    # 只能发出警告，不能假装修复。
    (
        locale ()
        {
            case "$1" in
                -a) printf '%s\n' C POSIX ;;
                *) command locale "$@" ;;
            esac
        }
        export -f locale

        unset LC_ALL LANG
        export LC_CTYPE=C LC_COLLATE=C
        local get_info=
        get_info=$(grammar_set_locale 2>&1)
        if [[ "$get_info" == *"no UTF-8 locale available"* ]] ; then
            log_test 1 6
        else
            log_test 0 6 ; return 1
        fi
    )
}

eval -- "$(AS_RUN_TEST_CASES)"

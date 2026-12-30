#!/usr/bin/env bash

. ../libs/test_utils.sh

test_case1 ()
{
    local a=$'gge geg gege' m k
    printf -v m '%q' "$a"
    k=${a@Q}

    if [[ "$m" == "$k" ]] ; then
        log_test 0 1 ; return 1
    else
        log_test 1 1
    fi

    eval -- "m_after=$m"
    eval -- "k_after=$k"

    if [[ "$m_after" == "$k_after" ]] ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi

    return 0
}

test_case2 ()
{
    local safe_chars='%+-./0123456789:=@_'
    safe_chars+='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'
    local code ch q restored
    local -i safe actual

    # 所有非 NUL 单字节都应能经 %q 往返；ASCII 范围内只在安全字符上不加引号。
    for ((code=1; code<=255; code++)); do
        printf -v ch "\\$(printf '%03o' "$code")"
        printf -v q '%q' "$ch"
        restored=
        eval -- "restored=$q"
        if [[ "$restored" != "$ch" ]] ; then
            printf '  FAIL roundtrip: code=%d ch=%q q=%q\n' \
                "$code" "$ch" "$q" >&2
            log_test 0 1 ; return 1
        fi

        ((code <= 127)) || continue
        safe=0
        [[ "$safe_chars" == *"$ch"* ]] && safe=1
        actual=0
        [[ "$q" == "$ch" ]] && actual=1
        if ((actual != safe)) ; then
            printf '  FAIL minimal: code=%d ch=%q q=%q\n' \
                "$code" "$ch" "$q" >&2
            log_test 0 2 ; return 1
        fi
    done
    log_test 1 1
    return 0
}

test_case3 ()
{
    local s q restored
    local -a safe_values=(
        'abc'
        '--'
        '%+.-/:@=_'
        'foo/bar:baz=qux@host%pct+1-2_3.4'
        'a#b'
        'a~b'
        'a=b'
        '中文'
        'a中b'
    )
    local -a unsafe_values=(
        ''
        'a b'
        $'a\tb'
        $'a\nb'
        '#'
        '~'
        '#a'
        '~a'
        ':~'
        '=~'
        'a:~'
        'a=~'
        'a:~b'
        'a=~b'
        'a,b'
        'a;b'
        'a&b'
        'a!b'
        'a$b'
        'a*b'
        'a?b'
        'a[b'
        'a]b'
        'a{b'
        'a}b'
        'a(b'
        'a)b'
        'a<b'
        'a>b'
        'a|b'
        'a`b'
        'a\b'
        "a'b"
        'a"b'
    )

    for s in "${safe_values[@]}" ; do
        printf -v q '%q' "$s"
        restored=
        eval -- "restored=$q"
        if [[ "$q" != "$s" || "$restored" != "$s" ]] ; then
            printf '  FAIL safe: s=%q q=%q restored=%q\n' \
                "$s" "$q" "$restored" >&2
            log_test 0 1 ; return 1
        fi
    done

    # # 和 ~ 只有在非开头位置才可保持裸写；: 和 = 后面的 ~ 仍需转义。
    for s in "${unsafe_values[@]}" ; do
        printf -v q '%q' "$s"
        restored=
        eval -- "restored=$q"
        if [[ "$q" == "$s" || "$restored" != "$s" ]] ; then
            printf '  FAIL unsafe: s=%q q=%q restored=%q\n' \
                "$s" "$q" "$restored" >&2
            log_test 0 2 ; return 1
        fi
    done
    log_test 1 1
    return 0
}

test_case4 ()
{
    local -a chars=()
    local code ca cb s q restored

    for ((code=32; code<=126; code++)) ; do
        printf -v ca "\\$(printf '%03o' "$code")"
        chars+=("$ca")
    done

    # 所有可打印 ASCII 两字节组合都必须能经 %q 往返。
    for ca in "${chars[@]}" ; do
        for cb in "${chars[@]}" ; do
            s=$ca$cb
            printf -v q '%q' "$s"
            restored=
            eval -- "restored=$q"
            if [[ "$restored" != "$s" ]] ; then
                printf '  FAIL pair: s=%q q=%q restored=%q\n' \
                    "$s" "$q" "$restored" >&2
                log_test 0 1 ; return 1
            fi
        done
    done
    log_test 1 1
    return 0
}

test_case5 ()
{
    local code ch q restored

    # C1 控制字符是 UTF-8 两字节字符，也必须被 %q 转义，不能原样通过。
    for ((code=0x80; code<=0x9f; code++)) ; do
        printf -v ch "\\u$(printf '%04x' "$code")"
        printf -v q '%q' "$ch"
        restored=
        eval -- "restored=$q"
        if [[ "$q" == "$ch" || "$restored" != "$ch" ]] ; then
            printf '  FAIL C1: code=%04x ch=%q q=%q restored=%q\n' \
                "$code" "$ch" "$q" "$restored" >&2
            log_test 0 1 ; return 1
        fi
    done
    log_test 1 1
    return 0
}

eval -- "$(AS_RUN_TEST_CASES)"


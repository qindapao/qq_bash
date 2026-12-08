#!/usr/bin/env bash
#
# Bash 5.4 release check: @Q must remain a strict, reusable quoted form.
#
# The x .s delete fast path depends on:
#   - scalar ${v@Q} being exactly '...' or $'...'
#   - ${a[*]@Q} using one space between quoted tokens under the default IFS
#   - the quoted form round-tripping through eval/declare
#   - " SP Q(t) SP " only matching at a token boundary
#
# Run with the target Bash after 5.4 is released:
#   bash test/bash/test_bash_atq_form.sh
#
# Do not treat a devel result as a stable contract.

. ../libs/test_utils.sh

is_strict_quoted ()
{
    local q=$1
    [[ "$q" =~ ^\'.*\'$ || "$q" =~ ^\$\'.*\'$ ]]
}

test_case1 ()
{
    local n=0 s q restored
    local -a values=(
        'abc'
        'a b'
        ''
        '*'
        '{a}'
        "a'b"
        'a"b'
        'a\b'
        'a]b'
        'a$b'
        'a%b'
        $'a\nb'
        $'a\tb'
        $'\001'
    )

    for s in "${values[@]}"; do
        ((n++))
        q=${s@Q}
        if ! is_strict_quoted "$q"; then
            printf '  FAIL @Q form: %s -> %s\n' "${s@Q}" "${q@Q}" >&2
            log_test 0 "$n"; return 1
        fi

        restored=
        eval "restored=$q"
        if [[ "$restored" != "$s" ]]; then
            printf '  FAIL @Q roundtrip: %s -> %s\n' "${s@Q}" "${restored@Q}" >&2
            log_test 0 "$n"; return 1
        fi
        log_test 1 "$n"
    done
    return 0
}

test_case2 ()
{
    local -a arr=('a b' '*' "q'uote" '' $'line\nbreak')
    local q expected
    local -a got=()
    expected=''
    local i
    for i in "${!arr[@]}"; do
        expected+="${arr[i]@Q} "
    done
    expected=${expected% }

    q=${arr[*]@Q}
    if [[ "$q" != "$expected" ]]; then
        printf '  FAIL array @Q join: got=%s want=%s\n' "${q@Q}" "${expected@Q}" >&2
        log_test 0 1; return 1
    fi

    declare -a "got=($q)"
    if ! assert_array 'a' got arr; then
        printf '  FAIL array @Q roundtrip: %s\n' "${q@Q}" >&2
        log_test 0 2; return 1
    fi
    log_test 1 1
    log_test 1 2
    return 0
}

test_case3 ()
{
    # Boundary check used by x_delete: Q(t) is a complete quoted token.
    local -a tokens=('a' 'a b' "q'uote" $'line\nbreak' 'z')
    local s=' ' q target expected i
    for q in "${tokens[@]}"; do
        s+="${q@Q} "
    done

    target=${tokens[2]@Q}
    # Keep the spaces outside the quoted expansion, matching x_delete:
    #   ${s/ "$target" / }
    s=${s/ "$target" / }
    s=${s# } s=${s% }

    expected=''
    for i in 0 1 3 4; do
        expected+="${tokens[i]@Q} "
    done
    expected=${expected% }

    if [[ "$s" != "$expected" ]]; then
        printf '  FAIL boundary removal: got=%s want=%s\n' "${s@Q}" "${expected@Q}" >&2
        log_test 0 1; return 1
    fi
    log_test 1 1
    return 0
}

eval -- "$(AS_RUN_TEST_CASES)"

#!/usr/bin/env bash

. ../../src/bashlib/var.sh
. ../libs/test_utils.sh

test_case1 ()
{
    local bitmap=$((2#1111111))
    local a b c

    var_bitmap_unpack "$bitmap" a:0 b:1 c:2

    if  [[ "$a" == 1 ]] &&
        [[ "$b" == 1 ]] &&
        [[ "$c" == 1 ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    local bitmap=$((2#0101110))

    var_bitmap_unpack "$bitmap" a:0 b:4 c:6 d:2 e:1
    if  [[ "$a" == 0 ]] &&
        [[ "$b" == 0 ]] &&
        [[ "$c" == 0 ]] &&
        [[ "$d" == 1 ]] &&
        [[ "$e" == 1 ]] ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi
}

var_test_check ()
{
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        return 0
    fi
    printf 'FAIL: %s\nwant=<%q>\ngot =<%q>\n' "$label" "$want" "$got" >&2
    return 1
}

var_test_expect_fail ()
{
    local label=$1
    shift
    if ( "$@" ) 2>/dev/null ; then
        printf 'FAIL: %s expected failure\n' "$label" >&2
        return 1
    fi
    return 0
}

test_case2_var_attr ()
{
    local failed=0
    local empty='' scalar='value'
    local -r ro=7
    local -i iv=42
    local -a idx_uninit idx_empty=() idx_full=(x y)
    local -A map_uninit map_empty=() map_full=([k]=v)

    unset no_such

    var_attr no_such
    var_test_check 'unset attr' '?' "$REPLY" || failed=1
    var_attr empty
    var_test_check 'empty scalar attr' '-' "$REPLY" || failed=1
    var_attr scalar
    var_test_check 'scalar attr' '-' "$REPLY" || failed=1
    var_attr ro
    var_test_check 'readonly scalar attr' 'r' "$REPLY" || failed=1
    var_attr iv
    var_test_check 'integer scalar attr' 'i' "$REPLY" || failed=1
    var_attr idx_uninit
    var_test_check 'uninitialized indexed attr' 'a' "$REPLY" || failed=1
    var_attr idx_empty
    var_test_check 'empty indexed attr' 'a' "$REPLY" || failed=1
    var_attr idx_full
    var_test_check 'indexed attr' 'a' "$REPLY" || failed=1
    var_attr map_uninit
    var_test_check 'uninitialized assoc attr' 'A' "$REPLY" || failed=1
    var_attr map_empty
    var_test_check 'empty assoc attr' 'A' "$REPLY" || failed=1
    var_attr map_full
    var_test_check 'assoc attr' 'A' "$REPLY" || failed=1

    ( set -u; unset no_such; var_attr no_such; [[ "$REPLY" == '?' ]] ) ||
        { printf 'FAIL: nounset unset attr\n' >&2; failed=1 ; }

    if ((failed)) ; then
        log_test 0 2
        return 1
    fi
    log_test 1 2
}

test_case3_var_str_to_str ()
{
    local failed=0
    local empty='' scalar='hello'
    local -r ro='fixed'
    local -i iv=42
    local s=$'line one\nline two'

    var_str_to_str scalar
    var_test_check 'scalar single line' 'scalar(-) = hello' "$REPLY" || failed=1
    var_str_to_str empty
    var_test_check 'scalar empty' 'empty(-) = ' "$REPLY" || failed=1
    var_str_to_str s
    var_test_check 'scalar multiline' \
        $'s(-) = line one\n      |line two' "$REPLY" || failed=1
    var_str_to_str ro
    var_test_check 'readonly scalar' 'ro(r) = fixed' "$REPLY" || failed=1
    var_str_to_str iv
    var_test_check 'integer scalar' 'iv(i) = 42' "$REPLY" || failed=1

    local -a arr=()
    local -A map=()
    var_test_expect_fail 'str rejects array' var_str_to_str arr || failed=1
    var_test_expect_fail 'str rejects assoc' var_str_to_str map || failed=1
    var_test_expect_fail 'str rejects unset' var_str_to_str no_such || failed=1

    if ((failed)) ; then
        log_test 0 3
        return 1
    fi
    log_test 1 3
}

test_case4_var_arr_to_str ()
{
    local failed=0
    local -a arr=()
    local -a empty=()
    local -A map=()
    local scalar=value

    arr[0]='zero'
    arr[2]=$'two one\ntwo two'
    arr[5]='five'

    var_arr_to_str arr
    var_test_check 'array holes and multiline' \
        $'arr(a):\n    [0] = zero\n    [2] = two one\n         |two two\n    [5] = five' \
        "$REPLY" || failed=1

    var_arr_to_str empty
    var_test_check 'empty array header' 'empty(a):' "$REPLY" || failed=1

    var_test_expect_fail 'array rejects assoc' var_arr_to_str map || failed=1
    var_test_expect_fail 'array rejects scalar' var_arr_to_str scalar || failed=1
    var_test_expect_fail 'array rejects unset' var_arr_to_str no_such || failed=1

    if ((failed)) ; then
        log_test 0 4
        return 1
    fi
    log_test 1 4
}

test_case5_var_assoc_to_str ()
{
    local failed=0
    local -A m1=([plain]='single')
    local -A m2=([key]=$'line1\nline2')
    local -A m3=([$'key\nline']='single')
    local -A m4=([$'key\nline']=$'line1\nline2')
    local -A bitmap_map=([c]=3 [a]=1 [b]=2)
    local -A empty=()
    local -A mixed=()
    local -a idx=()
    local scalar=value

    mixed[plain]='single'
    mixed['multi-value']=$'v1\nv2'
    mixed[$'key\nline']='single'
    mixed[$'key\nline2']=$'v1\nv2'

    var_assoc_to_str m1
    var_test_check 'assoc single key and value' \
        $'m1(A):\n    [plain] => single' "$REPLY" || failed=1

    var_assoc_to_str m2
    var_test_check 'assoc multiline value' \
        $'m2(A):\n    [key] => line1\n            |line2' "$REPLY" || failed=1

    var_assoc_to_str m3
    var_test_check 'assoc multiline key' \
        $'m3(A):\n    [key\n    |line] => single' "$REPLY" || failed=1

    var_assoc_to_str m4
    var_test_check 'assoc multiline key and value' \
        $'m4(A):\n    [key\n    |line] => line1\n             |line2' "$REPLY" || failed=1

    var_assoc_to_str m1 '' 4 2
    var_test_check 'assoc no header' '    [plain] => single' "$REPLY" || failed=1

    var_assoc_to_str m1 '' 4 16
    var_test_check 'assoc keys only with header' \
        $'m1(A):\n    [plain]' "$REPLY" || failed=1

    var_assoc_to_str m1 '' 4 1
    var_test_check 'assoc bit0 reserved does not add header' \
        '    [plain]' "$REPLY" || failed=1

    var_assoc_to_str m1 '' 4 0
    var_test_check 'assoc no header keys only' '    [plain]' "$REPLY" || failed=1

    var_assoc_to_str bitmap_map '' 4 26
    var_test_check 'assoc sorted values' \
        $'bitmap_map(A):\n    [a] => 1\n    [b] => 2\n    [c] => 3' \
        "$REPLY" || failed=1

    var_assoc_to_str bitmap_map '' 4 10
    var_test_check 'assoc sorted values without header' \
        $'    [a] => 1\n    [b] => 2\n    [c] => 3' "$REPLY" || failed=1

    var_assoc_to_str bitmap_map '' 4 24
    var_test_check 'assoc sorted keys with header' \
        $'bitmap_map(A):\n    [a]\n    [b]\n    [c]' "$REPLY" || failed=1

    var_assoc_to_str bitmap_map '' 4 8
    var_test_check 'assoc sorted keys without header' \
        $'    [a]\n    [b]\n    [c]' "$REPLY" || failed=1

    var_assoc_to_str bitmap_map '' 2 26
    var_test_check 'assoc custom indent' \
        $'bitmap_map(A):\n  [a] => 1\n  [b] => 2\n  [c] => 3' \
        "$REPLY" || failed=1

    var_assoc_to_str bitmap_map '' 4 26 b
    var_test_check 'assoc exclude key' \
        $'bitmap_map(A):\n    [a] => 1\n    [c] => 3' "$REPLY" || failed=1

    var_assoc_to_str empty
    var_test_check 'empty assoc header' 'empty(A):' "$REPLY" || failed=1
    var_assoc_to_str empty '' 4 2
    var_test_check 'empty assoc no header no output' '' "$REPLY" || failed=1

    var_assoc_to_str mixed '' 4 26
    var_test_check 'assoc mixed single and multiline' \
        $'mixed(A):\n    [key\n    |line] => single\n    [key\n    |line2] => v1\n              |v2\n    [multi-value] => v1\n                    |v2\n    [plain] => single' \
        "$REPLY" || failed=1

    var_test_expect_fail 'assoc rejects array' var_assoc_to_str idx || failed=1
    var_test_expect_fail 'assoc rejects scalar' var_assoc_to_str scalar || failed=1
    var_test_expect_fail 'assoc rejects unset' var_assoc_to_str no_such || failed=1

    if ((failed)) ; then
        log_test 0 5
        return 1
    fi
    log_test 1 5
}

test_case6_var_to_str_wrapper ()
{
    local failed=0
    local scalar=hello
    local -a arr=()
    local -A m1=([plain]='single')
    local -A map=([key]='value')
    unset no_such

    arr[0]='zero'
    arr[2]=$'two one\ntwo two'

    var_to_str scalar
    var_test_check 'wrapper scalar' 'scalar(-) = hello' "$REPLY" || failed=1
    var_to_str scalar x
    var_test_check 'wrapper uses supplied attrs' 'scalar(x) = hello' \
        "$REPLY" || failed=1
    var_to_str arr
    var_test_check 'wrapper array' \
        $'arr(a):\n    [0] = zero\n    [2] = two one\n         |two two' \
        "$REPLY" || failed=1
    var_to_str map
    var_test_check 'wrapper assoc' $'map(A):\n    [key] => value' \
        "$REPLY" || failed=1
    var_to_str m1 '' 2 26
    var_test_check 'wrapper forwards indent and bitmap' \
        $'m1(A):\n  [plain] => single' "$REPLY" || failed=1
    var_to_str m1 A 2 26
    var_test_check 'wrapper forwards supplied attrs, indent, and bitmap' \
        $'m1(A):\n  [plain] => single' "$REPLY" || failed=1

    local rc
    var_to_str no_such ; rc=$?
    var_test_check 'wrapper unset reply' 'no_such(?) = <unset>' "$REPLY" || failed=1
    var_test_check 'wrapper unset status' 0 "$rc" || failed=1

    var_to_str 'bad-name' ; rc=$?
    var_test_check 'wrapper invalid name reply' \
        'bad-name(?) = <var name error>' "$REPLY" || failed=1
    var_test_check 'wrapper invalid name status' 1 "$rc" || failed=1

    ( set -u
      var_to_str scalar
      [[ "$REPLY" == 'scalar(-) = hello' ]] || exit 1
      var_to_str arr
      [[ "$REPLY" == 'arr(a):'* ]] || exit 1
      var_to_str map
      [[ "$REPLY" == 'map(A):'* ]] || exit 1
    ) || { printf 'FAIL: wrapper nounset dispatch\n' >&2; failed=1 ; }

    if ((failed)) ; then
        log_test 0 6
        return 1
    fi
    log_test 1 6
}

eval -- "$(AS_RUN_TEST_CASES)"


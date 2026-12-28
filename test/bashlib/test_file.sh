#!/usr/bin/env bash
# file_list / file_merge 行为测试。

. ../../src/bashlib/file.sh >/dev/null

FAILS=0

check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %s\n' "$label"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: want=<%q> got=<%q>\n' "$label" "$want" "$got"
    fi
}

expect_fail () {
    local label=$1 needle=$2
    shift 2
    local err rc
    err=$("$@" 2>&1 >/dev/null) ; rc=$?
    if ((rc == 0)) ; then
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: expected failure, got success\n' "$label"
    elif [[ -n "$needle" && "$err" != *"$needle"* ]] ; then
        FAILS=$((FAILS + 1))
        printf '  FAIL %s: stderr missing %q; got %q\n' \
            "$label" "$needle" "$err"
    else
        printf '  ok   %s\n' "$label"
    fi
}

check_file () {
    local label=$1 want_file=$2 got_file=$3
    if cmp -s -- "$want_file" "$got_file" ; then
        check "$label" 0 0
    else
        check "$label" 0 1
    fi
}

test_cb_ifs_seen=
test_cb_ifs () {
    test_cb_ifs_seen=$IFS
    cat "$1"
}

tmpdir=$(mktemp -d) || {
    echo 'FAIL: mktemp failed' >&2
    exit 1
}
old_pwd=$PWD
cd "$tmpdir" || exit 1

printf 'b\na\na\n' > one.txt
printf 'c\n' > two.txt
printf 'same\n' > same.txt

# ---------------------------------------------------------------------------
# file_list：直接文件、glob、顺序和空匹配。
# ---------------------------------------------------------------------------
# 按 §8.4，输出数组使用 w_ 前缀，由调用方保证不与函数内部临时数组同名。
declare -a w_file_list__files=()
file_list -o w_file_list__files -f one.txt
check 'file_list explicit length' 1 "${#w_file_list__files[@]}"
check 'file_list explicit value' one.txt "${w_file_list__files[0]}"

file_list -o w_file_list__files -g '*.txt'
check 'file_list glob length' 3 "${#w_file_list__files[@]}"
check 'file_list glob sorted [0]' one.txt "${w_file_list__files[0]}"
check 'file_list glob sorted [1]' same.txt "${w_file_list__files[1]}"
check 'file_list glob sorted [2]' two.txt "${w_file_list__files[2]}"

file_list -o w_file_list__files -f two.txt -g 'o*.txt'
check 'file_list explicit before glob length' 2 "${#w_file_list__files[@]}"
check 'file_list explicit before glob [0]' two.txt "${w_file_list__files[0]}"
check 'file_list explicit before glob [1]' one.txt "${w_file_list__files[1]}"

# 无匹配时不能把模式字面量加入结果；同时恢复 nullglob 状态。
save_nullglob=0
shopt -q nullglob && save_nullglob=1
shopt -u nullglob
file_list -o w_file_list__files -g 'missing*'
check 'file_list no match length' 0 "${#w_file_list__files[@]}"
if shopt -q nullglob ; then
    check 'file_list restores nullglob off' 0 1
else
    check 'file_list restores nullglob off' 0 0
fi

shopt -s nullglob
file_list -o w_file_list__files -g 'missing*'
if shopt -q nullglob ; then
    check 'file_list preserves nullglob on' 0 0
else
    check 'file_list preserves nullglob on' 0 1
fi
((save_nullglob)) || shopt -u nullglob

: > 'space file.txt'
file_list -o w_file_list__files -g 'space *.txt'
check 'file_list glob with space length' 1 "${#w_file_list__files[@]}"
check 'file_list glob with space value' 'space file.txt' "${w_file_list__files[0]}"

expect_fail 'file_list requires output array' 'OUT_ARRAY required' \
    file_list -f one.txt

# ---------------------------------------------------------------------------
# file_merge：无回调、回调、输出与输入同路径、失败清理。
# ---------------------------------------------------------------------------
printf 'b\na\na\nc\n' > expected_merged
file_merge -o merged.txt -f one.txt -f two.txt
check_file 'file_merge concatenates inputs' expected_merged merged.txt

printf 'x\n' > a.in
printf 'y\n' > b.in
printf 'c\nx\ny\n' > expected_glob_merge
file_merge -o glob_merge.txt -f two.txt -g '*.in'
check_file 'file_merge explicit before glob' expected_glob_merge glob_merge.txt

printf 'z\n' > 'a b.in'
printf 'z\n' > expected_space_merge
file_merge -o space_merge.txt -g 'a *.in'
check_file 'file_merge glob with space' expected_space_merge space_merge.txt

printf 'b\na\na\n' > expected_one
save_nullglob=0
shopt -q nullglob && save_nullglob=1
shopt -u nullglob
file_merge -o no_glob_match.txt -f one.txt -g 'missing*'
check_file 'file_merge no match keeps explicit files' expected_one no_glob_match.txt
if shopt -q nullglob ; then
    check 'file_merge restores nullglob off' 0 1
else
    check 'file_merge restores nullglob off' 0 0
fi

shopt -s nullglob
file_merge -o no_glob_match2.txt -f one.txt -g 'missing*'
if shopt -q nullglob ; then
    check 'file_merge preserves nullglob on' 0 0
else
    check 'file_merge preserves nullglob on' 0 1
fi
((save_nullglob)) || shopt -u nullglob

printf 'a\nb\nc\n' > expected_sorted
file_merge -o sorted.txt -f one.txt -f two.txt -c "'sort' '-u'"
check_file 'file_merge runs Q-string callback' expected_sorted sorted.txt

printf 'a\nB\nc\n' > expected_callbacks
file_merge -o callbacks.txt -f one.txt -f two.txt \
    -c "'sort' '-u'" -c "'sed' 's/b/B/'"
check_file 'file_merge runs callbacks in order' expected_callbacks callbacks.txt

printf 'b\na\na\n' > expected_ifs_callback
file_merge -o ifs_callback.txt -f one.txt -c "'test_cb_ifs'"
check_file 'file_merge function callback content' expected_ifs_callback ifs_callback.txt
check 'file_merge callback sees caller IFS' "$IFS" "$test_cb_ifs_seen"

printf 'c\n' > expected_tail
file_merge -o tail.txt -f one.txt -f two.txt -c "'tail' '-n' '1'"
check_file 'file_merge merges before callbacks' expected_tail tail.txt

printf 'same\n' > same_expected
file_merge -o same.txt -f same.txt
check_file 'file_merge handles output equal to input' same_expected same.txt

expect_fail 'file_merge requires output file' 'OUT_FILE required' \
    file_merge -f one.txt
expect_fail 'file_merge requires input files' 'no input files' \
    file_merge -o empty.txt
expect_fail 'file_merge rejects unknown option' 'unknown option -z' \
    file_merge -o empty.txt -z

cd "$old_pwd" || exit 1
rm -rf -- "$tmpdir"

if ((FAILS)) ; then
    printf '%d assertion(s) failed\n' "$FAILS" >&2
    exit 1
fi
echo 'PASS: file_list and file_merge tests'

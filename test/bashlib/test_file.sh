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
test_cb_flags_seen=
test_cb_ifs () {
    test_cb_ifs_seen=$IFS
    test_cb_flags_seen=$-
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

file_list -o w_file_list__files -g '@(one|two).txt'
check 'file_list raw extglob length' 2 "${#w_file_list__files[@]}"
check 'file_list raw extglob [0]' one.txt "${w_file_list__files[0]}"
check 'file_list raw extglob [1]' two.txt "${w_file_list__files[1]}"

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

# 模板里的变量段必须按字面处理；literal 段可手写 extglob。
special_dir='dir[1] *'
competing_dir='dir1 *'
mkdir -p -- "$special_dir" "$competing_dir"
printf 'a\n' > "$special_dir/a.txt"
printf 'b\n' > "$special_dir/b.md"
: > "$competing_dir/a.txt"
template="${special_dir@Q}/@(*.txt|*.md)"
file_list -o w_file_list__files -G "$template"
check 'file_list template glob chars length' 2 "${#w_file_list__files[@]}"
check 'file_list template glob chars [0]' "$special_dir/a.txt" "${w_file_list__files[0]}"
check 'file_list template glob chars [1]' "$special_dir/b.md" "${w_file_list__files[1]}"

# Q 保护变量后，变量里的命令替换不能执行。
evil_dir='evil$(touch pwned)'
mkdir -p -- "$evil_dir"
: > "$evil_dir/a.txt"
template="${evil_dir@Q}/@(*.txt)"
file_list -o w_file_list__files -G "$template"
check 'file_list template Q injection length' 1 "${#w_file_list__files[@]}"
check 'file_list template Q injection value' "$evil_dir/a.txt" "${w_file_list__files[0]}"
if [[ -e pwned ]] ; then
    check 'file_list template Q injection blocked' 0 1
else
    check 'file_list template Q injection blocked' 0 0
fi

# tilde 只对模板里的字面量生效。
mkdir -p home
: > home/h1.txt
: > home/h2.txt
save_home=$HOME
HOME=$tmpdir/home
file_list -o w_file_list__files -G '~/h*.txt'
check 'file_list template tilde length' 2 "${#w_file_list__files[@]}"
check 'file_list template tilde [0]' "$tmpdir/home/h1.txt" "${w_file_list__files[0]}"
check 'file_list template tilde [1]' "$tmpdir/home/h2.txt" "${w_file_list__files[1]}"
HOME=$save_home

# 模板强制开启 brace expansion，并恢复调用方状态。
save_brace=0
[[ $- == *B* ]] && save_brace=1
set +B
file_list -o w_file_list__files -G '{one,two}.*'
check 'file_list template brace length' 2 "${#w_file_list__files[@]}"
check 'file_list template brace [0]' one.txt "${w_file_list__files[0]}"
check 'file_list template brace [1]' two.txt "${w_file_list__files[1]}"
if [[ $- == *B* ]] ; then
    check 'file_list template restores brace off' 0 1
else
    check 'file_list template restores brace off' 0 0
fi
((save_brace)) && set -B || set +B

# Q 保护的变量中的大括号仍按字面量处理。
brace_dir='{braces}'
mkdir -p -- "$brace_dir"
: > "$brace_dir/a.txt"
template="${brace_dir@Q}/@(*.txt)"
file_list -o w_file_list__files -G "$template"
check 'file_list template Q brace length' 1 "${#w_file_list__files[@]}"
check 'file_list template Q brace value' "$brace_dir/a.txt" "${w_file_list__files[0]}"

# f、g、G 三段按固定顺序拼接。
file_list -o w_file_list__files -f two.txt -g 'one.txt' \
    -G "${special_dir@Q}/@(*.txt)"
check 'file_list input section order length' 3 "${#w_file_list__files[@]}"
check 'file_list input section order [0]' two.txt "${w_file_list__files[0]}"
check 'file_list input section order [1]' one.txt "${w_file_list__files[1]}"
check 'file_list input section order [2]' "$special_dir/a.txt" "${w_file_list__files[2]}"

# 默认过滤不存在路径和目录；-s 额外过滤空文件。
: > empty.file
file_list -o w_file_list__files -f one.txt -f missing.file -f empty.file
rc=$?
check 'file_list filters missing length' 2 "${#w_file_list__files[@]}"
check 'file_list filters missing [0]' one.txt "${w_file_list__files[0]}"
check 'file_list filters missing [1]' empty.file "${w_file_list__files[1]}"
check 'file_list returns success when result nonempty' 0 "$rc"

file_list -o w_file_list__files -s -f one.txt -f empty.file
rc=$?
check 'file_list -s filters empty length' 1 "${#w_file_list__files[@]}"
check 'file_list -s filters empty value' one.txt "${w_file_list__files[0]}"
check 'file_list -s returns success with nonempty result' 0 "$rc"

file_list -o w_file_list__files -f "$special_dir" -f one.txt
check 'file_list filters directory length' 1 "${#w_file_list__files[@]}"
check 'file_list filters directory value' one.txt "${w_file_list__files[0]}"

file_list -o w_file_list__files -f missing.file
rc=$?
check 'file_list all missing length' 0 "${#w_file_list__files[@]}"
check 'file_list returns 1 when result empty' 1 "$rc"

file_list -o w_file_list__files -s -f empty.file
rc=$?
check 'file_list -s all empty length' 0 "${#w_file_list__files[@]}"
check 'file_list -s returns 1 when result empty' 1 "$rc"

file_list -o w_file_list__files
rc=$?
check 'file_list no input length' 0 "${#w_file_list__files[@]}"
check 'file_list no input returns 1' 1 "$rc"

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

printf 'a\nb\n' > expected_template_merge
file_merge -o template_merge.txt -G "${special_dir@Q}/@(*.txt|*.md)"
check_file 'file_merge template inputs' expected_template_merge template_merge.txt

save_brace=0
[[ $- == *B* ]] && save_brace=1
set +B
file_merge -o template_callback.txt -G 'one.txt' -c "'test_cb_ifs'"
check 'file_merge template callback sees caller brace off' 0 \
    "$([[ "$test_cb_flags_seen" == *B* ]] && echo 1 || echo 0)"
((save_brace)) && set -B || set +B

file_merge -o brace_merge.txt -G '{one,two}.*'
check_file 'file_merge template brace' expected_merged brace_merge.txt

printf 'b\na\na\n' > expected_one
file_merge -o filtered_merge.txt -f one.txt -f missing.file -f empty.file
check_file 'file_merge filters missing and keeps empty' \
    expected_one filtered_merge.txt

file_merge -o directory_filtered.txt -f "$special_dir" -f one.txt
check_file 'file_merge filters directory' expected_one directory_filtered.txt

: > expected_empty_merge
file_merge -o empty_merge.txt -f empty.file
rc=$?
check_file 'file_merge keeps empty inputs' expected_empty_merge empty_merge.txt
check 'file_merge returns success with empty input' 0 "$rc"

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
expect_fail 'file_merge filters all missing inputs' 'no input files' \
    file_merge -o empty.txt -f missing.file
expect_fail 'file_merge rejects unknown option' 'unknown option -z' \
    file_merge -o empty.txt -z
expect_fail 'file_merge rejects file_list-only -s' 'unknown option -s' \
    file_merge -o empty.txt -s -f one.txt

# ---------------------------------------------------------------------------
# file_cat：无 fork 文本拼接，只接受普通文件。
# ---------------------------------------------------------------------------
printf 'a\nb' > cat_one.txt
printf 'c\n' > cat_two.txt
printf 'a\nb' > expected_cat_one
printf 'a\nbc\n' > expected_cat_two

file_cat cat_one.txt > cat_one_out.txt
check_file 'file_cat preserves missing trailing newline' \
    expected_cat_one cat_one_out.txt

file_cat cat_one.txt cat_two.txt > cat_two_out.txt
check_file 'file_cat concatenates files' expected_cat_two cat_two_out.txt

printf 'a\0b\n\377\0\0' > cat_binary.bin
file_cat cat_binary.bin > cat_binary_out.bin
check_file 'file_cat preserves arbitrary bytes' cat_binary.bin cat_binary_out.bin

: > cat_empty.txt
: > expected_cat_empty
file_cat cat_empty.txt > cat_empty_out.txt
check_file 'file_cat empty file' expected_cat_empty cat_empty_out.txt

expect_fail 'file_cat rejects missing file' 'Not a readable regular file' \
    file_cat missing.txt
expect_fail 'file_cat rejects directory' 'Not a readable regular file' \
    file_cat "$tmpdir"

cd "$old_pwd" || exit 1
rm -rf -- "$tmpdir"

if ((FAILS)) ; then
    printf '%d assertion(s) failed\n' "$FAILS" >&2
    exit 1
fi
echo 'PASS: file_list, file_merge and file_cat tests'

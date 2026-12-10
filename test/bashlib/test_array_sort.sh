#!/usr/bin/env bash
# array_sort 与 LC_ALL=C sort -z 的排序一致性：
# 小数组走插入排序，大数组走外部 sort；两条路径必须给出完全相同的结果。

. ../../src/bashlib/array.sh

FAILS=0

check_same () {
    local label=$1
    local -n _cs_a=$2 _cs_b=$3
    local -i i
    if (( ${#_cs_a[@]} != ${#_cs_b[@]} )) ; then
        printf 'FAIL %s: length %d != %d\n' \
            "$label" "${#_cs_a[@]}" "${#_cs_b[@]}"
        FAILS=$((FAILS + 1))
        return 1
    fi
    for i in "${!_cs_b[@]}" ; do
        if [[ "${_cs_a[i]}" != "${_cs_b[i]}" ]] ; then
            printf 'FAIL %s: [%d] %q != %q\n' \
                "$label" "$i" "${_cs_a[i]}" "${_cs_b[i]}"
            FAILS=$((FAILS + 1))
            return 1
        fi
    done
    printf '  ok   %s\n' "$label"
}

sort_expected () {
    local -n _se_src=$1 _se_dst=$2
    local _se_tmp
    _se_tmp=$(mktemp "${TMPDIR:-/tmp}/array_sort_test.XXXXXX") || return 1
    printf '%s\0' "${_se_src[@]}" | LC_ALL=C sort -z > "$_se_tmp" || {
        rm -f -- "$_se_tmp"
        return 1
    }
    mapfile -t -d '' _se_dst < "$_se_tmp"
    rm -f -- "$_se_tmp"
    return 0
}

# 小数组：空串、空白、控制字符、标点、UTF-8、无效 UTF-8 字节。
base=(
    '' 'a' 'A' '0' '9' ' ' '  ' $'\t' $'\n' '!'
    '$' '{' '~' '中' $'\001' $'\037' $'\177' $'\377'
)
small=("${base[@]}")
expected=()
sort_expected small expected || { echo 'FAIL: sort setup' ; exit 1 ; }
array_sort small
check_same 'insertion vs sort -z' small expected

# 大数组：超过 ARRAY_SORT_EXTERNAL_THRESHOLD，强制走外部 sort。
large=()
for i in {0..199} ; do
    large+=("${base[i % ${#base[@]}]}_$i")
done
expected=()
sort_expected large expected || { echo 'FAIL: sort setup' ; exit 1 ; }
array_sort large
check_same 'external vs sort -z' large expected

if ((FAILS)); then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: array_sort matches C sort'

#!/usr/bin/env bash
# Focused x_delete regression tests: subtree cleanup, array index handling,
# complex object keys, empty containers, missing paths and dirty-key checks.

. ../../src/bashlib/x.sh
. ../../src/bashlib/xe.sh
. ../libs/test_utils.sh

FAILS=0
check ()
{
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %-42s %s\n' "$label" "$got"
    else
        printf '  FAIL %-42s want=%q got=%q\n' "$label" "$want" "$got"
        FAILS=$((FAILS + 1))
    fi
}

# Normalize physical ids before comparing; also assert that the original
# associative array has no unreachable (dirty) keys left behind.
assert_tree ()
{
    local actual=$1 expected=$2
    local -A actual_norm=() expected_norm=()
    local -n actual_ref=$actual

    x_id_rebuild "$actual" actual_norm
    x_id_rebuild "$expected" expected_norm

    if ! x_equals actual_norm expected_norm ; then
        check "$actual vs $expected" 'same' 'different'
        return
    fi

    if (( ${#actual_ref[@]} != ${#expected_norm[@]} )) ; then
        check "$actual dirty key count" "${#expected_norm[@]}" "${#actual_ref[@]}"
        return
    fi

    check "$actual clean" '1' '1'
}

# ---------------------------------------------------------------------------
# 1. Delete an object subtree with complex keys
# ---------------------------------------------------------------------------
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"

x_insert T "{a b}$X{c d}$X" v1
x_insert T "{a b}$X{e f}$X" v2
x_insert T "{keep}$X" v3
x_insert T "{arr}$X" "$X_VALUE_NULL_ARR"
x_insert T "{arr}$X[0]$X{k}$X" v4
x_insert T "{arr}$X[1]$X" v5

x_insert E "{keep}$X" v3
x_insert E "{arr}$X" "$X_VALUE_NULL_ARR"
x_insert E "{arr}$X[0]$X{k}$X" v4
x_insert E "{arr}$X[1]$X" v5

x_delete T "{a b}$X"
assert_tree T E

# ---------------------------------------------------------------------------
# 2. Delete a middle array element and keep the remaining logical indexes
# ---------------------------------------------------------------------------
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"
x_insert T "{arr}$X[0]$X" a
x_insert T "{arr}$X[1]$X" b
x_insert T "{arr}$X[2]$X" c
x_insert E "{arr}$X[0]$X" a
x_insert E "{arr}$X[1]$X" c
x_delete T "{arr}$X[1]$X"
assert_tree T E

# ---------------------------------------------------------------------------
# 3. Delete an array element containing a nested object
# ---------------------------------------------------------------------------
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"
x_insert T "{arr}$X[0]$X{k}$X" keep
x_insert T "{arr}$X[1]$X{x}$X" 1
x_insert T "{arr}$X[1]$X{y}$X" 2
x_insert T "{arr}$X[2]$X" tail
x_insert E "{arr}$X[0]$X{k}$X" keep
x_insert E "{arr}$X[1]$X" tail
x_delete T "{arr}$X[1]$X"
assert_tree T E

# ---------------------------------------------------------------------------
# 4. Delete with a negative array index
# ---------------------------------------------------------------------------
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"
x_insert T "{arr}$X[0]$X" a
x_insert T "{arr}$X[1]$X" b
x_insert T "{arr}$X[2]$X" c
x_insert E "{arr}$X[0]$X" a
x_insert E "{arr}$X[1]$X" b
x_delete T "{arr}$X[-1]$X"
assert_tree T E

# ---------------------------------------------------------------------------
# 5. Delete the last element of a single-element array
# ---------------------------------------------------------------------------
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"
x_insert T "{arr}$X[0]$X" only
x_insert E "{arr}$X" "$X_VALUE_NULL_ARR"
x_delete T "{arr}$X[0]$X"
assert_tree T E

# ---------------------------------------------------------------------------
# 6. Delete object keys that require @Q / special characters
# ---------------------------------------------------------------------------
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"
x_insert T "{x]y}$X" v1
x_insert T "{q'uote}$X" v2
x_insert T "{star*}$X" v3
x_insert E "{star*}$X" v3
x_delete T "{x]y}$X"
x_delete T "{q'uote}$X"
assert_tree T E

# 6b. .s 是空格分隔的 @Q token；空格/换行 key 必须能精确删除。
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"
x_insert T "{a b}$X" v1
x_insert T $'{line\nbreak}$X' v2
x_insert T "{z}$X" v3
x_insert E "{z}$X" v3
x_delete T "{a b}$X"
x_delete T $'{line\nbreak}$X'
assert_tree T E

# 6c. 删除首、中、末子节点，剩余 .s 顺序不变。
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"
x_insert T "{a}$X" v1
x_insert T "{m}$X" v2
x_insert T "{z}$X" v3
x_insert E "{a}$X" v1
x_insert E "{z}$X" v3
x_delete T "{m}$X"
assert_tree T E

# ---------------------------------------------------------------------------
# 7. Delete empty object and empty array leaves
# ---------------------------------------------------------------------------
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"
x_insert T "{o}$X" "$X_VALUE_NULL_OBJ"
x_insert T "{a}$X" "$X_VALUE_NULL_ARR"
x_delete T "{o}$X"
x_delete T "{a}$X"
assert_tree T E

# ---------------------------------------------------------------------------
# 8. Delete the last child; root remains an empty object
# ---------------------------------------------------------------------------
declare -gA T=() E=()
x_init T "$X_TYPE_OBJ"
x_init E "$X_TYPE_OBJ"
x_insert T "{only}$X" v
x_delete T "{only}$X"
assert_tree T E

# ---------------------------------------------------------------------------
# 9. Missing path and out-of-range index must not mutate the tree
# ---------------------------------------------------------------------------
declare -gA T=()
x_init T "$X_TYPE_OBJ"
x_insert T "{arr}$X[0]$X" a
x_insert T "{arr}$X[1]$X" b
before=$(x_dump T '' 4)
x_delete T "{missing}$X"
after_missing=$(x_dump T '' 4)
check 'missing path unchanged' "$before" "$after_missing"

x_delete T "{arr}$X[9]$X" >/dev/null 2>&1
check 'positive out of range rc' '0' "$?"
after_oob=$(x_dump T '' 4)
check 'positive out of range unchanged' "$before" "$after_oob"

# Current behavior: all out-of-range indexes are idempotent deletes, like a
# missing key. They must not print an error or mutate the tree.
neg_err=$(x_delete T "{arr}$X[-9]$X" 2>&1)
check 'negative out of range rc' '0' "$?"
check 'negative out of range quiet' '' "$neg_err"
after_neg=$(x_dump T '' 4)
check 'negative out of range unchanged' "$before" "$after_neg"

# Invalid key must also be rejected before traversal.
x_delete T "bad" >/dev/null 2>&1
check 'null key rc' "$X_RET_ENUM_KEY_IS_NULL" "$?"
x_delete T "bad$X" >/dev/null 2>&1
check 'invalid key rc' "$X_RET_ENUM_KEY_IS_INVALID" "$?"
after_bad=$(x_dump T '' 4)
check 'invalid key unchanged' "$before" "$after_bad"

# ---------------------------------------------------------------------------
# 10. Root deletion resets the tree
# ---------------------------------------------------------------------------
declare -gA T=()
x_init T "$X_TYPE_OBJ"
x_insert T "{a}$X" 1
x_delete T "" out
check 'root delete rc' '0' "$?"
check 'root delete output count' '2' "${#out[@]}"
check 'root delete output root id' "$X_ROOT_ID" "${out[0]}"
x_get_node_type T "" path
check 'root delete leaves empty object' "$X_NODE_KIND_OBJ_EMPTY" "$?"

if (( FAILS )) ; then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: x_delete edges'


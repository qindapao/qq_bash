#!/usr/bin/env bash
# Ordered dictionary (OrderAssoc) ADT tests.

. ../../src/bashlib/adt/order_assoc.sh

FAILS=0
check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %-52s %s\n' "$label" "$got"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %-52s want=%q got=%q\n' "$label" "$want" "$got"
    fi
}

run_check () {
    local label=$1
    shift
    "$@"
    local rc=$?
    check "$label" 0 "$rc"
}

xo_init >/dev/null 2>&1
check 'xo_init' 0 "$?"

# ---------------------------------------------------------------------------
# Basic storage, ordering, update, initialization.
# ---------------------------------------------------------------------------
run_check 'born OrderAssoc' xo_obj_born_named OBJ_oa OrderAssoc
oa_handle=${OBJ_oa[$X|order]}
[[ $oa_handle == ARR_* ]] ; rc=$?
check 'born creates ARR handle' 0 "$rc"
xo_data_is_live "$oa_handle" ; rc=$?
check 'order handle is live' 0 "$rc"
declare -n oa_order=${OBJ_oa[$X|order]}
check 'initial order empty' 0 "${#oa_order[@]}"
check 'initial next' 0 "${OBJ_oa[$X|next]}"
run_check 'compact initial empty object' OrderAssoc_compact OBJ_oa
check 'initial compact order empty' 0 "${#oa_order[@]}"
check 'initial compact next' 0 "${OBJ_oa[$X|next]}"

run_check 'set a' OrderAssoc_set OBJ_oa a 1
run_check 'set b' OrderAssoc_set OBJ_oa b 2
run_check 'set c' OrderAssoc_set OBJ_oa c 3
check 'order values a b c' 'a b c' "${oa_order[*]}"
check 'order indices 0 1 2' '0 1 2' "${!oa_order[*]}"
check 'next after three inserts' 3 "${OBJ_oa[$X|next]}"
check 'value a' 1 "${OBJ_oa[a]}"
check 'value b' 2 "${OBJ_oa[b]}"
check 'value c' 3 "${OBJ_oa[c]}"
check 'index i_a' 0 "${OBJ_oa[$X|i_a]}"
check 'index i_b' 1 "${OBJ_oa[$X|i_b]}"
check 'index i_c' 2 "${OBJ_oa[$X|i_c]}"

run_check 'update b' OrderAssoc_set OBJ_oa b 22
check 'update keeps order' 'a b c' "${oa_order[*]}"
check 'update changes value' 22 "${OBJ_oa[b]}"
check 'update keeps next' 3 "${OBJ_oa[$X|next]}"
check 'update keeps i_b' 1 "${OBJ_oa[$X|i_b]}"

# print uses order, not the unordered self keys or internal bookkeeping.
print_out=$(xo_call OBJ_oa print)
print_expected="OBJ_oa ->
    [{CLS}\\u001c] => OrderAssoc
    [{SUP}\\u001c] => Base
    [{FLT}\\u001c] => 1
    [{MIX}\\u001c] => 
    [a] => 1
    [b] => 22
    [c] => 3"
check 'print preserves order and skips internals' "$print_expected" "$print_out"
print_keys=$(xo_call OBJ_oa print 0 0)
print_keys_expected="OBJ_oa ->
[{CLS}\\u001c] => OrderAssoc
[{SUP}\\u001c] => Base
[{FLT}\\u001c] => 1
[{MIX}\\u001c] => 
[a]
[b]
[c]"
check 'print can omit values' "$print_keys_expected" "$print_keys"

print_header=$(xo_call OBJ_oa print 0 $((2#10010)))
print_header_expected="OBJ_oa ->
[{CLS}\\u001c] => OrderAssoc
[{SUP}\\u001c] => Base
[{FLT}\\u001c] => 1
[{MIX}\\u001c] => 
OBJ_oa(A):
[a] => 1
[b] => 22
[c] => 3"
check 'print bit4 adds variable header' "$print_header_expected" "$print_header"

# Empty keys and reserved internal keys.
OrderAssoc_set OBJ_oa '' x 2>/dev/null ; rc=$?
check 'set empty key fails' 1 "$rc"
OrderAssoc_unset OBJ_oa '' 2>/dev/null ; rc=$?
check 'unset empty key fails' 1 "$rc"
OrderAssoc_set OBJ_oa "$X|order" x 2>/dev/null ; rc=$?
check 'set reserved order key fails' 1 "$rc"
OrderAssoc_set OBJ_oa "$X|next" x 2>/dev/null ; rc=$?
check 'set reserved next key fails' 1 "$rc"
OrderAssoc_set OBJ_oa "$X|i_a" x 2>/dev/null ; rc=$?
check 'set reserved i_ key fails' 1 "$rc"
OrderAssoc_unset OBJ_oa "$X|order" 2>/dev/null ; rc=$?
check 'unset reserved order key fails' 1 "$rc"
check 'reserved failures keep handle' "$oa_handle" "${OBJ_oa[$X|order]}"
check 'reserved failures keep next' 3 "${OBJ_oa[$X|next]}"
check 'reserved failures keep i_a' 0 "${OBJ_oa[$X|i_a]}"

# Missing delete is idempotent.
OrderAssoc_unset OBJ_oa missing ; rc=$?
check 'unset missing returns 0' 0 "$rc"
check 'unset missing keeps order' 'a b c' "${oa_order[*]}"
check 'unset missing keeps next' 3 "${OBJ_oa[$X|next]}"

# Delete and inspect sparse order state.
run_check 'unset b' OrderAssoc_unset OBJ_oa b
check 'after unset b: order values' 'a c' "${oa_order[*]}"
check 'after unset b: order indices' '0 2' "${!oa_order[*]}"
check 'after unset b: next unchanged' 3 "${OBJ_oa[$X|next]}"
[[ -z ${OBJ_oa[$X|i_b]+_} ]] ; rc=$?
check 'after unset b: i_b removed' 0 "$rc"
check 'after unset b: i_a kept' 0 "${OBJ_oa[$X|i_a]}"
check 'after unset b: i_c kept' 2 "${OBJ_oa[$X|i_c]}"

# Compact: preserve order, remove holes, remap indices, reset next.
OrderAssoc_compact OBJ_oa ; rc=$?
check 'compact rc' 0 "$rc"
check 'compact keeps handle' "$oa_handle" "${OBJ_oa[$X|order]}"
check 'compact order values' 'a c' "${oa_order[*]}"
check 'compact order indices' '0 1' "${!oa_order[*]}"
check 'compact next' 2 "${OBJ_oa[$X|next]}"
check 'compact i_a' 0 "${OBJ_oa[$X|i_a]}"
check 'compact i_c' 1 "${OBJ_oa[$X|i_c]}"
[[ -z ${OBJ_oa[$X|i_b]+_} ]] ; rc=$?
check 'compact leaves no deleted i_b' 0 "$rc"

OrderAssoc_compact OBJ_oa ; rc=$?
check 'compact is idempotent' 0 "$rc"
check 'compact idempotent order' 'a c' "${oa_order[*]}"
check 'compact idempotent next' 2 "${OBJ_oa[$X|next]}"

# Insert after compaction appends at next.
run_check 'set d after compact' OrderAssoc_set OBJ_oa d 4
check 'post-compact order' 'a c d' "${oa_order[*]}"
check 'post-compact indices' '0 1 2' "${!oa_order[*]}"
check 'post-compact next' 3 "${OBJ_oa[$X|next]}"

# ---------------------------------------------------------------------------
# Special keys (spaces, brackets, $X) are ordinary flat keys.
# ---------------------------------------------------------------------------
run_check 'born weird-key object' xo_obj_born_named OBJ_weird OrderAssoc
weird_handle=${OBJ_weird[$X|order]}
declare -n weird_order=${OBJ_weird[$X|order]}
run_check 'set space key' OrderAssoc_set OBJ_weird 'a b' 'v1'
run_check 'set bracket key' OrderAssoc_set OBJ_weird 'a]b' 'v2'
run_check 'set X key' OrderAssoc_set OBJ_weird "a${X}b" 'v3'
check 'weird order count' 3 "${#weird_order[@]}"
check 'weird value space' 'v1' "${OBJ_weird['a b']}"
check 'weird value bracket' 'v2' "${OBJ_weird['a]b']}"
check 'weird value X' 'v3' "${OBJ_weird["a${X}b"]}"
run_check 'unset X key' OrderAssoc_unset OBJ_weird "a${X}b"
[[ -z ${OBJ_weird["a${X}b"]+_} ]] ; rc=$?
check 'X key removed' 0 "$rc"
OrderAssoc_compact OBJ_weird
check 'weird compact count' 2 "${#weird_order[@]}"
check 'weird compact indices' '0 1' "${!weird_order[*]}"

# ---------------------------------------------------------------------------
# Sort: custom callbacks, object/extra args, failure atomicity, no callback.
# ---------------------------------------------------------------------------
run_check 'born sort object' xo_obj_born_named OBJ_sort OrderAssoc
sort_handle=${OBJ_sort[$X|order]}
declare -n sort_order=${OBJ_sort[$X|order]}
run_check 'sort object set c' OrderAssoc_set OBJ_sort c 30
run_check 'sort object set a' OrderAssoc_set OBJ_sort a 10
run_check 'sort object set b' OrderAssoc_set OBJ_sort b 20
run_check 'sort object unset b' OrderAssoc_unset OBJ_sort b
check 'sort pre-state order indices' '0 1' "${!sort_order[*]}"
check 'sort pre-state next' 3 "${OBJ_sort[$X|next]}"
sort_print_default=$(xo_call OBJ_sort print)
sort_print_expected="OBJ_sort ->
    [{CLS}\\u001c] => OrderAssoc
    [{SUP}\\u001c] => Base
    [{FLT}\\u001c] => 1
    [{MIX}\\u001c] => 
    [c] => 30
    [a] => 10"
check 'print keeps current order' "$sort_print_expected" "$sort_print_default"
sort_print_sorted=$(xo_call OBJ_sort print 4 10)
sort_print_sorted_expected="OBJ_sort ->
    [{CLS}\\u001c] => OrderAssoc
    [{SUP}\\u001c] => Base
    [{FLT}\\u001c] => 1
    [{MIX}\\u001c] => 
    [a] => 10
    [c] => 30"
check 'print bit3 sorts displayed keys' "$sort_print_sorted_expected" "$sort_print_sorted"
check 'print does not change order' 'c a' "${sort_order[*]}"
check 'print does not change indices' '0 1' "${!sort_order[*]}"
check 'print does not change next' 3 "${OBJ_sort[$X|next]}"
check 'print does not change i_c' 0 "${OBJ_sort[$X|i_c]}"
check 'print does not change i_a' 1 "${OBJ_sort[$X|i_a]}"

run_check 'sort with array_sort' OrderAssoc_sort OBJ_sort array_sort
check 'sort array_sort order' 'a c' "${sort_order[*]}"
check 'sort array_sort indices' '0 1' "${!sort_order[*]}"
check 'sort array_sort next' 2 "${OBJ_sort[$X|next]}"
check 'sort array_sort i_a' 0 "${OBJ_sort[$X|i_a]}"
check 'sort array_sort i_c' 1 "${OBJ_sort[$X|i_c]}"
check 'sort array_sort value a' 10 "${OBJ_sort[a]}"
check 'sort array_sort value c' 30 "${OBJ_sort[c]}"

run_check 'sort object set b again' OrderAssoc_set OBJ_sort b 20
check 'sort object order after reinsert' 'a c b' "${sort_order[*]}"

reverse_sort () {
    local -n keys=$1
    local -a tmp=("${keys[@]}")
    local -i i
    keys=()
    for ((i=${#tmp[@]}-1; i>=0; i--)); do
        keys+=("${tmp[i]}")
    done
}
run_check 'sort with reverse callback' OrderAssoc_sort OBJ_sort reverse_sort
check 'reverse sort order' 'b c a' "${sort_order[*]}"
check 'reverse sort indices' '0 1 2' "${!sort_order[*]}"
check 'reverse sort i_b' 0 "${OBJ_sort[$X|i_b]}"
check 'reverse sort i_a' 2 "${OBJ_sort[$X|i_a]}"

SORT_CB_OBJECT=
SORT_CB_EXTRA=
SORT_CB_VALUE=
sort_record () {
    local -n keys=$1
    local -n obj=$2
    SORT_CB_OBJECT=$2
    SORT_CB_EXTRA=${3-}
    SORT_CB_VALUE=${obj[a]}
    array_sort keys
}
run_check 'sort with object and extra args' \
    OrderAssoc_sort OBJ_sort sort_record 'extra argument'
check 'sort callback object' OBJ_sort "$SORT_CB_OBJECT"
check 'sort callback object value' 10 "$SORT_CB_VALUE"
check 'sort callback extra' 'extra argument' "$SORT_CB_EXTRA"
check 'sort callback result order' 'a b c' "${sort_order[*]}"
check 'sort callback result next' 3 "${OBJ_sort[$X|next]}"

sort_fail () {
    local -n keys=$1
    keys=(bad-key)
    return 7
}
OrderAssoc_sort OBJ_sort sort_fail 2>/dev/null ; rc=$?
check 'sort callback failure returns code' 7 "$rc"
check 'sort failure keeps order' 'a b c' "${sort_order[*]}"
check 'sort failure keeps next' 3 "${OBJ_sort[$X|next]}"
check 'sort failure keeps map' 0 "${OBJ_sort[$X|i_a]}"

OrderAssoc_sort OBJ_sort function_that_does_not_exist 2>/dev/null ; rc=$?
check 'missing sort callback fails' 1 "$rc"
check 'missing callback keeps order' 'a b c' "${sort_order[*]}"
check 'missing callback keeps next' 3 "${OBJ_sort[$X|next]}"

run_check 'unset b for no-callback sort' OrderAssoc_unset OBJ_sort b
check 'no-callback pre indices' '0 2' "${!sort_order[*]}"
run_check 'sort without callback compacts' OrderAssoc_sort OBJ_sort
check 'no-callback sort order' 'a c' "${sort_order[*]}"
check 'no-callback sort indices' '0 1' "${!sort_order[*]}"
check 'no-callback sort next' 2 "${OBJ_sort[$X|next]}"

# ---------------------------------------------------------------------------
# Empty and retirement behavior.
# ---------------------------------------------------------------------------
run_check 'unset all sort keys' OrderAssoc_unset OBJ_sort a
run_check 'unset last sort key' OrderAssoc_unset OBJ_sort c
run_check 'compact empty sort object' OrderAssoc_compact OBJ_sort
check 'empty sort order count' 0 "${#sort_order[@]}"
check 'empty sort next' 0 "${OBJ_sort[$X|next]}"
empty_print=$(xo_call OBJ_sort print)
empty_print_expected="OBJ_sort ->
    [{CLS}\\u001c] => OrderAssoc
    [{SUP}\\u001c] => Base
    [{FLT}\\u001c] => 1
    [{MIX}\\u001c] => "
check 'empty object print header only' "$empty_print_expected" "$empty_print"

run_check 'compact empty sort object again' OrderAssoc_compact OBJ_sort
check 'empty compact idempotent count' 0 "${#sort_order[@]}"
check 'empty compact idempotent next' 0 "${OBJ_sort[$X|next]}"

run_check 'sort empty without callback' OrderAssoc_sort OBJ_sort
check 'empty sort without callback count' 0 "${#sort_order[@]}"
check 'empty sort without callback next' 0 "${OBJ_sort[$X|next]}"

run_check 'sort empty with array_sort' OrderAssoc_sort OBJ_sort array_sort
check 'empty sort with callback count' 0 "${#sort_order[@]}"
check 'empty sort with callback next' 0 "${OBJ_sort[$X|next]}"

run_check 'unset missing key in empty object' OrderAssoc_unset OBJ_sort missing
check 'empty object still empty' 0 "${#sort_order[@]}"
check 'empty object still next zero' 0 "${OBJ_sort[$X|next]}"

run_check 'set after object was emptied' OrderAssoc_set OBJ_sort z 90
check 'set after empty order' 'z' "${sort_order[*]}"
check 'set after empty index zero' '0' "${!sort_order[*]}"
check 'set after empty next one' 1 "${OBJ_sort[$X|next]}"
check 'set after empty i_z' 0 "${OBJ_sort[$X|i_z]}"

run_check 'unset final z' OrderAssoc_unset OBJ_sort z
run_check 'compact after final z removed' OrderAssoc_compact OBJ_sort
check 'final empty count' 0 "${#sort_order[@]}"
check 'final empty next' 0 "${OBJ_sort[$X|next]}"

# ---------------------------------------------------------------------------
# Batch set/unset argument forms.
# ---------------------------------------------------------------------------
run_check 'born batch object' xo_obj_born_named OBJ_batch OrderAssoc
batch_handle=${OBJ_batch[$X|order]}
declare -n batch_order=${OBJ_batch[$X|order]}

run_check 'batch set via xo_call' xo_call OBJ_batch set a 1 b 2 c 3
check 'batch set order' 'a b c' "${batch_order[*]}"
check 'batch set indices' '0 1 2' "${!batch_order[*]}"
check 'batch set next' 3 "${OBJ_batch[$X|next]}"
check 'batch set i_b' 1 "${OBJ_batch[$X|i_b]}"
check 'batch set value b' 2 "${OBJ_batch[b]}"

run_check 'batch update and append' OrderAssoc_set OBJ_batch d 4 b 20
check 'batch mixed order' 'a b c d' "${batch_order[*]}"
check 'batch mixed values' 20 "${OBJ_batch[b]}"
check 'batch mixed d' 4 "${OBJ_batch[d]}"
check 'batch mixed next' 4 "${OBJ_batch[$X|next]}"
check 'batch mixed i_d' 3 "${OBJ_batch[$X|i_d]}"

OrderAssoc_set OBJ_batch x 1 y 2>/dev/null ; rc=$?
check 'odd batch set fails' 1 "$rc"
check 'odd batch leaves order' 'a b c d' "${batch_order[*]}"
check 'odd batch leaves next' 4 "${OBJ_batch[$X|next]}"
[[ -z ${OBJ_batch[x]+_} ]] ; rc=$?
check 'odd batch does not insert x' 0 "$rc"

run_check 'batch unset b d' OrderAssoc_unset OBJ_batch b d
check 'batch unset order' 'a c' "${batch_order[*]}"
check 'batch unset indices' '0 2' "${!batch_order[*]}"
check 'batch unset keeps next' 4 "${OBJ_batch[$X|next]}"
[[ -z ${OBJ_batch[$X|i_b]+_} ]] ; rc=$?
check 'batch unset removes i_b' 0 "$rc"
[[ -z ${OBJ_batch[$X|i_d]+_} ]] ; rc=$?
check 'batch unset removes i_d' 0 "$rc"

run_check 'batch unset existing and missing' OrderAssoc_unset OBJ_batch a missing c
check 'batch unset empties order' 0 "${#batch_order[@]}"
check 'batch unset keeps next' 4 "${OBJ_batch[$X|next]}"

run_check 'empty batch set is a no-op' OrderAssoc_set OBJ_batch
run_check 'empty batch unset is a no-op' OrderAssoc_unset OBJ_batch
check 'empty batch still empty' 0 "${#batch_order[@]}"
check 'empty batch keeps next' 4 "${OBJ_batch[$X|next]}"

run_check 'compact emptied batch object' OrderAssoc_compact OBJ_batch
check 'compact emptied batch next' 0 "${OBJ_batch[$X|next]}"
run_check 'batch set after empty' OrderAssoc_set OBJ_batch z 9
check 'batch set after empty order' 'z' "${batch_order[*]}"
check 'batch set after empty next' 1 "${OBJ_batch[$X|next]}"

run_check 'retire batch object' xo_obj_bury OBJ_batch
xo_data_is_live "$batch_handle" ; rc=$?
check 'batch order handle buried' 1 "$rc"
declare -p OBJ_batch >/dev/null 2>&1 ; rc=$?
check 'buried batch object variable removed' 1 "$rc"

# ---------------------------------------------------------------------------
# Object retirement and handle cleanup.
# ---------------------------------------------------------------------------
run_check 'retire weird object' xo_obj_bury OBJ_weird
xo_data_is_live "$weird_handle" ; rc=$?
check 'weird order handle buried' 1 "$rc"
run_check 'retire oa object' xo_obj_bury OBJ_oa
xo_data_is_live "$oa_handle" ; rc=$?
check 'oa order handle buried' 1 "$rc"
run_check 'retire sort object' xo_obj_bury OBJ_sort
xo_data_is_live "$sort_handle" ; rc=$?
check 'sort order handle buried' 1 "$rc"
declare -p OBJ_weird >/dev/null 2>&1 ; rc=$?
check 'buried weird object variable removed' 1 "$rc"
declare -p OBJ_oa >/dev/null 2>&1 ; rc=$?
check 'buried oa object variable removed' 1 "$rc"
declare -p OBJ_sort >/dev/null 2>&1 ; rc=$?
check 'buried sort object variable removed' 1 "$rc"

if ((FAILS)); then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: OrderAssoc ordered dictionary'

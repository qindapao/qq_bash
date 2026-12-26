#!/usr/bin/env bash
. ../../src/bashlib/x.sh
. ../../src/bashlib/xj.sh
. ../../src/bashlib/xe.sh

FAILS=0
check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %-38s %s\n' "$label" "$got"
    else
        printf '  FAIL %-38s want=%q got=%q\n' "$label" "$want" "$got"
        FAILS=$((FAILS + 1))
    fi
}

# pop/shift leaf
declare -gA T=()
x_init T "$X_TYPE_OBJ"
x_insert T "{arr}$X[0]$X" a
x_insert T "{arr}$X[1]$X" b
declare -g pop_leaf=''
x_pop_leaf T "{arr}$X" pop_leaf || { echo 'FAIL pop_leaf rc' ; exit 1 ; }
check 'pop_leaf value' 'b' "$pop_leaf"
x_get_leaf T "{arr}$X[0]$X"
check 'pop_leaf removed last' 'a' "$REPLY"
declare -g shift_leaf=''
x_shift_leaf T "{arr}$X" shift_leaf || { echo 'FAIL shift_leaf rc' ; exit 1 ; }
check 'shift_leaf value' 'a' "$shift_leaf"
x_shift_leaf T "{arr}$X" shift_leaf >/dev/null 2>&1
check 'empty array shift fails' '1' "$(( $? != 0 ))"

# pop tree
declare -gA U=()
x_init U "$X_TYPE_OBJ"
x_insert U "{arr}$X[0]$X{k}$X" v
declare -gA POP_TREE=()
x_pop_tree U "{arr}$X" POP_TREE || { echo 'FAIL pop_tree rc' ; exit 1 ; }
x_get_node_type U "{arr}$X" path
check 'pop_tree leaves empty array' "$X_NODE_KIND_ARR_EMPTY" "$?"

# layer flat
declare -gA V=()
x_init V "$X_TYPE_OBJ"
x_insert V "{obj}$X{a}$X" 1
x_insert V "{obj}$X{b}$X" 2
declare -gA FLAT_OBJ=()
x_layer_get_flat obj V "{obj}$X" FLAT_OBJ
check 'layer_get_flat obj rc' '0' "$?"
check 'layer_get_flat obj has a' '1' "$([[ -v 'FLAT_OBJ[a]' ]] && echo 1 || echo 0)"
x_insert V "{arr}$X[0]$X" x
x_insert V "{arr}$X[1]$X" y
declare -ga FLAT_ARR=()
x_layer_get_flat arr V "{arr}$X" FLAT_ARR
check 'layer_get_flat arr rc' '0' "$?"
check 'layer_get_flat arr count' '2' "${#FLAT_ARR[@]}"

# NULL leaves in a tree array are holes; the flat array must leave them unset.
declare -gA VH=()
x_init VH "$X_TYPE_OBJ"
x_insert VH "{arr}$X[0]$X" a
x_insert VH "{arr}$X[1]$X" "$X_VALUE_NULL"
x_insert VH "{arr}$X[3]$X" b
declare -ga FLAT_HOLE=()
x_layer_get_flat arr VH "{arr}$X" FLAT_HOLE
check 'layer_get_flat arr hole rc' '0' "$?"
check 'layer_get_flat arr hole count' '2' "${#FLAT_HOLE[@]}"
check 'layer_get_flat arr index 1 unset' '0' "$([[ -v 'FLAT_HOLE[1]' ]] && echo 1 || echo 0)"
check 'layer_get_flat arr index 2 unset' '0' "$([[ -v 'FLAT_HOLE[2]' ]] && echo 1 || echo 0)"
check 'layer_get_flat arr hole tail' 'b' "${FLAT_HOLE[3]}"

# An empty string is a value, not a hole.
declare -gA EV=()
x_init EV "$X_TYPE_ARR"
x_insert EV "[0]$X" ""
x_insert EV "[2]$X" "x"
declare -ga FLAT_EMPTY=()
x_to_flat_array EV "" FLAT_EMPTY
check 'layer_get_flat empty is present' '1' "$([[ -v 'FLAT_EMPTY[0]' ]] && echo 1 || echo 0)"
check 'layer_get_flat empty is empty' '' "${FLAT_EMPTY[0]}"
check 'layer_get_flat empty hole is unset' '0' "$([[ -v 'FLAT_EMPTY[1]' ]] && echo 1 || echo 0)"

# Sparse flat arrays become NULL nodes in the tree; flat conversion fills holes.
declare -gA FT=()
x_init FT "$X_TYPE_OBJ"
declare -ga SPARSE=()
SPARSE[1]=one
SPARSE[3]=three
x_flat_to_tree FT "{arr}$X" SPARSE || { echo 'FAIL flat_to_tree sparse rc' ; exit 1 ; }
x_get_leaf FT "{arr}$X[0]$X"
check 'flat_to_tree hole 0 is null' "$X_VALUE_NULL" "$REPLY"
x_get_leaf FT "{arr}$X[1]$X"
check 'flat_to_tree value 1' 'one' "$REPLY"
x_get_leaf FT "{arr}$X[2]$X"
check 'flat_to_tree hole 2 is null' "$X_VALUE_NULL" "$REPLY"
x_get_leaf FT "{arr}$X[3]$X"
check 'flat_to_tree value 3' 'three' "$REPLY"

# Pushing a sparse flat array preserves holes as NULL leaves in the tree.
declare -gA PF=()
x_init PF "$X_TYPE_ARR"
x_push_flat PF '' SPARSE || { echo 'FAIL push_flat sparse rc' ; exit 1 ; }
x_get_leaf PF "[0]$X[0]$X"
check 'push_flat sparse hole 0' "$X_VALUE_NULL" "$REPLY"
x_get_leaf PF "[0]$X[1]$X"
check 'push_flat sparse value 1' 'one' "$REPLY"
x_get_leaf PF "[0]$X[3]$X"
check 'push_flat sparse value 3' 'three' "$REPLY"

# pop flat assoc / shift flat array
declare -gA W=()
x_init W "$X_TYPE_OBJ"
x_insert W "{arr}$X[0]$X{k}$X" v
declare -gA FLAT_POP=()
x_pop_to_flat_assoc W "{arr}$X" FLAT_POP || { echo 'FAIL pop_flat_assoc rc' ; exit 1 ; }
check 'pop_flat_assoc has k' '1' "$([[ -v 'FLAT_POP[k]' ]] && echo 1 || echo 0)"
declare -gA X2=()
x_init X2 "$X_TYPE_OBJ"
x_insert X2 "{arr}$X[0]$X[0]$X" z
declare -ga FLAT_SHIFT=()
x_shift_to_flat_array X2 "{arr}$X" FLAT_SHIFT || { echo 'FAIL shift_flat_array rc' ; exit 1 ; }
check 'shift_flat_array has z' '1' "$([[ "${FLAT_SHIFT[0]}" == z ]] && echo 1 || echo 0)"

# push_leaf_fast
declare -gA Y=()
x_init Y "$X_TYPE_OBJ"
x_insert Y "{arr}$X" "$X_VALUE_NULL_ARR"
declare -ga PUSH_FAST_INFO=()
x_push_leaf_fast Y "" "{arr}$X" PUSH_FAST_INFO a b || { echo 'FAIL push_leaf_fast rc' ; exit 1 ; }
check 'push_leaf_fast info count' '4' "${#PUSH_FAST_INFO[@]}"
x_get_leaf Y "{arr}$X[0]$X"
check 'push_leaf_fast first' 'a' "$REPLY"
x_get_leaf Y "{arr}$X[1]$X"
check 'push_leaf_fast second' 'b' "$REPLY"

# x_iter protocol: output array, bitmap-selected fields, fixed field order
declare -gA XI=()
x_init XI "$X_TYPE_OBJ"
x_insert XI "{a}$X" "A"
x_insert XI "{b}$X" "B"
declare -ga XI_ALL=()
x_iter XI_ALL XI '' $((2#11111))
check 'x_iter all count' '10' "${#XI_ALL[@]}"
check 'x_iter all first type' '5' "${XI_ALL[0]}"
check 'x_iter all first index' '{a}' "${XI_ALL[1]}"
check 'x_iter all first value' 'A' "${XI_ALL[2]}"
check 'x_iter all first phy' '{a}' "${XI_ALL[3]}"
check 'x_iter all second value' 'B' "${XI_ALL[7]}"
declare -ga XI_TV=()
x_iter XI_TV XI '' $((2#00101))
check 'x_iter type+value count' '4' "${#XI_TV[@]}"
check 'x_iter type+value first type' '5' "${XI_TV[0]}"
check 'x_iter type+value first value' 'A' "${XI_TV[1]}"
declare -ga XI_V=()
x_iter XI_V XI '' $((2#00100))
check 'x_iter value-only count' '2' "${#XI_V[@]}"
check 'x_iter value-only first value' 'A' "${XI_V[0]}"
check 'x_iter value-only second value' 'B' "${XI_V[1]}"
declare -ga XI_DEF=()
x_iter XI_DEF XI ''
check 'x_iter default count' '4' "${#XI_DEF[@]}"
check 'x_iter default first type' '5' "${XI_DEF[0]}"
check 'x_iter default first phy' '{a}' "${XI_DEF[1]}"

# layer_get_flat must reject non-flat children
declare -gA NF_OBJ=()
x_init NF_OBJ "$X_TYPE_OBJ"
x_insert NF_OBJ "{nested}$X{a}$X" 1
declare -gA NF_OBJ_OUT=()
x_layer_get_flat obj NF_OBJ '' NF_OBJ_OUT 2>/dev/null
check 'layer_get_flat rejects nonflat obj' "$X_FLAT_IS_NOT_MATCH" "$?"

declare -gA NF_ARR=()
x_init NF_ARR "$X_TYPE_ARR"
x_insert NF_ARR "[0]$X{a}$X" 1
declare -ga NF_ARR_OUT=()
x_layer_get_flat arr NF_ARR '' NF_ARR_OUT 2>/dev/null
check 'layer_get_flat rejects nonflat arr' "$X_FLAT_IS_NOT_MATCH" "$?"

# arg limits
declare -A LIMITS=()
x_get_arg_limits LIMITS 3 || { echo 'FAIL get_arg_limits rc' ; exit 1 ; }
check 'arg_limits MAX_ARG_STRLEN > 0' '1' "$(( LIMITS[MAX_ARG_STRLEN] > 0 ))"
check 'arg_limits AVAILABLE > 0' '1' "$(( LIMITS[AVAILABLE] > 0 ))"

if (( FAILS )) ; then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: rare array/layer APIs'

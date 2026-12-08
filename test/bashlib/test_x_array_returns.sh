#!/usr/bin/env bash

. ../../src/bashlib/x.sh
. ../../src/bashlib/xe.sh

FAILS=0
check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %-42s %s\n' "$label" "$got"
    else
        printf '  FAIL %-42s want=%q got=%q\n' "$label" "$want" "$got"
        FAILS=$((FAILS + 1))
    fi
}

# --- push/unshift leaf: success, missing, null, wrong type ---------------
declare -A T1=()
x_init T1 "$X_TYPE_OBJ"
x_insert T1 "{arr}$X" "$X_VALUE_NULL_ARR"
x_insert T1 "{obj}$X" "$X_VALUE_NULL_OBJ"
x_insert T1 "{null}$X" "$X_VALUE_NULL"

declare -a out1=()
x_push_leaf T1 "{arr}$X" a out1
check 'push_leaf existing rc' 0 "$?"
check 'push_leaf output id' 1 "$([[ -n "${out1[0]}" ]] && echo 1 || echo 0)"
check 'push_leaf output key' "{arr}$X<${out1[0]}>$X" "${out1[1]}"

x_push_leaf T1 "{miss}$X" b
check 'push_leaf missing creates rc' 0 "$?"
x_push_leaf T1 "{null}$X" c
check 'push_leaf null upgrades rc' 0 "$?"
x_unshift_leaf T1 "{miss2}$X" d
check 'unshift_leaf missing creates rc' 0 "$?"

local_before=$(x_dump T1 '' 4 2)
x_push_leaf T1 "{obj}$X" e 2>/dev/null
check 'push_leaf object parent rc' 8 "$?"
check 'push_leaf object parent no mutation' 0 \
    "$([[ "$local_before" == "$(x_dump T1 '' 4 2)" ]] && echo 0 || echo 1)"

x_push_leaf T1 'bad path' f 2>/dev/null
check 'push_leaf invalid path rc' 7 "$?"
x_unshift_leaf T1 'bad path' f 2>/dev/null
check 'unshift_leaf invalid path rc' 7 "$?"

# --- tree push/unshift: success and wrong type ---------------------------
declare -A SUB=()
x_init SUB "$X_TYPE_OBJ"
x_insert SUB "{k}$X" v

x_push_tree T1 "{arr}$X" SUB
check 'push_tree existing rc' 0 "$?"
x_push_tree T1 "{miss3}$X" SUB
check 'push_tree missing creates rc' 0 "$?"
x_unshift_tree T1 "{arr}$X" SUB
check 'unshift_tree existing rc' 0 "$?"
x_push_tree T1 'bad path' SUB 2>/dev/null
check 'push_tree invalid path rc' 7 "$?"
x_unshift_tree T1 'bad path' SUB 2>/dev/null
check 'unshift_tree invalid path rc' 7 "$?"

before=$(x_dump T1 '' 4 2)
x_push_tree T1 "{obj}$X" SUB 2>/dev/null
check 'push_tree object parent rc' 8 "$?"
check 'push_tree object parent no mutation' 0 \
    "$([[ "$before" == "$(x_dump T1 '' 4 2)" ]] && echo 0 || echo 1)"

# --- pop/shift leaf: success, empty, missing -----------------------------
declare -A P=()
x_init P "$X_TYPE_ARR"
x_insert P "[0]$X" a
declare -g pv=''
x_pop_leaf P '' pv
check 'pop_leaf one rc' 0 "$?"
check 'pop_leaf one value' a "$pv"
x_pop_leaf P '' pv 2>/dev/null
check 'pop_leaf empty rc' 9 "$?"
x_pop_leaf P "{missing}$X" pv 2>/dev/null
check 'pop_leaf missing rc' 3 "$?"

declare -A Q=()
x_init Q "$X_TYPE_ARR"
x_insert Q "[0]$X" b
x_shift_leaf Q '' pv
check 'shift_leaf one rc' 0 "$?"
check 'shift_leaf one value' b "$pv"
x_shift_leaf Q '' pv 2>/dev/null
check 'shift_leaf empty rc' 9 "$?"
x_shift_leaf Q "{missing}$X" pv 2>/dev/null
check 'shift_leaf missing rc' 3 "$?"

# --- pop/shift tree: success, empty, missing -----------------------------
declare -A R=()
x_init R "$X_TYPE_ARR"
x_insert R "[0]$X{k}$X" v
declare -A got=()
x_pop_tree R '' got
check 'pop_tree one rc' 0 "$?"
x_get_leaf got "{k}$X"
check 'pop_tree output value' v "$REPLY"
x_pop_tree R '' got 2>/dev/null
check 'pop_tree empty rc' 9 "$?"
x_shift_tree R "{missing}$X" got 2>/dev/null
check 'shift_tree missing rc' 3 "$?"

declare -A S=()
x_init S "$X_TYPE_ARR"
x_insert S "[0]$X{k}$X" v
x_shift_tree S '' got
check 'shift_tree one rc' 0 "$?"
x_get_leaf got "{k}$X"
check 'shift_tree output value' v "$REPLY"
x_shift_tree S '' got 2>/dev/null
check 'shift_tree empty rc' 9 "$?"

declare -A U=()
x_init U "$X_TYPE_ARR"
x_unshift_leaf U '' zero
x_unshift_leaf U '' one
x_get_leaf U "[0]$X"
check 'unshift_leaf order first' one "$REPLY"
x_get_leaf U "[1]$X"
check 'unshift_leaf order second' zero "$REPLY"

# --- flat push/unshift ----------------------------------------------------
declare -A F=()
x_init F "$X_TYPE_OBJ"
x_insert F "{arr}$X" "$X_VALUE_NULL_ARR"
x_insert F "{obj}$X" "$X_VALUE_NULL_OBJ"
declare -a fa=(a b)
x_push_flat F "{arr}$X" fa
check 'push_flat array rc' 0 "$?"
x_unshift_flat F "{arr}$X" fa
check 'unshift_flat array rc' 0 "$?"
x_push_flat F "{obj}$X" fa 2>/dev/null
check 'push_flat object rc' 8 "$?"
x_unshift_flat F "{obj}$X" fa 2>/dev/null
check 'unshift_flat object rc' 8 "$?"

# --- flat pop/shift success ----------------------------------------------
declare -A G=()
x_init G "$X_TYPE_OBJ"
x_insert G "{arr}$X[0]$X" "$X_VALUE_NULL_ARR"
x_pop_to_flat_array G "{arr}$X" fa
check 'pop_to_flat_array rc' 0 "$?"
declare -A H=()
x_init H "$X_TYPE_OBJ"
x_insert H "{arr}$X[0]$X[0]$X" z
x_shift_to_flat_array H "{arr}$X" fa
check 'shift_to_flat_array rc' 0 "$?"

declare -A I=()
x_init I "$X_TYPE_OBJ"
x_insert I "{arr}$X[0]$X{k}$X" v
declare -A fo=()
x_pop_to_flat_assoc I "{arr}$X" fo
check 'pop_to_flat_assoc rc' 0 "$?"
check 'pop_to_flat_assoc value' v "${fo[k]}"

declare -A J=()
x_init J "$X_TYPE_OBJ"
x_insert J "{arr}$X[0]$X{k}$X" v
x_shift_to_flat_assoc J "{arr}$X" fo
check 'shift_to_flat_assoc rc' 0 "$?"
check 'shift_to_flat_assoc value' v "${fo[k]}"

declare -A K=()
x_init K "$X_TYPE_OBJ"
declare -a fk=(a b)
x_flat_to_tree K "{arr}$X" fk
check 'flat_to_tree rc' 0 "$?"
x_get_leaf K "{arr}$X[0]$X"
check 'flat_to_tree first' a "$REPLY"

# --- x_array_push direct --------------------------------------------------
declare -A A=()
x_init A "$X_TYPE_ARR"
x_array_push A '' a
check 'array_push rc' 0 "$?"
x_array_push A "{missing}$X" b 2>/dev/null
check 'array_push missing rc' 3 "$?"
x_array_push A 'bad path' c 2>/dev/null
check 'array_push invalid rc' 7 "$?"

# --- batch fast push ------------------------------------------------------
declare -A B=()
x_init B "$X_TYPE_ARR"
declare -a fb=()
x_push_leaf_fast B '' '' fb a b
check 'push_leaf_fast rc' 0 "$?"

if ((FAILS)); then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: array API return contracts'

#!/usr/bin/env bash

. ../libs/test_utils.sh
. ../../src/bashlib/x.sh
. ../../src/bashlib/xe.sh

test_case1 ()
{
    local -A t=()
    local -a w_push=() w_unshift=()
    x_init t "$X_TYPE_ARR"

    x_push_leaf t '' a w_push || { log_test 0 1 ; return 1 ; }
    x_push_leaf t '' b w_push || { log_test 0 1 ; return 1 ; }
    x_unshift_leaf t '' c w_unshift || { log_test 0 2 ; return 1 ; }

    x_get_leaf t "[0]$X" ; local v0=$REPLY
    x_get_leaf t "[1]$X" ; local v1=$REPLY
    x_get_leaf t "[2]$X" ; local v2=$REPLY

    [[ "$v0" == c && "$v1" == a && "$v2" == b ]] || {
        log_test 0 1 ; return 1
    }
    [[ -n "${w_push[0]}" && "${w_push[1]}" == "<${w_push[0]}>$X" ]] || {
        log_test 0 2 ; return 1
    }
    [[ -n "${w_unshift[0]}" && "${w_unshift[1]}" == "<${w_unshift[0]}>$X" ]] || {
        log_test 0 3 ; return 1
    }
    log_test 1 1
    log_test 1 2
    log_test 1 3
}

test_case2 ()
{
    # missing parent: push creates the array
    local -A t=()
    x_init t "$X_TYPE_OBJ"
    x_push_leaf t "{new}$X" a || { log_test 0 1 ; return 1 ; }
    x_get_leaf t "{new}$X[0]$X" || { log_test 0 1 ; return 1 ; }
    [[ "$REPLY" == a ]] || { log_test 0 1 ; return 1 ; }

    # null leaf: push upgrades it to an array
    local -A u=()
    x_init u "$X_TYPE_OBJ"
    x_insert u "{x}$X" "$X_VALUE_NULL"
    x_push_leaf u "{x}$X" b || { log_test 0 2 ; return 1 ; }
    x_get_leaf u "{x}$X[0]$X" || { log_test 0 2 ; return 1 ; }
    [[ "$REPLY" == b ]] || { log_test 0 2 ; return 1 ; }

    # object parent: must reject
    local -A v=()
    x_init v "$X_TYPE_OBJ"
    x_push_leaf v '' c 2>/dev/null
    (($? == 8)) || { log_test 0 3 ; return 1 ; }

    log_test 1 1
    log_test 1 2
    log_test 1 3
}

test_case3 ()
{
    local -A t=()
    local out=
    x_init t "$X_TYPE_ARR"
    x_push_leaf t '' a
    x_push_leaf t '' b

    x_pop_leaf t '' out || { log_test 0 1 ; return 1 ; }
    [[ "$out" == b ]] || { log_test 0 1 ; return 1 ; }

    x_shift_leaf t '' out || { log_test 0 2 ; return 1 ; }
    [[ "$out" == a ]] || { log_test 0 2 ; return 1 ; }

    x_pop_leaf t '' out 2>/dev/null
    (($? == 9)) || { log_test 0 3 ; return 1 ; }
    x_shift_leaf t '' out 2>/dev/null
    (($? == 9)) || { log_test 0 4 ; return 1 ; }

    log_test 1 1
    log_test 1 2
    log_test 1 3
    log_test 1 4
}

test_case4 ()
{
    local -A sub=() root=() got=()
    x_init sub "$X_TYPE_OBJ"
    x_insert sub "{k}$X" v

    x_init root "$X_TYPE_ARR"
    x_push_tree root '' sub || { log_test 0 1 ; return 1 ; }
    x_pop_tree root '' got || { log_test 0 1 ; return 1 ; }
    x_get_leaf got "{k}$X" || { log_test 0 1 ; return 1 ; }
    [[ "$REPLY" == v ]] || { log_test 0 1 ; return 1 ; }

    # root must be empty again
    [[ -z "${root[1.s]}" ]] || { log_test 0 2 ; return 1 ; }

    log_test 1 1
    log_test 1 2
}

test_case5 ()
{
    local -A t=()
    local -a w=()
    x_init t "$X_TYPE_ARR"

    x_push_leaf_fast t '' '' w a b c || { log_test 0 1 ; return 1 ; }
    x_get_leaf t "[0]$X" ; local v0=$REPLY
    x_get_leaf t "[1]$X" ; local v1=$REPLY
    x_get_leaf t "[2]$X" ; local v2=$REPLY

    [[ "$v0" == a && "$v1" == b && "$v2" == c ]] || {
        log_test 0 1 ; return 1
    }
    ((${#w[@]} == 6)) || { log_test 0 2 ; return 1 ; }

    log_test 1 1
    log_test 1 2
}

test_case6 ()
{
    local -A t=()
    x_init t "$X_TYPE_ARR"
    x_array_push t '' "$X_VALUE_NULL_ARR" ; local id=$REPLY
    [[ "${t[$id.t]}" == "$X_TYPE_ARR" ]] || { log_test 0 1 ; return 1 ; }

    x_array_push t "[0]$X" nested || { log_test 0 2 ; return 1 ; }
    x_get_leaf t "[0]$X[0]$X" ; [[ "$REPLY" == nested ]] || { log_test 0 2 ; return 1 ; }

    x_array_push t "{missing}$X" nope 2>/dev/null
    (($? == 3)) || { log_test 0 3 ; return 1 ; }

    log_test 1 1
    log_test 1 2
    log_test 1 3
}

eval -- "$(AS_RUN_TEST_CASES)"

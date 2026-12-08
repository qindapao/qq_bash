#!/usr/bin/env bash

. ../libs/test_utils.sh
. ../../src/bashlib/x.sh

test_case1 ()
{
    local -A t=()
    x_init t "$X_TYPE_ARR"

    x_array_push t '' a ; local id1=$REPLY
    x_array_push t '' b ; local id2=$REPLY

    x_get_leaf t "[0]$X" ; local v0=$REPLY
    x_get_leaf t "[1]$X" ; local v1=$REPLY

    if [[ "$v0" == a && "$v1" == b && "$id1" != "$id2" ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi
}

test_case2 ()
{
    local -A t=()
    x_init t "$X_TYPE_OBJ"
    x_insert t "{arr}$X" "$X_VALUE_NULL_ARR"

    x_array_push t "{arr}$X" c
    x_get_leaf t "{arr}$X[0]$X" ; local v=$REPLY

    if [[ "$v" == c ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi
}

test_case3 ()
{
    local -A t=()
    x_init t "$X_TYPE_ARR"

    x_array_push t '' "$X_VALUE_NULL_ARR"
    x_array_push t "[0]$X" nested

    x_get_leaf t "[0]$X[0]$X" ; local v=$REPLY
    if [[ "$v" == nested ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi
}

test_case4 ()
{
    local -A t=()
    x_init t "$X_TYPE_OBJ"

    x_array_push t '' nope 2>/dev/null
    if (($? == 8)) ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    x_array_push t "{missing}$X" nope 2>/dev/null
    if (($? == 3)) ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi
}

eval -- "$(AS_RUN_TEST_CASES)"

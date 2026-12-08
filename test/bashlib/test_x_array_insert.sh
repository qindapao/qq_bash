#!/usr/bin/env bash

. ../libs/test_utils.sh
. ../../src/bashlib/x.sh

test_case1 ()
{
    local -A t=()
    x_init t "$X_TYPE_ARR"

    x_insert t "(0)$X" a
    x_insert t "(0)$X" b

    x_get_leaf t "[0]$X" ; local v0=$REPLY
    x_get_leaf t "[1]$X" ; local v1=$REPLY

    if [[ "$v0" == b && "$v1" == a ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi
}

test_case2 ()
{
    local -A t=()
    x_init t "$X_TYPE_ARR"

    x_insert t "[0]$X" a
    x_insert t "[1]$X" b
    x_insert t "(0)$X" c

    x_get_leaf t "[0]$X" ; local v0=$REPLY
    x_get_leaf t "[1]$X" ; local v1=$REPLY
    x_get_leaf t "[2]$X" ; local v2=$REPLY

    if [[ "$v0" == c && "$v1" == a && "$v2" == b ]] ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi

    # [0] is replacement, not insertion.
    x_insert t "[0]$X" X
    x_get_leaf t "[0]$X" ; v0=$REPLY
    x_get_leaf t "[1]$X" ; v1=$REPLY
    x_get_leaf t "[2]$X" ; v2=$REPLY

    if [[ "$v0" == X && "$v1" == a && "$v2" == b ]] ; then
        log_test 1 2
    else
        log_test 0 2 ; return 1
    fi
}

test_case3 ()
{
    local -A t=()
    x_init t "$X_TYPE_ARR"

    x_insert t "(0)$X" "$X_VALUE_NULL_ARR"
    x_insert t "(0)$X[0]$X" nested

    local dump
    dump=$(x_dump t '' 4 2)
    if grep -q 'o = nested' <<<"$dump" ; then
        log_test 1 1
    else
        log_test 0 1 ; return 1
    fi
}

eval -- "$(AS_RUN_TEST_CASES)"

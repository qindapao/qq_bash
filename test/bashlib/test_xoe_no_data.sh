#!/usr/bin/env bash
# xoe must work without data.sh: dataclasses are an optional layer.
. ../../src/bashlib/xoe.sh

FAILS=0
check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %-40s %s\n' "$label" "$got"
    else
        printf '  FAIL %-40s want=%q got=%q\n' "$label" "$want" "$got"
        FAILS=$((FAILS + 1))
    fi
}

# data.sh was not sourced.
check 'data pool absent' 1 \
    "$(declare -p XO_DATA_CLASS_POOL >/dev/null 2>&1 && echo 0 || echo 1)"

declare -gA TinyObj=(
    ["{CLS}$X"]=Tiny
    ["{SUP}$X"]=Base
    ["{FLT}$X"]=1
    [hp]=1
)
XO_CLASS_FLAT_OBJ_VARS[TinyObj]=1
XO_CLASS_METHODS[Tiny]='print born retire'
Tiny_born () { : ; }
Tiny_retire () { : ; }
Tiny_print () { : ; }

xo_init || { echo 'FAIL: xo_init' ; exit 1 ; }
xo_obj_born_named OBJ_tiny Tiny || { echo 'FAIL: born' ; exit 1 ; }

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT

xo_save "$tmp/save" || { echo 'FAIL: xo_save' ; exit 1 ; }
check 'data pool not saved' 1 \
    "$(declare -p XO_DATA_CLASS_POOL >/dev/null 2>&1 && echo 0 || echo 1)"

xo_load "$tmp/save" || { echo 'FAIL: xo_load' ; exit 1 ; }
check 'object restored without data' Tiny "${XO_OBJ_POOL[OBJ_tiny]}"

if ((FAILS)); then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: xoe without data'

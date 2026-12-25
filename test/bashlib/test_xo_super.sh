#!/usr/bin/env bash
# xo_super: dispatch to the parent of the method's defining class.

. ../../src/bashlib/xo.sh

FAILS=0
SPACE=' '
check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %-44s %s\n' "$label" "$got"
    else
        FAILS=$((FAILS + 1))
        printf '  FAIL %-44s want=%q got=%q\n' "$label" "$want" "$got"
    fi
}

declare -ga SUPER_TRACE=()

declare -gA SuperAObj=(
    ["{CLS}$X"]=SuperA
    ["{SUP}$X"]=Base
    ["{FLT}$X"]=1
)
XO_CLASS_FLAT_OBJ_VARS[SuperAObj]=1
XO_CLASS_METHODS[SuperA]='trace add trace_deep ret'

SuperA_trace () { SUPER_TRACE+=(A) ; }
SuperA_trace_deep () { SUPER_TRACE+=(AD) ; }
SuperA_add () { REPLY="A:$2:$3" ; }
SuperA_ret () { return 7 ; }

declare -gA SuperBObj=(
    ["{CLS}$X"]=SuperB
    ["{SUP}$X"]=SuperA
    ["{FLT}$X"]=1
)
XO_CLASS_FLAT_OBJ_VARS[SuperBObj]=1
XO_CLASS_METHODS[SuperB]='trace add trace_deep ret'

SuperB_trace () {
    SUPER_TRACE+=(B)
    xo_super "$1"
}

SuperB_trace_deep () {
    SUPER_TRACE+=(BD)
    xo_super "$1"
}

SuperB_add () {
    xo_super "$1" "${@:2}"
    REPLY="B:$REPLY"
}

SuperB_ret () { xo_super "$1" ; }

declare -gA SuperCObj=(
    ["{CLS}$X"]=SuperC
    ["{SUP}$X"]=SuperB
    ["{FLT}$X"]=1
)
XO_CLASS_FLAT_OBJ_VARS[SuperCObj]=1
XO_CLASS_METHODS[SuperC]=''

# The parent class exists but does not implement the same-name method.
declare -gA SuperRootObj=(
    ["{CLS}$X"]=SuperRoot
    ["{SUP}$X"]=Base
    ["{FLT}$X"]=1
)
XO_CLASS_FLAT_OBJ_VARS[SuperRootObj]=1
XO_CLASS_METHODS[SuperRoot]='bad'
SuperRoot_bad () { xo_super "$1" ; }

# Parent does not implement the method itself; it inherits it from SuperG.
declare -gA SuperGObj=(
    ["{CLS}$X"]=SuperG
    ["{SUP}$X"]=Base
    ["{FLT}$X"]=1
)
XO_CLASS_FLAT_OBJ_VARS[SuperGObj]=1
XO_CLASS_METHODS[SuperG]='deep'
SuperG_deep () { SUPER_TRACE+=(G) ; }

declare -gA SuperHObj=(
    ["{CLS}$X"]=SuperH
    ["{SUP}$X"]=SuperG
    ["{FLT}$X"]=1
)
XO_CLASS_FLAT_OBJ_VARS[SuperHObj]=1
XO_CLASS_METHODS[SuperH]=''

declare -gA SuperIObj=(
    ["{CLS}$X"]=SuperI
    ["{SUP}$X"]=SuperH
    ["{FLT}$X"]=1
)
XO_CLASS_FLAT_OBJ_VARS[SuperIObj]=1
XO_CLASS_METHODS[SuperI]='deep'
SuperI_deep () {
    SUPER_TRACE+=(I)
    xo_super "$1"
}

readonly M_SuperMixinStaticTemplate='
    M_SuperMixinObj ->
        {CLS} => M_SuperMixin
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
    '
XO_MIXIN_METHODS[M_SuperMixin]='trace'
M_SuperMixin_trace () { xo_super "$1" ; }

declare -gA SuperMObj=(
    ["{CLS}$X"]=SuperM
    ["{SUP}$X"]=Base
    ["{MIX}$X"]='M_SuperMixin'
    ["{FLT}$X"]=1
)
XO_CLASS_FLAT_OBJ_VARS[SuperMObj]=1
XO_CLASS_METHODS[SuperM]=''

declare -gA SuperObjMObj=(
    ["{CLS}$X"]=SuperObjM
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    ["{FLT}$X"]=1
)
XO_CLASS_FLAT_OBJ_VARS[SuperObjMObj]=1
XO_CLASS_METHODS[SuperObjM]=''

readonly SuperTAStaticTemplate="
    SuperTAObj ->
        {CLS} => SuperTA
        {SUP} => BaseX
        {MIX} =>${SPACE}
        {FLT} => 0
    "
XO_CLASS_TREE_TMPL_VARS[SuperTAStaticTemplate]=1
XO_CLASS_METHODS[SuperTA]='trace'
SuperTA_trace () { SUPER_TRACE+=(TA) ; }

readonly SuperTBStaticTemplate="
    SuperTBObj ->
        {CLS} => SuperTB
        {SUP} => SuperTA
        {MIX} =>${SPACE}
        {FLT} => 0
    "
XO_CLASS_TREE_TMPL_VARS[SuperTBStaticTemplate]=1
XO_CLASS_METHODS[SuperTB]='trace'
SuperTB_trace () {
    SUPER_TRACE+=(TB)
    xo_super "$1"
}

xo_init || { echo 'FAIL: xo_init' ; exit 1 ; }
xo_obj_born_named OBJ_supera SuperA || { echo 'FAIL: born A' ; exit 1 ; }
xo_obj_born_named OBJ_superb SuperB || { echo 'FAIL: born B' ; exit 1 ; }
xo_obj_born_named OBJ_superc SuperC || { echo 'FAIL: born C' ; exit 1 ; }

SUPER_TRACE=()
xo_call OBJ_superb trace
check 'B calls A' 'B A' "${SUPER_TRACE[*]}"

# Inherited method on C must still resolve the defining class as B, not C.
SUPER_TRACE=()
xo_call OBJ_superc trace
check 'C inherits B super' 'B A' "${SUPER_TRACE[*]}"

xo_call OBJ_superb add x y
check 'super forwards method arguments' 'B:A:x:y' "$REPLY"

SUPER_TRACE=()
xo_call OBJ_superb trace_deep
check 'method name with underscore' 'BD AD' "${SUPER_TRACE[*]}"

xo_obj_born_named OBJ_superi SuperI >/dev/null 2>&1
SUPER_TRACE=()
xo_call OBJ_superi deep
check 'parent inherits method from grandparent' 'I G' "${SUPER_TRACE[*]}"

xo_obj_born_named OBJ_supertb SuperTB >/dev/null 2>&1
SUPER_TRACE=()
xo_call OBJ_supertb trace
check 'tree class super' 'TB TA' "${SUPER_TRACE[*]}"

xo_obj_born_named OBJ_superroot SuperRoot >/dev/null 2>&1
xo_call OBJ_superroot bad 2>/dev/null
check 'missing parent method fails' 1 "$?"

xo_call OBJ_superb ret
check 'parent return status is forwarded' 7 "$?"

xo_obj_born_named OBJ_superm SuperM >/dev/null 2>&1
xo_call OBJ_superm trace 2>/dev/null
check 'class Mixin method cannot use xo_super' 1 "$?"

xo_obj_born_named OBJ_superobjm SuperObjM >/dev/null 2>&1
xo_obj_mixin_add OBJ_superobjm M_SuperMixin >/dev/null 2>&1
xo_obj_call OBJ_superobjm trace 2>/dev/null
check 'object Mixin method cannot use xo_super' 1 "$?"

# xo_super must be called directly from a class method.
xo_super OBJ_supera 2>/dev/null
check 'direct xo_super call fails' 1 "$?"

if ((FAILS)); then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: xo_super'

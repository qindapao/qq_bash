#!/usr/bin/env bash

. ../../src/bashlib/xo.sh

FAILS=0
check () {
    local label=$1 want=$2 got=$3
    if [[ "$want" == "$got" ]] ; then
        printf '  ok   %-36s\n' "$label"
    else
        printf '  FAIL %-36s\n' "$label"
        printf '    want:\n%s\n    got:\n%s\n' "$want" "$got"
        FAILS=$((FAILS + 1))
    fi
}

declare -gA PrintObjObj=(
    ["{CLS}$X"]=PrintObj
    ["{SUP}$X"]=Base
    ["{FLT}$X"]=1
    [c]=3
    [a]=1
    [b]=2
)
XO_CLASS_FLAT_OBJ_VARS[PrintObjObj]=1
XO_CLASS_METHODS[PrintObj]=''

readonly PrintXStaticTemplate='
    PrintXObj ->
        {CLS} => PrintX
        {SUP} => BaseX
        {MIX} => 
        {FLT} => 0
        {c} => 3
        {a} => 1
        {b} => 2
    '
XO_CLASS_TREE_TMPL_VARS[PrintXStaticTemplate]=1
XO_CLASS_METHODS[PrintX]='print'

xo_init || { echo 'FAIL: xo_init' ; exit 1 ; }
xo_obj_born_named OBJ_print PrintObj || { echo 'FAIL: born' ; exit 1 ; }
xo_obj_born_named OBJ_printx PrintX || { echo 'FAIL: born tree' ; exit 1 ; }

out=$(xo_call OBJ_print print 2 10)
want="OBJ_print ->
  'a' => '1'
  'b' => '2'
  'c' => '3'
  \$'{CLS}\\034' => 'PrintObj'
  \$'{FLT}\\034' => '1'
  \$'{MIX}\\034' => ''
  \$'{SUP}\\034' => 'Base'"
check 'sorted values, indent 2' "$want" "$out"

out=$(xo_call OBJ_print print 0 8)
want="OBJ_print ->
'a'
'b'
'c'
\$'{CLS}\\034'
\$'{FLT}\\034'
\$'{MIX}\\034'
\$'{SUP}\\034'"
check 'keys only, default sort' "$want" "$out"

out=$(xo_call OBJ_print print)
want="OBJ_print ->
    'a' => '1'
    'b' => '2'
    'c' => '3'
    \$'{CLS}\\034' => 'PrintObj'
    \$'{FLT}\\034' => '1'
    \$'{MIX}\\034' => ''
    \$'{SUP}\\034' => 'Base'"
check 'defaults: indent 4 + sort' "$want" "$out"

out=$(xo_call OBJ_printx print)
pa=${out%%"{a}"*}
pb=${out%%"{b}"*}
pc=${out%%"{c}"*}
if [[ "$out" == *"{a}"* && "$out" == *"{b}"* && "$out" == *"{c}"* &&
      ${#pa} -lt ${#pb} && ${#pb} -lt ${#pc} ]]; then
    printf '  ok   %-36s\n' 'BaseX_print sorts tree keys'
else
    printf '  FAIL %-36s\n' 'BaseX_print sorts tree keys'
    printf '%s\n' "$out"
    FAILS=$((FAILS + 1))
fi

if ((FAILS)); then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: xo Base_print'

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
        {AAA} => 4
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
  \$'{CLS}\\034' => 'PrintObj'
  \$'{SUP}\\034' => 'Base'
  \$'{FLT}\\034' => '1'
  \$'{MIX}\\034' => ''
  [a] => 1
  [b] => 2
  [c] => 3"
check 'sorted values, indent 2' "$want" "$out"

out=$(xo_call OBJ_print print 0 8)
want="OBJ_print ->
\$'{CLS}\\034' => 'PrintObj'
\$'{SUP}\\034' => 'Base'
\$'{FLT}\\034' => '1'
\$'{MIX}\\034' => ''
[a]
[b]
[c]"
check 'keys only, default sort' "$want" "$out"

out=$(xo_call OBJ_print print)
want="OBJ_print ->
    \$'{CLS}\\034' => 'PrintObj'
    \$'{SUP}\\034' => 'Base'
    \$'{FLT}\\034' => '1'
    \$'{MIX}\\034' => ''
    [a] => 1
    [b] => 2
    [c] => 3"
check 'defaults: indent 4 + sort' "$want" "$out"

out=$(xo_call OBJ_print print 0 11)
want="OBJ_print ->
\$'{CLS}\\034' => 'PrintObj'
\$'{SUP}\\034' => 'Base'
\$'{FLT}\\034' => '1'
\$'{MIX}\\034' => ''
OBJ_print(A):
[a] => 1
[b] => 2
[c] => 3"
check 'header bit adds variable header' "$want" "$out"

out=$(xo_call OBJ_printx print)
p_cls=${out%%"{CLS}"*}
p_sup=${out%%"{SUP}"*}
p_flt=${out%%"{FLT}"*}
p_mix=${out%%"{MIX}"*}
p_aaa=${out%%"{AAA}"*}
pa=${out%%"{a}"*}
pb=${out%%"{b}"*}
pc=${out%%"{c}"*}
if [[ "$out" == *"{CLS}"* && "$out" == *"{SUP}"* &&
      "$out" == *"{FLT}"* && "$out" == *"{MIX}"* &&
      "$out" == *"{AAA}"* && "$out" == *"{a}"* &&
      "$out" == *"{b}"* && "$out" == *"{c}"* &&
      ${#p_cls} -lt ${#p_sup} && ${#p_sup} -lt ${#p_flt} &&
      ${#p_flt} -lt ${#p_mix} && ${#p_mix} -lt ${#p_aaa} &&
      ${#p_aaa} -lt ${#pa} && ${#pa} -lt ${#pb} &&
      ${#pb} -lt ${#pc} ]]; then
    printf '  ok   %-36s\n' 'BaseX_print meta first, tree keys sorted'
else
    printf '  FAIL %-36s\n' 'BaseX_print meta first, tree keys sorted'
    printf '%s\n' "$out"
    FAILS=$((FAILS + 1))
fi

out=$(xo_call OBJ_printx print_meta)
if [[ "$out" == *"\$'{CLS}\\034' => 'PrintX'"* &&
      "$out" == *"\$'{SUP}\\034' => 'BaseX'"* &&
      "$out" == *"\$'{FLT}\\034' => '0'"* &&
      "$out" == *"\$'{MIX}\\034' => ''"* &&
      "$out" != *"{AAA}"* ]]; then
    printf '  ok   %-36s\n' 'BaseX_print_meta prints only meta'
else
    printf '  FAIL %-36s\n' 'BaseX_print_meta prints only meta'
    printf '%s\n' "$out"
    FAILS=$((FAILS + 1))
fi

if ((FAILS)); then
    printf '%d assertion(s) failed\n' "$FAILS"
    exit 1
fi
echo 'PASS: xo Base_print'

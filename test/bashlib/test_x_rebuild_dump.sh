#!/usr/bin/env bash
# x_rebuild_from_dump 的独立回归用例。
#
# 覆盖两类输入：
#   1. 简单键值（无转义）：字典叶子、字典树、数组叶子、空字典/空数组叶子、
#      max_index 行剔除；
#   2. 一颗真实 dump 出来的复杂树：多行 key（值从下一行开始）、多行值、
#      转义 \}、控制字符/中文、嵌套数组、注释与空行；
#   3. 直接调用 _x_rebuild_from_dump_get_dict_kv：key 内含 \} / \\ / { / }
#      与换行/tab/控制字符，value 内含 \} / \\ / tab/控制字符。
#
# 只依赖 x.sh（x 树库），不需要 xo_init。
. ../../src/bashlib/x.sh
. ../../src/bashlib/xe.sh
. ../libs/test_utils.sh

CHECKS=0 FAILS=0
check ()
{
    CHECKS=$((CHECKS+1))
    if [[ "$2" == "$3" ]] ; then
        log_test 1 1
        printf '  [ok]   %-46s %s\033[0m\n' "$1" "$3"
    else
        FAILS=$((FAILS+1))
        log_test 0 1
        printf '  [FAIL] %-46s 期望=[%s] 实际=[%s]\033[0m\n' "$1" "$2" "$3"
    fi
}

# ---------------------------------------------------------------------------
# 1. 简单键值（无转义）
# ---------------------------------------------------------------------------
simple_dump='
t1(1) ->
    {a} => 1
    {b} => 2
    {n}
        0(2) = x
        1(3) = y
    {ed} => {}\u001c
    {ea} => []\u001c
    max_index => 6
'
declare -A t_simple=()
x_rebuild_from_dump t_simple "$simple_dump" >/dev/null 2>&1
check '简单树：重建返回 0' '0' "$?"

x_get_leaf t_simple "{a}$X" ; check '简单树：字典叶子 {a}' '1' "$REPLY"
x_get_leaf t_simple "{b}$X" ; check '简单树：字典叶子 {b}' '2' "$REPLY"
x_get_leaf t_simple "{n}$X[0]$X" ; check '简单树：数组叶子 {n}[0]' 'x' "$REPLY"
x_get_leaf t_simple "{n}$X[1]$X" ; check '简单树：数组叶子 {n}[1]' 'y' "$REPLY"
simple_out=$(x_dump t_simple '' 4 2)
check '简单树：空字典叶子' '1' "$(grep -c '{ed} => {}\\u001c' <<<"$simple_out")"
check '简单树：空数组叶子' '1' "$(grep -c '{ea} => \[\]\\u001c' <<<"$simple_out")"

x_get_leaf t_simple "max_index$X" >/dev/null 2>&1
check '简单树：max_index 已剔除' '1' "$(( $? != 0 ))"

# ---------------------------------------------------------------------------
# 2. 复杂树（真实 dump）：注意 "=> " 行尾必须有一个空格
# ---------------------------------------------------------------------------
complex_dump='
t1(1) ->
    o
        {aa ge} => value2
        {b} => value1
    o
        {c2} => []\u001c
        {c8} => strwxx
        {c7} => false\u001c
        { gge
        | gege g
        # 注释行会被跳过
        |ggegg geg\t\t\u0002\u0003\u0004ge我是中文} => 
                                                      | 响铃 geg
                                                      | gg  ee\u0001\u0002\u0003\u0004\u0005\u0006\u0007\b\t
                                                      |\u000b\f\r\u000e\u000f\u0010\u0011\u0012\u0013\u0014\u0015\u0016\u0017\u0018\u0019\u001a\u001b\u001c\u001d\u001e\u001f ;over
        {
        |key
        |} => value_line1
             |value_line2
        {c6} => true\u001c
        {c5*[]@!{\}} => 190.23*[]@!{}
        {c3} => null\u001c
        {c4} => 190.22\u001c
        {c1} => {}\u001c
        {
        | ge中各
        | ge\\g
        |}
            o = null
            o =
               |gege
               |gege
               |
            o = true\u001c
            o = 1010\u001c
            o = 1010.22
            o = gegege
    o
        {x} => value3
    o
        {y} => value4
    o
        {z} => value5
    o
        o = null\u001c
        o = null\u001c
        o = null\u001c
        o = value5
    o
        {key1ggggggggg}
            {keeeeeeeey2} => valueX
    max_index => 37
'
declare -A t_complex=()
x_rebuild_from_dump t_complex "$complex_dump" >/dev/null 2>/tmp/test_x_rebuild.err
check '复杂树：重建返回 0' '0' "$?"
check '复杂树：无 stderr 报错' '' "$(cat /tmp/test_x_rebuild.err)"

complex_dump_out=$(x_dump t_complex '' 4 2)
check '复杂树：含 value2'  '1' "$(grep -c '{aa ge} => value2' <<<"$complex_dump_out")"
check '复杂树：含 valueX'  '1' "$(grep -c 'valueX' <<<"$complex_dump_out")"
check '复杂树：含 190.23'  '1' "$(grep -c '190.23' <<<"$complex_dump_out")"
check '复杂树：含 1010.22' '1' "$(grep -c '1010.22' <<<"$complex_dump_out")"
check '复杂树：含 gegege' '1' "$(grep -c 'gegege' <<<"$complex_dump_out")"
check '复杂树：多行 key 行1' '1' "$(grep -c '{ gge' <<<"$complex_dump_out")"
check '复杂树：多行 key 行2' '1' "$(grep -c '| gege g' <<<"$complex_dump_out")"
check '复杂树：多行 key 中文' '1' "$(grep -c 'ge我是中文' <<<"$complex_dump_out")"
check '复杂树：多行值 响铃' '1' "$(grep -c '响铃 geg' <<<"$complex_dump_out")"
check '复杂树：多行值 ;over' '1' "$(grep -c ';over' <<<"$complex_dump_out")"
check '复杂树：转义键 \}' '1' "$(grep -c 'c5\*\[\]@!{\\}' <<<"$complex_dump_out")"

# 二次重建：dump 出来的文本再喂回去，仍应成功且保留关键内容。
# 不比较整段 dump 文本：x_dump 对"首行为空的多行值"的排版本身不是稳定格式。
declare -A t_complex2=()
x_rebuild_from_dump t_complex2 "$complex_dump_out" >/dev/null 2>/tmp/test_x_rebuild2.err
check '复杂树：二次重建返回 0' '0' "$?"
check '复杂树：二次重建无报错' '' "$(cat /tmp/test_x_rebuild2.err)"
complex_dump_out2=$(x_dump t_complex2 '' 4 2)
check '复杂树：二次 dump 含 响铃' '1' "$(grep -c '响铃 geg' <<<"$complex_dump_out2")"
check '复杂树：二次 dump 含 valueX' '1' "$(grep -c 'valueX' <<<"$complex_dump_out2")"
check '复杂树：二次 dump 含 190.23' '1' "$(grep -c '190.23' <<<"$complex_dump_out2")"
check '复杂树：二次 dump 含 ge我是中文' '1' "$(grep -c 'ge我是中文' <<<"$complex_dump_out2")"

# ---------------------------------------------------------------------------
# 3. _x_rebuild_from_dump_get_dict_kv 单元测试：key/value 的转义矩阵
# ---------------------------------------------------------------------------
# 直接构造“逻辑行”，先用生产端的 escape 函数生成文本，再交给解析函数。
# 这样既测 key 的 \} / \\ 慢路径，也测 value 的 \} / \\ / 控制字符。
dict_kv_leaf () {
    local label=$1 key=$2 value=$3
    local ek ev
    str_escape_key "$key" ; ek=$REPLY
    str_escape_keep_nl "$value" ; ev=$REPLY

    local -a tr_dump_list=("    {$ek} => $ev") tr_key=() tr_value=()
    local -i tr_i=0
    _x_rebuild_from_dump_get_dict_kv 2>/dev/null
    local rc=$?

    check "$label: rc=0" '0' "$rc"
    check "$label: key" "{$key}$X" "${tr_key[0]-}"
    check "$label: value" "$value" "${tr_value[0]-}"
}

dict_kv_leaf 'kv plain' \
    'plain' 'value'
dict_kv_leaf 'kv key has }' \
    'a}b' 'value'
dict_kv_leaf 'kv key has } and backslash' \
    'a}b\c' 'value'
dict_kv_leaf 'kv key has braces and }' \
    'a{b}c}d' 'value'
dict_kv_leaf 'kv key has newline/tab/control' \
    $'a\nb\tc}d\\e\u001c' 'value'
dict_kv_leaf 'kv value has }' \
    'key' 'v}x'
dict_kv_leaf 'kv value has backslash and }' \
    'key' 'v\w}x'
dict_kv_leaf 'kv value has tab/control' \
    'key' $'v\t}x\u001c'
dict_kv_leaf 'kv key and value complex' \
    $'a}b\\c{d}' $'v}w\\x{y}'

# 字典树：有 key、没有 => value，返回 1。
str_escape_key 'tree}key' ; ek_tree=$REPLY
declare -a tr_dump_list=("    {$ek_tree}") tr_key=() tr_value=()
tr_i=0
_x_rebuild_from_dump_get_dict_kv 2>/dev/null
check 'kv dict-tree rc=1' '1' "$?"
check 'kv dict-tree key' "{tree}key}$X" "${tr_key[0]-}"

# 格式错误：key 缺少未转义的 }，返回 50。
tr_dump_list=("    {broken") tr_key=() tr_value=()
tr_i=0
_x_rebuild_from_dump_get_dict_kv 2>/dev/null
check 'kv missing closing brace rc=50' '50' "$?"

# 格式错误：=> 后没有语法空格，返回 2。
tr_dump_list=("    {k} =>bad") tr_key=() tr_value=()
tr_i=0
_x_rebuild_from_dump_get_dict_kv 2>/dev/null
check 'kv => without space rc=2' '2' "$?"

# ---------------------------------------------------------------------------
# 4. x_dump bit3 排序对象键；数组顺序保持不变
# ---------------------------------------------------------------------------
declare -A canon_a=() canon_arr=()
x_init canon_a "$X_TYPE_OBJ"
x_insert canon_a "{z}$X" 'last'
x_insert canon_a "{a}$X" 'first'
x_insert canon_a "{nested}$X{z}$X" 'nz'
x_insert canon_a "{nested}$X{a}$X" 'na'

canon_d=$(x_dump canon_a '' 4 10)
line_a=$(grep -n '^    {a} => first' <<<"$canon_d" | cut -d: -f1)
line_nested=$(grep -n '^    {nested}' <<<"$canon_d" | cut -d: -f1)
line_z=$(grep -n '^    {z} => last' <<<"$canon_d" | cut -d: -f1)
check 'dump 排序：a 在 nested 前' '1' \
      "$([[ -n "$line_a" && -n "$line_nested" && "$line_a" -lt "$line_nested" ]] && echo 1 || echo 0)"
check 'dump 排序：nested 在 z 前' '1' \
      "$([[ -n "$line_nested" && -n "$line_z" && "$line_nested" -lt "$line_z" ]] && echo 1 || echo 0)"
line_nested_a=$(grep -n '^        {a} => na' <<<"$canon_d" | cut -d: -f1)
line_nested_z=$(grep -n '^        {z} => nz' <<<"$canon_d" | cut -d: -f1)
check 'dump 排序：嵌套对象也排序' '1' \
      "$([[ -n "$line_nested_a" && -n "$line_nested_z" && "$line_nested_a" -lt "$line_nested_z" ]] && echo 1 || echo 0)"

# bit3 关闭时保持 .s 的插入顺序：这里先插 z，再插 a。
canon_default=$(x_dump canon_a '' 4 2)
line_default_z=$(grep -n '^    {z} => last' <<<"$canon_default" | cut -d: -f1)
line_default_a=$(grep -n '^    {a} => first' <<<"$canon_default" | cut -d: -f1)
check 'dump 默认：保持插入顺序' '1' \
      "$([[ -n "$line_default_z" && -n "$line_default_a" && "$line_default_z" -lt "$line_default_a" ]] && echo 1 || echo 0)"

# 排序关闭时保持原逻辑；这里只验证数组顺序不受 bit3 影响。
# 数组顺序有语义，不能像对象键那样排序。
x_init canon_arr "$X_TYPE_OBJ"
x_insert canon_arr "{arr}$X[0]$X" 'b'
x_insert canon_arr "{arr}$X[1]$X" 'a'
canon_arr_d=$(x_dump canon_arr '' 4 10)
check 'dump：数组索引显示为 o' '2' "$(grep -c '^        o = ' <<<"$canon_arr_d")"
check 'dump：数组顺序保持' '1' \
      "$(grep -n '^        o = b' <<<"$canon_arr_d" | cut -d: -f1 | grep -qx 3 && echo 1 || echo 0)"

# 精确覆盖阈值两侧：127 走插入排序，128 走外部 sort。
check_sort_boundary () {
    local name=$1 n=$2
    declare -gA "$name=()"
    x_init "$name" "$X_TYPE_OBJ"
    local i key dump first last
    for ((i=n-1;i>=0;i--)); do
        printf -v key '{key_%04d}' "$i"
        x_insert "$name" "$key$X" "value_$i"
    done
    dump=$(x_dump "$name" '' 4 10)
    check "threshold $n：键数" "$n" "$(grep -c '=> value_' <<<"$dump")"
    first=$(grep -n '=> value_0$' <<<"$dump" | cut -d: -f1)
    last=$(grep -n "=> value_$((n-1))$" <<<"$dump" | cut -d: -f1)
    check "threshold $n：首键在前" '1' \
          "$([[ -n "$first" && -n "$last" && "$first" -lt "$last" ]] && echo 1 || echo 0)"
}
check_sort_boundary canon_127 127
check_sort_boundary canon_128 128

# 130 键会进入 sort -z 路径；key 内换行必须仍能往返。
declare -A canon_big=() canon_big2=()
x_init canon_big "$X_TYPE_OBJ"
for ((i=0;i<130;i++)); do
    printf -v big_key '{key_%04d}' "$i"
    x_insert canon_big "$big_key$X" "value_$i"
done
x_insert canon_big "{line$'\n'break}$X" 'newline_value'
canon_big_d=$(x_dump canon_big '' 4 10)
check 'dump 大对象：含换行 key' '1' "$(grep -c 'line' <<<"$canon_big_d")"
x_rebuild_from_dump canon_big2 "$canon_big_d" >/dev/null 2>/tmp/test_x_big_sort.err
check 'dump 大对象：换行 key 可重建' '0' "$?"
check 'dump 大对象：重建无报错' '' "$(cat /tmp/test_x_big_sort.err)"

# ---------------------------------------------------------------------------
# 5. 格式错误：必须整体失败，不能静默重建出一棵缺枝的树
# ---------------------------------------------------------------------------
bad_dump='
t1 ->
    {a} =>bad
'
declare -A t_bad=()
x_rebuild_from_dump t_bad "$bad_dump" >/dev/null 2>/tmp/test_x_rebuild_bad.err
check '格式错误：重建返回非 0' '1' "$(( $? != 0 ))"
check '格式错误：有明确报错' '1' "$(grep -c 'without trailing space' /tmp/test_x_rebuild_bad.err)"

# 空 dump：必须在访问 tr_dump_list 前失败
declare -A t_empty=()
x_rebuild_from_dump t_empty '' >/dev/null 2>/tmp/test_x_rebuild_empty.err
check '空 dump：重建返回非 0' '1' "$(( $? != 0 ))"
check '空 dump：有明确报错' '1' "$(grep -c 'empty dump' /tmp/test_x_rebuild_empty.err)"

printf '\n---- 共断言 %d 项，失败 %d 项 ----\n' "$CHECKS" "$FAILS"
(( FAILS == 0 )) && exit 0 || exit 1

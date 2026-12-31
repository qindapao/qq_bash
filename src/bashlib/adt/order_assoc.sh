declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[adt/order_assoc]++)) && return 0

. "${BASH_SOURCE[0]%/*}/../grammar.sh"
. "${BASH_SOURCE[0]%/*}/../xo.sh"
. "${BASH_SOURCE[0]%/*}/../data.sh"

# ------------------------------------------------------------------------------

declare -gA XO_CLASS_METHODS XO_CLASS_FLAT_OBJ_VARS
XO_CLASS_METHODS[OrderAssoc]='born retire set unset sort compact print'
XO_CLASS_FLAT_OBJ_VARS[OrderAssocObj]=1

# ------------------------------------------------------------------------------


# [$X|order]=ARR_003
# [$X|i_key1]=0
# [$X|i_key2]=1
# [$X|next]=2
# [key1]=1
# [key2]=2
#
# 外挂的 ARR_003(可能是稀疏数组) 里面的内容
#   [0]=key1
#   [1]=key2
# 由于bash的数组默认实现是链表，靠lastref游标加速，有很多空洞的稀疏数组
# 的删除和随机访问不是O(1)吗？
declare -gA OrderAssocObj=(
    [{CLS}$X]=OrderAssoc
    [{SUP}$X]=Base
    [{FLT}$X]=1
    # 键顺序数组
    [$X|order]=
    # 业务键在顺序数组中的索引号，用于快速定位顺序下标
    # [$X|i_key1]=
    # 插入新业务键的id
    [$X|next]=0
    # 业务键
    # [key1]=1
)

# ------------------------------------------------------------------------------

OrderAssoc_born ()
{
    local -n self=$1
    xo_data_born 'ARR' ; self[$X|order]=$REPLY
}

# ------------------------------------------------------------------------------

OrderAssoc_retire ()
{
    local -n self=$1
    xo_data_bury "${self[$X|order]}"
}

# ------------------------------------------------------------------------------

# 批量设置：set <obj> [key value]...
# 参数必须完整配对，否则 die；已有键只更新值，不改变顺序。
OrderAssoc_set ()
{
    local -n self=$1
    shift
    (($# % 2)) && {
        die ERR "OrderAssoc: key/value arguments must be paired"
        return 1
    }
    local k v
    local -n order=${self[$X|order]}
    local -i idx
    while (($#)) ; do
        k=$1 v=$2 ; shift 2
        [[ -n "$k" ]] || {
            die ERR "OrderAssoc: k can not be null!" ; return 1
        }
        [[ $k == "$X|"* ]] && {
            die ERR "OrderAssoc: reserved key: ${k@Q}"
            return 1
        }
        if [[ -n "${self[$k]+_}" ]] ; then
            self[$k]=$v ; continue
        fi

        idx=${self[$X|next]} self[$k]=$v order[$idx]=$k self[$X|i_$k]=$idx
        self[$X|next]=$((idx+1))
    done
    return 0
}

# ------------------------------------------------------------------------------

# 不实现也不打桩，业务脚本直接拿 $X|order 句柄来迭代就是最简单的方法
# 封装一个方法反而用起来别扭
# OrderAssoc_iter () { : ; }

# ------------------------------------------------------------------------------

# 批量删除：unset <obj> [key]...；不存在的键跳过。
# 普通删除不回缩 next；空洞由 OrderAssoc_compact 显式紧缩。
OrderAssoc_unset ()
{
    local -n self=$1
    shift
    local -n order=${self[$X|order]}
    local k
    while (($#)) ; do
        k=$1
        shift
        [[ -n "$k" ]] || {
            die ERR "OrderAssoc: k can not be null!" ; return 1
        }
        [[ $k == "$X|"* ]] && {
            die ERR "OrderAssoc: reserved key: ${k@Q}"
            return 1
        }
        [[ -n "${self[$k]+_}" ]] || continue

        # 删除索引和order数组中的对应元素
        unset -v 'self[$k]' 'order[${self[$X|i_$k]}]' 'self[$X|i_$k]'
    done
    return 0
}

# ------------------------------------------------------------------------------

# OrderAssoc_print () { : ; }

# ------------------------------------------------------------------------------

# 收紧顺序数组：去掉删除留下的空洞，重建顺序下标映射，并把 next 重置为
# 当前业务键数量。顺序保持调用前的相对顺序不变。
OrderAssoc_compact ()
{
    local -n self=$1
    local -n order=${self[$X|order]}
    local -a keys=("${order[@]}")
    local -i i n=${#keys[@]}

    order=("${keys[@]}")
    for ((i=0; i<n; i++)); do
        self[$X|i_${keys[i]}]=$i
    done
    self[$X|next]=$n
    return 0
}

# ------------------------------------------------------------------------------

# 按顺序数组输出业务键；默认保持插入顺序，不输出内部簿记字段。
# 参数与 Base_print 一致：print <obj> [indent] [mask]
# bit1=输出值，bit3=显示时按 key 排序，bit4=变量标头；
# 默认 0b0010（只输出值，保持插入顺序）。
OrderAssoc_print ()
{
    local -n self=$1
    local indent=${2:-4}
    local -i mask=${3:-$((2#0010))}
    local -n order=${self[$X|order]}
    local -a keys=("${order[@]}")
    local indent_str out='' key

    # 还是应该把基本的元键打印出来
    xo_call "$1" print_meta "$indent"

    (( mask & 8 )) && array_sort keys
    printf -v indent_str '%*s' "$indent" ''
    if (( mask & 16 )) ; then
        var_attr "$1" ; out="$1($REPLY):"
    fi
    for key in "${keys[@]}" ; do
        _var_print_assoc_entry "$1" "$key" "$indent_str" "$mask" || return $?
        [[ -n "$out" ]] && out+=$'\n'
        out+="$REPLY"
    done
    [[ -n "$out" ]] && printf '%s\n' "$out"
}

# ------------------------------------------------------------------------------

# 对当前键列表排序后再紧缩。
#
# @in  $1=对象
#      $2=排序回调（可空；空=不改变顺序，仅紧缩）
#      $3..=透传给回调的额外参数
#      回调签名：callback <keys_array_name> <object_name> [extra_args...]
#      回调必须原地重排 keys 数组并返回 0；类信任回调不会增删键。
#      回调返回非 0 时不会提交结果。
#      传 array_sort 即可按 C locale 对键做默认字典序排序。
OrderAssoc_sort ()
{
    local -n self=$1
    local callback=${2:-}
    local -n order=${self[$X|order]}

    [[ -n "$callback" ]] || {
        xo_call "$1" compact
        return $?
    }
    declare -F "$callback" &>/dev/null || {
        die ERR "OrderAssoc: sort callback not found: ${callback@Q}"
        return 1
    }

    local -a OrderAssoc_sort__keys=("${order[@]}")
    "$callback" OrderAssoc_sort__keys "$1" "${@:3}" || return $?
    order=("${OrderAssoc_sort__keys[@]}")
    xo_call "$1" compact
}

# ------------------------------------------------------------------------------

return 0


declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[var]++)) && return 0

. "${BASH_SOURCE[0]%/*}/grammar.sh"
. "${BASH_SOURCE[0]%/*}/str.sh"
. "${BASH_SOURCE[0]%/*}/array.sh"

# 变量的 dump 字符串严格上来说是完全支持无损的反向还原的，但是现实中没有多大
# 意义，所以没有实现。如果想反向还原最快的方式是直接 declare -p
# 需要还原的时候直接source进来

#-------------------------------------------------------------------------------

# var_bitmap_unpack <bitmap> <var:bit> <var:bit> ...
# ---------------------------------------------------
# This function is used to decompose a bitmap into multiple Boolean variables.
#
# Usage examples:
#   var_bitmap_unpack "$bitmap" a:0 b:3 c:7
#
# Effect:
#   a = (bitmap >> 0) & 1
#   b = (bitmap >> 3) & 1
#   c = (bitmap >> 7) & 1
#
# Parameter description:
#   - The first parameter is bitmap
#   - Each subsequent parameter is "variable name: bit"
#
# Implementation principle (black magic analysis):
#   1. set -- "${@:2}" "$1"
#      Append bitmap to the last position in the parameter list.
#      In this way `${!#}` always points to the bitmap itself.
#
#   2. while (($#>1))
#      The loop processes all "var:bit" parameters, except the last parameter
#      (bitmap).
#
#   3. ${1%:*}
#      Extract the variable name (remove the :bit part)
#      For example "foo:3" -> "foo"
#
#   4. ${1#*:}
#      Extract the bit (remove the variable name part)
#      For example "foo:3" -> "3"
#
#   5. printf -v "$var" '%d' $(( (bitmap >> bit) & 1 ))
#      Calculate whether the corresponding bit is 1 and assign it to the variable.
#
# Advantages of this function:
#   - No need to maintain two arrays (variable name array + bit array)
#   - There will be no misalignment of variable names and bit bits.
#   - Extremely scalable, just add "var:bit"
#   - Fully automated, suitable for scenarios with a large number of bitmap bits
#
# Notice:
#   This is Bash advanced black magic. If you are not familiar with it, you will
#       doubt your life after watching it for the first time.
#   But the logic is completely safe, controllable, and maintainable.
#
# More complex example:
# var_bitmap_unpack "$tr_iter_bitmap" \
#     tr_is_iter_token:0 \
#     tr_is_iter_type:1 \
#     tr_is_iter_full_key:2 \
#     tr_is_iter_value:3 \
#     tr_is_iter_node:4 \
#     tr_is_iter_parent:5 \
#     tr_is_iter_children:6 \
#     tr_is_iter_cnt:7
var_bitmap_unpack ()
{
    set -- "${@:2}" "$1"
    while (($#>1)) ; do
        printf -v "${1%:*}" '%d' $(( (${!#} >> ${1#*:}) & 1 ))
        shift
    done
}

#-------------------------------------------------------------------------------
# 输出变量的属性字符串,
# ? 表示未设置的变量
# - 表示纯字符串变量(没有其它多余的属性)
#
# 先绑定 nameref；${!ref@a} 对空数组也能看到 a/A。
# 这样正常数组路径不需要 declare -p，也不会触发命令替换 fork。
var_attr ()
{
    local -n _var_name=$1
    REPLY=${!_var_name@a}
    if [[ -z "$REPLY" ]] ; then
        if [[ -n "${_var_name-}" ]] ; then
            # - 表示是纯字符串变量没有别的属性
            REPLY='-'
        elif ! declare -p "$1" &>/dev/null ; then
            # ? 表示是未设置的值
            REPLY='?'
        else
            # 空字符串也是已设置的纯字符串变量
            REPLY='-'
        fi
    fi
}

#-------------------------------------------------------------------------------
# var_to_str <var_name> [attrs] [indent] [bitmap] [exclude...]
# attrs 为空时校验变量名并现场探测；调用方传入时直接使用，不再校验或读取属性。
var_to_str ()
{
    local _var_name=$1 _var_attrs=${2-}

    if [[ -z "$_var_attrs" ]] ; then
        if [[ "$_var_name" != [A-Za-z_]*([A-Za-z0123456789_]) ]] ; then
            REPLY="$_var_name(?) = <var name error>"
            return 1
        fi
        var_attr "$_var_name" ; _var_attrs=$REPLY
    fi
    if [[ "$_var_attrs" == '?' ]] ; then
        REPLY="$_var_name(?) = <unset>"
        return 0
    fi

    if [[ "$_var_attrs" == *A* ]] ; then
        var_assoc_to_str "$_var_name" "$_var_attrs" "${@:3}" || return $?
    elif [[ "$_var_attrs" == *a* ]] ; then
        var_arr_to_str "$_var_name" "$_var_attrs" "${@:3}" || return $?
    else
        var_str_to_str "$_var_name" "$_var_attrs" "${@:3}" || return $?
    fi
}

#-------------------------------------------------------------------------------
# 格式化关联数组的一个条目，不含标头。供有序/无序关联数组打印共用。
var_assoc_item_to_str ()
{
    local _var_name=$1 _var_key=$2 _var_indent=$3 _var_bitmap=$4
    local -n _var_ref=$_var_name
    local _var_k_e _var_v_e _var_k_last_line _var_last_line_width _var_pad

    str_escape_keep_nl "$_var_key" ; _var_k_e=$REPLY
    # 只有多行键才需要转换续行缩进
    if [[ "$_var_k_e" == *$'\n'* ]] ; then
        _var_k_e=${_var_k_e//$'\n'/$'\n'"$_var_indent|"}
    fi
    if ((_var_bitmap & 2)) ; then
        str_escape_keep_nl "${_var_ref[$_var_key]}" ; _var_v_e=$REPLY
        _var_k_e="$_var_indent[$_var_k_e] =>"
        # 只有多行值才需要计算续行对齐宽度
        if [[ "$_var_v_e" == *$'\n'* ]] ; then
            _var_k_last_line=${_var_k_e##*$'\n'}
            str_display_width "$_var_k_last_line" ; _var_last_line_width=$REPLY
            printf -v _var_pad '%*s' "$_var_last_line_width" ''
            _var_v_e=${_var_v_e//$'\n'/$'\n'"$_var_pad|"}
        fi
        REPLY="${_var_k_e} ${_var_v_e}"
    else
        _var_k_e="$_var_indent[$_var_k_e]"
        REPLY=$_var_k_e
    fi
}

#-------------------------------------------------------------------------------
var_assoc_to_str ()
{

    REPLY=
    local -n _var_ref=$1
    local _var_attrs=${2-}
    local _var_indent_cnt=${3:-4}
    # 第四个参数控制打印属性；与 x_dump 共享 bit1/bit3，bit0/bit2 保留：
    #   0: 保留（x 的节点 ID，变量打印不使用）
    #   1: 1打印值 0只打印键
    #   2: 保留（x 的数组下标，变量打印不使用）
    #   3: 1开启键排序 0关闭键排序
    #   4: 1打印标头 0不打印标头（变量打印扩展位，不与 x 的 ID 混用）
    # 默认 0b10010: 打印标头和值，不排序
    local _var_bitmap=${4:-$((2#10010))}
    # 后面的参数是排除列表，在排除列表中的键不打印
    local -Ai _var_exclude_map=()
    local -i _var_k_need_exclude=0
    if (($#>4)) ; then
        _var_k_need_exclude=1
        local _var_k
        for _var_k in "${@:5}" ; do _var_exclude_map[$_var_k]=1 ; done
    fi

    if [[ -z "$_var_attrs" ]] ; then
        var_attr "$1" ; _var_attrs=$REPLY
    fi

    [[ "$_var_attrs" == *A* ]] || {
        die ERR "var:$1 is not assoc array."
        return 1
    }

    local _var_key _var_out_str _var_indent _var_entry
    printf -v _var_indent '%*s' "$_var_indent_cnt" ''

    local -a _var_key_list=("${!_var_ref[@]}")
    if ((_var_bitmap & 8)) ; then
        array_sort _var_key_list
    fi

    _var_out_str=
    if ((_var_bitmap & 16)) ; then
        _var_out_str="$1($_var_attrs):"
    fi
    for _var_key in "${_var_key_list[@]}" ; do
        ((_var_k_need_exclude)) && ((_var_exclude_map[$_var_key])) && continue
        var_assoc_item_to_str "$1" "$_var_key" "$_var_indent" "$_var_bitmap" ||
            return $?
        _var_entry=$REPLY
        [[ -n "$_var_out_str" ]] && _var_out_str+=$'\n'
        _var_out_str+="$_var_entry"
    done

    REPLY=$_var_out_str
}

#-------------------------------------------------------------------------------
var_arr_to_str ()
{
    REPLY=
    local -n _var_ref=$1
    local _var_attrs=${2-}
    local _var_indent_cnt=${3:-4}

    if [[ -z "$_var_attrs" ]] ; then
        var_attr "$1" ; _var_attrs=$REPLY
    fi

    [[ "$_var_attrs" == *a* ]] || {
        die ERR "var:$1 is not index array."
        return 1
    }
    local _var_key= _var_v_e _var_out_str _var_pad _var_indent
    local -i _var_key_width=0 _var_pre_key_width=-1
    printf -v _var_indent '%*s' "$_var_indent_cnt" ''

    _var_out_str="$1($_var_attrs):"
    for _var_key in "${!_var_ref[@]}" ; do
        _var_key_width=${#_var_key}
        str_escape_keep_nl "${_var_ref[_var_key]}" ; _var_v_e=$REPLY
        if ((_var_key_width != _var_pre_key_width)) ; then
            printf -v _var_pad '%*s' "$((4+_var_key_width+_var_indent_cnt))" ''
        fi
        _var_v_e=${_var_v_e//$'\n'/$'\n'"$_var_pad|"}
        _var_out_str+=$'\n'"$_var_indent[${_var_key}] = $_var_v_e"
        _var_pre_key_width=$_var_key_width
    done

    REPLY=$_var_out_str
}

#-------------------------------------------------------------------------------
var_str_to_str ()
{

    REPLY=
    local -n _var_ref=$1
    local _var_attrs=${2-}

    if [[ -z "$_var_attrs" ]] ; then
        var_attr "$1" ; _var_attrs=$REPLY
    fi

    # 如果是 数组/关联数组/未设置就报错
    [[ "$_var_attrs" == *[aA'?']* ]] && {
        die ERR "var:$1 is not str."
        return 1
    }

    local _var_v_e _var_pad _var_out_str

    str_escape_keep_nl "$_var_ref" ; _var_v_e=$REPLY
    if [[ "$_var_v_e" == *$'\n'* ]] ; then
        printf -v _var_pad '%*s' "$((${#1}+${#_var_attrs}+4))" ''
        _var_v_e=${_var_v_e//$'\n'/$'\n'"$_var_pad|"}
    fi
    _var_out_str="$1($_var_attrs) = $_var_v_e"

    REPLY=$_var_out_str
}

#-------------------------------------------------------------------------------

return 0


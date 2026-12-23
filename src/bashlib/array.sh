declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[array]++)) && return 0

. "${BASH_SOURCE[0]%/*}/grammar.sh"

#-------------------------------------------------------------------------------

# 大数组改用 GNU sort -z 的门槛；低于它用纯 Bash 插入排序。
readonly ARRAY_SORT_EXTERNAL_THRESHOLD=128

# 纯 Bash 插入排序，按 C locale 字节序升序；小数组用，避免 fork。
_array_sort_insertion ()
{
    local LC_ALL=C
    local -n _asi_src=$1
    local -a out=()
    local tok pos

    for tok in "${_asi_src[@]}" ; do
        pos=${#out[@]}
        while (( pos > 0 )) && [[ "$tok" < "${out[pos-1]}" ]] ; do
            out[pos]=${out[pos-1]}
            ((pos--))
        done
        out[pos]=$tok
    done
    _asi_src=("${out[@]}")
}

# 原地排序索引数组（升序，C locale）。
# NUL 分隔 + 临时文件：key 可能含真实换行；不依赖进程替换。
# mktemp/printf/sort/mapfile 任一失败，或记录数不完整，回退插入排序。
# @in  $1=数组名
# @ret 0
array_sort ()
{
    local -n _as_src=$1
    local n=${#_as_src[@]}
    (( n > 1 )) || return 0

    if (( n >= ARRAY_SORT_EXTERNAL_THRESHOLD )) ; then
        local tmp
        tmp=$(mktemp "${TMPDIR:-/tmp}/array_sort.XXXXXX") || {
            _array_sort_insertion "$1"
            return 0
        }
        if printf '%s\0' "${_as_src[@]}" > "$tmp" &&
           LC_ALL=C sort -z -o "$tmp" "$tmp" 2>/dev/null ; then
            local -a out=()
            mapfile -t -d '' out < "$tmp"
            if ((${#out[@]} == n)) ; then
                _as_src=("${out[@]}")
                rm -f -- "$tmp"
                return 0
            fi
        fi
        rm -f -- "$tmp"
    fi

    _array_sort_insertion "$1"
}

#-------------------------------------------------------------------------------

# a_ as a reserved prefix
# Q string wrapping is no longer used
array_sorted_insert ()
{
    local -n arr=$1
    local value=$2
    # Default ascending order
    local ar_rule=${3:-">"}

    local ar_left=0 ar_right=${#arr[@]}
    # Sort lexicographically in ASCII
    # LC_ALL
    # LC_xxx(LC_COLLATE LC_CTYPE ...)
    # LANG
    local LC_ALL=C

    # Binary search insertion position
    case "$ar_rule" in
    # Ascending order
    ">")
        while ((ar_left < ar_right)); do
            local a_mid=$(((ar_left + ar_right) / 2))
            [[ "${arr[a_mid]}" < "${value}" ]] && ar_left=$((a_mid + 1)) ||
                ar_right=$a_mid
        done
        ;;
    # descending order
    "<")
        while ((ar_left < ar_right)); do
            local a_mid=$(((ar_left + ar_right) / 2))
            [[ "${arr[a_mid]}" > "${value}" ]] && ar_left=$((a_mid + 1)) ||
                ar_right=$a_mid
        done
        ;;
    # Ascending order
    "-gt")
        while ((ar_left < ar_right)); do
            local a_mid=$(((ar_left + ar_right) / 2))
            (( arr[a_mid] < value )) && ar_left=$((a_mid + 1)) ||
                ar_right=$a_mid
        done
        ;;
    # descending order
    "-lt")
        while ((ar_left < ar_right)); do
            local a_mid=$(((ar_left + ar_right) / 2))
            (( arr[a_mid] > value )) && ar_left=$((a_mid + 1)) ||
                ar_right=$a_mid
        done
        ;;
    *)
        echo "Unsupported rule: $ar_rule" >&2
        return 1
        ;;
    esac

    arr=("${arr[@]:0:$ar_left}" "$value" "${arr[@]:$ar_left}")
}

#-------------------------------------------------------------------------------

# 只支持索引数组。关联数组的键遍历顺序未定义，"first"没有确定含义，
# 不要把它用于关联数组。
# @in  $1=数组名（索引数组）  $2=要删除的元素
# @ret 0=删除完成（未找到也返回 0）
array_delete_first_e ()
{
    local -n a=$1
    local i ; for i in "${!a[@]}" ; do
        [[ "$2" == "${a[$i]}" ]] && {
            unset -v 'a[$i]' ; return 0 ;
        }
    done
    return 0
}

#-------------------------------------------------------------------------------

# 只支持索引数组；删除第一个匹配元素后压缩成 0..n-1。
# 支持空元素和包含 $'\034' 的元素值；不保留稀疏索引。
# @in  $1=数组名（索引数组）  $2=要删除的元素
# @ret 0=删除完成（未找到也返回 0）
array_delete_first_e_dense ()
{
    local -n a=$1
    local i ; for i in "${!a[@]}" ; do
        [[ "$2" == "${a[$i]}" ]] && {
            unset -v 'a[$i]'
            a=("${a[@]}")
            return 0
        }
    done
    return 0
}

#-------------------------------------------------------------------------------

# 只支持稠密索引数组。
# 元素含 FS、空元素，或目标值含 FS 时，回退到 array_delete_first_e_dense。
# @in  $1=数组名（索引数组）  $2=要删除的元素
# @ret 0=删除完成（未找到也返回 0）
array_delete_first_e_dense_fast ()
{
    [[ $2 == *$'\034'* ]] && {
        array_delete_first_e_dense "$@"
        return 0
    }

    local -n a=$1
    local - IFS=$'\034' a_q joined
    set -f

    # 用非 FS 的分隔符做一次连接，检查元素中是否含有 FS。
    IFS=' ' joined="${a[*]}" IFS=$'\034'
    if [[ $joined == *$'\034'* ]]; then
        array_delete_first_e_dense "$@"
        return 0
    fi

    a_q=$'\034'"${a[*]}"$'\034' a_q=${a_q/$'\034'"$2"$'\034'/$'\034'}

    # 原始串中相邻的 FS 说明存在空元素；快速路径无法表示空元素边界。
    if [[ $a_q == *$'\034\034'* ]]; then
        array_delete_first_e_dense "$@"
        return 0
    fi

    # 去掉两端 sentinel，否则开头会多一个空元素。
    # 仅剩一个 FS 时（目标是唯一元素）:1:-1 会因负长度报错，先判长度。
    if ((${#a_q} > 1)); then
        a=(${a_q:1:-1})
    else
        a=()
    fi
    return 0
}

#-------------------------------------------------------------------------------

# 删除所有匹配元素；索引数组和关联数组都可以。
# @in  $1=数组名  $2=要删除的元素
# @ret 0=删除完成（未找到也返回 0）
array_delete_e ()
{
    local -n a=$1
    local i ; for i in "${!a[@]}" ; do
        [[ "$2" == "${a[$i]}" ]] && unset -v 'a[$i]'
    done
    return 0
}

#-------------------------------------------------------------------------------

# 在值列表中查找元素位置。
# @in  $1=目标值  $2..=待查找的值列表
# @out REPLY=首个匹配位置（0 起）；未找到为 -1
# @ret 0
array_index ()
{
    local e=$1
    shift
    local item
    local -i idx=0
    for item in "$@" ; do
        [[ "$e" == "$item" ]] && { REPLY=$idx ; return 0 ; }
        ((idx++))
    done
    REPLY=-1
    return 0
}

#-------------------------------------------------------------------------------

# $1: array name
# $2: join string
# 用 printf 一次拼完：格式 "%s<sep>" 会按参数重复。
# 分隔符里的 \ 和 % 必须先转义——它们在 printf 格式串里有含义，
# 不转义时 sep='%s' / '%' / '\t' 会被当格式符（实测拼坏）。
# 不用旧 eval 写法：数组名会被拼进代码（可注入），且分隔符里的 & 会被
# patsub_replacement 当替换引用吞掉。见宪法 §6。
array_join ()
{
    local -n _aj_arr=$1
    local _aj_sep=$2
    local _aj_esc
    # 先转义反斜杠，再转义 %：顺序不能反，否则后插入的 \ 不会被处理。
    _aj_esc=${_aj_sep//'\'/'\\'}
    _aj_esc=${_aj_esc//%/%%}
    printf -v REPLY "%s$_aj_esc" "${_aj_arr[@]}"
    REPLY=${REPLY%"$_aj_sep"}
}

#-------------------------------------------------------------------------------

array_to_kv_q_str ()
{
    REPLY=
    local -n arr=$1
    local key
    local -a parts=()
    
    for key in "${!arr[@]}" ; do
        parts+=("[${key@Q}]=${arr[$key]@Q}")
    done
    REPLY="${parts[*]}"
}

#-------------------------------------------------------------------------------

return 0


declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[log]++)) && return 0

. "${BASH_SOURCE[0]%/*}/grammar.sh"
. "${BASH_SOURCE[0]%/*}/opts.sh"
. "${BASH_SOURCE[0]%/*}/x.sh"
. "${BASH_SOURCE[0]%/*}/xo.sh"

# 日志级别定义： 0-OFF 1=ERR 2=WARN 3=INFO 4=DBG
declare -gi LOG_LEVEL=${LOG_LEVEL:-3}
declare -g LOG_FILE=${LOG_FILE:-debug.log}
# 对象 print 方法属于纯输出接口：不得调用任何 log_*，包括其它对象的日志。

#-------------------------------------------------------------------------------
# 公共日志函数共用的选项解析器。
# log_opts OPTS_ASSOC ARGS_ARRAY [ARG...]
#
# bool开关:
#   -q: 屏蔽打印到标准错误
#   -Q: 不打印到文件只打印到标准错误
#         -q 和 -Q 互斥，如果都没有，就是两个都打印
#   -c: 追加堆栈信息，默认情况下 log_err 本身就追加堆栈，但是如果用户在某些
#         关键的调用路径，想让别的函数也打印堆栈，可显式传入这个bool开关
# 单值:
#   -f: 打印到指定的文件中，不使用默认文件
#
# 安全多值:
#   -x: 后面跟的是 x 树，需要用 x_dump 打印(默认开启排序)
#   -O: 后面跟的是 xo 对象，需要用对象的 print 方法打印
#       print 方法内不得调用 log_*
#   -V: 普通的 shell 变量名，可以是标量、索引数组或关联数组
#   -t: 给日志追加 tag；多个 tag 用 | 连接
#
# --: 后面的所有参数都作为位置参数（消息），不再解析选项。
log_opts ()
{
    local _log_target_opts=$1 _log_target_args=$2
    local -n _log_parser_opts=$_log_target_opts
    local -n _log_parser_args=$_log_target_args
    shift 2
    _log_parser_opts=() ; _log_parser_args=()

    if [[ "${1-}" == '--' ]] ; then
        # 只按第一个参数是否为 -- 做短路，不判断参数数量。
        shift
        _log_parser_args=("$@")
    else
        # 传递最原始的目标名；别名只在本函数内使用。
        opts_parse "q| Q| c| f|: x|& O|& V|& t|&" \
            "$_log_target_opts" "$_log_target_args" "$@"
    fi
}

#-------------------------------------------------------------------------------
# 把变量格式化成日志文本；标量用 name = 'value'，数组逐项打印。
_log_var_block ()
{
    local _log_name=$1
    local _log_attrs _log_out

    if [[ "$_log_name" != [A-Za-z_]*([A-Za-z0123456789_]) ]] ; then
        REPLY="$_log_name = <unset>"
        return 0
    fi

    # 先绑定 nameref；${!ref@a} 对空数组也能看到 a/A。
    # 这样正常数组路径不需要 declare -p，也不会触发命令替换 fork。
    local -n _log_ref=$_log_name
    _log_attrs=${!_log_ref@a}
    if [[ -z "$_log_attrs" ]] ; then
        # 属性为空只可能是：非空标量、空标量、未设置。
        if [[ -n "${_log_ref-}" ]] ; then
            : # 有值，一定是已设置的字符串。
        elif ! declare -p "$_log_name" &>/dev/null ; then
            # 空值且声明也不存在，就是未设置变量。
            REPLY="$_log_name = <unset>"
            return 0
        fi
    fi

    if [[ "$_log_attrs" == *A* ]] ; then
        local _log_key
        _log_out="$_log_name:"
        for _log_key in "${!_log_ref[@]}" ; do
            _log_out+=$'\n'"    [${_log_key@Q}] => ${_log_ref[$_log_key]@Q}"
        done
    elif [[ "$_log_attrs" == *a* ]] ; then
        local _log_key
        _log_out="$_log_name:"
        for _log_key in "${!_log_ref[@]}" ; do
            _log_out+=$'\n'"    [${_log_key}] = ${_log_ref[$_log_key]@Q}"
        done
    else
        _log_out="$_log_name = ${_log_ref@Q}"
    fi
    REPLY=$_log_out
}

# 捕获 x_dump / 对象 print 的标准输出；Bash 5.3+ 用透明命令替换。
_log_x_dump ()
{
    if ((BASH_GRAMMAR[current_shell_process_replace])) ; then
        REPLY=${ x_dump "$1" '' 4 15; }
    else
        REPLY=$(x_dump "$1" '' 4 15)
    fi
}

_log_obj_print ()
{
    if ((BASH_GRAMMAR[current_shell_process_replace])) ; then
        REPLY=${ xo_call "$1" print; }
    else
        REPLY=$(xo_call "$1" print)
    fi
}

#-------------------------------------------------------------------------------
# 返回调用栈。日志内部帧不打印，只保留业务调用者及其上层。
log_call_trace ()
{
    REPLY=$'Call stack:\n'
    local -i _log_i _log_n=0
    local _log_fn _log_tmp
    for ((_log_i=1; _log_i<${#FUNCNAME[@]}; _log_i++)) ; do
        _log_fn=${FUNCNAME[$_log_i]}
        case "$_log_fn" in
            _log|log_dbg|log_info|log_warn|log_err|log_opts)
                continue
                ;;
        esac
        ((_log_n++))
        printf -v _log_tmp '    %03d %s() at %s:%s\n' \
            "$_log_n" "$_log_fn" \
            "${BASH_SOURCE[$_log_i]}" \
            "${BASH_LINENO[_log_i-1]}"
        REPLY+="$_log_tmp"
    done
}

#-------------------------------------------------------------------------------
# 底层输出入口。公共函数负责级别短路；这里负责解析选项、组织消息和输出。
_log ()
{
    local _log_lvl=$1 _log_default_trace=$2
    shift 2

    local -A _log_opts=()
    local -a _log_args=()
    log_opts _log_opts _log_args "$@" || return 1

    local -i _log_mode=3
    if [[ -n "${_log_opts[q]+_}" ]] ; then
        if [[ -n "${_log_opts[Q]+_}" ]] ; then
            die ERR "log: -q and -Q are mutually exclusive"
            return 1
        fi
        _log_mode=2
    elif [[ -n "${_log_opts[Q]+_}" ]] ; then
        _log_mode=1
    fi

    local _log_file=${_log_opts[f]-$LOG_FILE}
    if [[ -z "$_log_file" ]] ; then
        ((_log_mode &= ~2))
    fi

    local _log_tag=null
    if [[ -n "${_log_opts[t]+_}" ]] ; then
        _log_tag=${_log_opts[t]// /|}
    fi

    # 位置参数按 "$*" 语义用空格连接；不设置局部 IFS，避免遮蔽用户 IFS。
    local -a _log_parts=()
    local _log_part='' _log_arg
    if ((${#_log_args[@]})) ; then
        _log_part=${_log_args[0]}
        for _log_arg in "${_log_args[@]:1}" ; do
            _log_part+=" $_log_arg"
        done
        [[ -n "$_log_part" ]] && _log_parts+=("$_log_part")
    fi

    if [[ -n "${_log_opts[V]+_}" ]] ; then
        local _log_var
        for _log_var in ${_log_opts[V]} ; do
            _log_var_block "$_log_var"
            [[ -n "$REPLY" ]] && _log_parts+=("$REPLY")
        done
    fi

    if [[ -n "${_log_opts[x]+_}" ]] ; then
        local _log_tree
        for _log_tree in ${_log_opts[x]} ; do
            _log_x_dump "$_log_tree"
            [[ -n "$REPLY" ]] && _log_parts+=("$REPLY")
        done
    fi

    if [[ -n "${_log_opts[O]+_}" ]] ; then
        local _log_obj
        for _log_obj in ${_log_opts[O]} ; do
            _log_obj_print "$_log_obj"
            [[ -n "$REPLY" ]] && _log_parts+=("$REPLY")
        done
    fi

    local -i _log_with_trace=$_log_default_trace
    if [[ -n "${_log_opts[c]+_}" ]] ; then
        _log_with_trace=1
    fi
    if ((_log_with_trace)) ; then
        log_call_trace
        [[ -n "$REPLY" ]] && _log_parts+=("$REPLY")
    fi

    local _log_msg='' _log_part_join
    if ((${#_log_parts[@]})) ; then
        _log_msg=${_log_parts[0]}
        for _log_part_join in "${_log_parts[@]:1}" ; do
            _log_msg+=$'\n'"$_log_part_join"
        done
    fi

    local _log_ts
    printf -v _log_ts '%(%y-%m-%d %H:%M:%S)T' -1

    # FUNCNAME[2] 是业务调用者，BASH_LINENO[1] 是业务代码行号。
    local _log_caller="${FUNCNAME[2]:-main}:${BASH_LINENO[1]:-0}"
    local _log_line
    printf -v _log_line '[%s] [%-4s] [%s] [%s] %s\n' \
        "$_log_ts" "$_log_lvl" "$_log_tag" "$_log_caller" "$_log_msg"

    ((_log_mode & 1)) && printf '%s' "$_log_line" >&2
    if ((_log_mode & 2)) && [[ -n "$_log_file" ]] ; then
        printf '%s' "$_log_line" >>"$_log_file"
    fi
    return 0
}

#-------------------------------------------------------------------------------
log_dbg ()
{
    ((LOG_LEVEL>=4)) || return 0
    _log DBG 0 "$@"
}

#-------------------------------------------------------------------------------
log_info ()
{
    ((LOG_LEVEL>=3)) || return 0
    _log INFO 0 "$@"
}

#-------------------------------------------------------------------------------
log_warn ()
{
    ((LOG_LEVEL>=2)) || return 0
    _log WARN 0 "$@"
}

#-------------------------------------------------------------------------------
log_err ()
{
    ((LOG_LEVEL>=1)) || return 0
    _log ERR 1 "$@"
}

#-------------------------------------------------------------------------------

return 0

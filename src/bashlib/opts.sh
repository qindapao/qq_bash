declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[opts]++)) && return 0

. "${BASH_SOURCE[0]%/*}/grammar.sh" || return 1

# 由于是底层原子模块，只默认使用 _ 变量名防呆,调用者引用变量不要用 _ 开头
#
# opts_parse SPEC OPTS_ASSOC REMAINDER_ARRAY [ARG...]
#   SPEC: 用空格分隔的选项定义；不支持 TAB。
#   OPTS_ASSOC: 输出关联数组，选项名 -> 值。
#   REMAINDER_ARRAY: 输出索引数组，未被选项消费的参数。
#   ARG...: 要解析的参数，通常直接传 "$@"。
#
# 定义格式（必须且只能有一个 '|'，左侧短名，右侧长名）：
#
#                 布尔开关          单值             重复值
#   双名          s|long             s|long:          s|long+
#   纯短          s|                 s|:             s|+
#   纯长          |long              |long:           |long+
#
#   其中 s 是短名，long 是长名；一侧为空表示没有这一侧，两侧不能同时为空。
#   例子：
#     双名：   v|verbose      f|file:        i|include+
#     纯短：   q|             o|:            n|+
#     纯长：   |dry-run       |timeout:      |tag+
#
#   后缀写在整条定义的末尾，后缀决定选项的参数形态：
#     (无后缀)  布尔开关；只写选项本身(-v 或 --verbose)，出现即写 1，不跟参数
#     ':'       单值参数；-f val、-fval、--file val、--file=val 都可以；
#               多次传入覆盖，最后一次生效
#     '+'       重复值参数；参数写法和 ':' 相同；多次传入按出现顺序用 $'\034'
#               拼接
#
#   ':' 和 '+' 都需要参数；'+' 只是在 ':' 的基础上额外允许重复。
#   因此不存在“重复布尔开关”的后缀。带值的长选项支持 --name= 形式，
#   所以 --tag= 表示空值。
#
#   '+' 的值不能包含内部列表分隔符 $'\034'；否则 opts_parse 会直接报错，
#   避免 opts_list 还原时静默拆错。单值 ':' 不拼接，可以保存含 $'\034'
#   的值。
#
# 名称约束：
#   - 短名非空时必须是一个 ASCII 字母或数字；
#   - 长名非空时必须匹配 [A-Za-z0123456789][A-Za-z0123456789_.-]*；
#   - 单字符长名合法，例如 |x；
#   - 纯短选项必须显式写右侧空，例如 q|；
#   - 同一个 SPEC 中短名不能重复，长名不能重复；
#   - SPEC 可以为空或只含空格，此时不解析选项，全部参数进入 REMAINDER_ARRAY。
#
# 选项值写入 OPTS_ASSOC 的键规则：
#   - 同时有短名和长名（如 f|file:）：只写短名键；长名只用于输入识别；
#   - 只有短名（如 q|、q|:）：只写短名键；
#   - 只有长名（如 |dry-run、|timeout:）：只写长名键；
#   - 重复选项（+）：按上述键规则写入；双名选项的短键保存拼接值。
#
# opts_parse 不清空 OPTS_ASSOC；调用方可以预置默认值。复用同一关联数组时，
# 如果不希望继承旧键，需要调用方先自行清空。
#
# 双名选项的默认值只认短键。调用方若只预置了长键，解析前会把默认值迁移到
# 短键并删除长键；若长短键都预置且值不同，opts_parse 直接报错。
# 重复选项的默认值使用同样的拼接形式，可包含 $'\034' 分隔的多个元素；
# 解析时若再次出现该选项，会在默认值后继续追加。
# 选项未出现在参数中时：
#   - 调用方没有预置该键时，OPTS_ASSOC 中没有对应键；
#   - 调用方预置了默认值时，默认值保留。
# 选项出现但值为空时，键仍然存在，值为空字符串。
#
# 支持标准结束符 '--'；遇到第一个非选项参数后停止解析（getopts 语义）。
# 调用契约：非空 SPEC 且有位置参数时，应在最后一个选项后写 '--'，再传位置
# 参数；否则以 '-' 开头的位置参数会被 getopts 当成选项。
# 需要参数的长选项无 '=' 时，取紧随其后的一个参数作为值，不检查它是否以
# '-' 开头。
#
# opts_list OUT_ARRAY JOINED
#   把重复选项的拼接值还原成索引数组。空字符串视为一个空元素。
#   双名选项使用短键；纯长选项使用长键。
#   调用前应通过 ${opts[KEY]+x} 确认该键存在；它可能来自实际参数，也可能来自
#   调用方预置的默认值。

opts_parse ()
{
    if (($# < 3)); then
        die ERR "opts_parse: SPEC OPTS_ASSOC REMAINDER_ARRAY [ARG...] required"
        return 1
    fi

    local _spec=$1

    # SPEC 只按空格分词；TAB/换行不拆分，随后会被名称校验拒绝。
    local IFS=' '
    local -n _opts=$2 _args=$3
    # 不声明也不设置 OPTERR：_short_str 以 ':' 开头，getopts 已是静默模式。
    local _sep=$'\034' \
          OPTIND=1 OPTARG _opt _short_str=':' \
          _item _short _long _suffix _value _raw _label _key
    local -i _has_arg _repeat _has_eq
    local -A _l_2_s=() _s_2_l=() _l_has_arg=() _l_repeat=() \
             _s_has_arg=() _s_repeat=()

    # _opts 不能初始化为空，因为参数可能有默认值，默认值必须在参数解析前完成
    _args=() ; shift 3

    # 没有定义任何选项时，不做任何选项识别，所有参数原样进入剩余数组。
    if [[ -z "${_spec// /}" ]]; then
        _args=("$@") ; return 0
    fi

    # ---------------------------------------------------------------- 解析定义
    for _item in $_spec ; do
        _suffix=
        if [[ "$_item" == *: || "$_item" == *+ ]]; then
            _suffix=${_item: -1}
            _item=${_item%?}
        fi

        if [[ "$_item" != *'|'* ]]; then
            die ERR "opts_parse: option definition must contain '|': ${_item@Q}"
            return 1
        fi

        _short=${_item%%|*} _long=${_item#*|}
        if [[ -z "$_short" && -z "$_long" ]]; then
            die ERR "opts_parse: option name can not be empty"
            return 1
        fi

        if [[ -n "$_short" &&
              "$_short" != @([A-Za-z]|[0123456789]) ]] ; then
            die ERR "opts_parse: invalid short option name ${_short@Q}"
            return 1
        fi
        if [[ -n "$_long" &&
              "$_long" != @([A-Za-z0123456789])*([A-Za-z0123456789_.-]) ]]; then
            die ERR "opts_parse: invalid long option name ${_long@Q}"
            return 1
        fi

        _has_arg=0 _repeat=0
        if [[ "$_suffix" == ':' ]]; then
            _has_arg=1
        elif [[ "$_suffix" == '+' ]]; then
            _has_arg=1 _repeat=1
        fi

        if [[ -n "$_short" ]]; then
            if [[ -n "${_s_2_l[$_short]+x}" ]]; then
                die ERR "opts_parse: duplicate short option -$_short"
                return 1
            fi
            _s_2_l[$_short]=$_long _s_has_arg[$_short]=$_has_arg
            _s_repeat[$_short]=$_repeat _short_str+=$_short
            if ((_has_arg)); then
                _short_str+=':'
            fi
        fi

        if [[ -n "$_long" ]]; then
            if [[ -n "${_l_2_s[$_long]+x}" ]]; then
                die ERR "opts_parse: duplicate long option --$_long"
                return 1
            fi
            _l_2_s[$_long]=$_short _l_has_arg[$_long]=$_has_arg
            _l_repeat[$_long]=$_repeat
        fi
    done

    # 双名选项只保留短键；把预置在长键上的默认值迁移到短键。
    # 没有预置默认值时无需遍历选项定义。
    if ((${#_opts[@]})) ; then
        for _long in "${!_l_2_s[@]}" ; do
            _short=${_l_2_s[$_long]}
            [[ -n "$_short" && "$_short" != "$_long" ]] || continue
            [[ -n "${_opts[$_long]+_}" ]] || continue
            if [[ -n "${_opts[$_short]+_}" ]] ; then
                [[ "${_opts[$_short]}" == "${_opts[$_long]}" ]] || {
                    die ERR "opts_parse: conflicting defaults for -$_short / --$_long"
                    return 1
                }
            else
                _opts[$_short]=${_opts[$_long]}
            fi
            unset -v "_opts[$_long]"
        done
    fi

    # 开头的 ':' 让 getopts 静默返回 '?' / ':'；末尾的 '-:' 把 --name
    # 识别成“选项名为 '-'”的长选项，OPTARG 就是 name 或 name=value。
    _short_str+='-:'

    # ---------------------------------------------------------------- 解析参数
    while getopts "$_short_str" _opt; do
        case "$_opt" in
            '?')
                die ERR "opts_parse: unknown option -$OPTARG"
                return 1
                ;;
            ':')
                die ERR "opts_parse: option -$OPTARG requires an argument"
                return 1
                ;;
            '-')
                _raw=$OPTARG _has_eq=0
                if [[ "$_raw" == *=* ]]; then
                    _long=${_raw%%=*} _value=${_raw#*=} _has_eq=1
                else
                    _long=$_raw _value=
                fi

                if [[ "$_long" != \
                        @([A-Za-z0123456789])*([A-Za-z0123456789_.-]) ]]; then
                    die ERR "opts_parse: invalid long option --$_long"
                    return 1
                fi
                if [[ -z "${_l_2_s[$_long]+x}" ]]; then
                    die ERR "opts_parse: unknown option --$_long"
                    return 1
                fi

                _short=${_l_2_s[$_long]} _has_arg=${_l_has_arg[$_long]}
                _repeat=${_l_repeat[$_long]}

                if ((_has_arg == 0)); then
                    if ((_has_eq)); then
                        die ERR "opts_parse: option --$_long does not" \
                                "take an argument"
                        return 1
                    fi
                    _value=1 _repeat=0
                elif ((_has_eq == 0)); then
                    if ((OPTIND > $#)); then
                        die ERR "opts_parse: option --$_long requires" \
                                "an argument"
                        return 1
                    fi
                    _value=${!OPTIND} OPTIND=$((OPTIND + 1))
                fi
                ;;
            *)
                _short=$_opt _long=${_s_2_l[$_short]-}
                _has_arg=${_s_has_arg[$_short]} _repeat=${_s_repeat[$_short]}
                if ((_has_arg)); then
                    _value=$OPTARG
                else
                    _value=1 _repeat=0
                fi
                ;;
        esac

        if ((_repeat)) && [[ "$_value" == *"$_sep"* ]]; then
            if [[ -n "$_long" ]]; then
                _label="--$_long"
            else
                _label="-$_short"
            fi
            die ERR "opts_parse: repeated option $_label value contains" \
                    "reserved list separator"
            return 1
        fi

        # 双名选项只写短键；纯长选项才写长键。
        if [[ -n "$_short" ]]; then
            _key=$_short
        else
            _key=$_long
        fi
        if ((_repeat)) && [[ -n "${_opts[$_key]+_}" ]]; then
            _opts[$_key]+=$_sep$_value
        else
            _opts[$_key]=$_value
        fi
    done

    _args=("${@:OPTIND}") ; return 0
}

# opts_list OUT_ARRAY JOINED
opts_list ()
{
    if (($# < 2)); then
        die ERR "opts_list: OUT_ARRAY JOINED required"
        return 1
    fi

    local -n _ol_out=$1
    local IFS=$'\034' -

    # opts_parse 可能产生空值，或以分隔符结尾的值（最后一个值为空时）。
    # 无条件补一个分隔符，保证空字符串在分词后仍是一个空元素，末尾空字段
    # 也不会被 word splitting 丢掉。
    # 'local -' 会保存 shell 选项，因此 set -f 在函数返回时自动恢复。
    set -f ; _ol_out=($2$IFS)
    return 0
}

return 0

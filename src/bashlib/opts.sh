declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[opts]++)) && return 0

. "${BASH_SOURCE[0]%/*}/grammar.sh" || return 1

# 选项定义缓存：SPEC -> 内部缓存 ID。
# 每个 ID 复用六个映射和一个最终 getopts 串；只缓存成功解析的定义。
declare -gA _OPTS_CACHE_IDS=()
declare -ga _OPTS_CACHE_SHORT_STR=()
declare -gi _OPTS_CACHE_NEXT=0

# 这个变量故意不加_前缀就是提示外部可以local化临时处理
declare -gi OPTS_CACHE_ENABLED=0

# 全局开关：默认关闭。enable 后才复用 SPEC 元数据；
# disable 只停止使用缓存，不清理已缓存条目。
opts_cache_enable () { OPTS_CACHE_ENABLED=1 ; return 0 ; }
opts_cache_disable () { OPTS_CACHE_ENABLED=0 ; return 0 ; }

# 清空内部选项定义缓存；不改变 toggle 状态。
# 适用于测试、重新配置或需要释放元数据的关闭路径。
opts_cache_clear ()
{
    local _opts_clear_id
    for _opts_clear_id in "${_OPTS_CACHE_IDS[@]}" ; do
        unset -v "_OPTS_CACHE_${_opts_clear_id}_l2s" \
                  "_OPTS_CACHE_${_opts_clear_id}_s2l" \
                  "_OPTS_CACHE_${_opts_clear_id}_l_has_arg" \
                  "_OPTS_CACHE_${_opts_clear_id}_l_repeat" \
                  "_OPTS_CACHE_${_opts_clear_id}_s_has_arg" \
                  "_OPTS_CACHE_${_opts_clear_id}_s_repeat"
    done
    _OPTS_CACHE_IDS=() _OPTS_CACHE_SHORT_STR=() _OPTS_CACHE_NEXT=0
    return 0
}

# 由于是底层原子模块，只默认使用 _ 变量名防呆,调用者引用变量不要用 _ 开头
#
# opts_parse SPEC OPTS_ASSOC REMAINDER_ARRAY [ARG...]
#   SPEC: 用空格分隔的选项定义；不支持 TAB。调用时应整体加引号，避免调用方
#         先做 pathname expansion。函数内部按空格分词时也会关闭 glob。
#   OPTS_ASSOC: 输出关联数组，选项名 -> 值。
#   REMAINDER_ARRAY: 输出索引数组，未被选项消费的参数。
#   ARG...: 要解析的参数，通常直接传 "$@"。
#
# 定义格式（必须且只能有一个 '|'，左侧短名，右侧长名）：
#
#                 布尔开关          单值             重复值          安全重复值
#   双名          s|long             s|long:          s|long+         s|long&
#   纯短          s|                 s|:             s|+             s|&
#   纯长          |long              |long:           |long+          |long&
#
#   其中 s 是短名，long 是长名；一侧为空表示没有这一侧，两侧不能同时为空。
#   例子：
#     双名：   v|verbose      f|file:        i|include+       f|file&
#     纯短：   q|             o|:            n|+             n|&
#     纯长：   |dry-run       |timeout:      |tag+           |tag&
#
#   后缀写在整条定义的末尾，后缀决定选项的参数形态：
#     (无后缀)  布尔开关；只写选项本身(-v 或 --verbose)，出现即写 1，不跟参数
#     ':'       单值参数；-f val、-fval、--file val、--file=val 都可以；
#               多次传入覆盖，最后一次生效
#     '+'       不安全的重复值参数；参数写法和 ':' 相同；多次传入按出现顺序
#               用 $'\034' 拼接
#     '&'       安全的重复值参数；参数写法和 ':' 相同；多次传入按出现顺序用空格
#               拼接。值必须满足：printf '%q' 的输出与值本身逐字节相同；空值、
#               空白以及任何需要转义的值/位置都会被拒绝。%q 会转义
#               * ? [ ] ( ) | ! 等 glob/extglob 元字符；@ 和 + 虽是裸安全字符，
#               但没有括号不能组成 extglob。安全值不限于 ASCII；可打印 UTF-8
#               （例如中文）在当前 Bash/locale 下若 %q 输出不变即可通过。
#               # 和 ~ 有位置差异：开头的 #/~ 需要转义；非开头通常可裸写，
#               但紧跟在 : 或 = 后面的 ~ 仍会被 %q 转义。
#
#   ':' 和 '+' 和 '&' 都需要参数；'+' 和 '&' 只是在 ':' 的基础上额外允许重复。
#   因此不存在“重复布尔开关”的后缀。带值的长选项支持 --name= 形式，
#   所以 --tag= 表示空值。
#
#   '+' 的值不能包含内部列表分隔符 $'\034'；否则 opts_parse 会直接报错，
#   避免 opts_list 还原时静默拆错。单值 ':' 不拼接，可以保存含 $'\034'
#   的值。
#   '&' 的结果是空格分隔的安全 word 列表，直接用 opts_list 只会得到一项；
#   调用方应把它当安全参数串使用，或按空格拆分。'+' 才交给 opts_list。
#   安全值不含空白和 glob 元字符；默认 IFS 下可直接 for x in $list，
#   不需要 set -f。若调用方修改了 IFS，拆分规则由调用方负责。
#   '&' 的预置默认值也必须是非空安全 word 列表；本函数会按空格拆分并校验。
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
#   - 重复选项（+ 和 &）：按上述键规则写入；双名选项的短键保存拼接值。
#
# opts_parse 不清空 OPTS_ASSOC；调用方可以预置默认值。复用同一关联数组时，
# 如果不希望继承旧键，需要调用方先自行清空。
#
# 双名选项的默认值只认短键。调用方若只预置了长键，解析前会把默认值迁移到
# 短键并删除长键；若长短键都预置且值不同，opts_parse 直接报错。
# 重复选项的默认值使用同样的拼接形式：'+' 用 $'\034'，'&' 用空格分隔；
# 解析时若再次出现该选项，会在默认值后继续追加。
# 选项未出现在参数中时：
#   - 调用方没有预置该键时，OPTS_ASSOC 中没有对应键；
#   - 调用方预置了默认值时，默认值保留。
# 选项出现但值为空时：':'/'+' 的键仍然存在，值为空字符串；'&' 不接受空值。
#
# 支持标准结束符 '--'；遇到第一个非选项参数后停止解析（getopts 语义）。
# 调用契约：非空 SPEC 且有位置参数时，应在最后一个选项后写 '--'，再传位置
# 参数；否则以 '-' 开头的位置参数会被 getopts 当成选项。
# 需要参数的长选项无 '=' 时，取紧随其后的一个参数作为值，不检查它是否以
# '-' 开头。
#
# opts_list OUT_ARRAY JOINED
#   把 '+' 重复选项的 $'\034' 拼接值还原成索引数组。空字符串视为一个空元素。
#   '&' 的安全值用空格拼接，不使用本函数；直接当空格分隔的安全 word 列表用。
#   双名选项使用短键；纯长选项使用长键。
#   调用前应通过 ${opts[KEY]+x} 确认该键存在；它可能来自实际参数，也可能来自
#   调用方预置的默认值。

opts_parse ()
{
    if (($# < 3)); then
        die ERR "opts_parse: SPEC OPTS_ASSOC REMAINDER_ARRAY [ARG...] required"
        return 1
    fi

    # SPEC 只按空格分词；关闭 pathname expansion，避免 SPEC 中的 glob 字符
    # 被当前目录里的文件名改写。local - 会在函数返回时恢复调用方选项。
    local -
    set -f
    local _spec=$1

    # SPEC 只按空格分词；TAB/换行不拆分，随后会被名称校验拒绝。
    local IFS=' '
    local -n _opts=$2 _args=$3
    # 不声明也不设置 OPTERR：_short_str 以 ':' 开头，getopts 已是静默模式。
    local _sep=$'\034' \
          OPTIND=1 OPTARG _opt _short_str=':' _safe_value \
          _item _short _long _suffix _value _raw _label _key _word
    local -i _has_arg _repeat _has_eq

    # _opts 不能初始化为空，因为参数可能有默认值，默认值必须在参数解析前完成
    _args=() ; shift 3

    # 没有定义任何选项时，不做任何选项识别，所有参数原样进入剩余数组。
    if [[ -z "${_spec// /}" ]]; then
        _args=("$@") ; return 0
    fi

    local _opts_cid= _opts_cnew=0
    if ((OPTS_CACHE_ENABLED)) ; then
        _opts_cid=${_OPTS_CACHE_IDS[$_spec]-}
    fi
    if [[ -z "$_opts_cid" ]] ; then
        _opts_cnew=1
        local -A _l_2_s=() _s_2_l=()
        local -iA _l_has_arg=() _l_repeat=() _s_has_arg=() _s_repeat=()
    else
        local -n _l_2_s="_OPTS_CACHE_${_opts_cid}_l2s" \
                 _s_2_l="_OPTS_CACHE_${_opts_cid}_s2l" \
                 _l_has_arg="_OPTS_CACHE_${_opts_cid}_l_has_arg" \
                 _l_repeat="_OPTS_CACHE_${_opts_cid}_l_repeat" \
                 _s_has_arg="_OPTS_CACHE_${_opts_cid}_s_has_arg" \
                 _s_repeat="_OPTS_CACHE_${_opts_cid}_s_repeat"
    fi

    # ---------------------------------------------------------------- 解析定义
    if ((_opts_cnew)) ; then
        for _item in $_spec ; do
            _suffix=
            if [[ "$_item" == *: || "$_item" == *+ || "$_item" == *'&' ]]; then
                _suffix=${_item: -1}
                _item=${_item%?}
            fi

            if [[ "$_item" != *'|'* ]]; then
                die ERR "opts_parse: option definition must" \
                        "contain '|': ${_item@Q}"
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
                  "$_long" != \
                  @([A-Za-z0123456789])*([A-Za-z0123456789_.-]) ]]; then
                die ERR "opts_parse: invalid long option name ${_long@Q}"
                return 1
            fi
            _has_arg=0 _repeat=0
            if [[ "$_suffix" == ':' ]]; then
                _has_arg=1
            elif [[ "$_suffix" == '+' ]]; then
                _has_arg=1 _repeat=1
            elif [[ "$_suffix" == '&' ]]; then
                _has_arg=1 _repeat=2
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

        # 解析成功后建立缓存，避免把失败 SPEC 留下的 map 暴露给清理逻辑。
        _short_str+='-:'
        if ((OPTS_CACHE_ENABLED)) ; then
            ((_OPTS_CACHE_NEXT++))
            _opts_cid=$_OPTS_CACHE_NEXT
            declare -gA "_OPTS_CACHE_${_opts_cid}_l2s=()" \
                        "_OPTS_CACHE_${_opts_cid}_s2l=()"
            declare -giA "_OPTS_CACHE_${_opts_cid}_l_has_arg=()" \
                         "_OPTS_CACHE_${_opts_cid}_l_repeat=()" \
                         "_OPTS_CACHE_${_opts_cid}_s_has_arg=()" \
                         "_OPTS_CACHE_${_opts_cid}_s_repeat=()"
            local -n _opts_cl2s="_OPTS_CACHE_${_opts_cid}_l2s" \
                     _opts_cs2l="_OPTS_CACHE_${_opts_cid}_s2l" \
                     _opts_cl_has_arg="_OPTS_CACHE_${_opts_cid}_l_has_arg" \
                     _opts_cl_repeat="_OPTS_CACHE_${_opts_cid}_l_repeat" \
                     _opts_cs_has_arg="_OPTS_CACHE_${_opts_cid}_s_has_arg" \
                     _opts_cs_repeat="_OPTS_CACHE_${_opts_cid}_s_repeat"
            local _opts_ckey
            for _opts_ckey in "${!_l_2_s[@]}" ; do
                _opts_cl2s[$_opts_ckey]=${_l_2_s[$_opts_ckey]}
            done
            for _opts_ckey in "${!_s_2_l[@]}" ; do
                _opts_cs2l[$_opts_ckey]=${_s_2_l[$_opts_ckey]}
            done
            for _opts_ckey in "${!_l_has_arg[@]}" ; do
                _opts_cl_has_arg[$_opts_ckey]=${_l_has_arg[$_opts_ckey]}
            done
            for _opts_ckey in "${!_l_repeat[@]}" ; do
                _opts_cl_repeat[$_opts_ckey]=${_l_repeat[$_opts_ckey]}
            done
            for _opts_ckey in "${!_s_has_arg[@]}" ; do
                _opts_cs_has_arg[$_opts_ckey]=${_s_has_arg[$_opts_ckey]}
            done
            for _opts_ckey in "${!_s_repeat[@]}" ; do
                _opts_cs_repeat[$_opts_ckey]=${_s_repeat[$_opts_ckey]}
            done
            _OPTS_CACHE_SHORT_STR[$_opts_cid]=$_short_str
            _OPTS_CACHE_IDS[$_spec]=$_opts_cid
        fi
    else
        _short_str=${_OPTS_CACHE_SHORT_STR[$_opts_cid]}
    fi

    # 双名选项只保留短键；把预置在长键上的默认值迁移到短键。
    # 没有预置默认值时无需遍历选项定义。
    if ((${#_opts[@]})) ; then
        for _long in "${!_l_2_s[@]}" ; do
            _short=${_l_2_s[$_long]}
            [[ -n "$_short" && "$_short" != "$_long" ]] || continue
            [[ -n "${_opts[$_long]+_}" ]] || continue
            if [[ -n "${_opts[$_short]+_}" ]] ; then
                [[ "${_opts[$_short]}" == "${_opts[$_long]}" ]] || {
                    die ERR "opts_parse: conflicting defaults for" \
                            "-$_short / --$_long"
                    return 1
                }
            else
                _opts[$_short]=${_opts[$_long]}
            fi
            unset -v "_opts[$_long]"
        done

        # '&' 的默认值也必须能按空格拆成安全 word；否则直连 for 仍可能 glob。
        for _short in "${!_s_repeat[@]}" ; do
            ((_s_repeat[$_short] == 2)) || continue
            [[ -n "${_opts[$_short]+_}" ]] || continue
            _long=${_s_2_l[$_short]-}
            if [[ -n "$_long" ]]; then
                _label="-$_short/--$_long"
            else
                _label="-$_short"
            fi
            [[ -n "${_opts[$_short]// /}" ]] || {
                die ERR "opts_parse: option $_label default must not be empty"
                return 1
            }
            for _word in ${_opts[$_short]} ; do
                printf -v _safe_value '%q' "$_word"
                if [[ "$_safe_value" != "$_word" ]] ; then
                    die ERR "opts_parse: option $_label default requires" \
                            "a shell-safe value: word ${_word@Q};" \
                            "printf %q gives $_safe_value"
                    return 1
                fi
            done
        done
        for _long in "${!_l_repeat[@]}" ; do
            ((_l_repeat[$_long] == 2)) || continue
            _short=${_l_2_s[$_long]-}
            [[ -z "$_short" ]] || continue
            [[ -n "${_opts[$_long]+_}" ]] || continue
            _label="--$_long"
            [[ -n "${_opts[$_long]// /}" ]] || {
                die ERR "opts_parse: option $_label default must not be empty"
                return 1
            }
            for _word in ${_opts[$_long]} ; do
                printf -v _safe_value '%q' "$_word"
                if [[ "$_safe_value" != "$_word" ]] ; then
                    die ERR "opts_parse: option $_label default requires" \
                            "a shell-safe value: word ${_word@Q};" \
                            "printf %q gives $_safe_value"
                    return 1
                fi
            done
        done
    fi

    # 开头的 ':' 让 getopts 静默返回 '?' / ':'；末尾的 '-:' 把 --name
    # 识别成“选项名为 '-'”的长选项，OPTARG 就是 name 或 name=value。
    # 这段串已在上面的缓存建立阶段生成并保存。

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

        if [[ -n "$_short" ]]; then
            _label="-$_short"
            if [[ -n "$_long" ]]; then
                _label+="/--$_long"
            fi
        else
            _label="--$_long"
        fi

        if ((_repeat==1)) && [[ "$_value" == *"$_sep"* ]]; then
            die ERR "opts_parse: repeated option $_label value contains" \
                    "reserved list separator"
            return 1
        elif ((_repeat==2)) ; then
            # 安全值就是 printf '%q' 输出与原文完全相同；空串也不安全。
            # %q 会转义 * ? [ ] 等 glob 字符，因此安全值不会触发 pathname 展开；
            # 它也负责开头的 #/~ 以及紧跟 :/= 的 ~ 等位置差异。
            printf -v _safe_value '%q' "$_value"
            if [[ "$_safe_value" != "$_value" ]] ; then
                die ERR "opts_parse: option $_label requires a" \
                        "shell-safe value:" \
                        "value ${_value@Q}; printf %q gives $_safe_value"
                return 1
            fi
        fi

        # 双名选项只写短键；纯长选项才写长键。
        if [[ -n "$_short" ]]; then
            _key=$_short
        else
            _key=$_long
        fi
        if ((_repeat==1)) && [[ -n "${_opts[$_key]+_}" ]]; then
            _opts[$_key]+=$_sep$_value
        elif ((_repeat==2)) && [[ -n "${_opts[$_key]+_}" ]]; then
            _opts[$_key]+=" $_value"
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

declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[file]++)) && return 0

# file_list / file_merge 是带选项解析的公开入口，不作为热路径使用。

. "${BASH_SOURCE[0]%/*}/grammar.sh"
. "${BASH_SOURCE[0]%/*}/opts.sh"

# 两个入口共享的文件选择选项：-f 直接文件名，-g glob 模式。
readonly _FILE_INPUT_OPTIONS='f|+ g|+'

#-------------------------------------------------------------------------------

# 列出文件。
# -o OUT_ARRAY  必填：输出数组变量名
# -f FILE       直接文件名，可重复
# -g PATTERN    单条 glob 模式，可重复；按整体处理，可含空格
#               只做路径名展开，不做 brace/tilde 展开
file_list ()
{
    local -A opts=() ; local -a args=()
    opts_parse "o|: ${_FILE_INPUT_OPTIONS}" opts args "$@"

    [[ -n "${opts[o]:-}" ]] || {
        die ERR "file_list: -o OUT_ARRAY required"
        return 1
    }

    local -a files=() globs=()
    if [[ -n "${opts[f]+_}" ]] ; then opts_list files "${opts[f]}" ; fi
    if [[ -n "${opts[g]+_}" ]] ; then opts_list globs "${opts[g]}" ; fi

    local -n o=${opts[o]}
    local -i nullglob=1
    local pat
    o=("${files[@]}")
    if ((${#globs[@]})) ; then
        # 模式按整体展开；临时清空 IFS，避免空格拆分，也避免影响 callback。
        local IFS=
        # 展开模式时必须使用 nullglob；结束后要恢复调用方的 shopt 状态。
        shopt -q nullglob || { shopt -s nullglob ; nullglob=0 ; }
        for pat in "${globs[@]}" ; do o+=( $pat ) ; done
        ((nullglob)) || shopt -u nullglob
    fi

    return 0
}

#-------------------------------------------------------------------------------

# 合并文件。
# -o OUT_FILE   必填：输出文件名
# -f FILE       直接文件名，可重复
# -g PATTERN    单条 glob 模式，可重复；按整体处理，可含空格
#               只做路径名展开，不做 brace/tilde 展开
# -c COMMAND    合并后依次执行的回调命令，可重复；值必须是命令Q字符串列表，
#               每条命令接收当前临时文件路径作为最后一个参数，并把结果写到
#               stdout。
file_merge ()
{
    local -A opts=() ; local -a args=()
    opts_parse "o|: c|+ ${_FILE_INPUT_OPTIONS}" opts args "$@"

    [[ -n "${opts[o]:-}" ]] || {
        die ERR "file_merge: -o OUT_FILE required"
        return 1
    }

    local -a files=() globs=()
    if [[ -n "${opts[f]+_}" ]] ; then opts_list files "${opts[f]}" ; fi
    if [[ -n "${opts[g]+_}" ]] ; then opts_list globs "${opts[g]}" ; fi

    local -i nullglob=1
    local pat
    if ((${#globs[@]})) ; then
        # 模式按整体展开；临时清空 IFS，避免空格拆分，也避免影响 callback。
        local _ifs=$IFS
        local IFS=
        # 展开模式时必须使用 nullglob；结束后要恢复调用方的 shopt 状态。
        shopt -q nullglob || { shopt -s nullglob ; nullglob=0 ; }
        for pat in "${globs[@]}" ; do
            files+=( $pat )
        done
        ((nullglob)) || shopt -u nullglob
        IFS=$_ifs
    fi

    if ((${#files[@]} == 0)) ; then
        die ERR "file_merge: no input files"
        return 1
    fi

    local -a cbs=()
    if [[ -n "${opts[c]+_}" ]] ; then opts_list cbs "${opts[c]}" ; fi

    local src=$(mktemp) dst cb swap ; dst=$src
    if ((${#cbs[@]})) ; then dst=$(mktemp) ; fi

    cat "${files[@]}" > "$src"

    for cb in "${cbs[@]}" ; do
        # Q字符串必须先重新解析成 argv；直接展开变量不会去掉引号。
        local -a "argv=($cb)"
        "${argv[@]}" "$src" > "$dst"
        swap=$src src=$dst dst=$swap
    done

    cat "$src" > "${opts[o]}"
    rm -f -- "$src" "$dst"
    return 0
}

#-------------------------------------------------------------------------------

return 0

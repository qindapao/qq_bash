declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[file]++)) && return 0

# file_list / file_merge 是带选项解析的公开入口，不作为热路径使用。

. "${BASH_SOURCE[0]%/*}/grammar.sh"
. "${BASH_SOURCE[0]%/*}/opts.sh"

# 两个入口共享的文件选择选项：-f 直接文件名，-g raw glob，-G 可信 glob 模板。
readonly _FILE_INPUT_OPTIONS='f|+ g|+ G|+'


_file_collect ()
{
    local -n out=$1
    local -n in_opts=$2
    local -a in_files=() in_globs=() in_templates=()
    local -i nullglob=1 extglob=1 nonempty=0
    local pat tpl file

    if [[ -n "${in_opts[f]+_}" ]] ; then
        opts_list in_files "${in_opts[f]}"
    fi
    if [[ -n "${in_opts[g]+_}" ]] ; then
        opts_list in_globs "${in_opts[g]}"
    fi
    if [[ -n "${in_opts[G]+_}" ]] ; then
        opts_list in_templates "${in_opts[G]}"
    fi
    if [[ -n "${in_opts[s]+_}" ]] ; then
        nonempty=1
    fi

    # glob/G 展开、shopt/IFS/brace 状态恢复原来的逻辑
    if ((${#in_globs[@]} || ${#in_templates[@]})) ; then
        # 展开模式时必须使用 nullglob；结束后要恢复调用方的 shopt 状态。
        shopt -q nullglob || { shopt -s nullglob ; nullglob=0 ; }
        shopt -q extglob || { shopt -s extglob ; extglob=0 ; }
        if ((${#in_globs[@]})) ; then
            # 模式按整体展开；临时清空 IFS，避免空格拆分。
            local _ifs=$IFS IFS=
            for pat in "${in_globs[@]}" ; do in_files+=( $pat ) ; done
            IFS=$_ifs
        fi
        if ((${#in_templates[@]})) ; then
            local - ; set -B
            local -a matches=()
            for tpl in "${in_templates[@]}" ; do
                matches=()
                eval "matches=($tpl)"
                in_files+=( "${matches[@]}" )
            done
        fi
        ((nullglob)) || shopt -u nullglob
        ((extglob)) || shopt -u extglob
    fi

    # 过滤普通文件，按 nonempty 处理 -s
    out=()
    for file in "${in_files[@]}" ; do
        [[ -f "$file" ]] || continue
        ((nonempty)) && [[ ! -s "$file" ]] && continue
        out+=("$file")
    done
    ((${#out[@]})) || return 1
    return 0
}

#-------------------------------------------------------------------------------

# 列出文件。
# -o OUT_ARRAY  必填：输出数组变量名
# -f FILE       直接文件名，可重复
# -g PATTERN    纯 glob 数据，可重复；按整体处理，可含空格
#               只做路径名展开，不做 brace/tilde 展开
# -G TEMPLATE   可信 glob 模板，可重复；变量段用 @Q，其余可手写 extglob
#               支持 ~ 和 brace expansion
#               调用时整体引用该参数；literal 部分会被 eval，不可放入不可信内容
# -s            只保留存在的普通非空文件；默认只保留存在的普通文件
# 返回 0 表示结果数组非空，1 表示没有可用文件。
file_list ()
{
    local -A file_list__opts=() ; local -a args=()
    opts_parse "o|: ${_FILE_INPUT_OPTIONS} s|" file_list__opts args "$@"

    [[ -n "${file_list__opts[o]:-}" ]] || {
        die ERR "file_list: -o OUT_ARRAY required"
        return 1
    }

    _file_collect "${file_list__opts[o]}" file_list__opts
    return $?
}

#-------------------------------------------------------------------------------

# 合并文件。
# -o OUT_FILE   必填：输出文件名
# -f FILE       直接文件名，可重复
# -g PATTERN    纯 glob 数据，可重复；按整体处理，可含空格
#               只做路径名展开，不做 brace/tilde 展开
# -G TEMPLATE   可信 glob 模板，可重复；变量段用 @Q，其余可手写 extglob
#               支持 ~ 和 brace expansion
#               调用时整体引用该参数；literal 部分会被 eval，不可放入不可信内容
# -c COMMAND    合并后依次执行的回调命令，可重复；值必须是命令Q字符串列表，
#               每条命令接收当前临时文件路径作为最后一个参数，并把结果写到
#               stdout。
file_merge ()
{
    local -A file_merge__opts=() ; local -a args=()
    opts_parse "o|: c|+ ${_FILE_INPUT_OPTIONS}" file_merge__opts args "$@"

    [[ -n "${file_merge__opts[o]:-}" ]] || {
        die ERR "file_merge: -o OUT_FILE required"
        return 1
    }

    local -a file_merge__list=()
    if ! _file_collect file_merge__list file_merge__opts ; then
        die ERR "file_merge: no input files"
        return 1
    fi

    local -a cbs=()
    if [[ -n "${file_merge__opts[c]+_}" ]] ; then
        opts_list cbs "${file_merge__opts[c]}"
    fi

    local src=$(mktemp) dst cb swap ; dst=$src
    if ((${#cbs[@]})) ; then dst=$(mktemp) ; fi

    cat "${file_merge__list[@]}" > "$src"

    for cb in "${cbs[@]}" ; do
        # Q字符串必须先重新解析成 argv；直接展开变量不会去掉引号。
        local -a "argv=($cb)"
        "${argv[@]}" "$src" > "$dst"
        swap=$src src=$dst dst=$swap
    done

    cat "$src" > "${file_merge__opts[o]}"
    rm -f -- "$src" "$dst"
    return 0
}

#-------------------------------------------------------------------------------

# 拼接任意文件内容，不 fork；不支持 stdin 和 cat -A。
# 仅用于明确的小配置文件（几十 KB 以内）；普通场景和大文件直接用 cat。
# 性能奇点：WSL 单文件单次调用、文本缓存态约 50KB。
file_cat ()
{
    local file chunk
    local -i rc=0 n
    for file in "$@" ; do
        if [[ ! -f "$file" || ! -r "$file" ]] ; then
            die ERR "file_cat: ${file@Q}: Not a readable regular file."
            rc=1
            continue
        fi
        for ((;;)) ; do
            IFS= read -r -d '' chunk
            n=$?
            if ((n == 0)) ; then
                printf '%s\0' "$chunk"
            else
                [[ -n "$chunk" ]] && printf '%s' "$chunk"
                break
            fi
        done < "$file"
    done

    return $rc
}


#-------------------------------------------------------------------------------

return 0

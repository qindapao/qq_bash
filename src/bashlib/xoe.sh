declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[xoe]++)) && return 0

# xoe.sh — optional snapshot extension for xo.sh.
# Source this file only if you need xo_save / xo_load; xo.sh alone stays
# free of snapshot code.
. "${BASH_SOURCE[0]%/*}/xo.sh" || return 1

#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------
# 快照目录：
#   state.sh          第一行格式版本，其余为 declare -g 声明
#   manifest.txt      格式版本 + hook 顺序；对象清单从 state 推导
#   objects/<obj>/    每个对象自己的外部文件（类 hook 可写多个文件）
#   hooks/<hook>/     用户全局 hook 自己的文件
#
# 不保存函数和类代码；xo_load 必须在类文件已 source、xo_init 已完成后调用。
#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------

# 给用户 hook / 类 hook 使用的公共辅助：保存一组全局变量。
xo_save_declare ()
{
    local file=$1
    shift
    : > "$file" || return 1
    local var
    for var in "$@" ; do
        _xo_save_declare_var "$file" "$var" || return $?
    done
    return 0
}

#-------------------------------------------------------------------------------

# 还原 xo_save_declare 生成的文件。只接受本库生成的可信文件。
xo_load_declare ()
{
    local file=$1
    [[ -f "$file" ]] || {
        die ERR "xo_load_declare: missing ${file@Q}"
        return 1
    }
    . "$file"
}

#-------------------------------------------------------------------------------

# 保存 xo 运行时快照。
# @in  $1=保存目录（默认 $XO_SAVE_DEFAULT_DIR）
#      $@=用户全局 hook 函数名；每个 hook 实现
#          hook save <root_dir> <hook_dir>
# @out <dir>/state.sh / manifest.txt / objects / hooks
# @ret 0=成功 1=任一写入或 hook 失败
xo_save ()
{
    local dir=${1:-"$XO_SAVE_DEFAULT_DIR"}
    (($#)) && shift
    local -a hooks=("$@")
    local state=$dir/state.sh manifest=$dir/manifest.txt
    local tmp=$state.tmp.$$ mtmp=$manifest.tmp.$$
    local var obj cls key hook

    [[ -n "$dir" ]] || {
        die ERR "xo_save: empty save directory"
        return 1
    }
    [[ -n "${_XO_INIT_CALLED:-}" ]] || {
        die ERR "xo_save: xo_init must run before xo_save"
        return 1
    }
    mkdir -p -- "$dir/objects" "$dir/hooks" || return 1

    local -a vars=(
        XO_OBJ_POOL XO_OBJ_SEQ
        XO_RES_COUNT XO_RES_MARKET XO_RES_LIMIT
        XO_OBJ_METHOD XO_OBJ_MIXED
    )

    local -a objects=() classes=()
    _xo_save_collect_objects objects classes

    printf '# qq_bash xo_save version:%s\n' \
        "$XO_SAVE_FORMAT_VERSION" > "$tmp" || return 1

    for var in "${vars[@]}" ; do
        _xo_save_declare_var "$tmp" "$var"
    done

    # 不保存 *Obj / *ObjStr / *StaticTemplate：
    # 它们由类文件和 xo_init 生成，属于代码派生状态。

    for obj in "${objects[@]}" ; do
        _xo_save_declare_var "$tmp" "$obj"
    done

    if declare -p XO_DATA_CLASS_POOL >/dev/null 2>&1 ; then
        _xo_save_declare_var "$tmp" XO_DATA_CLASS_POOL
        _xo_save_declare_var "$tmp" XO_DATA_CLASS_IDX
        for key in "${!XO_DATA_CLASS_POOL[@]}" ; do
            _xo_save_declare_var "$tmp" "$key"
        done
    fi

    mv -f -- "$tmp" "$state" || return 1

    # 用户全局 hook；每个 hook 自己管理目录里的文件数量和格式。
    # save hook 只负责写外部文件，不得修改运行时状态；
    # load hook 在核心状态恢复后执行，可以恢复自己管理的外部字段。
    for hook in "${hooks[@]}" ; do
        [[ "$hook" == [A-Za-z_]*([A-Za-z0123456789_]) ]] || {
            die ERR "xo_save: invalid hook name ${hook@Q}"
            return 1
        }
        declare -F "$hook" >/dev/null || {
            die ERR "xo_save: hook ${hook@Q} is not defined"
            return 1
        }
        mkdir -p -- "$dir/hooks/$hook" || return 1
        "$hook" save "$dir" "$dir/hooks/$hook" || {
            die ERR "xo_save: hook ${hook@Q} failed"
            return 1
        }
    done

    # 类对象 hook；save_state/load_state 是普通类方法，
    # 转发函数由 xo_init 生成，直接按当前类名调用。
    # 市场对象也在这里：类名从资源市场键推导，不依赖 XO_OBJ_POOL。
    local i
    for i in "${!objects[@]}" ; do
        obj=${objects[i]} cls=${classes[i]}
        mkdir -p -- "$dir/objects/$obj" || return 1
        "${cls}_save_state" "$obj" "$dir/objects/$obj" || {
            die ERR "xo_save: ${cls}_save_state failed for ${obj}"
            return 1
        }
    done

    {
        printf 'version %s\n' "$XO_SAVE_FORMAT_VERSION"
        for hook in "${hooks[@]}" ; do
            printf 'hook %s\n' "$hook"
        done
    } > "$mtmp" || return 1
    mv -f -- "$mtmp" "$manifest" || return 1
    return 0
}

#-------------------------------------------------------------------------------

# 还原 xo 运行时快照；必须先 source 类文件并执行 xo_init。
# 注意：加载会先清空当前运行时状态；state.sh 或 hook 失败时不会自动回滚。
# 应在干净进程/新会话中加载，不要把 load 当热切换。
# @in  $1=保存目录（默认 $XO_SAVE_DEFAULT_DIR）
#      $@=用户全局 hook 函数名；必须与保存时完全一致
# @ret 0=成功 1=版本/manifest/hook/状态校验失败
xo_load ()
{
    local dir=${1:-"$XO_SAVE_DEFAULT_DIR"}
    (($#)) && shift
    local -a hooks=("$@")
    local state=$dir/state.sh manifest=$dir/manifest.txt
    local header tag a obj cls hook

    [[ -f "$state" ]] || {
        die ERR "xo_load: missing ${state@Q}"
        return 1
    }
    IFS= read -r header < "$state" || {
        die ERR "xo_load: empty ${state@Q}"
        return 1
    }
    [[ "$header" == "# qq_bash xo_save version:$XO_SAVE_FORMAT_VERSION" ]] || {
        die ERR "xo_load: snapshot version mismatch: ${header@Q}"
        return 1
    }
    [[ -f "$manifest" ]] || {
        die ERR "xo_load: missing ${manifest@Q}"
        return 1
    }
    [[ -n "${_XO_INIT_CALLED:-}" ]] || {
        die ERR "xo_load: xo_init must run before xo_load"
        return 1
    }

    local -a saved_hooks=()
    while read -r tag a ; do
        case "$tag" in
            version)
                [[ "$a" == "$XO_SAVE_FORMAT_VERSION" ]] || {
                    die ERR "xo_load: manifest version mismatch"
                    return 1
                }
                ;;
            hook) saved_hooks+=("$a") ;;
        esac
    done < "$manifest"

    [[ "${hooks[*]}" == "${saved_hooks[*]}" ]] || {
        die ERR "xo_load: hook list mismatch"
        return 1
    }

    for hook in "${hooks[@]}" ; do
        declare -F "$hook" >/dev/null || {
            die ERR "xo_load: hook ${hook@Q} is not defined"
            return 1
        }
    done

    _xo_load_clear_runtime
    . "$state" || {
        die ERR "xo_load: failed to source ${state@Q}"
        return 1
    }

    # 对象清单从恢复后的池/市场推导，manifest 不再复制类别和池状态。
    local -a objects=() classes=()
    _xo_save_collect_objects objects classes

    local i attrs decl
    for i in "${!objects[@]}" ; do
        obj=${objects[i]} attrs=${!obj@a}
        if [[ "$attrs" != *A* ]] ; then
            # 4.4 的 @a 边界：异常路径才做完整声明兜底。
            decl=$(declare -p "$obj" 2>/dev/null) || {
                die ERR "xo_load: object ${obj} missing"
                return 1
            }
            [[ "$decl" == 'declare -'*'A'* ]] || {
                die ERR "xo_load: object ${obj} is not an assoc array"
                return 1
            }
        fi
    done

    for hook in "${hooks[@]}" ; do
        "$hook" load "$dir" "$dir/hooks/$hook" || {
            die ERR "xo_load: hook ${hook@Q} failed"
            return 1
        }
    done

    # 与保存侧一致：生命周期钩子是普通类方法，转发函数由 xo_init 生成。
    for i in "${!objects[@]}" ; do
        obj=${objects[i]} cls=${classes[i]}
        "${cls}_load_state" "$obj" "$dir/objects/$obj" || {
            die ERR "xo_load: ${cls}_load_state failed for ${obj}"
            return 1
        }
    done
    return 0
}

#-------------------------------------------------------------------------------

# 把一个变量的声明追加到文件；readonly/未设置变量跳过。
_xo_save_declare_var ()
{
    local file=$1 var=$2 decl attrs
    if (( ${BASH_GRAMMAR[current_shell_process_replace]:-0} )) ; then
        # 低版本解析器不认识 ${ cmd; }；用 eval 延迟到运行时。
        eval 'decl=${ declare -p "$var" 2>/dev/null; }' || return 0
    else
        decl=$(declare -p "$var" 2>/dev/null) || return 0
    fi
    attrs=${decl#declare } attrs=${attrs%% *}
    [[ "$attrs" == *r* ]] && return 0
    printf '%s\n' "${decl/#declare /declare -g }" >> "$file"
}

#-------------------------------------------------------------------------------

_xo_save_collect_objects ()
{
    local -n _xsco_objects=$1 _xsco_classes=$2
    local -A _xsco_seen=()
    local obj cls key

    for obj in "${!XO_OBJ_POOL[@]}" ; do
        _xsco_seen[$obj]=1
        _xsco_objects+=("$obj")
        _xsco_classes+=("${XO_OBJ_POOL[$obj]}")
    done

    for key in "${!XO_RES_MARKET[@]}" ; do
        obj=${XO_RES_MARKET[$key]}
        [[ -n "${_xsco_seen[$obj]+_}" ]] && continue
        cls=${key%%|*} \
        _xsco_seen[$obj]=1 \
        _xsco_objects+=("$obj") \
        _xsco_classes+=("$cls")
    done

    return 0
}

#-------------------------------------------------------------------------------

_xo_load_clear_runtime ()
{
    # 池里的对象和市场的对象句柄一起清掉；空数组时 unset -v 也是 0。
    unset -v "${!XO_OBJ_POOL[@]}" "${XO_RES_MARKET[@]}"

    # 清理所有 OBJ_*，包括不在当前池里的遗留句柄。
    # 只让 compgen 返回 OBJ_*，不要扫描全部变量。
    local -a obj_vars=()
    if ((BASH_GRAMMAR[compgen_v])) ; then
        compgen -V obj_vars -A variable -X '!OBJ_*'
    else
        obj_vars=($(compgen -A variable -X '!OBJ_*'))
    fi
    unset -v "${obj_vars[@]}"

    XO_OBJ_POOL=() XO_OBJ_METHOD=() XO_OBJ_MIXED=()  \
    XO_RES_COUNT=() XO_RES_MARKET=() XO_RES_LIMIT=() \
    XO_OBJ_SEQ=10

    if ((${#XO_DATA_CLASS_POOL[@]})) ||
        declare -p XO_DATA_CLASS_POOL >/dev/null 2>&1 ; then
        unset -v "${!XO_DATA_CLASS_POOL[@]}"
        XO_DATA_CLASS_POOL=() XO_DATA_CLASS_IDX=0
    fi
    return 0
}

#-------------------------------------------------------------------------------

return 0


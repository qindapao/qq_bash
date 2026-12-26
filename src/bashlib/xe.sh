declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[xe]++)) && return 0

. "${BASH_SOURCE[0]%/*}/x.sh" || return 1


# Flat layer judgment
readonly X_FLAT_IS_MATCH=0
readonly X_FLAT_IS_NOT_MATCH=1
# 预留扩展常量：NULL 目标当前按空层返回 X_FLAT_IS_MATCH，以下结果码暂不产生
readonly X_FLAT_ARRAY_NULL=2
readonly X_FLAT_ASSOC_NULL=3

# ===== 公开 API：挂载 / 快速写入 =====

#-------------------------------------------------------------------------------

# 子树挂载：把子树 $3 的全部叶挂到 $1 的 $2 前缀下。
# @in  $1=目标树名  $2=挂载前缀  $3=子树名  $4=输出数组名（可空；空=不收集）
# @out $4=列表 "node_id physical_key"（$4 非空时）
# @ret 0=OK  其他=透传 _x_tree_is_valid / x_insert 的返回码
x_graft ()
{
    # local - ; set +x
    local tr_target_name=$1
    # If tr_prefix contains '()', it can only be used for the first time
    local tr_graft_prefix=$2 tr_sub_name=$3 tr_graft_is_first_insert=1 \
          tr_graft_start_token_id=${X_ROOT_ID} tr_graft_start_path_token=""
    local tr_out_name=${4:-""}

    if [[ -n "$tr_out_name" ]] ; then
        local -n tr_w_graft=$tr_out_name
        tr_w_graft=()
    fi

    # 2. Simply check the legality of the subtree
    _x_tree_is_valid "$3" || return $?

    # 3. Use the x_walk function to traverse a subtree
    _x_graft_walk_cb ()
    {
        # local tr_node_kind=$1 tr_index_full_key=$3 tr_value=$4
        local tr_prefix=$tr_graft_prefix

        case "$1" in
        "$X_NODE_KIND_LEAF" | \
        "$X_NODE_KIND_LEAF_NULL" | \
        "$X_NODE_KIND_OBJ_EMPTY" | \
        "$X_NODE_KIND_ARR_EMPTY")
            x_insert "$tr_target_name" \
                        "$tr_prefix$3" \
                        "$4" \
                        "$tr_graft_start_token_id" \
                        "$tr_graft_start_path_token" || return $?

            if ((tr_graft_is_first_insert)) ; then
                tr_graft_is_first_insert=0
                _x_tokens_insert_to_overwrite "$tr_graft_prefix"
                tr_graft_prefix=$REPLY
                local -A w_x_graft__ninfo=()
                _x_token_to_node_id w_x_graft__ninfo \
                                    "$tr_target_name" "$tr_graft_prefix" ||
                                    return $?
                tr_graft_start_token_id=${w_x_graft__ninfo[node_id]}
                tr_graft_start_path_token=${w_x_graft__ninfo[physical_full_key]}
                tr_graft_prefix=$tr_graft_start_path_token
            fi
            ;;
        esac
        return 0
    }

    x_walk "$tr_sub_name" "" _x_graft_walk_cb || return $?
    if [[ -n "$tr_out_name" ]] ; then
        tr_w_graft=("$tr_graft_start_token_id" "$tr_graft_start_path_token")
    fi
    return 0
}

#-------------------------------------------------------------------------------

# 快速向现有数组节点追加多个叶，输出新节点 ID 列表。
# @in  $1=树名  $2=数组节点 ID 或空  $3=物理前缀
#      $4=输出数组名（可空；空=不收集）  $5..=叶值列表
# @out $4=新叶 "node_id physical_key" 列表（$4 非空时）
# @ret 0=OK  其他=透传 _x_token_to_node_id
x_push_leaf_fast ()
{
    local -n tr_t=$1
    local tr_node=$2 tr_prefix=$3 tr_leaf= tr_token= tr_out_name=${4:-""}
    local -i tr_child_id

    if [[ -n "$tr_out_name" ]] ; then
        local -n tr_w_out=$tr_out_name
        tr_w_out=()
    fi

    [[ -z "$tr_node" ]] && {
        local -A w_x_push_leaf_fast__ninfo=()
        _x_token_to_node_id w_x_push_leaf_fast__ninfo \
                            "$1" "$tr_prefix" || return $?
        tr_node=${w_x_push_leaf_fast__ninfo[node_id]}
    }

    local -a "tr_children=(${tr_t[$tr_node.s]})"

    # Traverse the list of leaves that need to be pushed
    for tr_leaf in "${@:5}" ; do
        tr_child_id=${tr_t[next]}
        tr_token="<$tr_child_id>"
        tr_children+=("$tr_token")
        ((tr_t[next]++))
        case "$tr_leaf" in
        "$X_VALUE_NULL_OBJ") tr_t[$tr_child_id.t]=$X_TYPE_OBJ ;;
        "$X_VALUE_NULL_ARR") tr_t[$tr_child_id.t]=$X_TYPE_ARR ;;
        *)
            tr_t[$tr_child_id.k]=$tr_prefix$tr_token$X
            tr_t[$tr_prefix$tr_token$X]=$tr_leaf
            ;;
        esac
        # ["1.c.<2>"]="2"
        # array not need to contains child
        # tr_t[$tr_node.c.$tr_token]=$tr_child_id
        [[ -n "$tr_out_name" ]] &&
            tr_w_out+=("$tr_child_id" "$tr_prefix$tr_token$X")
    done

    # Update the parent node's children list; zero-value calls must not leave .s="".
    if ((${#tr_children[@]})); then
        tr_t[$tr_node.s]=${tr_children[*]@Q}
    else
        unset -v 'tr_t[$tr_node.s]'
    fi
}

# ===== 公开 API：有序数组写入 =====

#-------------------------------------------------------------------------------

# The return values of leaf and tree are the return values of insert and graft
#
# 数组 push/unshift 封装：
# x_push_leaf/x_push_tree/x_unshift_leaf/x_unshift_tree
# 父路径已是 ARR 时，x_push_leaf 走 x_array_push 的直接追加；
# 父路径不存在或还是 null 叶子时，回退通用插入以保持可创建数组的语义。
# @in  $1=树名  $2=父路径物理全 key  $3=值 或 子树名  $4=输出数组名（可空）
# @out $4=列表 "node_id physical_key"（$4 非空时）
# @ret 0=OK  3=X_RET_ENUM_KEY_IS_NOTFOUND
#      7=X_RET_ENUM_KEY_IS_NULL
#      8=X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH
x_push_leaf ()
{
    local tr_name=$1 tr_up_key=$2 tr_value=$3 tr_out_name=${4:-}
    local tr_new_id tr_rc

    # 已有数组走 x_array_push 的直接追加；父路径不存在或还是 null 叶子时，
    # 回退到通用插入路径，保持 x_push_leaf 原有的“可创建数组”语义。
    x_array_push "$tr_name" "$tr_up_key" "$tr_value" 2>/dev/null
    tr_rc=$?
    case $tr_rc in
    0)
        tr_new_id=$REPLY
        if [[ -n "$tr_out_name" ]] ; then
            local -n tr_w_out=$tr_out_name
            tr_w_out=("$tr_new_id" "$tr_up_key<$tr_new_id>$X")
        fi
        return 0
        ;;
    "$X_RET_ENUM_KEY_IS_NOTFOUND"|"$X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH")
        _x_array_write "$tr_name" "$tr_up_key" push leaf "$tr_value"\
                       "$tr_out_name"
        ;;
    *)
        die ERR "x_push_leaf: cannot push to ${tr_up_key@Q} (rc=${tr_rc})."
        return "$tr_rc"
        ;;
    esac
}
x_push_tree () { _x_array_write "$1" "$2" push tree "$3" "${4:-}" ; }
x_unshift_leaf () { _x_array_write "$1" "$2" unshift leaf "$3" "${4:-}" ; }
x_unshift_tree () { _x_array_write "$1" "$2" unshift tree "$3" "${4:-}" ; }

# ===== 公开 API：有序数组删除 =====

#-------------------------------------------------------------------------------

# 数组 pop/shift 封装：
# x_pop_leaf/x_pop_tree/x_shift_leaf/x_shift_tree
# @in  $1=树名  $2=父路径物理全 key  $3=输出变量名
#      （leaf=标量，tree=关联数组；必填）
# @out $3=弹出的叶值 或 子树
# @ret 0=OK  其他=透传 _x_array_get/x_delete
x_pop_leaf ()
{
    _x_array_get "$1" "$2" pop leaf "$3" || return $?
    x_delete "$1" "$2[-1]$X"
}

#-------------------------------------------------------------------------------

# 数组 pop 子树封装（同上）。
x_pop_tree ()
{
    _x_array_get "$1" "$2" pop tree "$3" || return $?
    x_delete "$1" "$2[-1]$X"
}

#-------------------------------------------------------------------------------

# 数组 shift 叶封装（同上）。
x_shift_leaf ()
{
    _x_array_get "$1" "$2" shift leaf "$3" || return $?
    x_delete "$1" "$2[0]$X"
}

#-------------------------------------------------------------------------------

# 数组 shift 子树封装（同上）。
x_shift_tree ()
{
    _x_array_get "$1" "$2" shift tree "$3" || return $?
    x_delete "$1" "$2[0]$X"
}

# ===== 公开 API：扁平视图 =====

#-------------------------------------------------------------------------------

# 把节点扁平化为关联数组或数组（要求节点自身及子节点都是扁平叶）。
# @in  $1='arr' 或 'obj'  $2=树名  $3=物理全 key
#      $4=输出变量名（必填）；arr 必须声明 local -a，obj 必须 local -A
#      $5=节点 ID（可选）
# @out $4=扁平结果（arr=数组，obj=关联数组）
# @ret 0=X_FLAT_IS_MATCH  1=X_FLAT_IS_NOT_MATCH
#      2=X_FLAT_ARRAY_NULL  3=X_FLAT_ASSOC_NULL（均为预留，当前不返回）
x_layer_get_flat ()
{
    # local - ; set +x
    local tr_expect=$1
    local -n tr_t=$2
    local tr_full_key=$3 tr_out_name=$4 tr_node_id=$5
    local tr_flat_key

    [[ -n "$tr_out_name" ]] || {
        die ERR "x_layer_get_flat: output variable is required."
        return $X_RET_ENUM_KEY_IS_INVALID
    }
    local -n tr_w_flat=$tr_out_name
    tr_w_flat=()

    # 'arr' or 'obj'

    if [[ -z "$tr_node_id" ]] ; then
        [[ -n "$tr_full_key" ]] && {
            x_key_is_valid "$tr_full_key" || return $?
        }
        local -A w_x_layer_get_flat__ninfo=()
        _x_token_to_node_id w_x_layer_get_flat__ninfo \
                            "$2" "$tr_full_key" || return $?
        tr_node_id=${w_x_layer_get_flat__ninfo[node_id]}
    fi

    # If tr_node_id is empty, determine the root node
    tr_node_id=${tr_node_id:-"$X_ROOT_ID"}

    # First determine whether the current layer is null
    local tr_key=${tr_t[$tr_node_id.k]}
    if [[ -n "$tr_key" && ${tr_t[$tr_key]+_} ]] ; then
        if [[ "${tr_t[$tr_key]}" == "$X_VALUE_NULL" ]] ; then
            return $X_FLAT_IS_MATCH
        else
            die ERR "node id:${tr_node_id} flat type not match."
            return $X_FLAT_IS_NOT_MATCH
        fi
    fi

    local -i tr_i

    # Object or array to determine whether the child has children (non-flat)
    case "${tr_t[$tr_node_id.t]}" in
    "$X_TYPE_ARR")
        [[ "$tr_expect" == 'arr' ]] || {
            die ERR "node id:${tr_node_id} flat type not match."
            return $X_FLAT_IS_NOT_MATCH
        }
        local -a w_x_layer_get_flat__ts=()
        local -n tr_ts=w_x_layer_get_flat__ts
        x_iter "w_x_layer_get_flat__ts" \
               "$2" '' $((2#00111)) "$tr_node_id" || return $?

        for((tr_i=0;tr_i<${#tr_ts[@]};tr_i+=3)) ; do
            # type index value
            _x_layer_child_is_flat "${tr_ts[tr_i]}" || {
                die ERR "node id:${tr_node_id} flat type not match."
                return $X_FLAT_IS_NOT_MATCH
            }
            # NULL 叶子在树里表示数组空洞；扁平化后直接留成未赋值下标。
            [[ "${tr_ts[tr_i]}" == "$X_NODE_KIND_LEAF_NULL" ]] &&
                continue
            tr_w_flat[${tr_ts[tr_i+1]}]=${tr_ts[tr_i+2]}
        done
        ;;
    "$X_TYPE_OBJ")
        [[ "$tr_expect" == 'obj' ]] || {
            die ERR "node id:${tr_node_id} flat type not match."
            return $X_FLAT_IS_NOT_MATCH
        }

        local -a w_x_layer_get_flat__ts=()
        local -n tr_ts=w_x_layer_get_flat__ts
        x_iter "w_x_layer_get_flat__ts" \
               "$2" '' $((2#01101)) "$tr_node_id" || return $?

        for((tr_i=0;tr_i<${#tr_ts[@]};tr_i+=3)) ; do
            # type value phy_token
            _x_layer_child_is_flat "${tr_ts[tr_i]}" || {
                die ERR "node id:${tr_node_id} flat type not match."
                return $X_FLAT_IS_NOT_MATCH
            }
            tr_flat_key=${tr_ts[tr_i+2]:1:-1}
            tr_w_flat["$tr_flat_key"]=${tr_ts[tr_i+1]}
        done
        ;;
    esac

    return $X_FLAT_IS_MATCH
}

#-------------------------------------------------------------------------------

# 扁平化包装：
# x_to_flat_array  $1=树名  $2=物理全 key  $3=输出数组名  $4=节点 ID（可选）
# x_to_flat_assoc  $1=树名  $2=物理全 key  $3=输出关联数组名  $4=节点 ID（可选）
# @out $3=扁平结果
# @ret 0=X_FLAT_IS_MATCH  其他=X_FLAT_*
x_to_flat_array () { x_layer_get_flat 'arr' "$1" "$2" "$3" "${4:-}" ; }
x_to_flat_assoc () { x_layer_get_flat 'obj' "$1" "$2" "$3" "${4:-}" ; }

#-------------------------------------------------------------------------------

# pop 后取扁平结果（数组 / 关联数组）。
# @in  $1=树名  $2=父路径物理全 key  $3=输出数组/关联数组名
# @out $3=扁平结果
# @ret 0=X_FLAT_IS_MATCH  其他=X_FLAT_* 或 X_RET_ENUM_*
x_pop_to_flat_array ()
{
    x_to_flat_array "$1" "$2[-1]$X" "$3" || return $?
    x_delete "$1" "$2[-1]$X"
}

#-------------------------------------------------------------------------------

# pop 关联数组（同上）。
x_pop_to_flat_assoc ()
{
    x_to_flat_assoc "$1" "$2[-1]$X" "$3" || return $?
    x_delete "$1" "$2[-1]$X"
}

#-------------------------------------------------------------------------------

# shift 后取扁平结果（数组）。
# @in  $1=树名  $2=父路径物理全 key  $3=输出数组名
# @out $3=扁平结果
# @ret 0=X_FLAT_IS_MATCH  其他=X_FLAT_* 或 X_RET_ENUM_*
x_shift_to_flat_array ()
{
    x_to_flat_array "$1" "$2[0]$X" "$3" || return $?
    x_delete "$1" "$2[0]$X"
}

#-------------------------------------------------------------------------------

# shift 后取扁平结果（关联数组）。
# @in  $1=树名  $2=父路径物理全 key  $3=输出关联数组名
# @out $3=扁平结果
# @ret 0=X_FLAT_IS_MATCH  其他=X_FLAT_* 或 X_RET_ENUM_*
x_shift_to_flat_assoc ()
{
    x_to_flat_assoc "$1" "$2[0]$X" "$3" || return $?
    x_delete "$1" "$2[0]$X"
}

#-------------------------------------------------------------------------------

# Hooks have no deletion semantics, but writes to flat layers do
#
# 把扁平结构（数组/关联数组）写入为子树。
# @in  $1=树名  $2=目标物理全 key  $3=扁平数组名
#      $4=输出数组名（可空；空=不收集）
# @out $4=插入节点 "node_id physical_key"（$4 非空时）
# @ret 0=OK  其他=透传 x_qinserts
x_flat_to_tree ()
{
    # local - ; set +x
    local tr_prefix=$2
    local -n tr_array=$3
    local tr_out_name=${4:-""}
    local -i tr_array_is_assoc=0

    [[ "${tr_array@a}" == *A* ]] && tr_array_is_assoc=1

    [[ "$tr_prefix" == *")$X"* ]] || {
        x_delete "$1" "$tr_prefix" || return $?
    }

    local tr_index
    local -a tr_params=()
    for tr_index in "${!tr_array[@]}" ; do
        if ((tr_array_is_assoc)) ; then
            tr_params+=("{$tr_index}$X" "${tr_array[$tr_index]}")
        else
            tr_params+=("[$tr_index]$X" "${tr_array[$tr_index]}")
        fi
    done

    ((${#tr_params[@]})) || {
        if ((tr_array_is_assoc)) ; then
            tr_params=("$X_VALUE_NULL_OBJ")
        else
            tr_params=("$X_VALUE_NULL_ARR")
        fi
    }

    if [[ -n "$tr_out_name" ]] ; then
        x_qinserts "$1" "common:$tr_out_name" "$tr_prefix" "${tr_params[@]}"
    else
        local -a tr_qinfo=()
        x_qinserts "$1" common:tr_qinfo "$tr_prefix" "${tr_params[@]}"
    fi
}

# ===== 公开 API：扁平写入 =====

#-------------------------------------------------------------------------------

# push/unshift 扁平结构到数组：
# x_push_flat / x_unshift_flat
# @in  $1=树名  $2=父路径物理全 key  $3=扁平数组名  $4=输出数组名（可空）
# @out $4=插入节点 "node_id physical_key"（$4 非空时）
# @ret 0=OK
x_push_flat () { _x_flat_insert "$1" "$2" push "$3" "${4:-}" ; }
x_unshift_flat () { _x_flat_insert "$1" "$2" unshift "$3" "${4:-}" ; }

# ===== 公开 API：维护 / 比较 =====

#-------------------------------------------------------------------------------

# 重建节点 ID（紧凑化），默认 DFS 序重新编号。
# @in  $1=树名  $2=输出关联数组名（调用方先声明 local -A）
# @out $2=新树（关联数组 KV 格式）
# @ret 0=OK
x_id_rebuild ()
{
    # local - ; set +x
    local -n tr_old=$1
    local -n tr_w_new=$2
    tr_w_new=()
    local -a tr_id_list=()

    _x_id_rebuild_collect_ids_cb ()
    {
        local old_id=$7
        tr_id_list+=("$old_id")
    }
    x_walk "$1" '' _x_id_rebuild_collect_ids_cb

    # There is absolutely no need to waste time sorting here.
    # array_qsort tr_id_list '-gt'
    local -A tr_id_map=()
    local tr_new_id=$((X_ROOT_ID+1)) tr_old_id
    for tr_old_id in "${tr_id_list[@]}" ; do
        tr_id_map[$tr_old_id]=$tr_new_id
        ((tr_new_id++))
    done

    tr_id_map[$X_ROOT_ID]=1

    # Create a new tree
    x_init "$2" "${tr_old[$X_ROOT_ID.t]}"

    # 辅助函数：用 tr_id_map 重建物理全 key（把 <old_id> 换成 <new_id>）
    _x_id_rebuild_key ()
    {
        REPLY=
        local old_key=$1 new_key='' tk
        local -a w__x_id_rebuild_key__tokens=()

        if [[ -n "$old_key" ]] ; then
            _x_split_tokens w__x_id_rebuild_key__tokens "$old_key" || return $?
        fi

        for tk in "${w__x_id_rebuild_key__tokens[@]}" ; do
            if [[ "$tk" == '<'*'>' ]] ; then
                local old_id=${tk:1:-1}
                local new_id=${tr_id_map[$old_id]:-$old_id}
                new_key+="<$new_id>$X"
            else
                new_key+="$tk$X"
            fi
        done
        REPLY=$new_key
    }

    _x_id_rebuild_cb ()
    {
        local type=$1 value=$4 token=$5 full_key=$6 old_id=$7 parent_old_id=$8
        # index_token $2 本次不需要

        local new_id=${tr_id_map[$old_id]}
        local new_parent_id=${tr_id_map[$parent_old_id]}

        # 重建 full_key（内部 <old_id> 换成 <new_id>）
        _x_id_rebuild_key "$full_key" ; local new_full_key=$REPLY

        # 重建 token（数组是 <old_id> 换成 <new_id>，对象是 {key} 不变）
        local new_token
        if [[ "$token" == '<'*'>' ]] ; then
            new_token="<$new_id>"
        else
            new_token=$token
        fi

        # write type tag
        case "$type" in
        "$X_NODE_KIND_OBJ"|"$X_NODE_KIND_OBJ_EMPTY")
            tr_w_new[$new_id.t]=$X_TYPE_OBJ   ;;
        "$X_NODE_KIND_ARR"|"$X_NODE_KIND_ARR_EMPTY")
            tr_w_new[$new_id.t]=$X_TYPE_ARR   ;;
        # Other leaf keys need to write values
        *)  tr_w_new[$new_id.k]="$new_full_key"
            tr_w_new["$new_full_key"]="$value"
            ;;
        esac

        # 父节点的 children 和 child 映射，统一使用新 token
        if [[ "$new_token" != '<'*'>' ]] ; then
            tr_w_new["$new_parent_id.c.$new_token"]="$new_id"
        fi
        # Do not emit a leading space for the first child.
        tr_w_new[$new_parent_id.s]+="${tr_w_new[$new_parent_id.s]:+ }${new_token@Q}"
    }
    x_walk $1 '' _x_id_rebuild_cb

    tr_w_new[next]=$tr_new_id

    return ${X_RET_ENUM_OK}
}

#-------------------------------------------------------------------------------

# 比较两棵树是否完全等价（结构、路径、值全部一致）。
# @in  $1=树 1 名  $2=树 2 名
# @ret 0=OK  53=X_RET_ENUM_TREE_IS_NOT_SAME
x_equals ()
{
    # local - ; set +x
    local -n tr_x_equals_1=$1 tr_x_equals_2=$2
    local tr_x_equals_1_name=$1 tr_x_equals_2_name=$2 tr_ok=1
    local -A tr_x_equals_1_check=()
    local -A tr_x_equals_2_check=()
    local tr_key

    _x_equals_fail ()
    {
        die ERR "$tr_x_equals_1_name $tr_x_equals_2_name is not the same!"
        return $X_RET_ENUM_TREE_IS_NOT_SAME
    }

    [[ "${tr_x_equals_1[$X_ROOT_ID.t]}" == \
       "${tr_x_equals_2[$X_ROOT_ID.t]}" ]] || {
        _x_equals_fail ; return $?
    }

    [[ "${#tr_x_equals_1[@]}" == "${#tr_x_equals_2[@]}" ]] || {
        _x_equals_fail ; return $?
    }

    # Iterate over tr_1, check tr_2
    _x_equals_check_ab ()
    {
        local kind=$1 index_full_key=$3 value=$4
        tr_x_equals_1_check["$index_full_key"]="$kind$X$value$X"

        return $X_RET_ENUM_OK
    }

    x_walk "$tr_x_equals_1_name" '' _x_equals_check_ab || return $?

    # Iterate over tr_2, check tr_1
    _x_equals_check_ba ()
    {
        local kind=$1 index_full_key=$3 value=$4

        tr_x_equals_2_check["$index_full_key"]="$kind$X$value$X"

        return $X_RET_ENUM_OK
    }

    x_walk "$tr_x_equals_2_name" '' _x_equals_check_ba || return $?

    [[ "${#tr_x_equals_1_check[@]}" == "${#tr_x_equals_2_check[@]}" ]] || {
        _x_equals_fail ; return $?
    }

    for tr_key in "${!tr_x_equals_1_check[@]}" ; do
        [[ ${tr_x_equals_2_check[$tr_key]+_} ]] || {
            _x_equals_fail ; return $?
        }
        [[ "${tr_x_equals_1_check[$tr_key]}" == \
           "${tr_x_equals_2_check[$tr_key]}" ]] || {
            _x_equals_fail ; return $?
        }
    done

    for tr_key in "${!tr_x_equals_2_check[@]}" ; do
        [[ ${tr_x_equals_1_check[$tr_key]+_} ]] || {
            _x_equals_fail ; return $?
        }
        [[ "${tr_x_equals_1_check[$tr_key]}" == \
           "${tr_x_equals_2_check[$tr_key]}" ]] || {
            _x_equals_fail ; return $?
        }
    done

    return $X_RET_ENUM_OK
}

# ===== 尚未实现的占位 =====

#-------------------------------------------------------------------------------

# Not implemented, users can define it themselves through x_walk
#
# 搜索（未实现，用户可通过 x_walk 自定义）。
x_search () { : ; }

# ===== 内部实现 =====

#-------------------------------------------------------------------------------

# 数组操作目标位置计算：push/unshift/pop/shift 通用。
# @in  $1=树名  $2=父路径物理全 key  $3=模式 push|unshift|pop|shift
# @out REPLY=目标位置物理全 key
# @ret 0=OK  9=X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO
#      8=X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH
_x_array_next_key ()
{
    REPLY=
    local tr_name=$1
    local tr_up_key=$2
    # push/unshift/pop/shift
    local tr_mode=$3
    local tr_child_cnt
    local -i tr_need_child_cnt=0
    local -n tr_t=$tr_name

    [[ "$tr_mode" == push ]] && tr_need_child_cnt=1

    # Get the up node type, if it exists, it must be an array or null
    # If it does not exist create an array and write position 0
    local tr_node_info_ret
    local -A w__x_array_next_key__ninfo=()
    _x_token_to_node_id w__x_array_next_key__ninfo \
                        "$tr_name" "$tr_up_key" 0 "$tr_need_child_cnt" \
                        1 2>/dev/null
    tr_node_info_ret=$?

    case "$tr_node_info_ret" in
    "$X_RET_ENUM_KEY_IS_NOTFOUND")
        case "$tr_mode" in
        push)   REPLY="$tr_up_key[0]$X" ;;
        unshift)
                REPLY="$tr_up_key(0)$X" ;;
        pop|shift)
                return $tr_node_info_ret ;;
        esac
        ;;
    "$X_RET_ENUM_OK")
        # Get the up node type
        if  [[ "${w__x_array_next_key__ninfo[type]}" == "$X_TYPE_ARR" ||
            "${w__x_array_next_key__ninfo[value]}" == "$X_VALUE_NULL" ]] ; then
            case "$tr_mode" in
            push)
                tr_child_cnt=${w__x_array_next_key__ninfo[child_cnt]}
                REPLY="${w__x_array_next_key__ninfo[physical_full_key]}[$tr_child_cnt]$X"
                ;;
            unshift)
                REPLY="${w__x_array_next_key__ninfo[physical_full_key]}(0)$X"
                ;;
            pop|shift)
                # 空数组只需看 .s 是否为空，不需要 child_cnt。
                [[ -z "${tr_t[${w__x_array_next_key__ninfo[node_id]}.s]}" ]] && {
                    die ERR "node:${w__x_array_next_key__ninfo[node_id]}"\
                            "child cnt is 0."
                    return $X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO
                }
                if [[ "$tr_mode" == pop ]] ; then
                    REPLY="${w__x_array_next_key__ninfo[physical_full_key]}[-1]$X"
                else
                    REPLY="${w__x_array_next_key__ninfo[physical_full_key]}[0]$X"
                fi
                ;;
            esac
        else
            die ERR "node:${w__x_array_next_key__ninfo[node_id]} type is not"\
                    "array or null."
            return $X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH
        fi
        ;;
    *)
        return $tr_node_info_ret
        ;;
    esac

    return ${X_RET_ENUM_OK}
}

#-------------------------------------------------------------------------------

# 数组写入：push/unshift 叶或子树。
# @in  $1=树名  $2=父路径物理全 key  $3=push|unshift
#      $4=leaf|tree  $5=值/子树名  $6=输出数组名（可空；空=不收集）
# @out $6=插入节点 "node_id physical_key"（$6 非空时）
# @ret 0=OK  其他=透传 x_insert/x_graft
_x_array_write ()
{
    # local - ; set +x
    local tr_name=$1 tr_up_key=$2
    # push / unshift
    local tr_mode=$3
    # leaf / tree
    local tr_write=$4
    # leaf value or subtree name
    local tr_value=$5 tr_out_name=${6:-""}

    if [[ -n "$tr_out_name" ]] ; then
        local -n tr_w_out=$tr_out_name
        tr_w_out=()
    fi

    local tr_next_key
    _x_array_next_key "$tr_name" "$tr_up_key" "$tr_mode" || return $?
    tr_next_key=$REPLY

    case "$tr_write" in
    leaf)
        x_insert "$tr_name" "$tr_next_key" "$tr_value" \
                 "" "" "$tr_out_name"
        ;;
    tree)
        x_graft "$tr_name" "$tr_next_key" "$tr_value" "$tr_out_name"
        ;;
    esac
}

#-------------------------------------------------------------------------------

# 数组 pop/shift 前的定位（内部）。
# @in  $1=树名  $2=父路径物理全 key  $3=pop|shift  $4=leaf|tree
#      $5=输出变量名（leaf=标量，tree=关联数组；必填）
# @out $5=叶值 或 子树
# @ret 0=OK  其他=透传 x_get_leaf/x_get_tree
_x_array_get ()
{
    # local - ; set +x
    local tr_name=$1 tr_up_key=$2
    # pop / shift
    local tr_mode=$3
    # leaf / tree
    local tr_read=$4 tr_out_name=$5

    [[ -n "$tr_out_name" ]] || {
        die ERR "_x_array_get: output variable is required."
        return $X_RET_ENUM_KEY_IS_INVALID
    }

    local tr_next_key
    _x_array_next_key "$tr_name" "$tr_up_key" "$tr_mode" || return $?
    tr_next_key=$REPLY

    case "$tr_read" in
    leaf)
        local tr_leaf=''
        x_get_leaf "$tr_name" "$tr_next_key" || return $?
        tr_leaf=$REPLY
        local -n tr_w_leaf=$tr_out_name
        tr_w_leaf=$tr_leaf
        ;;
    tree)
        x_get_tree "$tr_out_name" "$tr_name" "$tr_next_key"
        ;;
    esac
}

#-------------------------------------------------------------------------------

# 判断节点是否"扁平"（叶/空容器）。用于 x_layer_get_flat。
# @in  $1=X_NODE_KIND_*
# @ret 0=扁平  1=非扁平
_x_layer_child_is_flat ()
{
    case "$1" in
    "$X_NODE_KIND_OBJ_EMPTY"|\
    "$X_NODE_KIND_ARR_EMPTY"|\
    "$X_NODE_KIND_LEAF_NULL"|\
    "$X_NODE_KIND_LEAF")
        return 0
        ;;
    esac

    return 1
}

#-------------------------------------------------------------------------------

# 内部：把扁平数组 push/unshift 到数组节点。
# @in  $1=树名  $2=父路径物理全 key  $3=push|unshift
#      $4=扁平数组名  $5=输出数组名（可空；空=不收集）
# @out $5=插入节点 "node_id physical_key"（$5 非空时）
_x_flat_insert ()
{
    # local - ; set +x
    local tr_next_key
    _x_array_next_key "$1" "$2" "$3" || return $?
    tr_next_key=$REPLY

    local -a tr_params=()
    local tr_index tr_token
    local -i tr_is_assoc=0
    local -n tr_array=$4
    local tr_out_name=${5:-""}

    [[ "${tr_array@a}" == *A* ]] && tr_is_assoc=1

    for tr_index in "${!tr_array[@]}" ; do
        ((tr_is_assoc)) && tr_token="{$tr_index}$X" || tr_token="[$tr_index]$X"
        tr_params+=("$tr_token" "${tr_array[$tr_index]}")
    done

    ((${#tr_array[@]})) || {
        if ((tr_is_assoc)) ; then
            tr_params=("$X_VALUE_NULL_OBJ")
        else
            tr_params=("$X_VALUE_NULL_ARR")
        fi
    }

    if [[ -n "$tr_out_name" ]] ; then
        x_qinserts "$1" "common:$tr_out_name" "$tr_next_key" "${tr_params[@]}"
    else
        local -a tr_qinfo=()
        x_qinserts "$1" common:tr_qinfo "$tr_next_key" "${tr_params[@]}"
    fi
}

#-------------------------------------------------------------------------------

return 0


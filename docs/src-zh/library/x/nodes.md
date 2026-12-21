# 节点模型与路径

`x` 树是一个关联数组，包含一个根节点、它的后代以及一个 `max_index` 记账条目。根节点具有常量 ID `X_ROOT_ID`。值存储在路径末端；对象和数组是带有子节点的节点。所有 API 函数接收的都是树数组的**名称**，而不是数组值。

## 标记

路径是由全局分隔符 `$X` 分隔并终止的一串标记。面向用户的示例写 `$X`，而不是字面的控制字符：

```text
{name}             object key "name"
[1]                second array element (zero-based)
[-1]               last array element; resolved when used
(0)                insert at array position 0 (head insertion)
<12>               physical node token for the node with ID 12
```

非空路径必须以 `$X` 结尾：

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
printf '%s\n' '--- before ---'
x_dump t
x_insert t "{a}$X{b}$X" "value"
printf '%s\n' '--- after ---'
x_dump t
```

输出：

```text
--- before ---
t(1) ->
    {}\u001c
    max_index => 2
--- after ---
t(1) ->
    {a}(2)
        {b}(3) => value
    max_index => 4
```

变化：对象路径已创建，且 `{a}{b}` 被设置为 `value`。

空路径（`""`）表示根节点，对于那些允许起始节点的 API 是合法的。`x_key_is_valid` 检查分隔符的位置：它拒绝空字符串、开头的 `$X`、相邻分隔符以及缺少末尾 `$X` 的路径。它不会验证每个标记的形状。解析标记的 API 对错误标记使用 `X_RET_ENUM_KEY_IS_INVALID`，对错误分隔符或为空的必需键使用 `X_RET_ENUM_KEY_IS_NULL`。

标记 `{}` **不是**空对象键。它会作为无效的键标记被拒绝。空容器是下文描述的值标记，而不是路径标记。同样，`[]` 是值标记，`[i]` 是数组索引标记；`<>` 是物理节点 ID 的标记形状。原始 `$X` 永远不允许出现在键内部。

### 物理路径与索引路径

两种形式都是以 `$X` 结尾的字符串：

- **索引路径**对对象子节点使用 `{key}`，对数组子节点使用 `[i]`。它是常规的、面向调用方的形式，并且在删除、`pop` 或 `unshift` 导致数组元素移动后仍有意义。
- **物理路径**对对象子节点使用 `{key}`，对数组子节点使用 `<id>`。它通过 ID 标识当前存储的节点。`x_walk` 将其作为第六个回调参数提供，`x_iter` 将其作为物理标记字段返回，`x_dump` 会打印节点 ID；转储头部显示所选节点的完整物理键。

大多数 API 在查找路径时都能解析这两种形式。快速写入函数是有意设置的例外：`x_insert_dict` 只接受 `{key}` 和已存在的 `<id>` 标记，并拒绝 `[i]`/`()`；而 `x_insert_token_dict` 完全不解释数组标记（它会把它们作为字面对象键存储）。普通代码请使用索引路径；当路径可能包含数组时，请使用 `x_insert`。

有些 API 接受数组插入标记：`(0)` 在开头插入，`(n)` 在位置 `n` 插入并移动后续元素。`[n]` 则直接定位位置 `n`：它替换已有元素，或用 `null` 叶子把数组扩展到该位置。负数索引对 `[...]` 有效，但对 `(...)` 无效。有关示例和返回常量，参见[读取与写入](write.md#arrays)。

## 值标记

叶子值通常是普通字符串，除非它是这些标记之一。这些常量包含末尾分隔符，因此必须作为值使用，而不能手工拼接。

| 常量 | 存储值 | JSON 含义 |
|---|---|---|
| `X_VALUE_NULL` | `"null$X"` | `null` |
| `X_VALUE_TRUE` | `"true$X"` | `true` |
| `X_VALUE_FALSE` | `"false$X"` | `false` |
| `X_VALUE_NULL_OBJ` | `"{}"$X` | 空对象 |
| `X_VALUE_NULL_ARR` | `"[]"$X` | 空数组 |

碰巧以 `$X` 结尾的普通字符串在 JSON 转换中会被视为有类型标量。例如，`"42$X"` 会变成 JSON 数字 `42`，而 `"42"` 会变成 JSON 字符串 `"42"`。只应使用你希望成为有效 JSON 数字的形式，并且永远不要给普通字符串值追加 `$X`。

`x_get_leaf` 返回原始存储值，包括标记末尾的分隔符。`x_get_node_type` 将 null 叶子报告为 `X_NODE_KIND_LEAF_NULL`。空对象或空数组是容器：它们有自己的节点种类，`x_get_leaf` 对它们返回 `X_RET_ENUM_KEY_IS_NOT_LEAF`。通过空容器的路径添加子节点会将其转换为普通对象或数组。

<a id="node-kinds"></a>

## 节点种类

`x_get_node_type` 在其**退出状态**中返回以下常量之一；它不会写入 `REPLY` 或其他输出变量。

| 节点种类常量 | 含义 |
|---|---|
| `X_NODE_KIND_OBJ` | 非空对象 |
| `X_NODE_KIND_ARR` | 非空数组 |
| `X_NODE_KIND_OBJ_EMPTY` | 空对象 |
| `X_NODE_KIND_ARR_EMPTY` | 空数组 |
| `X_NODE_KIND_LEAF` | 普通叶子 |
| `X_NODE_KIND_LEAF_NULL` | null 叶子 |
| `X_NODE_KIND_UNKNOWN` | 无效/缺失的节点 |

第三个参数选择查找形式。默认按节点 ID 查找：

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
x_insert t "{a}$X" "1"
x_get_node_type t "{a}$X" path
case $? in
    "$X_NODE_KIND_LEAF") printf 'node kind: leaf\n' ;;
    "$X_NODE_KIND_OBJ")  printf 'node kind: object\n' ;;
    *)                   printf 'other kind\n' ;;
esac
```

输出：

```text
node kind: leaf
```

`x_get_node_type t "$node_id"` 按 ID 查找。`X_NODE_KIND_*` 常量也会传给 `x_walk` 回调函数，并在启用类型字段时由 `x_iter` 返回；请将它们与常量比较，而不是与原始值比较。

<a id="node-ids"></a>

## 节点 ID

- 根 ID 是 `X_ROOT_ID`。`x_init` 会为下一个新节点初始化 `max_index`。
- 每个新创建的非根节点都会取用当前的 `max_index` 并推进它。对象键、数组元素和空容器都会消耗 ID。
- 删除节点会移除它及其后代，但不会重新编号兄弟节点，也不会复用 ID。
- ID 只在一棵树内有效。树 `t` 中的 ID 在树 `u` 中毫无意义。
- `x_get_tree` 将子树复制到一棵新树中；副本的根使用 `X_ROOT_ID`，而被复制的子节点 ID 保持不变，源树的 `max_index` 也会保留（因此 ID 可能稀疏）。它不会压缩 ID。
- `x_graft`、`x_insert`、`x_flat_to_tree` 以及各个 push 辅助函数会在目标树中分配新 ID。
- `x_rebuild_from_dump` 和 `x_id_rebuild` 会生成新的紧凑 ID。

ID 是匹配/记账用的标记，不是稳定的业务标识符。应持久化逻辑路径、转储文本或 JSON，而不是物理 ID。如果数组元素发生移动，它的 ID 保持不变，但逻辑索引会改变。

## 重建

`x_id_rebuild TREE OUT` 将 `TREE` 的紧凑副本写入已声明的关联数组 `OUT`。ID 在 `X_ROOT_ID` 之后按 `x_walk` 访问顺序重新分配，并将 `OUT[max_index]` 设置为下一个可用 ID。输入树保持不变。**这不是原地操作：** `OUT` 必须是另一个数组。如果为两个参数传入相同的名称，就会在遍历输入之前先清空它。

`x_equals A B` 比较逻辑数据：根种类、每个逻辑索引路径、节点种类和叶子值，包括数组顺序。它忽略物理 ID 和 `max_index`。因此，相等性比较不需要重建；仅当需要紧凑/规范 ID 时才使用 `x_id_rebuild`。参见[遍历、转储与重建](walk.md#equality-and-ids)。

## 从转储重建

`x_dump` 输出逻辑树数据加上节点 ID 的可读表示。`x_rebuild_from_dump OUT DUMP` 将该表示解析为一棵新树。转储中的 `max_index` 行会被忽略；ID 和 `max_index` 会重新生成。重建支持转义的键、多行键和值、空容器以及数组。用作交换数据的转储应作为单个字符串传入，例如用 `dump=$(x_dump t)` 捕获。

## 验证与平台限制

- `$X` 是保留的结构字符。树一旦存在，就不要更改 `X`；它可修改只是为了让测试能在子 shell 中覆盖它。
- MSYS2 Bash 构建不支持键中的原始回车符（`0x0D`），NUL 也无法在 Bash 变量中表示。请让树的键和值都不包含这两者。值中的 CR 也不是可移植的约定。
- 调用 `x` API 时请保持默认的 `IFS`。标记列表使用默认的空格分隔符存储。
- 树是普通的关联数组数据，但不要用 `declare -p` 对其进行序列化：请使用 JSON 或转储格式。`declare -p` 的输出是内部表示，不是兼容性约定。

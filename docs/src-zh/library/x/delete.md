# 删除

```text
x_delete TREE PATH [OUT_ARRAY]
```

- **参数：** 树名称；要移除的路径（`""` 重置树）；可选的调用方声明的索引数组名称。
- **读取/写入：** `TREE`。
- **写入：** 移除目标及其所有后代。如果 `OUT_ARRAY` 非空，则先清空它，并在确实移除节点时接收两个元素：被移除节点的 ID 及其物理路径。缺失的路径会使其保持为空。空的 `PATH` 会重置树并返回 `("1" "")`。
- **返回：** `X_RET_ENUM_OK` 表示删除或幂等的缺失/越界删除；无效标记返回 `X_RET_ENUM_KEY_IS_INVALID`；空/无效分隔符返回 `X_RET_ENUM_KEY_IS_NULL`。
- **副作用：** 如果最后一个子节点被移除，父节点会保留为空容器。ID 和 `max_index` 从不减小，已删除的 ID 不会被复用。

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
x_inserts t "" "{a}$X{deep}$X" "1" "{b}$X" "2"
declare -a removed=()
printf '%s\n' '--- before ---'
x_dump t
x_delete t "{a}$X" removed
printf 'removed id=%s key=%s\n' "${removed[0]}" "${removed[1]//$X/|}"
printf '%s\n' '--- after ---'
x_dump t
```

输出：

```text
--- before ---
t(1) ->
    {a}(2)
        {deep}(3) => 1
    {b}(4) => 2
    max_index => 5
removed id=2 key={a}|
--- after ---
t(1) ->
    {b}(4) => 2
    max_index => 5
```

变化：`{a}` 子树已被移除；输出对标识了被移除的节点。

## 移除了什么

`x_delete` 移除目标节点及其下的每个节点。它会重写父节点的子节点列表，并移除该节点的子节点查找条目。如果没有子节点剩余，父节点会保留为空对象或数组；它不会被删除。已有的兄弟节点 ID 和逻辑数组索引不会重新编号。

按逻辑索引移除数组元素后，索引会恢复正常：如果删除 `{items}[0]`，原来的 `{items}[1]` 会成为新的 `{items}[0]`。它的物理 ID 不会改变。

## 缺失和越界的路径

以下情况都是成功的空操作，不会修改树：

```text
ordinary missing key
positive array index beyond the array
negative array index whose magnitude exceeds the array length
```

唯一的非成功结果是：键分隔符语法格式错误时的 `X_RET_ENUM_KEY_IS_NULL`，以及无效标记时的 `X_RET_ENUM_KEY_IS_INVALID`。缺失路径不是错误；清理代码调用 `x_delete` 时无需先检查是否存在。即使路径缺失，提供的输出数组也会被清空，因此不要把它用作先前删除操作的日志。

## 重置根节点

空路径是合法的重置操作：

```bash
declare -A r=()
x_init r "$X_TYPE_ARR"
x_insert r "[0]$X" "x"
printf '%s\n' '--- before ---'
x_dump r
x_delete r ""
printf '%s\n' '--- after ---'
x_dump r
```

输出：

```text
--- before ---
r(1) ->
    0(2) = x
    max_index => 3
--- after ---
r(1) ->
    []\u001c
    max_index => 2
```

变化：根数组被保留，其子节点被移除，`max_index` 针对空树重置；根 ID 保持为 `X_ROOT_ID`。

## 被移除节点列表

可选输出数组接收的是被移除节点的物理路径，而不是索引路径。这对于跟踪 ID 很有用，但该路径是内部数据，在 ID 重建后可能会改变。上面的主示例打印 `removed id=2 key={a}|`。对于数组元素，物理路径包含其 `<id>` 标记（例如 `{items}|<5>|`），而不是逻辑索引 `[1]`。

[读取与写入](write.md#arrays)中的 pop/shift 辅助函数会在读取元素后调用 `x_delete`。

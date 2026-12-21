# 读取与写入

在下面的签名中，`TREE` 是已声明的关联数组的名称，`PATH` 是以 `$X` 结尾的路径字符串，`VALUE` 是叶子字符串或值标记，`OUT_ARRAY` 是调用方声明的索引数组，`OUT_ASSOC` 是已声明的关联数组，`OUT_VAR` 是标量变量。签名中指定的输出数组通常会在使用前清空；`x_insert` 的可选输出数组是例外（它会追加）。`REPLY` 的值会被覆盖。

下面的示例都假设已经完成此设置。它定义了测试树 `t`，并且不产生输出。

```bash
declare -gA t=()
fixture () {
    t=()
    x_init t "$X_TYPE_OBJ"
    x_inserts t "" \
        "{name}$X" "Lattice" \
        "{items}$X" "$X_VALUE_NULL_ARR" \
        "{items}$X[0]$X" "one" \
        "{items}$X[1]$X" "two" \
        "{meta}$X" "$X_VALUE_NULL_OBJ" \
        "{meta}$X{owner}$X" "Ada"
}
```

输出：（无；仅完成设置）。除非示例自己创建树，否则下面的每个示例都在执行 `fixture` 后从全新的 `t` 开始。

## 读取叶子

```text
x_get_leaf TREE PATH
```

- **参数：** 关联数组名称；路径字符串。
- **读取：** `TREE` 中的目标叶子。
- **写入：** `REPLY` = 原始叶子值（包括任何标记末尾的 `$X`）。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_IS_NOTFOUND`；`X_RET_ENUM_KEY_IS_INVALID`；`X_RET_ENUM_KEY_OUT_OF_INDEX`；`X_RET_ENUM_KEY_IS_NOT_LEAF`；`X_RET_ENUM_KEY_IS_NULL`。路径解析常量来自标记解析器。
- **副作用：** 无。

```bash
fixture
if x_get_leaf t "{items}$X[1]$X"; then
    printf 'value=%s\n' "$REPLY"
else
    printf 'not a leaf\n'
fi
```

输出：

```text
value=two
```

`x_get_leaf` 是严格的。它不会为空容器返回 `"{}"` 或 `"[]"`；它会返回 `X_RET_ENUM_KEY_IS_NOT_LEAF`。null 叶子是叶子，因此它返回 `X_RET_ENUM_OK`，且 `REPLY` 等于 `"$X_VALUE_NULL"`。需要节点种类时使用 `x_get_node_type`；目标可能是容器时使用 `x_get_tree`。

## 获取子树与节点种类

```text
x_get_tree OUT_ASSOC TREE PATH [START_ID START_PREFIX]
```

- **参数：** 输出关联数组名称；树名称；路径；可选的预解析起始对（要么两者都提供，要么都不提供；普通调用方会省略它们）。
- **读取：** 目标节点及其所有后代；当 `PATH` 为空时读取整棵树。
- **写入：** `OUT_ASSOC`，先清空为空数组，然后填充一棵新树，其根使用 `X_ROOT_ID`。被复制的子节点 ID 和源 `max_index` 会保留，因此它们可能稀疏。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_IS_LEAF`；`X_RET_ENUM_KEY_IS_NOTFOUND`；`X_RET_ENUM_KEY_IS_INVALID`；`X_RET_ENUM_KEY_OUT_OF_INDEX`；`X_RET_ENUM_KEY_IS_NULL`。
- **副作用：** 即使调用无法解析路径，`OUT_ASSOC` 也会被清空。源树不会被修改。

```bash
fixture
declare -A sub=()
if x_get_tree sub t "{items}$X"; then
    printf '%s\n' 'copied subtree:'
    x_dump sub
else
    printf 'not a container\n'
fi
```

输出：

```text
copied subtree:
sub(1) ->
    0(4) = one
    1(5) = two
    max_index => 8
```

单个叶子值使用 `x_get_leaf`，嵌套对象或数组使用 `x_get_tree`。`x_get_tree` 不会压缩 ID。

```text
x_get_node_type TREE NODE_OR_PATH [id|path]
```

- **参数：** 树名称；节点 ID 或路径；可选的查找模式。默认是 `id`；将 `path` 作为第三个参数传入以解析路径。
- **读取：** 节点元数据。
- **写入：** 无（不设置 `REPLY`）。
- **返回：** 退出状态中的节点种类：`X_NODE_KIND_OBJ`、`X_NODE_KIND_ARR`、`X_NODE_KIND_OBJ_EMPTY`、`X_NODE_KIND_ARR_EMPTY`、`X_NODE_KIND_LEAF`、`X_NODE_KIND_LEAF_NULL` 或 `X_NODE_KIND_UNKNOWN`。
- **副作用：** 无。

```bash
fixture
x_get_node_type t "{meta}$X{owner}$X" path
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

完整列表参见[节点种类](nodes.md#node-kinds)。

## 插入

```text
x_insert TREE PATH VALUE [START_ID START_PREFIX [OUT_ARRAY]]
```

- **参数：** 树名称；完整路径；叶子值或空容器标记；可选的预解析起始节点 ID 和物理前缀（两者都提供或都不提供）；可选的索引数组名称，用于接收追加的 `node_id physical_key` 对。
- **读取/写入：** 读取并更新 `TREE`。
- **写入：** 创建缺失的中间节点，更新 `TREE`，并且如果 `OUT_ARRAY` 非空，则**追加**一个 `node_id`、`physical_key` 对。它不会清空该数组。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_IS_INVALID`；`X_RET_ENUM_KEY_OUT_OF_INDEX`；`X_RET_ENUM_KEY_IS_NULL`；`X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`。缺失的中间节点不是错误；它们会被创建。
- **副作用：** 树是唯一的数据存储；不使用 `REPLY`。

`x_insert` 是带验证的插入函数。它的主要情况如下：

| 情况 | 结果 |
|---|---|
| 缺失的中间对象/数组节点 | 自动创建 |
| `[n]` 之前缺失的数组位置 | 用 null 叶子填充 |
| 路径上的 null 叶子后跟 `{k}` 或 `[i]` | 升级为对象或数组 |
| 路径上的普通标量叶子后跟子节点 | `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`；无法向下进入 |
| 非空容器作为最终目标 | `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`；请先删除它 |
| 带有不同值的空对象/数组目标 | `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` |
| 叶子目标被叶子覆盖 | 允许；值被替换 |
| 用空容器标记写入叶子目标 | 将该叶子转换为该空容器 |

叶子可以被空对象/数组标记替换，但非空容器不能被叶子或其他容器替换。null 叶子在路径上具有特殊的“直通”行为。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{p}$X" "$X_VALUE_NULL"
printf '%s\n' '--- before ---'
x_dump a
x_insert a "{p}$X{c}$X" "value"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    {p}(2) => null\u001c
    max_index => 3
--- after ---
a(1) ->
    {p}(2)
        {c}(3) => value
    max_index => 4
```

变化：null 叶子 `{p}` 变成了对象，并新增了子节点 `{c}`。

<a id="arrays"></a>

## 数组

数组节点是有序的。数组操作使用逻辑 `[i]` 路径，而不是物理 `<id>` 标记：

```text
[i]     access/replace position i; negative counts from the end
[n]     beyond the end extends the array, filling gaps with null leaves
(0)     insert at the head, shifting existing elements
(n)     insert at position n, shifting later elements; n is non-negative
```

```bash
declare -A b=()
x_init b "$X_TYPE_ARR"
printf '%s\n' '--- before ---'
x_dump b
x_insert b "[0]$X" "a"
x_insert b "[3]$X" "d"
x_insert b "(0)$X" "first"
x_insert b "(2)$X" "mid"
printf '%s\n' '--- after ---'
x_dump b
```

输出：

```text
--- before ---
b(1) ->
    []\u001c
    max_index => 2
--- after ---
b(1) ->
    0(6) = first
    1(2) = a
    2(7) = mid
    3(3) = null\u001c
    4(4) = null\u001c
    5(5) = d
    max_index => 8
```

变化：`[3]` 用 null 扩展了数组，`(0)` 在头部插入了 `first`，`(2)` 插入 `mid` 并发生移位。`(0)` 是真正的头部插入，而不是对索引 0 赋值。插入或删除元素时，后续元素会移动到新的逻辑索引；它们的物理 ID 保持不变。已有的 `[i]` 索引在调用时解析。

`x_array_push` 直接向已有的数组节点追加元素：

```text
x_array_push TREE ARRAY_PATH VALUE
```

- **参数：** 树名称；指向数组节点的路径；值或空容器标记。
- **读取/写入：** `TREE`。
- **写入：** 追加一个子节点，并将 `REPLY` 设置为它的新节点 ID。
- **返回：** `X_RET_ENUM_OK`；路径错误；当目标不是数组时返回 `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`。
- **示例：**

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
printf '%s\n' '--- before ---'
x_dump a
if x_array_push a "" "one"; then printf 'first id=%s\n' "$REPLY"; fi
if x_array_push a "" "two"; then printf 'second id=%s\n' "$REPLY"; fi
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    []\u001c
    max_index => 2
first id=2
second id=3
--- after ---
a(1) ->
    0(2) = one
    1(3) = two
    max_index => 4
```

这些封装函数提供有序的 push/unshift/pop/shift 操作：

```text
x_push_leaf   TREE PARENT_PATH VALUE        [OUT_ARRAY]
x_push_tree   TREE PARENT_PATH SUBTREE      [OUT_ARRAY]
x_unshift_leaf TREE PARENT_PATH VALUE       [OUT_ARRAY]
x_unshift_tree TREE PARENT_PATH SUBTREE     [OUT_ARRAY]
x_pop_leaf    TREE PARENT_PATH OUT_VAR
x_pop_tree    TREE PARENT_PATH OUT_ASSOC
x_shift_leaf  TREE PARENT_PATH OUT_VAR
x_shift_tree  TREE PARENT_PATH OUT_ASSOC
```

`x_push_leaf`/`x_push_tree` 及其 `unshift` 对应函数读取父路径，并在末尾或头部写入一个新元素。它们的可选输出数组会被清空，并接收插入元素的 `node_id physical_key` 对。它们返回底层插入/嫁接常量（`X_RET_ENUM_OK`；路径错误；`X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`；对于树 push，还包括子树验证常量）。当父节点缺失或是 null 叶子时，`x_push_leaf` 会回退到常规插入，因此可以创建数组；`x_push_tree` 使用 `x_graft`。

`pop`/`shift` 封装函数读取最后一个/第一个元素，将其值（对于 `leaf`）或复制的子树（对于 `tree`）写入输出变量，然后从数组中删除它。当数组为空时，它们返回 `X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO`；父节点类型错误时返回 `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`；缺少必需的输出变量名时返回 `X_RET_ENUM_KEY_IS_INVALID`；并传播读取/删除路径常量。每个函数的完整示例参见 [API 参考](api.md#x_pop_leaf)。

受信任的批量追加函数是：

```text
x_push_leaf_fast TREE ARRAY_NODE_ID_OR_EMPTY ARRAY_PREFIX OUT_ARRAY VALUE...
```

当 ID 参数为空时，它从 `ARRAY_PREFIX` 解析节点 ID，将每个值作为该数组节点的新子节点追加，并将 `node_id physical_key` 对追加到 `OUT_ARRAY`（先清空）。它不会检查目标节点是否确实是数组；调用方必须提供已知的数组节点/前缀。路径解析常量会继续传播；空容器值会作为标记接受。

## 快速且受信任的插入

`x_insert` 会验证路径和容器状态。当调用方已经知道形状时，可以使用两个更快的写入函数：

```text
x_insert_dict TREE FULL_PHYSICAL_PATH VALUE [START_ID START_PREFIX]
x_insert_token_dict TREE PARENT_ID_OR_EMPTY PARENT_PREFIX TOKEN VALUE [...]
```

`x_insert_dict` 从根节点开始遍历一条存在或缺失的**对象键**路径，并创建缺失的对象节点。它只支持 `{key}` 和已存在的 `<id>` 标记；`[i]`/`()` 会导致 `X_RET_ENUM_KEY_IS_INVALID`。它不会升级 null 叶子、不会把最终叶子转换为空容器，也不会验证父节点是否为对象或最终目标是否没有子节点。它在最终路径写入值，并返回 `X_RET_ENUM_OK`、物理 `<id>` 缺失时的 `X_RET_ENUM_KEY_IS_NOTFOUND`，或不支持标记时的 `X_RET_ENUM_KEY_IS_INVALID`。仅当路径和父节点类型已经可信时使用它：

```bash
declare -A d=()
x_init d "$X_TYPE_OBJ"
printf '%s\n' '--- before ---'
x_dump d
x_insert_dict d "{a}$X{b}$X" "1"
printf '%s\n' '--- after ---'
x_dump d
```

输出：

```text
--- before ---
d(1) ->
    {}\u001c
    max_index => 2
--- after ---
d(1) ->
    {a}(2)
        {b}(3) => 1
    max_index => 4
```

`x_insert_token_dict` 写入一层直接子节点。标记是**不带**末尾 `$X` 的对象键，例如 `{a}`，或者是已存在的叶子/预分配的 `<id>` 标记。当父 ID 参数为空时，它从物理前缀解析父节点；当显式给出 ID 时，它不会验证 ID/前缀配对。它返回 `X_RET_ENUM_OK`，父路径缺失时返回 `X_RET_ENUM_KEY_IS_NOTFOUND`，前缀分隔符无效时返回 `X_RET_ENUM_KEY_IS_NULL`，自动定位的父节点是叶子时返回 `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`。标记参数不会被验证。它不会解释 `[i]` 或 `()`：这些会被存储为字面对象键，因此不要传入数组标记。传入带末尾 `$X` 的标记同样属于误用，会产生格式错误的键数据。不要用它覆盖空容器目标；它假定该路径是叶子或者是新路径。

```bash
declare -A k=()
x_init k "$X_TYPE_OBJ"
x_insert k "{meta}$X" "$X_VALUE_NULL_OBJ"
printf '%s\n' '--- before ---'
x_dump k
x_insert_token_dict k "" "{meta}$X" "{role}" "admin" "{team}" "core"
printf '%s\n' '--- after ---'
x_dump k
```

输出：

```text
--- before ---
k(1) ->
    {meta}(2) => {}\u001c
    max_index => 3
--- after ---
k(1) ->
    {meta}(2)
        {role}(3) => admin
        {team}(4) => core
    max_index => 5
```

只要路径可能需要类型升级、数组语义或处理不受信任的输入，就应使用 `x_insert`。有关性能方面的理由，参见 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#choosing-an-insert-api)。

## 删除

```text
x_delete TREE PATH [OUT_ARRAY]
```

- **参数：** 树名称；要移除的路径；可选的索引数组名称。
- **读取/写入：** `TREE`；移除该节点及其子树。
- **写入：** 如果 `OUT_ARRAY` 非空，则清空它，并在确实移除节点时存储两个元素：被移除节点的 ID 及其物理路径。缺失的路径会使其保持为空。空路径会重置树并返回 `("1" "")`。
- **返回：** `X_RET_ENUM_OK` 表示实际删除或幂等的缺失/越界路径；无效标记返回 `X_RET_ENUM_KEY_IS_INVALID`；无效分隔符返回 `X_RET_ENUM_KEY_IS_NULL`。
- **副作用：** 如果最后一个子节点被移除，父节点会保留为空容器。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{a}$X{deep}$X" "1" "{b}$X" "2"
printf '%s\n' '--- before ---'
x_dump a
x_delete a "{a}$X"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    {a}(2)
        {deep}(3) => 1
    {b}(4) => 2
    max_index => 5
--- after ---
a(1) ->
    {b}(4) => 2
    max_index => 5
```

变化：`{a}` 子树已被移除；`{b}` 和 `max_index` 没有重新编号。删除不存在的键或越界的数组索引是成功的空操作。完整规则和前后对比示例参见[删除](delete.md)。

## 多次插入

```text
x_inserts TREE OUT_ARRAY_OR_EMPTY KEY1 VALUE1 KEY2 VALUE2 ...
```

当 `OUT_ARRAY` 名称非空时，`x_inserts` 会清空它，并按顺序用 `x_insert` 应用每个 `KEY VALUE` 对。每个键都是完整的、以 `$X` 结尾的路径。它在首次插入失败时停止并返回该 `x_insert` 常量；已经应用的对会保留。输出名称为空时，它只构建树。

`x_qinserts` 是共享前缀的批量形式：

```text
x_qinserts TREE leaves:OUT_ARRAY  COMMON_PREFIX KEY1 VALUE1 ...
x_qinserts TREE common:OUT_ARRAY  COMMON_PREFIX KEY1 VALUE1 ...
```

公共前缀只插入一次；后续对会相对于解析出的物理前缀和节点 ID 写入。在 `leaves` 模式下，输出数组为每个叶子接收一个 `node_id physical_key` 对。在 `common` 模式下，它只接收公共前缀节点的对。输出数组会被清空。`x_insert` 常量会继续传播；缺失/未知的返回模式或输出规格会给出 `X_RET_ENUM_KEY_IS_INVALID`。如果前缀之后只有一个值参数，它会直接写入前缀处，而不是被当作键值对。

公共前缀可以包含数组插入标记 `(n)`；只有第一次插入会解释它，后续的键参数不得包含 `()`。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{cfg}$X" "$X_VALUE_NULL_OBJ"
declare -a leaves=()
printf '%s\n' '--- before ---'
x_dump a
x_qinserts a "leaves:leaves" "{cfg}$X" "{host}$X" "localhost" "{port}$X" "5432"
printf 'leaves:'
printf ' <%s>' "${leaves[@]//$X/|}"
printf '\n'
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    {cfg}(2) => {}\u001c
    max_index => 3
leaves: <3> <{cfg}|{host}|> <4> <{cfg}|{port}|>
--- after ---
a(1) ->
    {cfg}(2)
        {host}(3) => localhost
        {port}(4) => 5432
    max_index => 5
```

变化：空的 `{cfg}` 对象新增了 `{host}` 和 `{port}`；输出数组保存每个叶子的节点 ID 和物理键。

## 嫁接子树

```text
x_graft TARGET_TREE PREFIX SUBTREE_TREE [OUT_ARRAY]
```

`x_graft` 将 `SUBTREE_TREE` 的每个叶子和空容器复制到 `TARGET_TREE` 中 `PREFIX` 之下。源树不会被修改。`OUT_ARRAY` 会被清空，并在成功时接收挂载前缀的 `node_id physical_key` 对；它**不是**逐叶子的列表。它返回 `X_RET_ENUM_OK`，验证源树（`X_RET_ENUM_TREE_IS_INVALID`、`X_RET_ENUM_TREE_IS_EMPTY`、`X_RET_ENUM_TREE_NOT_HAVE_ROOT`），并传播插入错误。第一次插入可能会创建挂载点；`PREFIX` 中的数组插入标记只会在该第一次插入时处理。

```bash
declare -A src=()
x_init src "$X_TYPE_OBJ"
x_inserts src "" "{a}$X" "1" "{b}$X{c}$X" "2"
declare -A a=()
x_init a "$X_TYPE_OBJ"
declare -a ginfo=()
printf '%s\n' '--- before ---'
x_dump a
x_graft a "{copy}$X" src ginfo
printf 'mount id=%s key=%s\n' "${ginfo[0]}" "${ginfo[1]//$X/|}"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    {}\u001c
    max_index => 2
mount id=2 key={copy}|
--- after ---
a(1) ->
    {copy}(2)
        {a}(3) => 1
        {b}(4)
            {c}(5) => 2
    max_index => 6
```

变化：源子树已挂载到 `{copy}` 下；输出对报告的是挂载节点。

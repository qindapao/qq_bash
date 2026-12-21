# API 参考

这是公开 `x` API 的速查页。教程页面解释模型并展示更长的完整示例；这里的每个函数都列出其参数、读取和写入的内容、返回常量，以及带有实际输出的可运行示例。

## 约定

- `TREE`、`OUT_ASSOC`、`OUT_ARRAY` 和 `OUT_VAR` 是调用方声明的变量的**名称**。`TREE` 和 `OUT_ASSOC` 是关联数组；`OUT_ARRAY` 是索引数组；`OUT_VAR` 是标量（或在条目明确说明的情况下是关联数组）。
- `PATH` 是以 `$X` 结尾的标记字符串；在函数允许的情况下，`""` 表示根节点。`VALUE` 是原始叶子字符串或值标记，例如 `"$X_VALUE_NULL_ARR"`。`KEY`、`PREFIX`、`ID` 和 `SUBTREE` 是字符串；子树是另一个树数组的名称。
- 除非条目另有说明，提供的输出数组在填充前会被**清空**。`x_insert` 的可选输出数组是值得注意的例外：它会追加。输出对始终是先 `node_id`，后物理键。
- 返回值与符号常量比较，绝不按数字比较。路径解析失败来自标记解析器，包括 `X_RET_ENUM_KEY_IS_NOTFOUND`（路径缺失或正索引越界）、`X_RET_ENUM_KEY_IS_INVALID`、`X_RET_ENUM_KEY_OUT_OF_INDEX`（负索引越过开头）和 `X_RET_ENUM_KEY_IS_NULL`（必需的键/分隔符为空或无效）。下面的函数列出了它们可能返回的常量。
- `x_get_node_type` 比较特殊：它的退出状态是一个 `X_NODE_KIND_*` 值，而不是 `X_RET_ENUM_*` 值。扁平层结果使用单独的 `X_FLAT_*` 常量。根类型使用 `X_TYPE_OBJ` 和 `X_TYPE_ARR`。

常见的操作结果常量：

| 常量 | 含义 |
|---|---|
| `X_RET_ENUM_OK` | 成功 |
| `X_RET_ENUM_KEY_IS_LEAF` | 需要容器的目标却是叶子 |
| `X_RET_ENUM_KEY_IS_NOTFOUND` | 路径未找到，或正数组索引越界 |
| `X_RET_ENUM_KEY_IS_INVALID` | 无效的标记/路径 |
| `X_RET_ENUM_KEY_OUT_OF_INDEX` | 负数组索引越界 |
| `X_RET_ENUM_KEY_IS_NOT_LEAF` | 需要叶子的目标却是容器 |
| `X_RET_ENUM_KEY_IS_NULL` | 必需的键/路径为空，或其分隔符无效 |
| `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` | 父节点类型与操作冲突 |
| `X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO` | 数组为空（pop/shift） |
| `X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED` | 缺少必需的外部工具 |
| `X_RET_ENUM_KEY_BJSON_TYPE_INVALID` | 所选 JSON/bjson 值不是对象或数组 |
| `X_RET_ENUM_KEY_PARAMETER_LENGTH_EXCEEDS_LIMIT` | 序列化后的键超过进程限制 |
| `X_RET_ENUM_TREE_IS_INVALID` | 树参数无效 |
| `X_RET_ENUM_TREE_IS_EMPTY` | 树参数为空 |
| `X_RET_ENUM_TREE_NOT_HAVE_ROOT` | 树参数没有根节点 |
| `X_RET_ENUM_TREE_IS_NOT_SAME` | 两棵树在逻辑上不相等 |

下面的示例共享此设置。它定义了测试树 `t` 以及一个仅供示例使用的小型种类名称辅助函数。它不产生输出。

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
kind_name () {
    case "$1" in
        "$X_NODE_KIND_OBJ")       printf 'object' ;;
        "$X_NODE_KIND_ARR")       printf 'array' ;;
        "$X_NODE_KIND_OBJ_EMPTY") printf 'empty-object' ;;
        "$X_NODE_KIND_ARR_EMPTY") printf 'empty-array' ;;
        "$X_NODE_KIND_LEAF")      printf 'leaf' ;;
        "$X_NODE_KIND_LEAF_NULL") printf 'null-leaf' ;;
        *)                        printf 'unknown' ;;
    esac
}
```

输出：（无；仅完成设置）。

每个示例都是独立的：可以将其视为已加载该设置的全新 shell，或使用 `fixture` 重建 `t`。

## 创建与验证

### x_init

```text
x_init TREE [ROOT_KIND]
```

- **参数：** 已存在的关联数组名称；可选的根种类 `X_TYPE_OBJ`（默认）或 `X_TYPE_ARR`。
- **读取/写入：** 用新的根节点（ID 为 `X_ROOT_ID`）替换 `TREE`，并为下一个节点初始化 `max_index`。
- **返回：** `X_RET_ENUM_OK`。
- **副作用：** 丢弃 `TREE` 之前的所有内容。

```bash
declare -A u=()
printf 'before entries=%s\n' "${#u[@]}"
x_init u "$X_TYPE_ARR"
x_dump u
```

输出：

```text
before entries=0
u(1) ->
    []\u001c
    max_index => 2
```

### x_key_is_valid

```text
x_key_is_valid KEY
```

- **参数：** 路径字符串。
- **读取/写入：** 无。
- **返回：** 当 `KEY` 非空、不以 `$X` 开头、没有相邻分隔符且以 `$X` 结尾时，返回 `X_RET_ENUM_OK`；否则返回 `X_RET_ENUM_KEY_IS_NULL`（并向 stderr 写入诊断信息）。
- **副作用：** 无。只检查分隔符位置；标记形状由解析路径的 API 检查。

```bash
if x_key_is_valid "{a}$X{b}$X"; then
    printf 'valid path\n'
else
    printf 'invalid path\n'
fi
```

输出：

```text
valid path
```

## 读取

### x_get_leaf

```text
x_get_leaf TREE PATH
```

- **参数：** 树名称；路径。
- **读取：** `PATH` 处的叶子。
- **写入：** `REPLY`，先清空，然后写入原始叶子值（标记保留末尾的 `$X`）。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_IS_NOTFOUND`；`X_RET_ENUM_KEY_IS_INVALID`；`X_RET_ENUM_KEY_OUT_OF_INDEX`；`X_RET_ENUM_KEY_IS_NOT_LEAF`；`X_RET_ENUM_KEY_IS_NULL`。
- **副作用：** 无。null 叶子是叶子，并返回 `X_RET_ENUM_OK`。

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

### x_get_tree

```text
x_get_tree OUT_ASSOC TREE PATH [START_ID START_PREFIX]
```

- **参数：** 输出关联数组名称；树名称；路径；可选的预解析起始对（两者都提供或都不提供）。
- **读取：** 目标节点及其后代；空的 `PATH` 复制整棵树。
- **写入：** `OUT_ASSOC`，先清空。副本根是 `X_ROOT_ID`；被复制的子节点 ID 和源 `max_index` 会保留，因此 ID 可能稀疏。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_IS_LEAF`；`X_RET_ENUM_KEY_IS_NOTFOUND`；`X_RET_ENUM_KEY_IS_INVALID`；`X_RET_ENUM_KEY_OUT_OF_INDEX`；`X_RET_ENUM_KEY_IS_NULL`。
- **副作用：** 即使失败，`OUT_ASSOC` 也会被清空；源树未变。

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

### x_get_node_type

```text
x_get_node_type TREE NODE_OR_PATH [id|path]
```

- **参数：** 树名称；节点 ID 或路径；可选模式，默认 `id`。传入 `path` 以将第二个参数解析为路径。
- **读取：** 节点元数据。
- **写入：** 无（不设置 `REPLY`）。
- **返回：** 退出状态中的种类：`X_NODE_KIND_OBJ`、`X_NODE_KIND_ARR`、`X_NODE_KIND_OBJ_EMPTY`、`X_NODE_KIND_ARR_EMPTY`、`X_NODE_KIND_LEAF`、`X_NODE_KIND_LEAF_NULL` 或 `X_NODE_KIND_UNKNOWN`。
- **副作用：** 无。

```bash
fixture
x_get_node_type t "{meta}$X{owner}$X" path
case $? in
    "$X_NODE_KIND_LEAF") printf 'node is a leaf\n' ;;
    "$X_NODE_KIND_OBJ")  printf 'node is an object\n' ;;
    *)                   printf 'other kind\n' ;;
esac
```

输出：

```text
node is a leaf
```

### x_iter

```text
x_iter OUT_ARRAY TREE [PREFIX] [BITMAP] [NODE_ID]
```

- **参数：** 索引输出数组名称；树名称；可选前缀；可选位图；可选的已知节点 ID。
- **读取：** 所选节点的直接子节点。
- **写入：** `OUT_ARRAY`，先清空，然后为每个子节点的每个启用字段按固定顺序追加一个元素：类型、索引标记、值、物理标记、节点 ID。位：1 类型，2 索引，4 值，8 物理标记，16 节点 ID。默认 `2#01001`（类型和物理标记）。对于数组，索引字段是整数；对于对象，索引字段是 `{key}`。
- **返回：** `X_RET_ENUM_OK`；路径错误（`X_RET_ENUM_KEY_IS_NOTFOUND`、`X_RET_ENUM_KEY_IS_INVALID`、`X_RET_ENUM_KEY_OUT_OF_INDEX`、`X_RET_ENUM_KEY_IS_NULL`）。
- **副作用：** 替换 `OUT_ARRAY`。提供 `NODE_ID` 会跳过前缀解析，且它必须与前缀匹配。

```bash
fixture
declare -a row=()
x_iter row t "{meta}$X" 31
for ((i = 0; i < ${#row[@]}; i += 5)); do
    printf '%s | %s | %s | %s | %s\n' \
        "$(kind_name "${row[i]}")" "${row[i+1]}" "${row[i+2]}" \
        "${row[i+3]}" "${row[i+4]}"
done
```

输出：

```text
leaf | {owner} | Ada | {owner} | 7
```

种类字段是 `X_NODE_KIND_*` 常量；示例使用 `kind_name` 将其映射为名称。默认位图只选择种类和物理标记。

### x_walk

```text
x_walk TREE [PREFIX] [CALLBACK]
```

- **参数：** 树名称；可选的起始路径；可选的回调函数名称（默认 `x_cb_print`）。
- **读取：** 起始节点的每个后代，但不包括起始节点。
- **写入：** 仅通过回调函数写入；没有输出变量。
- **返回：** `X_RET_ENUM_OK`；回调停止遍历时返回回调的非 `X_RET_ENUM_OK` 代码；路径错误（`X_RET_ENUM_KEY_IS_NOTFOUND`、`X_RET_ENUM_KEY_IS_INVALID`、`X_RET_ENUM_KEY_OUT_OF_INDEX`、`X_RET_ENUM_KEY_IS_NULL`）。
- **副作用：** 调用回调函数。回调函数接收八个参数：节点种类、索引标记、索引完整路径、值、物理标记、物理完整路径、节点 ID、父节点 ID。父节点在其所有后代之前被调用，每个节点调用一次，回调返回非 `X_RET_ENUM_OK` 时会停止遍历。兄弟节点顺序不属于约定；需要有序的单层遍历时请使用 `x_iter`。

```bash
fixture
show () {
    printf 'kind=%s index=%s phy=%s value=%s id=%s parent=%s\n' \
        "$(kind_name "$1")" "${3//$X/|}" "${6//$X/|}" "$4" "$7" "$8"
}
x_walk t "" show
```

输出：

```text
kind=leaf index={name}| phy={name}| value=Lattice id=2 parent=1
kind=array index={items}| phy={items}| value= id=3 parent=1
kind=object index={meta}| phy={meta}| value= id=6 parent=1
kind=leaf index={meta}|{owner}| phy={meta}|{owner}| value=Ada id=7 parent=6
kind=leaf index={items}|[0]| phy={items}|<4>| value=one id=4 parent=3
kind=leaf index={items}|[1]| phy={items}|<5>| value=two id=5 parent=3
```

### x_walk_dict_tree

```text
x_walk_dict_tree TREE [PREFIX] [CALLBACK]
```

- **参数：** 树名称；可选的起始路径；可选的回调函数（默认 `x_cb_print`）。
- **读取：** 仅对象树的后代。
- **写入：** 通过回调函数写入；相同的八个参数，对象键同时用作索引和物理标记/路径。
- **返回：** `X_RET_ENUM_OK`；回调返回码；路径错误；或者遇到数组节点或未知节点时返回 `X_RET_ENUM_KEY_IS_INVALID`。它不支持数组路径或数组节点。
- **副作用：** 调用回调函数。仅用于纯对象树。

```bash
declare -A d=()
x_init d "$X_TYPE_OBJ"
x_inserts d "" "{a}$X" "1" "{b}$X" "$X_VALUE_NULL_OBJ" "{b}$X{c}$X" "2"
show () { printf 'kind=%s path=%s value=%s\n' "$(kind_name "$1")" "${3//$X/|}" "$4"; }
x_walk_dict_tree d "" show
```

输出：

```text
kind=leaf path={a}| value=1
kind=object path={b}| value=
kind=leaf path={b}|{c}| value=2
```

### x_cb_print

```text
x_cb_print KIND INDEX_TOKEN INDEX_PATH VALUE PHYS_TOKEN PHYS_PATH NODE_ID PARENT_ID
```

- **参数：** 传给 `x_walk` 回调函数的八个参数。
- **读取/写入：** 除其参数外不读取/写入任何内容。
- **写入：** 向 stdout 为每个访问到的节点写入一行格式化文本。
- **返回：** `X_RET_ENUM_OK`。
- **副作用：** 打印。它是 `x_walk` 和 `x_walk_dict_tree` 的默认回调函数；其演示行会打印原始的 `X_NODE_KIND_*` 种类，因此在新代码中更适合使用自定义的名称映射回调函数。

下面的空树没有后代，因此不会产生回调行：

```bash
declare -A d=()
x_init d "$X_TYPE_OBJ"
x_walk d "" x_cb_print
printf 'walk finished\n'
```

输出：

```text
walk finished
```

### x_equals

```text
x_equals TREE_A TREE_B
```

- **参数：** 两个树名称。
- **读取：** 两棵树。
- **写入：** 无。
- **返回：** 逻辑数据相等时返回 `X_RET_ENUM_OK`；否则返回 `X_RET_ENUM_TREE_IS_NOT_SAME`。
- **副作用：** 无。比较根种类、每个逻辑索引路径、节点种类和值，包括数组顺序（对象键顺序无关紧要）。物理 ID 和 `max_index` 被忽略。不匹配时会打印诊断信息。

```bash
fixture
if x_equals t t; then
    printf 'trees are equal\n'
else
    printf 'trees differ\n'
fi
```

输出：

```text
trees are equal
```

## 写入

### x_insert

```text
x_insert TREE PATH VALUE [START_ID START_PREFIX [OUT_ARRAY]]
```

- **参数：** 树名称；路径；叶子值或标记；可选的预解析起始 ID 和物理前缀（两者都提供，或都为空字符串）；可选的索引数组名称（仅收集输出时，为起始对传入空字符串）。
- **读取/写入：** `TREE`；创建缺失的中间节点，并用 null 叶子填充缺失的数组位置。
- **写入：** 更新 `TREE`；提供 `OUT_ARRAY` 时，追加 `node_id physical_key` 对（不会清空该数组）。路径上的 null 叶子会升级为对象/数组；最终叶子可以被覆盖或转换为空容器；非空容器和普通叶子中间节点会拒绝冲突的写入。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_IS_INVALID`；`X_RET_ENUM_KEY_OUT_OF_INDEX`；`X_RET_ENUM_KEY_IS_NULL`；`X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`。
- **副作用：** 更新树。不使用 `REPLY`。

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

### x_inserts

```text
x_inserts TREE OUT_ARRAY_OR_EMPTY KEY VALUE [KEY VALUE ...]
```

- **参数：** 树名称；输出数组名称或 `""`；键值对，键为完整的、以 `$X` 结尾的路径。
- **读取/写入：** `TREE`。
- **写入：** 按顺序使用 `x_insert` 应用各对。非空的 `OUT_ARRAY` 会先清空，并为每个插入的叶子接收一个 `node_id physical_key` 对。
- **返回：** `X_RET_ENUM_OK`，或首个 `x_insert` 结果（`X_RET_ENUM_KEY_IS_INVALID`、`X_RET_ENUM_KEY_OUT_OF_INDEX`、`X_RET_ENUM_KEY_IS_NULL`、`X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`）。
- **副作用：** 在首次失败时停止；之前的对仍保持已应用。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
printf '%s\n' '--- before ---'
x_dump a
x_inserts a "" "{role}$X" "admin" "{team}$X" "core"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    {}\u001c
    max_index => 2
--- after ---
a(1) ->
    {role}(2) => admin
    {team}(3) => core
    max_index => 4
```

变化：新增了两个对象子节点。

### x_qinserts

```text
x_qinserts TREE leaves:OUT_ARRAY COMMON_PREFIX KEY VALUE [KEY VALUE ...]
x_qinserts TREE common:OUT_ARRAY COMMON_PREFIX KEY VALUE [KEY VALUE ...]
```

- **参数：** 树名称；返回规格 `<mode>:<array-name>`；公共前缀；键值对（键以 `$X` 结尾）。当末尾恰好只有一个参数时，该值会直接写入前缀处。
- **读取/写入：** `TREE`；解析一次公共前缀，并相对于解析出的物理前缀/节点 ID 写入其余各对。
- **写入：** 命名数组，先清空。`leaves:` 接收每个叶子的 `node_id physical_key` 对；`common:` 只接收公共前缀的对。
- **返回：** `X_RET_ENUM_OK`；返回规格/模式错误时返回 `X_RET_ENUM_KEY_IS_INVALID`；或传播的 `x_insert` 结果。
- **副作用：** 只有第一次插入会解释公共前缀中的数组插入标记 `()`；后续键不得包含 `()`。在第一次插入失败时停止。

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

### x_insert_dict

```text
x_insert_dict TREE FULL_PHYSICAL_PATH VALUE [START_ID START_PREFIX]
```

- **参数：** 树名称；完整对象路径；值；可选的匹配预解析起始对。
- **读取/写入：** `TREE`；使用 `{key}` 创建缺失的对象路径节点，或跟随已有的 `<id>`。
- **写入：** 更新/插入最终值。没有输出变量。
- **返回：** `X_RET_ENUM_OK`；`<id>` 标记不存在时返回 `X_RET_ENUM_KEY_IS_NOTFOUND`；`[i]`/`()` 标记返回 `X_RET_ENUM_KEY_IS_INVALID`。
- **副作用：** 受信任的快速路径。它不检查父节点类型、叶子升级，也不检查最终节点是否有子节点；传入这类情况可能产生不一致的数据。仅使用父节点已知为对象的路径。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
printf '%s\n' '--- before ---'
x_dump a
x_insert_dict a "{meta}$X{team}$X" "core"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    {}\u001c
    max_index => 2
--- after ---
a(1) ->
    {meta}(2)
        {team}(3) => core
    max_index => 4
```

变化：缺失的对象路径已创建，且 `{meta}{team}` 已写入。

### x_insert_token_dict

```text
x_insert_token_dict TREE PARENT_ID_OR_EMPTY PARENT_PREFIX TOKEN VALUE [TOKEN VALUE ...]
```

- **参数：** 树名称；已存在的父节点 ID，或为 `""` 以从前缀解析；物理父前缀；标记/值对。标记是 `{key}`，或已有叶子/预分配的 `<id>`，**不带**末尾 `$X`。
- **读取/写入：** `TREE`；ID 为空时查找父节点，然后创建/更新一层直接子节点。
- **写入：** 更新 `TREE`；没有输出变量。
- **返回：** `X_RET_ENUM_OK`；父路径缺失时返回 `X_RET_ENUM_KEY_IS_NOTFOUND`；前缀分隔符无效时返回 `X_RET_ENUM_KEY_IS_NULL`；自动定位的父节点是叶子时返回 `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`。标记参数和显式提供的 ID/前缀配对不会被验证。
- **副作用：** 受信任的快速路径。`[i]`/`()` 不会被解释为数组标记（它们会成为字面对象键数据），标记末尾带 `$X` 属于误用。它还假定目标路径是新的或是一个叶子，而不是空容器。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{meta}$X" "$X_VALUE_NULL_OBJ"
printf '%s\n' '--- before ---'
x_dump a
x_insert_token_dict a "" "{meta}$X" "{role}" "admin" "{team}" "core"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    {meta}(2) => {}\u001c
    max_index => 3
--- after ---
a(1) ->
    {meta}(2)
        {role}(3) => admin
        {team}(4) => core
    max_index => 5
```

变化：`{meta}` 成为带有 `{role}` 和 `{team}` 的非空对象。

### x_array_push

```text
x_array_push TREE ARRAY_PATH VALUE
```

- **参数：** 树名称；指向数组节点的路径；值。
- **读取/写入：** `TREE`；追加一个新元素。
- **写入：** `REPLY` = 新节点 ID。
- **返回：** `X_RET_ENUM_OK`；路径错误；目标不是数组时返回 `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`。
- **副作用：** 更新树。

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

变化：追加了两个元素。

### x_push_leaf_fast

```text
x_push_leaf_fast TREE ARRAY_NODE_ID_OR_EMPTY ARRAY_PREFIX OUT_ARRAY VALUE...
```

- **参数：** 树名称；已存在的数组节点 ID 或 `""`；物理前缀；输出数组名称（可以是 `""`）；叶子值/标记。
- **读取/写入：** `TREE`；ID 为空时从前缀解析节点，并追加所有值。
- **写入：** `TREE`；清空 `OUT_ARRAY`，并追加每个新叶子的 `node_id physical_key` 对。
- **返回：** `X_RET_ENUM_OK`；路径错误。
- **副作用：** 受信任的追加操作；它不会验证目标节点是否是数组。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
declare -a out=()
printf '%s\n' '--- before ---'
x_dump a
x_push_leaf_fast a "" "" out "one" "two"
for ((i = 0; i < ${#out[@]}; i += 2)); do
    printf 'id=%s key=%s\n' "${out[i]}" "${out[i+1]//$X/|}"
done
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    []\u001c
    max_index => 2
id=2 key=<2>|
id=3 key=<3>|
--- after ---
a(1) ->
    0(2) = one
    1(3) = two
    max_index => 4
```

变化：追加了两个叶子元素；输出对报告了它们的 ID 和物理键。

### x_push_leaf

```text
x_push_leaf TREE PARENT_PATH VALUE [OUT_ARRAY]
```

- **参数：** 树名称；数组父路径；值；可选的输出数组。
- **读取/写入：** `TREE`；在末尾追加。如果父节点缺失或是 null 叶子，则回退到常规插入，以便创建数组。
- **写入：** `TREE`；清空 `OUT_ARRAY`，并追加一个 `node_id physical_key` 对。
- **返回：** `X_RET_ENUM_OK`；传播的插入/路径错误，例如 `X_RET_ENUM_KEY_IS_NOTFOUND`、`X_RET_ENUM_KEY_IS_INVALID`、`X_RET_ENUM_KEY_OUT_OF_INDEX`、`X_RET_ENUM_KEY_IS_NULL` 和 `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`。
- **副作用：** 更新树。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "one"
declare -a out=()
printf '%s\n' '--- before ---'
x_dump a
if x_push_leaf a "" "two" out; then
    printf 'id=%s key=%s\n' "${out[0]}" "${out[1]//$X/|}"
fi
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2) = one
    max_index => 3
id=3 key=<3>|
--- after ---
a(1) ->
    0(2) = one
    1(3) = two
    max_index => 4
```

变化：`"two"` 被追加到逻辑索引 1。

### x_push_tree

```text
x_push_tree TREE PARENT_PATH SUBTREE [OUT_ARRAY]
```

- **参数：** 目标树；数组父路径；源子树名称；可选的输出数组。
- **读取/写入：** 将子树复制到目标的新的末尾元素。
- **写入：** 目标树；清空 `OUT_ARRAY`，并追加新元素的 `node_id physical_key` 对。
- **返回：** 传播的插入/嫁接结果，包括 `X_RET_ENUM_TREE_IS_INVALID`、`X_RET_ENUM_TREE_IS_EMPTY` 和 `X_RET_ENUM_TREE_NOT_HAVE_ROOT`。
- **副作用：** 更新目标；源树未变。

```bash
declare -A sub=()
x_init sub "$X_TYPE_ARR"
x_insert sub "[0]$X" "x"
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "first"
declare -a out=()
printf '%s\n' '--- before ---'
x_dump a
if x_push_tree a "" sub out; then
    printf 'id=%s key=%s\n' "${out[0]}" "${out[1]//$X/|}"
fi
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2) = first
    max_index => 3
id=3 key=<3>|
--- after ---
a(1) ->
    0(2) = first
    1(3)
        0(4) = x
    max_index => 5
```

变化：复制的子树被追加到逻辑索引 1。

### x_unshift_leaf

```text
x_unshift_leaf TREE PARENT_PATH VALUE [OUT_ARRAY]
```

- **参数：** 树名称；数组父路径；值；可选的输出数组。
- **读取/写入：** `TREE`；在位置 `0` 插入，移动已有元素。
- **写入：** `TREE`；清空 `OUT_ARRAY`，并追加新元素的 `node_id physical_key` 对。
- **返回：** 与 `x_push_leaf` 相同的常量。
- **副作用：** 已有数组索引移动；树被更新。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "one"
printf '%s\n' '--- before ---'
x_dump a
x_unshift_leaf a "" "zero"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2) = one
    max_index => 3
--- after ---
a(1) ->
    0(3) = zero
    1(2) = one
    max_index => 4
```

变化：`"zero"` 成为第一个元素，旧元素移动到逻辑索引 1。

### x_unshift_tree

```text
x_unshift_tree TREE PARENT_PATH SUBTREE [OUT_ARRAY]
```

- **参数：** 目标树名称；数组父路径；源子树名称；可选的输出数组。
- **读取/写入：** 将子树复制到目标的新的第一个元素。
- **写入：** 目标树；清空 `OUT_ARRAY`，并追加新元素的 `node_id physical_key` 对。
- **返回：** 与 `x_push_tree` 相同的常量。
- **副作用：** 目标被更新；已有数组索引移动；源树未变。

```bash
declare -A sub=()
x_init sub "$X_TYPE_ARR"
x_insert sub "[0]$X" "x"
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "first"
printf '%s\n' '--- before ---'
x_dump a
x_unshift_tree a "" sub
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2) = first
    max_index => 3
--- after ---
a(1) ->
    0(3)
        0(4) = x
    1(2) = first
    max_index => 5
```

变化：复制的子树成为第一个元素，`"first"` 移动到逻辑索引 1。

### x_graft

```text
x_graft TARGET_TREE PREFIX SUBTREE_TREE [OUT_ARRAY]
```

- **参数：** 目标树名称；挂载前缀；源子树名称；可选的输出数组。
- **读取/写入：** 将源树的所有叶子和空容器复制到目标中该前缀之下。
- **写入：** 目标树。清空 `OUT_ARRAY`，并在成功时存储挂载前缀的 `node_id physical_key` 对（不是每个叶子一对）。
- **返回：** `X_RET_ENUM_OK`；源树无效时返回 `X_RET_ENUM_TREE_IS_INVALID`、`X_RET_ENUM_TREE_IS_EMPTY` 或 `X_RET_ENUM_TREE_NOT_HAVE_ROOT`；以及传播的遍历/插入路径错误。
- **副作用：** 目标被更新；源树未变。第一次插入可能会创建挂载点。

```bash
declare -A src=()
x_init src "$X_TYPE_OBJ"
x_inserts src "" "{a}$X" "1" "{b}$X{c}$X" "2"
declare -A a=()
x_init a "$X_TYPE_OBJ"
declare -a g=()
printf '%s\n' '--- before ---'
x_dump a
x_graft a "{copy}$X" src g
printf 'mount id=%s key=%s\n' "${g[0]}" "${g[1]//$X/|}"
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

## 删除与转换

### x_delete

```text
x_delete TREE PATH [OUT_ARRAY]
```

- **参数：** 树名称；路径（`""` 重置）；可选的输出数组。
- **读取/写入：** 从 `TREE` 移除目标及其子树。
- **写入：** `TREE`；清空 `OUT_ARRAY`，并在移除节点时追加被移除节点的 ID 和物理路径。缺失/越界的路径会使其保持为空；空路径返回 `("1" "")`。
- **返回：** `X_RET_ENUM_OK` 表示删除、缺失路径或越界索引；无效标记返回 `X_RET_ENUM_KEY_IS_INVALID`；无效分隔符返回 `X_RET_ENUM_KEY_IS_NULL`。
- **副作用：** 如果最后一个子节点被移除，父节点会保留为空；ID 和 `max_index` 不会被复用或压缩。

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

变化：`{a}` 子树已被移除；`{b}` 和根的 `max_index` 没有重新编号。

<a id="x_pop_leaf"></a>

### x_pop_leaf

```text
x_pop_leaf TREE PARENT_PATH OUT_VAR
```

- **参数：** 树名称；数组父路径；输出标量变量名称。
- **读取/写入：** 读取最后一个元素，将其写入 `OUT_VAR`，然后删除它。
- **返回：** `X_RET_ENUM_OK`；路径/读取错误；数组为空时返回 `X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO`；父节点不是数组时返回 `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`；缺少必需的输出名称时返回 `X_RET_ENUM_KEY_IS_INVALID`。
- **副作用：** 更新树；`OUT_VAR` 必须已声明。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "one" "[1]$X" "two"
v=''
printf '%s\n' '--- before ---'
x_dump a
if x_pop_leaf a "" v; then printf 'popped=%s\n' "$v"; fi
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2) = one
    1(3) = two
    max_index => 4
popped=two
--- after ---
a(1) ->
    0(2) = one
    max_index => 4
```

变化：最后一个元素被移除；`max_index` 保持不变。

### x_pop_tree

```text
x_pop_tree TREE PARENT_PATH OUT_ASSOC
```

- **参数：** 树名称；数组父路径；输出关联数组名称。
- **读取/写入：** 将最后一个元素作为子树读取，写入 `OUT_ASSOC`，然后删除它。
- **返回：** `X_RET_ENUM_OK`；元素是叶子时返回 `X_RET_ENUM_KEY_IS_LEAF`；路径/读取/删除错误；数组为空时返回 `X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO`；父节点不是数组时返回 `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`；缺少必需的输出名称时返回 `X_RET_ENUM_KEY_IS_INVALID`。
- **副作用：** 更新目标；`OUT_ASSOC` 会被 `x_get_tree` 清空。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "$X_VALUE_NULL_OBJ" "[0]$X{k}$X" "v"
declare -A v=()
printf '%s\n' '--- before ---'
x_dump a
x_pop_tree a "" v
printf '%s\n' '--- popped tree ---'
x_dump v
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2)
        {k}(3) => v
    max_index => 4
--- popped tree ---
v(1) ->
    {k}(3) => v
    max_index => 4
--- after ---
a(1) ->
    []\u001c
    max_index => 4
```

变化：最后一个元素成为一棵独立的树；父数组现在为空。

### x_shift_leaf

```text
x_shift_leaf TREE PARENT_PATH OUT_VAR
```

- **参数：** 树名称；数组父路径；输出标量变量名称。
- **读取/写入：** 读取第一个元素，将其值写入 `OUT_VAR`，然后删除它。
- **返回：** 与 `x_pop_leaf` 相同的常量。
- **副作用：** 数组更新，后续元素移动；`OUT_VAR` 是必需的。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "one" "[1]$X" "two"
v=''
printf '%s\n' '--- before ---'
x_dump a
if x_shift_leaf a "" v; then printf 'shifted=%s\n' "$v"; fi
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2) = one
    1(3) = two
    max_index => 4
shifted=one
--- after ---
a(1) ->
    0(3) = two
    max_index => 4
```

变化：第一个元素被移除；原来的第二个元素移动到逻辑索引 0，ID 不变。

### x_shift_tree

```text
x_shift_tree TREE PARENT_PATH OUT_ASSOC
```

- **参数：** 树名称；数组父路径；输出关联数组名称。
- **读取/写入：** 将第一个元素作为子树读取，写入 `OUT_ASSOC`，然后删除它。
- **返回：** 与 `x_pop_tree` 相同的常量。
- **副作用：** 数组更新，后续元素移动；`OUT_ASSOC` 会被 `x_get_tree` 清空。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "$X_VALUE_NULL_OBJ" "[0]$X{k}$X" "v" "[1]$X" "tail"
declare -A v=()
printf '%s\n' '--- before ---'
x_dump a
x_shift_tree a "" v
printf '%s\n' '--- shifted tree ---'
x_dump v
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2)
        {k}(3) => v
    1(4) = tail
    max_index => 5
--- shifted tree ---
v(1) ->
    {k}(3) => v
    max_index => 5
--- after ---
a(1) ->
    0(4) = tail
    max_index => 5
```

变化：第一个元素成为一棵独立的树；`tail` 移动到逻辑索引 0。

### x_layer_get_flat

```text
x_layer_get_flat arr|obj TREE PATH OUT_VAR [NODE_ID]
```

- **参数：** 预期形状（`arr` 或 `obj`）；树名称；路径；输出变量名称（索引数组或关联数组，与形状匹配）；可选的已知节点 ID。
- **读取：** 直接子节点为叶子或空容器的单层。
- **写入：** `OUT_VAR`，先清空。`arr` 按顺序写入值；`obj` 写入键到值的映射。空容器以标记形式出现。null 叶子目标会返回 `X_FLAT_IS_MATCH`，输出为空。
- **返回：** `X_FLAT_IS_MATCH`；`X_FLAT_IS_NOT_MATCH`；保留的 `X_FLAT_ARRAY_NULL`/`X_FLAT_ASSOC_NULL` 常量（当前代码不会产生）；路径错误；缺少输出名称时返回 `X_RET_ENUM_KEY_IS_INVALID`。
- **副作用：** 替换 `OUT_VAR`。它不会递归进入容器。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{host}$X" "localhost" "{port}$X" "5432"
declare -A flat=()
x_layer_get_flat obj a "" flat
printf 'host=%s port=%s\n' "${flat[host]}" "${flat[port]}"
```

输出：

```text
host=localhost port=5432
```

### x_to_flat_array

```text
x_to_flat_array TREE PATH OUT_ARRAY [NODE_ID]
```

- **参数：** 树名称；指向数组节点的路径；输出索引数组名称；可选的已知节点 ID。
- **读取：** 目标数组节点的扁平层。
- **写入：** `OUT_ARRAY`，先清空，然后按数组顺序写入值。
- **返回：** 与 `x_layer_get_flat` 相同的常量。
- **副作用：** 替换输出数组；不递归。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "one" "[1]$X" "two"
declare -a vals=()
x_to_flat_array a "" vals
printf 'values=%s\n' "${vals[*]}"
```

输出：

```text
values=one two
```

### x_to_flat_assoc

```text
x_to_flat_assoc TREE PATH OUT_ASSOC [NODE_ID]
```

- **参数：** 树名称；指向对象节点的路径；输出关联数组名称；可选的已知节点 ID。
- **读取：** 目标对象节点的扁平层。
- **写入：** `OUT_ASSOC`，先清空，然后写入键/值条目。
- **返回：** 与 `x_layer_get_flat` 相同的常量。
- **副作用：** 替换输出数组；不递归。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{host}$X" "localhost"
declare -A flat=()
x_to_flat_assoc a "" flat
printf 'host=%s\n' "${flat[host]}"
```

输出：

```text
host=localhost
```

### x_pop_to_flat_array

```text
x_pop_to_flat_array TREE PARENT_PATH OUT_ARRAY
```

- **参数：** 树名称；数组父路径；输出索引数组名称。
- **读取：** 将数组父节点的最后一个元素作为扁平数组读取。
- **写入：** `OUT_ARRAY`，先清空；成功后删除该元素。
- **返回：** 扁平化/路径/删除常量，包括 `X_FLAT_IS_MATCH` 和 `X_FLAT_IS_NOT_MATCH`；仅在扁平化读取成功后删除。
- **副作用：** 成功后修改父数组。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" \
    "[0]$X" "keep" \
    "[1]$X" "$X_VALUE_NULL_ARR" \
    "[1]$X[0]$X" "x" \
    "[1]$X[1]$X" "y"
declare -a v=()
printf '%s\n' '--- before ---'
x_dump a
x_pop_to_flat_array a "" v
printf 'popped=%s\n' "${v[*]}"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2) = keep
    1(3)
        0(4) = x
        1(5) = y
    max_index => 6
popped=x y
--- after ---
a(1) ->
    0(2) = keep
    max_index => 6
```

变化：最后一个元素被扁平化写入 `v` 并从数组中移除。

### x_pop_to_flat_assoc

```text
x_pop_to_flat_assoc TREE PARENT_PATH OUT_ASSOC
```

- **参数：** 树名称；数组父路径；输出关联数组名称。
- **读取：** 将数组父节点的最后一个元素作为扁平对象读取。
- **写入：** `OUT_ASSOC`，先清空；成功后删除该元素。
- **返回：** 扁平化/路径/删除常量；仅在扁平化读取成功后删除。
- **副作用：** 成功后修改父数组。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "$X_VALUE_NULL_OBJ" "[0]$X{k}$X" "v"
declare -A v=()
printf '%s\n' '--- before ---'
x_dump a
x_pop_to_flat_assoc a "" v
printf 'popped k=%s\n' "${v[k]}"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2)
        {k}(3) => v
    max_index => 4
popped k=v
--- after ---
a(1) ->
    []\u001c
    max_index => 4
```

变化：最后一个元素被扁平化写入 `v` 并移除。

### x_shift_to_flat_array

```text
x_shift_to_flat_array TREE PARENT_PATH OUT_ARRAY
```

- **参数：** 树名称；数组父路径；输出索引数组名称。
- **读取：** 将数组父节点的第一个元素作为扁平数组读取。
- **写入：** `OUT_ARRAY`，先清空；成功后删除该元素。
- **返回：** 扁平化/路径/删除常量；仅在扁平化读取成功后删除。
- **副作用：** 成功后修改父数组，并移动后续元素。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" \
    "[0]$X" "$X_VALUE_NULL_ARR" \
    "[0]$X[0]$X" "x" \
    "[1]$X" "tail"
declare -a v=()
printf '%s\n' '--- before ---'
x_dump a
x_shift_to_flat_array a "" v
printf 'shifted=%s\n' "${v[*]}"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2)
        0(3) = x
    1(4) = tail
    max_index => 5
shifted=x
--- after ---
a(1) ->
    0(4) = tail
    max_index => 5
```

变化：第一个元素被扁平化写入 `v` 并移除；`tail` 移动了。

### x_shift_to_flat_assoc

```text
x_shift_to_flat_assoc TREE PARENT_PATH OUT_ASSOC
```

- **参数：** 树名称；数组父路径；输出关联数组名称。
- **读取：** 将数组父节点的第一个元素作为扁平对象读取。
- **写入：** `OUT_ASSOC`，先清空；成功后删除该元素。
- **返回：** 扁平化/路径/删除常量；仅在扁平化读取成功后删除。
- **副作用：** 成功后修改父数组，并移动后续元素。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" \
    "[0]$X" "$X_VALUE_NULL_OBJ" \
    "[0]$X{k}$X" "v" \
    "[1]$X" "tail"
declare -A v=()
printf '%s\n' '--- before ---'
x_dump a
x_shift_to_flat_assoc a "" v
printf 'shifted k=%s\n' "${v[k]}"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2)
        {k}(3) => v
    1(4) = tail
    max_index => 5
shifted k=v
--- after ---
a(1) ->
    0(4) = tail
    max_index => 5
```

变化：第一个元素被扁平化写入 `v` 并移除；`tail` 移动了。

### x_flat_to_tree

```text
x_flat_to_tree TREE TARGET_PATH FLAT_ARRAY [OUT_ARRAY]
```

- **参数：** 树名称；目标路径；索引或关联扁平数组的名称；可选的输出数组。
- **读取：** 扁平数组。
- **写入：** 删除目标（除非目标路径包含以 `)$X` 结尾的插入标记），然后写入扁平子节点。清空后的 `OUT_ARRAY` 会接收目标前缀的 `node_id physical_key` 对。空的扁平数据会创建空对象或空数组。
- **返回：** `X_RET_ENUM_OK` 或传播的删除/插入常量。
- **副作用：** 替换目标；关联输入变成对象键，索引输入变成数组索引。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{list}$X" "$X_VALUE_NULL_OBJ"
x_insert a "{list}$X{old}$X" "1"
declare -a f=("x" "y")
printf '%s\n' '--- before ---'
x_dump a
x_flat_to_tree a "{list}$X" f
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    {list}(2)
        {old}(3) => 1
    max_index => 4
--- after ---
a(1) ->
    {list}(4)
        0(5) = x
        1(6) = y
    max_index => 7
```

变化：`{list}` 下的旧对象已被扁平值组成的数组替换。

### x_push_flat

```text
x_push_flat TREE ARRAY_PATH FLAT_ARRAY [OUT_ARRAY]
```

- **参数：** 树名称；数组父路径；扁平数组名称；可选的输出数组。
- **读取/写入：** 将扁平数组作为一个新的数组元素追加（末尾）。
- **写入：** 树；清空 `OUT_ARRAY` 并追加新元素的 `node_id physical_key` 对。
- **返回：** 传播的路径解析/插入常量。
- **副作用：** 更新树。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
declare -a f=("a" "b")
printf '%s\n' '--- before ---'
x_dump a
x_push_flat a "" f
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    []\u001c
    max_index => 2
--- after ---
a(1) ->
    0(2)
        0(3) = a
        1(4) = b
    max_index => 5
```

变化：扁平数组变成了一个新的数组元素。

### x_unshift_flat

```text
x_unshift_flat TREE ARRAY_PATH FLAT_ARRAY [OUT_ARRAY]
```

- **参数：** 树名称；数组父路径；扁平数组名称；可选的输出数组。
- **读取/写入：** 将扁平数组作为一个新的第一个数组元素插入。
- **写入：** 树；清空 `OUT_ARRAY` 并追加新元素的 `node_id physical_key` 对。
- **返回：** 传播的路径解析/插入常量。
- **副作用：** 更新树；已有数组索引移动。

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "tail"
declare -a f=("a" "b")
printf '%s\n' '--- before ---'
x_dump a
x_unshift_flat a "" f
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    0(2) = tail
    max_index => 3
--- after ---
a(1) ->
    0(3)
        0(4) = a
        1(5) = b
    1(2) = tail
    max_index => 6
```

变化：扁平数组成为新的第一个元素，`tail` 移动了。

## 转储、重建、JSON

### x_dump

```text
x_dump TREE [PREFIX] [INDENT_WIDTH] [MASK]
```

- **参数：** 树名称；可选的路径；缩进宽度（默认 4）；打印掩码（默认 `2#111`）。掩码位：1 表示 ID，2 表示值，4 表示数组索引，8 表示对对象键排序。
- **读取：** 所选节点及其后代。
- **写入：** 向 stdout 输出转储文本；不设置 `REPLY`。
- **返回：** `X_RET_ENUM_OK`；路径错误。
- **副作用：** 打印。控制字符会被转义，除非设置位 8，否则对象顺序为插入顺序；数组顺序会保留。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{b}$X" "2" "{a}$X" "1"
x_dump a '' 4 15
```

输出：

```text
a(1) ->
    {a}(3) => 1
    {b}(2) => 2
    max_index => 4
```

掩码 15 还对对象键进行了排序；原始插入顺序是先 `{b}` 后 `{a}`。

### x_rebuild_from_dump

```text
x_rebuild_from_dump OUT_ASSOC DUMP_STRING
```

- **参数：** 输出关联数组名称；转储文本。
- **读取：** 转储。
- **写入：** `OUT_ASSOC`，先清空。转储中的 `max_index` 会被忽略，ID/`max_index` 会重新生成。支持转义/多行的键和值、空容器以及数组。
- **返回：** `X_RET_ENUM_OK`；空/无效转储返回 `X_RET_ENUM_TREE_IS_INVALID`；传播的插入常量。
- **副作用：** 替换输出树。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{a}$X" "1" "{b}$X" "2"
x_delete a "{a}$X"
dump=$(x_dump a)
declare -A r=()
printf '%s\n' '--- source ---'
x_dump a
x_rebuild_from_dump r "$dump"
printf '%s\n' '--- rebuilt ---'
x_dump r
```

输出：

```text
--- source ---
a(1) ->
    {b}(3) => 2
    max_index => 4
--- rebuilt ---
r(1) ->
    {b}(2) => 2
    max_index => 3
```

变化：重建后的树使用紧凑 ID 和紧凑的 `max_index`。

### x_id_rebuild

```text
x_id_rebuild OLD_TREE NEW_TREE
```

- **参数：** 源树名称；不同的输出关联数组名称。
- **读取：** `OLD_TREE`。
- **写入：** `NEW_TREE`，先清空；ID 在 `X_ROOT_ID` 之后按 `x_walk` 顺序紧凑地重新分配，并相应设置 `max_index`。
- **返回：** `X_RET_ENUM_OK`。
- **副作用：** 不是原地操作。为两个参数传入同一个变量会清空输入。名称不同时，旧树保持不变。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{a}$X" "1" "{b}$X" "2"
x_delete a "{a}$X"
declare -A ids=()
printf '%s\n' '--- source ---'
x_dump a
x_id_rebuild a ids
printf '%s\n' '--- rebuilt ---'
x_dump ids
```

输出：

```text
--- source ---
a(1) ->
    {b}(3) => 2
    max_index => 4
--- rebuilt ---
ids(1) ->
    {b}(2) => 2
    max_index => 3
```

变化：新树中的 ID 和 `max_index` 是紧凑的；源树仍然稀疏。

### x_to_json

```text
x_to_json TREE [PATH]
```

- **参数：** 树名称；可选路径。
- **读取：** 所选子树。
- **写入：** `REPLY` = JSON 文本，先清空。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED`；`X_RET_ENUM_KEY_PARAMETER_LENGTH_EXCEEDS_LIMIT`；`X_RET_ENUM_TREE_NOT_HAVE_ROOT`；路径错误。
- **副作用：** 无。不以 `$X` 结尾的字符串是 JSON 字符串，以 `$X` 结尾的值是原始数字，标记常量映射为布尔值、null 和空容器。即使树为空，`gobolt` 也必须在 `PATH` 中。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" \
    "{name}$X" "Lattice" \
    "{count}$X" "42" \
    "{ratio}$X" "3.5$X" \
    "{enabled}$X" "$X_VALUE_TRUE" \
    "{missing}$X" "$X_VALUE_NULL" \
    "{items}$X" "$X_VALUE_NULL_ARR" \
    "{items}$X[0]$X" "one"
x_to_json a
printf '%s\n' "$REPLY"
```

输出：

```text
{
    "count": "42",
    "enabled": true,
    "items": [
        "one"
    ],
    "missing": null,
    "name": "Lattice",
    "ratio": 3.5
}
```

### x_from_json

```text
x_from_json OUT_ASSOC JSON_STRING [BJSON_PATH ...]
```

- **参数：** 输出关联数组名称；JSON 文本；可选的 gobolt bjson 路径组件。
- **读取：** 通过 `gobolt` 读取 JSON。
- **写入：** `OUT_ASSOC`，先清空，根为对象或数组。数字叶子保留末尾 `$X`；布尔值/null 使用标记。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED`；所选 JSON 值不是对象或数组时返回 `X_RET_ENUM_KEY_BJSON_TYPE_INVALID`；或返回第一条 `x_insert` 失败码，并在该失败处停止。
- **副作用：** 替换输出树。

```bash
declare -A r=()
x_from_json r '{"a":1,"b":[true,null],"s":"x"}'
x_dump r
```

输出：

```text
r(1) ->
    {s}(2) => x
    {b}(3)
        0(4) = true\u001c
        1(5) = null\u001c
    {a}(6) => 1\u001c
    max_index => 7
```

### x_get_arg_limits

```text
x_get_arg_limits OUT_ASSOC [ARG_COUNT]
```

- **参数：** 输出关联数组名称；可选的参数数量（默认 0）。
- **读取：** 系统参数限制信息（`ARG_MAX`、环境大小，或 Windows/MSYS 回退方案）。
- **写入：** `OUT_ASSOC`，先清空，写入以字节为单位的 `MAX_ARG_STRLEN` 和 `AVAILABLE`。
- **返回：** `X_RET_ENUM_OK` 或捕获环境时的错误。
- **副作用：** 无。值取决于平台/参数数量。

```bash
declare -A lim=()
x_get_arg_limits lim 10
printf 'MAX_ARG_STRLEN=%s AVAILABLE=%s\n' "${lim[MAX_ARG_STRLEN]}" "${lim[AVAILABLE]}"
```

输出：

```text
MAX_ARG_STRLEN=31744 AVAILABLE=31724
```

这些值因平台和 shell 而异；此终端记录来自一个 MSYS2 检出。

### x_search

```text
x_search ...
```

- **参数：** 任意（被忽略）。
- **读取/写入：** 无。
- **返回：** `X_RET_ENUM_OK`。
- **副作用：** 无。它是一个占位空操作；请使用 `x_walk` 实现搜索。

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{a}$X" "1"
printf '%s\n' '--- before ---'
x_dump a
x_search a "{a}$X"
printf '%s\n' '--- after ---'
x_dump a
```

输出：

```text
--- before ---
a(1) ->
    {a}(2) => 1
    max_index => 3
--- after ---
a(1) ->
    {a}(2) => 1
    max_index => 3
```

树保持不变，因为 `x_search` 是空操作。

## 重要说明

```text
Paths use $X between tokens and normally end with $X.
An empty path means the root for APIs that allow it; empty key token {} is invalid.
Fast insert APIs require trusted paths and shapes.
x_id_rebuild is not in-place; use a separate output tree.
JSON requires gobolt and reports X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED when missing.
x_search is a no-op placeholder.
Raw CR and NUL are not supported in Windows/Git-Bash tree data.
```

有关详细行为，参见[节点模型与路径](nodes.md)、[读取与写入](write.md)、[删除](delete.md)、[遍历与转储](walk.md)和[JSON 与扁平化转换](json.md)。

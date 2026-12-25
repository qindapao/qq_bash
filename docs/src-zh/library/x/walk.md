# 遍历、转储与重建

下面的示例使用此设置（与 README 中相同的测试树），并将种类常量映射为可读名称。它不产生输出。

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

## 回调遍历

```text
x_walk TREE [PREFIX] [CALLBACK]
```

- **参数：** 树名称；可选的起始路径（空表示根节点）；可选的回调函数名称（默认 `x_cb_print`）。
- **读取：** 起始节点的每个后代，但不包括起始节点本身。
- **写入：** 通过回调函数写入；没有输出变量。
- **返回：** 遍历完成时返回 `X_RET_ENUM_OK`；回调停止遍历时返回回调的非 `X_RET_ENUM_OK` 返回常量；前缀无效时返回路径错误（`X_RET_ENUM_KEY_IS_NOTFOUND`、`X_RET_ENUM_KEY_IS_INVALID`、`X_RET_ENUM_KEY_OUT_OF_INDEX`、`X_RET_ENUM_KEY_IS_NULL`）。
- **副作用：** 调用回调函数。请将回调状态保存在全局变量中或返回停止码；回调每次看到一个节点。

回调函数会收到八个位置参数：

| 参数 | 含义 |
|---|---|
| `$1` | 节点种类（`X_NODE_KIND_*`） |
| `$2` | 索引标记：对象子节点使用 `{key}`，数组子节点使用 `[i]` |
| `$3` | 逻辑索引完整路径，例如 `{items}$X[0]$X` |
| `$4` | 叶子值；空容器使用空容器标记；非空容器使用空字符串 |
| `$5` | 物理标记：`{key}` 或 `<id>` |
| `$6` | 物理完整路径，例如 `{items}$X<4>$X` |
| `$7` | 节点 ID |
| `$8` | 父节点 ID |

约定如下：

1. 起始节点本身不会被调用；只会调用它的后代。
2. 父节点的回调总是在其任何后代的回调之前运行。
3. 每个节点恰好被调用一次。
4. 如果回调返回 `X_RET_ENUM_OK` 以外的常量，遍历会停止，`x_walk` 返回该值。

兄弟节点及兄弟子树的顺序有意不属于约定的一部分。不要依赖它来完成有序工作；需要子节点顺序时，请对单层使用 `x_iter`。当前实现会先报告所有直接子节点再向下遍历，并使用栈处理子树。

```bash
fixture
show () {
    printf 'kind=%s index=%s phy=%s value=%s id=%s parent=%s\n' \
        "$(kind_name "$1")" "${3//$X/|}" "${6//$X/|}" "$4" "$7" "$8"
}
x_walk t "" show
```

使用[README 示例](README.md#a-tree-in-one-example)中的树：

输出：

```text
kind=leaf index={name}| phy={name}| value=Lattice id=2 parent=1
kind=array index={items}| phy={items}| value= id=3 parent=1
kind=object index={meta}| phy={meta}| value= id=6 parent=1
kind=leaf index={meta}|{owner}| phy={meta}|{owner}| value=Ada id=7 parent=6
kind=leaf index={items}|[0]| phy={items}|<4>| value=one id=4 parent=3
kind=leaf index={items}|[1]| phy={items}|<5>| value=two id=5 parent=3
```

数组的子节点在 `$2`/`$3` 中以逻辑 `[0]` 报告，在 `$5`/`$6` 中以物理 `<4>` 报告。直接兄弟节点会在它们的后代之前报告；不要推断此顺序在将来的版本中会保持不变。

`x_cb_print` 是默认回调函数。它打印一行，其中包含全部八个参数，并返回 `X_RET_ENUM_OK`。下面的空树没有后代，因此它演示了该调用而不会打印原始种类值：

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

提前停止使用回调的返回常量：

```bash
fixture
n=0
stop () {
    n=$((n+1))
    printf 'visit %s node=%s\n' "$n" "$7"
    ((n == 2)) && return "$X_RET_ENUM_KEY_IS_INVALID"
    return 0
}
if x_walk t "" stop; then
    printf 'walk finished\n'
else
    printf 'walk stopped early\n'
fi
printf 'visits=%s\n' "$n"
```

输出：

```text
visit 1 node=2
visit 2 node=3
walk stopped early
visits=2
```

### 仅字典遍历

```text
x_walk_dict_tree TREE [PREFIX] [CALLBACK]
```

`x_walk_dict_tree` 是用于纯对象键树的更快遍历器。它跳过节点类型和索引路径解析，并使用相同的八参数回调函数，将对象键同时用作索引和物理标记/路径。它假定不存在数组节点。如果对象包含数组子节点，它会以 `X_RET_ENUM_KEY_IS_INVALID` 停止（并向 stderr 报告无效节点数据）；不会向下进入数组节点。它完成时返回 `X_RET_ENUM_OK`，停止时返回回调的非 `X_RET_ENUM_OK` 常量，前缀无效时返回路径错误，遇到数组/未知节点时返回 `X_RET_ENUM_KEY_IS_INVALID`。对于可能包含数组的树或任意子树，请使用 `x_walk`。

```bash
declare -A d=()
x_init d "$X_TYPE_OBJ"
x_inserts d "" "{a}$X" "1" "{b}$X" "$X_VALUE_NULL_OBJ" "{b}$X{c}$X" "2"
show () {
    printf 'kind=%s index=%s phy=%s value=%s id=%s parent=%s\n' \
        "$(kind_name "$1")" "${3//$X/|}" "${6//$X/|}" "$4" "$7" "$8"
}
x_walk_dict_tree d "" show
```

输出：

```text
kind=leaf index={a}| phy={a}| value=1 id=2 parent=1
kind=object index={b}| phy={b}| value= id=3 parent=1
kind=leaf index={b}|{c}| phy={b}|{c}| value=2 id=4 parent=3
```

## 迭代

```text
x_iter OUT_ARRAY TREE [PREFIX] [BITMAP] [NODE_ID]
```

- **参数：** 索引输出数组名称；树名称；可选的起始前缀（空 = 根节点）；可选的位图；可选的已知节点 ID。
- **读取：** 仅读取所选节点的直接子节点（不读取后代）。
- **写入：** `OUT_ARRAY`，先清空，然后为每个子节点追加启用的字段。不打印任何内容。
- **返回：** `X_RET_ENUM_OK`；传播路径错误（`X_RET_ENUM_KEY_IS_NOTFOUND`、`X_RET_ENUM_KEY_IS_INVALID`、`X_RET_ENUM_KEY_OUT_OF_INDEX`、`X_RET_ENUM_KEY_IS_NULL`）。
- **副作用：** 替换 `OUT_ARRAY`。如果提供了 `NODE_ID`，则不会解析 `PREFIX`，且它必须与该 ID 对应；这是一条受信任的快速路径。

字段按以下固定顺序追加，每个启用的字段是一个数组元素。因此记录长度取决于位图：

| 位 | 值 | 字段 |
|---|---|---|
| 0 | 1 | 节点种类（`X_NODE_KIND_*`） |
| 1 | 2 | 索引标记：数组为整数，对象为 `{key}` |
| 2 | 4 | 值：原始叶子、空容器标记，或非空容器的空字符串 |
| 3 | 8 | 物理标记：`{key}` 或 `<id>` |
| 4 | 16 | 节点 ID |

默认位图是 `2#01001`（25）：节点种类和物理标记。位图 `31` 选择全部五个字段。由于每个字段是独立的数组元素，值中的空格和换行不会被重新拆分。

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

对于数组父节点，字段 2 是 `0`、`1` 等；字段 3 是物理 `<id>` 标记。`x_iter` 只处理所选层。使用 `x_walk` 遍历后代，或使用物理前缀或节点 ID 递归调用 `x_iter`。

## 转储与重建

```text
x_dump TREE [PREFIX] [INDENT_WIDTH] [MASK] [FIRST_KEYS_ARRAY_NAME]
```

- **参数：** 树名称；可选路径；缩进宽度（默认 `4`）；可选的打印掩码（默认 `0b111`，十进制 7）；可选的对象子节点 token 数组名。优先 key 只作用于起始对象节点，数组节点忽略，不存在的 key 跳过，不向下层传递。
- **读取：** 所选节点及其所有后代。
- **写入：** 向 stdout 输出可读转储。它不设置 `REPLY`。
- **返回：** `X_RET_ENUM_OK`；前缀无效时返回路径错误（`X_RET_ENUM_KEY_IS_NOTFOUND`、`X_RET_ENUM_KEY_IS_INVALID`、`X_RET_ENUM_KEY_OUT_OF_INDEX`、`X_RET_ENUM_KEY_IS_NULL`）。
- **副作用：** 无。遍历是递归的；它是调试/交换工具，不适合在紧循环中处理非常大的树。

掩码位：

| 位 | 值 | 效果 |
|---|---|---|
| 0 | 1 | 在括号中打印节点 ID |
| 1 | 2 | 打印叶子值和空容器标记 |
| 2 | 4 | 打印数组索引；关闭时，数组子节点标记为 `o` |
| 3 | 8 | 对对象键排序；数组顺序永远不会被排序 |

默认会打印 ID、值和数组索引，并保留对象插入顺序。头部是 `NAME(root_id) -> PHYSICAL_PREFIX`（根节点为空）。对象子节点打印 `{key}(id) => value`；数组子节点打印 `index(id) = value`。非空容器没有 `=>`/`=` 值，最后一行是 `next => N`。值中的控制字符（包括分隔符）会被转义（例如 `\u001c`）。多行键/值使用 `|` 续行；转储设计为可往返。可选前缀出现在 `->` 之后。

```bash
fixture
x_dump t '' 4 15
```

输出：

```text
t(1) ->
    {items}(3)
        0(4) = one
        1(5) = two
    {meta}(6)
        {owner}(7) => Ada
    {name}(2) => Lattice
    next => 8
```

掩码 15 增加了对象键排序；请将 `{items}`、`{meta}`、`{name}` 的顺序与 README 中的默认转储进行比较。

```text
x_rebuild_from_dump OUT_ASSOC DUMP_STRING
```

- **参数：** 输出关联数组名称；转储文本。
- **读取：** 由 `x_dump` 生成的转储文本或兼容的转储。
- **写入：** `OUT_ASSOC`，先清空，然后填充重建后的树。
- **返回：** `X_RET_ENUM_OK`；空/无效转储返回 `X_RET_ENUM_TREE_IS_INVALID`；其他插入常量可能会继续传播。
- **副作用：** `next` 和物理 ID 会重新生成；转储中的 `next` 行会被忽略。支持转义的键、多行键/值、空容器以及数组。

```bash
fixture
x_delete t "{name}$X"
dump=$(x_dump t)
declare -A r=()
printf '%s\n' '--- source ---'
x_dump t
x_rebuild_from_dump r "$dump"
printf '%s\n' '--- rebuilt ---'
x_dump r
```

输出：

```text
--- source ---
t(1) ->
    {items}(3)
        0(4) = one
        1(5) = two
    {meta}(6)
        {owner}(7) => Ada
    next => 8
--- rebuilt ---
r(1) ->
    {items}(2)
        0(3) = one
        1(4) = two
    {meta}(5)
        {owner}(6) => Ada
    next => 7
```

变化：源树仍然具有稀疏 ID；重建后的树是紧凑的。

持久化时请使用 JSON 或转储格式；不要用 `declare -p` 保存树并在稍后 source 它。

<a id="equality-and-ids"></a>

## 相等性与 ID

```text
x_equals TREE_A TREE_B
```

`x_equals` 遍历两棵树，比较根种类、每个逻辑索引路径、每个节点的种类以及每个叶子值。数组顺序有意义；对象键顺序没有意义。它忽略物理 ID 和 `next`，因此不需要重建 ID：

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

逻辑相等时返回 `X_RET_ENUM_OK`，否则返回 `X_RET_ENUM_TREE_IS_NOT_SAME`；后者还会在 stderr 上打印诊断信息。

```text
x_id_rebuild OLD_TREE NEW_TREE
```

`x_id_rebuild` 将 `OLD_TREE` 的紧凑副本写入已声明的关联数组 `NEW_TREE`。ID 在 `X_ROOT_ID` 之后按 `x_walk` 访问顺序重新分配，并将 `NEW_TREE[next]` 设置为下一个可用 ID。旧树保持不变。**它不是原地操作：** 请使用两个不同的数组名称。传入相同名称会在遍历输入之前先清空它。新 ID 是内部标识符；请用 `x_equals` 比较数据，而不是比较 ID。

```bash
fixture
declare -A ids=()
printf '%s\n' '--- source ---'
x_dump t
x_id_rebuild t ids
printf '%s\n' '--- rebuilt ---'
x_dump ids
```

输出：

```text
--- source ---
t(1) ->
    {name}(2) => Lattice
    {items}(3)
        0(4) = one
        1(5) = two
    {meta}(6)
        {owner}(7) => Ada
    next => 8
--- rebuilt ---
ids(1) ->
    {name}(2) => Lattice
    {items}(3)
        0(6) = one
        1(7) = two
    {meta}(4)
        {owner}(5) => Ada
    next => 8
```

变化：若干 ID 发生了变化，但逻辑树保持不变；源树未变。有关 ID 如何分配，参见[节点 ID](nodes.md#node-ids)。

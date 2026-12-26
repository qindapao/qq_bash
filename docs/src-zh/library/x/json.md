# JSON 与扁平化转换

JSON 辅助函数位于 `xj.sh`，需要 `PATH` 中的可选可执行文件 `gobolt`。核心树（`x.sh`）和扩展辅助函数（`xe.sh`）不依赖 `gobolt` 或 JSON。请 source 所需的层：

```bash
. ./src/bashlib/x.sh >/dev/null   # core
. ./src/bashlib/xe.sh             # flat layers, graft, push/pop, rebuild
. ./src/bashlib/xj.sh             # x_to_json / x_from_json
```

输出：（无；第一次加载时的能力表已被 `>/dev/null` 抑制）。

扁平化示例使用此设置（与 README 中相同的测试树）。它不产生输出。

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

输出：（无；仅完成设置）。

## JSON 往返转换

```text
x_to_json TREE [PATH]
```

- **参数：** 关联数组名称；可选路径（为空或省略表示整棵树）。
- **读取：** 树（以及可选的所选子树）。
- **写入：** `REPLY` = JSON 文本。先清空 `REPLY`。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED`；`X_RET_ENUM_KEY_PARAMETER_LENGTH_EXCEEDS_LIMIT`（序列化后的键超过单参数限制；否则大树会回退到较慢的写入函数）；当根节点既不是对象类型也不是数组类型时返回 `X_RET_ENUM_TREE_NOT_HAVE_ROOT`；另外还有遍历产生的路径错误。
- **副作用：** 无；树保持不变。JSON 由 `gobolt` 进行美化打印。

值的映射如下：不以 `$X` 结尾的叶子字符串是 JSON 字符串；`X_VALUE_TRUE`/`X_VALUE_FALSE` 是布尔值；`X_VALUE_NULL` 是 `null`；`X_VALUE_NULL_OBJ`/`X_VALUE_NULL_ARR` 是空容器；以 `$X` 结尾的叶子字符串会写成原始 JSON 数字。这就是为什么数字 `42` 和字符串 `42` 会有两个不同的值：

```text
"42$X"   -> 42
"42"     -> "42"
```

```bash
declare -A j=()
x_init j "$X_TYPE_OBJ"
x_inserts j "" \
    "{name}$X" "Lattice" \
    "{count}$X" "42" \
    "{ratio}$X" "3.5$X" \
    "{enabled}$X" "$X_VALUE_TRUE" \
    "{missing}$X" "$X_VALUE_NULL" \
    "{items}$X" "$X_VALUE_NULL_ARR" \
    "{items}$X[0]$X" "one"
x_to_json j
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

`gobolt` 会在空树快捷路径之前检查，因此即使是空树也需要安装 `gobolt`。空的根对象会生成 `{}`，空的根数组会生成 `[]`。

```text
x_from_json OUT_ASSOC JSON_STRING [BJSON_PATH ...]
```

- **参数：** 输出关联数组名称；JSON 文本；可选的 `gobolt` bjson 路径组件，用于选择子树。
- **读取：** 通过 `gobolt` 读取 JSON。
- **写入：** `OUT_ASSOC`，先清空，然后写入解析后的树。数字会变成以 `$X` 结尾的叶子，布尔值/null 会变成对应的标记，字符串/空容器会变成对应的 x 值。
- **返回：** `X_RET_ENUM_OK`；`X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED`；当所选 JSON 值不是对象或数组（例如标量根）时返回 `X_RET_ENUM_KEY_BJSON_TYPE_INVALID`；某个键无法表示或插入时，返回第一条 `x_insert` 失败码。
- **副作用：** 除输出树之外没有其他副作用。它使用 `x_insert` 构建树，并在第一条插入失败时停止并返回该失败码。失败前插入的节点可能仍留在输出树中，因此失败后不要把该树当作完整结果。

JSON 根必须是对象或数组。可选参数是 `gobolt` bjson 路径组件，例如 `0` 选择第一个数组元素，或 `nested` 选择某个对象键。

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
    next => 7
```

```bash
declare -A e=()
x_from_json e '[{"a":1},{"b":2}]' 0
x_dump e
```

输出：

```text
e(1) ->
    {a}(2) => 1\u001c
    next => 3
```

`x_get_arg_limits` 报告 `x_to_json` 使用的命令行预算：

```text
x_get_arg_limits OUT_ASSOC [ARG_COUNT]
```

它会清空 `OUT_ASSOC`，并写入 `MAX_ARG_STRLEN` 和 `AVAILABLE`（字节数）。它返回 `X_RET_ENUM_OK`，或捕获环境时产生的错误。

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

## 扁平化转换

**扁平层**是直接子节点全部为叶子或空容器的节点。扁平化 API 不会递归地扁平化嵌套对象或数组。请求嵌套容器的层会返回 `X_FLAT_IS_NOT_MATCH`；请遍历树，或单独扁平化子树。

| 常量 | 含义 |
|---|---|
| `X_FLAT_IS_MATCH` | 节点是扁平的，并匹配所请求的形状 |
| `X_FLAT_IS_NOT_MATCH` | 形状错误，或某个子节点不是扁平的 |
| `X_FLAT_ARRAY_NULL` | 保留；当前实现不会产生 |
| `X_FLAT_ASSOC_NULL` | 保留；当前实现不会产生 |

对于 null 叶子目标，`x_layer_get_flat` 返回 `X_FLAT_IS_MATCH`，输出为空。对于普通叶子，它返回 `X_FLAT_IS_NOT_MATCH`；空容器和非空容器会根据所请求的形状处理。输出变量必须已声明为匹配的数组类型。

JSON 数组没有空洞；`gobolt` 把 JSON `null` 输出为树中的 NULL 叶子，`x_to_json` 又把树中的 NULL 叶子写回 JSON `null`。`x_from_json` 会保留这些 NULL 叶子；`x_to_flat_array` 把数组中的 NULL 叶子转成 unset 空洞，`x_flat_to_tree` 再把 unset 空洞补回 NULL 叶子。因此数组中的 JSON `null` 可以按“树 NULL ↔ 扁平空洞”往返。注意 Bash 索引数组不能表示尾部空洞：树数组末尾的 NULL 叶子扁平化后不会留下下标，重新转回树时也不会恢复。

```text
x_layer_get_flat arr|obj TREE PATH OUT_VAR [NODE_ID]
```

- **参数：** 预期形状（`arr` 或 `obj`）；树名称；路径；输出变量名（`arr` 使用索引数组，`obj` 使用关联数组）；可选的已知节点 ID。
- **读取：** 目标层。
- **写入：** `OUT_VAR`，先清空。对于 `arr`，按逻辑下标写入值；NULL 叶子表示数组空洞，对应下标保持 unset。对于 `obj`，键是对象键字符串，值是叶子值；值标记会保留。空容器以标记形式出现。
- **返回：** `X_FLAT_IS_MATCH`；`X_FLAT_IS_NOT_MATCH`；保留的 `X_FLAT_ARRAY_NULL`/`X_FLAT_ASSOC_NULL`；路径错误（`X_RET_ENUM_KEY_IS_NOTFOUND`、`X_RET_ENUM_KEY_IS_INVALID`、`X_RET_ENUM_KEY_OUT_OF_INDEX`、`X_RET_ENUM_KEY_IS_NULL`）；或缺少输出名称时返回 `X_RET_ENUM_KEY_IS_INVALID`。
- **副作用：** 清空 `OUT_VAR`。

```bash
fixture
declare -A flat=()
if x_to_flat_assoc t "{meta}$X" flat; then
    printf 'count=%s owner=%s\n' "${#flat[@]}" "${flat[owner]}"
else
    printf 'not a flat object\n'
fi
```

输出：

```text
count=1 owner=Ada
```

```bash
fixture
declare -a vals=()
if x_to_flat_array t "{items}$X" vals; then
    printf 'values=%s\n' "${vals[*]}"
else
    printf 'not a flat array\n'
fi
```

输出：

```text
values=one two
```

使用同一棵树，扁平化非扁平的根会失败（原因会报告到 stderr）：

```bash
fixture
declare -A nf=()
if x_to_flat_assoc t "" nf 2>/dev/null; then
    printf 'flat\n'
else
    printf 'not flat\n'
fi
```

输出：

```text
not flat
```

便捷封装函数的签名如下：

```text
x_to_flat_array TREE PATH OUT_ARRAY     [NODE_ID]
x_to_flat_assoc TREE PATH OUT_ASSOC     [NODE_ID]
```

两个封装函数都调用 `x_layer_get_flat`。

pop/shift 扁平化封装函数会将最后一个/第一个数组元素作为扁平层读取，然后删除它。它们只在扁平化读取成功后执行操作：

```text
x_pop_to_flat_array   TREE PARENT_PATH OUT_ARRAY
x_pop_to_flat_assoc   TREE PARENT_PATH OUT_ASSOC
x_shift_to_flat_array TREE PARENT_PATH OUT_ARRAY
x_shift_to_flat_assoc TREE PARENT_PATH OUT_ASSOC
```

它们返回扁平化/路径/删除常量。例如：

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" \
    "[0]$X" "keep" \
    "[1]$X" "$X_VALUE_NULL_ARR" \
    "[1]$X[0]$X" "x" \
    "[1]$X[1]$X" "y"
declare -a out=()
printf '%s\n' '--- before ---'
x_dump a
x_pop_to_flat_array a "" out
printf 'popped=%s\n' "${out[*]}"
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
    next => 6
popped=x y
--- after ---
a(1) ->
    0(2) = keep
    next => 6
```

变化：最后一个元素已被扁平化写入 `out` 并移除。

`x_flat_to_tree` 将扁平层写为子树。它会先删除目标，然后插入扁平的子节点，因此已有目标会被替换。空的扁平数据会创建空容器。关联扁平数组会变成对象键；索引扁平数组会变成数组索引，未赋值的索引在树中补成 NULL 叶子。

```text
x_flat_to_tree TREE TARGET_PATH FLAT_ARRAY [OUT_ARRAY]
```

- **参数：** 树名称；目标路径；索引或关联数组的名称；可选的输出数组。
- **读取：** `FLAT_ARRAY` 和 `TREE`。
- **写入：** 替换目标子树。如果提供了 `OUT_ARRAY`，则清空它并接收目标前缀的 `node_id physical_key` 对。
- **返回：** `X_RET_ENUM_OK` 或传播的 `x_delete`/`x_qinserts` 常量（包括无效路径的 `X_RET_ENUM_KEY_IS_INVALID`）。
- **副作用：** 替换目标。目标路径包含以 `)$X` 结尾的数组插入标记时属于钩子形式：在这种情况下，实现会跳过预先删除，因此该标记的插入语义会生效。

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
    next => 4
--- after ---
a(1) ->
    {list}(4)
        0(5) = x
        1(6) = y
    next => 7
```

变化：`{list}` 下的旧对象已被扁平值组成的数组替换。

`x_push_flat` 和 `x_unshift_flat` 将扁平层添加为数组节点新的最后一个/第一个元素：

```text
x_push_flat    TREE ARRAY_PATH FLAT_ARRAY [OUT_ARRAY]
x_unshift_flat TREE ARRAY_PATH FLAT_ARRAY [OUT_ARRAY]
```

扁平数组会成为一个新的数组元素的值；它不会拼接到父数组的元素中。空的关联扁平数据会创建空对象元素，空的索引数据会创建空数组元素。如果提供了 `OUT_ARRAY`，则清空它并接收新元素的 `node_id physical_key` 对。路径/插入常量会继续传播。

```bash
declare -A c=()
x_init c "$X_TYPE_ARR"
declare -a flatarr=(a b)
printf '%s\n' '--- before ---'
x_dump c
x_push_flat c "" flatarr
printf '%s\n' '--- after ---'
x_dump c
```

输出：

```text
--- before ---
c(1) ->
    []\u001c
    next => 2
--- after ---
c(1) ->
    0(2)
        0(3) = a
        1(4) = b
    next => 5
```

变化：扁平数组变成了一个新的数组元素。

## 搜索

`x_search` 是空的占位函数。它目前什么都不做，并返回 `X_RET_ENUM_OK`；不要依赖它。请使用自己的 `x_walk` 回调函数实现搜索，或使用 `x_iter`/`x_get_leaf` 进行直接查找。

## 重要规则

```text
The tree is associative data, not a hidden runtime.
Fast insert APIs require trusted paths and shapes.
JSON conversion requires gobolt in PATH and reports X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED when it is missing.
Flat-layer conversion is single-layer only; nested containers are not flattened.
Do not rely on x_search; it is currently a no-op placeholder.
Do not rely on raw CR/NUL in Microsoft/Git Bash tree data.
```

有关完整的节点状态机和性能权衡，请阅读 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-x-tree)。

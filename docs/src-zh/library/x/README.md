# `x` 树

`x` 是一棵存储在普通 Bash 关联数组中的嵌套、类 JSON 树。它包含对象节点、数组节点和叶子值：字符串、以字符串形式存储的数字、`true`、`false` 以及 `null`。这棵树没有隐藏的运行时或对象存储；这个关联数组本身就是树。

核心代码位于 `x.sh`。扩展辅助函数（子树、扁平层、数组操作、相等性、ID 重建）位于 `xe.sh`，JSON 转换位于 `xj.sh`。

## 加载

```bash
. ./src/bashlib/x.sh >/dev/null   # core: create, read, write, delete, dump
. ./src/bashlib/xe.sh             # optional: flat layers, graft, push/pop, rebuild
. ./src/bashlib/xj.sh             # optional: JSON through gobolt
```

输出：（无；第一次加载时的能力表已被 `>/dev/null` 抑制）。

在 shell 中 source 一次 `x.sh`。它使用 `X`（控制字符 `$'\034'`）作为全局路径分隔符；如果调用方已经定义了 `X`，它会拒绝加载。创建树之后不要更改 `X`。

`x.sh` 不含 JSON 功能；仅在需要 JSON 时才 source `xj.sh`。`xe.sh` 和 `xj.sh` 会自行 source `x.sh`，但已有的树和常量在当前 shell 中共享。加载时会打印来自 `grammar.sh` 的 `BASH_GRAMMAR` 能力表。下面的示例使用 `>/dev/null` 来保持终端记录整洁。

<a id="a-tree-in-one-example"></a>

## 一棵树示例

这个示例构建一个对象，其中包含嵌套的数组和对象，读取一个叶子，列出根节点的子节点，并删除一个嵌套数组元素。

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
x_inserts t "" \
    "{name}$X" "Lattice" \
    "{items}$X" "$X_VALUE_NULL_ARR" \
    "{items}$X[0]$X" "one" \
    "{items}$X[1]$X" "two" \
    "{meta}$X" "$X_VALUE_NULL_OBJ" \
    "{meta}$X{owner}$X" "Ada"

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

x_get_leaf t "{items}$X[1]$X"
printf 'leaf=%s\n' "$REPLY"

declare -a children=()
x_iter children t "" 31
for ((i = 0; i < ${#children[@]}; i += 5)); do
    printf '%s | %s | %s | %s | %s\n' \
        "$(kind_name "${children[i]}")" "${children[i+1]}" "${children[i+2]}" \
        "${children[i+3]}" "${children[i+4]}"
done

printf '%s\n' '--- before ---'
x_dump t
x_delete t "{items}$X[1]$X"
printf '%s\n' '--- after deleting {items}[1] ---'
x_dump t
```

输出：

```text
leaf=two
leaf | {name} | Lattice | {name} | 2
array | {items} |  | {items} | 3
object | {meta} |  | {meta} | 6
--- before ---
t(1) ->
    {name}(2) => Lattice
    {items}(3)
        0(4) = one
        1(5) = two
    {meta}(6)
        {owner}(7) => Ada
    max_index => 8
--- after deleting {items}[1] ---
t(1) ->
    {name}(2) => Lattice
    {items}(3)
        0(4) = one
    {meta}(6)
        {owner}(7) => Ada
    max_index => 8
```

`x_iter` 的每一行依次为：节点种类（从其 `X_NODE_KIND_*` 常量映射为可读名称）、索引标记、值、物理标记和节点 ID。`x_dump` 会在括号中打印节点 ID。转储值中的控制分隔符会转义为 `\u001c`；存储的标记仍然是 `$X_VALUE_TRUE`、`$X_VALUE_NULL` 等的值。

删除 `{items}[1]` 会移除该节点及其子树。剩余的数组元素保留其物理 ID，数组节点仍然保留。根节点的 `max_index` 不会减小；ID 不会被复用。参见[删除](delete.md)。

## 叶子可以包含什么

叶子通常是原始字符串。对于 JSON 类型，请使用标记常量：

| Bash 值 | 含义 |
|---|---|
| `"$X_VALUE_NULL"` | JSON `null` |
| `"$X_VALUE_TRUE"` / `"$X_VALUE_FALSE"` | JSON 布尔值 |
| `"$X_VALUE_NULL_OBJ"` | 空对象 `{}` |
| `"$X_VALUE_NULL_ARR"` | 空数组 `[]` |
| `"42$X"` | JSON 数字 `42`（以 `$X` 结尾的字符串是有类型的） |
| `"42"` | JSON 字符串 `"42"` |

普通字符串 `"{}"` 不是空对象；空对象是标记 `"$X_VALUE_NULL_OBJ"`（即 `"{}"` 后跟分隔符）。同样，对于有类型的值，请使用以 `"$X"` 结尾的标记；不要手工构造包含该控制字符的标记。标记常量定义在 `x.sh` 中。

## 节点模型

路径在对象键 `{key}` 与数组索引 `[i]` 之间交替；内部物理标记使用 `<id>`。传给树 API 的路径以 `$X` 结尾。`x_equals` 比较逻辑数据，而物理 ID 仍属于内部细节。有关标记和 ID 模型，参见[节点模型与路径](nodes.md)。

## 文档页面

- [节点模型与路径](nodes.md)
- [读取与写入](write.md)
- [删除](delete.md)
- [遍历、转储与重建](walk.md)
- [JSON 与扁平化转换](json.md)
- [API 参考](api.md)

实现说明与规则见 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-x-tree)。

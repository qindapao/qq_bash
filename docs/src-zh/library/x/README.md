# `x` 树

`x` 是一棵存储在 Bash 关联数组中的嵌套类 JSON 树。可以把它看作一个字典，其中的值也可以是字典或数组。它支持对象、数组、字符串、以字符串形式存储的数字，以及 `true`、`false` 和 `null`。叶子是位于路径末端的值节点（字符串、数字、布尔值或 null）。类调试视图和 JSON 辅助函数会使用它。

加载方式：

```bash
. ./src/bashlib/x.sh
```

树就是一个普通的关联数组。用 `declare -p` 或 `x_dump` 查看它；不存在独立的运行时或隐藏的对象存储。

## 一棵树示例

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
x_insert t "{name}$X" "Lattice"
x_insert t "{items}$X" "$X_VALUE_NULL_ARR"
x_insert t "{items}$X[0]$X" "one"
x_insert t "{items}$X[1]$X" "two"
x_get_leaf t "{items}$X[1]$X"
printf '%s\n' "$REPLY"
```

## 节点模型

节点具有内部 ID，但通常使用路径标记：

```text
{key}     object key
[index]   array element
<id>      internal node token
```

确切的 ID 属于内部细节；尽量使用路径辅助函数。有些页面把这些称为“物理 ID”，指的就是同一个内部 ID。

## 文档页面

- [节点模型与路径](nodes.md)
- [读取与写入](write.md)
- [删除](delete.md)
- [遍历、转储与重建](walk.md)
- [JSON 与扁平化转换](json.md)

实现说明与规则见 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-x-tree)。

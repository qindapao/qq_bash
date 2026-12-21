# JSON 与扁平化转换

## JSON 往返转换

JSON 辅助函数位于 `xj.sh` 中，需要可选的 `gobolt` 命令：

```bash
. ./src/bashlib/x.sh
. ./src/bashlib/xj.sh

x_to_json t
printf '%s\n' "$REPLY"

declare -A t2=()
x_from_json t2 '{"a":1,"items":[true,null]}'
```

`x_to_json` 接受一个可选的物理路径。`x_from_json` 接受用于提取子树的可选路径参数。JSON 层将 `null`、`true`、`false`、数字、字符串、对象和数组映射到 `x` 树。

## 扁平化转换

`x_to_flat_array`、`x_to_flat_assoc` 和 `x_layer_get_flat` 将一个完全扁平的树层以普通 Bash 数据的形式提供：每个子节点都必须是叶子或空容器。嵌套容器会返回 `X_FLAT_IS_NOT_MATCH`；请分别对它们做扁平化，或改为遍历树。

`x_graft` 将子树附加到某个前缀处。`x_pop_tree` 和 `x_shift_tree` 将一棵子树移出。`x_flat_to_tree` 是替换操作：它在写入扁平数据前删除目标子树。这些是构建器 API，有意与简单的 `x_get_leaf` 路径分开。

## 重要规则

```text
The tree is associative data, not a hidden runtime.
Fast insert APIs require trusted paths and shapes.
Do not rely on raw CR/NUL in Microsoft/Git Bash tree data.
```

完整的节点状态机和性能取舍见 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-x-tree)。

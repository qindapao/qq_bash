# 删除

`x_delete` 删除一个节点及其下方的所有节点。

```bash
x_delete t "{a}$X{b}$X"
x_delete t "{items}$X[1]$X"
x_delete t ""                 # reset the whole tree, preserving the root kind
```

## 删除的内容

`x_delete` 删除目标节点及其所有后代节点。它会重写父节点的子节点列表，并移除所有子节点查找项。如果没有子节点剩下，父节点会保留为空对象或数组，而不会被删除。

## 缺失与越界的路径

以下情况都是幂等的，且不得修改树：

```text
ordinary missing key
positive array index beyond the array
negative array index whose magnitude exceeds the array length
```

只有格式错误的键语法或无效的标记语法才会导致失败。路径缺失不是错误；这让清理代码更简单。

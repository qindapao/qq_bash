# 读取与写入

## 读取叶子

```bash
x_get_leaf t "{a}$X{b}$X"
printf '%s\n' "$REPLY"
```

值是原始叶子字符串。null 叶子使用哨兵值；查找失败会返回非零状态。需要的是节点种类而不是值时，请使用 `x_get_node_type`。它通过退出状态返回种类；将 `path` 作为第三个参数传入即可按路径查找：

```bash
x_get_node_type t "$node_id"       # node ID, the default
x_get_node_type t "{a}$X" path     # path
kind=$?
```

## 插入

```bash
x_insert t "{a}$X{b}$X" "value"
```

`x_insert` 是主要的安全插入函数：它检查路径、解析数组索引、在允许时升级容器，并更新父节点的子节点列表。

当调用方已经知道树和路径形态时，可以使用快速路径：

```text
x_insert_dict         trusted object paths
x_insert_token_dict   parent known, minimal validation
x_qinserts            shared prefix, many leaves
```

这些 API 执行的校验更少。传给它们的路径和值必须是你已经确认有效的。请阅读 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#choosing-an-insert-api) 中的规则。

## 数组

逻辑数组路径使用 `[index]` 标记：

```bash
x_insert t "{items}$X" "$X_VALUE_NULL_ARR"
x_insert t "{items}$X[0]$X" "a"
x_insert t "{items}$X[1]$X" "b"
```

`x_push_leaf_fast` 在已知数组节点时追加叶子。`x_layer_get_flat` 将一个完全扁平的层导出为普通 Bash 索引数组或关联数组。

## 删除

`x_delete t "{a}$X"` 删除该节点及其整棵子树。删除不存在的路径或越界索引是幂等的空操作，并返回成功。删除最后一个子节点后留下的是空容器，而不是被移除的父节点。见[删除](delete.md)。

## 多次插入

`x_inserts` 接收树、输出数组名（不需要输出时传入 `""`），然后接收若干 `key value` 对，并按顺序应用：

```bash
x_inserts t "" "{a}$X" 1 "{b}$X" 2
```

`x_qinserts` 使用公共前缀，并写入两种输出形式之一：

```text
leaves:<array>   one node-id / physical-key tuple per leaf
common:<array>   the common-prefix node only
```

当需要避免反复解析同一前缀时，可以使用这个批处理辅助函数。正常使用不需要它。

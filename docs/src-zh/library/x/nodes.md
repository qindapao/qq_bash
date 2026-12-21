# 节点模型与路径

## 标记

路径是由全局分隔符 `$X` 分隔的一串标记。该哨兵是一个控制字符，因此面向用户的示例使用 `$X`，而不是字面的控制字符。

```text
{name}           object key "name"
[0]              first array element
[-1]             last array element, normalized when resolved
<12>             physical node token
```

将路径传给基于路径的 API 时，路径必须以分隔符结尾：

```bash
x_insert t "{a}$X{b}$X" value
x_delete t "{a}$X{q}$X{b}$X"
```

`x_key_is_valid` 检查分隔符的位置；`x_insert` 还会检查标记语法。分隔符不是用户可见的键字符，并且在 MSYS2/Bash 上，键或值中不支持原始 CR/NUL。

## 节点种类

`x_get_node_type` 通过退出状态返回以下种类之一：

```text
object
object-empty
array
array-empty
leaf
leaf-null
```

在 JSON 模型中，空容器是叶子值：空对象为 `{}`，空数组为 `[]`。向空容器插入子节点会将其升级为普通对象或数组。

## 节点 ID

内部 ID 从 `max_index` 分配，不会自动复用。删除节点不会重新编号其兄弟节点。对于有序数组，删除索引 1 的元素后，其余元素仍保持逻辑顺序；它们的内部 ID 保持不变。

## 重建

`x_id_rebuild TREE OUT` 将 TREE 的紧凑副本写入已声明的关联数组 OUT。输入树保持不变。在转储或比较中需要规范 ID 时使用它；重建后不会保留物理 ID。`x_equals` 比较逻辑数据，包括完整的键/值集合，不要求使用重建后的 ID。

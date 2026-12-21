# 遍历、转储与重建

## 回调遍历

`x_walk` 遍历树，并为每个后代调用回调；起始节点本身不会触发回调。回调接收节点种类、索引标记/键、值、物理标记/键、节点 ID 和父节点 ID。

```bash
x_walk t "" my_callback
```

`x_walk_dict_tree` 是类和工具代码使用的面向字典的遍历。

## 迭代

`x_iter` 将子节点记录写入索引数组。它不打印任何内容：

```bash
x_iter OUT_ARRAY TREE [PREFIX] [BITMAP] [NODE_ID]
```

用位图选择字段。默认位图是 `2#01001`（类型和物理标记）；`31` 选择全部五个字段：

```text
type   index   value   physical_token   node_id
```

对于数组，索引是整数；对于对象，索引是键。例如：

```bash
declare -a row=()
x_iter row t "" 31
for ((i=0; i<${#row[@]}; i+=5)); do
    printf 'type=%s index=%s value=%s phy=%s node=%s\n' \
        "${row[i]}" "${row[i+1]}" "${row[i+2]}" "${row[i+3]}" "${row[i+4]}"
done
```

字段存储为独立的数组元素，因此包含空格的值无需拆分或重新解析。`x_iter` 面向批处理和工具代码；热路径应直接使用数组或 `x_walk`。

## 转储与重建

```bash
x_dump t '' 4 2
x_rebuild_from_dump t "$dump_text"
```

`x_dump` 打印人类可读的树，递归是有意为之；它是调试工具。`x_rebuild_from_dump` 将该格式解析成一棵全新的树：它支持转义的键、多行键和值、空容器以及数组。转储中的 `max_index` 行会被忽略；`max_index` 和物理 ID 会重新生成。

## 相等性与 ID

`x_equals` 将两棵树作为逻辑数据进行比较，包括完整的键/值集合。物理 ID 不参与比较。`x_id_rebuild TREE OUT` 将紧凑副本写入 OUT；它不会修改 TREE。在转储中需要规范 ID 时使用它，但它不是 `x_equals` 的前提条件。

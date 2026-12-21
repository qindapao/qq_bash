# 字符串、数组、变量和浮点辅助函数

这些模块是小型的辅助函数，而不是完整框架。在紧密循环中使用某个函数前，请先阅读其注释；有些辅助函数简单且安全，有些则假定调用方已经检查过输入。

## 字符串（`str.sh`）

常见任务包括 UTF-8 感知的长度计算与切片、转义、反转义、字段切分和显示宽度计算。

```bash
. ./src/bashlib/str.sh

str_escape_key "$key"; out=$REPLY
str_escape_keep_nl "$value"; out=$REPLY
str_unescape "$escaped"; raw=$REPLY
```

转义辅助函数接受一个参数并将结果写入 `REPLY`；它们不接受输出参数。

`str_bytes` 和 ASCII 排序有意使用函数局部的 `LC_ALL=C`。一般字符串操作依赖 UTF-8 的 `LC_CTYPE`；参见 [Locale 要求](locale.md)。

## 数组（`array.sh`）

数组模块提供插入、删除、搜索、拼接和转换辅助函数。`array_index` 执行线性查找，并将索引写入 `REPLY`，未找到时写入 `-1`；它适用于小型数组。`array_delete_first_e` 删除第一个匹配的元素，且仅适用于索引数组。

## 变量（`var.sh`）

`var_bitmap_unpack` 将整数中的位解包到具名变量。`var_is_associative_array` 报告变量是否为关联数组。这些是底层辅助函数；普通别名请使用 `local -n`。

## 浮点（`float.sh`）

`float_compare A B` 使用 `awk` 比较两个数值字符串。它返回：

```text
0   A 大于 B
1   A 等于 B
2   A 小于 B
```

返回码不是通常的“0 表示相等”约定。这是一个小型辅助函数，而不是高精度数学库；用于金融或科学计算前，请检查精度要求。

## 导入

这些文件会防止被加载两次。每个 shell 只 source 一次；不要只 source 模块的一半并忽略错误。`grammar.sh` 会检查基本 Bash 特性，并可能以受控方式调整 locale 设置。

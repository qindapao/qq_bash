# Bash 库

`qq_bash` 在 `src/bashlib/` 下包含一个小型标准库。所有内容都是普通 Bash。点命令（`.`）将文件加载到当前 shell：

```bash
. ./src/bashlib/grammar.sh
. ./src/bashlib/var.sh
. ./src/bashlib/str.sh
. ./src/bashlib/array.sh
. ./src/bashlib/float.sh
. ./src/bashlib/binary.sh
. ./src/bashlib/x.sh
. ./src/bashlib/xe.sh
. ./src/bashlib/xj.sh
. ./src/bashlib/data.sh
. ./src/bashlib/xo.sh
. ./src/bashlib/xoe.sh     # optional xo snapshots
```

加载 `grammar.sh`（无论是直接加载还是通过其他模块加载）会将检测到的 `BASH_GRAMMAR` 表打印到 stdout。它还会在当前 shell 中设置 `shopt -s globasciiranges`，并调用 `grammar_set_locale`。上述加载块中的其他模块都不会产生输出。在 Bash 5.3.9 上，首次加载会打印：

```console
$ . ./src/bashlib/grammar.sh
BASH_GRAMMAR:
    at_K_var_substitution => 1
    current_shell_process_replace => 1
    compgen_v => 1
    at_k_var_substitution => 1
    patsub_replacement => 1
$ . ./src/bashlib/var.sh
$ . ./src/bashlib/str.sh
$ . ./src/bashlib/array.sh
$ . ./src/bashlib/float.sh
$ . ./src/bashlib/binary.sh
$ . ./src/bashlib/x.sh
$ . ./src/bashlib/xe.sh
$ . ./src/bashlib/xj.sh
$ . ./src/bashlib/data.sh
$ . ./src/bashlib/xo.sh
$ . ./src/bashlib/xoe.sh
```

特性值取决于正在运行的 Bash；各键的说明见[数据、二进制、快照与语法](modules.md)。如果加载必须保持静默，请重定向 source 命令的 stdout。下面这个块有意保持静默（不打印任何内容并返回 0）：

```bash
. ./src/bashlib/str.sh >/dev/null
```

重定向会隐藏这张表；locale 警告仍会写入 stderr。模块会防止重复加载，因此再次加载同一模块不会产生任何效果。每个模块只需在要使用它的 shell 中加载一次。

## 调用约定

大多数辅助函数不会打印结果。结果通过以下通道之一传递，具体通道由各函数规定：

- `REPLY`：一个全局字符串，传递值的辅助函数会覆盖它。请立即读取；下一次库调用可能会覆盖它。
- 由调用方命名的输出数组或变量，例如 `str_split` 和 `var_bitmap_unpack`。
- 被就地修改的数组，例如 `array_sort` 和 `array_sorted_insert`。
- 仅通过退出状态，例如 `str_is_decimal_int`、`var_is_associative_array` 和 `float_compare`。

不要把通过 `REPLY`、具名数组或具名变量返回结果的辅助函数包在命令替换中。`out=$(str_cut ...)` 会在子 shell 中运行，因此调用方的 `REPLY` 和数组会保留旧值。应先调用函数，再复制结果：

```bash
. ./src/bashlib/str.sh >/dev/null
str_cut 'a:b:c' ':' -1
printf '%s\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_cut 'a:b:c' ':' -1
$ printf '%s\n' "$REPLY"
c
```

退出状态为 0 表示调用已完成；它并不总表示找到了值。有些辅助函数把状态当作数据（`float_compare`），或者对“未找到”返回非零值（`str_grep_first_line`、`str_index_of`）。另一些辅助函数即使结果为“未找到”也返回 0（`array_index`）。在条件判断中或 `set -e` 下使用某个函数的状态之前，请先阅读该函数的约定。

数组和输出数组参数是变量名，而不是值。这些辅助函数会创建指向调用方变量的命名引用。所有传入引用的变量名统一使用 `<owner>__<tag>`，其中 `<owner>` 是声明并持有该变量的函数名。例如在 `my_func` 内使用 `my_func__items`，再把该名字传给辅助函数。这个前缀能把目标变量名隔离在被调函数的局部命名空间之外，避免 Bash 的名称引用循环警告和错误结果；不要用 `a`、`arr`、`ret_arr` 这类裸名传入引用。

UTF-8 字符串操作需要 UTF-8 的 `LC_CTYPE`；如果设置了 `LC_ALL`，它会覆盖其他 locale 设置。只有在 `LC_ALL` 为空时，`grammar_set_locale` 才会修改 locale 设置，否则会发出警告。少数辅助函数有意使用函数局部的 `LC_ALL=C` 来获得按字节或 ASCII 的语义（`str_bytes`、ASCII 数组排序以及 `float_compare` 中的 `awk` 调用）；它们不会改变调用方的 locale。参见 [Locale 要求](locale.md)。

除非页面另有说明（例如 `x_dump` 会打印树），辅助函数通过 `REPLY`、具名变量/数组或退出状态报告结果，而不是通过 stdout。

## 模块

| 文件 | 用途 |
|---|---|
| `grammar.sh` | Bash 能力检测与 locale 检查 |
| `var.sh` | 间接引用与变量辅助函数 |
| `str.sh` | UTF-8 字符串、切分、转义、宽度 |
| `array.sh` | 数组辅助函数、二分查找插入、拼接 |
| `float.sh` | 浮点辅助函数 |
| `binary.sh` | 将小型二进制文件编码为 `\xHH` 文本 |
| `x.sh` | `x` 树 |
| `xe.sh` | 树辅助函数：嫁接、展平、弹出/移位、重建 |
| `xj.sh` | 通过可选的 `gobolt` 命令进行 JSON 转换 |
| `data.sh` | 轻量级数组、关联数组和树容器 |
| `xo.sh` | 对象系统、类、对象池、Mixin |
| `xoe.sh` | 可选的 `xo_save` / `xo_load` 快照 |

## 从重要模块开始

- [`x` 树](x/README.md)
- [`xo` 对象系统](xo/README.md)
- [字符串、数组、变量和浮点辅助函数](utilities.md)
- [数据、二进制、快照与语法](modules.md)
- [Locale 要求](locale.md)
- [测试](testing.md)

该库可复用，但它不是 Bash 标准库的通用替代品。最完整的设计说明在 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md)。

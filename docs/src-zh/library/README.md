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

加载 `grammar.sh`（直接加载或通过其他模块加载）会将检测到的 `BASH_GRAMMAR` 表打印到 stdout。它还会在当前 shell 中设置 `shopt -s globasciiranges`。如果调用方需要静默加载，请重定向 stdout。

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
- [数据、二进制和快照](modules.md)
- [Locale 要求](locale.md)
- [测试](testing.md)

该库可复用，但它不是 Bash 标准库的通用替代品。最完整的设计说明在 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md)。

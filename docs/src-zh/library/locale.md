# Locale 要求

Bash 字符串操作对 locale 敏感。该库使用两项不同的要求：

```text
LC_CTYPE=UTF-8    ${#s} 和 ${s:i:1} 按字符而不是字节操作
LC_COLLATE=C      [[ a < b ]] 使用确定性的 ASCII 字节序
LC_ALL            覆盖所有其他 LC_* 类别
```

`grammar_set_locale` 检查 Bash 是否真正识别 UTF-8 字符。当 `LC_ALL` 为空时，它可以设置 `LC_COLLATE=C` 并选择一个可用的 UTF-8 `LC_CTYPE`。当 `LC_ALL` 已设置时，它会发出警告并保持调用方的环境不变，而不是静默更改它。

`grammar.sh` 在加载时调用该函数。任何加载 `grammar.sh` 的模块（包括 `str.sh`、`x.sh` 和 `xo.sh`）因此会在加载时自动运行此检查；你不需要自行调用。如果 `LC_ALL` 被设置为非空值，首次加载模块时会打印警告。

显式需要字节语义的函数使用函数局部的 `LC_ALL=C`，例如 `str_bytes` 和 ASCII 数组排序。

## 参考环境

这些是示例，不是库强制要求的值：

```bash
unset LC_ALL
export LC_CTYPE=C.UTF-8
export LC_COLLATE=C
export TERM=xterm-256color
export PATH=/usr/bin:/bin:$PATH
export TMPDIR=/tmp
```

使用 `locale -a` 验证 `C.UTF-8` 是否存在；否则使用已安装的 UTF-8 locale，例如 `en_US.UTF-8`。

纯 ASCII 应用可以忽略字符串的 UTF-8 要求，但依赖 locale 的排序仍需慎重选择。在 Windows/MSYS2 上，不要在键或值中放入原始 CR 或 NUL；参见 CR 测试和仓库中的 `DEVELOP.md`。

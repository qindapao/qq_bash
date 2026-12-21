# 命令类型与内置示例

一条 Lattice 命令是一条 shell 命令加上几个可选部分。阅读示例前，请区分两个问题：

1. **命令运行前需要什么？**  
   什么都不需要、当前文件树上下文、寄存器、表单值，或原始值。
2. **它如何发送？**  
   立即发送、通过表单发送，或只以仅插入骨架的形式发送。

`config/commands.conf` 是内置的基础示例。  
`config/commands.user.example.conf` 是带注释的用户示例，不会自动加载。

## 快速对照

| 类型 | 使用 | 发送方式 |
|---|---|---|
| 字面量 | 无占位符 | 立即发送 |
| 动态上下文 | `{{WB_ROOT}}`、`{{WB_DIR}}`、`{{WB_FILE}}` | 立即发送 |
| 寄存器 / 剪贴板 | `{{WB_A}}`、`{{WB_B}}`、`{{WB_C}}`、`{{WB_CLIP}}` | 立即发送 |
| 参数化 | 具名表单值，例如 `{{PATTERN}}` | 先打开表单，再发送 |
| 原始参数 | `[{NAME}]` | 仅插入 |
| 骨架 | 命令名以 `@` 开头 | 仅插入 |
| 组合 | 上述多于一种 | 遵循各条规则 |

这些类型可以组合。例如，参数化命令也可以使用 `{{WB_DIR}}`，而包含 `[{NAME}]` 的命令即使名称不以 `@` 开头也是仅插入的。

## 字面量

命令体已经完整。选中它并按 Enter 即可发送。

```bash
lattice_command 'pwd' 'dir' 'pane' 'pwd'
```

内置的字面量示例包括 `pwd`、`git log`、`run tests` 和 `build`。

## 动态上下文

当命令应随文件树变化时，使用以下占位符：

```text
{{WB_ROOT}}   项目根目录
{{WB_DIR}}    当前文件树目录
{{WB_FILE}}   选中的文件；选中目录时为空
```

```bash
lattice_command 'enter current directory' 'dir' 'pane' 'cd {{WB_DIR}}'
```

选中该命令后会立即发送。Lattice 会把占位符替换为用 shell 引号包裹的值。`WB_ROOT` 受支持，但内置示例未使用它。

## 寄存器与剪贴板

寄存器保存用户明确放入的完整路径或其他值：

```text
{{WB_A}} {{WB_B}} {{WB_C}}
```

寄存器是运行时值。文件树中的按键 `@a`、`@b` 和 `@c` 填充 A/B/C；tmux 前缀键 `Ctrl-b a/b/c` 从任意窗格用系统剪贴板填充它们，`Ctrl-b v` 刷新剪贴板预览。确切的填充步骤和完整示例见[寄存器与剪贴板](registers.md)。

```bash
lattice_command 'diff A B' 'dir' 'pane' 'diff -u {{WB_A}} {{WB_B}}'
```

这些是运行时值，不是设置，也不是表单参数。

## 参数化命令

参数是用户在选择命令时键入表单的值。在说明快照之后，每个实参对应一个参数：

```bash
lattice_command 'grep current tree' 'dir' 'pane' \
  'grep -rn --color=auto -- {{PATTERN}} {{WB_DIR}}' \
  'Search the current tree.' \
  'PATTERN'
```

选中它会打开表单，而不是立即发送。输入的值是纯文本；Lattice 会为其加引号，使 shell 元字符保持字面意义。

### 默认值

```text
NAME          无默认值（初始为空）
NAME=value    默认值
```

没有默认值的参数不会被强制要求：Lattice 目前接受空值。发送前请检查表单值。

例如：

```bash
lattice_command 'grep in target' 'dir' 'pane' \
  'grep -n --color=auto -- {{PATTERN}} {{TARGET_DIR}}' \
  'Search a target directory.' \
  'PATTERN' 'TARGET_DIR=.'
```

声明 `TARGET_DIR=.` 会用 `.` 预填表单。默认值是第一个 `=` 之后的所有内容。每个参数对应一个实参；不要在单个字符串中组合多个声明。

参数名区分大小写，并遵循 `[A-Za-z_][A-Za-z0-9_]*`。保留的上下文名称不能用作参数：

```text
WB_ROOT WB_DIR WB_FILE WB_CLIP WB_A WB_B WB_C
```

完整的 `$'...'` 值会被视为已经加引号，并强制以仅预览方式插入。

## 原始参数

原始占位符使用方括号：

```text
[{NAME}]
```

该值会被原样插入，不进行 shell 引号处理。这适用于通配符和花括号展开：

```bash
lattice_command 'list txt' 'dir' 'pane' \
  'printf "%s\n" [{PATTERN}]' \
  '' \
  'PATTERN=*.txt'
```

原始值不会被校验。任何包含原始占位符的命令都是**仅插入**的：它会粘贴以供检查，绝不会自动运行。

## 仅插入骨架

名称以 `@` 开头的命令是骨架：

```bash
lattice_command '@ssh' 'dir' 'pane' 'ssh '
```

它会在不按 Enter 的情况下粘贴，且不写入历史。请在执行器中补全它并自行按 Enter。`commands.conf` 内置了管道片段 `@pipe`、`@grep`、`@awk`、`@sort`、`@uniq`、`@xargs` 和 `@jq`。可选的用户示例添加了 `@ssh`；在复制它之前不会加载。管道工作流程见[管道骨架](pipelines.md)。

## 组合示例

这些是使用多种机制的普通命令：

| 示例 | 使用 |
|---|---|
| `grep current tree` | 参数 + 动态上下文 |
| `grep recursive regex` | 三个参数 + 动态上下文 |
| `grep literal needle` | 参数 + 动态上下文 |
| `printf validation matrix` | 参数、原始值、动态上下文、寄存器与剪贴板 |

`printf validation matrix` 是覆盖面较广的冒烟测试。由于包含原始占位符，它既是参数化的，也是仅插入的。

## 说明快照、范围与目标

可选的第五个 `lattice_command` 实参是**说明快照**。它是仅用于显示的帮助文本：通过 `p` 或右键单击显示，包含在搜索中，绝不会被执行。它不是一个命令类型；任何命令都可以拥有说明快照。

`scope`（`dir`、`file`、`any`）是供人阅读的标签；它不改变实际运行的内容。`target` 说明哪个窗格接收命令。在此版本中请使用 `pane`，它表示执行器。这两个字段都不改变命令类型。

## 命令如何发送

```text
字面量 / 动态 / 寄存器 / 参数化
    -> Enter 发送；参数化会先打开表单

原始参数 / @ 骨架
    -> 仅插入；用户在执行器中按 Enter

说明快照
    -> 仅用于显示/搜索；不影响发送
```

## 参考：所有内置示例

以下是 `commands.conf` 和 `commands.user.example.conf` 中示例的完整列表，按主要类型分组。`commands.user.example.conf` 中的条目只有在你把该文件复制到 `commands.user.conf` 或自行添加定义后才会出现。

| 类型 | 示例 |
|---|---|
| 字面量 | `git diff cached`, `git log`, `git show HEAD`, `pwd`, `run tests`, `build`, `grep complex errors`, `printf escaped`, `grep dotted numbers`, `literal metachars`, `find log files`, `awk first column`, `shell expansions`, `snapshot metachars`, `count log lines` |
| 动态 | `enter current directory`, `git status (current)`, `git check all repos`, `git diff`, `list directory`, `view file`, `edit file`, `disk usage`, `find files` |
| 寄存器 / 剪贴板 | `diff A B`, `git diff A B`, `git diff A...B`, `diff3 A B C`, `print CLIP A B C` |
| 参数化 | `grep in target`, `printf two params` |
| 原始 | `list txt`, `brace range` |
| 骨架 | `@ssh`, `@pipe`, `@grep`, `@awk`, `@sort`, `@uniq`, `@xargs`, `@jq` |
| 组合 | `grep current tree`, `grep recursive regex`, `grep literal needle`, `printf validation matrix` |

完整的参数与占位符规则见[参数与占位符](parameters.md)。`lattice_command` 的语法见[定义命令](commands.md)。

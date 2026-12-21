# 定义命令

命令定义在你信任的 Bash 配置文件中；Lattice 启动时 Bash 会运行它们。仓库的 `src/lattice_bash/config/commands.conf` 默认作为基础命令列表加载。在 `~/.lattice/commands.user.conf` 中添加自己的命令或替换内置命令。可选的 `src/lattice_bash/config/commands.user.example.conf` 展示了所有受支持的形式，但不会自动加载；完整文件收录在[完整用户命令示例](example-commands.md)中。本页的示例取自这两个内置文件。

## `lattice_command` 函数

```bash
lattice_command NAME SCOPE TARGET COMMAND [SNAPSHOT] [PARAMS]
```

| 实参 | 含义 |
|---|---|
| `NAME` | 命令面板标签；开头的 `@` 使命令成为仅插入 |
| `SCOPE` | `dir`、`file` 或 `any`；在 1.0 中仅用于显示 |
| `TARGET` | 接收命令的窗格；通常是 `pane`，即执行器 |
| `COMMAND` | 发送到执行器的 shell 文本 |
| `SNAPSHOT` | 可选帮助文本，由 `p` 或右键单击显示 |
| `PARAMS` | 可选参数声明，每个参数对应一个实参 |

在 1.0 版本中，`scope` 仅用于显示。`target` 决定哪个窗格接收命令；类似窗格的目标目前都使用专用执行器窗格。除非配置中有特定理由使用其他值，否则请使用 `pane`。

来自内置文件的示例：

```bash
lattice_command 'git status (current)' 'dir' 'pane' \
  'GIT_TERMINAL_PROMPT=0 git -C {{WB_DIR}} status --short --branch' \
  'Only inspect the current directory.'

lattice_command 'grep current tree' 'dir' 'pane' \
  'grep -rn --color=auto -- {{PATTERN}} {{WB_DIR}}' \
  'Search the current file tree.' \
  'PATTERN'
```

## 仅插入命令

名称以 `@` 开头的命令会把其文本追加到执行器当前行末尾，而不按 Enter：

```bash
lattice_command '@ssh' 'dir' 'pane' 'ssh ' \
  'Insert an SSH skeleton; execute it yourself.'
```

可用于交互式程序、提示符和命令骨架。插入的骨架会追加到执行器当前行，且不写入历史；粘贴后焦点移到执行器，方便用户检查完成后按 Enter。原始占位符或 `$'...'` 预览也以仅插入方式运行，但会替换当前行而不是追加。

`commands.conf` 内置了管道骨架 `@pipe`、`@grep`、`@awk`、`@sort`、`@uniq`、`@xargs` 和 `@jq`。可选的用户示例添加了 `@ssh`；只有复制该文件或添加对应行后它才会出现。如果你添加自己的 `@` 命令，它们使用相同的规则。

## 管道骨架

管道片段故意设计为仅插入。在执行器中输入管道的左侧部分，然后插入片段；完成的命令会在运行前接受检查。

```bash
lattice_command '@pipe'  'dir' 'pane' '| '
lattice_command '@grep'  'dir' 'pane' '| grep -n '
lattice_command '@awk'   'dir' 'pane' '| awk '
lattice_command '@sort'  'dir' 'pane' '| sort '
lattice_command '@uniq'  'dir' 'pane' '| uniq -c '
lattice_command '@xargs' 'dir' 'pane' '| xargs '
lattice_command '@jq'    'dir' 'pane' '| jq '
```

确切的按键顺序和完整示例见[管道骨架](pipelines.md)。

## 命令体与引号

命令是一个 Bash 字符串。内置示例展示了常见的引号形式：

```bash
# single quotes: literal shell text
lattice_command 'pwd' 'dir' 'pane' 'pwd'

# double quotes: used inside the command body in count log lines
lattice_command 'count log lines' 'dir' 'pane' \
  'grep -c . --include="*.log" -r . 2>/dev/null' \
  'Count non-empty .log lines in the current directory.'

# ANSI-C: the doubled backslashes keep \t and \n as text for printf
lattice_command 'printf escaped' 'dir' 'pane' \
  $'printf "name\\tvalue\\n"' \
  'Print name<TAB>value and a newline.'
```

最后一个示例在命令中存储了两字符序列 `\t` 和 `\n`；`printf` 运行时将它们转换为制表符和换行符。如果你希望存储的命令本身包含真正的制表符或换行符，请使用单个反斜杠。

工作台把配置视为受信任的 Bash。它不是沙箱。

说明快照是仅用于显示的帮助文本。它们通过 `p` 和右键单击显示，并包含在搜索中，但绝不会展开其中的占位符，也不会被执行。`lattice_command` 的第五个实参是说明快照；第六个及之后的实参是参数。

## 添加、删除与重名

通过编辑 `commands.user.conf` 并在命令面板中按 `R` 来添加命令。面板内没有添加表单。`D` 会在确认后禁用一个命令；从 `commands.disabled` 中删除其名称并重新加载即可恢复。`Ctrl-t` 将选中的命令移到顶部。没有取消固定的按键；使用 Alt-Up/Alt-Down 重新排序。用户命令可以有意替换同名的内置命令。同一层内的重复项会被忽略并报告。已删除的名称会在下次加载时从保存的顺序文件中移除。

## 搜索与预览

搜索包含命令名、范围、目标、命令体、说明快照和参数。列表只显示简短摘要；按 `p` 或右键单击可查看完整命令体和说明快照。见[命令面板](palette.md)。

参数与占位符语法见[参数与占位符](parameters.md)。

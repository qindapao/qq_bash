# 打开文件与编辑器

有多种打开文件的方式，它们并不都使用同一个编辑器设置。本页描述实际的模式。

## 文件树窗格：Enter / 双击

在文件树中，选中文件并按 Enter（或双击它）会把编辑器命令发送到**执行器窗格**。这条路径使用 `LATTICE_OPEN_CMD`。

```text
文件树 Enter / 双击文件
    -> LATTICE_OPEN_CMD {{WB_FILE}}
    -> 发送到执行器 shell
```

除非显式设置，否则 `LATTICE_OPEN_CMD` 派生自 `LATTICE_EDITOR`：

```text
vim / vim.exe       -> <editor>
gvim / gvim.exe     -> <editor> --remote-silent
```

如果编辑器是终端编辑器，它会在执行器窗格中运行。

文件树的 `o` 命令不同：它会在平台的文件管理器中打开选中的目录；如果选中文件，则打开其所在目录。它不是编辑器操作。在目录上按 Enter 会在文件树中进入该目录；`o` 会在外部打开它。

![Lattice 文件树打开文件](../../images/demos/lattice-tree-open-file.gif)

![Lattice 文件树打开目录](../../images/demos/lattice-tree-open-directory.gif)

## 执行器窗格：复制模式 / Ctrl-b e

对于在执行器中选中的行或放入 tmux 缓冲区的文本：

```text
Ctrl-b e
```

它会运行 Lattice 编辑器辅助脚本，而不是通过普通命令面板发送一条命令：

```text
file[:line] -> LATTICE_EDITOR
directory   -> 系统文件管理器
```

执行器没有 `o` 键；目录路径由同一个 `open-selection.sh` 辅助脚本在 `Ctrl-b e` 或点击后处理。

对于 `gvim`/`gvim.exe`，辅助脚本会添加 `--remote-silent`，以 `+LINE` 启动它，并分离 GUI。对于 `vim` 这样的终端编辑器，辅助脚本会把 `editor +LINE file` 发送到执行器窗格，让终端编辑器接管该窗格。

执行器辅助脚本使用 `open-selection.sh`。它会修剪缓冲区、去除常见颜色代码，并打开最后一个形如 `path:line` 的 token；如果没有这样的 token，则把整个缓冲区当作一个文件或目录路径。只对存在的路径执行操作。

Alt+左键单击 / Ctrl+左键单击使用 `open-line.sh`。该解析器会扫描被点击行上以空白分隔的 token，并使用第一个存在的路径；`path:line` 会在该行打开。因此，你可以打开可见的行，而无需先选中它。

执行器中没有专用的 `o` 快捷键，但辅助脚本支持已存在的目录：对目录缓冲区按 `Ctrl-b e`，或 Alt+单击可见目录，都会在系统文件管理器中打开它。因此，执行器路径与文件树中直接的 `o` 键不同，并不是仅限文件的操作。

![Lattice 执行器打开 path:line](../../images/demos/lattice-executor-open-buffer.gif)

![Lattice 执行器打开目录](../../images/demos/lattice-executor-open-directory.gif)

![Lattice 执行器点击打开 path:line](../../images/demos/lattice-executor-click-line.gif)

## 命令面板：“edit file” 与 “view file”

内置的 “edit file” 命令是一个普通的命令模板：

```bash
lattice_command 'edit file' 'file' 'pane' '${EDITOR:-vi} {{WB_FILE}}'
```

它使用执行器的 `EDITOR` 和 `PAGER` 变量，而不是 `LATTICE_EDITOR`。如果你的工作流程需要 GUI 编辑器，请使用你想要的启动器定义一个命令，或使用上面的文件树/执行器打开路径。

## 环境变量

### Lattice 编辑器设置

```text
LATTICE_EDITOR       编辑器名称或绝对路径
LATTICE_OPEN_CMD     文件树使用的高级完整启动命令
```

未设置 `LATTICE_EDITOR` 时，按以下顺序自动检测：

```text
vim, vim.exe, gvim, gvim.exe
```

Lattice 会使用 `PATH` 上第一个可执行的候选。如果没有显式设置 `LATTICE_OPEN_CMD`，它会根据该编辑器生成；只有 `gvim`/`gvim.exe` 会收到 `--remote-silent`。不存在内置的机器特定编辑器绝对路径。

如果选中的打开程序不可执行，文件树/执行器辅助脚本会报错，而不是尝试其他编辑器。如果重启或更改配置后仍找不到编辑器，请检查生效的 tmux 环境：

```bash
tmux show-environment -g LATTICE_EDITOR
command -v gvim
```

### 标准 `EDITOR` 和 `PAGER`

`EDITOR` 和 `PAGER` 是普通 shell 变量，不是 Lattice 设置。Lattice 不会用它们从文件树或执行器打开文件。

它们仅在执行器运行内置命令模板时使用：

```bash
# commands.conf
lattice_command 'edit file' 'file' 'pane' '${EDITOR:-vi} {{WB_FILE}}'
lattice_command 'view file' 'file' 'pane' '${PAGER:-less} {{WB_FILE}}'
```

因此：

- `EDITOR` 用于命令面板的 `edit file` 命令，`PAGER` 用于 `view file`。
- 如果未设置，这些命令使用 `vi` 和 `less`。
- 变量在命令运行时由**执行器 shell** 读取。Lattice 本身不读取它们，它们也不等同于 `LATTICE_EDITOR`。
- 设置 `LATTICE_EDITOR` 不会改变 `edit file`；设置 `EDITOR` 不会改变文件树的 Enter 操作或执行器的 `eg` 辅助脚本。

要让这些变量在执行器中生效，请在自定义执行器 rc 中导出它们。使用 `env.conf` 中的 `LATTICE_EXECUTOR_RC`：

```bash
# ~/.lattice/env.conf
LATTICE_EXECUTOR_RC="$HOME/.lattice/executor.rc"
```

```bash
# ~/.lattice/executor.rc

# Keep the built-in prompt and bracketed paste.
. /path/to/qq_bash/src/lattice_bash/executor/rc.sh

export EDITOR=vim
export PAGER=less
# . "$HOME/.bashrc"
```

执行器默认不读取 `~/.bashrc`，因此在那里导出 `EDITOR` 或 `PAGER` 是不够的。也不要指望用 `env.conf` 设置它们：Lattice 不会把任意变量转发给执行器。执行器启动规则见[配置](configuration.md#executor-startup)。

配置优先级记录在[配置](configuration.md)中。`env.conf` 或机器环境文件中的值是持久的；单条命令的环境变量前缀只对该命令生效。

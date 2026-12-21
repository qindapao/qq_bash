# 配置

Lattice 无需设置任何环境变量即可工作。默认值如下：

```text
状态目录            ~/.lattice
基础命令            src/lattice_bash/config/commands.conf
用户命令            ~/.lattice/commands.user.conf
历史记录上限        512
编辑器              在 PATH 上依次查找 vim、vim.exe、gvim、gvim.exe，取第一个
执行器              内置的最小 rc
```

状态目录保存你的命令、历史记录、保存的顺序、寄存器和环境文件。基础命令文件从仓库读取，不会自动复制。

## 迁移状态：两个启动变量

通常你只需要这两个变量，并且仅在迁移或隔离 Lattice 状态时（例如使用 U 盘）才需要设置它们：

| 变量 | 值 | 示例 |
|---|---|---|
| `LATTICE_STATE_DIR` | 状态文件所在目录 | `/mnt/usb/.lattice` |
| `LATTICE_CONFIG` | 本 Lattice 使用的基础命令文件 | `/mnt/usb/.lattice/commands.conf` |

`LATTICE_CONFIG` 指向的文件必须存在。请先将仓库中的 `commands.conf` 复制到该位置一次。
如果该文件缺失，Lattice 会回退为只有一条 `list directory` 命令。

一个完整的便携启动器：

```bash
#!/usr/bin/env bash
set -euo pipefail

usb=${LATTICE_USB:-$HOME/qq_bash-usb}
state="$usb/.lattice"
repo=/path/to/qq_bash

mkdir -p "$state" || exit 1
if [[ ! -f "$state/commands.conf" ]] ; then
    cp "$repo/src/lattice_bash/config/commands.conf" "$state/commands.conf" || exit 1
fi

LATTICE_STATE_DIR="$state" \
LATTICE_CONFIG="$state/commands.conf" \
    "$repo/src/lattice_bash/lattice.sh" --root "${1:-$PWD}"
```

其他 Lattice 变量都是可选的。

## 持久设置

启动时会加载两个受信任的 Bash 文件：

```text
~/.lattice/env.conf
~/.lattice/env.d/<machine-id>.conf
```

`env.conf` 适用于所有机器。`env.d/<machine-id>.conf` 仅适用于对应机器。使用 `./src/lattice_bash/lattice.sh --machine-id` 可以打印机器 ID 以及 Lattice 将使用的路径。显式设置的环境变量优先于这两个文件。

一个完整的 `env.conf` 示例。删除不需要的行：

```bash
# ~/.lattice/env.conf

# Editor used by the file tree and executor helpers.
LATTICE_EDITOR=vim

# Optional: only when the tree needs a full launcher command.
# The default is derived from LATTICE_EDITOR.
# LATTICE_OPEN_CMD='gvim --remote-silent'

# History entries kept in history.tsv (default: 512).
LATTICE_HISTORY_LIMIT=512

# Optional: use your own executor startup file.
# Create the file first, then uncomment.
# LATTICE_EXECUTOR_RC="$HOME/.lattice/executor.rc"
```

如果状态目录在多台机器之间共享，请把某台机器的编辑器选择放在它自己的文件中：

```bash
# ~/.lattice/env.d/<machine-id>.conf
LATTICE_EDITOR=gvim
```

优先级如下：

```text
显式环境变量
> env.d/<machine-id>.conf
> env.conf
> 内置默认值
```

## 编辑器变量

这是两个不同的系统：

- `LATTICE_EDITOR` 和 `LATTICE_OPEN_CMD` 是 Lattice 用于文件树和执行器打开文件辅助脚本的设置。
- `EDITOR` 和 `PAGER` 是标准 shell 变量，仅由内置的命令面板命令 `edit file` 和 `view file` 使用。它们由执行器求值，而不是 Lattice。如果未设置，这些命令使用 `vi` 和 `less`。

设置 `LATTICE_EDITOR` 不会改变内置的 `edit file` 命令，设置 `EDITOR` 也不会改变文件树。完整表格和示例见[打开文件与编辑器](editors.md)。

<a id="executor-startup"></a>

## 执行器启动

执行器是一个独立的 Bash 进程，启动方式为：

```bash
bash --noprofile --rcfile <executor-rc> -i
```

它不会读取 `~/.bashrc`。从交互式 shell 启动 Lattice 不会让执行器获得该 shell 的别名、函数或 shell 选项；导出的环境变量可能会被继承，但不要依赖这一点来完成 shell 设置。默认 rc 只设置提示符、启用括号粘贴，并定义 `eg`。

要使用自己的别名、函数、`EDITOR`/`PAGER` 或 `~/.bashrc`，请创建自定义 rc，并让 `LATTICE_EXECUTOR_RC` 指向它：

```bash
# ~/.lattice/env.conf
LATTICE_EXECUTOR_RC="$HOME/.lattice/executor.rc"
```

```bash
# ~/.lattice/executor.rc

# Load Lattice's default prompt/bracketed-paste helpers first.
. /path/to/qq_bash/src/lattice_bash/executor/rc.sh

# Then add your own startup.
export EDITOR=vim
export PAGER=less
# . "$HOME/.bashrc"
```

不要为个人设置编辑仓库中的 `src/lattice_bash/executor/rc.sh`。上面的自定义 rc 是受支持的覆盖方式。

## 命令

将命令添加到 `~/.lattice/commands.user.conf`；除非你想替换随附的 `commands.conf`，否则不要编辑它。随附的 [`commands.user.example.conf`](https://github.com/qindapao/qq_bash/blob/main/src/lattice_bash/config/commands.user.example.conf) 是一个完整的带注释示例，也在[完整用户命令示例](example-commands.md)中重现。请将其复制到 `~/.lattice/commands.user.conf`，删除不需要的内容，或将其作为参考。

编辑后，在命令面板中按 `R`，或重启 Lattice。面板内没有添加表单。要编辑该文件：

```bash
vim ~/.lattice/commands.user.conf
```

`commands.disabled` 保存已禁用的命令名，`command-order.tsv` 保存命令面板的顺序。它们由 Lattice 维护；仅在必要时手动编辑。

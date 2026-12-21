# 故障排除

## 找不到 `tmux`

在启动 Lattice 的 shell 所在环境中安装 tmux：

```bash
pacman -S --needed tmux       # MSYS2 UCRT64
brew install tmux             # macOS
```

## 文件树只显示 `..`

文件树使用 `find ... -printf` 构建列表。该选项来自 GNU findutils。如果文件树没有条目，请检查 `find` 命令：

```bash
find . -maxdepth 1 -printf '%f\n'
```

在 macOS 上，`brew install findutils` 会安装 `gfind`。请确保 Lattice 运行的 `find` 支持 `-printf`，例如将 GNU find 放在 `PATH` 的最前面。

## 编辑器无法打开

检查实际生效的值和可执行文件：

```bash
tmux show-environment -g LATTICE_EDITOR
command -v gvim
```

`LATTICE_EDITOR` 可以是绝对路径或命令名。如果是命令名，必须能通过 Lattice 运行时所使用的 `PATH` 找到。已存在的 tmux 服务器会保留其全局环境，直到你更新它或重启会话。

`LATTICE_OPEN_CMD` 是仅供文件树使用的启动器（Enter/双击）。执行器的 `Ctrl-b e` 和单击辅助脚本直接使用 `LATTICE_EDITOR`，并忽略 `LATTICE_OPEN_CMD`。命令面板的 `edit file` 和 `view file` 命令使用 `EDITOR` 和 `PAGER`；如需使用它们，请在自定义执行器 rc 中设置。仅在文件树打开器需要非默认参数时设置 `LATTICE_OPEN_CMD`：

```bash
LATTICE_OPEN_CMD='gvim --remote-silent'
```

## 命令不显示

- 确认 `--config` 指向的文件存在。如果该文件缺失，Lattice 只会加载一个回退命令 `list directory`。
- 确认该文件定义了 `lattice_command`。
- 编辑 `commands.user.conf` 后按 `R`。
- 同一层内的重复项会被忽略并报告；用户命令可以有意替换同名的内置命令。请检查 Lattice 的状态信息或启动输出。

## 命令未发送

包含未知占位符的命令会被拒绝。保留的上下文名称为 `WB_ROOT`、`WB_DIR`、`WB_FILE`、`WB_CLIP`、`WB_A`、`WB_B` 和 `WB_C`。请使用花括号形式：`{{WB_DIR}}`。不要将多个参数声明合并到一个实参中。

## 工作台窗格过窄

TUI 大约需要 24 列。请使用 tmux 的原生绑定调整大小；边框拖动默认禁用，因为它在尺寸变更事件到达前可能使 TUI 塌缩。请参阅[试用 Lattice](start.md)。

## 历史记录包含敏感值

历史记录保存最终展开的命令。因此，使用 `{{WB_CLIP}}` 的模板会保存剪贴板文本。如果这些内容敏感，请清除或保护 `history.tsv`。寄存器会有意保存完整值。

## 终端处于异常状态

如果单独的脚本或外部程序使终端保持修改后的状态，请运行：

```bash
reset
```

Lattice 在正常退出时会通过清理路径恢复终端。如果崩溃导致清理被跳过，请使用 `reset` 或打开新的终端。

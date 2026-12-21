# 试用 Lattice

![真实项目目录中的 Lattice 命令面板和执行器](../../images/lattice_2.png)


## 环境要求与启动

```bash
cd /path/to/qq_bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

请在 tmux 外部运行启动器以创建会话。在已有的 tmux 会话中，直接运行 `lattice.sh` 会在当前窗格中运行 TUI，而不是创建嵌套会话。如果需要这种行为，请使用单独的终端，或对已有的拆分窗格使用 `--tui`。

会话有两个窗格：左侧是 Lattice TUI（文件树和命令面板），右侧是执行器 shell。

右侧窗格是执行器。Lattice 会把它标记为执行器，而不是依赖窗格顺序，因此调整窗格大小或拆分窗格不会改变哪个窗格接收命令。它是一个使用自己的 rc 文件启动的新 Bash 进程，而不是你当前的 shell。它不会读取 `~/.bashrc`；从交互式 shell 启动 Lattice 不会把别名、函数、shell 选项或未导出的变量带入执行器。导出的环境变量可能会被继承，但不要依赖这一点来完成 shell 设置。

要为执行器添加自己的启动设置，请创建自定义 rc，并让 `LATTICE_EXECUTOR_RC` 指向它；见[配置](configuration.md#executor-startup)。默认 rc 只设置提示符、启用括号粘贴并定义 `eg`。

## 启动选项

```text
lattice.sh --root DIR       显示在文件树中的项目根目录
lattice.sh --session NAME   使用指定的 tmux 会话名
lattice.sh --config FILE    使用指定的命令配置
lattice.sh --tui            在已有的 tmux 窗格中运行 TUI
lattice.sh --no-tmux        运行 TUI 而不查找执行器
lattice.sh --list-commands  打印已配置的命令
lattice.sh --print-command NAME 打印一个展开后的命令
lattice.sh --version        打印 Lattice 版本
lattice.sh --machine-id     打印本机 ID 和配置路径
lattice.sh --help           显示用法
```

`--tui` 只在已有的 tmux 窗格中启动 TUI，不会创建拆分。如果没有执行器，发送命令会报错。

启动器函数可以把用户状态保存在便携 U 盘上：

```bash
lattice() {
    local root=${1:-$PWD}
    local usb=${LATTICE_USB:-$HOME/qq_bash-usb}
    local session="lattice-$(date +%s)"
    [[ -d "$usb" ]] || return 1
    mkdir -p "$usb/.lattice/env.d" || return 1
    [[ -f "$usb/.lattice/commands.conf" ]] || \
        cp /path/to/qq_bash/src/lattice_bash/config/commands.conf \
           "$usb/.lattice/commands.conf" || return 1
    LATTICE_STATE_DIR="$usb/.lattice" \
    LATTICE_CONFIG="$usb/.lattice/commands.conf" \
        /path/to/qq_bash/src/lattice_bash/lattice.sh \
        --root "$root" --session "$session"
}
```

该启动器函数不会改变当前目录；启动器会自行找到程序文件。固定的别名可以复用命名会话；上面的函数每次都会创建新会话。在已有的 tmux 窗格中运行启动器，会在该窗格启动 TUI，而不是创建新会话；如果需要独立会话，请从单独的终端运行。

## 离开

```text
Ctrl-g   关闭 Lattice 拥有的会话
Ctrl-b d 从 tmux 分离；会话保留
```

启动器设计为每次调用都可以拥有自己的会话。当你想重新连接到同一个工作台而不是再打开一个时，启动固定命名会话的别名会很有用。

## 调整大小

Lattice 将初始拆分设为窗口约 30%，并强制最小宽度为 24 列。其他大小调整使用 tmux 的原生绑定：

```text
Ctrl-b Ctrl-Left/Right   调整 1 列
Ctrl-b Alt-Left/Right    调整 5 列
Ctrl-b z                 缩放窗格（询问 y/n）
Ctrl-b Space             轮换布局
```

启动时禁用了鼠标拖动边框。强制拖动可能在下一次调整大小事件到来之前把 TUI 收缩到最小宽度以下。只有接受这种风险时才启用：

```bash
tmux bind -n MouseDrag1Border resize-pane -M
```

## 环境要求与失败情况

- `tmux` 必须可执行。
- 终端应使用 UTF-8 locale。
- 编辑器打开程序和文件管理器是平台辅助工具；缺少编辑器不会影响命令发送。
- 如果 TUI 启动时没有执行器窗格，发送命令会报错。请从启动器启动工作台，而不要在意外的拆分窗格中启动。

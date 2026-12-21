# tmux 集成

Lattice 在普通 tmux 会话中运行。左侧窗格是 Bash TUI；右侧窗格是使用 Lattice 自己的 rc 文件启动的 Bash shell。Lattice 使用现有的 tmux 服务器，并为其自身操作添加了几个 `Ctrl-b` 组合键。

## 焦点与复制模式

右侧窗格是执行器。先按 `Ctrl-b` 再按方向键（或按 `Ctrl-b o`）可将焦点移到其中，然后正常输入。Lattice 的单键 TUI 快捷键仅在左侧窗格处于活动状态时生效。下面的 `Ctrl-b` 绑定在任意窗格中均可使用。

复制模式操作：

```text
Ctrl-b [        进入复制模式
方向键/PgUp     移动
Space           开始选择
Enter           复制
Ctrl-b ]        在 tmux 内粘贴
q               离开复制模式
```

`set -g mouse on` 启用了鼠标选择和滚轮滚动。在右侧窗格中正常按住鼠标左键拖动即可选择文本；当 `clip.exe`、`pbcopy`、`wl-copy` 或 `xclip` 可用时，所选文本会写入系统剪贴板。选中的文本也会保留在 tmux 缓冲区中。

## Lattice 在 tmux 中更改的内容

Lattice 使用现有的 tmux 服务器，并更改服务器范围的设置：

```text
开启 mouse，开启 set-clipboard
环境变量 LATTICE_HOME、LATTICE_STATE_DIR、LATTICE_EDITOR
前缀绑定 a/b/c、v、e、z、x
Alt+左键和 Ctrl+左键的鼠标绑定
复制模式 MouseDragEnd1Pane 绑定
解除全局 MouseDrag1Border 和 DoubleClick1Pane 的绑定
```

这些服务器范围的更改在 Lattice 退出时不会恢复。状态设置会恢复。例如，Lattice 运行后，`Ctrl-b c` 仍然会写入寄存器 C，而不是打开新窗口。如需恢复该绑定，请运行：

```bash
tmux bind -T prefix c new-window
```

完整列表请参阅[按键绑定](keybindings.md)。如果希望该服务器的常规绑定保持不变，请在单独的 tmux 服务器中启动 Lattice。

## 从执行器打开文件或目录

当 tmux 缓冲区中有一行内容时：

```text
Ctrl-b e        将最后一个缓冲区作为 file[:line] 或目录打开
Ctrl-b ]        粘贴最后一个缓冲区
```

`Ctrl-b e` 读取 tmux 缓冲区。它会去除文本首尾空白、剥离常见的颜色代码，并查找最后一个形如 `path:line` 的 token。如果没有这样的 token，则将整个缓冲区视为一个文件或目录路径。它会在编辑器中打开该路径，或在文件管理器中打开已存在的目录。只对存在的路径执行操作。关于文件树路径与执行器路径的差异以及 `LATTICE_EDITOR`/`LATTICE_OPEN_CMD` 的行为，请参阅[打开文件与编辑器](editors.md)。

对于已经可见的行，Alt + 左键单击（或以 Ctrl + 左键单击作为备用方式）使用不同的解析器：它会逐个 token 扫描被单击的行，并使用第一个存在的路径。

## 拆分执行器

从执行器 shell 中：

```bash
tmux split-window -v -c "$PWD"   # top/bottom
tmux split-window -h -c "$PWD"   # left/right
```

新拆分出的窗格不会被标记为 Lattice 执行器。来自 TUI 的命令仍然发送到原执行器；新窗格用于手动操作。

## 关闭与保护窗格

`Ctrl-b x` 对 TUI 窗格和原执行器设有保护：

```text
Ctrl-b x（TUI 或执行器） -> 显示消息，不关闭窗格
Ctrl-b x（拆分窗格）     -> 正常确认
```

`Ctrl-b z` 用于缩放，而不是关闭，并且会请求确认。`Ctrl-b &` 会终止整个窗口，且有意不设保护。在执行器中执行 `exit` 仍会关闭该窗格；若不替换用户的 shell 行为，Lattice 无法拦截 shell 的退出。

## 通过 SSH 运行

推荐的部署方式是在远程运行 Lattice：

```text
本地终端 -> ssh -> 远程 tmux -> Lattice TUI + 执行器
```

可以在执行器内运行 `ssh`，但上下文值会在本地展开。`WB_DIR`、`WB_FILE`、`WB_A`/`B`/`C` 和 `WB_CLIP` 都是本地值，`LATTICE_OPEN_CMD` 也是本地编辑器路径。`pwd` 和 `git status` 这类命令可以工作，而基于路径的差异比较或打开文件在远程通常会失败。远程 shell 还需要启用括号粘贴，否则粘贴时使用的括号标记可能以字面文本出现。

# 按键绑定

Lattice 有两种按键：左侧窗格中由 Bash TUI 处理的按键，以及在任意窗格都可用的 tmux 前缀绑定。TUI 按键刻意保持精简，大多遵循 `less`、`vim` 和文件树的惯例。

## 文件树窗格

```text
j/k, Up/Down     移动选中项
Home/End         第一项/最后一项
Enter            进入目录或打开文件
h, Backspace     上级目录
r                刷新文件树
.                切换隐藏文件
o                在文件管理器中打开选中的目录（选中文件时打开其所在目录）
y                将选中的路径复制到剪贴板
@a/@b/@c         将选中的路径存入寄存器 A/B/C
:                打开命令面板
/                搜索文件树
H                命令历史
Ctrl-r           最近命令
R                重新加载 commands.conf
?                帮助
Ctrl-g           退出（Lattice 拥有会话时关闭会话）
```

在文件树中，单独的 `q` 被有意禁用：`q` 太容易误按，因此 `Ctrl-g` 是明确的退出键。

## 命令面板与历史

```text
Enter            发送选中的命令；带参数的命令会先打开表单
p                预览选中的命令
Esc              离开当前列表/表单
/                搜索命令
Alt-Up/Down      在命令面板顺序中移动命令
Ctrl-t           将选中的命令固定到顶部
D                禁用选中的命令（输入 y 确认）
@name            插入命令骨架但不执行
R                重新加载 commands.conf
```

名称以 `@` 开头的命令是仅插入的。Lattice 会把它粘贴到执行器中而不按 Enter，并把焦点移到那里。这是防止误提交的保护，不是沙箱：用户仍然可以按 Enter，而不带 `@` 的命令在按 Enter 发送时仍会运行。原始占位符 `[{NAME}]` 也会强制进入仅插入模式。确切的信任模型见[安全与信任](security.md)。

## tmux 前缀绑定

Lattice 保留正常的 tmux 前缀，因此以下组合以 `Ctrl-b` 开头，在任意窗格都可用：

```text
Ctrl-b a/b/c     将系统剪贴板存入寄存器 A/B/C
Ctrl-b v        仅刷新剪贴板状态预览
Ctrl-b e        以 file[:line] 或目录形式打开 tmux 缓冲区
Ctrl-b z        缩放窗格（要求确认）
Ctrl-b x        关闭窗格；对 TUI 和执行器受保护
Ctrl-b d        分离；会话保留
```

`Ctrl-b c` 被覆盖为存入寄存器 C。该绑定是服务器范围的，退出时不会恢复，因此它会一直保留，直到运行 `tmux bind -T prefix c new-window` 或重启 tmux 服务器。[tmux 集成](tmux.md)页面列出了其他持久性的 tmux 更改。

## 为什么按键是这样

- 同时接受 `j/k` 和方向键，使文件树和命令面板既适合 vi 习惯也适合终端导航习惯。`Home`/`End` 和 `Ctrl-n/p` 覆盖了另一种常见导航方式。
- `Ctrl-b` 保留为 tmux 前缀。Lattice 不引入第二个前缀；它为寄存器、编辑器打开程序、缩放和受保护的关闭添加了几个前缀绑定，并记录了它覆盖的 tmux 绑定。
- `Enter` 发送选中的普通命令；`p` 先打开预览。`@` 命令和原始占位符会被插入以供检查，而不是直接发送。
- `@` 在 UI 中标记两个“附加内容”操作：文件树中的寄存器目标，以及命令面板中的仅插入命令骨架。
- 单独的 `q` 在文件树中被禁用，因为它很容易导致误退出；`Ctrl-g` 是帮助浮层中显示的明确关闭键。tmux 自己的分离和终止绑定仍然有效。

## 在哪里修改

没有单独的键位映射文件。按键在源代码中实现，并在帮助浮层中记录：

```text
src/lattice_bash/ui/event.sh     TUI 按键处理函数
src/lattice_bash/ui/render.sh    帮助浮层和页脚文本
src/lattice_bash/cmd/tmux.sh     tmux 前缀和鼠标绑定
src/lattice_bash/config/commands.conf
                                  内置命令和 @ 骨架
```

`event.sh` 中的主要处理函数是 `lattice_handle_tree_key`、`lattice_handle_commands_key`、`lattice_handle_history_key`、`lattice_handle_form_key` 和 `lattice_handle_key`。tmux 前缀和鼠标绑定由 `lattice_tmux_mouse_on` 安装。

修改按键时，请更新 `lattice_render_help` 中对应的一行（如果页脚提到该按键，也要更新页脚），这样按 `?` 时仍会显示真实情况。更改 TUI 或 tmux 绑定后，请重启 Lattice 会话；`R` 只重新加载命令。在 `commands.user.conf` 中定义 `@` 命令只改变命令面板的仅插入行为，不改变键位映射。

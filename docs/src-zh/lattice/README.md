# Lattice

Lattice 是一个 tmux 工作台，把文件树、命令面板和 Bash shell 放在同一个会话中。它面向的是那种你几乎记得住的命令：保存一次，之后找到它，添加文件或目录上下文，再把它发送到正确的窗格。

![真实项目目录中的 Lattice 命令面板和执行器](../../images/lattice_2.png)

## 它不是什么

Lattice 不是完整的终端模拟器，不是带预览的文件管理器，也不是插件平台。文件树用于为命令提供上下文和插入路径。执行器是由 Lattice 启动、使用自己的 rc 文件的 Bash shell。

## 本指南中的词语

| 词语 | 含义 |
|---|---|
| 命令 | 显示在命令面板中的 shell 命令 |
| 命令面板 | 命令列表；按 `:` 打开 |
| 文件树 | 左侧包含文件和目录的窗格 |
| 执行器 | 右侧窗格，用于运行命令的 Bash shell |
| 占位符 | `{{WB_DIR}}` 或类似内容；Lattice 会填入 |
| 参数 | 发送前在表单中输入的值 |
| 寄存器 | 保存的字符串，`WB_A`、`WB_B` 或 `WB_C` |
| 剪贴板 | 系统复制/粘贴区域 |
| 骨架 | 名称以 `@` 开头的命令；只插入，不运行 |
| 仅插入 | 粘贴以供检查；由你按 Enter |
| 说明快照 | 按 `p` 显示的简短帮助文本；不会被执行 |
| 范围 | 显示在命令列表中的标签；不改变实际运行的内容 |
| 目标 | 接收命令的窗格；通常是执行器 |

## 环境要求

```text
Bash 4.4.23+（推荐 Bash 5+）
tmux
GNU findutils（支持 -printf 的 find）
UTF-8 终端
```

在 macOS 上，安装 GNU findutils（`brew install findutils`），并确保 Lattice 运行的 `find` 命令支持 `-printf`。

Lattice 不需要 `gobolt`。

## 试用 Lattice

从仓库根目录运行：

```bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

Lattice 会创建一个 tmux 会话，左侧窗格包含文件树和命令面板，右侧窗格是 Bash 执行器。执行器是一个使用自己的 rc 文件启动的新 Bash 进程。它不会读取 `~/.bashrc`。从交互式 shell 启动 Lattice 不会把该 shell 的别名、函数、shell 选项或未导出的变量带入执行器。

要在执行器中使用自己的 shell 启动设置，请创建自定义 rc，并让 `LATTICE_EXECUTOR_RC` 指向它；见[配置](configuration.md#executor-startup)。默认执行器 rc 有意保持最小：提示符、括号粘贴和 `eg` 辅助脚本。

## 前五分钟

```text
:        (命令面板) 打开命令面板
/        (命令面板) 在命令面板中搜索命令
Enter    (命令面板) 发送选中的命令
@name    (命令面板) 插入命令骨架但不运行
@a/@b/@c (文件树) 把选中的文件树路径存入寄存器 A / B / C
Ctrl-t   把选中的命令固定到顶部
R        重新加载命令列表
p        预览选中的命令（或右键单击）
Ctrl-g   退出（Lattice 拥有会话时关闭会话）
```

完整的按键列表、这些绑定的原因，以及需要编辑的源文件，见[按键绑定](keybindings.md)。

文件树当前打开的目录可通过 `{{WB_DIR}}` 使用。选中的文件（如果有）是 `{{WB_FILE}}`；选中目录时它为空。寄存器 `{{WB_A}}`、`{{WB_B}}`、`{{WB_C}}` 以及当前剪贴板 `{{WB_CLIP}}` 也可用。选中子目录不会改变 `{{WB_DIR}}`，除非你进入该目录。

要填充寄存器，在文件树中选中文件或目录，然后按 `@`，再按 `a`、`b` 或 `c`。要从系统剪贴板填充，在任意窗格按 `Ctrl-b`，然后按 `a`、`b` 或 `c`。确切步骤和示例见[寄存器与剪贴板](registers.md)。

管道骨架是命令面板的一等公民。在执行器中输入管道的左侧部分，切换到 TUI，然后插入 `@grep`、`@awk`、`@sort` 或其他片段。片段是仅插入的，因此按 Enter 前请检查完成的管道。见[管道骨架](pipelines.md)。

## 演示

![Lattice 文件树导航](../../images/demos/lattice-tree-navigation.gif)

![Lattice 命令面板搜索](../../images/demos/lattice-palette-search.gif)

![Lattice 参数表单](../../images/demos/lattice-parameter-form.gif)

## 指南

- [试用 Lattice 与 tmux 布局](start.md)
- [按键绑定及其修改位置](keybindings.md)
- [命令面板](palette.md)
- [文件树](tree.md)
- [打开文件与编辑器](editors.md)
- [定义命令](commands.md)
- [命令类型与示例](builtin-commands.md)
- [管道骨架](pipelines.md)
- [参数与占位符](parameters.md)
- [最近命令与历史](history.md)
- [寄存器与剪贴板](registers.md)
- [配置](configuration.md)
- [安全与信任](security.md)
- [tmux 集成](tmux.md)
- [故障排查](troubleshooting.md)

仓库还在 [`src/lattice_bash/DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/src/lattice_bash/DEVELOP.md) 中保留了实现说明。

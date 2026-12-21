[English](README.md) | 简体中文

# lattice_bash

一个用 Bash 写的小型 tmux 工作台：左侧是文件树和命令面板，右侧是普通的交互式
shell。

[📚 Lattice 文档（英文）](https://qindapao.github.io/qq_bash/lattice/)

## 启动

需要 Bash 4.4.23+（推荐 Bash 5+）和 `tmux`。

```bash
cd /path/to/qq_bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

启动后是两个窗格：

```text
左侧：文件树 + 命令面板
右侧：执行器 shell
```

## 常用按键

```text
:        打开命令面板
/        搜索命令
Enter    发送选中的命令（带参数的命令会先打开表单）
@...     只插入命令骨架，不执行
Ctrl-t   将选中的命令固定到顶部
R        重新加载命令列表
Ctrl-g   退出（Lattice 拥有会话时关闭会话）
```

文件树提供 `{{WB_DIR}}` 和 `{{WB_FILE}}`。寄存器 `{{WB_A}}`、`{{WB_B}}`、
`{{WB_C}}` 以及剪贴板 `{{WB_CLIP}}` 也可用于命令。

完整说明请读 mdBook 文档；开发架构、取舍和实现细节见 [`DEVELOP_CN.md`](DEVELOP_CN.md)。

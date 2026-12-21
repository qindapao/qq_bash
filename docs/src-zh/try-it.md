# 试用 qq_bash

源码副本和环境要求都就绪后，从你最感兴趣的部分开始。

<a id="try-lattice"></a>

## 试用 Lattice

在仓库根目录下运行：

```bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

Lattice 会启动一个 tmux 会话，左侧是文件树和命令面板，右侧是普通的 Bash 执行器。命令面板是首先要尝试的部分：把你已经在反复输入的命令存起来，然后从文件树中添加文件或目录上下文。

工作台内的常用按键：

```text
:        打开命令面板
/        搜索命令
Enter    发送选中的命令（带参数的命令会先打开表单）
@name    （命令面板）仅插入命令骨架，不执行
@a/@b/@c （文件树）将选中的树路径存入寄存器 A / B / C
Ctrl-t   将选中的命令固定到顶部
R        重新加载命令列表
p        预览选中的命令
Ctrl-g   退出 Lattice（Lattice 拥有会话时关闭会话）
```

完整的按键列表、这些绑定背后的原因以及需要编辑的源文件，都在[按键绑定](lattice/keybindings.md)中。

配置、tmux 集成和安全模型见 [Lattice 用户指南](lattice/README.md)。

<a id="try-strafe_bash"></a>

## 试用 strafe_bash

```bash
./src/strafe_bash/strafe_bash.sh
```

游戏面向真实终端设计。用 `1`-`4` 选择飞机，然后按 Enter 或 Space 开始。按 `Q` 退出。运行 `./src/strafe_bash/strafe_bash.sh -h` 查看选项和操作方式。

## 后续步骤

- [Lattice 用户指南](lattice/README.md)
- [管道骨架](lattice/pipelines.md)
- [Bash 库指南](library/README.md)
- 仓库中关于架构、性能和测试细节的开发者文档。

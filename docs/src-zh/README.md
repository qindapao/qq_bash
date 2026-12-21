# qq_bash

**一个 tmux 工作台、一个纯 Bash 工具包，以及一个 ASCII 射击游戏——全部用 Bash 写成。**

![Lattice 在真实项目目录中运行](../images/lattice_2.png)

如果你已经在 tmux 中工作、整天输入 shell 命令，并且总是忘记某个每月才用一次的命令的确切选项，那就从 **Lattice** 开始。它把文件树、可搜索的命令面板和普通的 Bash 执行器放进同一个会话。把命令保存一次，之后随时找到它，补上所需的路径或寄存器，检查结果，然后发送。

`qq_bash` 也是构建 Lattice 所基于的库（`bashlib`：`x` 树、`xo` 对象系统、字符串、数组等），再加上 `strafe_bash`——一个用作该库压力测试的 ASCII 弹幕射击游戏。没有 Node、Python 或游戏运行时；所有内容都以 Bash 实现。

## 试一试

- [安装](installation.md)——没有软件包安装器；克隆仓库并检查环境要求。
- [试用 Lattice](try-it.md#try-lattice)——启动工作台。
- [试用 strafe_bash](try-it.md#try-strafe_bash)——启动游戏。
- [Lattice 用户指南](lattice/README.md)——工作台的功能以及如何操作它。
- [strafe_bash 用户指南](strafe_bash/README.md)——操作与玩法。
- [Bash 库指南](library/README.md)——`x`、`xo` 与实用模块。

## 这个仓库里有什么？

- **lattice_bash**——一个带有文件树、命令面板和执行器窗格的 tmux 工作台。
- **strafe_bash**——一个用于检验该库的 ASCII 弹幕射击游戏。
- **bashlib**——可复用的 shell 辅助函数，包括 `x` 树和 `xo` 对象系统。

你应当了解基本的 Bash 以及如何使用终端。每份指南会解释其余内容。本项目不是通用桌面环境，也不能替代你现有的 shell。

仓库根目录的 [README](https://github.com/qindapao/qq_bash) 保持简短。面向开发者的材料位于仓库的 `DEVELOP.md` 和 `CONSTITUTION.md` 文件中。

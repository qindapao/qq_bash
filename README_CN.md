[English](README.md) | 简体中文

# qq_bash

**一个纯 Bash 的工具集，一个 ASCII 弹幕射击游戏，以及 Lattice tmux 工作台。**

[📚 中文文档](https://qindapao.github.io/qq_bash/zh/) | [English](https://qindapao.github.io/qq_bash/en/)

![Lattice 工作台](docs/images/lattice_2.png)

![strafe_bash 游戏画面](docs/images/strafe_bash.gif)

`qq_bash` 包含一个小型标准库、一个对象系统、一棵 `x` 树，以及用它们构建的两个应用。
全部代码都是 Bash，不依赖 Node、Python 或游戏运行时。

```bash
./src/strafe_bash/strafe_bash.sh --help       # 游戏选项和控制
./src/strafe_bash/strafe_bash.sh              # 开始游戏
./src/lattice_bash/lattice.sh --root "$PWD"   # tmux 工作台
```

Lattice 需要 `tmux`；游戏需要真实终端。

## 文档

用户手册按组件分章：

- [Lattice](https://qindapao.github.io/qq_bash/zh/lattice/)：文件树、命令面板、参数、寄存器、历史、配置和安全
- [strafe_bash](https://qindapao.github.io/qq_bash/zh/strafe_bash/)：操作、飞机、武器、Boss、存档和终端说明
- [Bash 库](https://qindapao.github.io/qq_bash/zh/library/)：`x`、`xo`、字符串、数组、locale 和测试
- [安装](https://qindapao.github.io/qq_bash/zh/installation.html)：没有安装包，克隆后检查依赖
- [试一试 qq_bash](https://qindapao.github.io/qq_bash/zh/try-it.html)：启动 Lattice 或游戏

开发者架构和约定见 [DEVELOP_CN.md](DEVELOP_CN.md) 和 [CONSTITUTION.md](CONSTITUTION.md)。

## 构建文档

运行环境不依赖 Node；文档构建使用 mdBook 和 Pagefind。要在本地预览并搜索，执行：

```bash
bash docs/serve.sh
```

脚本会构建两本书、运行 Pagefind，并通过 HTTP 提供 `docs/`。底层构建步骤如下：

```bash
bash docs/build.sh
npx --yes pagefind@1.6.0 --site docs
```

第一条命令构建 `docs/en/` 和 `docs/zh/`。第二条命令在 `docs/pagefind/` 下生成
Pagefind 搜索包。GitHub Pages workflow 会自动执行这两步。

## 包含内容

| 模块 | 作用 |
|---|---|
| **`xo`** | 类模板、继承、Mixin、对象池和方法分派 |
| **`x`** | 内存中的类 JSON 树：对象、数组、路径、遍历和 JSON |
| **`strafe_bash`** | ASCII 射击游戏：飞机、Boss、武器、掉落和存档 |
| **`lattice_bash`** | tmux TUI 工作台：文件树和命令面板 |
| **`str` / `array` / `float` / `var`** | UTF-8 感知的 shell 工具 |

## 环境要求

- Bash 4.4.23 或更高；Bash 5+ 是受支持的性能目标。
- UTF-8 locale 和支持 ANSI 颜色的终端。
- Lattice 需要 `tmux`。
- Lattice 的文件树需要 GNU findutils（支持 `-printf` 的 `find`）。
- `gobolt` 是可选的，仅在 `x` 的 JSON 辅助函数和 JSON 测试中需要。
  见 [common_tool](https://github.com/qindapao/common_tool)。

## 设计原则

`qq_bash` 刻意不是一门语言、编译器或隐藏 Bash 的运行时。对象就是关联数组，
方法就是函数，生命周期显式管理。完整约定见开发者文档。

## 许可证

MIT License。Copyright (c) 2026 qindapao。见 [LICENSE](LICENSE)。

## 链接

- 项目：<https://github.com/qindapao/qq_bash>
- 文档：<https://qindapao.github.io/qq_bash/zh/>
- 作者：**qindapao** — <https://github.com/qindapao>

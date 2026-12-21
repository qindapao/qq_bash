# 安装

qq_bash **没有安装步骤**：没有软件包，没有安装程序，也不需要构建。它是一份源码副本，直接从你克隆的目录运行。

## 环境要求

```text
Bash 4.4.23+（推荐 Bash 5+）
tmux（用于 Lattice）
GNU findutils（支持 -printf 的 find，用于 Lattice 的文件树）
UTF-8 终端
```

使用操作系统的包管理器安装缺少的工具。在 macOS 上，用 `brew install findutils` 安装 GNU findutils，并确保 Lattice 运行的 `find` 命令支持 `-printf`。如果你使用非系统自带的 Bash，请确保由它来运行 `lattice.sh`。

`gobolt` 是可选的；只有 `x` 的 JSON 辅助函数及其测试需要它。参见 [common_tool](https://github.com/qindapao/common_tool)。`jq` 也是可选的，只有 `@jq` 管道骨架会用到它。

## 获取源码

```bash
git clone https://github.com/qindapao/qq_bash.git
cd qq_bash
```

无需将任何文件复制到 `PATH`、`~/.local` 或系统目录。直接从源码副本运行启动器即可。

## 检查 shell

```bash
bash --version      # 4.4.23 or newer
tmux -V             # required for Lattice
find --version      # GNU findutils, required for Lattice's tree
```

## 下一步

- 要使用工作台，请继续阅读[试用 Lattice](try-it.md#try-lattice)。
- 要直接使用库，请参见 [Bash 库指南](library/README.md)。

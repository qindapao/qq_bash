# 配置与可移植状态

Lattice 默认将用户数据保存在仓库之外：

```text
~/.lattice/
├── commands.user.conf
├── commands.disabled
├── command-order.tsv
├── history.tsv
├── env.conf
├── env.d/
│   └── <machine-id>.conf
├── wb-register-A
├── wb-register-B
├── wb-register-C
└── wb-clip
```

默认情况下，基础命令列表从仓库加载：`src/lattice_bash/config/commands.conf`。它不会自动复制到 `~/.lattice`。请在 `commands.user.conf` 中添加命令。如果将 `LATTICE_CONFIG` 设置为自定义文件，请先将基础文件复制到该位置；如果该文件缺失，Lattice 只会加载一个回退命令 `list directory`。

使用 `--machine-id` 输出本机的 ID 以及 Lattice 将使用的路径：

```bash
./src/lattice_bash/lattice.sh --machine-id
```

`commands.user.conf` 保存你的新增和覆盖内容，`commands.disabled` 保存已禁用的命令名，`command-order.tsv` 保存命令面板的顺序。仓库中的 `config/commands.user.example.conf` 是一个完整的带注释示例，但不会自动加载。请将其复制为 `commands.user.conf`，或将其作为编写自己文件的参考。

## 环境文件

`env.conf` 由所有机器共享。`env.d/<machine-id>.conf` 仅适用于对应机器。两者都是你信任的 Bash 文件；Lattice 会在启动时读取它们。

典型的机器配置值：

```bash
LATTICE_EDITOR=gvim
# Optional: only when the editor needs non-default arguments.
LATTICE_OPEN_CMD='gvim --remote-silent'
```

如果未设置 `LATTICE_EDITOR`，Lattice 会依次尝试 `vim`、`vim.exe`、`gvim` 和 `gvim.exe`。除非显式设置，否则 `LATTICE_OPEN_CMD` 会根据所选编辑器推导；只有 `gvim`/`gvim.exe` 会附加 `--remote-silent`。关于文件树与执行器的差异，请参阅[打开文件与编辑器](editors.md)。

如果编辑器不在 `PATH` 中，请使用绝对路径；否则可使用命令名按常规方式从 `PATH` 查找。不要覆盖 `PATH`；请改为在开头或末尾添加：

```bash
export PATH="/your/tools:$PATH"
```

## 哪些设置优先

如果同一设置出现在多个位置，则以下列表中靠前者优先：

```text
显式环境变量
机器专属的 env.d 文件
共享的 env.conf
内置默认值
```

常见设置包括：

```text
LATTICE_STATE_DIR       用户状态目录
LATTICE_CONFIG          基础命令文件
LATTICE_USER_COMMANDS_FILE  用户命令文件
LATTICE_HISTORY_LIMIT   历史记录条目上限，默认 512
LATTICE_EDITOR          打开文件时使用的编辑器可执行文件
LATTICE_OPEN_CMD        文件树编辑器启动器命令
LATTICE_MACHINE_ID      覆盖检测到的机器 ID
```

## 便携式 USB 布局

便携式启动器可以将 `LATTICE_STATE_DIR` 和 `LATTICE_CONFIG` 指向 U 盘。新的 `LATTICE_CONFIG` 路径下必须存在基础文件；请先复制一次。使用内联环境变量赋值，使其仅对 Lattice 生效：

```bash
cp /path/to/qq_bash/src/lattice_bash/config/commands.conf \
   "$usb/.lattice/commands.conf"

LATTICE_STATE_DIR="$usb/.lattice" \
LATTICE_CONFIG="$usb/.lattice/commands.conf" \
    /path/to/qq_bash/src/lattice_bash/lattice.sh \
    --root "$root" --session "lattice-$(date +%s)"
```

## 编辑命令

```bash
$EDITOR ~/.lattice/commands.user.conf
```

然后在命令面板中按 `R`，或重启 Lattice。面板内没有添加表单。可选的 `src/lattice_bash/config/commands.user.example.conf` 是一个完整的带注释示例，不会自动加载。

## 机器 ID

机器 ID 在 `/etc/machine-id` 可用时从中推导，否则根据 Windows 机器 GUID 或主机名推导。它不会缓存在可移植状态目录中，因为该目录可能在不同机器之间共享。

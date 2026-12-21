# 数据、二进制和快照

## 数据类（`data.sh`）

`data.sh` 提供不是 `xo` 对象的轻量级容器。句柄是一个全局 Bash 变量，具有以下四种类型之一：

```text
ARR     索引数组
ASSOC   关联数组
DTREE   根为对象的 x 树
ATREE   根为数组的 x 树
```

创建句柄并从 `REPLY` 读取它：

```bash
xo_data_born_arr; handle=$REPLY
xo_data_born_assoc
xo_data_born_dtree
xo_data_born_atree

xo_data_is_live "$handle"
xo_data_type "$handle"; printf '%s\n' "$REPLY"
xo_data_bury "$handle"
```

一个句柄只有一个拥有者。不要将数据类句柄放入另一个数据类容器中，也不要直接 unset 句柄；拥有者必须调用 `xo_data_bury`。`xo_data_clear` 清除所有存活的数据类，适用于测试或关闭流程。

## 二进制（`binary.sh`）

`binary_save FILE` 读取一个小型常规文件，并将 `\xHH` 编码的 ASCII 字符串放入 `REPLY`。`binary_recover SEQUENCE DESTINATION` 将其写回。

```bash
binary_save ./icon.bin; binary_recover "$REPLY" ./copy.bin
```

这适用于你不想使用外部编码器时的小型数据；它不是处理大文件时 base64 的替代品。`binary_recover` 只保证解码 `binary_save` 的输出，而不保证能解码任意转义序列。

## 快照（`xoe.sh`）

`xoe.sh` 是可选的，它添加 `xo_save` / `xo_load`。在保存或加载之前，先 source 类文件并运行 `xo_init`：

```bash
. ./src/bashlib/xoe.sh
xo_save ./snapshot
xo_load ./snapshot
```

默认目录是 `./xo_save`。类可以实现 `save_state` 和 `load_state`；也可以向这两个函数传入具名用户钩子。快照存储运行时数据，而不是类代码或函数。如果快照包含数据类，请在 `xo_load` 之前 source `data.sh`。

`xo_load` 在恢复前清除当前运行时，且不是原子操作，也不具备回滚安全性。请在全新的 shell 中或 `xo_init` 之后使用它，不要将其用作热重载。`xo_save_declare` 和 `xo_load_declare` 是用于额外文件的钩子辅助函数。

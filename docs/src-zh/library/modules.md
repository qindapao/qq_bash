# 数据、二进制、快照与语法

本页介绍支持性模块。字符串、数组、变量和浮点相关内容见 [utilities.md](utilities.md)。`x` 和 `xo` 系统各有自己的页面：[`x` 树](x/README.md) 和 [`xo` 对象系统](xo/README.md)。

这些辅助函数通常通过 `REPLY`、调用方命名的变量或退出状态报告结果；通用调用约定见 [Bash 库](README.md)。每个示例都包含一个可运行的 `bash` 代码块，以及同一组命令的 `console` 记录。以 `$` 开头的记录行是命令；以 `>` 开头的行续接上一条命令。通过 `REPLY` 返回结果、修改数组或写入文件的调用本身都不打印任何内容，因此需要显示结果的示例会在调用后使用 `printf`、`declare -p` 或比较命令。示例假定当前目录为仓库根目录。

## 语法与诊断（`grammar.sh`）

`grammar.sh` 会由其他模块加载，也可以直接 source。加载它会在当前 shell 中产生以下副作用：

- 设置 `shopt -s globasciiranges`。
- 构建只读关联数组 `BASH_GRAMMAR`，并将一张 `BASH_GRAMMAR:` 表打印到 stdout。
- 调用 `grammar_set_locale`。

表中的值是特性标志：`1` 表示当前运行的 Bash 支持该特性，`0` 表示不支持。当前的键有：

| 键 | 含义 |
|---|---|
| `current_shell_process_replace` | `${ command; }` 当前 shell 进程替换（Bash 5.3+） |
| `at_K_var_substitution` | `${var@K}` 变量替换（Bash 5.1+） |
| `at_k_var_substitution` | `${var@k}` 变量替换（Bash 5.2+） |
| `patsub_replacement` | 支持 `patsub_replacement` shell 选项 |
| `compgen_v` | `compgen -V` 数组导出（Bash 5.3+） |

随着支持的特性增加，键集合和表格顺序可能会变化。若加载时不希望打印这张表，请重定向 source 命令的 stdout；locale 和错误消息仍会写入 stderr。下面这个块有意保持静默：

```bash
. ./src/bashlib/grammar.sh >/dev/null
```

### `grammar_set_locale`

不接受参数。它读取当前的 locale 环境，不设置 `REPLY`。

- 如果 `LC_ALL` 非空，它会将带有标签和调用栈的 `LOCALE OVERRIDE DETECTED` 警告打印到 stderr，保持 locale 设置不变，并返回 0。
- 否则，它导出 `LC_COLLATE=C`。如果 Bash 没有把 `中` 识别为一个字符，它会探测已安装的 UTF-8 locale，并将 `LC_CTYPE` 导出为其中一个可用的 locale。如果一个都找不到，则发出警告并返回 0。

即使只发出警告，该函数也返回 0。`grammar.sh` 在加载时会调用它；只有在你自行修改 locale 环境变量之后，才需要再次调用。

```bash
unset LC_ALL LANG
export LC_CTYPE=C
. ./src/bashlib/grammar.sh >/dev/null
grammar_set_locale
printf 'LC_COLLATE=%s LC_CTYPE=%s\n' "$LC_COLLATE" "$LC_CTYPE"
```

```console
$ unset LC_ALL LANG
$ export LC_CTYPE=C
$ . ./src/bashlib/grammar.sh >/dev/null
$ grammar_set_locale
$ printf 'LC_COLLATE=%s LC_CTYPE=%s\n' "$LC_COLLATE" "$LC_CTYPE"
LC_COLLATE=C LC_CTYPE=C.UTF8
```

选中的 UTF-8 locale 名称取决于已安装的 locale（这些示例使用的系统选择了 `C.UTF8`）。

### `grammar_detect`

不接受参数，并打印 `BASH_GRAMMAR` 表。`grammar.sh` 在加载时会运行它，随后将 `BASH_GRAMMAR` 设为只读。加载后不要再调用它；向只读表赋值会失败。请使用 `BASH_GRAMMAR` 数组查看检测到的特性。

### `die TAG MESSAGE ...`

将 `[TAG] MESSAGE ...` 以及包含函数名和源码位置的 `Call stack:` 块打印到 stderr。它不写入 `REPLY`，并返回最后一次写入的状态（通常为 0）；它不会退出 shell。库的调用方把它用作诊断信息，然后返回自己的错误状态。若要在测试中只显示其第一行：

```bash
. ./src/bashlib/grammar.sh >/dev/null
die DEMO 'something failed' 2>&1 | head -n 1
```

```console
$ . ./src/bashlib/grammar.sh >/dev/null
$ die DEMO 'something failed' 2>&1 | head -n 1
[DEMO] something failed
```

## 数据类（`data.sh`）

`data.sh` 提供不是 `xo` 对象的轻量级容器。句柄是一个全局 Bash 变量，具有以下四种类型之一：

```text
ARR     indexed array
ASSOC   associative array
DTREE   x tree with an object root
ATREE   x tree with an array root
```

句柄命名为 `ARR_1`、`ASSOC_2`、`DTREE_3` 等。序号由所有类型共享，销毁句柄或调用 `xo_data_clear` 都不会将其重置。不要创建使用这些名称的变量。句柄是普通的 shell 变量：可以直接使用，也可以通过 `declare -n ref="$handle"` 这样的命名引用使用。树句柄会传给常规的 `x` 函数；参见 [`x` 树](x/README.md)。

### `xo_data_born KIND`

创建一个类型为 `ARR`、`ASSOC`、`DTREE` 或 `ATREE` 的数据类。将新句柄写入 `REPLY`；返回 0，类型未知或句柄冲突时返回 1（诊断信息会打印到 stderr）。四个便捷包装函数不接受参数，并会传入对应的类型：`xo_data_born_arr`、`xo_data_born_assoc`、`xo_data_born_dtree` 和 `xo_data_born_atree`。

### `xo_data_born_arr`、`xo_data_born_assoc`、`xo_data_born_dtree`、`xo_data_born_atree`

不接受参数。每个函数都是对应 `xo_data_born KIND` 的快捷方式。将句柄写入 `REPLY`；成功时返回 0，失败时返回 1。对于 `DTREE` 和 `ATREE`，得到的句柄是一个已初始化的 `x` 树根。

### `xo_data_bury HANDLE`

销毁一个存活的数据类，并 unset 其句柄变量。成功时返回 0，句柄未知时返回 1（诊断信息写入 stderr）。它不写入 `REPLY`。一个句柄只能被销毁一次；重复销毁会失败。

### `xo_data_is_live HANDLE`

当 `HANDLE` 存活时返回 0，否则返回 1。它不写入 `REPLY`；请使用状态，而不是 `REPLY` 的旧值。

### `xo_data_type HANDLE`

当句柄存活时，将 `ARR`、`ASSOC`、`DTREE` 或 `ATREE` 写入 `REPLY` 并返回 0。对于未知或已销毁的句柄，写入空的 `REPLY` 并返回 1。

### 所有权约定

一个句柄只有唯一的拥有者。不要将数据类句柄放入另一个数据类容器中，也不要直接 unset 句柄变量；拥有者必须调用 `xo_data_bury`。`xo_data_clear` 会移除所有存活的数据类，适用于测试或关闭流程，不适合频繁执行的路径。

### `xo_data_clear`

不接受参数。unset 所有存活的数据类变量并清空池；返回 0。它不设置 `REPLY`。

### 数据类示例

一个基本索引数组、它的类型及其生命周期：

```bash
. ./src/bashlib/data.sh >/dev/null
xo_data_born ARR
handle=$REPLY
printf 'handle=%s\n' "$handle"
declare -n fields=$handle
fields=(a b)
printf 'values=%s\n' "${fields[*]}"
xo_data_type "$handle"
printf 'type=%s\n' "$REPLY"
xo_data_bury "$handle"
xo_data_is_live "$handle"; printf 'live rc=%s\n' "$?"
```

```console
$ . ./src/bashlib/data.sh >/dev/null
$ xo_data_born ARR
$ handle=$REPLY
$ printf 'handle=%s\n' "$handle"
handle=ARR_1
$ declare -n fields=$handle
$ fields=(a b)
$ printf 'values=%s\n' "${fields[*]}"
values=a b
$ xo_data_type "$handle"
$ printf 'type=%s\n' "$REPLY"
type=ARR
$ xo_data_bury "$handle"
$ xo_data_is_live "$handle"; printf 'live rc=%s\n' "$?"
live rc=1
```

树句柄使用 `x` API，路径为 `{key}$X` 和 `[index]$X`：

```bash
. ./src/bashlib/data.sh >/dev/null
xo_data_born_dtree
tree=$REPLY
printf 'tree=%s\n' "$tree"
x_insert "$tree" "{a}$X" one
x_get_leaf "$tree" "{a}$X"
printf '%s\n' "$REPLY"
xo_data_born_atree
arr_tree=$REPLY
printf 'arr_tree=%s\n' "$arr_tree"
x_insert "$arr_tree" "[0]$X" zero
x_get_leaf "$arr_tree" "[0]$X"
printf '%s\n' "$REPLY"
```

```console
$ . ./src/bashlib/data.sh >/dev/null
$ xo_data_born_dtree
$ tree=$REPLY
$ printf 'tree=%s\n' "$tree"
tree=DTREE_1
$ x_insert "$tree" "{a}$X" one
$ x_get_leaf "$tree" "{a}$X"
$ printf '%s\n' "$REPLY"
one
$ xo_data_born_atree
$ arr_tree=$REPLY
$ printf 'arr_tree=%s\n' "$arr_tree"
arr_tree=ATREE_2
$ x_insert "$arr_tree" "[0]$X" zero
$ x_get_leaf "$arr_tree" "[0]$X"
$ printf '%s\n' "$REPLY"
zero
```

`xo_data_clear` 会移除所有句柄：

```bash
. ./src/bashlib/data.sh >/dev/null
xo_data_born_arr
xo_data_born_assoc
xo_data_clear
xo_data_is_live ARR_1; printf 'ARR_1 live rc=%s\n' "$?"
```

```console
$ . ./src/bashlib/data.sh >/dev/null
$ xo_data_born_arr
$ xo_data_born_assoc
$ xo_data_clear
$ xo_data_is_live ARR_1; printf 'ARR_1 live rc=%s\n' "$?"
ARR_1 live rc=1
```

## 二进制（`binary.sh`）

`binary_save` 读取一个小型常规文件，并将 `\xHH` 编码的 ASCII 字符串放入 `REPLY`，因此每个字节占用四个字符（例如字节 `0x41` 会变成 `\x41`）。`binary_recover` 将该序列写回为字节。NUL 字节以及 `0x00`–`0xff` 的所有字节都可以往返。

### `binary_save FILE`

`FILE` 必须是一个可读的常规文件。将编码后的序列写入 `REPLY`；成功时返回 0；文件不存在、不可读或不是常规文件时返回 1（目录、FIFO 或设备都会被拒绝）。空文件是有效的，会得到空的 `REPLY`。

### `binary_recover SEQUENCE DESTINATION`

将解码后的字节写入 `DESTINATION`，创建或截断该文件。返回底层 `printf` 写入的状态：成功时为 0，目标无法打开或写入时为非零。它不写入 `REPLY`。

这适用于你不想使用外部编码器时处理小型数据；它不是处理大文件时 base64 的替代品。编码使用 Bash 循环，并需要一个大小为文件大小四倍的变量，因此处理大型二进制文件时请使用 `base64`、`xxd` 或文件流。`binary_recover` 只承诺解码 `binary_save` 产生的输出；它会把字符串传给 `printf '%b'`，而后者还会解释其他转义（例如 `\c` 会截断输出），因此不要把它当作处理不受信任输入的通用解码器。

```bash
. ./src/bashlib/binary.sh >/dev/null
tmp=$(mktemp -d)
printf 'A\0B' > "$tmp/sample.bin"
binary_save "$tmp/sample.bin"
printf 'encoded=%s\n' "$REPLY"
binary_recover "$REPLY" "$tmp/copy.bin"
cmp -s "$tmp/sample.bin" "$tmp/copy.bin"
printf 'same=%s\n' "$?"
rm -rf "$tmp"
```

```console
$ . ./src/bashlib/binary.sh >/dev/null
$ tmp=$(mktemp -d)
$ printf 'A\0B' > "$tmp/sample.bin"
$ binary_save "$tmp/sample.bin"
$ printf 'encoded=%s\n' "$REPLY"
encoded=\x41\x00\x42
$ binary_recover "$REPLY" "$tmp/copy.bin"
$ cmp -s "$tmp/sample.bin" "$tmp/copy.bin"
$ printf 'same=%s\n' "$?"
same=0
$ rm -rf "$tmp"
```

## 快照（`xoe.sh`）

`xoe.sh` 是可选的，它添加 `xo_save` / `xo_load`。它依赖 `xo.sh`，并使用 [`xo` 对象系统](xo/README.md) 中所述的类和对象规则。在保存或加载之前，先 source 类文件并运行 `xo_init`。

快照目录包含：

```text
state.sh          format version and declare -g state
manifest.txt      format version and user-hook order
objects/<obj>/    files written by a class's save_state hook
hooks/<hook>/     files written by a user hook
```

快照存储运行时数据，而不是类代码或函数。

### `xo_save [DIR] [HOOK ...]`

将当前的 `xo` 运行时（如果已加载 `data.sh`，还包括数据类池）保存到快照目录 `DIR`。`DIR` 默认为 `$XO_SAVE_DEFAULT_DIR`（`./xo_save`）；提供用户钩子时，必须先提供 `DIR`，因为第一个参数始终是目录。它要求 `xo_init` 已经运行。不写入 `REPLY`；成功时返回 0，前置条件、目录创建、写入或钩子失败时返回 1。

其余参数是用户钩子函数的名称。每个钩子的调用形式为 `HOOK save ROOT_DIR HOOK_DIR`。保存钩子应当只写入其钩子目录下的文件；它不应当修改运行时状态。遇到未知钩子名，或钩子返回非零值，都会导致 `xo_save` 失败。

### `xo_load [DIR] [HOOK ...]`

恢复快照。必须已经 source 类文件，并且 `xo_init` 必须已经运行；必须按照与 `xo_save` 完全相同的顺序传入相同的用户钩子（空钩子列表必须保持为空）。不写入 `REPLY`；成功时返回 0，版本、清单、钩子或状态校验失败时返回 1。

`xo_load` 会先校验快照头、清单版本和钩子列表。然后清除当前运行时（对象、资源市场和数据类），source `state.sh`，运行用户加载钩子，并调用每个类的加载钩子。清除发生在恢复之前，因此该时间点之后的失败不会恢复先前的运行时：加载不是原子操作，也不具备回滚安全性。请使用全新的 shell，或从 `xo_init` 开始，不要把它当作热重载。

如果快照包含数据类，请在调用 `xo_load` 之前 source `data.sh`。当快照不含数据类时，`xoe` 可以在没有 `data.sh` 的情况下工作。

### 类的保存/加载钩子

类可以注册 `save_state` 和 `load_state` 方法。对每个对象，`xoe` 会调用该类的保存或加载钩子，并传入对象句柄以及该对象在 `objects/<obj>/` 下的目录。保存钩子写入文件；加载钩子恢复这些文件。普通的类方法和继承规则适用，因此当类没有定义自己的钩子时，可以继承父类的钩子。

### `xo_save_declare FILE VAR ...`

将具名全局变量的声明写入 `FILE`，创建或截断该文件。这些声明使用 `declare -g`，并保留变量的类型和值。不存在或只读的变量会被跳过。成功时返回 0，文件无法创建或写入时返回 1。不写入 `REPLY`。

### `xo_load_declare FILE`

对 `FILE` 执行 source 并返回其状态。如果 `FILE` 不存在，它会打印诊断信息并返回 1。该函数会把文件作为 shell 代码执行，因此只应加载由本库或其他可信来源生成的文件。

### 快照示例

保存和恢复对象：

```bash
. ./src/bashlib/xoe.sh >/dev/null

declare -gA TinyObj=(
    ["{CLS}$X"]=Tiny
    ["{SUP}$X"]=Base
    ["{FLT}$X"]=1
    [hp]=1
)
XO_CLASS_FLAT_OBJ_VARS[TinyObj]=1
XO_CLASS_METHODS[Tiny]='print born retire'
Tiny_born () { : ; }
Tiny_retire () { : ; }
Tiny_print () { : ; }

xo_init || exit 1
xo_obj_born_named OBJ_tiny Tiny || exit 1
obj=$REPLY
declare -n self=$obj
self[hp]=42

tmp=$(mktemp -d)
xo_save "$tmp/snap"
self[hp]=99
xo_load "$tmp/snap"
printf 'hp=%s pool=%s\n' "${self[hp]}" "${XO_OBJ_POOL[$obj]}"
rm -rf "$tmp"
```

```console
$ . ./src/bashlib/xoe.sh >/dev/null
$ declare -gA TinyObj=(
>     ["{CLS}$X"]=Tiny
>     ["{SUP}$X"]=Base
>     ["{FLT}$X"]=1
>     [hp]=1
> )
$ XO_CLASS_FLAT_OBJ_VARS[TinyObj]=1
$ XO_CLASS_METHODS[Tiny]='print born retire'
$ Tiny_born () { : ; }
$ Tiny_retire () { : ; }
$ Tiny_print () { : ; }
$ xo_init || exit 1
$ xo_obj_born_named OBJ_tiny Tiny || exit 1
$ obj=$REPLY
$ declare -n self=$obj
$ self[hp]=42
$ tmp=$(mktemp -d)
$ xo_save "$tmp/snap"
$ self[hp]=99
$ xo_load "$tmp/snap"
$ printf 'hp=%s pool=%s\n' "${self[hp]}" "${XO_OBJ_POOL[$obj]}"
hp=42 pool=Tiny
$ rm -rf "$tmp"
```

用户钩子使用声明辅助函数保存和恢复额外的全局变量：

```bash
. ./src/bashlib/xoe.sh >/dev/null
xo_init || exit 1
COUNTER=7
TEXT=hello
my_hook () {
    local mode=$1 root=$2 hook_dir=$3
    case "$mode" in
        save) xo_save_declare "$hook_dir/vars.sh" COUNTER TEXT ;;
        load) xo_load_declare "$hook_dir/vars.sh" ;;
    esac
}
tmp=$(mktemp -d)
xo_save "$tmp/snap" my_hook
COUNTER=99
TEXT=changed
xo_load "$tmp/snap" my_hook
printf 'COUNTER=%s TEXT=%s\n' "$COUNTER" "$TEXT"
rm -rf "$tmp"
```

```console
$ . ./src/bashlib/xoe.sh >/dev/null
$ xo_init || exit 1
$ COUNTER=7
$ TEXT=hello
$ my_hook () {
>     local mode=$1 root=$2 hook_dir=$3
>     case "$mode" in
>         save) xo_save_declare "$hook_dir/vars.sh" COUNTER TEXT ;;
>         load) xo_load_declare "$hook_dir/vars.sh" ;;
>     esac
> }
$ tmp=$(mktemp -d)
$ xo_save "$tmp/snap" my_hook
$ COUNTER=99
$ TEXT=changed
$ xo_load "$tmp/snap" my_hook
$ printf 'COUNTER=%s TEXT=%s\n' "$COUNTER" "$TEXT"
COUNTER=7 TEXT=hello
$ rm -rf "$tmp"
```

声明辅助函数也可以直接使用：

```bash
. ./src/bashlib/xoe.sh >/dev/null
xo_init || exit 1
COUNTER=7
tmp=$(mktemp)
xo_save_declare "$tmp" COUNTER
COUNTER=99
xo_load_declare "$tmp"
printf '%s\n' "$COUNTER"
rm -f "$tmp"
```

```console
$ . ./src/bashlib/xoe.sh >/dev/null
$ xo_init || exit 1
$ COUNTER=7
$ tmp=$(mktemp)
$ xo_save_declare "$tmp" COUNTER
$ COUNTER=99
$ xo_load_declare "$tmp"
$ printf '%s\n' "$COUNTER"
7
$ rm -f "$tmp"
```

## 导入

这些文件会防止被加载两次。每个 shell 中每个模块只 source 一次。`xoe.sh` 是可选的；仅在需要快照时 source 它。除非快照中包含数据类，否则 `data.sh` 对 `xoe.sh` 是可选的。

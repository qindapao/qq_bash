# 对象与生命周期

对象是一个全局关联数组，外加对象池中的一个条目，用来表明它属于哪个类。对象的变量名就是它的**句柄**。句柄是数据：`OBJ_11` 是一个关联数组的名称，而不是指针。

## 句柄与存活状态

对象存活期间，`XO_OBJ_POOL[handle]` 存储类名。使用池测试 `[[ -n "${XO_OBJ_POOL[$obj]+_}" ]]` 来回答“这个句柄是否存活？”。下面的生命周期终端记录会在操作前后打印该状态。

对象池是普通数据，便于调试，但请将其视为只读。不要手动添加、移除或更改条目。`OBJ_` 前缀保留给句柄。句柄失效的两种方式如下：

```text
after xo_obj_bury   the variable and the pool entry are both gone
after xo_obj_fire   the variable is kept for reuse, but the pool entry is gone
```

已回收的对象不再存在于世界中，即使其实体在市场等待时其变量仍然存在。在回收句柄前，请先从你自己的列表中移除该句柄。任何生命周期操作之后，都应检查 `XO_OBJ_POOL`，而不要假设变量存在就表示对象存活。

匿名句柄是 `OBJ_` 后跟一个数字。系统保留 `OBJ_1` 到 `OBJ_10`；用户对象通常从 `OBJ_11` 开始。具名句柄必须匹配 `OBJ_` 后跟一个 ASCII 字母，再接字母、数字或下划线：

```text
OBJ_a       valid
OBJ_a_1     valid
OBJ_1       invalid (the first character after OBJ_ must be a letter)
OBJ__x      invalid
OBJ_a-b     invalid
```

具名句柄还不能已经作为 shell 变量存在，也不能已经是对象池中的对象。

## 创建

```bash
xo_obj_born CLASS [arguments...]
xo_obj_born_named HANDLE CLASS [arguments...]
```

`xo_obj_born` 分配一个新的匿名句柄，将类对象的字段复制到新的关联数组中，在 `XO_OBJ_POOL` 中注册它，并以句柄和额外参数调用 `<Class>_born`。`xo_obj_born_named` 使用调用方选择的句柄做同样的事。两者成功时都通过 `REPLY` 返回句柄。失败时，它们会移除新变量和池条目，将 `REPLY` 留空，并返回失败。

默认的 `Base_born` 是无操作。类的 `born` 钩子用于构造函数逻辑以及添加初始对象级 Mixin。`born` 运行时对象已经进入对象池，因此可以在其中使用对象 Mixin API。返回失败的 `born` 钩子会中止创建；之后不会自动调用 `xo_obj_bury`。

对于具名句柄，名称验证和冲突检查发生在分配之前。成功执行 `xo_obj_bury` 后，变量消失，该名称可以再次使用。

## 销毁

```bash
xo_obj_bury HANDLE
```

`xo_obj_bury` 需要一个存活的句柄。它执行以下关闭序列：

```text
retire hook        <Class>_retire HANDLE
mixin cleanup      each held object-level mixin gets _cleanup
destroy            unset the object variable and remove the pool entry
```

`Base_retire` 被每个类继承，因此类不必定义自己的无操作 retire 方法。当对象拥有必须随它一起离开世界的东西时，覆盖 `retire`。retire 失败时会返回失败，并将对象留在对象池中。Mixin 清理在 retire 之后运行；细节以及退役子对象的理由见[继承与 Mixin](mixins.md#object-level-mixins)。

销毁会运行 Mixin 清理，即使对象自身的字段会消失，因为 Mixin 可能修改过另一个对象或全局状态。对象拥有其他对象的类必须使用 `xo_obj_bury`；子对象的销毁由该类的 retire 钩子执行。完整示例见[对象组合](README.md#object-composition)。不要销毁不在对象池中的对象。这包括每个已回收的对象，无论其变量是否仍然存在。

## 复用与回收是存储复用

born 与 bury 是生命周期。hire 与 fire 是存储优化：

```text
born   allocate a new body, enter the world
bury   leave the world, destroy the body
hire   reuse a waiting body, enter the world again
fire   leave the world, keep the body for reuse
```

语义钩子保持不变：

| 操作 | 运行内容 | 成功后的存储 | 在 `XO_OBJ_POOL` 中？ |
|---|---|---|---|
| `xo_obj_born` | `<Class>_born` | 新数组 | 是 |
| `xo_obj_bury` | `<Class>_retire`、Mixin 清理 | 变量已 unset | 否 |
| `xo_obj_hire` | `<Class>_born` | 等待中的实体，或新数组 | 是 |
| `xo_obj_fire` | `<Class>_retire`、Mixin 清理、字段重置 | 市场，或在达到上限时 unset | 否 |

这就是为什么复用对简单对象是安全的：`hire` 仍然运行构造函数，`fire` 仍然运行 retire 钩子。只有存在等待中的实体时才会跳过数组分配；下一次 hire 仍会运行 `born`。

### 回收（fire）

```bash
xo_obj_fire HANDLE
```

在实体进入市场之前，`xo_obj_fire` 会把类的易变字段恢复为类默认值。在 `XO_RESET_FIELDS` 中声明这些字段，使用裸字段名，不带包装：

```bash
XO_RESET_FIELDS[Shot]='x prev_x'
```

该声明不打印任何内容。只有列出的字段会被重置。其他字段会保留当前值，直到下一次 hire 时 `born` 更改它们。如果该类没有非空的重置列表，`xo_obj_fire` 会从类默认值重建整个对象，这样做安全但更慢，并且会丢弃不属于该类的字段。如果列出的字段在类中不存在，fire 会失败；此时 retire 和 Mixin 清理已经运行，对象仍留在对象池中。对于树类，重置列表仍使用裸字段名；框架会将每个字段转换为对应的包装键。

成功的 fire 返回成功，包括容量上限已满、实体被销毁的情况。无论哪种情况，操作后句柄都不在对象池中。不要用 fire 的返回状态判断存储是否被保留；`xo_fire_stats` 只用于调试市场。

`fire` 适用于不拥有其他对象的简单对象。retire 钩子无法判断自己是在 `bury` 还是 `fire` 中运行，因此回收组合对象会退役其子对象却保留父对象。重新 hire 的父对象随后会持有指向已死亡子对象的句柄。组合对象必须使用 `bury`。

fire 也是为匿名对象池句柄设计的。具名句柄不会被拒绝，但在其实体位于市场期间，变量仍然存在。使用相同名称的新 `xo_obj_born_named` 会失败，因为变量仍然存在。要释放该名称，请 hire 回该实体并 bury 它，或用 `xo_fire_clear` 将其移除。把回收具名句柄视为调用方错误。

### 复用（hire）

```bash
xo_obj_hire CLASS [arguments...]
xo_obj_hire_n COUNT CLASS [arguments...]
```

`xo_obj_hire` 为类弹出最近回收的实体，将其重新注册到 `XO_OBJ_POOL`，并用新参数再次运行 `<Class>_born`。它通过 `REPLY` 返回句柄。市场对每个类是后进先出（LIFO）的。如果市场为空，`xo_obj_hire` 回退到 `xo_obj_born`。

`xo_obj_hire_n` 一次 hire `COUNT` 个实体。`REPLY` 是以空格分隔的列表。如果某次 hire 失败，它会停止，并将已经返回的句柄留在 `REPLY` 中；那些对象保持存活，不会被回滚。

每个类的容量是 `XO_RES_LIMIT[class]`。如果未设置，默认值是 `XO_RES_LIMIT_DEFAULT`，即 512。该限制统计的是等待中的实体，而不是存活对象。当市场已满时，再执行 fire 会销毁该实体，而不是存储它。

### 市场检查与重置

```bash
xo_fire_stats [CLASS]
xo_fire_clear
```

`xo_fire_stats` 将等待中的实体数量和容量打印到标准输出。它不使用 `REPLY`。带类参数时，它总会打印该类，包括计数为零时。不带参数时，它会打印当前有市场计数的类。

`xo_fire_clear` 会 unset 每个等待中的对象变量，并清空市场及其计数器。它不会再次运行 retire 或 cleanup：这些实体在被回收时已经退役。它不会触碰存活对象池或 `XO_RES_LIMIT`。

## 可运行的生命周期示例

在仓库根目录的新 shell 中运行此示例。设置代码块不打印任何内容；它定义 `Shot`、注册它并初始化类。后面的代码块在子 shell 中运行，因此每个块都从相同的设置开始。

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -ga RETIRE_LOG=()

declare -gA ShotObj=(
    ["{CLS}$X"]=Shot
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [x]=0
    [prev_x]=0
)

Shot_born () {
    local -n self=$1
    self[x]=${2:-0}
    self[prev_x]=0
}
Shot_retire () { RETIRE_LOG+=("$1"); }

XO_RESET_FIELDS[Shot]='x prev_x'
XO_RES_LIMIT[Shot]=2
XO_CLASS_FLAT_OBJ_VARS[ShotObj]=1
XO_CLASS_METHODS[Shot]='born retire'

xo_init 1

shot_state () {
    local h=$1
    if ! declare -p "$h" >/dev/null 2>&1; then
        printf '%s: variable absent\n' "$h"
        return 0
    fi
    local -n r=$h
    printf '%s: x=%s prev_x=%s\n' "$h" "${r[x]}" "${r[prev_x]}"
    unset -n r
}
```

```bash
(
    printf '%s\n' '--- birth and bury ---'
    xo_obj_born_named OBJ_shot Shot 10
    printf 'REPLY=%s pool=%s\n' "$REPLY" "${XO_OBJ_POOL[OBJ_shot]}"
    shot_state OBJ_shot
    xo_obj_bury OBJ_shot
    printf 'after bury: pool=%s var=%s retire_log=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_shot]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_shot >/dev/null 2>&1 && echo present || echo gone)" \
        "${RETIRE_LOG[*]:-empty}"

    printf '%s\n' '--- fire and hire ---'
    xo_obj_hire Shot 10
    h=$REPLY
    printf 'hire(empty)=%s\n' "$h"
    shot_state "$h"
    declare -n s=$h
    s[x]=99
    s[prev_x]=77
    unset -n s
    shot_state "$h"
    xo_obj_fire "$h"
    printf 'after fire: pool=%s var=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[$h]+_} ]] && echo live || echo gone)" \
        "$(declare -p "$h" >/dev/null 2>&1 && echo present || echo gone)"
    shot_state "$h"
    xo_fire_stats Shot
    xo_obj_hire Shot 5
    printf 'rehire=%s\n' "$REPLY"
    shot_state "$REPLY"
    xo_fire_stats Shot
    xo_obj_bury "$h"

    printf '%s\n' '--- limit and clear ---'
    xo_obj_hire Shot 1; a=$REPLY
    xo_obj_hire Shot 2; b=$REPLY
    xo_obj_hire Shot 3; c=$REPLY
    printf 'live=%s %s %s\n' "$a" "$b" "$c"
    xo_obj_fire "$a"; xo_obj_fire "$b"; xo_obj_fire "$c"
    printf 'a_var=%s b_var=%s c_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$c" >/dev/null 2>&1 && echo present || echo gone)"
    xo_fire_stats Shot
    xo_obj_hire Shot 99
    printf 'lifo=%s\n' "$REPLY"
    xo_fire_clear
    xo_fire_stats Shot
    printf 'after clear a_var=%s b_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)"

    printf '%s\n' '--- batch ---'
    xo_obj_hire_n 2 Shot 7
    printf 'batch=%s\n' "$REPLY"
    for hh in $REPLY; do
        shot_state "$hh"
    done
)
```

```text
--- birth and bury ---
REPLY=OBJ_shot pool=Shot
OBJ_shot: x=10 prev_x=0
after bury: pool=gone var=gone retire_log=OBJ_shot
--- fire and hire ---
hire(empty)=OBJ_11
OBJ_11: x=10 prev_x=0
OBJ_11: x=99 prev_x=77
after fire: pool=gone var=present
OBJ_11: x=0 prev_x=0
Shot             1 / 2
rehire=OBJ_11
OBJ_11: x=5 prev_x=0
Shot             0 / 2
--- limit and clear ---
live=OBJ_12 OBJ_13 OBJ_14
a_var=present b_var=present c_var=gone
Shot             2 / 2
lifo=OBJ_13
Shot             0 / 2
after clear a_var=gone b_var=present
--- batch ---
batch=OBJ_15 OBJ_16
OBJ_15: x=7 prev_x=0
OBJ_16: x=7 prev_x=0
```

retire 钩子在 bury 和 fire 时都运行了。被回收实体的易变字段在进入市场等待前已重置，下一次 hire 又用新参数运行了 `born`。第三个等待实体超过限制并被销毁。LIFO hire 返回了最近的实体；`xo_fire_clear` 移除了剩余的等待变量，但没有触碰存活且已 hire 的对象或限制。批量调用使用构造函数参数创建了两个新实体。

## 类型检查

```bash
xo_class_of HANDLE
xo_is_a HANDLE CLASS
```

`xo_class_of` 将对象的类写入 `REPLY`。它不验证对象池，因此缺失或已死亡的句柄会得到空类名，而不是失败信号。当存活对象的类或其祖先匹配时，`xo_is_a` 成功，否则失败。它不使用 `REPLY`。Mixin 不是类，也不会被 `xo_is_a` 测试。

```bash
(
    xo_obj_born_named OBJ_type Shot 4
    xo_class_of OBJ_type
    printf 'REPLY=%s\n' "$REPLY"
    xo_is_a OBJ_type Shot; printf 'Shot is_a Shot: %s\n' "$?"
    xo_is_a OBJ_type Base; printf 'Shot is_a Base: %s\n' "$?"
    xo_is_a OBJ_type BaseX; printf 'Shot is_a BaseX: %s\n' "$?"
    xo_obj_bury OBJ_type
)
```

```text
REPLY=Shot
Shot is_a Shot: 0
Shot is_a Base: 0
Shot is_a BaseX: 1
```

## 快照

可选的 `xoe.sh` 扩展会将对象池和资源市场作为快照的一部分保存，包括等待中的实体和对象 Mixin 路由。加载前需要类定义和 `xo_init`。完整约定参见[数据、二进制、快照与语法](../modules.md)。

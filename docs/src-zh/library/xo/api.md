# API 参考

本页是公共 `xo` 函数的约定。每个条目说明签名、参数种类、`REPLY` 的用法，以及调用成功还是失败。教程页面解释设计；本页用于查阅。

## 阅读示例

方法和若干 `xo` 辅助函数通过 shell 变量 `REPLY` 通信。分派器本身不会清空 `REPLY`；它会转发方法的结果。每个只有成功/失败结果的函数都按这种方式描述，而不是逐一列举数字代码。

下面的可运行示例都从同一个测试夹具开始。在仓库根目录的 Bash shell 中运行一次测试夹具，然后在同一个 shell 中运行各示例代码块。每个示例都包装在子 shell 中，因此它从测试夹具状态开始，且其终端记录稳定。

测试夹具将库加载时打印的语法表重定向到 `/dev/null`；终端记录只显示测试夹具自身的输出。

## 测试夹具

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -ga RETIRE_LOG=()
declare -ga CALLS=()

M_Ring_ring () { REPLY=ring; }
M_Ring_tick () { REPLY=ring; }
M_Shield_hit () { REPLY=shield-hit; }
M_Shield_tick () {
    local -n s=$1
    s[shield]=$(( s[shield] + 1 ))
    CALLS+=(shield)
    REPLY="shield:${s[shield]}"
}
M_Shield__init () {
    local -n s=$1
    s[shield]=1
}
M_Shield__cleanup () {
    local -n s=$1
    s[shield]=0
}
M_Fire_tick () {
    CALLS+=(fire)
    REPLY=fire
}

readonly M_RingStaticTemplate='
    M_RingObj ->
        {CLS} => M_Ring
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'
readonly M_ShieldStaticTemplate='
    M_ShieldObj ->
        {CLS} => M_Shield
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1 shield
'
readonly M_FireStaticTemplate='
    M_FireObj ->
        {CLS} => M_Fire
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'

declare -gA UnitObj=(
    ["{CLS}$X"]=Unit
    ["{SUP}$X"]=Base
    ["{MIX}$X"]='M_Ring'
    ["{OBJMIX}$X"]=''
    [hp]=10
    [hits]=0
    [shield]=0
)
Unit_born () {
    local -n s=$1
    s[hits]=${2:-0}
    s[shield]=0
}
Unit_retire () { RETIRE_LOG+=("$1"); }
Unit_hit () {
    local -n s=$1
    s[hits]=$(( s[hits] + 1 ))
    s[hp]=$(( s[hp] - ${2:-1} ))
    REPLY=${s[hp]}
}

readonly NodeStaticTemplate='
    NodeObj ->
        {CLS} => Node
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {rank} => 0
        {tags}
            o = starter
'
Node_born () {
    local -n s=$1
    s["{name}$X"]=${2:-unnamed}
}

XO_RESET_FIELDS[Unit]='hp hits shield'
XO_RES_LIMIT[Unit]=2
XO_CLASS_FLAT_OBJ_VARS[UnitObj]=1
XO_CLASS_TREE_TMPL_VARS[NodeStaticTemplate]=1
XO_CLASS_METHODS[Unit]='born hit retire'
XO_CLASS_METHODS[Node]='born'
XO_MIXIN_METHODS[M_Ring]='ring tick'
XO_MIXIN_METHODS[M_Shield]='hit tick'
XO_MIXIN_METHODS[M_Fire]='tick'

xo_init 1
printf 'fixture: init status=%s\n' "$?"

unit_state () {
    local h=$1
    if ! declare -p "$h" >/dev/null 2>&1; then
        printf '%s: variable absent\n' "$h"
        return 0
    fi
    local -n r=$h
    printf '%s: hp=%s hits=%s shield=%s\n' \
        "$h" "${r[hp]}" "${r[hits]}" "${r[shield]}"
    unset -n r
}
```

```text
fixture: init status=0
```

`unit_state` 只是一个演示辅助函数。测试夹具不会在对象池中留下对象，也不会在市场里留下实体。

## 初始化

### `xo_init`

```bash
xo_init [strict]
```

- **参数：** 可选的 `strict` 标志。开发期间传入 `1`，以比较注册表与实际类和公共函数。不带标志时，`xo_init` 采用快速路径。
- **REPLY：** 不使用。
- **返回状态：** 构建类对象和分派函数后成功；报告注册、形态、继承或模板错误后失败。失败的初始化之后，不得继续正常使用该 shell 的类系统。
- **备注：** 在所有声明和注册之后调用。成功的调用是一次性的；之后的调用是无操作，即使带有严格标志。

上面的测试夹具就是可运行示例：它声明 `Unit`、`Node` 和三个 Mixin，注册它们，调用 `xo_init 1`，并打印测试夹具的终端记录。第二次调用是无操作：

```bash
(
    xo_init 1
    printf 'repeat xo_init status=%s\n' "$?"
)
```

```text
repeat xo_init status=0
```

## 对象创建与销毁

### `xo_obj_born`

```bash
xo_obj_born CLASS [arguments...]
```

- **参数：** `CLASS` 是已定义的类名。其余参数传给 `<Class>_born`。
- **REPLY：** 成功时为新句柄；失败时为空。
- **返回状态：** 对象注册且 `born` 成功后成功；类未定义或 `born` 失败时失败，此时会移除新变量和池条目。

```bash
(
    xo_obj_born Unit 3
    obj=$REPLY
    printf 'REPLY=%s\n' "$obj"
    printf 'pool=%s\n' "${XO_OBJ_POOL[$obj]}"
    unit_state "$obj"
)
```

```text
REPLY=OBJ_11
pool=Unit
OBJ_11: hp=10 hits=3 shield=0
```

### `xo_obj_born_named`

```bash
xo_obj_born_named HANDLE CLASS [arguments...]
```

- **参数：** `HANDLE` 必须匹配 `OBJ_[A-Za-z][A-Za-z0-9_]*`；`CLASS` 是已定义的类名。其余参数传给 `born`。
- **REPLY：** 成功时为句柄；失败时为空。
- **返回状态：** 分配后成功；如果名称无效、已作为变量存在、已在对象池中、类未定义或 `born` 失败，则失败。

```bash
(
    printf 'before: %s\n' \
        "$(declare -p OBJ_api_unit >/dev/null 2>&1 && echo present || echo absent)"
    xo_obj_born_named OBJ_api_unit Unit 4
    printf 'REPLY=%s\n' "$REPLY"
    printf 'pool=%s\n' "${XO_OBJ_POOL[OBJ_api_unit]}"
    unit_state OBJ_api_unit
)
```

```text
before: absent
REPLY=OBJ_api_unit
pool=Unit
OBJ_api_unit: hp=10 hits=4 shield=0
```

### `xo_obj_bury`

```bash
xo_obj_bury HANDLE
```

- **参数：** 一个存活的对象句柄。
- **REPLY：** 不使用。
- **返回状态：** 在 retire 钩子、所有对象 Mixin 清理以及变量和池条目的移除之后成功；如果句柄未受管理或 retire 钩子失败，则失败。retire 失败会将对象留在对象池中。

```bash
(
    xo_obj_born_named OBJ_bury Unit 2
    printf 'before: pool=%s var=%s retire_log=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_bury]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_bury >/dev/null 2>&1 && echo present || echo gone)" \
        "${RETIRE_LOG[*]:-empty}"
    xo_obj_bury OBJ_bury
    printf 'after: pool=%s var=%s retire_log=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_bury]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_bury >/dev/null 2>&1 && echo present || echo gone)" \
        "${RETIRE_LOG[*]:-empty}"
)
```

```text
before: pool=live var=present retire_log=empty
after: pool=gone var=gone retire_log=OBJ_bury
```

### `xo_obj_fire`

```bash
xo_obj_fire HANDLE
```

- **参数：** 一个存活的对象句柄。
- **REPLY：** 不使用。
- **返回状态：** 在 retire、Mixin 清理和字段重置之后成功；该句柄可能位于市场中，也可能在达到上限时被销毁。如果句柄未受管理、retire 失败或重置字段未知，则失败。失败时，句柄仍在对象池中，尽管 retire/清理可能已经运行。
- **备注：** 适用于简单对象。具名句柄会保留其变量，并导致后续 `xo_obj_born_named` 冲突。

```bash
(
    xo_obj_born_named OBJ_fire Unit 2
    declare -n s=OBJ_fire
    s[hp]=4
    s[hits]=9
    unset -n s
    unit_state OBJ_fire
    printf 'before: pool=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_fire]+_} ]] && echo live || echo gone)"
    xo_obj_fire OBJ_fire
    unit_state OBJ_fire
    printf 'after: pool=%s var=%s retire_log=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_fire]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_fire >/dev/null 2>&1 && echo present || echo gone)" \
        "${RETIRE_LOG[*]:-empty}"
    xo_fire_stats Unit
)
```

```text
OBJ_fire: hp=4 hits=9 shield=0
before: pool=live
OBJ_fire: hp=10 hits=0 shield=0
after: pool=gone var=present retire_log=OBJ_fire
Unit             1 / 2
```

### `xo_obj_hire`

```bash
xo_obj_hire CLASS [arguments...]
```

- **参数：** `CLASS` 是已定义的类名。其余参数传给被复用或新建实体的 `born`。
- **REPLY：** 成功时为句柄；失败时为空。
- **返回状态：** 在弹出等待实体或回退到 `xo_obj_born` 后成功；仅在回退/创建路径失败时失败。成功的 hire 会运行 `born`；不会运行 `retire`。

```bash
(
    xo_obj_born Unit 2
    h=$REPLY
    printf 'born=%s ' "$h"
    unit_state "$h"
    xo_obj_fire "$h"
    xo_obj_hire Unit 7
    printf 'hire_REPLY=%s\n' "$REPLY"
    unit_state "$REPLY"
    xo_fire_stats Unit
)
```

```text
born=OBJ_11 OBJ_11: hp=10 hits=2 shield=0
hire_REPLY=OBJ_11
OBJ_11: hp=10 hits=7 shield=0
Unit             0 / 2
```

### `xo_obj_hire_n`

```bash
xo_obj_hire_n COUNT CLASS [arguments...]
```

- **参数：** `COUNT` 是非负整数；`CLASS` 是已定义的类名。其余参数会传给每个实体的 `born`。
- **REPLY：** 成功时是以空格分隔的句柄。如果某次迭代失败，它包含已经 hire 的句柄。
- **返回状态：** 所有 hire 都成功时成功；某次失败时失败。之前 hire 的对象保持存活，不会被回滚。

```bash
(
    xo_obj_hire_n 3 Unit 9
    printf 'REPLY=%s\n' "$REPLY"
    for h in $REPLY; do
        unit_state "$h"
    done
    xo_fire_stats Unit
)
```

```text
REPLY=OBJ_11 OBJ_12 OBJ_13
OBJ_11: hp=10 hits=9 shield=0
OBJ_12: hp=10 hits=9 shield=0
OBJ_13: hp=10 hits=9 shield=0
Unit             0 / 2
```

## 资源市场检查

### `xo_fire_stats`

```bash
xo_fire_stats [CLASS]
```

- **参数：** 可选的类名。不带参数时，打印当前有市场计数的类，按名称排序。
- **REPLY：** 不使用；输出打印到标准输出。
- **返回状态：** 成功。没有等待实体的类在显式指定时仍会打印 `0 / limit`。

```bash
(
    xo_obj_hire Unit 1; a=$REPLY
    xo_obj_hire Unit 2; b=$REPLY
    xo_obj_hire Unit 3; c=$REPLY
    xo_obj_fire "$a"; xo_obj_fire "$b"; xo_obj_fire "$c"
    printf 'a_var=%s b_var=%s c_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$c" >/dev/null 2>&1 && echo present || echo gone)"
    xo_fire_stats
    xo_fire_stats Unit
)
```

```text
a_var=present b_var=present c_var=gone
Unit             2 / 2
Unit             2 / 2
```

### `xo_fire_clear`

```bash
xo_fire_clear
```

- **参数：** 无。
- **REPLY：** 不使用。
- **返回状态：** 成功。它 unset 所有等待变量，并清空市场及其计数器。它不会再次运行 retire/清理，不会触碰存活对象，也不会重置 `XO_RES_LIMIT`。

```bash
(
    xo_obj_hire Unit 1; a=$REPLY
    xo_obj_hire Unit 2; b=$REPLY
    xo_obj_fire "$a"; xo_obj_fire "$b"
    xo_fire_stats Unit
    printf 'before: a_var=%s b_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)"
    xo_fire_clear
    xo_fire_stats Unit
    printf 'after: a_var=%s b_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)"
)
```

```text
Unit             2 / 2
before: a_var=present b_var=present
Unit             0 / 2
after: a_var=gone b_var=gone
```

## 分派

所有分派函数都接受一个存活的对象句柄、一个方法名和可选参数。它们不会针对对象池验证句柄。因此，失效的句柄可能产生 Bash 的 command-not-found 失败，而不是库错误。

### `xo_call`

```bash
xo_call HANDLE METHOD [arguments...]
```

- **参数：** `HANDLE` 是存活对象，`METHOD` 是方法名，其余是方法参数。
- **REPLY：** 分派器不设置；它会转发方法的值。
- **返回状态：** 方法的状态。它使用类级包装函数，因此能看到类方法、类级 Mixin 和继承方法，但看不到对象级 Mixin。

```bash
(
    xo_obj_born_named OBJ_call Unit 2
    unit_state OBJ_call
    xo_call OBJ_call hit 3; rc=$?
    printf 'xo_call hit: status=%s REPLY=%s\n' "$rc" "$REPLY"
    unit_state OBJ_call
)
```

```text
OBJ_call: hp=10 hits=2 shield=0
xo_call hit: status=0 REPLY=7
OBJ_call: hp=7 hits=3 shield=0
```

### `xo_dcall`

```bash
xo_dcall HANDLE METHOD [arguments...]
```

- **参数：** 与 `xo_call` 相同。
- **REPLY：** 分派器不设置；它会转发方法的值。
- **返回状态：** 最终类/Mixin 实现的状态。它跳过为继承方法和 Mixin 方法生成的类包装函数，但不包含对象级 Mixin。

```bash
(
    xo_obj_born_named OBJ_dcall Unit
    xo_obj_mixin_add OBJ_dcall M_Shield
    xo_call OBJ_dcall tick; printf 'xo_call tick=%s\n' "$REPLY"
    xo_dcall OBJ_dcall tick; printf 'xo_dcall tick=%s\n' "$REPLY"
    xo_obj_call OBJ_dcall tick; printf 'xo_obj_call tick=%s\n' "$REPLY"
)
```

```text
xo_call tick=ring
xo_dcall tick=ring
xo_obj_call tick=shield:2
```

### `xo_super`

```bash
xo_super HANDLE [arguments...]
```

- **参数：** 对象句柄和可选参数；不接收方法名参数。方法名和定义类由调用者函数名推断。`xo_super` 是专门的同名 super call，不是通用父类方法调用器，没有跨方法名调用的入口。
- **REPLY：** 分派器不设置；它会转发父类方法的值。
- **返回状态：** 父类方法的状态；调用者不是类定义方法或父类没有同名方法时失败。
- **备注：** `xo_super` 从当前函数名 `<Class>_<method>` 推断方法定义类和方法名，并调用定义类的父类中该方法的有效实现。它适用于会被子类继承的方法，也能跟随继承链中插入的中间类。必须在类定义方法体内直接调用；通过辅助函数间接调用会按辅助函数名推断而失败。`xo_super` 只走类继承链，不参与 Mixin 解析：不查 `{MIX}`，不沿 Mixin MRO 寻找下一个实现，并且不能在 Mixin 提供的方法体内使用（Mixin 方法没有类定义上下文，会失败）。父类自身的有效同名方法若由父类 Mixin 提供，由父类包装器解析，不属于 `xo_super` 的 Mixin 支持。显式父类名调用仍然合法，适合明确跳过某一层或性能敏感的代码。

### `xo_obj_call`

```bash
xo_obj_call HANDLE METHOD [arguments...]
```

- **参数：** 与 `xo_call` 相同。
- **REPLY：** 分派器不设置；它会转发方法的值。
- **返回状态：** 所选实现的状态。它运行提供 `METHOD` 的第一个添加的对象级 Mixin；如果没有，则回退到 `xo_call` 使用的类包装函数。回退可能是类方法、类级 Mixin 或继承方法。

```bash
(
    xo_obj_born_named OBJ_objcall Unit
    xo_obj_mixin_add OBJ_objcall M_Shield
    xo_obj_mixin_list OBJ_objcall; printf 'mixins=%s\n' "$REPLY"
    xo_call OBJ_objcall tick; printf 'xo_call tick=%s\n' "$REPLY"
    xo_obj_call OBJ_objcall tick; printf 'xo_obj_call tick=%s\n' "$REPLY"
    unit_state OBJ_objcall
)
```

```text
mixins=M_Shield
xo_call tick=ring
xo_obj_call tick=shield:2
OBJ_objcall: hp=10 hits=0 shield=2
```

### `xo_obj_call_all`

```bash
xo_obj_call_all HANDLE METHOD [arguments...]
```

- **参数：** 与 `xo_call` 相同。
- **REPLY：** 分派器不清空也不设置；每个被调用的实现都可以设置它，因此最后一个实现的值会保留。
- **返回状态：** 遍历匹配的对象级 Mixin 实现后成功。它不聚合失败，也不调用类方法或类级 Mixin。如果没有对象级 Mixin 提供 `METHOD`，它不调用任何内容就成功。

```bash
(
    xo_obj_born_named OBJ_all Unit
    xo_obj_mixin_add OBJ_all M_Shield M_Fire
    CALLS=()
    xo_obj_call_all OBJ_all tick; rc=$?
    printf 'status=%s REPLY=%s CALLS=%s\n' "$rc" "$REPLY" "${CALLS[*]}"
)
```

```text
status=0 REPLY=fire CALLS=shield fire
```

## 类型与类查询

### `xo_class_of`

```bash
xo_class_of HANDLE
```

- **参数：** 一个对象句柄。
- **REPLY：** 类名；对于缺失或已死亡的句柄为空。
- **返回状态：** 成功；此函数不验证对象池。

```bash
(
    xo_obj_born_named OBJ_classof Unit
    xo_class_of OBJ_classof
    printf 'REPLY=%s\n' "$REPLY"
    xo_obj_mixin_add OBJ_classof M_Shield
    xo_class_of OBJ_classof
    printf 'with mixin REPLY=%s\n' "$REPLY"
)
```

```text
REPLY=Unit
with mixin REPLY=Unit
```

### `xo_is_a`

```bash
xo_is_a HANDLE CLASS
```

- **参数：** `HANDLE` 是对象，`CLASS` 是类名。
- **REPLY：** 不使用。
- **返回状态：** 当对象存活且其类或某个祖先是 `CLASS` 时成功；否则失败。Mixin 不是类。

```bash
(
    xo_obj_born_named OBJ_isa Unit
    xo_is_a OBJ_isa Unit; printf 'Unit is_a Unit: %s\n' "$?"
    xo_is_a OBJ_isa Base; printf 'Unit is_a Base: %s\n' "$?"
    xo_is_a OBJ_isa BaseX; printf 'Unit is_a BaseX: %s\n' "$?"
    xo_obj_born_named OBJ_isatree Node
    xo_is_a OBJ_isatree BaseX; printf 'Node is_a BaseX: %s\n' "$?"
    xo_is_a OBJ_isatree Base; printf 'Node is_a Base: %s\n' "$?"
)
```

```text
Unit is_a Unit: 0
Unit is_a Base: 0
Unit is_a BaseX: 1
Node is_a BaseX: 0
Node is_a Base: 0
```

## 对象 Mixin

### `xo_obj_mixin_add`

```bash
xo_obj_mixin_add HANDLE MIXIN [MIXIN...]
```

- **参数：** 一个存活对象以及一个或多个 Mixin 名称。已经持有的名称会被跳过；同一次调用中的重复名称会在注入前被拒绝。类对象必须具有生效的 `{OBJMIX}` 字段。
- **REPLY：** 不使用。
- **返回状态：** 按顺序添加参数并运行每个新 Mixin 的 `_init` 后成功；没有名称、未知对象、缺少 `{OBJMIX}`、重复名称、不兼容的 `FLT`，或 Mixin 既没有公共方法也没有 `_init` 时失败。后续参数失败可能会让较早的参数仍然生效。
- **备注：** 添加 Mixin 时会从 `XO_MIXIN_METHODS` 读取其公共方法。每个添加的方法都会路由到该 Mixin；对于 `xo_obj_call`，方法的第一个添加提供者胜出。

```bash
(
    xo_obj_born_named OBJ_mixadd Unit
    xo_obj_mixin_list OBJ_mixadd; printf 'before list=[%s]\n' "$REPLY"
    unit_state OBJ_mixadd
    xo_obj_mixin_add OBJ_mixadd M_Shield
    xo_obj_mixin_list OBJ_mixadd; printf 'after list=[%s]\n' "$REPLY"
    unit_state OBJ_mixadd
    xo_obj_call OBJ_mixadd hit; printf 'obj_call hit=%s\n' "$REPLY"
    xo_obj_call OBJ_mixadd tick; printf 'obj_call tick=%s\n' "$REPLY"
    unit_state OBJ_mixadd
)
```

```text
before list=[]
OBJ_mixadd: hp=10 hits=0 shield=0
after list=[M_Shield]
OBJ_mixadd: hp=10 hits=0 shield=1
obj_call hit=shield-hit
obj_call tick=shield:2
OBJ_mixadd: hp=10 hits=0 shield=2
```

### `xo_obj_mixin_delete`

```bash
xo_obj_mixin_delete HANDLE [MIXIN...]
```

- **参数：** 一个存活对象以及零个或多个 Mixin 名称。不带名称时，移除所有持有的对象 Mixin。未持有的名称会被忽略。一次调用中的重复名称会在清理前被拒绝。
- **REPLY：** 不使用。
- **返回状态：** 清理并重建路由后成功；未知对象或重复名称时失败。清理钩子的状态不会传播。
- **备注：** 每个被移除 Mixin 的 `_cleanup` 会在其路由被移除之前运行。移除方法的第一个提供者会将路由重新绑定到下一个持有者，或移除路由，使 `xo_obj_call` 回退到类。

```bash
(
    xo_obj_born_named OBJ_mixdel Unit
    xo_obj_mixin_add OBJ_mixdel M_Shield
    xo_obj_mixin_list OBJ_mixdel; printf 'before list=[%s]\n' "$REPLY"
    unit_state OBJ_mixdel
    xo_obj_call OBJ_mixdel tick; printf 'before tick=%s\n' "$REPLY"
    xo_obj_mixin_delete OBJ_mixdel M_Shield
    xo_obj_mixin_list OBJ_mixdel; printf 'after list=[%s]\n' "$REPLY"
    unit_state OBJ_mixdel
    xo_obj_call OBJ_mixdel tick; printf 'after tick=%s\n' "$REPLY"
)
```

```text
before list=[M_Shield]
OBJ_mixdel: hp=10 hits=0 shield=1
before tick=shield:2
after list=[]
OBJ_mixdel: hp=10 hits=0 shield=0
after tick=ring
```

### `xo_obj_mixin_list`

```bash
xo_obj_mixin_list HANDLE
```

- **参数：** 一个存活对象句柄。
- **REPLY：** 先清空，再写入以空格分隔的对象 Mixin 列表；没有时为空。
- **返回状态：** 存活对象成功；句柄未知或已不在 `XO_OBJ_POOL` 中时失败，且 `REPLY` 为空。被 fire 的对象变量仍然存在，但对象已不存活，此查询会拒绝它。

```bash
(
    xo_obj_born_named OBJ_mixlist Unit
    xo_obj_mixin_list OBJ_mixlist; printf 'empty list=[%s]\n' "$REPLY"
    xo_obj_mixin_add OBJ_mixlist M_Shield M_Fire
    xo_obj_mixin_list OBJ_mixlist; printf 'list=[%s]\n' "$REPLY"
)
```

```text
empty list=[]
list=[M_Shield M_Fire]
```

## 树字段辅助函数

这些辅助函数使用 `{field}$X` 键，仅用于树类。不要在扁平类上使用它们。`xo_set` 和 `xo_qset` 接受完整的 `field = value` 三元组；`xo_get` 接受完整的 `field :- variable` 三元组。中间标记是语法性的；第一个和第三个标记是字段和目标变量。`xo_set` 和 `xo_qset` 不使用 `REPLY`。

始终传入完整的三元组。设置函数的实现不验证参数数量；不完整的一组可能使它们循环而无法推进。`xo_get` 会忽略末尾不完整的一组。

### `xo_set`

```bash
xo_set HANDLE FIELD = VALUE [FIELD = VALUE...]
```

- **参数：** 一个树对象以及一个或多个用于声明字段的 `FIELD = VALUE` 三元组。已存在的叶子会被直接赋值；缺失的叶子通过 `x` 插入路径创建，这仍是类声明之外的临时字段。
- **REPLY：** 不使用。
- **返回状态：** 处理完所有三元组后成功；创建缺失字段失败时失败。永远不要用此辅助函数覆盖容器字段。

```bash
(
    xo_obj_born_named OBJ_set Node
    xo_get OBJ_set rank :- before
    printf 'before rank=%s\n' "$before"
    xo_set OBJ_set rank = 7
    xo_get OBJ_set rank :- after
    printf 'after rank=%s\n' "$after"
)
```

```text
before rank=0
after rank=7
```

### `xo_qset`

```bash
xo_qset HANDLE FIELD = VALUE [FIELD = VALUE...]
```

- **参数：** 与 `xo_set` 形式相同，但字段必须已经存在。它直接写入包装键，不进行结构验证。
- **REPLY：** 不使用。
- **返回状态：** 处理完所有三元组后成功。缺失的字段会创建 `x` 遍历器看不到的幽灵键；永远不要用它添加字段。
- **备注：** 这是底层快速路径。在热循环中，直接写入已存在的关联数组键，而不是为每个字段调用辅助函数。

```bash
(
    xo_obj_born_named OBJ_qset Node
    xo_get OBJ_qset rank :- before
    printf 'before rank=%s\n' "$before"
    xo_qset OBJ_qset rank = 9
    xo_get OBJ_qset rank :- after
    printf 'after rank=%s\n' "$after"
)
```

```text
before rank=0
after rank=9
```

### `xo_get`

```bash
xo_get HANDLE FIELD :- VARIABLE [FIELD :- VARIABLE...]
```

- **参数：** 一个树对象以及一个或多个 `FIELD :- VARIABLE` 三元组。中间标记被忽略；具名的 shell 变量接收字段值。不要使用 `_xo_obj` 作为接收变量；它由实现保留。
- **REPLY：** 不使用。
- **返回状态：** 每个完整三元组处理后成功。缺失字段会赋予空字符串。末尾不完整的一组会被忽略。

```bash
(
    xo_obj_born_named OBJ_get Node
    xo_set OBJ_get name = Gold
    xo_set OBJ_get rank = 3
    xo_get OBJ_get name :- got_name rank :- got_rank
    printf 'name=%s rank=%s\n' "$got_name" "$got_rank"
    xo_get OBJ_get missing :- got_missing
    printf 'missing=%q\n' "$got_missing"
)
```

```text
name=Gold rank=3
missing=''
```

## 检查

### `xo_class_methods_print`

```bash
xo_class_methods_print CLASS
```

- **参数：** 一个类名。
- **REPLY：** 不使用；输出打印到标准输出。
- **返回状态：** 打印类的方法列表后成功；类对象未定义时失败。只有在 `xo_init` 构建生效类方法之后，列表才完整。

```bash
(
    xo_class_methods_print Unit
)
```

```text
born                     (own)
hit                      (own)
retire                   (own)
ring                     (from mixin M_Ring)
tick                     (from mixin M_Ring)
print                    (inherited from Base)
save_state               (inherited from Base)
load_state               (inherited from Base)
```

### `xo_dump_inher_chain`

```bash
xo_dump_inher_chain
```

- **参数：** 无。
- **REPLY：** 不使用；输出打印到标准输出。
- **返回状态：** 转储规范继承树后成功；`xo_init` 尚未运行时失败。
- **备注：** 这是原始树。转义后的 `\u001c` 标记是 `X_VALUE_NULL` 末尾的物理 `$X` 分隔符。

```bash
(
    xo_dump_inher_chain
)
```

```text
XO_CLASS_INHER_TREE(1) ->
    {Base}
        {Unit} => null\u001c
        {BaseX}
            {Node} => null\u001c
    next => 6
```

### `xo_debug_classes`

```bash
xo_debug_classes [INDENT]
```

- **参数：** 可选的缩进宽度；默认值为 4。
- **REPLY：** 不使用；输出打印到标准输出。
- **返回状态：** 构建并转储临时调试树后成功；`xo_init` 尚未运行或转储失败时失败。
- **备注：** 临时树显示 `{@META}`、`{@ATTRIBUTES}`、`{@FUNCTIONS}`、`{@MIXINS}`，以及根部的 `{__MIXINS}` 部分。它不会修改规范类树。不要在热循环中调用它。

```bash
(
    xo_debug_classes 2 | head -n 24
)
```

```text
_xd_tree(1) ->
  {Base}
    {Unit}
      {@META}
        {SUP} => Base
        {FLT} => 1
        {CLS} => Unit
        {OBJMIX} =>
        {MIX} => M_Ring
      {@ATTRIBUTES}
        {shield} => 0
        {hits} => 0
        {hp} => 10
      {@FUNCTIONS}
        {born} => own
        {hit} => own
        {retire} => own
        {ring} => M_Ring
        {tick} => M_Ring
        {print} => Base
        {save_state} => Base
        {load_state} => Base
      {@MIXINS}
        {M_Ring} => 1
```

上面的命令打印前 24 行，到 `Unit` 块结束。完整的转储继续包含 `BaseX`、`Node`、根元数据以及 `{__MIXINS}` 清单。

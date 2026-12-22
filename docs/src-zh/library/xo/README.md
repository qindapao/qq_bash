# `xo` 对象系统

`xo` 是用 Bash 编写的小型对象系统。它不引入运行时，也不引入新语法。类是数据，对象是全局关联数组，方法是第一个参数为对象名称的函数。这样整个系统对 `declare -p`、`set -x` 等普通 Bash 工具保持可见。

设计规则如下：

```text
Objects are data.
Methods are functions.
Birth and cleanup are explicit.
Dispatch is optional.
```

从仓库根目录加载库：

```bash
. ./src/bashlib/xo.sh >/dev/null
```

该设置代码块不打印任何内容。这些页面上的可运行示例都会将库加载时打印的语法表重定向到 `/dev/null`，以便终端记录只显示示例输出。如果你复制示例，可以保留该重定向，也可以按偏好移除。

`xo` 需要 Bash 4.4.23 或更高版本；受支持的性能目标是 Bash 5+。它使用关联数组、命名引用（nameref），以及 `x` 树层中的函数；`xo.sh` 会替你 source 该树层。

## 心智模型

- **扁平类**是名为 `<Class>Obj` 的关联数组。它的用户字段是 `hp` 这类普通键；也可以用动态命名空间键模拟浅层分组（见[类定义](classes.md#flat-dynamic-attributes)）。
- **树类**通过名为 `<Class>StaticTemplate` 的模板声明。`xo_init` 会构建它的类对象。它的用户字段保留 `{hp}$X` 这类包装键，并支持嵌套对象和数组。
- **对象**是类的一个实例，存储在名称即其**句柄**的全局关联数组中，例如 `OBJ_11` 或 `OBJ_player`。句柄是普通变量名，而不是指针。
- **方法**是名为 `<Class>_<method>` 的函数。它把句柄作为 `$1` 接收；通常实现会用 `local -n self=$1` 绑定句柄。额外参数跟在句柄之后。
- **组合对象**通过字段保存其他对象的句柄来拥有它们；子对象本身不会复制进父对象。父对象的 `retire` 钩子必须 bury 它拥有的子对象。
- **born** 创建对象，**bury** 销毁对象，而 **fire**/**hire** 为简单对象复用其存储。所有这些步骤都是显式的。
- **分派**是一种便利机制。你可以直接调用 `Class_method "$obj" args...`，也可以使用 `xo_call "$obj" method args...`。

`xo_init` 必须在所有类和 Mixin 都已声明并注册后运行一次。它会（在开发期间）进行验证、合并继承、注入类级 Mixin 方法，并准备分派函数。第二次 `xo_init` 是无操作；成功初始化后新增的类不会被纳入。

## 完整的扁平类示例

这个程序定义、注册、初始化、创建、调用并销毁一个扁平类。将其保存为文件，或粘贴到从仓库根目录启动的 Bash 会话中。

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -gA CounterObj=(
    ["{CLS}$X"]=Counter
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [value]=0
)

Counter_born () {
    local -n self=$1
    self[value]=${2:-0}
}

Counter_inc () {
    local -n self=$1
    local -i by=${2:-1}
    self[value]=$(( self[value] + by ))
    REPLY=${self[value]}
}

Counter_retire () { :; }

XO_CLASS_FLAT_OBJ_VARS[CounterObj]=1
XO_CLASS_METHODS[Counter]='born inc retire'

xo_init

xo_obj_born Counter 2
printf 'handle=%s\n' "$REPLY"
obj=$REPLY

xo_call "$obj" inc
declare -n view=$obj
printf 'inc -> REPLY=%s value=%s\n' "$REPLY" "${view[value]}"
unset -n view

xo_obj_bury "$obj"
if declare -p "$obj" >/dev/null 2>&1; then
    printf 'variable=live\n'
else
    printf 'variable=gone\n'
fi
if [[ -n "${XO_OBJ_POOL[$obj]+_}" ]]; then
    printf 'pool=live\n'
else
    printf 'pool=gone\n'
fi
```

输出为：

```text
handle=OBJ_11
inc -> REPLY=3 value=3
variable=gone
pool=gone
```

发生了什么：

```text
CounterObj        class data; Counter is one flat class
Counter_born      copies its arguments into the new object
XO_CLASS_*        makes the class visible to xo_init
xo_init           builds the class object and dispatch wrappers
xo_obj_born       allocates OBJ_11, copies defaults, runs Counter_born
xo_call           runs the Counter_inc implementation
xo_obj_bury       runs Counter_retire, then removes the variable and pool entry
```

句柄由 `xo_obj_born` 通过 `REPLY` 返回。类自身的公共方法列在 `XO_CLASS_METHODS` 中；继承的方法不会列在那里。

## 完整的树类示例

树类使用相同的生命周期，但用户字段以包装键存储，并且可以包含嵌套对象和数组。当数据天然嵌套时使用树类；对于固定记录和热点对象，使用扁平类。

```bash
. ./src/bashlib/xo.sh >/dev/null

readonly SquadStaticTemplate='
    SquadObj ->
        {CLS} => Squad
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {members}
            o = alice
            o = bob
'

Squad_born () {
    local -n self=$1
    self["{name}$X"]=${2:-unnamed}
}

Squad_rename () {
    local -n self=$1
    self["{name}$X"]=$2
}

XO_CLASS_TREE_TMPL_VARS[SquadStaticTemplate]=1
XO_CLASS_METHODS[Squad]='born rename'

xo_init

xo_obj_born Squad Blue
obj=$REPLY
printf 'handle=%s\n' "$obj"

xo_call "$obj" rename Gold
x_get_leaf "$obj" "{name}$X"
printf 'name=%s\n' "$REPLY"
x_get_leaf "$obj" "{members}$X[0]$X"
printf 'first member=%s\n' "$REPLY"
x_get_leaf "$obj" "{members}$X[1]$X"
printf 'second member=%s\n' "$REPLY"

xo_obj_bury "$obj"
if declare -p "$obj" >/dev/null 2>&1; then
    printf 'variable=live\n'
else
    printf 'variable=gone\n'
fi
```

输出为：

```text
handle=OBJ_11
name=Gold
first member=alice
second member=bob
variable=gone
```

树类实例将 `name` 存储为物理键 `{name}$X`。嵌套节点通过 `x` API 访问，例如 `x_get_leaf`、`x_insert` 和 `x_dump`。这些函数参见 [`x` 树](../x/README.md)。对于单层的树字段，[`xo_set`、`xo_qset` 和 `xo_get`](methods.md#tree-field-helpers) 是围绕包装键约定的小型封装。

`{FLT} => 0` 元数据值标记一个树类。扁平类直接通过 `<Class>Obj` 定义，且不得使用模板；树类必须使用模板，且不得定义为数组。这两种形态不能在运行时切换。完整规则见[类定义](classes.md)。

<a id="object-composition"></a>
## 对象组合：父对象拥有子对象

组合是指一个对象在自己的某个字段里保存另一个对象的**句柄**。子对象是 `XO_OBJ_POOL` 中独立的全局数组，不是嵌入父对象数组里的嵌套数据。这是替代深层 `{a}${b}${c}$X` 路径的推荐方式：每个对象保持小，在边界处保存句柄。

父对象在 `born` 钩子里创建子对象。父对象的 `retire` 钩子负责 bury 子对象，因为 `xo_obj_bury` 只删除传入的句柄，不会遍历对象字段。所有权是一对一的：不要把子对象句柄共享给多个父对象，也不要直接 `unset` 子对象。

下面是一个完整示例：`Car` 拥有一个 `Engine`。

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -gA EngineObj=(
    ["{CLS}$X"]=Engine
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [power]=0
)

Engine_born () {
    local -n self=$1
    self[power]=${2:-0}
}

Engine_retire () { :; }

declare -gA CarObj=(
    ["{CLS}$X"]=Car
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [name]=
    [engine]=
)

Car_born () {
    local -n self=$1
    self[name]=${2:-car}
    xo_obj_born Engine "${3:-100}" || return $?
    self[engine]=$REPLY
}

Car_retire () {
    local -n self=$1
    local child=${self[engine]}
    [[ -n "$child" ]] || return 0
    if [[ -n "${XO_OBJ_POOL[$child]+_}" ]] ; then
        xo_obj_bury "$child" || return $?
    fi
    self[engine]=''
}

XO_CLASS_FLAT_OBJ_VARS[EngineObj]=1
XO_CLASS_FLAT_OBJ_VARS[CarObj]=1
XO_CLASS_METHODS[Engine]='born retire'
XO_CLASS_METHODS[Car]='born retire'

xo_init

xo_obj_born Car sedan 150
car=$REPLY
declare -n cv=$car
child=${cv[engine]}
printf 'before: car=%s name=%s engine=%s\n' "$car" "${cv[name]}" "$child"
printf 'before: live car=%s live engine=%s\n' \
    "$([[ -n ${XO_OBJ_POOL[$car]+_} ]] && echo yes || echo no)" \
    "$([[ -n ${XO_OBJ_POOL[$child]+_} ]] && echo yes || echo no)"
unset -n cv
declare -n ev=$child
printf 'before: engine power=%s\n' "${ev[power]}"
unset -n ev

xo_obj_bury "$car"

printf 'after: car_var=%s car_pool=%s engine_var=%s engine_pool=%s\n' \
    "$(declare -p "$car" >/dev/null 2>&1 && echo present || echo gone)" \
    "$([[ -n ${XO_OBJ_POOL[$car]+_} ]] && echo yes || echo no)" \
    "$(declare -p "$child" >/dev/null 2>&1 && echo present || echo gone)" \
    "$([[ -n ${XO_OBJ_POOL[$child]+_} ]] && echo yes || echo no)"
```

输出为：

```text
before: car=OBJ_11 name=sedan engine=OBJ_12
before: live car=yes live engine=yes
before: engine power=150
after: car_var=gone car_pool=no engine_var=gone engine_pool=no
```

`Car` 只在 `engine` 字段里保存 `OBJ_12`。执行 `xo_obj_bury OBJ_11` 时，`Car_retire` 会在父对象被移除之前 bury `OBJ_12`；之后两个变量和两个池条目都消失。

父对象也可以是树类。这时字段存储为 `{engine}$X` 这类包装键；单层读写使用 `xo_set` / `xo_get`，`retire` 中的所有权规则不变。

组合对象必须使用 `xo_obj_bury`，不能使用 `xo_obj_fire`。`retire` 不知道当前是 bury 还是 fire；如果 fire 父对象，父对象会留下，而子对象已被退役，之后 hire 回来的父对象会持有失效的子对象句柄。

## 系统的其余部分

- [类定义](classes.md)：扁平类与树类声明、元数据、注册、模板与验证。
- [对象与生命周期](objects.md)：born、bury、hire、fire、对象池、限制、具名句柄与类型检查。
- [方法与分派](methods.md)：方法函数、`xo_call`、`xo_dcall`、`xo_obj_call`、`xo_obj_call_all`，以及树字段辅助函数。
- [继承与 Mixin](mixins.md)：优先级、类级 Mixin、动态对象 Mixin，以及 `_init` / `_cleanup`。
- [调试与验证](debug.md)：严格初始化、类与对象检查，以及故障排查。
- [API 参考](api.md)：每个公共函数的签名、参数种类、`REPLY` 用法和返回状态。

快照是 `xoe.sh` 中的可选扩展，不属于 `xo.sh`。它添加 `xo_save` / `xo_load`，并为具有外部状态的对象调用从 `Base` 继承的 `save_state` / `load_state` 方法。快照约定参见[数据、二进制、快照与语法](../modules.md)。

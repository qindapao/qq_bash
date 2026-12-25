# 继承与 Mixin

`xo` 使用单继承。类在其 `{MIX}` 字段中列出一组只含方法的 Mixin，单个对象可以通过 `{OBJMIX}` 获得运行时能力。Mixin 从不注入字段。使用它的类必须声明其方法读取或写入的每个字段。

解析顺序是：

```text
class method  >  class-level mixin (left to right)  >  inherited method
```

`{MIX}` 列表会被继承，并在每个类上重新应用。因此，即使父类自己实现了同名方法，没有自身方法的子类也可以获得类级 Mixin 方法。完整解析规则见[方法与分派](methods.md)。

## 类级 Mixin

类级 Mixin 像树模板一样声明，但永远不会构建为对象：

```bash
readonly M_RingStaticTemplate='
    M_RingObj ->
        {CLS} => M_Ring
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'

M_Ring_ring () { REPLY=ring; }
M_Ring_tick () { REPLY=ring; }

XO_MIXIN_METHODS[M_Ring]='ring tick'
```

该定义不打印任何内容。模板用于提供 Mixin 的名称、`{REQUIRES}` 声明和文档；`xo_init` 不会根据它创建 `M_RingObj` 对象。在 `XO_MIXIN_METHODS` 中注册 Mixin 自身的公共方法。只有钩子的 Mixin 使用 `XO_MIXIN_METHODS[M_Name]=''`。

类通过在 `{MIX}` 中列出 Mixin 来使用它：

```bash
declare -gA HostObj=(
    ["{CLS}$X"]=Host
    ["{SUP}$X"]=Base
    ["{MIX}$X"]='M_Ring M_Other'
    ["{OBJMIX}$X"]=''
    [hits]=0
    [shield]=0
)
```

该定义不打印任何内容。在 `xo_init` 时，每个类会获得类似 `Host_ring` 的包装函数，用于调用 `M_Ring_ring`。如果类已经拥有 `Host_ring`，则保留它自己的函数。`{MIX}` 中第一个提供该方法的 Mixin 胜出。私有 Mixin 函数 `M_Ring__helper`（双下划线）不会被注入。

Mixin 使用的字段（例如上面的 `shield`）必须由宿主类声明。`{REQUIRES}` 行记录这些依赖；例如 `{REQUIRES} => FLT=1 shield`。框架只强制执行 `FLT=1` / `FLT=0` 的形态检查。其后的依赖名称只是文档，不是运行时验证。

- `{REQUIRES} => FLT=1 ...` 仅允许扁平类。
- `{REQUIRES} => FLT=0 ...` 仅允许树类。
- 省略 `FLT` 表示两种形态都允许；此时 Mixin 实现必须自行处理普通字段键和包装字段键。

`FLT` 标记通常位于首位。当类 Mixin 列表被注入以及添加对象 Mixin 时，不匹配会被拒绝。下面描述的 `_init` 和 `_cleanup` 钩子属于对象级 Mixin；类级 Mixin 方法在 `xo_init` 时注入，该注入过程不会调用它们的钩子函数。

<a id="object-level-mixins"></a>

## 对象级 Mixin

对象级 Mixin 在运行时添加到单个存活对象。类必须具有生效的 `{OBJMIX}` 字段：该字段可以是自身的或继承的，初始值为空。扁平类写入 `["{OBJMIX}$X"]=''`；树类写入模板行 `{OBJMIX} => `，末尾带一个空格。

没有该字段时，`xo_obj_mixin_add` 会拒绝调用。这是有意为之：直接写入 `{OBJMIX}$X` 会创建树遍历器和 `x_dump` 看不到的键。请使用公共的添加/删除函数：

```text
xo_obj_mixin_add    OBJ M_A [M_B ...]
xo_obj_mixin_delete OBJ [M_A ...]
xo_obj_mixin_list   OBJ
```

- 添加多个名称时，按参数顺序应用。该顺序就是它们的优先级：对于 `xo_obj_call`，方法的第一个提供者胜出。移除并重新添加一个 Mixin 会将它移到优先级顺序的末尾。
- 添加对象已经拥有的能力是幂等的。它的 `_init` 不会再次运行。
- 一次性能力可以在 `_init` 内部自行移除。添加循环会继续处理剩余参数，之后单独再添加一次可以再次触发它。
- 在一次添加调用中重复名称是调用方错误，会在注入任何内容之前被拒绝。
- 不带名称的删除会移除所有持有的对象 Mixin。未知名称会被忽略。一次删除调用中的重复名称会被拒绝。
- 删除后，每个方法的下一个提供者接管。如果没有提供者，`xo_obj_call` 回退到类包装函数。
- `xo_obj_call_all` 调用提供该方法的每个提供者，不回退到类。它不会调用类自身的方法。
- 对象级方法在添加 Mixin 时从 `XO_MIXIN_METHODS` 读取。之后定义新方法不会将其添加到现有路由。
- 没有公共方法的 Mixin 只有在具有 `_init` 钩子时才允许使用。
- 在添加时会针对类检查 Mixin 的形态。

每个对象级能力都可以提供两个可选的私有钩子：

```bash
M_Shield__init () {
    local -n s=$1
    s[shield]=1
}

M_Shield__cleanup () {
    local -n s=$1
    s[shield]=0
}
```

这些钩子定义不打印任何内容。完整函数名使用双下划线；它们不是公共方法，也永远不会由 `xo_obj_call` 路由。`_init` 在能力添加之后运行。`_cleanup` 在能力被删除移除之前、对象被回收之前以及对象被销毁之前运行。当对象自身的字段即将消失时，清理也会运行，因为能力可能修改过另一个对象或全局状态。框架不会回滚或传播钩子的返回状态。

对象初始没有任何能力。在 `xo_obj_born` 之后或 `<Class>_born` 内部添加初始能力；`born` 本身不会注入它们。

## 可运行的 Mixin 示例

在仓库根目录的新 shell 中运行此示例。它涵盖类级 Mixin、两个对象级 Mixin、幂等添加、钩子、扇出、删除/回收/销毁时的清理，以及缺少 `{OBJMIX}` 的错误。

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -ga MIXLOG=()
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
    MIXLOG+=(init:M_Shield)
}
M_Shield__cleanup () {
    local -n s=$1
    s[shield]=0
    MIXLOG+=(cleanup:M_Shield)
}
M_Fire_tick () { CALLS+=(fire); REPLY=fire; }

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

declare -gA HostObj=(
    ["{CLS}$X"]=Host
    ["{SUP}$X"]=Base
    ["{MIX}$X"]='M_Ring'
    ["{OBJMIX}$X"]=''
    [hits]=0
    [shield]=0
)
Host_born () {
    local -n s=$1
    s[hits]=${2:-0}
    s[shield]=0
}
Host_retire () { :; }
Host_hit () {
    local -n s=$1
    s[hits]=$(( s[hits] + 1 ))
    REPLY=host-hit
}

declare -gA NoMixObj=(
    ["{CLS}$X"]=NoMix
    ["{SUP}$X"]=Base
)

XO_RESET_FIELDS[Host]='hits shield'
XO_CLASS_FLAT_OBJ_VARS[HostObj]=1
XO_CLASS_METHODS[Host]='born hit retire'
XO_CLASS_FLAT_OBJ_VARS[NoMixObj]=1
XO_CLASS_METHODS[NoMix]=''
XO_MIXIN_METHODS[M_Ring]='ring tick'
XO_MIXIN_METHODS[M_Shield]='hit tick'
XO_MIXIN_METHODS[M_Fire]='tick'

xo_init 1

host_state () {
    local h=$1
    local -n r=$h
    printf '%s: hits=%s shield=%s\n' "$h" "${r[hits]}" "${r[shield]}"
    unset -n r
}

xo_obj_born_named OBJ_host Host 2

printf '%s\n' '--- class-level mixin ---'
xo_call OBJ_host tick
printf 'xo_call tick=%s\n' "$REPLY"
xo_call OBJ_host hit
printf 'xo_call hit=%s\n' "$REPLY"

printf '%s\n' '--- object-level M_Shield ---'
xo_obj_mixin_list OBJ_host
printf 'before list=[%s]\n' "$REPLY"
host_state OBJ_host
xo_obj_mixin_add OBJ_host M_Shield
xo_obj_mixin_add OBJ_host M_Shield
xo_obj_mixin_list OBJ_host
printf 'after add list=[%s]\n' "$REPLY"
printf 'hooks=%s\n' "${MIXLOG[*]}"
host_state OBJ_host
xo_obj_call OBJ_host hit
printf 'xo_obj_call hit=%s\n' "$REPLY"
xo_call OBJ_host hit
printf 'xo_call hit=%s\n' "$REPLY"
xo_obj_call OBJ_host tick
printf 'xo_obj_call tick=%s\n' "$REPLY"
host_state OBJ_host

printf '%s\n' '--- fan-out M_Fire ---'
xo_obj_mixin_add OBJ_host M_Fire
CALLS=()
xo_obj_call_all OBJ_host tick
printf 'CALLS=%s\n' "${CALLS[*]}"

printf '%s\n' '--- delete M_Shield ---'
xo_obj_mixin_delete OBJ_host M_Shield
xo_obj_mixin_list OBJ_host
printf 'list=[%s]\n' "$REPLY"
printf 'hooks=%s\n' "${MIXLOG[*]}"
host_state OBJ_host
xo_obj_call OBJ_host hit
printf 'xo_obj_call hit=%s\n' "$REPLY"

xo_obj_mixin_delete OBJ_host M_Fire
CALLS=()
REPLY=sentinel
xo_obj_call_all OBJ_host tick
printf 'no object mixins: CALLS=%s REPLY=%s status=%s\n' \
    "${CALLS[*]:-empty}" "$REPLY" "$?"

printf '%s\n' '--- fire cleanup ---'
xo_obj_born_named OBJ_mixfire Host
xo_obj_mixin_add OBJ_mixfire M_Shield
host_state OBJ_mixfire
MIXLOG=()
xo_obj_fire OBJ_mixfire
printf 'hooks=%s\n' "${MIXLOG[*]}"
host_state OBJ_mixfire
xo_fire_stats Host

printf '%s\n' '--- bury cleanup ---'
xo_obj_born_named OBJ_mixbury Host
xo_obj_mixin_add OBJ_mixbury M_Shield
host_state OBJ_mixbury
MIXLOG=()
xo_obj_bury OBJ_mixbury
printf 'hooks=%s\n' "${MIXLOG[*]}"
printf 'OBJ_mixbury var=%s\n' \
    "$(declare -p OBJ_mixbury >/dev/null 2>&1 && echo present || echo gone)"

printf '%s\n' '--- missing OBJMIX ---'
xo_obj_born_named OBJ_nomix NoMix
if xo_obj_mixin_add OBJ_nomix M_Shield 2>&1; then
    printf 'add unexpectedly succeeded\n'
else
    printf 'add failed as expected\n'
fi
```

```text
--- class-level mixin ---
xo_call tick=ring
xo_call hit=host-hit
--- object-level M_Shield ---
before list=[]
OBJ_host: hits=3 shield=0
after add list=[M_Shield]
hooks=init:M_Shield
OBJ_host: hits=3 shield=1
xo_obj_call hit=shield-hit
xo_call hit=host-hit
xo_obj_call tick=shield:2
OBJ_host: hits=4 shield=2
--- fan-out M_Fire ---
CALLS=shield fire
--- delete M_Shield ---
list=[M_Fire]
hooks=init:M_Shield cleanup:M_Shield
OBJ_host: hits=4 shield=0
xo_obj_call hit=host-hit
no object mixins: CALLS=empty REPLY=sentinel status=0
--- fire cleanup ---
OBJ_mixfire: hits=0 shield=1
hooks=cleanup:M_Shield
OBJ_mixfire: hits=0 shield=0
Host             1 / 512
--- bury cleanup ---
OBJ_mixbury: hits=0 shield=1
hooks=cleanup:M_Shield
OBJ_mixbury var=gone
--- missing OBJMIX ---
[ERR] xo: class 'NoMix' must declare '{OBJMIX} => ' to use object mixins
Call stack:
  1: xo_obj_mixin_add() at ./src/bashlib/xo.sh:2007
add failed as expected
```

类级 `M_Ring` 提供 `tick`。对象级 `M_Shield` 仅对 `xo_obj_call` 覆盖 `hit`；`xo_call` 仍继续使用 `Host_hit`。第二次添加是无操作，不会记录第二次 `_init`。删除时的清理会清除 `shield` 并仅移除该能力。扇出先运行 `M_Shield`，再按添加顺序运行 `M_Fire`。fire 和 bury 都会运行清理，bury 随后移除整个变量。`NoMix` 没有 `{OBJMIX}` 字段，因此添加会在创建路由之前被拒绝。

## 继承交互

单继承由 `{SUP}` 声明。子类会接收父类的字段和生效方法，子类自身的字段和方法优先。同名字段会覆盖；树容器会按照[类定义](classes.md)中的形态规则合并。来自 `{MIX}` 的类级 Mixin 会重新应用到子类，这就是为什么除非子类声明自己的方法，否则 Mixin 可以覆盖父类自身的方法。对象级 Mixin 不会被继承：它们属于单个对象，并会在 bury/fire 清理时被移除。

Mixin 是行为，而不是类型。`xo_is_a` 只检查类继承关系，从不检查 Mixin 是否存在。

## 调用边界

类与 Mixin 不是彼此隔离、不能调用的两套世界；它们通过公开方法协作，但边界必须清楚：

- 类方法可以调用 Mixin 提供的公开方法。类级 Mixin 的方法进入类方法解析，使用 `xo_call`；对象级 Mixin 只能通过 `xo_obj_call` / `xo_obj_call_all` 看到。
- Mixin 方法可以调用宿主类的公开方法，使用 `xo_call "$obj" method`；不要直接调用 `Class_method` 或类的私有 helper。
- Mixin 方法调用其他公开方法时同样走公开分派；不要直接调用其他 Mixin 的 `M_...` 实现或私有 helper。
- `xo_super` 只沿 `{SUP}` 类继承链查找父类同名方法，不查 `{MIX}`、不参与 Mixin MRO，也不能在 Mixin 方法中调用。
- 结论：**类与 Mixin 可以通过公开方法相互协作，但只能走公共分派；继承/super 与 Mixin 解析相互隔离。**

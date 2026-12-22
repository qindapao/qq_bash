# 方法与分派

方法是普通的 Bash 函数。第一个参数是对象句柄；通常函数体用 `local -n self=$1` 绑定它。其余参数跟在句柄之后。公共方法命名为 `<Class>_<method>` 或 `<Mixin>_<method>`；双下划线（例如 `Card__helper`）表示私有辅助函数，它不会被注入或继承。

公共注册表只列出类或 Mixin 自身定义的方法。类的继承方法和类级 Mixin 方法由 `xo_init` 添加。注册规则见[类定义](classes.md)和[继承与 Mixin](mixins.md)。

## 直接调用

对于已知类，最快的调用是普通函数 `Card_act "$obj" 7`。该调用本身不打印任何内容；下面的可运行示例会打印留在 `REPLY` 中的值。直接调用绕过所有分派。它也会绕过对象级 Mixin：直接调用 `Card_act` 永远不会考虑通过 `xo_obj_mixin_add` 添加的能力。

## 类级解析顺序

`xo_init` 构建类时，会按以下顺序解析每个方法：

```text
1. the class's own function          Class_method
2. the first class-level mixin       M_Mixin_method, left to right in {MIX}
3. the inherited effective method    the parent's final implementation
```

类定义自己的函数，可同时覆盖 Mixin 和继承。`{MIX}` 列表会被继承，并在每个类上重新应用，因此 Mixin 可以覆盖父类自己实现的方法。下面的示例通过 `speak` 展示了这一点：`Root_speak` 存在，但在 `Card` 中 `M_Alpha_speak` 胜出。

生成的类方法只是一个分派器。例如，如果 `Card` 从 `M_Alpha` 获得 `tick`，那么 `Card_tick` 会调用 `M_Alpha_tick`。`xo_dcall` 跳过这一生成层，直接调用最终实现。

## 分派辅助函数

```text
xo_call        class-level dispatch; no object-level mixins
xo_dcall       final class/mixin implementation; no object-level mixins
xo_obj_call    first object-level mixin that provides the method, else class
xo_obj_call_all every object-level mixin that provides the method; no class
```

| 辅助函数 | 类方法 | 类级 Mixin | 继承 | 对象级 Mixin |
|---|---|---|---|---|
| `xo_call` | 是 | 是 | 是 | 否 |
| `xo_dcall` | 是 | 是，最终实现 | 是，最终实现 | 否 |
| `xo_obj_call` | 回退 | 回退 | 回退 | 第一个持有者 |
| `xo_obj_call_all` | 否 | 否 | 否 | 每个持有者 |

对象级 Mixin 只由 `xo_obj_call` 和 `xo_obj_call_all` 检查。例如，如果 `M_Shield` 提供 `act`，而类自身也有 `act`，则 `xo_obj_call` 运行 `M_Shield_act`，而 `xo_call` 和 `xo_dcall` 仍运行类实现。移除最后一个对象级提供者后，`xo_obj_call` 会回退到类包装函数。

`xo_obj_call_all` 有意不提供类回退。它用于扇出钩子，其中每个能力都必须执行自己的状态维护；没有此类钩子的类不应被静默地作为默认实现调用。如果没有匹配项，调用不执行任何操作，并且仍然成功。

四个辅助函数都会转发方法的参数。它们原样返回所选方法的状态。它们不会清空 `REPLY`；返回值的方法会设置它。对已死亡或无效句柄的分派不会针对对象池进行检查：它可能变成 Bash 的“command not found”失败。如果句柄可能已失效，请在调用前检查 `XO_OBJ_POOL[$obj]`。

## 可运行的分派示例

在仓库根目录的新 shell 中运行此示例。它定义一条小型继承链、类级 Mixin 和对象级 Mixin，然后打印每一步的解析结果。

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -ga CALLS=()

Root_born () { :; }
Root_retire () { :; }
Root_speak () { REPLY=root; }

M_Alpha_act () { REPLY=alpha-act; }
M_Alpha_speak () { REPLY=alpha-speak; }
M_Alpha_tick () { REPLY=alpha; }
M_Beta_tick () { REPLY=beta; }

M_Shield_act () { REPLY=shield-act; }
M_Shield_tick () { CALLS+=(shield); REPLY=shield; }
M_Fire_tick () { CALLS+=(fire); REPLY=fire; }

readonly M_AlphaStaticTemplate='
    M_AlphaObj ->
        {CLS} => M_Alpha
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'
readonly M_BetaStaticTemplate='
    M_BetaObj ->
        {CLS} => M_Beta
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'
readonly M_ShieldStaticTemplate='
    M_ShieldObj ->
        {CLS} => M_Shield
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'
readonly M_FireStaticTemplate='
    M_FireObj ->
        {CLS} => M_Fire
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'

declare -gA RootObj=(
    ["{CLS}$X"]=Root
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
)

declare -gA CardObj=(
    ["{CLS}$X"]=Card
    ["{SUP}$X"]=Root
    ["{MIX}$X"]='M_Alpha M_Beta'
    ["{OBJMIX}$X"]=''
)

Card_act () { REPLY=card; }

XO_CLASS_FLAT_OBJ_VARS[RootObj]=1
XO_CLASS_METHODS[Root]='born retire speak'
XO_CLASS_FLAT_OBJ_VARS[CardObj]=1
XO_CLASS_METHODS[Card]='act'
XO_MIXIN_METHODS[M_Alpha]='act speak tick'
XO_MIXIN_METHODS[M_Beta]='tick'
XO_MIXIN_METHODS[M_Shield]='act tick'
XO_MIXIN_METHODS[M_Fire]='tick'

xo_init 1

xo_obj_born_named OBJ_card Card

printf '%s\n' '--- resolution ---'
Card_act OBJ_card
printf 'direct act=%s\n' "$REPLY"
xo_call OBJ_card act
printf 'xo_call act=%s\n' "$REPLY"
xo_call OBJ_card speak
printf 'xo_call speak=%s\n' "$REPLY"
xo_call OBJ_card tick
printf 'xo_call tick=%s\n' "$REPLY"
xo_obj_call OBJ_card act
printf 'xo_obj_call act=%s\n' "$REPLY"

printf '%s\n' '--- add M_Shield ---'
xo_obj_mixin_add OBJ_card M_Shield
xo_obj_mixin_list OBJ_card
printf 'list=%s\n' "$REPLY"
xo_call OBJ_card act
printf 'xo_call act=%s\n' "$REPLY"
xo_obj_call OBJ_card act
printf 'xo_obj_call act=%s\n' "$REPLY"
xo_dcall OBJ_card tick
printf 'xo_dcall tick=%s\n' "$REPLY"

printf '%s\n' '--- add M_Fire ---'
xo_obj_mixin_add OBJ_card M_Fire
CALLS=()
xo_obj_call_all OBJ_card tick
rc=$?
printf 'call_all status=%s CALLS=%s\n' "$rc" "${CALLS[*]}"
xo_call OBJ_card tick
printf 'xo_call tick=%s\n' "$REPLY"

printf '%s\n' '--- remove object mixins ---'
xo_obj_mixin_delete OBJ_card M_Shield M_Fire
CALLS=()
REPLY=sentinel
xo_obj_call_all OBJ_card tick
rc=$?
printf 'call_all status=%s REPLY=%s CALLS=%s\n' \
    "$rc" "$REPLY" "${CALLS[*]:-empty}"
xo_obj_call OBJ_card tick
printf 'xo_obj_call tick=%s\n' "$REPLY"
```

```text
--- resolution ---
direct act=card
xo_call act=card
xo_call speak=alpha-speak
xo_call tick=alpha
xo_obj_call act=card
--- add M_Shield ---
list=M_Shield
xo_call act=card
xo_obj_call act=shield-act
xo_dcall tick=alpha
--- add M_Fire ---
call_all status=0 CALLS=shield fire
xo_call tick=alpha
--- remove object mixins ---
call_all status=0 REPLY=sentinel CALLS=empty
xo_obj_call tick=alpha
```

终端记录显示，类自身的 `Card_act` 胜过 `M_Alpha_act`，而 `M_Alpha_speak` 胜过继承的 `Root_speak`。`M_Alpha_tick` 胜过 `M_Beta_tick`，因为它在 `{MIX}` 中更靠前。添加 `M_Shield` 会改变 `xo_obj_call act`，但不会改变 `xo_call` 或 `xo_dcall`。`xo_obj_call_all` 按注册顺序（`shield fire`）运行对象提供者。两者都被移除后，`xo_obj_call_all` 会让 `REPLY` 保持为哨兵值，并且不调用类的 `tick`。

<a id="tree-field-helpers"></a>

## 树字段辅助函数

`xo_set`、`xo_qset` 和 `xo_get` 仅用于树类。它们一次操作一个包装字段。扁平类不使用这些辅助函数：它们的固定字段和动态命名空间键都是普通的关联数组键；参见[扁平动态属性](classes.md#flat-dynamic-attributes)。

```text
xo_set HANDLE FIELD = VALUE ...
xo_qset HANDLE FIELD = VALUE ...
xo_get HANDLE FIELD :- VARIABLE ...
```

每个三元组的中间标记只是语法性的，会被忽略。`xo_set` 是声明字段的安全设置函数；如果字段缺失，它可以通过 `x` 插入路径创建字段，但在运行时创建字段仍是类声明之外的临时字段。`xo_qset` 直接写入包装键，只能用于已经存在的字段；否则它会创建一个树遍历器看不到的幽灵键。`xo_get` 写入具名的 shell 变量，不使用 `REPLY`。接收变量不能命名为 `_xo_obj`。

始终传入完整的三元组。设置函数的循环不会验证剩余参数的数量；不完整的一组可能使 `xo_set` 或 `xo_qset` 空转。传给 `xo_get` 的末尾不完整组会被忽略。

下面是在新 shell 中可运行的树示例。它使用 `xo_get` 打印字段在操作前后的值，以便看到效果。

```bash
. ./src/bashlib/xo.sh >/dev/null

readonly TreeNodeStaticTemplate='
    TreeNodeObj ->
        {CLS} => TreeNode
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {rank} => 0
'

XO_CLASS_TREE_TMPL_VARS[TreeNodeStaticTemplate]=1
XO_CLASS_METHODS[TreeNode]=''

xo_init 1
xo_obj_born_named OBJ_node TreeNode

xo_get OBJ_node rank :- before
printf 'before rank=%s\n' "$before"
xo_set OBJ_node rank = 7
xo_get OBJ_node rank :- after_set
printf 'after set rank=%s\n' "$after_set"
xo_qset OBJ_node rank = 9
xo_get OBJ_node rank :- after_qset
printf 'after qset rank=%s\n' "$after_qset"
xo_get OBJ_node missing :- got_missing
printf 'missing=%q\n' "$got_missing"
```

```text
before rank=0
after set rank=7
after qset rank=9
missing=''
```

`xo_set` 和 `xo_qset` 不使用 `REPLY`；它们的可见效果是对象字段被更改。`xo_qset` 是底层快速路径，不是 `xo_set` 的常规替代品。在热循环中，直接写入已存在的键。

## 继承的方法与钩子

每个类最终都继承 `Base`。`Base` 提供无操作的 `born` 和 `retire`、`print`，以及快照钩子 `save_state` / `load_state`。`BaseX` 是树类的根，并用 `x_dump` 覆盖 `print`。类自身的覆盖必须列在 `XO_CLASS_METHODS` 中；继承的方法不得复制到子类的注册表中。

要查看生效方法表的更高层视图，请使用 `xo_class_methods_print` 和 `xo_debug_classes`；参见[调试与验证](debug.md)。

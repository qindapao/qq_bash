# 调试与验证

`xo` 将类和对象保存在普通 Bash 变量中。诊断函数会打印这些数据的有用视图，而无需调试器。系统行为仍由注册和生命周期约定定义；使用这些工具查看运行时实际构建了什么。

## 严格初始化

在开发期间调用 `xo_init 1`。它会把注册表与实际类变量和公共函数进行比较：

```text
class variable suffixes        *Obj, *StaticTemplate
class method functions        <Class>_<method>, excluding <Class>__<private>
mixin method functions        <Mixin>_<method>, excluding <Mixin>__<private>
```

该检查是精确的，且与顺序无关。它能捕获缺失的注册、多余的类或 Mixin、未列出的方法函数、已列出但没有函数的方法、重复名称，以及扁平类与树模板不匹配。快速形式（不带参数的 `xo_init`）仍会检查继承环、缺失的父类、混合形态、模板冲突和 `FLT` 不匹配；它跳过对所有函数和变量的反向扫描。

该检查只运行一次：成功初始化之后，再调用 `xo_init 1` 是无操作。下面是一个完整的失败运行：

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -gA BrokenObj=(
    ["{CLS}$X"]=Broken
    ["{SUP}$X"]=Base
)

Broken_born () { :; }
Broken_retire () { :; }
Broken_unregistered () { :; }

XO_CLASS_FLAT_OBJ_VARS[BrokenObj]=1
XO_CLASS_METHODS[Broken]='born retire'

xo_init 1 2>&1
printf 'status=%s\n' "$?"
```

```text
[ERR] XO_CLASS_METHODS key:Broken value:born retire, xo_class_methods key:Broken value:born retire unregistered
Call stack:
  1: _xo_assoc_equal() at ./src/bashlib/xo.sh:1244
  2: _xo_check_statement_match() at ./src/bashlib/xo.sh:1264
  3: xo_init() at ./src/bashlib/xo.sh:1278
status=1
```

错误指出了比较的两侧：`Broken` 的已注册方法是 `born retire`，而扫描发现的是 `born retire unregistered`。失败的初始化会报告失败并打印诊断；不要继续使用该 shell 的类系统。

严格初始化不会验证 `FLT` 标记之后的 `{REQUIRES}` 依赖字段名。这些名称只是文档。它也不检查 Mixin 钩子的返回值是否有意义。

## 类视图

下面的类用于其余示例。设置代码块不打印任何内容；它定义一个扁平类、一个树类和一个类级 Mixin，然后初始化它们。

```bash
. ./src/bashlib/xo.sh >/dev/null

readonly M_TalkStaticTemplate='
    M_TalkObj ->
        {CLS} => M_Talk
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'

M_Talk_tick () { REPLY=tick; }

readonly NodeStaticTemplate='
    NodeObj ->
        {CLS} => Node
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {hp} => 0
        {stats}
            {wins} => 0
'

Node_born () {
    local -n s=$1
    s["{name}$X"]=${2:-unnamed}
}

declare -gA AnimalObj=(
    ["{CLS}$X"]=Animal
    ["{SUP}$X"]=Base
    ["{MIX}$X"]='M_Talk'
    ["{OBJMIX}$X"]=''
    [name]=cat
    [hp]=10
)

Animal_born () {
    local -n s=$1
    s[name]=${2:-cat}
    s[hp]=10
}
Animal_speak () { REPLY=meow; }

XO_CLASS_FLAT_OBJ_VARS[AnimalObj]=1
XO_CLASS_TREE_TMPL_VARS[NodeStaticTemplate]=1
XO_CLASS_METHODS[Animal]='born speak'
XO_CLASS_METHODS[Node]='born'
XO_MIXIN_METHODS[M_Talk]='tick'

xo_init 1
```

### `xo_class_methods_print`

`xo_class_methods_print CLASS` 为每个生效方法打印一行，并标明来源。在设置之后运行它：

```bash
xo_class_methods_print Animal
```

```text
born                     (own)
speak                    (own)
tick                     (from mixin M_Talk)
print                    (inherited from Base)
retire                   (inherited from Base)
save_state               (inherited from Base)
load_state               (inherited from Base)
```

对于类自身的函数，标签为 `own`；对于类级 Mixin 注入，标签为 `from mixin M_...`；对于通过父类链到达的最终实现，标签为 `inherited from <Class>`。

### `xo_dump_inher_chain`

`xo_dump_inher_chain` 打印规范的继承树。当调试视图过大时，它很有用。该终端记录是原始转储：

```bash
xo_dump_inher_chain
```

```text
XO_CLASS_INHER_TREE(1) ->
    {Base}
        {Animal} => null\u001c
        {BaseX}
            {Node} => null\u001c
    max_index => 6
```

`\u001c` 标记是转义后的 `$X` 分隔符，它结束 x 树的 `X_VALUE_NULL` 叶子。该树本身是普通的 `x` 数据。

### `xo_debug_classes`

`xo_debug_classes [INDENT]` 构建一棵包含元数据、生效属性、生效方法和类级 Mixin 的临时树，然后打印它。以下是前 22 行，涵盖 `Animal` 部分：

```bash
xo_debug_classes 2 | head -n 22
```

```text
_xd_tree(1) ->
  {Base}
    {Animal}
      {@META}
        {SUP} => Base
        {FLT} => 1
        {CLS} => Animal
        {OBJMIX} =>
        {MIX} => M_Talk
      {@ATTRIBUTES}
        {hp} => 10
        {name} => cat
      {@FUNCTIONS}
        {born} => own
        {speak} => own
        {tick} => M_Talk
        {print} => Base
        {retire} => Base
        {save_state} => Base
        {load_state} => Base
      {@MIXINS}
        {M_Talk} => 1
```

完整的转储会继续包含 `BaseX`、`Node`、根元数据，以及已注册 Mixin 及其公共方法的 `{__MIXINS}` 清单。调试树是一次性的；它不会更改 `XO_CLASS_INHER_TREE`、类对象或方法表。它对于游戏循环来说开销过大。

解释：

- `{@META}` 复制类的元数据键，包括类级 `{MIX}` 和 `{OBJMIX}` 值。
- `{@ATTRIBUTES}` 列出生效的用户字段。继承字段也会出现在这里；转储不会记录它们由哪个祖先定义。
- `{@FUNCTIONS}` 将每个生效方法映射到 `own`、某个祖先类或某个 Mixin。方法来源是最终实现，而不是直接父类。
- `{@MIXINS}` 列出类级 `{MIX}` 条目。
- 对象级 Mixin 不属于类调试树。它们属于单个对象；请使用 `xo_obj_mixin_list` 检查它们。
- `{@...}` 键保留给调试部分，因此名为 `META`、`ATTRIBUTES`、`FUNCTIONS` 或 `MIXINS` 的用户字段不会与它们冲突。

## 对象视图

对象状态与类视图分开。该代码块创建一个 `Animal`，显示其空的对象 Mixin 列表和存活的池条目，创建一个 `Node` 并转储其树，然后回收 `Animal` 以展示变量与对象池的区别以及市场计数。

```bash
(
    xo_obj_born_named OBJ_animal Animal
    xo_obj_mixin_list OBJ_animal
    printf 'object_mixins=[%s]\n' "$REPLY"
    printf 'live=%s class=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_animal]+_} ]] && echo yes || echo no)" \
        "${XO_OBJ_POOL[OBJ_animal]}"

    xo_obj_born_named OBJ_node Node Oak
    printf '%s\n' '--- x_dump OBJ_node ---'
    x_dump OBJ_node '' 2 10

    xo_fire_stats Animal
    xo_obj_fire OBJ_animal
    printf 'after fire: pool=%s var=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_animal]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_animal >/dev/null 2>&1 && echo present || echo gone)"
    xo_fire_stats Animal
)
```

```text
object_mixins=[]
live=yes class=Animal
--- x_dump OBJ_node ---
OBJ_node(1) ->
  {CLS} => Node
  {FLT} => 0
  {MIX} =>
  {SUP} => BaseX
  {hp} => 0
  {name} => Oak
  {stats}
    {wins} => 0
  max_index => 10
Animal           0 / 512
after fire: pool=gone var=present
Animal           1 / 512
```

`xo_obj_mixin_list` 只报告对象级 Mixin；类级 `M_Talk` 在类视图中，不在这里。由于 `Node` 是树类，`x_dump` 会打印树的包装字段。回收之后，`OBJ_animal` 作为变量仍然存在，但对象池不再认为它存活，市场计数为一。使用 `xo_obj_hire` 将实体取回，或使用 `xo_fire_clear` 将其丢弃。

其他有用的检查：

- `declare -p "$obj"` 打印对象的关联数组及其内部树元数据。对于扁平对象，这是普通数组；对于树对象，它包含 `max_index` 等 `x` 记录信息。
- `XO_OBJ_POOL[$obj]` 给出存活对象的类，并确认对象存活。
- `xo_fire_stats Class` 显示市场计数和上限。
- `xo_obj_mixin_list "$obj"` 显示该对象上的运行时能力。
- `xo_class_methods_print Class` 和 `xo_debug_classes` 显示类一侧的信息。

## 常见失败

当字段或方法的行为异常时，按顺序检查以下各项：

1. 字段是否在类定义中声明？扁平类使用普通键；树类使用 `{field}$X` 键。
2. 类是否注册在正确的表中，每个自身公共方法是否列在 `XO_CLASS_METHODS` 中？
3. `xo_init` 是否在所有声明之后运行？第二次 `xo_init` 不会纳入之后添加的类。
4. 树类在添加对象 Mixin 之前是否具有生效的 `{OBJMIX}` 字段？扁平类使用 `["{OBJMIX}$X"]=''`；树类需要带尾随空格的模板行。
5. 句柄在 `XO_OBJ_POOL` 中是否仍然存活？已回收的句柄保留其变量，但不是存活对象。
6. `xo_init 1` 是否报告注册或形态错误？请修复声明，而不是在调用点添加变通方法。

对象系统的回归测试位于 `test/bashlib/test_xo_*.sh`；注册约定由 `test_xo_register_contract.sh` 覆盖，类调试树由 `test_xo_debug_classes.sh` 覆盖。更改类或 Mixin 注册后请运行它们。

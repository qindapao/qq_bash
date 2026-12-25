# 类定义

类具有以下两种形态之一：

- **扁平类**直接定义为名为 `<Class>Obj` 的关联数组。它们的字段是 `hp` 这类普通键。
- **树类**通过名为 `<Class>StaticTemplate` 的模板定义。`xo_init` 会构建它们。它们的字段保留 `{hp}$X` 这类包装键，并且可以包含嵌套对象和数组。

在定义类时选择形态，并在每条继承链中保持同一种形态。扁平类必须定义为 `<Class>Obj`；树类必须用模板定义。`xo_init` 会拒绝定义方式不匹配的情况，以及拥有用户字段的扁平类的树类子类。在子类中改变形态不是受支持的迁移路径；真正需要嵌套数据时优先使用组合。扁平类可以用动态命名空间键模拟浅层分组，见[扁平动态属性](#flat-dynamic-attributes)。

扁平类是小记录和热点对象的常规选择。树类用于嵌套数据，并以 `BaseX` 为根。

## 扁平类

扁平类是一个普通的关联数组。类元数据使用包装键，而用户字段使用普通键：

```bash
declare -gA UnitObj=(
    ["{CLS}$X"]=Unit
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [hp]=10
    [hits]=0
)

Unit_born () {
    local -n self=$1
    self[hits]=0
}

Unit_hit () {
    local -n self=$1
    self[hits]=$(( self[hits] + 1 ))
    self[hp]=$(( self[hp] - ${2:-1} ))
    REPLY=${self[hp]}
}

Unit_retire () { :; }

XO_CLASS_FLAT_OBJ_VARS[UnitObj]=1
XO_CLASS_METHODS[Unit]='born hit retire'
```

该定义不打印任何内容。在完整程序中，它后面会接 `xo_init` 和对象创建；README 中有完整的端到端运行示例。

对象的用户字段是 `self[hp]` 和 `self[hits]`。扁平类对象中没有 `x` 树节点，`x` 树的访问函数也不适用于它。

如果父类已经提供 `{MIX}` 和 `{OBJMIX}`，则可以省略它们，但显式声明能让意图更清楚。希望使用对象级 Mixin 的类必须具有生效的 `{OBJMIX}` 字段；参见[继承与 Mixin](mixins.md#object-level-mixins)。

## 树类

树类声明为单引号模板字符串：

```bash
readonly NodeStaticTemplate='
    NodeObj ->
        {CLS} => Node
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {hp} => 10
        {stats}
            {wins} => 0
            {losses} => 0
        {tags}
            o = starter
            o = local
'

Node_born () {
    local -n self=$1
    self["{name}$X"]=${2:-unnamed}
}

XO_CLASS_TREE_TMPL_VARS[NodeStaticTemplate]=1
XO_CLASS_METHODS[Node]='born'
```

该定义不打印任何内容。README 中的树类终端记录展示了同一声明被初始化、创建、读取和销毁的过程。

模板由 `xo_init` 解析一次。它会创建类对象 `NodeObj`，而在定义时不会为每个实例创建 `x` 树。每次 `born` 都会将类对象复制到新实例中，因此用户字段使用包装键读写：

```bash
local -n self=$1
self["{hp}$X"]=5
```

这些是方法片段；它们自身不打印任何内容。嵌套字段使用正常的 `x` 路径语法。README 的树类终端记录展示了 `x_get_leaf` 打印嵌套值；完整的 `x` 路径形式记录在 [`x` 树](../x/README.md) 中。

类级 `{MIX}` 元数据行遵循相同的模板规则。如果树类使用类级 Mixin，请在 `=>` 后放置非空列表，例如 `{MIX} => M_Ring M_Dash`。

### 模板语法

第一行给出生成的类对象的名称。从某种意义上说它是装饰性的，因为解析器通过 `StaticTemplate` 变量名识别模板，但约定是 `<Class>Obj ->`。

实践中重要的规则：

```text
{field} => value       scalar leaf; the value begins after the single space
{field}                a container; children are indented on the following lines
o = value              an array element
o                      an array element that is itself a container
# comment              ignored
```

- `=>` 后的空格是语法的一部分。`{field} => value` 行的值是 `value`。开头或结尾多余的空格会成为值的一部分。除非你确实需要，否则不要添加这些空格。
- 对于空字符串值，写成 `{field} => `，即 `=>` 后恰好一个空格，后面不再有其他内容。写成没有该空格的 `{field} =>` 是模板错误。这对空的 `{MIX}` 和 `{OBJMIX}` 字段很重要。
- 模板容器至少需要一个子项。没有子项的裸 `{field}` 行不会产生可用的节点。如果需要空对象或空数组，请在 `born` 中使用 `x` 插入辅助函数以及 `X_VALUE_NULL_OBJ` / `X_VALUE_NULL_ARR` 哨兵来创建。如果需要静态空容器，`x` 文档描述了哨兵形式。
- 模板值是静态的。它们会被反转义一次，因此模板中的 `\\` 会变成 `\`。解析模板时不会展开变量。
- `$X` 是物理键内部使用的分隔符。在模板中，解析器会为你添加 `{...}` 包装；请写 `{name}`，而不是 `"{name}$X"`。
- 较大的可变默认值最好在 `born` 中创建；每个实例都会复制类的默认树。

完整的 `x` 模板与树规则（包括值转义和空容器）位于 [`x` 树文档](../x/README.md) 中。对于支持对象级 Mixin 的树类，请使用带尾随空格的声明形式：`{OBJMIX} => `。

## 注册是强制的

每个类在 `xo_init` 之前都有三项注册义务：

```text
flat class      XO_CLASS_FLAT_OBJ_VARS[<Class>Obj]=1
tree class      XO_CLASS_TREE_TMPL_VARS[<Class>StaticTemplate]=1
every class     XO_CLASS_METHODS[<Class>]='own public methods'
```

例如：

```bash
XO_CLASS_FLAT_OBJ_VARS[UnitObj]=1
XO_CLASS_TREE_TMPL_VARS[NodeStaticTemplate]=1

XO_CLASS_METHODS[Unit]='born hit retire'
XO_CLASS_METHODS[Node]='born'
```

该注册不打印任何内容。注意，这些列表只包含类自身的方法；`Unit` 继承的 `print` 以及 `Node` 继承的方法不会列出。

方法列表的规则：

- 只列出由该类定义的方法，书写时不带 `<Class>_` 前缀。
- **不要**列出继承的方法。`xo_init` 会追加它们。
- **不要**列出由类级 Mixin 提供的方法。`xo_init` 会注入它们。
- 列出类的每个公共函数，包括对 `Base` 方法（如 `born`、`retire`、`print`、`save_state` 和 `load_state`）的覆盖。
- 对于没有自身公共方法的类，使用空字符串（`''`）。
- 也要注册每个 Mixin，即使它没有公共方法：

```bash
XO_MIXIN_METHODS[M_Ring]='ring tick'
XO_MIXIN_METHODS[M_OnlyHook]=''
```

该注册不打印任何内容。`M_OnlyHook` 是仅含钩子的 Mixin；它没有公共方法，但仍需要空的注册表项。

方法是名为 `<Class>_<method>` 或 `<Mixin>_<method>` 的公共函数。名称后带两个下划线的函数是私有的：`Unit__helper` 或 `M_Ring__setup`。私有函数不会列在注册表中，不会被继承，也不会注入类或对象。Mixin 生命周期钩子使用这种双下划线形式。

`Base` 和 `BaseX` 是内置的，并且已经注册。不要重新声明它们。`Base` 是扁平类的根，提供 `print`、`print_meta`、`born`、`retire`、`save_state` 和 `load_state`。`BaseX` 是树类的根，其 `print` 使用 `x_dump`。

## 类元数据

元数据键在扁平类和树类中都保持包装形式。`$X` 是内部的分隔符变量；不要用普通下划线或空格替换它。

| 键 | 值 | 说明 |
|---|---|---|
| `{CLS}$X` | 类名 | 必须与类对象名称匹配。 |
| `{SUP}$X` | 父类名 | 除 `Base` 外的每个类都必须非空。 |
| `{MIX}$X` | 以空格分隔的类级 Mixin | 会被继承；靠前的条目优先。 |
| `{OBJMIX}$X` | 运行时对象 Mixin 列表 | 使用对象 Mixin 时该字段必须存在，且初始为空。 |
| `{FLT}$X` | 扁平类为 `1`，树类为 `0` | 会被继承；`Base` 为 `1`，`BaseX` 为 `0`。 |

`{CLS}`、`{SUP}`、`{MIX}`、`{OBJMIX}` 和 `{FLT}` 是仅有的元数据键。不要添加其他键。它们不是普通用户字段，用户代码不应在运行时改写 `{CLS}`、`{SUP}` 或 `{FLT}`。

一个类只有一个父类。同名的子类字段会覆盖父类字段。对于树类，来自父类的嵌套容器会与子类的容器合并；在初始化时，用标量替换容器，或用非空容器替换标量，都会被拒绝。扁平类没有 `x` 树的嵌套字段；可以用动态键模拟一层浅分组。

固定字段属于类定义。声明方法读取或写入的每个固定字段；未声明的固定字段是约定错误。扁平类也可以使用动态命名空间键做浅层分组，见下文；框架同样不会验证这些键。固定公共字段优先使用小写蛇形命名，类私有字段使用 `_Class_` 前缀，Mixin 的私有字段使用 `_M_Mixin_` 前缀；这些只是命名建议，不是规则。用户字段名无论固定字段还是动态字段都不限制大小写；小写只是为了可读性。如果业务要求键使用大写或大小写混用，框架不做干涉。只有元键是精确、大小写敏感的保留名称。动态键是原始的关联数组键，可以大写或大小写混用。Mixin 从不添加字段，因此使用该 Mixin 的类必须声明其能力所需的状态。

<a id="flat-dynamic-attributes"></a>

### 扁平动态属性

> **警告：** 含有动态键的类比普通固定字段类更危险。框架只能看到普通的
> 关联数组条目，无法验证键格式、值类型、生命周期或索引列表；它也不会发现
> 过期键、缺失的索引项或与固定字段的冲突。正确性由调用方负责；只有在浅层
> 分组确实值得承担这些风险时才使用。

扁平类可以用动态关联数组键模拟一层浅嵌套。框架不保留分隔符，也不解析这些键。用户自己选定一个分隔符（例如 `|`），并在同一组属性中保持一致。例如，扁平类 `Slot` 的实例可以保留固定字段 `slots`，运行期生成如下键：

```bash
local -n self=$1

self['001|sn']=030WBE100001
self['001|pn']=03030WBE
self['002|sn']=030WBE100002
self['002|pn']=03030WBE

# 索引列表需要自己同步。
self[slots]='001 002'
```

`slots` 是普通固定字段；命名空间键是动态实例数据。框架不会验证、枚举或同步它们。动态键可以大写或大小写混用；框架不限制业务标识符的写法。

元键带有 `$X` 包装并按完整键精确匹配。用户动态键可以包含 `$X` 并用它作为自定义分隔符（例如 `slot${X}field`），也可以使用其他分隔符；只要完整键不恰好等于五个元键即可。`$X` 不是扁平用户键的禁用字符。

推荐把 `$X` 作为扁平动态键的分隔符，与 x 树保持同一套约定，例如 `slot${X}field`。这不是强制要求：扁平类不会解析这些键，具体采用 `$X`、`|` 还是其他分隔符，按业务数据和可读性选择即可。

这种模式只适用于扁平类和浅层分组。它不是 `x` 树：不要把这些键交给 `x_insert`、`xo_set`、`xo_qset` 或 `xo_get`，即使它们的文本形似 `{field}$X`。真正嵌套的结构请使用树类或对象组合。

动态键不是类定义字段。不要指望 `xo_obj_fire` 或 `XO_RESET_FIELDS` 自动清理它们；存在重置字段列表时，只会重置列表中的字段。请在 `retire` / `born` 中，或在复用对象前删除或重新初始化动态键。

## 公共方法与生命周期钩子

方法首先接收句柄。值的约定是通过 `REPLY` 返回；方法也可以写入标准输出。分派函数会返回方法的退出状态。

- `born` 在类字段被复制且对象进入对象池之后运行。它接收传给 `xo_obj_born` 的额外参数。`born` 失败会使 `xo_obj_born` 移除对象并令创建失败。
- `retire` 在对象离开世界时运行，销毁（bury）和回收（fire）都会运行。它应退役或释放对象拥有的任何东西。`retire` 失败会使 `xo_obj_bury` / `xo_obj_fire` 停止，并将对象留在对象池中。
- `save_state` 和 `load_state` 是普通钩子，供可选的 `xoe.sh` 快照使用。`Base` 提供无操作实现。born、bury、hire 或 fire 不会运行它们。
- `print` 继承自 `Base` 或 `BaseX`。通过方法调用调用它：`xo_call "$obj" print [indent] [mask]`。`Base` 打印扁平数组；`BaseX` 将树对象委托给 `x_dump`。两者都把类元键放在最上面，再打印用户字段。`print_meta` 同样可继承，只打印类元键，接收同样的 `[indent]` 参数。

`Base` 中的默认实现意味着，除非类需要不同行为，否则不必定义 `born`、`retire`、`save_state` 或 `load_state`。如果类确实定义了其中之一，请在 `XO_CLASS_METHODS` 中列出它。

## 使用 `xo_init` 验证

在开发期间使用严格形式：

```bash
xo_init 1
```

该调用成功时不打印任何内容。调试页面中有完整的失败终端记录。不带参数时，`xo_init` 使用快速构建路径。两种形式都会执行构建类树所需的结构检查：继承环、悬空父类、形态错误、树字段冲突以及 Mixin 形态不匹配。严格形式还会检查注册表与实际变量和公共函数是否一致。

严格检查会验证：

- 每个 `*Obj` / `*StaticTemplate` 类声明都注册在对应的类表中，并且没有缺失的注册项；
- 每个类注册都恰好包含名为 `<Class>_<method>` 的自身公共函数集合；
- 每个 Mixin 注册都恰好包含名为 `<Mixin>_<method>` 的自身公共函数集合；
- 任何类或 Mixin 的方法列表都不包含重复的方法名；
- 两个类表和方法表的键与扫描到的声明相同。

比较基于集合，而不是顺序。它不会验证 `FLT` 标记之后的 `{REQUIRES}` 字段名；那些名称只是文档。`FLT` 兼容性检查单独强制执行。

典型的严格检查失败：

```text
[ERR] XO_CLASS_METHODS key:Broken value:born retire, xo_class_methods key:Broken value:born retire unregistered
[ERR] XO_CLASS_METHODS[Dup] duplicate method: ping
[ERR] XO_CLASS_FLAT_OBJ_VARS keys:BaseObj xo_class_flat_obj_vars keys:BaseObj UnregObj
[ERR] Cls:FlatBad is flat: define FlatBadObj, StaticTemplate is tree-class only
[ERR] Cls:TreeBad is a tree class: use TreeBadStaticTemplate, not TreeBadObj
```

第一行之后会在标准错误上输出 `Call stack:` 诊断。前两个错误只由严格形式检查；形态错误由两种形式检查。失败的 `xo_init` 会报告失败。初始化失败后不要继续使用该类系统。

验证扫描还带来以下保留命名规则：

- 除非用户变量是类数据，否则不应以 `Obj` 或 `StaticTemplate` 结尾。否则严格验证会把它们视为类声明。
- 除非用户函数是该类的公共方法，否则不应以 `<Class>_` 开头。类需要的辅助函数应使用 `Class__helper` 名称（私有），或单独的 `common_*` 函数。
- 类名使用驼峰命名（CamelCase）；Mixin 名称使用 `M_` 加驼峰命名。`M_` 是保留的 Mixin 命名空间。

`xo_init` 成功之后，生效方法列表已经构建，分派函数也已存在。此后不要编辑注册表。要更改类，请启动新的 shell 并重新初始化。

## 可选快照

`xoe.sh` 是一个单独的可选文件。它保存对象数组状态、对象池、资源市场、对象 Mixin 路由以及任何数据层句柄，随后恢复它们。它会对每个对象调用 `save_state` / `load_state` 方法。类定义和函数不会存储在快照中；加载前请先 source 类文件并运行 `xo_init`。完整的快照约定参见[数据、二进制、快照与语法](../modules.md)。

# 类定义

类有两种形态。定义类时选择一种；不能在运行时在扁平类和树类之间切换。

## 扁平类

扁平类是一个名为 `<Cls>Obj` 的普通关联数组：

```bash
declare -gA EnemyObj=(
    [{CLS}$X]=Enemy
    [{SUP}$X]=Entity
    [{MIX}$X]=''
    [x]=0
    [y]=0
    [hp]=1
)
```

字段是普通键。元数据键仍使用 `$X` 包装：

```text
{CLS}$X     类名
{SUP}$X     父类
{MIX}$X     类级 Mixin 列表
{OBJMIX}$X  对象级 Mixin 列表（声明它才能允许对象 Mixin）
{FLT}$X     扁平/树标记
```

扁平类没有 `x` 树节点。它们的对象是普通关联数组。

## 树类

树类通过名为 `<Cls>StaticTemplate` 的模板声明，并在 `xo_init` 时构建为 `x` 树：

```bash
readonly DivisionStaticTemplate='
    DivisionObj ->
        {CLS} => Division
        {SUP} => BaseX
        {MIX} =>
        {FLT} => 0
        {name} => unnamed
        {teams} =>
'
```

树类实例使用包装后的字段键，例如 `{name}$X`。`{FLT} => 0` 标记用于区分树形态。树类用于嵌套数据；扁平类是小而固定记录的常规选择。

## 注册每个类

每个类都必须注册自身：

```bash
XO_CLASS_FLAT_OBJ_VARS[EnemyObj]=1
XO_CLASS_TREE_TMPL_VARS[DivisionStaticTemplate]=1
XO_CLASS_METHODS[Enemy]='born move'
XO_CLASS_METHODS[Division]='born'
```

注册表是类验证所使用的列表。如果一个方法作为函数存在，但未出现在 `XO_CLASS_METHODS` 中，那么启用验证时（`xo_init 1` 或调试路径）会报错。普通的 `xo_init` 不执行该反向检查。类列表应只包含该类定义的方法；继承和 Mixin 注入的方法由 `xo_init` 添加。

## 验证

`xo_init` 接受一个可选的调试标志。测试套件也会通过 `xo_init 1` 或调试 CLI 路径运行注册验证。重复名称、未注册的方法、声明为模板的扁平类或声明为数组的树类都会被拒绝。使用对象级 Mixin 的类必须声明 `{OBJMIX}` 字段；否则添加对象 Mixin 时会被拒绝。

## Mixin 不是类

Mixin 只提供方法。它的声明保持为模板（`M_XxxStaticTemplate`），且从不构建为对象。使用它的类在 `{MIX}` 中列出它，并在需要时声明其私有字段。参见 [继承与 Mixin](mixins.md)。

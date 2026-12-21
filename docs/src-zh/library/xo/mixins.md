# 继承与 Mixin

## 单继承

一个类只有一个父类。`{SUP}` 指定父类；`{FLT}` 决定形态。类会继承父类的字段和方法，自身定义优先。

基类是：

```text
Base        扁平根
BaseX       树根
```

类通过 `{FLT}` 选择形态。扁平类继承 `FLT=1`；树类使用 `FLT=0` 和 `x` 树机制。

## 类级 Mixin

类在 `{MIX}` 中列出只添加方法、不添加字段的 Mixin：

```bash
declare -gA EnemyObj=(
    [{CLS}$X]=Enemy
    [{SUP}$X]=Entity
    [{MIX}$X]='M_Shield M_Blink'
    ...
)
```

Mixin 声明是模板 `M_ShieldStaticTemplate`；它不会构建为对象。Mixin 方法成为该类方法列表的一部分。查找顺序是：

```text
类方法
Mixin 方法
继承方法
```

支持对象级 Mixin 的类必须在其模板或扁平类数组中声明 `{OBJMIX}` 字段（例如 `{OBJMIX} =>`）。否则 `xo_obj_mixin_add` 会拒绝调用。

Mixin 可以在其第一个位置声明 `{REQUIRES}`，以记录预期的形态和字段：

```text
{REQUIRES} => FLT=1 bi_cd inv_cd
{REQUIRES} => FLT=0
```

只有 `FLT` 形态会被强制执行。`{REQUIRES}` 中要求的字段名仅供参考；初始化不会验证它们。

## 对象级 Mixin

单个对象可以在运行时获得和失去能力：

```bash
xo_obj_mixin_add    OBJ_boss M_BuffInvuln M_BuffMissile
xo_obj_mixin_delete OBJ_boss M_BuffInvuln
xo_obj_mixin_list   OBJ_boss
xo_obj_call         OBJ_boss buff_tick
xo_obj_call_all     OBJ_boss buff_tick
```

`add` 和 `delete` 按顺序应用其参数，并在一次调用中拒绝重复名称。添加一个已经存在的能力不会做任何事，也不会再次运行其初始化。

## 初始化与清理函数

存储状态的能力应同时实现这两个函数：

```bash
# A flat class uses plain field names. Tree classes use wrapped names.
M_Shield__init () {
    local -n s=$1
    s[shield_ttl]=300
    s[shield_on]=1
}

M_Shield__cleanup () {
    local -n s=$1
    s[shield_ttl]=0
    s[shield_on]=0
}
```

- `_init` 在能力注册后运行。
- `_cleanup` 在能力被移除、回收或销毁前运行。
- 这些函数使用私有的前导下划线，因此不能作为方法调用，多个能力也可以使用同一个函数名。

当能力拥有计时器、世界效果或在该能力缺席时仍会被其他代码读取的状态时，必须执行清理。等待之后的 `_init` 太迟了。没有存储状态的能力可以两个函数都不实现，或只实现一个公共方法。

## 调用顺序

```text
add      -> _init
delete   -> _cleanup
fire     -> _cleanup，然后将实体送入复用池
bury     -> _cleanup，然后销毁对象变量
```

销毁即使对象自身的字段消失也会运行清理，因为能力可能修改过另一个对象或全局状态。例如，Boss 的减速增益会存储一个目标句柄，并调用飞机的减速添加/移除辅助函数；Boss 的清理只移除该来源。

## Mixin 从不注入字段

Mixin 只提供方法。使用它的类必须声明其方法访问的字段。只存在于 Mixin 中的字段是未声明字段的 bug。

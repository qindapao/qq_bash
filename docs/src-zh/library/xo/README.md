# `xo` 对象系统

`xo` 为 Bash 提供一个小型对象模型，而无需单独的运行时。可以把类看作具名模板，把对象看作 Bash 关联数组，把方法看作一个普通函数，其第一个参数接收对象名。类可以是关联数组或 `x` 模板。

“分派”指通过存储在变量中的名称调用方法。大多数情况下你可以直接调用方法；分派辅助函数是可选的。

加载方式：

```bash
. ./src/bashlib/xo.sh
```

设计规则是：

```text
对象是数据。
方法是函数。
创建与清理是显式的。
分派是可选的。
```

没有编译器，也没有生成的对象堆。`declare -p` 和 `set -x` 显示内存中实际存在的内容。“创建”（born）初始化对象；“销毁”（bury）清理对象；“复用”（hire）和“回收”（fire）复用对象槽位。

## `xo` 提供的内容

```text
扁平类与树类
单继承
只添加方法、不添加字段的 Mixin
类级与对象级 Mixin
对象池
具名对象
born / bury：创建与清理
hire / fire：复用存储
方法分派辅助函数
类与方法注册检查
```

## 一个最小扁平类

```bash
declare -gA CounterObj=(
    [{CLS}$X]=Counter
    [{SUP}$X]=Base
    [{MIX}$X]=''
    [value]=0
)

Counter_born () {
    local -n self=$1
    self[value]=0
}

Counter_inc () {
    local -n self=$1
    self[value]=$(( ${self[value]} + 1 ))
}

XO_CLASS_FLAT_OBJ_VARS[CounterObj]=1
XO_CLASS_METHODS[Counter]='born inc'

xo_init
xo_obj_born Counter
xo_call "$REPLY" inc
```

## 文档页面

- [类定义](classes.md)
- [对象与生命周期](objects.md)
- [方法与分派](methods.md)
- [继承与 Mixin](mixins.md)
- [调试与验证](debug.md)

完整设计说明（包括树类模板格式和 Mixin 的 `{REQUIRES}` 规则）在 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-xo-object-system) 中。

# 调试与验证

## 类调试视图

```bash
xo_debug_classes       # indent 4
xo_debug_classes 2     # indent 2
```

`xo_debug_classes` 构建一个临时局部树，并用 `x_dump` 打印它。它不会修改类对象、继承树、方法表或缓存；调试树在打印后被丢弃。

输出包含以下部分：

```text
{Base}
  {@META}       SUP / FLT / CLS / OBJMIX / MIX
  {@ATTRIBUTES} 生效的用户字段
  {@FUNCTIONS}  生效的方法
  {@MIXINS}     类级 Mixin
{__MIXINS}
  {M_Foo}
    {@FUNCTIONS}
      foo => own
```

`{@ATTRIBUTES}` 也会列出继承字段，但不记录它们由哪个祖先定义。嵌套对象和数组会被保留。名为 `META`、`ATTRIBUTES`、`FUNCTIONS` 或 `MIXINS` 的类字段不会与这些调试部分冲突，因为框架使用包装后的 `{@...}` 名称。

这是调试工具，不是用于紧密循环的结构。完整的游戏转储很大且耗时明显；不要在游戏循环中调用它。

## 其他视图

```bash
xo_dump_inher_chain Enemy     # raw inheritance dump
xo_class_methods_print Enemy # compact method list
```

## 类注册检查

测试套件会执行注册检查。调试初始化会拒绝：

```text
方法函数未出现在其注册表中
重复的方法名
声明为模板的扁平类
声明为数组的树类
子类列出了它未定义的方法
```

在更改类声明或 Mixin 注册后，请运行对象系统测试。当前环境还会通过服务测试和游戏启动路径得到检验。

## 当字段缺失时

按顺序检查以下各项：

1. 字段是否在类模板或扁平类数组中声明？
2. 类是否注册在正确的 `XO_CLASS_*` 表中？
3. 对于树类，方法是否使用包装后的 `{field}$X` 键；对于扁平类，是否使用普通 `field`？
4. 类注册后是否运行过 `xo_init`？
5. 注册验证是否报告了重复或缺失的方法？

完整规则见 [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-xo-object-system)。

# API 索引

本页对公开的 `xo` 函数进行分组。确切的参数和返回码规则在 [`src/bashlib/xo.sh`](https://github.com/qindapao/qq_bash/blob/main/src/bashlib/xo.sh) 和 `DEVELOP.md` 中。

## 初始化与检查

```text
xo_init                  解析/验证类注册
xo_class_of              对象的类名
xo_is_a                  继承/类型检查
xo_class_methods_print   紧凑的方法列表
xo_debug_classes         临时生效的类/字段/Mixin 树
xo_dump_inher_chain      原始继承转储
```

## 对象与存储

```text
xo_obj_born              从类创建对象
xo_obj_born_named        创建具名对象
xo_obj_bury              退役并移除对象
xo_obj_hire              复用已回收实体，或 born
xo_obj_hire_n            一次复用 N 个实体
xo_obj_fire              退役并保留实体
xo_fire_stats            资源市场摘要
xo_fire_clear            清空资源市场
```

## 调用方法与字段

```text
xo_call                  调用类方法
xo_dcall                 直接调用最终实现
xo_obj_call              调用第一个对象 Mixin 方法，或调用类方法
xo_obj_call_all          调用每个匹配的对象 Mixin 实现
xo_set / xo_qset         设置树类字段（包装键）
xo_get                   获取树类字段（包装键）
```

`xo_set`、`xo_qset` 和 `xo_get` 用于树类；扁平类直接使用普通 `field` 键。

## Mixin

```text
xo_obj_mixin_add         添加对象级 Mixin
xo_obj_mixin_delete      移除对象级 Mixin
xo_obj_mixin_list        列出对象级 Mixin
```

## 创建、复用与清理

```text
born      复制类字段、分配、运行 <Cls>_born
bury      运行 <Cls>_retire，从对象池移除
hire      从资源市场弹出或 born
fire      退役，然后保留实体以供复用
```

拥有子对象的组合对象必须使用 `bury`，而不是 `fire`。对象级 Mixin 可以实现 `_init` 和 `_cleanup` 钩子；参见 [继承与 Mixin](mixins.md)。

类和注册规则见 [类定义](classes.md)。

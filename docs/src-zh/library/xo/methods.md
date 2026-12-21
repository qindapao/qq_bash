# 方法与分派

方法是普通 Bash 函数。第一个参数始终是对象名；对象本身就是具有该名称的 Bash 关联数组。

```bash
Enemy_move () {
    local -n self=$1
    self[y]=$(( ${self[y]} + 1 ))
}
```

## 直接调用

对于已知类，这是最快、最清晰的形式：

```bash
Enemy_move "$obj"
```

在你知道类时，可在紧密循环中使用它。没有隐藏的包装层。

## `xo_call`

```bash
xo_call "$obj" move
```

`xo_call` 从对象的类中选择方法。当类可能在运行时不同时使用它：

```bash
xo_call "$obj" move
xo_call "$obj" born
```

方法名注册在 `XO_CLASS_METHODS[<class>]` 中。类列表只包含该类定义的方法；继承和 Mixin 方法在初始化时解析。

## `xo_dcall`

`xo_dcall` 直接调用最终实现，并跳过 `<Class>_<method>` 包装函数。当你知道目标并希望避免额外的函数调用时使用它。

## `xo_obj_call` 与 `xo_obj_call_all`

对象级 Mixin 与类方法分开调用：

```bash
xo_obj_call "$obj" buff_tick      # first holder that provides the method
xo_obj_call_all "$obj" buff_tick  # every holder runs
```

`xo_obj_call` 调用第一个提供该方法的活跃 Mixin。如果没有对象 Mixin 提供它，则回退到对象的类方法。`xo_obj_call_all` 调用每个活跃的 Mixin，例如当每个 Mixin 都必须更新自身状态时；它不会回退到类方法。

## 方法命名与验证

- 方法是一个名为 `<Class>_<method>` 或 `<Mixin>_<method>` 的函数。
- `<Class>_born` 和 `<Class>_retire` 在创建和退役时运行。
- 注册验证会将 `XO_CLASS_METHODS` 和 `XO_MIXIN_METHODS` 中的声明名称与实际函数进行核对。
- 类方法优先于 Mixin 方法；Mixin 方法优先于继承方法。
- 不要将父类方法复制到子类的注册表中。

## 读取方法

```bash
xo_class_methods_print Enemy
xo_debug_classes 2
```

`xo_class_methods_print` 是紧凑的按类视图。`xo_debug_classes` 同时显示生效的字段和方法；参见 [调试与验证](debug.md)。

# Methods and dispatch

Methods are ordinary Bash functions. The first argument is always the object
name; the object itself is the Bash associative array with that name.

```bash
Enemy_move () {
    local -n self=$1
    self[y]=$(( ${self[y]} + 1 ))
}
```

## Direct call

The fastest and clearest form for known classes:

```bash
Enemy_move "$obj"
```

Use this in tight loops when you know the class. There is no hidden wrapper.

## `xo_call`

```bash
xo_call "$obj" move
```

`xo_call` selects the method from the object's class. Use it when the class may
vary at runtime:

```bash
xo_call "$obj" move
xo_call "$obj" born
```

Method names are registered in `XO_CLASS_METHODS[<class>]`. The class list
contains only methods defined by that class; inherited and mixin methods are
resolved by initialization.

## `xo_dcall`

`xo_dcall` calls the final implementation directly and skips the
`<Class>_<method>` wrapper function. Use it when you know the target and want to
avoid the extra function call.

## `xo_obj_call` and `xo_obj_call_all`

Object-level mixins are called separately from class methods:

```bash
xo_obj_call "$obj" buff_tick      # first holder that provides the method
xo_obj_call_all "$obj" buff_tick  # every holder runs
```

`xo_obj_call` calls the first active mixin that provides the method. If no
object mixin provides it, it falls back to the object's class method.
`xo_obj_call_all` calls every active mixin, for example when each one must update
its own state; it does not fall back to class methods.

## Method naming and validation

- A method is a function named `<Class>_<method>` or `<Mixin>_<method>`.
- `<Class>_born` and `<Class>_retire` run at birth and retirement.
- Declaration names in `XO_CLASS_METHODS` and `XO_MIXIN_METHODS` are checked
  against the actual functions by registration validation.
- A class method wins over a mixin method; mixins win over inherited methods.
- Do not copy parent methods into a child's registry.

## Reading methods

```bash
xo_class_methods_print Enemy
xo_debug_classes 2
```

`xo_class_methods_print` is the compact per-class view. `xo_debug_classes`
shows effective fields and methods together; see [Debugging and validation](debug.md).

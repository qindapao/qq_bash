# API index

This page groups the public `xo` functions. The exact argument and return-code
rules are in [`src/bashlib/xo.sh`](https://github.com/qindapao/qq_bash/blob/main/src/bashlib/xo.sh)
and in `DEVELOP.md`.

## Initialization and inspection

```text
xo_init                  parse/validate class registrations
xo_class_of              class name of an object
xo_is_a                  inheritance/type check
xo_class_methods_print   compact method list
xo_debug_classes         temporary effective class/field/mixin tree
xo_dump_inher_chain      raw inheritance dump
```

## Objects and storage

```text
xo_obj_born              create an object from a class
xo_obj_born_named        create a named object
xo_obj_bury              retire and remove an object
xo_obj_hire              reuse a fired body, or born
xo_obj_hire_n            hire N bodies at once
xo_obj_fire              retire and keep the body
xo_fire_stats            resource-market summary
xo_fire_clear            clear the market
```

## Calling methods and fields

```text
xo_call                  call a class method
xo_dcall                 direct call to the final implementation
xo_obj_call              call the first object-mixin method, or the class method
xo_obj_call_all          call every matching object-mixin implementation
xo_set / xo_qset         set tree-class fields (wrapped keys)
xo_get                   get a tree-class field (wrapped key)
```

`xo_set`, `xo_qset`, and `xo_get` are for tree classes; flat classes use plain
`field` keys directly.

## Mixins

```text
xo_obj_mixin_add         add object-level mixins
xo_obj_mixin_delete      remove object-level mixins
xo_obj_mixin_list        list object-level mixins
```

## Birth, reuse, and cleanup

```text
born      copy class fields, allocate, run <Cls>_born
bury      run <Cls>_retire, remove from pool
hire      pop from market or born
fire      retire, then retain body for reuse
```

A composite object that owns children must use `bury`, not `fire`. Object-level
mixins may implement `_init` and `_cleanup` hooks; see
[Inheritance and mixins](mixins.md).

For class and registration rules, see [Class definitions](classes.md).

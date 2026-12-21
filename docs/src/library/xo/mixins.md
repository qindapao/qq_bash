# Inheritance and mixins

## Single inheritance

A class has one parent. `{SUP}` names it; `{FLT}` decides its shape. A class
receives the parent's fields and methods, with own definitions winning.

The base classes are:

```text
Base        flat root
BaseX       tree root
```

A class chooses its shape with `{FLT}`. Flat classes inherit `FLT=1`; tree
classes use `FLT=0` and the `x` tree machinery.

## Class-level mixins

A class lists mixins that add methods, not fields, in `{MIX}`:

```bash
declare -gA EnemyObj=(
    [{CLS}$X]=Enemy
    [{SUP}$X]=Entity
    [{MIX}$X]='M_Shield M_Blink'
    ...
)
```

The mixin declaration is a template `M_ShieldStaticTemplate`; it is not built
into an object. Mixin methods become part of the class's method list. Lookup
order is:

```text
class method
mixin method
inherited method
```

A class that supports object-level mixins must declare an `{OBJMIX}` field in
its template or flat class array (for example `{OBJMIX} =>`). Otherwise
`xo_obj_mixin_add` rejects the call.

A mixin may declare `{REQUIRES}` in its first position to document the expected
shape and fields:

```text
{REQUIRES} => FLT=1 bi_cd inv_cd
{REQUIRES} => FLT=0
```

Only the `FLT` shape is enforced. Required field names in `{REQUIRES}` are
advisory; initialization does not validate them.

## Object-level mixins

An individual object can gain and lose abilities at runtime:

```bash
xo_obj_mixin_add    OBJ_boss M_BuffInvuln M_BuffMissile
xo_obj_mixin_delete OBJ_boss M_BuffInvuln
xo_obj_mixin_list   OBJ_boss
xo_obj_call         OBJ_boss buff_tick
xo_obj_call_all     OBJ_boss buff_tick
```

`add` and `delete` apply their arguments in order and reject duplicate names in
one call. Adding an ability that is already present does nothing and does not
run its initialization again.

## Initialization and cleanup functions

An ability that stores state should implement both functions:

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

- `_init` runs after the ability is registered.
- `_cleanup` runs before it is removed, fired, or buried.
- These functions use a private leading underscore, so they are not callable
  methods and multiple abilities can expose the same function name.

Cleanup is required when the ability owns a timer, a world effect, or state that
other code reads while the ability is absent. Waiting for a later `_init` is too
late. An ability with no stored state may implement neither function, or just a
public method.

## Order of calls

```text
add      -> _init
delete   -> _cleanup
fire     -> _cleanup, then the body goes to the reuse pool
bury     -> _cleanup, then the object variable is destroyed
```

Burying runs cleanup even though the object's own fields disappear, because an
ability may have modified another object or global state. For example, the Boss
slow buff stores a target handle and calls the plane's slow add/remove helpers;
the Boss's cleanup removes only that source.

## Mixins never inject fields

A mixin provides methods only. A consuming class must declare the fields its
methods touch. A field that exists only in a mixin is an undeclared field bug.

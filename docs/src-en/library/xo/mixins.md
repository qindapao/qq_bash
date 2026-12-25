# Inheritance and mixins

`xo` has single inheritance. A class lists method-only mixins in its `{MIX}`
field, and an individual object can gain a runtime ability through `{OBJMIX}`.
Mixins never inject fields. The consuming class must declare every field its
methods read or write.

Resolution is:

```text
class method  >  class-level mixin (left to right)  >  inherited method
```

The `{MIX}` list is inherited and re-applied to each class. A child without its
own method can therefore receive a class-level mixin method even when the parent
had its own implementation of the same name. See
[Methods and dispatch](methods.md) for the complete resolution rules.

## Class-level mixins

A class-level mixin is declared like a tree template, but it is never built into
an object:

```bash
readonly M_RingStaticTemplate='
    M_RingObj ->
        {CLS} => M_Ring
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'

M_Ring_ring () { REPLY=ring; }
M_Ring_tick () { REPLY=ring; }

XO_MIXIN_METHODS[M_Ring]='ring tick'
```

This definition prints nothing. The template exists for the mixin's name,
`{REQUIRES}` declaration, and documentation; `xo_init` does not create an
`M_RingObj` object from it. Register the mixin's own public methods in
`XO_MIXIN_METHODS`. A mixin with only hooks uses `XO_MIXIN_METHODS[M_Name]=''`.

A class consumes the mixin by listing it in `{MIX}`:

```bash
declare -gA HostObj=(
    ["{CLS}$X"]=Host
    ["{SUP}$X"]=Base
    ["{MIX}$X"]='M_Ring M_Other'
    ["{OBJMIX}$X"]=''
    [hits]=0
    [shield]=0
)
```

That definition prints nothing. At `xo_init`, each class gets wrappers such as
`Host_ring` that call `M_Ring_ring`. If the class already has `Host_ring`, its
own function is kept. The first mixin in `{MIX}` that supplies a method wins.
Private mixin functions `M_Ring__helper` (double underscore) are not injected.

Fields used by a mixin, such as `shield` above, must be declared by the host
class. The `{REQUIRES}` line documents those dependencies; for example
`{REQUIRES} => FLT=1 shield`. The framework enforces only the `FLT=1` / `FLT=0`
shape check. Dependency names after it are documentation, not runtime
validation.

- `{REQUIRES} => FLT=1 ...` allows flat classes only.
- `{REQUIRES} => FLT=0 ...` allows tree classes only.
- Omitting `FLT` means both shapes are allowed; the mixin implementation must
  then handle plain and wrapped field keys itself.

The `FLT` token is conventionally first. A mismatch is rejected when the class
mixin list is injected and when an object mixin is added. The `_init` and
`_cleanup` hooks described below belong to object-level mixins; class-level
mixin methods are injected at `xo_init` and their hook functions are not called
by that injection.

## Object-level mixins

An object-level mixin is added to one live object at runtime. The class must
have an effective `{OBJMIX}` field: own or inherited, with an empty initial
value. A flat class writes `["{OBJMIX}$X"]=''`; a tree class writes the template
line `{OBJMIX} => ` with one trailing space.

Without that field, `xo_obj_mixin_add` rejects the call. This is deliberate:
writing `{OBJMIX}$X` directly would create a key that the tree walkers and
`x_dump` cannot see. Use the public add/delete functions:

```text
xo_obj_mixin_add    OBJ M_A [M_B ...]
xo_obj_mixin_delete OBJ [M_A ...]
xo_obj_mixin_list   OBJ
```

- Adding multiple names applies them in argument order. That order is their
  priority: the first provider of a method wins for `xo_obj_call`. Removing and
  re-adding a mixin moves it to the end of the priority order.
- Adding an ability the object already holds is idempotent. Its `_init` is not
  run again.
- A one-shot ability may remove itself from inside `_init`. The add loop
  continues with the remaining arguments, and a later separate add can trigger
  it again.
- Repeating a name inside one add call is a caller error and is rejected before
  anything is injected.
- Deleting with no names removes all held object mixins. Unknown names are
  ignored. Duplicate names inside one delete call are rejected.
- After a delete, the next provider of each method takes over. If none remains,
  `xo_obj_call` falls back to the class wrapper.
- `xo_obj_call_all` calls every provider that supplies the method and does not
  fall back to the class. It does not call the class's own method.
- Object-level methods are read from `XO_MIXIN_METHODS` when the mixin is added.
  Defining a new method after that does not add it to an existing route.
- A mixin with no public methods is allowed only if it has an `_init` hook.
- The mixin's shape is checked against the class at add time.

Every object-level ability can provide two optional private hooks:

```bash
M_Shield__init () {
    local -n s=$1
    s[shield]=1
}

M_Shield__cleanup () {
    local -n s=$1
    s[shield]=0
}
```

These hook definitions print nothing. The full function names use a double underscore; they are not public methods
and are never routed by `xo_obj_call`. `_init` runs after the ability is added.
`_cleanup` runs before the ability is removed by delete, before the object is
fired, and before it is buried. The cleanup also runs when the object's own
fields are about to disappear, because an ability may have changed another
object or global state. The framework does not roll back or propagate hook
return statuses.

An object starts with no abilities. Add initial abilities after `xo_obj_born`
or from inside `<Class>_born`; `born` itself does not inject them.

## Runnable mixin example

Run this in a fresh shell from the repository root. It covers a class-level
mixin, two object-level mixins, idempotent add, hooks, fan-out, cleanup on
delete/fire/bury, and the missing-`{OBJMIX}` error.

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -ga MIXLOG=()
declare -ga CALLS=()

M_Ring_ring () { REPLY=ring; }
M_Ring_tick () { REPLY=ring; }
M_Shield_hit () { REPLY=shield-hit; }
M_Shield_tick () {
    local -n s=$1
    s[shield]=$(( s[shield] + 1 ))
    CALLS+=(shield)
    REPLY="shield:${s[shield]}"
}
M_Shield__init () {
    local -n s=$1
    s[shield]=1
    MIXLOG+=(init:M_Shield)
}
M_Shield__cleanup () {
    local -n s=$1
    s[shield]=0
    MIXLOG+=(cleanup:M_Shield)
}
M_Fire_tick () { CALLS+=(fire); REPLY=fire; }

readonly M_RingStaticTemplate='
    M_RingObj ->
        {CLS} => M_Ring
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'
readonly M_ShieldStaticTemplate='
    M_ShieldObj ->
        {CLS} => M_Shield
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1 shield
'
readonly M_FireStaticTemplate='
    M_FireObj ->
        {CLS} => M_Fire
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'

declare -gA HostObj=(
    ["{CLS}$X"]=Host
    ["{SUP}$X"]=Base
    ["{MIX}$X"]='M_Ring'
    ["{OBJMIX}$X"]=''
    [hits]=0
    [shield]=0
)
Host_born () {
    local -n s=$1
    s[hits]=${2:-0}
    s[shield]=0
}
Host_retire () { :; }
Host_hit () {
    local -n s=$1
    s[hits]=$(( s[hits] + 1 ))
    REPLY=host-hit
}

declare -gA NoMixObj=(
    ["{CLS}$X"]=NoMix
    ["{SUP}$X"]=Base
)

XO_RESET_FIELDS[Host]='hits shield'
XO_CLASS_FLAT_OBJ_VARS[HostObj]=1
XO_CLASS_METHODS[Host]='born hit retire'
XO_CLASS_FLAT_OBJ_VARS[NoMixObj]=1
XO_CLASS_METHODS[NoMix]=''
XO_MIXIN_METHODS[M_Ring]='ring tick'
XO_MIXIN_METHODS[M_Shield]='hit tick'
XO_MIXIN_METHODS[M_Fire]='tick'

xo_init 1

host_state () {
    local h=$1
    local -n r=$h
    printf '%s: hits=%s shield=%s\n' "$h" "${r[hits]}" "${r[shield]}"
    unset -n r
}

xo_obj_born_named OBJ_host Host 2

printf '%s\n' '--- class-level mixin ---'
xo_call OBJ_host tick
printf 'xo_call tick=%s\n' "$REPLY"
xo_call OBJ_host hit
printf 'xo_call hit=%s\n' "$REPLY"

printf '%s\n' '--- object-level M_Shield ---'
xo_obj_mixin_list OBJ_host
printf 'before list=[%s]\n' "$REPLY"
host_state OBJ_host
xo_obj_mixin_add OBJ_host M_Shield
xo_obj_mixin_add OBJ_host M_Shield
xo_obj_mixin_list OBJ_host
printf 'after add list=[%s]\n' "$REPLY"
printf 'hooks=%s\n' "${MIXLOG[*]}"
host_state OBJ_host
xo_obj_call OBJ_host hit
printf 'xo_obj_call hit=%s\n' "$REPLY"
xo_call OBJ_host hit
printf 'xo_call hit=%s\n' "$REPLY"
xo_obj_call OBJ_host tick
printf 'xo_obj_call tick=%s\n' "$REPLY"
host_state OBJ_host

printf '%s\n' '--- fan-out M_Fire ---'
xo_obj_mixin_add OBJ_host M_Fire
CALLS=()
xo_obj_call_all OBJ_host tick
printf 'CALLS=%s\n' "${CALLS[*]}"

printf '%s\n' '--- delete M_Shield ---'
xo_obj_mixin_delete OBJ_host M_Shield
xo_obj_mixin_list OBJ_host
printf 'list=[%s]\n' "$REPLY"
printf 'hooks=%s\n' "${MIXLOG[*]}"
host_state OBJ_host
xo_obj_call OBJ_host hit
printf 'xo_obj_call hit=%s\n' "$REPLY"

xo_obj_mixin_delete OBJ_host M_Fire
CALLS=()
REPLY=sentinel
xo_obj_call_all OBJ_host tick
printf 'no object mixins: CALLS=%s REPLY=%s status=%s\n' \
    "${CALLS[*]:-empty}" "$REPLY" "$?"

printf '%s\n' '--- fire cleanup ---'
xo_obj_born_named OBJ_mixfire Host
xo_obj_mixin_add OBJ_mixfire M_Shield
host_state OBJ_mixfire
MIXLOG=()
xo_obj_fire OBJ_mixfire
printf 'hooks=%s\n' "${MIXLOG[*]}"
host_state OBJ_mixfire
xo_fire_stats Host

printf '%s\n' '--- bury cleanup ---'
xo_obj_born_named OBJ_mixbury Host
xo_obj_mixin_add OBJ_mixbury M_Shield
host_state OBJ_mixbury
MIXLOG=()
xo_obj_bury OBJ_mixbury
printf 'hooks=%s\n' "${MIXLOG[*]}"
printf 'OBJ_mixbury var=%s\n' \
    "$(declare -p OBJ_mixbury >/dev/null 2>&1 && echo present || echo gone)"

printf '%s\n' '--- missing OBJMIX ---'
xo_obj_born_named OBJ_nomix NoMix
if xo_obj_mixin_add OBJ_nomix M_Shield 2>&1; then
    printf 'add unexpectedly succeeded\n'
else
    printf 'add failed as expected\n'
fi
```

```text
--- class-level mixin ---
xo_call tick=ring
xo_call hit=host-hit
--- object-level M_Shield ---
before list=[]
OBJ_host: hits=3 shield=0
after add list=[M_Shield]
hooks=init:M_Shield
OBJ_host: hits=3 shield=1
xo_obj_call hit=shield-hit
xo_call hit=host-hit
xo_obj_call tick=shield:2
OBJ_host: hits=4 shield=2
--- fan-out M_Fire ---
CALLS=shield fire
--- delete M_Shield ---
list=[M_Fire]
hooks=init:M_Shield cleanup:M_Shield
OBJ_host: hits=4 shield=0
xo_obj_call hit=host-hit
no object mixins: CALLS=empty REPLY=sentinel status=0
--- fire cleanup ---
OBJ_mixfire: hits=0 shield=1
hooks=cleanup:M_Shield
OBJ_mixfire: hits=0 shield=0
Host             1 / 512
--- bury cleanup ---
OBJ_mixbury: hits=0 shield=1
hooks=cleanup:M_Shield
OBJ_mixbury var=gone
--- missing OBJMIX ---
[ERR] xo: class 'NoMix' must declare '{OBJMIX} => ' to use object mixins
Call stack:
  1: xo_obj_mixin_add() at ./src/bashlib/xo.sh:2007
add failed as expected
```

The class-level `M_Ring` supplies `tick`. The object-level `M_Shield` overrides
`hit` only for `xo_obj_call`; `xo_call` keeps using `Host_hit`. The second add is
a no-op and logs no second `_init`. Cleanup on delete clears `shield` and removes
only that ability. Fan-out runs `M_Shield` and then `M_Fire` in add order. Fire
and bury both run cleanup, and bury then removes the whole variable. `NoMix` has
no `{OBJMIX}` field, so the add is rejected before a route is created.

## Inheritance interaction

Single inheritance is declared by `{SUP}`. A child receives its parent's fields
and effective methods, with the child's own fields and methods taking priority.
Fields with the same name override; tree containers merge subject to the shape
rules in [Class definitions](classes.md). Class-level mixins from `{MIX}` are
re-applied to the child, which is why a mixin can override a parent's own method
unless the child declares its own. Object-level mixins are not inherited: they
belong to one object and are removed by bury/fire cleanup.

Mixins are behaviors, not types. `xo_is_a` checks only class ancestry, never the
presence of a mixin.

## Call boundaries

Classes and mixins are not two isolated worlds that cannot call each other; they
cooperate through public methods, but the boundaries must stay clear:

- A class method may call a public method supplied by a mixin. Class-level mixin
  methods participate in class method resolution and are reached through
  `xo_call`; object-level mixins are visible only through `xo_obj_call` /
  `xo_obj_call_all`.
- A mixin method may call a public method on the host class with
  `xo_call "$obj" method`; it must not call `Class_method` or a private helper
  directly.
- A mixin method calling another public method must likewise use public
  dispatch; it must not call another mixin's `M_...` implementation or private
  helper directly.
- `xo_super` follows only the `{SUP}` class inheritance chain. It does not read
  `{MIX}`, does not participate in Mixin MRO, and cannot be called from a mixin
  method.
- In short: **classes and mixins may cooperate through public methods, but only
  through public dispatch; inheritance/super and Mixin resolution stay
  separate.**

# Objects and lifecycle

An object is a global associative array plus an entry in the pool that says
which class it belongs to. The object's variable name is its **handle**. Handles
are data: `OBJ_11` is the name of an associative array, not a pointer.

## Handles and liveness

`XO_OBJ_POOL[handle]` stores the class name while the object is live. Use the
pool test `[[ -n "${XO_OBJ_POOL[$obj]+_}" ]]` to answer "is this handle live?".
The lifecycle transcript below prints that status before and after operations.

The pool is ordinary data, useful for debugging, but treat it as read-only. Do
not add, remove, or change entries by hand. The `OBJ_` prefix is reserved for
handles. The two ways a handle becomes invalid are:

```text
after xo_obj_bury   the variable and the pool entry are both gone
after xo_obj_fire   the variable is kept for reuse, but the pool entry is gone
```

A fired object is no longer in the world, even though its variable still exists
when a body is waiting in the market. Remove a handle from your own lists before
firing it. After any lifecycle operation, check `XO_OBJ_POOL` rather than
assuming the variable's presence means the object is alive.

Anonymous handles are `OBJ_` followed by a number. The system reserves
`OBJ_1` through `OBJ_10`; user objects normally start at `OBJ_11`. Named handles
must match `OBJ_` followed by an ASCII letter and then letters, digits, or
underscores:

```text
OBJ_a       valid
OBJ_a_1     valid
OBJ_1       invalid (the first character after OBJ_ must be a letter)
OBJ__x      invalid
OBJ_a-b     invalid
```

A named handle also must not already exist as a shell variable or as an object
in the pool.

## Birth

```bash
xo_obj_born CLASS [arguments...]
xo_obj_born_named HANDLE CLASS [arguments...]
```

`xo_obj_born` allocates a new anonymous handle, copies the class object's fields
into a new associative array, registers it in `XO_OBJ_POOL`, and calls
`<Class>_born` with the handle and the extra arguments. `xo_obj_born_named` does
the same with a caller-chosen handle. Both return the handle in `REPLY` on
success. On failure they remove the new variable and pool entry, leave `REPLY`
empty, and return failure.

The default `Base_born` is a no-op. A class's `born` hook is the place for
constructor logic and for adding initial object-level mixins. The object is
already in the pool when `born` runs, so the object-mixin API can be used there.
An `born` hook that returns failure aborts births; a later `xo_obj_bury` is not
called automatically.

Name validation and collision checks happen before allocation for named
handles. After a successful `xo_obj_bury`, the variable is gone and the name can
be used again.

## Bury

```bash
xo_obj_bury HANDLE
```

`xo_obj_bury` requires a live handle. It performs this shutdown sequence:

```text
retire hook        <Class>_retire HANDLE
mixin cleanup      each held object-level mixin gets _cleanup
destroy            unset the object variable and remove the pool entry
```

`Base_retire` is inherited by every class, so a class does not have to define
its own no-op retire method. Override `retire` when the object owns something
that must leave the world with it. A failing retire returns failure and leaves
the object in the pool. Mixin cleanup runs after retire; the details and the
reason for retiring children are in
[Inheritance and mixins](mixins.md#object-level-mixins).

Burying runs mixin cleanup even though the object's own fields disappear,
because a mixin may have changed another object or global state. A class whose
objects own other objects must use `xo_obj_bury`; child destruction is whatever
the class's retire hook performs. See
[Object composition](README.md#object-composition) for a complete example. Do
not bury an object that is not in the pool.
That includes every fired object, whether its variable is still present or not.

## Hire and fire are storage reuse

Born and bury are the life cycle. Hire and fire are a storage optimization:

```text
born   allocate a new body, enter the world
bury   leave the world, destroy the body
hire   reuse a waiting body, enter the world again
fire   leave the world, keep the body for reuse
```

The semantic hooks stay the same:

| Operation | Runs | Storage after success | In `XO_OBJ_POOL`? |
|---|---|---|---|
| `xo_obj_born` | `<Class>_born` | new array | yes |
| `xo_obj_bury` | `<Class>_retire`, mixin cleanup | variable unset | no |
| `xo_obj_hire` | `<Class>_born` | waiting body, or a new array | yes |
| `xo_obj_fire` | `<Class>_retire`, mixin cleanup, field reset | market, or unset at the limit | no |

This is why reuse is safe for a simple object: `hire` still runs the constructor,
and `fire` still runs the retire hook. Only the array allocation is skipped when
a waiting body is available; the next hire still runs `born`.

### Fire

```bash
xo_obj_fire HANDLE
```

Before the body enters the market, `xo_obj_fire` restores the class's volatile
fields to their class defaults. Declare those fields in `XO_RESET_FIELDS`, with
bare field names and no wrappers:

```bash
XO_RESET_FIELDS[Shot]='x prev_x'
```

That declaration prints nothing. Only listed fields are reset. Other fields keep their current values until
`born` changes them on the next hire. If the class has no non-empty reset list,
`xo_obj_fire` rebuilds the whole object from the class defaults, which is safe
but slower and drops fields that are not part of the class. A listed field that
does not exist in the class makes the fire fail; retire and mixin cleanup have
already run at that point, and the object remains in the pool. For a tree class
the reset list still uses bare field names; the framework converts each to its
wrapped key.

A successful fire returns success, including when the capacity limit is full
and the body is destroyed. The handle is not in the pool afterward in either
case. Do not use the fire status to decide whether storage was kept; use
`xo_fire_stats` only for debugging the market.

`fire` is intended for simple objects that do not own other objects. The retire
hook cannot tell whether it runs inside `bury` or `fire`, so firing a composite
object would retire its children while keeping the parent. A re-hired parent
would then own handles to dead children. A composite object must use `bury`.

Fire is also designed for anonymous pool handles. A named handle is not rejected,
but its variable remains while the body is in the market. A new
`xo_obj_born_named` with the same name fails because the variable still exists.
To free the name, hire the body back and bury it, or remove it with
`xo_fire_clear`. Treat firing named handles as a caller error.

### Hire

```bash
xo_obj_hire CLASS [arguments...]
xo_obj_hire_n COUNT CLASS [arguments...]
```

`xo_obj_hire` pops the most recently fired body for the class, re-registers it in
`XO_OBJ_POOL`, and runs `<Class>_born` again with the new arguments. It returns
the handle in `REPLY`. The market is last-in, first-out per class. If the market
is empty, `xo_obj_hire` falls back to `xo_obj_born`.

`xo_obj_hire_n` hires `COUNT` bodies at once. `REPLY` is a space-separated list.
If one hire fails, it stops and leaves the handles already returned in `REPLY`;
those objects stay live and are not rolled back.

The capacity for each class is `XO_RES_LIMIT[class]`. If unset, the default is
`XO_RES_LIMIT_DEFAULT`, which is 512. The limit counts waiting bodies, not live
objects. When the market is full, a further fire destroys that body instead of
storing it.

### Market inspection and reset

```bash
xo_fire_stats [CLASS]
xo_fire_clear
```

`xo_fire_stats` prints waiting bodies and capacity to standard output. It does
not use `REPLY`. With a class argument it always prints that class, including
when the count is zero. With no argument it prints classes that currently have a
market count.

`xo_fire_clear` unsets every waiting object variable and empties the market and
its counters. It does not run retire or cleanup again: those bodies were already
retired when they were fired. It does not touch the live pool or
`XO_RES_LIMIT`.

## Runnable lifecycle example

Run this in a fresh shell from the repository root. The setup block prints
nothing; it defines `Shot`, registers it, and initializes the classes. The later
blocks run in subshells so each starts from the same setup.

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -ga RETIRE_LOG=()

declare -gA ShotObj=(
    ["{CLS}$X"]=Shot
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [x]=0
    [prev_x]=0
)

Shot_born () {
    local -n self=$1
    self[x]=${2:-0}
    self[prev_x]=0
}
Shot_retire () { RETIRE_LOG+=("$1"); }

XO_RESET_FIELDS[Shot]='x prev_x'
XO_RES_LIMIT[Shot]=2
XO_CLASS_FLAT_OBJ_VARS[ShotObj]=1
XO_CLASS_METHODS[Shot]='born retire'

xo_init 1

shot_state () {
    local h=$1
    if ! declare -p "$h" >/dev/null 2>&1; then
        printf '%s: variable absent\n' "$h"
        return 0
    fi
    local -n r=$h
    printf '%s: x=%s prev_x=%s\n' "$h" "${r[x]}" "${r[prev_x]}"
    unset -n r
}
```

```bash
(
    printf '%s\n' '--- birth and bury ---'
    xo_obj_born_named OBJ_shot Shot 10
    printf 'REPLY=%s pool=%s\n' "$REPLY" "${XO_OBJ_POOL[OBJ_shot]}"
    shot_state OBJ_shot
    xo_obj_bury OBJ_shot
    printf 'after bury: pool=%s var=%s retire_log=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_shot]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_shot >/dev/null 2>&1 && echo present || echo gone)" \
        "${RETIRE_LOG[*]:-empty}"

    printf '%s\n' '--- fire and hire ---'
    xo_obj_hire Shot 10
    h=$REPLY
    printf 'hire(empty)=%s\n' "$h"
    shot_state "$h"
    declare -n s=$h
    s[x]=99
    s[prev_x]=77
    unset -n s
    shot_state "$h"
    xo_obj_fire "$h"
    printf 'after fire: pool=%s var=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[$h]+_} ]] && echo live || echo gone)" \
        "$(declare -p "$h" >/dev/null 2>&1 && echo present || echo gone)"
    shot_state "$h"
    xo_fire_stats Shot
    xo_obj_hire Shot 5
    printf 'rehire=%s\n' "$REPLY"
    shot_state "$REPLY"
    xo_fire_stats Shot
    xo_obj_bury "$h"

    printf '%s\n' '--- limit and clear ---'
    xo_obj_hire Shot 1; a=$REPLY
    xo_obj_hire Shot 2; b=$REPLY
    xo_obj_hire Shot 3; c=$REPLY
    printf 'live=%s %s %s\n' "$a" "$b" "$c"
    xo_obj_fire "$a"; xo_obj_fire "$b"; xo_obj_fire "$c"
    printf 'a_var=%s b_var=%s c_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$c" >/dev/null 2>&1 && echo present || echo gone)"
    xo_fire_stats Shot
    xo_obj_hire Shot 99
    printf 'lifo=%s\n' "$REPLY"
    xo_fire_clear
    xo_fire_stats Shot
    printf 'after clear a_var=%s b_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)"

    printf '%s\n' '--- batch ---'
    xo_obj_hire_n 2 Shot 7
    printf 'batch=%s\n' "$REPLY"
    for hh in $REPLY; do
        shot_state "$hh"
    done
)
```

```text
--- birth and bury ---
REPLY=OBJ_shot pool=Shot
OBJ_shot: x=10 prev_x=0
after bury: pool=gone var=gone retire_log=OBJ_shot
--- fire and hire ---
hire(empty)=OBJ_11
OBJ_11: x=10 prev_x=0
OBJ_11: x=99 prev_x=77
after fire: pool=gone var=present
OBJ_11: x=0 prev_x=0
Shot             1 / 2
rehire=OBJ_11
OBJ_11: x=5 prev_x=0
Shot             0 / 2
--- limit and clear ---
live=OBJ_12 OBJ_13 OBJ_14
a_var=present b_var=present c_var=gone
Shot             2 / 2
lifo=OBJ_13
Shot             0 / 2
after clear a_var=gone b_var=present
--- batch ---
batch=OBJ_15 OBJ_16
OBJ_15: x=7 prev_x=0
OBJ_16: x=7 prev_x=0
```

The retire hook ran on bury and on fire. The fired body's volatile fields were
reset before it waited in the market, and the next hire ran `born` again with
the new argument. The third waiting body exceeded the limit and was destroyed.
The LIFO hire returned the most recent body; `xo_fire_clear` removed the
remaining waiting variable but did not touch the live hired object or the limit.
The batch call created two new bodies with the constructor argument.

## Type checks

```bash
xo_class_of HANDLE
xo_is_a HANDLE CLASS
```

`xo_class_of` writes the object's class to `REPLY`. It does not validate the
pool, so a missing/dead handle yields an empty class rather than a failure
signal. `xo_is_a` succeeds when the live object's class or an ancestor matches,
and fails otherwise. It does not use `REPLY`. Mixins are not classes and are not
tested by `xo_is_a`.

```bash
(
    xo_obj_born_named OBJ_type Shot 4
    xo_class_of OBJ_type
    printf 'REPLY=%s\n' "$REPLY"
    xo_is_a OBJ_type Shot; printf 'Shot is_a Shot: %s\n' "$?"
    xo_is_a OBJ_type Base; printf 'Shot is_a Base: %s\n' "$?"
    xo_is_a OBJ_type BaseX; printf 'Shot is_a BaseX: %s\n' "$?"
    xo_obj_bury OBJ_type
)
```

```text
REPLY=Shot
Shot is_a Shot: 0
Shot is_a Base: 0
Shot is_a BaseX: 1
```

## Snapshots

The optional `xoe.sh` extension saves the pool and the resource market as part of
a snapshot, including waiting bodies and object-mixin routing. It requires class
definitions and `xo_init` before loading. See
[Data, binary, snapshots, and grammar](../modules.md) for the complete contract.

# API reference

This page is the contract for the public `xo` functions. Each entry states the
signature, the argument kinds, how `REPLY` is used, and whether the call
succeeds or fails. The tutorial pages explain the design; this page is for
looking things up.

## Reading the examples

Methods and several `xo` helpers communicate through the shell variable
`REPLY`. A dispatcher itself does not clear `REPLY`; it forwards the method's
result. Every function that only has success/failure results is described that
way rather than by enumerating numeric codes.

The runnable examples below start from one fixture. Run the fixture once in a
Bash shell from the repository root, then run the example blocks in that same
shell. Each example is wrapped in a subshell so it starts from the fixture state
and its transcript is stable.

The fixture redirects the library's load-time banner to `/dev/null`; the
transcript shows only the fixture's own output.

## Fixture

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -ga RETIRE_LOG=()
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
}
M_Shield__cleanup () {
    local -n s=$1
    s[shield]=0
}
M_Fire_tick () {
    CALLS+=(fire)
    REPLY=fire
}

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

declare -gA UnitObj=(
    ["{CLS}$X"]=Unit
    ["{SUP}$X"]=Base
    ["{MIX}$X"]='M_Ring'
    ["{OBJMIX}$X"]=''
    [hp]=10
    [hits]=0
    [shield]=0
)
Unit_born () {
    local -n s=$1
    s[hits]=${2:-0}
    s[shield]=0
}
Unit_retire () { RETIRE_LOG+=("$1"); }
Unit_hit () {
    local -n s=$1
    s[hits]=$(( s[hits] + 1 ))
    s[hp]=$(( s[hp] - ${2:-1} ))
    REPLY=${s[hp]}
}

readonly NodeStaticTemplate='
    NodeObj ->
        {CLS} => Node
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {rank} => 0
        {tags}
            o = starter
'
Node_born () {
    local -n s=$1
    s["{name}$X"]=${2:-unnamed}
}

XO_RESET_FIELDS[Unit]='hp hits shield'
XO_RES_LIMIT[Unit]=2
XO_CLASS_FLAT_OBJ_VARS[UnitObj]=1
XO_CLASS_TREE_TMPL_VARS[NodeStaticTemplate]=1
XO_CLASS_METHODS[Unit]='born hit retire'
XO_CLASS_METHODS[Node]='born'
XO_MIXIN_METHODS[M_Ring]='ring tick'
XO_MIXIN_METHODS[M_Shield]='hit tick'
XO_MIXIN_METHODS[M_Fire]='tick'

xo_init 1
printf 'fixture: init status=%s\n' "$?"

unit_state () {
    local h=$1
    if ! declare -p "$h" >/dev/null 2>&1; then
        printf '%s: variable absent\n' "$h"
        return 0
    fi
    local -n r=$h
    printf '%s: hp=%s hits=%s shield=%s\n' \
        "$h" "${r[hp]}" "${r[hits]}" "${r[shield]}"
    unset -n r
}
```

```text
fixture: init status=0
```

`unit_state` is only a demonstration helper. The fixture leaves no objects in
the pool and no bodies in the market.

## Initialization

### `xo_init`

```bash
xo_init [strict]
```

- **Arguments:** optional `strict` flag. Pass `1` during development to compare
  the registration tables with the actual classes and public functions. With no
  flag, `xo_init` takes the fast path.
- **REPLY:** not used.
- **Return status:** success after building the class objects and dispatch
  functions; failure after reporting registration, shape, inheritance, or
  template errors. A failed initialization must not be followed by normal use
  of that shell's class system.
- **Notes:** call after all declarations and registrations. A successful call is
  one-shot; later calls are no-ops, even with the strict flag.

The fixture above is the runnable example: it declares `Unit`, `Node`, and three
mixins, registers them, calls `xo_init 1`, and prints the fixture transcript.
The second call is a no-op:

```bash
(
    xo_init 1
    printf 'repeat xo_init status=%s\n' "$?"
)
```

```text
repeat xo_init status=0
```

## Object creation and destruction

### `xo_obj_born`

```bash
xo_obj_born CLASS [arguments...]
```

- **Arguments:** `CLASS` is a defined class name. Remaining arguments are passed
  to `<Class>_born`.
- **REPLY:** the new handle on success; empty on failure.
- **Return status:** success after the object is registered and `born`
  succeeds; failure for an undefined class or a failing `born`, in which case
  the new variable and pool entry are removed.

```bash
(
    xo_obj_born Unit 3
    obj=$REPLY
    printf 'REPLY=%s\n' "$obj"
    printf 'pool=%s\n' "${XO_OBJ_POOL[$obj]}"
    unit_state "$obj"
)
```

```text
REPLY=OBJ_11
pool=Unit
OBJ_11: hp=10 hits=3 shield=0
```

### `xo_obj_born_named`

```bash
xo_obj_born_named HANDLE CLASS [arguments...]
```

- **Arguments:** `HANDLE` must match `OBJ_[A-Za-z][A-Za-z0-9_]*`; `CLASS` is a
  defined class name. Remaining arguments go to `born`.
- **REPLY:** the handle on success; empty on failure.
- **Return status:** success after allocation; failure if the name is invalid,
  already exists as a variable, is already in the pool, the class is undefined,
  or `born` fails.

```bash
(
    printf 'before: %s\n' \
        "$(declare -p OBJ_api_unit >/dev/null 2>&1 && echo present || echo absent)"
    xo_obj_born_named OBJ_api_unit Unit 4
    printf 'REPLY=%s\n' "$REPLY"
    printf 'pool=%s\n' "${XO_OBJ_POOL[OBJ_api_unit]}"
    unit_state OBJ_api_unit
)
```

```text
before: absent
REPLY=OBJ_api_unit
pool=Unit
OBJ_api_unit: hp=10 hits=4 shield=0
```

### `xo_obj_bury`

```bash
xo_obj_bury HANDLE
```

- **Arguments:** one live object handle.
- **REPLY:** not used.
- **Return status:** success after the retire hook, any object-mixin cleanups,
  and removal of the variable and pool entry; failure if the handle is not
  managed or the retire hook fails. A retire failure leaves the object in the
  pool.

```bash
(
    xo_obj_born_named OBJ_bury Unit 2
    printf 'before: pool=%s var=%s retire_log=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_bury]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_bury >/dev/null 2>&1 && echo present || echo gone)" \
        "${RETIRE_LOG[*]:-empty}"
    xo_obj_bury OBJ_bury
    printf 'after: pool=%s var=%s retire_log=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_bury]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_bury >/dev/null 2>&1 && echo present || echo gone)" \
        "${RETIRE_LOG[*]:-empty}"
)
```

```text
before: pool=live var=present retire_log=empty
after: pool=gone var=gone retire_log=OBJ_bury
```

### `xo_obj_fire`

```bash
xo_obj_fire HANDLE
```

- **Arguments:** one live object handle.
- **REPLY:** not used.
- **Return status:** success after retire, mixin cleanup, and field reset; the
  handle may be in the market or destroyed at the limit. Failure if the handle
  is not managed, retire fails, or a reset field is unknown. On a failure the
  handle is still in the pool, although retire/cleanup may already have run.
- **Notes:** intended for simple objects. Named handles keep their variable and
  cause a later `xo_obj_born_named` collision.

```bash
(
    xo_obj_born_named OBJ_fire Unit 2
    declare -n s=OBJ_fire
    s[hp]=4
    s[hits]=9
    unset -n s
    unit_state OBJ_fire
    printf 'before: pool=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_fire]+_} ]] && echo live || echo gone)"
    xo_obj_fire OBJ_fire
    unit_state OBJ_fire
    printf 'after: pool=%s var=%s retire_log=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_fire]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_fire >/dev/null 2>&1 && echo present || echo gone)" \
        "${RETIRE_LOG[*]:-empty}"
    xo_fire_stats Unit
)
```

```text
OBJ_fire: hp=4 hits=9 shield=0
before: pool=live
OBJ_fire: hp=10 hits=0 shield=0
after: pool=gone var=present retire_log=OBJ_fire
Unit             1 / 2
```

### `xo_obj_hire`

```bash
xo_obj_hire CLASS [arguments...]
```

- **Arguments:** `CLASS` is a defined class name. Remaining arguments are passed
  to `born` on the reused or newly created body.
- **REPLY:** the handle on success; empty on failure.
- **Return status:** success after popping a waiting body or falling back to
  `xo_obj_born`; failure only if the fallback/born path fails. A successful hire
  runs `born`; it does not run `retire`.

```bash
(
    xo_obj_born Unit 2
    h=$REPLY
    printf 'born=%s ' "$h"
    unit_state "$h"
    xo_obj_fire "$h"
    xo_obj_hire Unit 7
    printf 'hire_REPLY=%s\n' "$REPLY"
    unit_state "$REPLY"
    xo_fire_stats Unit
)
```

```text
born=OBJ_11 OBJ_11: hp=10 hits=2 shield=0
hire_REPLY=OBJ_11
OBJ_11: hp=10 hits=7 shield=0
Unit             0 / 2
```

### `xo_obj_hire_n`

```bash
xo_obj_hire_n COUNT CLASS [arguments...]
```

- **Arguments:** `COUNT` is a non-negative integer; `CLASS` is a defined class
  name. Remaining arguments are passed to `born` for each body.
- **REPLY:** space-separated handles on success. If an iteration fails, it
  contains the handles already hired.
- **Return status:** success if all hires succeed; failure if one fails. Earlier
  hired objects stay live and are not rolled back.

```bash
(
    xo_obj_hire_n 3 Unit 9
    printf 'REPLY=%s\n' "$REPLY"
    for h in $REPLY; do
        unit_state "$h"
    done
    xo_fire_stats Unit
)
```

```text
REPLY=OBJ_11 OBJ_12 OBJ_13
OBJ_11: hp=10 hits=9 shield=0
OBJ_12: hp=10 hits=9 shield=0
OBJ_13: hp=10 hits=9 shield=0
Unit             0 / 2
```

## Resource market inspection

### `xo_fire_stats`

```bash
xo_fire_stats [CLASS]
```

- **Arguments:** optional class name. With no argument, prints classes that
  currently have a market count, sorted by name.
- **REPLY:** not used; output is printed to standard output.
- **Return status:** success. A class with no waiting bodies still prints
  `0 / limit` when named explicitly.

```bash
(
    xo_obj_hire Unit 1; a=$REPLY
    xo_obj_hire Unit 2; b=$REPLY
    xo_obj_hire Unit 3; c=$REPLY
    xo_obj_fire "$a"; xo_obj_fire "$b"; xo_obj_fire "$c"
    printf 'a_var=%s b_var=%s c_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$c" >/dev/null 2>&1 && echo present || echo gone)"
    xo_fire_stats
    xo_fire_stats Unit
)
```

```text
a_var=present b_var=present c_var=gone
Unit             2 / 2
Unit             2 / 2
```

### `xo_fire_clear`

```bash
xo_fire_clear
```

- **Arguments:** none.
- **REPLY:** not used.
- **Return status:** success. It unsets all waiting variables and empties the
  market and its counters. It does not run retire/cleanup again, touch live
  objects, or reset `XO_RES_LIMIT`.

```bash
(
    xo_obj_hire Unit 1; a=$REPLY
    xo_obj_hire Unit 2; b=$REPLY
    xo_obj_fire "$a"; xo_obj_fire "$b"
    xo_fire_stats Unit
    printf 'before: a_var=%s b_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)"
    xo_fire_clear
    xo_fire_stats Unit
    printf 'after: a_var=%s b_var=%s\n' \
        "$(declare -p "$a" >/dev/null 2>&1 && echo present || echo gone)" \
        "$(declare -p "$b" >/dev/null 2>&1 && echo present || echo gone)"
)
```

```text
Unit             2 / 2
before: a_var=present b_var=present
Unit             0 / 2
after: a_var=gone b_var=gone
```

## Dispatch

All dispatch functions take a live object handle, a method name, and optional
arguments. They do not validate the handle against the pool. A stale handle can
therefore produce a Bash command-not-found failure instead of a library error.

### `xo_call`

```bash
xo_call HANDLE METHOD [arguments...]
```

- **Arguments:** `HANDLE` is a live object, `METHOD` is a method name, and the
  rest are method arguments.
- **REPLY:** not set by the dispatcher; it forwards the method's value.
- **Return status:** the method's status. It uses the class-level wrapper, so it
  sees class methods, class-level mixins, and inherited methods, but not
  object-level mixins.

```bash
(
    xo_obj_born_named OBJ_call Unit 2
    unit_state OBJ_call
    xo_call OBJ_call hit 3; rc=$?
    printf 'xo_call hit: status=%s REPLY=%s\n' "$rc" "$REPLY"
    unit_state OBJ_call
)
```

```text
OBJ_call: hp=10 hits=2 shield=0
xo_call hit: status=0 REPLY=7
OBJ_call: hp=7 hits=3 shield=0
```

### `xo_dcall`

```bash
xo_dcall HANDLE METHOD [arguments...]
```

- **Arguments:** same as `xo_call`.
- **REPLY:** not set by the dispatcher; it forwards the method's value.
- **Return status:** the final class/mixin implementation's status. It skips the
  generated class wrapper for inherited and mixin methods, but does not include
  object-level mixins.

```bash
(
    xo_obj_born_named OBJ_dcall Unit
    xo_obj_mixin_add OBJ_dcall M_Shield
    xo_call OBJ_dcall tick; printf 'xo_call tick=%s\n' "$REPLY"
    xo_dcall OBJ_dcall tick; printf 'xo_dcall tick=%s\n' "$REPLY"
    xo_obj_call OBJ_dcall tick; printf 'xo_obj_call tick=%s\n' "$REPLY"
)
```

```text
xo_call tick=ring
xo_dcall tick=ring
xo_obj_call tick=shield:2
```

### `xo_super`

```bash
xo_super HANDLE [arguments...]
```

- **Arguments:** object handle and optional arguments; there is no method-name
  argument. The method name and defining class are inferred from the caller
  function name. `xo_super` is a same-name super call, not a general
  parent-method dispatcher, and has no entry point for cross-name calls.
- **REPLY:** not set by the dispatcher; it forwards the parent method's value.
- **Return status:** the parent method's status; failure if the caller is not a
  class-defined method or the parent has no such method.
- **Notes:** `xo_super` infers both the method's defining class and its name
  from the current function name `<Class>_<method>` and calls the effective
  same-name method on that class's parent. It works for inherited methods and survives inserting an
  intermediate class. It must be called directly from the class-defined method
  body; wrapping it through a helper makes `FUNCNAME` infer the helper name and
  fail. `xo_super` follows the class inheritance chain only and
  does not participate in Mixin resolution: it does not read `{MIX}`, does not
  search Mixin MRO for the next implementation, and cannot be used inside a
  Mixin-supplied method (Mixin methods have no class-definition context, so
  such a call fails). If the parent class's own effective same-name method is
  supplied by a parent Mixin, the parent wrapper resolves it normally; that is
  not `xo_super` Mixin support. Explicit parent-name calls remain valid for
  intentional bypass or performance-sensitive code.

### `xo_obj_call`

```bash
xo_obj_call HANDLE METHOD [arguments...]
```

- **Arguments:** same as `xo_call`.
- **REPLY:** not set by the dispatcher; it forwards the method's value.
- **Return status:** the selected implementation's status. It runs the
  first-added object-level mixin that provides `METHOD`; if none does, it falls
  back to the class wrapper used by `xo_call`. The fallback can be a class
  method, a class-level mixin, or an inherited method.

```bash
(
    xo_obj_born_named OBJ_objcall Unit
    xo_obj_mixin_add OBJ_objcall M_Shield
    xo_obj_mixin_list OBJ_objcall; printf 'mixins=%s\n' "$REPLY"
    xo_call OBJ_objcall tick; printf 'xo_call tick=%s\n' "$REPLY"
    xo_obj_call OBJ_objcall tick; printf 'xo_obj_call tick=%s\n' "$REPLY"
    unit_state OBJ_objcall
)
```

```text
mixins=M_Shield
xo_call tick=ring
xo_obj_call tick=shield:2
OBJ_objcall: hp=10 hits=0 shield=2
```

### `xo_obj_call_all`

```bash
xo_obj_call_all HANDLE METHOD [arguments...]
```

- **Arguments:** same as `xo_call`.
- **REPLY:** not cleared or set by the dispatcher; each called implementation may
  set it, so the last implementation's value remains.
- **Return status:** success after iterating the matching object-level mixin
  implementations. It does not aggregate failures and does not call class
  methods or class-level mixins. If no object-level mixin provides `METHOD`, it
  succeeds without calling anything.

```bash
(
    xo_obj_born_named OBJ_all Unit
    xo_obj_mixin_add OBJ_all M_Shield M_Fire
    CALLS=()
    xo_obj_call_all OBJ_all tick; rc=$?
    printf 'status=%s REPLY=%s CALLS=%s\n' "$rc" "$REPLY" "${CALLS[*]}"
)
```

```text
status=0 REPLY=fire CALLS=shield fire
```

## Type and class queries

### `xo_class_of`

```bash
xo_class_of HANDLE
```

- **Arguments:** an object handle.
- **REPLY:** the class name, or empty for a missing/dead handle.
- **Return status:** success; this function does not validate the pool.

```bash
(
    xo_obj_born_named OBJ_classof Unit
    xo_class_of OBJ_classof
    printf 'REPLY=%s\n' "$REPLY"
    xo_obj_mixin_add OBJ_classof M_Shield
    xo_class_of OBJ_classof
    printf 'with mixin REPLY=%s\n' "$REPLY"
)
```

```text
REPLY=Unit
with mixin REPLY=Unit
```

### `xo_is_a`

```bash
xo_is_a HANDLE CLASS
```

- **Arguments:** `HANDLE` is an object, `CLASS` is a class name.
- **REPLY:** not used.
- **Return status:** success when the object is live and its class or an ancestor
  is `CLASS`; failure otherwise. Mixins are not classes.

```bash
(
    xo_obj_born_named OBJ_isa Unit
    xo_is_a OBJ_isa Unit; printf 'Unit is_a Unit: %s\n' "$?"
    xo_is_a OBJ_isa Base; printf 'Unit is_a Base: %s\n' "$?"
    xo_is_a OBJ_isa BaseX; printf 'Unit is_a BaseX: %s\n' "$?"
    xo_obj_born_named OBJ_isatree Node
    xo_is_a OBJ_isatree BaseX; printf 'Node is_a BaseX: %s\n' "$?"
    xo_is_a OBJ_isatree Base; printf 'Node is_a Base: %s\n' "$?"
)
```

```text
Unit is_a Unit: 0
Unit is_a Base: 0
Unit is_a BaseX: 1
Node is_a BaseX: 0
Node is_a Base: 0
```

## Object mixins

### `xo_obj_mixin_add`

```bash
xo_obj_mixin_add HANDLE MIXIN [MIXIN...]
```

- **Arguments:** a live object and one or more mixin names. Names already held
  are skipped; duplicate names in the same call are rejected before injection.
  The class object must have an effective `{OBJMIX}` field.
- **REPLY:** not used.
- **Return status:** success after adding the arguments in order and running
  each new mixin's `_init`; failure for no names, an unknown object, a missing
  `{OBJMIX}`, duplicate names, an incompatible `FLT`, or a mixin with neither a
  public method nor `_init`. A later argument failure can leave earlier
  arguments applied.
- **Notes:** a mixin's public methods are read from `XO_MIXIN_METHODS` when it is
  added. Each added method is routed to that mixin; the first added provider of
  a method wins for `xo_obj_call`.

```bash
(
    xo_obj_born_named OBJ_mixadd Unit
    xo_obj_mixin_list OBJ_mixadd; printf 'before list=[%s]\n' "$REPLY"
    unit_state OBJ_mixadd
    xo_obj_mixin_add OBJ_mixadd M_Shield
    xo_obj_mixin_list OBJ_mixadd; printf 'after list=[%s]\n' "$REPLY"
    unit_state OBJ_mixadd
    xo_obj_call OBJ_mixadd hit; printf 'obj_call hit=%s\n' "$REPLY"
    xo_obj_call OBJ_mixadd tick; printf 'obj_call tick=%s\n' "$REPLY"
    unit_state OBJ_mixadd
)
```

```text
before list=[]
OBJ_mixadd: hp=10 hits=0 shield=0
after list=[M_Shield]
OBJ_mixadd: hp=10 hits=0 shield=1
obj_call hit=shield-hit
obj_call tick=shield:2
OBJ_mixadd: hp=10 hits=0 shield=2
```

### `xo_obj_mixin_delete`

```bash
xo_obj_mixin_delete HANDLE [MIXIN...]
```

- **Arguments:** a live object and zero or more mixin names. With no names, all
  held object mixins are removed. Names not held are ignored. Duplicate names in
  one call are rejected before cleanup.
- **REPLY:** not used.
- **Return status:** success after cleanup and route rebuilding; failure for an
  unknown object or duplicate names. Cleanup hook statuses are not propagated.
- **Notes:** each removed mixin's `_cleanup` runs before its routes are removed.
  Removing the first provider of a method rebinds the route to the next holder,
  or removes it so `xo_obj_call` falls back to the class.

```bash
(
    xo_obj_born_named OBJ_mixdel Unit
    xo_obj_mixin_add OBJ_mixdel M_Shield
    xo_obj_mixin_list OBJ_mixdel; printf 'before list=[%s]\n' "$REPLY"
    unit_state OBJ_mixdel
    xo_obj_call OBJ_mixdel tick; printf 'before tick=%s\n' "$REPLY"
    xo_obj_mixin_delete OBJ_mixdel M_Shield
    xo_obj_mixin_list OBJ_mixdel; printf 'after list=[%s]\n' "$REPLY"
    unit_state OBJ_mixdel
    xo_obj_call OBJ_mixdel tick; printf 'after tick=%s\n' "$REPLY"
)
```

```text
before list=[M_Shield]
OBJ_mixdel: hp=10 hits=0 shield=1
before tick=shield:2
after list=[]
OBJ_mixdel: hp=10 hits=0 shield=0
after tick=ring
```

### `xo_obj_mixin_list`

```bash
xo_obj_mixin_list HANDLE
```

- **Arguments:** a live object handle.
- **REPLY:** cleared first, then the space-separated object-mixin list; empty if
  none.
- **Return status:** success for a live object; failure if the handle is unknown
  or no longer in `XO_OBJ_POOL`, with `REPLY` left empty. A fired object still
  has its variable, but it is no longer live and this query rejects it.

```bash
(
    xo_obj_born_named OBJ_mixlist Unit
    xo_obj_mixin_list OBJ_mixlist; printf 'empty list=[%s]\n' "$REPLY"
    xo_obj_mixin_add OBJ_mixlist M_Shield M_Fire
    xo_obj_mixin_list OBJ_mixlist; printf 'list=[%s]\n' "$REPLY"
)
```

```text
empty list=[]
list=[M_Shield M_Fire]
```

## Tree field helpers

These helpers use `{field}$X` keys and are for tree classes only. Do not use
them on flat classes. `xo_set` and `xo_qset` take complete `field = value`
triples; `xo_get` takes complete `field :- variable` triples. The middle token
is syntactic; the first and third tokens are the field and destination variable.
`xo_set` and `xo_qset` do not use `REPLY`.

Always pass complete triples. The setter implementations do not validate the
argument count; an incomplete group can make them loop without making progress.
`xo_get` ignores a trailing incomplete group.

### `xo_set`

```bash
xo_set HANDLE FIELD = VALUE [FIELD = VALUE...]
```

- **Arguments:** a tree object and one or more `FIELD = VALUE` triples for
  declared fields. An existing leaf is assigned directly; a missing leaf is
  created through the `x` insert path, which is still an ad hoc field outside
  the class declaration.
- **REPLY:** not used.
- **Return status:** success after all triples; failure if creating a missing
  field fails. Never overwrite a container field with this helper.

```bash
(
    xo_obj_born_named OBJ_set Node
    xo_get OBJ_set rank :- before
    printf 'before rank=%s\n' "$before"
    xo_set OBJ_set rank = 7
    xo_get OBJ_set rank :- after
    printf 'after rank=%s\n' "$after"
)
```

```text
before rank=0
after rank=7
```

### `xo_qset`

```bash
xo_qset HANDLE FIELD = VALUE [FIELD = VALUE...]
```

- **Arguments:** same shape as `xo_set`, but the fields must already exist. It
  writes the wrapped key directly and performs no structural validation.
- **REPLY:** not used.
- **Return status:** success after all triples. A missing field creates a ghost
  key that the `x` walkers cannot see; never use it to add a field.
- **Notes:** this is a low-level fast path. For a hot loop, write the existing
  associative-array key directly instead of calling a helper per field.

```bash
(
    xo_obj_born_named OBJ_qset Node
    xo_get OBJ_qset rank :- before
    printf 'before rank=%s\n' "$before"
    xo_qset OBJ_qset rank = 9
    xo_get OBJ_qset rank :- after
    printf 'after rank=%s\n' "$after"
)
```

```text
before rank=0
after rank=9
```

### `xo_get`

```bash
xo_get HANDLE FIELD :- VARIABLE [FIELD :- VARIABLE...]
```

- **Arguments:** a tree object and one or more `FIELD :- VARIABLE` triples. The
  middle token is ignored; the named shell variable receives the field's value.
  Do not use `_xo_obj` as a receiver; it is reserved by the implementation.
- **REPLY:** not used.
- **Return status:** success after each complete triple. A missing field assigns
  the empty string. A trailing incomplete group is ignored.

```bash
(
    xo_obj_born_named OBJ_get Node
    xo_set OBJ_get name = Gold
    xo_set OBJ_get rank = 3
    xo_get OBJ_get name :- got_name rank :- got_rank
    printf 'name=%s rank=%s\n' "$got_name" "$got_rank"
    xo_get OBJ_get missing :- got_missing
    printf 'missing=%q\n' "$got_missing"
)
```

```text
name=Gold rank=3
missing=''
```

## Inspection

### `xo_class_methods_print`

```bash
xo_class_methods_print CLASS
```

- **Arguments:** one class name.
- **REPLY:** not used; output is printed to standard output.
- **Return status:** success after printing the class's method list; failure if
  the class object is not defined. The list is only complete after `xo_init`
  has built the effective class methods.

```bash
(
    xo_class_methods_print Unit
)
```

```text
born                     (own)
hit                      (own)
retire                   (own)
ring                     (from mixin M_Ring)
tick                     (from mixin M_Ring)
print                    (inherited from Base)
save_state               (inherited from Base)
load_state               (inherited from Base)
```

### `xo_dump_inher_chain`

```bash
xo_dump_inher_chain
```

- **Arguments:** none.
- **REPLY:** not used; output is printed to standard output.
- **Return status:** success after dumping the canonical inheritance tree;
  failure if `xo_init` has not run.
- **Notes:** this is the raw tree. The escaped `\u001c` marker is the physical
  `$X` separator at the end of `X_VALUE_NULL`.

```bash
(
    xo_dump_inher_chain
)
```

```text
XO_CLASS_INHER_TREE(1) ->
    {Base}
        {Unit} => null\u001c
        {BaseX}
            {Node} => null\u001c
    next => 6
```

### `xo_debug_classes`

```bash
xo_debug_classes [INDENT]
```

- **Arguments:** optional indentation width; default 4.
- **REPLY:** not used; output is printed to standard output.
- **Return status:** success after building and dumping a temporary debug tree;
  failure if `xo_init` has not run or the dump fails.
- **Notes:** the temporary tree shows `{@META}`, `{@ATTRIBUTES}`,
  `{@FUNCTIONS}`, `{@MIXINS}`, and a root `{__MIXINS}` section. It does not
  modify the canonical class tree. Do not call it in a hot loop.

```bash
(
    xo_debug_classes 2 | head -n 24
)
```

```text
_xd_tree(1) ->
  {Base}
    {Unit}
      {@META}
        {SUP} => Base
        {FLT} => 1
        {CLS} => Unit
        {OBJMIX} =>
        {MIX} => M_Ring
      {@ATTRIBUTES}
        {shield} => 0
        {hits} => 0
        {hp} => 10
      {@FUNCTIONS}
        {born} => own
        {hit} => own
        {retire} => own
        {ring} => M_Ring
        {tick} => M_Ring
        {print} => Base
        {save_state} => Base
        {load_state} => Base
      {@MIXINS}
        {M_Ring} => 1
```

The command above prints the first 24 lines, ending at the end of the `Unit`
block. The complete dump continues with `BaseX`, `Node`, the root metadata, and
the `{__MIXINS}` inventory.

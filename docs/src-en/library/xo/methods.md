# Methods and dispatch

Methods are ordinary Bash functions. The first argument is the object handle;
the usual body binds it with `local -n self=$1`. Remaining arguments follow the
handle. A public method is named `<Class>_<method>` or `<Mixin>_<method>`; a
double underscore, as in `Card__helper`, marks a private helper that is not
injected or inherited.

The public registry lists only the methods a class or mixin defines itself. The
class's inherited and class-level mixin methods are added by `xo_init`. See
[Class definitions](classes.md) and [Inheritance and mixins](mixins.md) for the
registration rules.

## Direct calls

The fastest call for a known class is the plain function `Card_act "$obj" 7`.
That call prints nothing by itself; the runnable example below prints the value
left in `REPLY`. A direct call bypasses all dispatch. It also bypasses
object-level mixins: a direct `Card_act` call never considers an ability added
with `xo_obj_mixin_add`.

### Parent calls and self calls

To call a parent implementation explicitly, you can write the parent function
name directly, for example:

```bash
Entity_retire "$1"
BossBase_born "$1"
```

Do not build a parent method name from `self[{SUP}$X]`. `{SUP}` records the
parent of the **object's actual class**, not the parent of the class where the
currently running method was defined. If a parent-defined method is inherited
and runs on a subclass object, `self[{SUP}$X]` can point back to the defining
class itself, causing recursion or skipping a layer. For example, inheritance
can make a `PlaneHornet` object execute `Plane_retire`.

When calling a public method on the same object, use `xo_call` so subclass
overrides are respected; do not hard-code `CurrentClass_method`. `{SUP}` is for
metadata, debugging, and inheritance checks only.

Explicit parent calls name a concrete parent class, so inserting a class into
the hierarchy does not redirect existing super calls. For example, after
`Base → Child` becomes `Base → Middle → Child`, a `Child` method that still
calls `Base_foo "$1"` continues to skip `Middle_foo`. Review these calls when
the hierarchy changes and decide explicitly whether to update them.

Class-defined methods may also use `xo_super`:

```bash
xo_super "$1" [args...]
```

`xo_super` takes no method-name argument. It derives both the defining class and
the method name from the caller function name `<Class>_<method>`, then calls the
effective same-name method on that definition class's parent. This is useful
when the method may be inherited by subclasses or when the hierarchy may later
gain an intermediate class. The parent need not implement the method itself;
the parent's same-name wrapper resolves its effective implementation through
the parent's own inheritance chain and class-level mixins.

`xo_super` is a **same-name super call**, not a general parent-method
dispatcher. The current method name comes from the caller function name, so
there is no argument for selecting a different method. To invoke another public
method, use `xo_call "$1" other` so the current object's class-level dispatch
and subclass overrides apply; do not use `xo_super` as an entry point to a
differently named parent method.

`xo_super` follows the class inheritance chain only and **does not participate
in Mixin resolution**. It does not read `{MIX}`, does not search Mixin MRO for
the next implementation, and cannot be used inside a Mixin-supplied method:
Mixin methods have no class-definition context, so such a call fails. If the
parent class's own effective same-name method happens to be supplied by a
parent Mixin, the parent wrapper resolves it normally; this is not `xo_super`
Mixin support.

It must be called directly from the class-defined method body; calling it
through a private helper would infer the helper's name and fail. Explicit
parent calls remain valid and are useful for performance-sensitive code,
intentionally skipping an intermediate class, or pinning a specific layer.
Choose according to the business case.

## Class-level resolution order

When `xo_init` builds the class, it resolves each method in this order:

```text
1. the class's own function          Class_method
2. the first class-level mixin       M_Mixin_method, left to right in {MIX}
3. the inherited effective method    the parent's final implementation
```

A class defines its own function to override both mixins and inheritance. The
`{MIX}` list is inherited and re-applied at each class, so a mixin can override a
method the parent implemented itself. The example below shows that with `speak`:
`Root_speak` exists, but `M_Alpha_speak` wins in `Card`.

The generated class method is only a dispatcher. For example, if `Card` gets
`tick` from `M_Alpha`, then `Card_tick` calls `M_Alpha_tick`. `xo_dcall` skips
that generated layer and calls the final implementation directly.

## Dispatch helpers

```text
xo_call        class-level dispatch; no object-level mixins
xo_dcall       final class/mixin implementation; no object-level mixins
xo_super       parent implementation of a class-defined method's own name
xo_obj_call    first object-level mixin that provides the method, else class
xo_obj_call_all every object-level mixin that provides the method; no class
```

| Helper | Class method | Class-level mixin | Inherited | Object-level mixin |
|---|---|---|---|---|
| `xo_call` | yes | yes | yes | no |
| `xo_dcall` | yes | yes, final implementation | yes, final implementation | no |
| `xo_obj_call` | fallback | fallback | fallback | first holder |
| `xo_obj_call_all` | no | no | no | every holder |

Object-level mixins are checked only by `xo_obj_call` and `xo_obj_call_all`.
For example, if `M_Shield` supplies `act` and the class itself also has `act`,
`xo_obj_call` runs `M_Shield_act`, while `xo_call` and `xo_dcall` still run the
class implementation. Removing the last object-level provider makes
`xo_obj_call` fall back to the class wrapper.

`xo_obj_call_all` deliberately has no class fallback. It is for fan-out hooks
where every ability must run its own state maintenance; a class without such a
hook must not be invoked silently as a default. If there is no match, the call
does nothing and still succeeds.

All four helpers forward the method's arguments. They return the selected
method's status unchanged. They do not clear `REPLY`; a method that returns a
value sets it. A dispatch on a dead or invalid handle is not checked against the
pool: it can become a Bash "command not found" failure. Check
`XO_OBJ_POOL[$obj]` before calling if the handle may be stale.

## Runnable dispatch example

Run this in a fresh shell from the repository root. It defines a small
inheritance chain, class-level mixins, and object-level mixins, then prints the
resolution at each step.

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -ga CALLS=()

Root_born () { :; }
Root_retire () { :; }
Root_speak () { REPLY=root; }

M_Alpha_act () { REPLY=alpha-act; }
M_Alpha_speak () { REPLY=alpha-speak; }
M_Alpha_tick () { REPLY=alpha; }
M_Beta_tick () { REPLY=beta; }

M_Shield_act () { REPLY=shield-act; }
M_Shield_tick () { CALLS+=(shield); REPLY=shield; }
M_Fire_tick () { CALLS+=(fire); REPLY=fire; }

readonly M_AlphaStaticTemplate='
    M_AlphaObj ->
        {CLS} => M_Alpha
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'
readonly M_BetaStaticTemplate='
    M_BetaObj ->
        {CLS} => M_Beta
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'
readonly M_ShieldStaticTemplate='
    M_ShieldObj ->
        {CLS} => M_Shield
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'
readonly M_FireStaticTemplate='
    M_FireObj ->
        {CLS} => M_Fire
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'

declare -gA RootObj=(
    ["{CLS}$X"]=Root
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
)

declare -gA CardObj=(
    ["{CLS}$X"]=Card
    ["{SUP}$X"]=Root
    ["{MIX}$X"]='M_Alpha M_Beta'
    ["{OBJMIX}$X"]=''
)

Card_act () { REPLY=card; }

XO_CLASS_FLAT_OBJ_VARS[RootObj]=1
XO_CLASS_METHODS[Root]='born retire speak'
XO_CLASS_FLAT_OBJ_VARS[CardObj]=1
XO_CLASS_METHODS[Card]='act'
XO_MIXIN_METHODS[M_Alpha]='act speak tick'
XO_MIXIN_METHODS[M_Beta]='tick'
XO_MIXIN_METHODS[M_Shield]='act tick'
XO_MIXIN_METHODS[M_Fire]='tick'

xo_init 1

xo_obj_born_named OBJ_card Card

printf '%s\n' '--- resolution ---'
Card_act OBJ_card
printf 'direct act=%s\n' "$REPLY"
xo_call OBJ_card act
printf 'xo_call act=%s\n' "$REPLY"
xo_call OBJ_card speak
printf 'xo_call speak=%s\n' "$REPLY"
xo_call OBJ_card tick
printf 'xo_call tick=%s\n' "$REPLY"
xo_obj_call OBJ_card act
printf 'xo_obj_call act=%s\n' "$REPLY"

printf '%s\n' '--- add M_Shield ---'
xo_obj_mixin_add OBJ_card M_Shield
xo_obj_mixin_list OBJ_card
printf 'list=%s\n' "$REPLY"
xo_call OBJ_card act
printf 'xo_call act=%s\n' "$REPLY"
xo_obj_call OBJ_card act
printf 'xo_obj_call act=%s\n' "$REPLY"
xo_dcall OBJ_card tick
printf 'xo_dcall tick=%s\n' "$REPLY"

printf '%s\n' '--- add M_Fire ---'
xo_obj_mixin_add OBJ_card M_Fire
CALLS=()
xo_obj_call_all OBJ_card tick
rc=$?
printf 'call_all status=%s CALLS=%s\n' "$rc" "${CALLS[*]}"
xo_call OBJ_card tick
printf 'xo_call tick=%s\n' "$REPLY"

printf '%s\n' '--- remove object mixins ---'
xo_obj_mixin_delete OBJ_card M_Shield M_Fire
CALLS=()
REPLY=sentinel
xo_obj_call_all OBJ_card tick
rc=$?
printf 'call_all status=%s REPLY=%s CALLS=%s\n' \
    "$rc" "$REPLY" "${CALLS[*]:-empty}"
xo_obj_call OBJ_card tick
printf 'xo_obj_call tick=%s\n' "$REPLY"
```

```text
--- resolution ---
direct act=card
xo_call act=card
xo_call speak=alpha-speak
xo_call tick=alpha
xo_obj_call act=card
--- add M_Shield ---
list=M_Shield
xo_call act=card
xo_obj_call act=shield-act
xo_dcall tick=alpha
--- add M_Fire ---
call_all status=0 CALLS=shield fire
xo_call tick=alpha
--- remove object mixins ---
call_all status=0 REPLY=sentinel CALLS=empty
xo_obj_call tick=alpha
```

The transcript shows own `Card_act` winning over `M_Alpha_act`, and
`M_Alpha_speak` winning over inherited `Root_speak`. `M_Alpha_tick` beats
`M_Beta_tick` because it is earlier in `{MIX}`. Adding `M_Shield` changes
`xo_obj_call act` but not `xo_call` or `xo_dcall`. `xo_obj_call_all` runs the
object providers in registration order (`shield fire`). After both are removed,
`xo_obj_call_all` leaves `REPLY` at the sentinel and does not call the class's
`tick`.

## Tree field helpers

`xo_set`, `xo_qset`, and `xo_get` are for tree classes only. They operate on
one wrapped field at a time. Flat classes do not use these helpers: their fixed
fields and dynamic namespaced keys are ordinary associative-array keys; see
[Flat dynamic attributes](classes.md#flat-dynamic-attributes).

```text
xo_set HANDLE FIELD = VALUE ...
xo_qset HANDLE FIELD = VALUE ...
xo_get HANDLE FIELD :- VARIABLE ...
```

The middle token of each triple is syntactic and is ignored. `xo_set` is the
safe setter for declared fields; if the field is missing it can create it
through the `x` insert path, but runtime field creation is still an ad hoc field
outside the class declaration. `xo_qset` writes the wrapped key directly and
must only be used for fields that already exist; otherwise it creates a ghost
key that the tree walkers cannot see. `xo_get` writes into the named shell
variables and does not use `REPLY`. The receiver must not be named `_xo_obj`.

Always pass complete triples. The setter loop does not validate the remaining
argument count; an incomplete group can make `xo_set` or `xo_qset` spin. A
trailing incomplete group passed to `xo_get` is ignored.

Here is a runnable tree example in a fresh shell. It uses `xo_get` to print the
field before and after, so the effect is visible.

```bash
. ./src/bashlib/xo.sh >/dev/null

readonly TreeNodeStaticTemplate='
    TreeNodeObj ->
        {CLS} => TreeNode
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {rank} => 0
'

XO_CLASS_TREE_TMPL_VARS[TreeNodeStaticTemplate]=1
XO_CLASS_METHODS[TreeNode]=''

xo_init 1
xo_obj_born_named OBJ_node TreeNode

xo_get OBJ_node rank :- before
printf 'before rank=%s\n' "$before"
xo_set OBJ_node rank = 7
xo_get OBJ_node rank :- after_set
printf 'after set rank=%s\n' "$after_set"
xo_qset OBJ_node rank = 9
xo_get OBJ_node rank :- after_qset
printf 'after qset rank=%s\n' "$after_qset"
xo_get OBJ_node missing :- got_missing
printf 'missing=%q\n' "$got_missing"
```

```text
before rank=0
after set rank=7
after qset rank=9
missing=''
```

`xo_set` and `xo_qset` do not use `REPLY`; their visible effect is the changed
object field. `xo_qset` is a low-level fast path, not a routine replacement for
`xo_set`. In a hot loop, write the existing key directly.

## Inherited methods and hooks

Every class ultimately inherits `Base`. `Base` supplies no-op `born` and
`retire`, `print`, `print_meta`, and snapshot hooks `save_state` / `load_state`. `BaseX` is
the tree root and overrides `print` with `x_dump`. A class's own overrides must
be listed in `XO_CLASS_METHODS`; inherited methods must not be copied into the
child's registry.

For higher-level views of the effective method table, use
`xo_class_methods_print` and `xo_debug_classes`; see
[Debugging and validation](debug.md).

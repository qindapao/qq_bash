# The `xo` object system

`xo` is a small object system written in Bash. It does not add a runtime or a
new syntax. A class is data, an object is a global associative array, and a
method is a function whose first argument is the object's name. That keeps the
whole system visible to ordinary Bash tools such as `declare -p` and `set -x`.

The design rules are:

```text
Objects are data.
Methods are functions.
Birth and cleanup are explicit.
Dispatch is optional.
```

Load the library from the repository root:

```bash
. ./src/bashlib/xo.sh >/dev/null
```

That setup block prints nothing. The runnable examples on these pages redirect
the library's load-time grammar banner to `/dev/null` so the transcripts show
only the example output. If you
copy an example, keep the redirect or remove it as you prefer.

`xo` requires Bash 4.4.23 or newer; Bash 5+ is the supported performance target.
It uses associative arrays, namerefs, and functions from the `x` tree layer,
which `xo.sh` sources for you.

## The mental model

- A **flat class** is an associative array named `<Class>Obj`. Its user fields
  are plain keys such as `hp`; it may also use dynamic namespaced keys for
  shallow grouping (see [class definitions](classes.md#flat-dynamic-attributes)).
- A **tree class** is declared with a template named
  `<Class>StaticTemplate`. `xo_init` builds its class object. Its user fields
  keep wrapped keys such as `{hp}$X` and support nested objects and arrays.
- An **object** is one instance of a class, stored in a global associative
  array whose name is its **handle**, for example `OBJ_11` or `OBJ_player`.
  Handles are ordinary variable names, not pointers.
- A **method** is a function named `<Class>_<method>`. It receives the handle as
  `$1`; the usual implementation binds it with `local -n self=$1`. Extra
  arguments follow the handle.
- A **composite object** owns other objects by storing their handles in fields;
  the child object itself is not copied into the parent. The parent's `retire`
  hook must bury the children it owns.
- **Born** creates an object, **bury** destroys it, and **fire**/**hire** reuse
  its storage for simple objects. All of these steps are explicit.
- **Dispatch** is a convenience. You can call `Class_method "$obj" args...`
  directly, or use `xo_call "$obj" method args...`.

`xo_init` must run once after all classes and mixins have been declared and
registered. It validates (during development), merges inheritance, injects
class-level mixin methods, and prepares the dispatch functions. A second
`xo_init` is a no-op; classes added after a successful init are not picked up.

## Complete flat example

This program defines, registers, initializes, creates, calls, and destroys a
flat class. Save it as a file or paste it into a Bash session started at the
repository root.

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -gA CounterObj=(
    ["{CLS}$X"]=Counter
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [value]=0
)

Counter_born () {
    local -n self=$1
    self[value]=${2:-0}
}

Counter_inc () {
    local -n self=$1
    local -i by=${2:-1}
    self[value]=$(( self[value] + by ))
    REPLY=${self[value]}
}

Counter_retire () { :; }

XO_CLASS_FLAT_OBJ_VARS[CounterObj]=1
XO_CLASS_METHODS[Counter]='born inc retire'

xo_init

xo_obj_born Counter 2
printf 'handle=%s\n' "$REPLY"
obj=$REPLY

xo_call "$obj" inc
declare -n view=$obj
printf 'inc -> REPLY=%s value=%s\n' "$REPLY" "${view[value]}"
unset -n view

xo_obj_bury "$obj"
if declare -p "$obj" >/dev/null 2>&1; then
    printf 'variable=live\n'
else
    printf 'variable=gone\n'
fi
if [[ -n "${XO_OBJ_POOL[$obj]+_}" ]]; then
    printf 'pool=live\n'
else
    printf 'pool=gone\n'
fi
```

The output is:

```text
handle=OBJ_11
inc -> REPLY=3 value=3
variable=gone
pool=gone
```

What happened:

```text
CounterObj        class data; Counter is one flat class
Counter_born      copies its arguments into the new object
XO_CLASS_*        makes the class visible to xo_init
xo_init           builds the class object and dispatch wrappers
xo_obj_born       allocates OBJ_11, copies defaults, runs Counter_born
xo_call           runs the Counter_inc implementation
xo_obj_bury       runs Counter_retire, then removes the variable and pool entry
```

The handle is returned in `REPLY` by `xo_obj_born`. The class's own public
methods are listed in `XO_CLASS_METHODS`; inherited methods are not listed
there.

## Complete tree-class example

Tree classes use the same lifecycle, but store their user fields as wrapped
keys and can contain nested objects and arrays. Use a tree class when the data
is naturally nested; use a flat class for fixed records and hot objects.

```bash
. ./src/bashlib/xo.sh >/dev/null

readonly SquadStaticTemplate='
    SquadObj ->
        {CLS} => Squad
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {members}
            o = alice
            o = bob
'

Squad_born () {
    local -n self=$1
    self["{name}$X"]=${2:-unnamed}
}

Squad_rename () {
    local -n self=$1
    self["{name}$X"]=$2
}

XO_CLASS_TREE_TMPL_VARS[SquadStaticTemplate]=1
XO_CLASS_METHODS[Squad]='born rename'

xo_init

xo_obj_born Squad Blue
obj=$REPLY
printf 'handle=%s\n' "$obj"

xo_call "$obj" rename Gold
x_get_leaf "$obj" "{name}$X"
printf 'name=%s\n' "$REPLY"
x_get_leaf "$obj" "{members}$X[0]$X"
printf 'first member=%s\n' "$REPLY"
x_get_leaf "$obj" "{members}$X[1]$X"
printf 'second member=%s\n' "$REPLY"

xo_obj_bury "$obj"
if declare -p "$obj" >/dev/null 2>&1; then
    printf 'variable=live\n'
else
    printf 'variable=gone\n'
fi
```

The output is:

```text
handle=OBJ_11
name=Gold
first member=alice
second member=bob
variable=gone
```

A tree-class instance stores `name` as the physical key `{name}$X`. Nested
nodes are accessed through the `x` API, such as `x_get_leaf`, `x_insert`, and
`x_dump`. See [the x tree](../x/README.md) for those functions. For one-level
tree fields, [`xo_set`, `xo_qset`, and `xo_get`](methods.md#tree-field-helpers)
are small wrappers around the wrapped-key convention.

The `{FLT} => 0` metadata value marks a tree class. A flat class is defined with
`<Class>Obj` directly and must not use a template; a tree class must use a
template and must not be defined as an array. The two shapes cannot be switched
at runtime. The complete rules are on [Class definitions](classes.md).

<a id="object-composition"></a>
## Object composition: a parent owns child objects

Composition means that one object stores the **handle** of another object in
one of its fields. The child is a separate global array in `XO_OBJ_POOL`; it is
not nested data inside the parent's array. This is the recommended alternative
to deep `{a}${b}${c}$X` paths: keep each object small and store a handle at the
boundary.

The parent creates the child in its `born` hook. The parent's `retire` hook is
responsible for burying the child, because `xo_obj_bury` only removes the
handle it was given; it does not walk object fields. Ownership is one-to-one:
do not share a child handle between parents, and do not `unset` a child
directly.

This complete example defines a `Car` that owns an `Engine`:

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -gA EngineObj=(
    ["{CLS}$X"]=Engine
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [power]=0
)

Engine_born () {
    local -n self=$1
    self[power]=${2:-0}
}

Engine_retire () { :; }

declare -gA CarObj=(
    ["{CLS}$X"]=Car
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [name]=
    [engine]=
)

Car_born () {
    local -n self=$1
    self[name]=${2:-car}
    xo_obj_born Engine "${3:-100}" || return $?
    self[engine]=$REPLY
}

Car_retire () {
    local -n self=$1
    local child=${self[engine]}
    [[ -n "$child" ]] || return 0
    if [[ -n "${XO_OBJ_POOL[$child]+_}" ]] ; then
        xo_obj_bury "$child" || return $?
    fi
    self[engine]=''
}

XO_CLASS_FLAT_OBJ_VARS[EngineObj]=1
XO_CLASS_FLAT_OBJ_VARS[CarObj]=1
XO_CLASS_METHODS[Engine]='born retire'
XO_CLASS_METHODS[Car]='born retire'

xo_init

xo_obj_born Car sedan 150
car=$REPLY
declare -n cv=$car
child=${cv[engine]}
printf 'before: car=%s name=%s engine=%s\n' "$car" "${cv[name]}" "$child"
printf 'before: live car=%s live engine=%s\n' \
    "$([[ -n ${XO_OBJ_POOL[$car]+_} ]] && echo yes || echo no)" \
    "$([[ -n ${XO_OBJ_POOL[$child]+_} ]] && echo yes || echo no)"
unset -n cv
declare -n ev=$child
printf 'before: engine power=%s\n' "${ev[power]}"
unset -n ev

xo_obj_bury "$car"

printf 'after: car_var=%s car_pool=%s engine_var=%s engine_pool=%s\n' \
    "$(declare -p "$car" >/dev/null 2>&1 && echo present || echo gone)" \
    "$([[ -n ${XO_OBJ_POOL[$car]+_} ]] && echo yes || echo no)" \
    "$(declare -p "$child" >/dev/null 2>&1 && echo present || echo gone)" \
    "$([[ -n ${XO_OBJ_POOL[$child]+_} ]] && echo yes || echo no)"
```

The output is:

```text
before: car=OBJ_11 name=sedan engine=OBJ_12
before: live car=yes live engine=yes
before: engine power=150
after: car_var=gone car_pool=no engine_var=gone engine_pool=no
```

`Car` keeps only `OBJ_12` in its `engine` field. When `xo_obj_bury OBJ_11`
runs, `Car_retire` buries `OBJ_12` before the parent is removed; both variables
and both pool entries are gone afterward.

The parent may be a tree class instead of a flat class. In that case the field
is stored as a wrapped key such as `{engine}$X`; use `xo_set` / `xo_get` for
one-level access, and keep the same ownership rule in `retire`.

A composite object must use `xo_obj_bury`, not `xo_obj_fire`. `retire` does not
know whether it is running for a bury or a fire; firing a parent would retire
its children while keeping the parent, leaving dead child handles in a later
`hire` of the parent.

## The rest of the system

- [Class definitions](classes.md): flat and tree declarations, metadata,
  registration, templates, and validation.
- [Objects and lifecycle](objects.md): born, bury, hire, fire, pools, limits,
  named handles, and type checks.
- [Methods and dispatch](methods.md): method functions, `xo_call`, `xo_dcall`,
  `xo_obj_call`, `xo_obj_call_all`, and tree field helpers.
- [Inheritance and mixins](mixins.md): priority, class-level mixins, dynamic
  object mixins, and `_init` / `_cleanup`.
- [Debugging and validation](debug.md): strict initialization, class and object
  inspection, and troubleshooting.
- [API reference](api.md): signatures, argument kinds, `REPLY` use, and return
  status for every public function.

Snapshots are an optional extension in `xoe.sh`, not part of `xo.sh`. It adds
`xo_save` / `xo_load` and calls the `save_state` / `load_state` methods inherited
from `Base` for objects that have external state. See
[Data, binary, snapshots, and grammar](../modules.md) for the snapshot contract.

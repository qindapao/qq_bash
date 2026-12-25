# Class definitions

A class has one of two shapes:

- **Flat classes** are defined directly as an associative array named
  `<Class>Obj`. Their fields are plain keys such as `hp`.
- **Tree classes** are defined with a template named `<Class>StaticTemplate`.
  `xo_init` builds them. Their fields keep wrapped keys such as `{hp}$X` and
  can contain nested objects and arrays.

Choose the shape when you define the class and keep one shape per inheritance
chain. A flat class must be defined as `<Class>Obj`; a tree class must be defined
with a template. `xo_init` rejects definition-style mismatches and a tree child
of a flat class that has user fields. Changing shape in a subclass is not a
supported migration path. For genuine nested data, prefer composition. A flat
class may use dynamic namespaced keys for shallow grouping; see
[Flat dynamic attributes](#flat-dynamic-attributes).

Flat classes are the normal choice for small records and hot objects. Tree
classes are for nested data and are rooted at `BaseX`.

## Flat classes

A flat class is a normal associative array. Class metadata uses wrapped keys,
while user fields use plain keys:

```bash
declare -gA UnitObj=(
    ["{CLS}$X"]=Unit
    ["{SUP}$X"]=Base
    ["{MIX}$X"]=''
    ["{OBJMIX}$X"]=''
    [hp]=10
    [hits]=0
)

Unit_born () {
    local -n self=$1
    self[hits]=0
}

Unit_hit () {
    local -n self=$1
    self[hits]=$(( self[hits] + 1 ))
    self[hp]=$(( self[hp] - ${2:-1} ))
    REPLY=${self[hp]}
}

Unit_retire () { :; }

XO_CLASS_FLAT_OBJ_VARS[UnitObj]=1
XO_CLASS_METHODS[Unit]='born hit retire'
```

This definition prints nothing. It would be followed by `xo_init` and object
creation in a complete program; the README has that end-to-end run.

The object's user fields are `self[hp]` and `self[hits]`. There are no `x`
tree nodes in a flat class object, and the `x` tree accessors do not apply to
it.

`{MIX}` and `{OBJMIX}` are optional when the parent already supplies them, but
declaring them makes the intent visible. A class that wants object-level mixins
must have an effective `{OBJMIX}` field; see
[Inheritance and mixins](mixins.md#object-level-mixins).

## Tree classes

A tree class is declared as a single-quoted template string:

```bash
readonly NodeStaticTemplate='
    NodeObj ->
        {CLS} => Node
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {hp} => 10
        {stats}
            {wins} => 0
            {losses} => 0
        {tags}
            o = starter
            o = local
'

Node_born () {
    local -n self=$1
    self["{name}$X"]=${2:-unnamed}
}

XO_CLASS_TREE_TMPL_VARS[NodeStaticTemplate]=1
XO_CLASS_METHODS[Node]='born'
```

This definition prints nothing. The tree-class transcript in the README shows
the same declaration being initialized, born, read, and buried.

The template is parsed once by `xo_init`. It creates the class object `NodeObj`
and does not create an `x` tree per instance at definition time. Each `born`
copies the class object into a new instance, so user fields are read and written
with wrapped keys:

```bash
local -n self=$1
self["{hp}$X"]=5
```

Those are method fragments; they print nothing on their own. Nested fields use
the normal `x` path syntax. The README tree transcript shows `x_get_leaf`
printing a nested value; the full `x` path forms are documented under
[the x tree](../x/README.md).

The class-level `{MIX}` metadata line follows the same template rules. If a
tree class uses class-level mixins, put a non-empty list after `=>`, for
example `{MIX} => M_Ring M_Dash`.

### Template syntax

The first line names the generated class object. It is decorative in the sense
that the parser detects the template from the `StaticTemplate` variable name,
but the convention is `<Class>Obj ->`.

Rules that matter in practice:

```text
{field} => value       scalar leaf; the value begins after the single space
{field}                a container; children are indented on the following lines
o = value              an array element
o                      an array element that is itself a container
# comment              ignored
```

- The space after `=>` is syntax. A line `{field} => value` has the value
  `value`. Leading or trailing extra spaces become part of the value. Do not
  add them unless you mean them.
- For an empty string value, write `{field} => ` with exactly one space after
  `=>` and nothing else. Writing `{field} =>` without that space is a template
  error. This matters for empty `{MIX}` and `{OBJMIX}` fields.
- A template container needs at least one child. A bare `{field}` line with no
  children does not produce a usable node. If you need an empty object or array,
  create it in `born` with the `x` insert helpers and the `X_VALUE_NULL_OBJ` /
  `X_VALUE_NULL_ARR` sentinels. The x documentation describes the sentinel form
  if you need a static empty container.
- Template values are static. They are unescaped once, so `\\` in the template
  becomes `\`. Variables are not expanded while the template is parsed.
- `$X` is the separator used inside physical keys. In a template the parser adds
  the `{...}` wrapper for you; write `{name}`, not `"{name}$X"`.
- Large mutable defaults are better created in `born`; every instance copies
  the class's default tree.

The full `x` template and tree rules, including value escaping and empty
containers, are in [the x tree documentation](../x/README.md). For tree classes
that support object-level mixins, declare the field with the trailing space
form: `{OBJMIX} => `.

## Registration is mandatory

Every class has three registration obligations before `xo_init`:

```text
flat class      XO_CLASS_FLAT_OBJ_VARS[<Class>Obj]=1
tree class      XO_CLASS_TREE_TMPL_VARS[<Class>StaticTemplate]=1
every class     XO_CLASS_METHODS[<Class>]='own public methods'
```

For example:

```bash
XO_CLASS_FLAT_OBJ_VARS[UnitObj]=1
XO_CLASS_TREE_TMPL_VARS[NodeStaticTemplate]=1

XO_CLASS_METHODS[Unit]='born hit retire'
XO_CLASS_METHODS[Node]='born'
```

This registration prints nothing. Note that the lists contain only the classes'
own methods; `Unit`'s inherited `print` and `Node`'s inherited methods are not
listed.

Rules for the method list:

- List only methods defined by this class, written without the `<Class>_`
  prefix.
- Do **not** list inherited methods. `xo_init` appends them.
- Do **not** list methods supplied by class-level mixins. `xo_init` injects
  them.
- List every public function of the class, including overrides of `Base`
  methods such as `born`, `retire`, `print`, `save_state`, and `load_state`.
- Use an empty string (`''`) for a class with no own public methods.
- Register every mixin too, even a mixin with no public methods:

```bash
XO_MIXIN_METHODS[M_Ring]='ring tick'
XO_MIXIN_METHODS[M_OnlyHook]=''
```

This registration prints nothing. `M_OnlyHook` is a hook-only mixin; it has no
public methods but still needs its empty registry entry.

A method is a public function named `<Class>_<method>` or
`<Mixin>_<method>`. A function with two underscores after the name is private:
`Unit__helper` or `M_Ring__setup`. Private functions are not listed in the
registry, not inherited, and not injected into classes or objects. Mixin
lifecycle hooks use this double-underscore form.

`Base` and `BaseX` are built in and already registered. Do not redeclare them.
`Base` is the flat root and provides `print`, `print_meta`, `born`, `retire`,
`save_state`, and `load_state`. `BaseX` is the tree root and uses `x_dump` for `print`.

## Class metadata

Metadata keys keep their wrapped form in both flat and tree classes. `$X` is the
internal separator variable; do not replace it with a plain underscore or a
space.

| Key | Value | Notes |
|---|---|---|
| `{CLS}$X` | class name | Must match the class object name. |
| `{SUP}$X` | parent class name | Non-empty for every class except `Base`. |
| `{MIX}$X` | space-separated class-level mixins | Inherited; earlier entries win. |
| `{OBJMIX}$X` | runtime object-mixin list | Must exist, empty at first, for object mixins. |
| `{FLT}$X` | `1` flat, `0` tree | Inherited; `Base` is `1`, `BaseX` is `0`. |

`{CLS}`, `{SUP}`, `{MIX}`, `{OBJMIX}`, and `{FLT}` are the only metadata keys.
Do not add others. They are not ordinary user fields, and user code should not
rewrite `{CLS}`, `{SUP}`, or `{FLT}` at runtime.

A class has a single parent. Child fields with the same name override parent
fields. For tree classes, nested containers from the parent are merged with the
child's containers; replacing a container with a scalar, or a scalar with a
non-empty container, is rejected at initialization. Flat classes have no
`x`-tree nested fields; they may simulate one level of shallow grouping with
dynamic keys.

Fixed fields belong to the class definition. Declare every fixed field that a
method reads or writes; an undeclared fixed field is a contract bug. Flat
classes may also use dynamic namespaced keys for shallow grouping, as described
below; the framework does not validate those keys either. Prefer lower snake
case for fixed public fields, a leading `_Class_` for class-private fields, and
`_M_Mixin_` for a mixin's private fields; these are naming conventions, not
rules. User field names, fixed or dynamic, are not case-restricted; lowercase is
only a readability convention. If a business key must be uppercase or mixed
case, the framework does not interfere. The metadata keys are the only exact,
case-sensitive reserved names. Dynamic keys are raw associative-array keys and
may be uppercase or mixed case. Mixins never add fields, so the consuming class
must declare the state its abilities need.

<a id="flat-dynamic-attributes"></a>

### Flat dynamic attributes

> **Warning:** A class with dynamic keys is more dangerous than a normal
> fixed-field class. The framework can only see ordinary associative-array
> entries and cannot validate key formats, value types, lifetimes, or index
> lists. It will not notice stale keys, missing index entries, or collisions
> with fixed fields. Correctness is the caller's responsibility; use this
> pattern only when its shallow grouping is worth the risk.

A flat class can simulate one level of shallow nesting with dynamic
associative-array keys. The framework does not reserve a separator and does not
parse these keys. Choose a separator such as `|` and use it consistently in the
group. For example, a flat `Slot` instance can keep a fixed `slots` index and
generate keys such as:

```bash
local -n self=$1

self['001|sn']=030WBE100001
self['001|pn']=03030WBE
self['002|sn']=030WBE100002
self['002|pn']=03030WBE

# Keep the index in sync yourself.
self[slots]='001 002'
```

The `slots` list is a normal fixed class field; the namespaced keys are dynamic
instance data. The framework will not validate them, enumerate them, or keep the
index synchronized. Dynamic keys may use uppercase or mixed case; what is a
business identifier is not restricted by the framework.

Metadata keys are wrapped with `$X` and matched exactly. A user dynamic key may
contain `$X` and use it as a custom delimiter (for example `slot${X}field`), or
use any other separator, provided the complete key is not exactly one of the
five metadata keys. `$X` is not a forbidden character in flat user keys.

Using `$X` as the delimiter for flat dynamic keys is recommended for
consistency with x-tree paths, for example `slot${X}field`. It is not required:
flat classes do not parse these keys, so choose `$X`, `|`, or another delimiter
according to the business data and readability.

This pattern is for flat classes and shallow grouping only. It is not an `x`
tree: do not pass these keys to `x_insert`, `xo_set`, `xo_qset`, or `xo_get`,
even if their text resembles `{field}$X`. Use a tree class or object
composition for genuine nested structures.

Dynamic keys are not class-definition fields. Do not rely on `xo_obj_fire` or
`XO_RESET_FIELDS` to clear them automatically: with a reset field list, only the
listed fields are reset. Remove or reinitialize dynamic keys in `retire` /
`born`, or before reusing the object.

## Public methods and lifecycle hooks

Methods receive the handle first. The convention for values is to return them
in `REPLY`; a method can also write to standard output. The dispatcher returns
the method's exit status.

- `born` runs after the class fields are copied and the object is in the pool.
  It receives extra arguments passed to `xo_obj_born`. A failing `born` makes
  `xo_obj_born` remove the object and fail the birth.
- `retire` runs when the object leaves the world, for both bury and fire. It
  should retire or release anything the object owns. A failing `retire` makes
  `xo_obj_bury` / `xo_obj_fire` stop and leave the object in the pool.
- `save_state` and `load_state` are ordinary hooks used by the optional
  `xoe.sh` snapshots. `Base` supplies no-op implementations. They are not run
  by born, bury, hire, or fire.
- `print` is inherited from `Base` or `BaseX`. Call it through a method call:
  `xo_call "$obj" print [indent] [mask]`. `Base` prints flat arrays; `BaseX`
  delegates to `x_dump` for tree objects. Both put class metadata first, then
  print user fields. `print_meta` is also inherited and prints only the class
  metadata with the same `[indent]` argument.

The defaults in `Base` mean a class does not have to define `born`, `retire`,
`save_state`, or `load_state` unless it needs different behavior. If it does
define one, list it in `XO_CLASS_METHODS`.

## Validation with `xo_init`

Use the strict form while developing:

```bash
xo_init 1
```

That call prints nothing on success. The debug page has a complete failing
transcript. With no argument, `xo_init` uses the fast build path. Both forms perform the
structural checks that are needed to build the class tree: inheritance cycles,
dangling parents, malformed shapes, tree field conflicts, and mixin shape
mismatches. The strict form additionally checks the registration tables against
the actual variables and public functions.

The strict check verifies:

- every `*Obj` / `*StaticTemplate` class declaration is registered in the
  matching class table, and no registered entry is missing;
- every class registration has the exact set of own public functions named
  `<Class>_<method>`;
- every mixin registration has the exact set of own public functions named
  `<Mixin>_<method>`;
- no class or mixin method list contains the same method name twice;
- the two class tables and the method tables have the same keys as the scanned
  declarations.

The comparison is set-based, not order-based. It does not validate the
`{REQUIRES}` field names after the `FLT` token; those names are documentation.
The `FLT` compatibility check is enforced separately.

Typical strict failures:

```text
[ERR] XO_CLASS_METHODS key:Broken value:born retire, xo_class_methods key:Broken value:born retire unregistered
[ERR] XO_CLASS_METHODS[Dup] duplicate method: ping
[ERR] XO_CLASS_FLAT_OBJ_VARS keys:BaseObj xo_class_flat_obj_vars keys:BaseObj UnregObj
[ERR] Cls:FlatBad is flat: define FlatBadObj, StaticTemplate is tree-class only
[ERR] Cls:TreeBad is a tree class: use TreeBadStaticTemplate, not TreeBadObj
```

The first line is followed by a `Call stack:` diagnostic on standard error. The
first two errors are only checked by the strict form; the shape errors are
checked by both forms. A failed `xo_init` reports failure. Do not continue using
the class system after an initialization failure.

Reserved naming rules follow from the validation scan:

- User variables should not end in `Obj` or `StaticTemplate` unless they are
  class data. Otherwise strict validation sees them as class declarations.
- User functions should not start with `<Class>_` unless they are public
  methods of that class. A helper needed by a class uses a `Class__helper` name
  (private) or a separate `common_*` function.
- Class names use CamelCase; mixin names use `M_` plus CamelCase. `M_` is the
  reserved mixin namespace.

Once `xo_init` succeeds, the effective method lists have been built and the
dispatch functions exist. Do not edit the registry tables after that. To change
classes, start a new shell and initialize again.

## Optional snapshots

`xoe.sh` is a separate, optional file. It saves object-array state, the object
pool, the resource market, object-mixin routing, and any data-layer handles, and
then restores them. It calls the `save_state` / `load_state` methods on each
object. Class definitions and functions are not stored in snapshots; source the
class files and run `xo_init` before loading. See
[Data, binary, snapshots, and grammar](../modules.md) for the complete snapshot
contract.

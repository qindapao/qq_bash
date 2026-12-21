# Class definitions

There are two class shapes. Pick one when you define the class; you cannot switch
a class between flat and tree at runtime.

## Flat classes

A flat class is a plain associative array named `<Cls>Obj`:

```bash
declare -gA EnemyObj=(
    [{CLS}$X]=Enemy
    [{SUP}$X]=Entity
    [{MIX}$X]=''
    [x]=0
    [y]=0
    [hp]=1
)
```

Fields are plain keys. Metadata keys stay wrapped with `$X`:

```text
{CLS}$X     class name
{SUP}$X     parent class
{MIX}$X     class-level mixin list
{OBJMIX}$X  object-level mixin list (declare it to allow object mixins)
{FLT}$X     flat/tree marker
```

Flat classes have no `x` tree nodes. Their objects are ordinary associative
arrays.

## Tree classes

A tree class is declared with a template named `<Cls>StaticTemplate` and built
into an `x` tree at `xo_init`:

```bash
readonly DivisionStaticTemplate='
    DivisionObj ->
        {CLS} => Division
        {SUP} => BaseX
        {MIX} =>
        {FLT} => 0
        {name} => unnamed
        {teams} =>
'
```

Tree-class instances use wrapped field keys such as `{name}$X`. The `{FLT} => 0`
marker distinguishes the tree shape. Tree classes are for nested data; flat
classes are the normal choice for small fixed records.

## Register every class

Every class must register itself:

```bash
XO_CLASS_FLAT_OBJ_VARS[EnemyObj]=1
XO_CLASS_TREE_TMPL_VARS[DivisionStaticTemplate]=1
XO_CLASS_METHODS[Enemy]='born move'
XO_CLASS_METHODS[Division]='born'
```

The registry is the list used by class validation. A method that exists as a
function but is missing from `XO_CLASS_METHODS` is an error when validation is
enabled (`xo_init 1` or the debug path). Normal `xo_init` does not run that
reverse check. A class list should contain only methods defined by that class;
inherited and mixin-injected methods are added by `xo_init`.

## Validation

`xo_init` accepts an optional debug flag. The test suite also runs registration
validation with `xo_init 1` or the debug CLI path. Duplicate names, an unregistered
method, a flat class declared as a template, or a tree class declared as an
array are rejected. A class that uses object-level mixins must declare the
`{OBJMIX}` field; otherwise adding an object mixin is rejected.

## Mixins are not classes

A mixin is method-only. Its declaration stays as a template (`M_XxxStaticTemplate`)
and is never built into an object. The consuming class lists it in `{MIX}` and
declares its private fields if needed. See [Inheritance and mixins](mixins.md).

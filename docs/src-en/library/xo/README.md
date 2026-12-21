# The `xo` object system

`xo` gives Bash a small object model without a separate runtime. Think of a
class as a named template, an object as a Bash associative array, and a method as
a normal function that receives the object name as its first argument. Classes
are associative arrays or `x` templates.

"Dispatch" means calling a method by a name stored in a variable. You can call
methods directly most of the time; dispatch helpers are optional.

Load it with:

```bash
. ./src/bashlib/xo.sh
```

The design rules are:

```text
Objects are data.
Methods are functions.
Birth and cleanup are explicit.
Dispatch is optional.
```

There is no compiler and no generated object heap. `declare -p` and `set -x`
show what is really in memory. "Born" initializes an object; "bury" cleans it
up; "hire" and "fire" reuse an object slot.

## What `xo` provides

```text
flat and tree classes
single inheritance
mixins that add methods, not fields
class and object-level mixins
object pools
named objects
born / bury: create and clean up
hire / fire: reuse storage
method dispatch helpers
class and method registration checks
```

## A minimal flat class

```bash
declare -gA CounterObj=(
    [{CLS}$X]=Counter
    [{SUP}$X]=Base
    [{MIX}$X]=''
    [value]=0
)

Counter_born () {
    local -n self=$1
    self[value]=0
}

Counter_inc () {
    local -n self=$1
    self[value]=$(( ${self[value]} + 1 ))
}

XO_CLASS_FLAT_OBJ_VARS[CounterObj]=1
XO_CLASS_METHODS[Counter]='born inc'

xo_init
xo_obj_born Counter
xo_call "$REPLY" inc
```

## Documentation pages

- [Class definitions](classes.md)
- [Objects and lifecycle](objects.md)
- [Methods and dispatch](methods.md)
- [Inheritance and mixins](mixins.md)
- [Debugging and validation](debug.md)

The complete design notes, including the tree-class template format and the
mixin `{REQUIRES}` rule, are in
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-xo-object-system).

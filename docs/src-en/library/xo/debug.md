# Debugging and validation

`xo` keeps classes and objects in ordinary Bash variables. The diagnostic
functions print useful views of that data without requiring a debugger. System
behavior is still defined by the registration and lifecycle contracts; use these
tools to see what the runtime actually built.

## Strict initialization

Call `xo_init 1` while developing. It compares the registration tables with the
actual class variables and public functions:

```text
class variable suffixes        *Obj, *StaticTemplate
class method functions        <Class>_<method>, excluding <Class>__<private>
mixin method functions        <Mixin>_<method>, excluding <Mixin>__<private>
```

The check is exact and order-insensitive. It catches a missing registration, an
extra class or mixin, a method function that is not listed, a listed method with
no function, duplicate names, and a mismatch between a flat class and a tree
template. The fast form, `xo_init` with no argument, still checks inheritance
cycles, missing parents, mixed shapes, template conflicts, and `FLT` mismatches;
it skips the reverse scan of all functions and variables.

The check runs only once: after a successful initialization, another `xo_init 1`
is a no-op. Here is a complete failing run:

```bash
. ./src/bashlib/xo.sh >/dev/null

declare -gA BrokenObj=(
    ["{CLS}$X"]=Broken
    ["{SUP}$X"]=Base
)

Broken_born () { :; }
Broken_retire () { :; }
Broken_unregistered () { :; }

XO_CLASS_FLAT_OBJ_VARS[BrokenObj]=1
XO_CLASS_METHODS[Broken]='born retire'

xo_init 1 2>&1
printf 'status=%s\n' "$?"
```

```text
[ERR] XO_CLASS_METHODS key:Broken value:born retire, xo_class_methods key:Broken value:born retire unregistered
Call stack:
  1: _xo_assoc_equal() at ./src/bashlib/xo.sh:1244
  2: _xo_check_statement_match() at ./src/bashlib/xo.sh:1264
  3: xo_init() at ./src/bashlib/xo.sh:1278
status=1
```

The error identifies the two sides of the comparison: the registered methods
for `Broken` are `born retire`, while the scan found `born retire unregistered`.
A failed initialization reports failure and prints diagnostics; do not continue
using that shell's class system.

Strict initialization does not validate `{REQUIRES}` dependency field names
after the `FLT` token. Those names are documentation. It also does not check
whether mixin hook return values are meaningful.

## Class views

The classes below are used for the remaining examples. The setup block prints
nothing; it defines one flat class, one tree class, and one class-level mixin,
then initializes them.

```bash
. ./src/bashlib/xo.sh >/dev/null

readonly M_TalkStaticTemplate='
    M_TalkObj ->
        {CLS} => M_Talk
        {SUP} => Base
        {FLT} => 1
        {REQUIRES} => FLT=1
'

M_Talk_tick () { REPLY=tick; }

readonly NodeStaticTemplate='
    NodeObj ->
        {CLS} => Node
        {SUP} => BaseX
        {FLT} => 0
        {name} => unnamed
        {hp} => 0
        {stats}
            {wins} => 0
'

Node_born () {
    local -n s=$1
    s["{name}$X"]=${2:-unnamed}
}

declare -gA AnimalObj=(
    ["{CLS}$X"]=Animal
    ["{SUP}$X"]=Base
    ["{MIX}$X"]='M_Talk'
    ["{OBJMIX}$X"]=''
    [name]=cat
    [hp]=10
)

Animal_born () {
    local -n s=$1
    s[name]=${2:-cat}
    s[hp]=10
}
Animal_speak () { REPLY=meow; }

XO_CLASS_FLAT_OBJ_VARS[AnimalObj]=1
XO_CLASS_TREE_TMPL_VARS[NodeStaticTemplate]=1
XO_CLASS_METHODS[Animal]='born speak'
XO_CLASS_METHODS[Node]='born'
XO_MIXIN_METHODS[M_Talk]='tick'

xo_init 1
```

### `xo_class_methods_print`

`xo_class_methods_print CLASS` prints one line per effective method and names
the source. Run it after the setup:

```bash
xo_class_methods_print Animal
```

```text
born                     (own)
speak                    (own)
tick                     (from mixin M_Talk)
print                    (inherited from Base)
retire                   (inherited from Base)
save_state               (inherited from Base)
load_state               (inherited from Base)
```

The label is `own` for the class's own function, `from mixin M_...` for a
class-level mixin injection, and `inherited from <Class>` for the final
implementation reached through the parent chain.

### `xo_dump_inher_chain`

`xo_dump_inher_chain` prints the canonical inheritance tree. It is useful when
the debug view is too large. This transcript is the raw dump:

```bash
xo_dump_inher_chain
```

```text
XO_CLASS_INHER_TREE(1) ->
    {Base}
        {Animal} => null\u001c
        {BaseX}
            {Node} => null\u001c
    max_index => 6
```

The `\u001c` marker is the escaped `$X` separator that ends the x tree's
`X_VALUE_NULL` leaf. The tree itself is ordinary `x` data.

### `xo_debug_classes`

`xo_debug_classes [INDENT]` builds a temporary tree with metadata, effective
attributes, effective methods, and class-level mixins, then prints it. The
following is the first 22 lines, which cover the `Animal` section:

```bash
xo_debug_classes 2 | head -n 22
```

```text
_xd_tree(1) ->
  {Base}
    {Animal}
      {@META}
        {SUP} => Base
        {FLT} => 1
        {CLS} => Animal
        {OBJMIX} =>
        {MIX} => M_Talk
      {@ATTRIBUTES}
        {hp} => 10
        {name} => cat
      {@FUNCTIONS}
        {born} => own
        {speak} => own
        {tick} => M_Talk
        {print} => Base
        {retire} => Base
        {save_state} => Base
        {load_state} => Base
      {@MIXINS}
        {M_Talk} => 1
```

The complete dump continues with `BaseX`, `Node`, the root metadata, and a
`{__MIXINS}` inventory of registered mixins and their public methods. The debug
tree is disposable; it does not change `XO_CLASS_INHER_TREE`, the class objects,
or the method tables. It is too expensive for a game loop.

Interpretation:

- `{@META}` copies the class's metadata keys, including the class-level `{MIX}`
  and `{OBJMIX}` values.
- `{@ATTRIBUTES}` lists effective user fields. Inherited fields appear here too;
  the dump does not record which ancestor defined them.
- `{@FUNCTIONS}` maps each effective method to `own`, an ancestor class, or a
  mixin. The method origin is the final implementation, not the immediate
  parent.
- `{@MIXINS}` lists the class-level `{MIX}` entries.
- Object-level mixins are not part of a class debug tree. They belong to one
  object; inspect them with `xo_obj_mixin_list`.
- `{@...}` keys are reserved for debug sections, so user fields named `META`,
  `ATTRIBUTES`, `FUNCTIONS`, or `MIXINS` do not collide with them.

## Object views

The object state is separate from the class view. This block creates an
`Animal`, shows its empty object-mixin list and live pool entry, creates a `Node`
and dumps its tree, then fires the `Animal` to show the variable/pool distinction
and the market count.

```bash
(
    xo_obj_born_named OBJ_animal Animal
    xo_obj_mixin_list OBJ_animal
    printf 'object_mixins=[%s]\n' "$REPLY"
    printf 'live=%s class=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_animal]+_} ]] && echo yes || echo no)" \
        "${XO_OBJ_POOL[OBJ_animal]}"

    xo_obj_born_named OBJ_node Node Oak
    printf '%s\n' '--- x_dump OBJ_node ---'
    x_dump OBJ_node '' 2 10

    xo_fire_stats Animal
    xo_obj_fire OBJ_animal
    printf 'after fire: pool=%s var=%s\n' \
        "$([[ -n ${XO_OBJ_POOL[OBJ_animal]+_} ]] && echo live || echo gone)" \
        "$(declare -p OBJ_animal >/dev/null 2>&1 && echo present || echo gone)"
    xo_fire_stats Animal
)
```

```text
object_mixins=[]
live=yes class=Animal
--- x_dump OBJ_node ---
OBJ_node(1) ->
  {CLS} => Node
  {FLT} => 0
  {MIX} =>
  {SUP} => BaseX
  {hp} => 0
  {name} => Oak
  {stats}
    {wins} => 0
  max_index => 10
Animal           0 / 512
after fire: pool=gone var=present
Animal           1 / 512
```

`xo_obj_mixin_list` reports only object-level mixins; the class-level `M_Talk`
is in the class view, not here. `x_dump` prints the tree's wrapped fields because
`Node` is a tree class. After firing, `OBJ_animal` still exists as a variable,
but the pool no longer considers it live and the market count is one. Use
`xo_obj_hire` to bring the body back, or `xo_fire_clear` to drop it.

Other useful checks:

- `declare -p "$obj"` prints the object's associative array and its internal
  tree metadata. For a flat object this is a plain array; for a tree object it
  includes `x` bookkeeping such as `max_index`.
- `XO_OBJ_POOL[$obj]` gives the live class and confirms object liveness.
- `xo_fire_stats Class` shows the market count and limit.
- `xo_obj_mixin_list "$obj"` shows the runtime abilities on that object.
- `xo_class_methods_print Class` and `xo_debug_classes` show the class side.

## Common failures

Check these in order when a field or method behaves unexpectedly:

1. Is the field declared in the class definition? Flat classes use plain keys;
   tree classes use `{field}$X` keys.
2. Is the class registered in the correct table, and is each own public method
   listed in `XO_CLASS_METHODS`?
3. Did `xo_init` run after all declarations? A second `xo_init` does not pick up
   classes added later.
4. Does a tree class have an effective `{OBJMIX}` field before an object-mixin
   add? A flat class uses `["{OBJMIX}$X"]=''`; a tree class needs the template
   line with its trailing space.
5. Is the handle still live in `XO_OBJ_POOL`? A fired handle retains its
   variable but is not a live object.
6. Does `xo_init 1` report a registration or shape error? Fix the declaration
   rather than adding a workaround at the call site.

The object-system regression tests are in `test/bashlib/test_xo_*.sh`; the
registration contract is covered by `test_xo_register_contract.sh` and the class
debug tree by `test_xo_debug_classes.sh`. Run them after changing class or mixin
registrations.

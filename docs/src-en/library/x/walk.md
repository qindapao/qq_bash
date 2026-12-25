# Walking, dumping, and rebuilding

The examples below use this setup (the same fixture tree as the README) and
map kind constants to readable names. It produces no output.

```bash
declare -gA t=()
fixture () {
    t=()
    x_init t "$X_TYPE_OBJ"
    x_inserts t "" \
        "{name}$X" "Lattice" \
        "{items}$X" "$X_VALUE_NULL_ARR" \
        "{items}$X[0]$X" "one" \
        "{items}$X[1]$X" "two" \
        "{meta}$X" "$X_VALUE_NULL_OBJ" \
        "{meta}$X{owner}$X" "Ada"
}
kind_name () {
    case "$1" in
        "$X_NODE_KIND_OBJ")       printf 'object' ;;
        "$X_NODE_KIND_ARR")       printf 'array' ;;
        "$X_NODE_KIND_OBJ_EMPTY") printf 'empty-object' ;;
        "$X_NODE_KIND_ARR_EMPTY") printf 'empty-array' ;;
        "$X_NODE_KIND_LEAF")      printf 'leaf' ;;
        "$X_NODE_KIND_LEAF_NULL") printf 'null-leaf' ;;
        *)                        printf 'unknown' ;;
    esac
}
```

Output: (none; setup only).

## Callback walk

```text
x_walk TREE [PREFIX] [CALLBACK]
```

- **Args:** tree name; optional starting path (empty means root); optional
  callback function name (default `x_cb_print`).
- **Reads:** every descendant of the starting node, not the starting node
  itself.
- **Writes:** through the callback; no output variable.
- **Returns:** `X_RET_ENUM_OK` when the walk finishes; the callback's
  non-`X_RET_ENUM_OK` return constant when the callback stops the walk; path
  errors (`X_RET_ENUM_KEY_IS_NOTFOUND`, `X_RET_ENUM_KEY_IS_INVALID`,
  `X_RET_ENUM_KEY_OUT_OF_INDEX`, `X_RET_ENUM_KEY_IS_NULL`) for a bad prefix.
- **Side effects:** callback invocations. Keep callback state in global
  variables or return a stop code; the callback sees one node at a time.

The callback is called with eight positional arguments:

| Argument | Meaning |
|---|---|
| `$1` | node kind (`X_NODE_KIND_*`) |
| `$2` | index token: `{key}` for an object child, `[i]` for an array child |
| `$3` | logical index full path, e.g. `{items}$X[0]$X` |
| `$4` | leaf value; empty-container marker for an empty container; empty string for a non-empty container |
| `$5` | physical token: `{key}` or `<id>` |
| `$6` | physical full path, e.g. `{items}$X<4>$X` |
| `$7` | node ID |
| `$8` | parent node ID |

The contract is:

1. The starting node itself is not called; only its descendants.
2. A parent's callback always runs before the callback of any of its
   descendants.
3. Each node is called exactly once.
4. If the callback returns a constant other than `X_RET_ENUM_OK`, the walk stops
   and `x_walk` returns that value.

The order of siblings and of sibling subtrees is deliberately not part of the
contract. Do not depend on it for ordered work; use `x_iter` on one layer when
you need the child order. The current implementation reports all direct
children before descending and uses a stack for subtrees.

```bash
fixture
show () {
    printf 'kind=%s index=%s phy=%s value=%s id=%s parent=%s\n' \
        "$(kind_name "$1")" "${3//$X/|}" "${6//$X/|}" "$4" "$7" "$8"
}
x_walk t "" show
```

With the tree from [the README example](README.md#a-tree-in-one-example):

Output:

```text
kind=leaf index={name}| phy={name}| value=Lattice id=2 parent=1
kind=array index={items}| phy={items}| value= id=3 parent=1
kind=object index={meta}| phy={meta}| value= id=6 parent=1
kind=leaf index={meta}|{owner}| phy={meta}|{owner}| value=Ada id=7 parent=6
kind=leaf index={items}|[0]| phy={items}|<4>| value=one id=4 parent=3
kind=leaf index={items}|[1]| phy={items}|<5>| value=two id=5 parent=3
```

The child of an array is reported with a logical `[0]` in `$2`/`$3` and a
physical `<4>` in `$5`/`$6`. The direct siblings are reported before their
descendants; do not infer that this order will stay the same in future releases.

`x_cb_print` is the default callback. It prints one line containing all eight
arguments and returns `X_RET_ENUM_OK`. The empty tree below has no descendants,
so it demonstrates the call without printing a raw kind value:

```bash
declare -A d=()
x_init d "$X_TYPE_OBJ"
x_walk d "" x_cb_print
printf 'walk finished\n'
```

Output:

```text
walk finished
```

Early stop uses the callback's return constant:

```bash
fixture
n=0
stop () {
    n=$((n+1))
    printf 'visit %s node=%s\n' "$n" "$7"
    ((n == 2)) && return "$X_RET_ENUM_KEY_IS_INVALID"
    return 0
}
if x_walk t "" stop; then
    printf 'walk finished\n'
else
    printf 'walk stopped early\n'
fi
printf 'visits=%s\n' "$n"
```

Output:

```text
visit 1 node=2
visit 2 node=3
walk stopped early
visits=2
```

### Dictionary-only walk

```text
x_walk_dict_tree TREE [PREFIX] [CALLBACK]
```

`x_walk_dict_tree` is the faster walker for a pure object-keyed tree. It skips
node-type and index-path resolution and invokes the same eight-argument callback
with object keys as both the index and physical token/path. It assumes there are
no array nodes. If an object contains an array child, it stops with
`X_RET_ENUM_KEY_IS_INVALID` (and reports invalid node data to stderr); an array
node is not descended. It returns `X_RET_ENUM_OK` when it finishes, the
callback's non-`X_RET_ENUM_OK` constant if stopped, path errors for a bad prefix,
or `X_RET_ENUM_KEY_IS_INVALID` for an array/unknown node. Use `x_walk` for trees
that may contain arrays or for arbitrary subtrees.

```bash
declare -A d=()
x_init d "$X_TYPE_OBJ"
x_inserts d "" "{a}$X" "1" "{b}$X" "$X_VALUE_NULL_OBJ" "{b}$X{c}$X" "2"
show () {
    printf 'kind=%s index=%s phy=%s value=%s id=%s parent=%s\n' \
        "$(kind_name "$1")" "${3//$X/|}" "${6//$X/|}" "$4" "$7" "$8"
}
x_walk_dict_tree d "" show
```

Output:

```text
kind=leaf index={a}| phy={a}| value=1 id=2 parent=1
kind=object index={b}| phy={b}| value= id=3 parent=1
kind=leaf index={b}|{c}| phy={b}|{c}| value=2 id=4 parent=3
```

## Iteration

```text
x_iter OUT_ARRAY TREE [PREFIX] [BITMAP] [NODE_ID]
```

- **Args:** indexed output array name; tree name; optional starting
  prefix (empty = root); optional bitmap; optional known node ID.
- **Reads:** only the direct children of the selected node (not descendants).
- **Writes:** `OUT_ARRAY`, cleared first, then the enabled fields appended for
  each child. Nothing is printed.
- **Returns:** `X_RET_ENUM_OK`; propagates path errors
  (`X_RET_ENUM_KEY_IS_NOTFOUND`, `X_RET_ENUM_KEY_IS_INVALID`,
  `X_RET_ENUM_KEY_OUT_OF_INDEX`, `X_RET_ENUM_KEY_IS_NULL`).
- **Side effects:** `OUT_ARRAY` is replaced. If `NODE_ID` is supplied, `PREFIX`
  is not resolved and must correspond to that ID; this is a trusted fast path.

Fields are appended in this fixed order, and each enabled field is one array
element. The record length therefore depends on the bitmap:

| Bit | Value | Field |
|---|---|---|
| 0 | 1 | node kind (`X_NODE_KIND_*`) |
| 1 | 2 | index token: integer for arrays, `{key}` for objects |
| 2 | 4 | value: raw leaf, empty-container marker, or empty string for a non-empty container |
| 3 | 8 | physical token: `{key}` or `<id>` |
| 4 | 16 | node ID |

The default bitmap is `2#01001` (25): node kind and physical token. Bitmap `31`
selects all five fields. Because each field is a separate array element, spaces
and newlines in values are not re-split.

```bash
fixture
declare -a row=()
x_iter row t "{meta}$X" 31
for ((i = 0; i < ${#row[@]}; i += 5)); do
    printf '%s | %s | %s | %s | %s\n' \
        "$(kind_name "${row[i]}")" "${row[i+1]}" "${row[i+2]}" \
        "${row[i+3]}" "${row[i+4]}"
done
```

Output:

```text
leaf | {owner} | Ada | {owner} | 7
```

For an array parent, field 2 is `0`, `1`, and so on; field 3 is the physical
`<id>` token. `x_iter` only addresses the selected layer. Use `x_walk` to walk
descendants, or call `x_iter` recursively with a physical prefix or node ID.

## Dump and rebuild

```text
x_dump TREE [PREFIX] [INDENT_WIDTH] [MASK] [FIRST_KEYS_ARRAY_NAME]
```

- **Args:** tree name; optional path; indentation width (default `4`); optional
  print mask (default `0b111`, decimal 7); optional name of an indexed array of
  object tokens to print first at the selected start node. The first-key list
  applies only to an object start node, is ignored for array nodes, skips
  absent tokens, and is not propagated to descendants.
- **Reads:** the selected node and all descendants.
- **Writes:** a readable dump to stdout. It does not set `REPLY`.
- **Returns:** `X_RET_ENUM_OK`; path errors
  (`X_RET_ENUM_KEY_IS_NOTFOUND`, `X_RET_ENUM_KEY_IS_INVALID`,
  `X_RET_ENUM_KEY_OUT_OF_INDEX`, `X_RET_ENUM_KEY_IS_NULL`) for a bad prefix.
- **Side effects:** none. The walk is recursive; it is a debugging/interchange
  tool, not the right tool for very large trees in a tight loop.

Mask bits:

| Bit | Value | Effect |
|---|---|---|
| 0 | 1 | print node IDs in parentheses |
| 1 | 2 | print leaf values and empty-container markers |
| 2 | 4 | print array indexes; when off, array children are labeled `o` |
| 3 | 8 | sort object keys; array order is never sorted |

The default prints IDs, values, and array indexes, and preserves object
insertion order. The header is `NAME(root_id) -> PHYSICAL_PREFIX` (empty for the
root). Object children print `{key}(id) => value`; array children print
`index(id) = value`. Non-empty containers have no `=>`/`=` value, and the final
line is `next => N`. Control characters in values, including the separator,
are escaped (for example `\u001c`). Multiline keys/values use `|` continuation
lines; the dump is designed to round-trip. The optional prefix appears after
`->`.

```bash
fixture
x_dump t '' 4 15
```

Output:

```text
t(1) ->
    {items}(3)
        0(4) = one
        1(5) = two
    {meta}(6)
        {owner}(7) => Ada
    {name}(2) => Lattice
    next => 8
```

Mask 15 adds object-key sorting; compare the `{items}`, `{meta}`, `{name}` order
with the default dump in the README.

```text
x_rebuild_from_dump OUT_ASSOC DUMP_STRING
```

- **Args:** output associative array name; dump text.
- **Reads:** the dump text generated by `x_dump` or a compatible dump.
- **Writes:** `OUT_ASSOC`, cleared first, then filled with the rebuilt tree.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_TREE_IS_INVALID` for an
  empty/invalid dump; other insert constants may propagate.
- **Side effects:** `next` and physical IDs are regenerated; the dump's
  `next` line is ignored. Escaped keys, multiline keys/values, empty
  containers, and arrays are supported.

```bash
fixture
x_delete t "{name}$X"
dump=$(x_dump t)
declare -A r=()
printf '%s\n' '--- source ---'
x_dump t
x_rebuild_from_dump r "$dump"
printf '%s\n' '--- rebuilt ---'
x_dump r
```

Output:

```text
--- source ---
t(1) ->
    {items}(3)
        0(4) = one
        1(5) = two
    {meta}(6)
        {owner}(7) => Ada
    next => 8
--- rebuilt ---
r(1) ->
    {items}(2)
        0(3) = one
        1(4) = two
    {meta}(5)
        {owner}(6) => Ada
    next => 7
```

Changed: the source still has sparse IDs; the rebuilt tree is compact.

Use JSON or the dump format for persistence; do not save a tree with
`declare -p` and source it later.

## Equality and IDs

```text
x_equals TREE_A TREE_B
```

`x_equals` walks both trees and compares the root kind, every logical index
path, each node's kind, and each leaf value. Array order is significant; object
key order is not. It
ignores physical IDs and `next`, so it does not require an ID rebuild:

```bash
fixture
if x_equals t t; then
    printf 'trees are equal\n'
else
    printf 'trees differ\n'
fi
```

Output:

```text
trees are equal
```

It returns `X_RET_ENUM_OK` for logical equality and
`X_RET_ENUM_TREE_IS_NOT_SAME` otherwise; the latter also prints a diagnostic on
stderr.

```text
x_id_rebuild OLD_TREE NEW_TREE
```

`x_id_rebuild` writes a compacted copy of `OLD_TREE` into the already-declared
associative array `NEW_TREE`. IDs are reassigned in `x_walk` visit order after
`X_ROOT_ID`, and `NEW_TREE[next]` is set to the next free ID. The old tree
is unchanged. **It is not in-place:** use two different array names.
Passing the same name clears the input before it can be walked. New IDs are
internal identifiers; compare data with `x_equals`, not with IDs.

```bash
fixture
declare -A ids=()
printf '%s\n' '--- source ---'
x_dump t
x_id_rebuild t ids
printf '%s\n' '--- rebuilt ---'
x_dump ids
```

Output:

```text
--- source ---
t(1) ->
    {name}(2) => Lattice
    {items}(3)
        0(4) = one
        1(5) = two
    {meta}(6)
        {owner}(7) => Ada
    next => 8
--- rebuilt ---
ids(1) ->
    {name}(2) => Lattice
    {items}(3)
        0(6) = one
        1(7) = two
    {meta}(4)
        {owner}(5) => Ada
    next => 8
```

Changed: several IDs changed but the logical tree was preserved; the source tree
is unchanged. See
[Node IDs](nodes.md#node-ids) for how IDs are allocated.

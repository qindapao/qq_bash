# The `x` tree

`x` is a nested, JSON-like tree stored in an ordinary Bash associative array.
It has object nodes, array nodes, and leaf values: strings, numbers stored as
strings, `true`, `false`, and `null`. The tree has no hidden runtime or object
store; the associative array is the tree.

The core is in `x.sh`. Extension helpers (subtrees, flat layers, array
operations, equality, ID rebuilding) are in `xe.sh`, and JSON conversion is in
`xj.sh`.

## Loading

```bash
. ./src/bashlib/x.sh >/dev/null   # core: create, read, write, delete, dump
. ./src/bashlib/xe.sh             # optional: flat layers, graft, push/pop, rebuild
. ./src/bashlib/xj.sh             # optional: JSON through gobolt
```

Output: (none; the first load's capability table is suppressed with
`>/dev/null`).

Source `x.sh` once in a shell. It uses `X` (the control character `$'\034'`) as
its global path separator and refuses to load if the caller has already defined
`X`. Do not change `X` after creating trees.

`x.sh` is JSON-free; source `xj.sh` only when you need JSON. `xe.sh` and `xj.sh`
source `x.sh` themselves, but existing trees and constants are shared in the
current shell. Loading prints the `BASH_GRAMMAR` capability table from
`grammar.sh`. The examples below use `>/dev/null` to keep the transcript clean.

## A tree in one example

This builds an object with a nested array and object, reads a leaf, lists the
root's children, and deletes one nested array element.

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
x_inserts t "" \
    "{name}$X" "Lattice" \
    "{items}$X" "$X_VALUE_NULL_ARR" \
    "{items}$X[0]$X" "one" \
    "{items}$X[1]$X" "two" \
    "{meta}$X" "$X_VALUE_NULL_OBJ" \
    "{meta}$X{owner}$X" "Ada"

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

x_get_leaf t "{items}$X[1]$X"
printf 'leaf=%s\n' "$REPLY"

declare -a children=()
x_iter children t "" 31
for ((i = 0; i < ${#children[@]}; i += 5)); do
    printf '%s | %s | %s | %s | %s\n' \
        "$(kind_name "${children[i]}")" "${children[i+1]}" "${children[i+2]}" \
        "${children[i+3]}" "${children[i+4]}"
done

printf '%s\n' '--- before ---'
x_dump t
x_delete t "{items}$X[1]$X"
printf '%s\n' '--- after deleting {items}[1] ---'
x_dump t
```

Output:

```text
leaf=two
leaf | {name} | Lattice | {name} | 2
array | {items} |  | {items} | 3
object | {meta} |  | {meta} | 6
--- before ---
t(1) ->
    {name}(2) => Lattice
    {items}(3)
        0(4) = one
        1(5) = two
    {meta}(6)
        {owner}(7) => Ada
    max_index => 8
--- after deleting {items}[1] ---
t(1) ->
    {name}(2) => Lattice
    {items}(3)
        0(4) = one
    {meta}(6)
        {owner}(7) => Ada
    max_index => 8
```

The `x_iter` rows are, in order: node kind (mapped from its `X_NODE_KIND_*`
constant to a readable name), index token, value, physical token, and node ID.
`x_dump` prints the node ID in parentheses. The control separator
inside a dumped value is escaped as `\u001c`; the stored marker is still the
value of `$X_VALUE_TRUE`, `$X_VALUE_NULL`, and so on.

Deleting `{items}[1]` removes that node and its subtree. The remaining array
element keeps its physical ID, and the array node remains. The root's `max_index`
does not decrease; IDs are not reused. See [Deletion](delete.md).

## What a leaf can contain

A leaf is usually a raw string. Use the marker constants for JSON types:

| Bash value | Meaning |
|---|---|
| `"$X_VALUE_NULL"` | JSON `null` |
| `"$X_VALUE_TRUE"` / `"$X_VALUE_FALSE"` | JSON booleans |
| `"$X_VALUE_NULL_OBJ"` | empty object `{}` |
| `"$X_VALUE_NULL_ARR"` | empty array `[]` |
| `"42$X"` | JSON number `42` (a string ending in `$X` is typed) |
| `"42"` | JSON string `"42"` |

A plain string `"{}"` is not an empty object; an empty object is the marker
`"$X_VALUE_NULL_OBJ"` (`"{}"` followed by the separator). Likewise, use
`"$X"`-terminated markers for typed values; do not hand-build tokens containing
the control character. The marker constants are defined in `x.sh`.

## Node model

Paths alternate between object keys `{key}` and array indexes `[i]`; internal
physical tokens use `<id>`. A `$X`-terminated path is passed to the tree APIs.
`x_equals` compares logical data, while physical IDs remain internal. See
[Node model and paths](nodes.md) for the token and ID model.

## Documentation pages

- [Node model and paths](nodes.md)
- [Reading and writing](write.md)
- [Deletion](delete.md)
- [Walking, dumping, and rebuilding](walk.md)
- [JSON and flat conversion](json.md)
- [API reference](api.md)

The implementation notes and rules are in
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-x-tree).

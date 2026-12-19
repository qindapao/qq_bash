# The `x` tree

`x` is a nested, JSON-like tree stored in a Bash associative array. Think of it
as a dictionary whose values can also be dictionaries or arrays. It supports
objects, arrays, strings, numbers stored as strings, `true`, `false`, and `null`.
A leaf is a value node (a string, number, boolean, or null) at the end of a path.
It is used by the class debug view and by the JSON helpers.

Load it with:

```bash
. ./src/bashlib/x.sh
```

The tree is an ordinary associative array. Inspect it with `declare -p` or
`x_dump`; there is no separate runtime or hidden object store.

## A tree in one example

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
x_insert t "{name}$X" "Lattice"
x_insert t "{items}$X" "$X_VALUE_NULL_ARR"
x_insert t "{items}$X[0]$X" "one"
x_insert t "{items}$X[1]$X" "two"
x_get_leaf t "{items}$X[1]$X"
printf '%s\n' "$REPLY"
```

## Node model

Nodes have internal IDs, but you normally use path tokens:

```text
{key}     object key
[index]   array element
<id>      internal node token
```

The exact ID is an internal detail; use the path helpers when you can. Some
pages call these "physical IDs"; that means the same internal ID. A node stores
these internal fields:

```text
node.t    object or array type
node.s    child token list
node.c.<token>  object child lookup
node.k    full internal key for a leaf
```

The `.k` and `.c` fields make value and child lookup faster. They are part of
the current design; do not remove them without a full rewrite and benchmark.

## Documentation pages

- [Node model and paths](nodes.md)
- [Reading and writing](write.md)
- [Deletion](delete.md)
- [Walking, dumping, and rebuilding](walk.md)
- [JSON and flat conversion](json.md)

The implementation notes and rules are in
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-x-tree).

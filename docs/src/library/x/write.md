# Reading and writing

## Read a leaf

```bash
x_get_leaf t "{a}$X{b}$X"
printf '%s\n' "$REPLY"
```

The value is the raw leaf string. A null leaf has a sentinel value; a failed
lookup returns a non-zero status. Use `x_get_node_type` when you need the node
kind rather than the value. It returns the kind in the exit status; pass `path`
as the third argument to look up a path:

```bash
x_get_node_type t "$node_id"       # node ID, the default
x_get_node_type t "{a}$X" path     # path
kind=$?
```

## Insert

```bash
x_insert t "{a}$X{b}$X" "value"
```

`x_insert` is the main safe insert function: it checks the path, resolves array
indexes, upgrades containers where allowed, and updates the parent child list.

Fast paths are available when the caller already knows the tree and path shape:

```text
x_insert_dict         trusted object paths
x_insert_token_dict   parent known, minimal validation
x_qinserts            shared prefix, many leaves
```

These APIs do less validation. They must receive paths and values you already
know are valid. Read the rules in
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#choosing-an-insert-api).

## Arrays

Logical array paths use `[index]` tokens:

```bash
x_insert t "{items}$X" "$X_VALUE_NULL_ARR"
x_insert t "{items}$X[0]$X" "a"
x_insert t "{items}$X[1]$X" "b"
```

`x_push_leaf_fast` appends leaves when the array node is known. `x_layer_get_flat`
exports one fully flat layer into an ordinary Bash array or associative array.

## Delete

`x_delete t "{a}$X"` removes the node and its whole subtree. Deleting an absent
path or an out-of-range index is an idempotent no-op that returns success.
Deleting the last child leaves an empty container, not a removed parent. See
[Deletion](delete.md).

## Multiple inserts

`x_inserts` takes the tree, an output array name (use `""` for none), then pairs
of `key value` and applies them in order:

```bash
x_inserts t "" "{a}$X" 1 "{b}$X" 2
```

`x_qinserts` uses a common prefix and writes one of two output forms:

```text
leaves:<array>   one node-id / physical-key tuple per leaf
common:<array>   the common-prefix node only
```

This is a batch helper for when you need to avoid resolving the same prefix
repeatedly. It is not required for normal use.

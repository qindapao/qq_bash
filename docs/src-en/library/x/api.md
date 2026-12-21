# API index

This is a map of the public `x` API. The implementation comments carry the
exact argument and return-code rules; this page is a navigation aid.

## Creation and validation

```text
x_init              create an empty root object/array
x_key_is_valid      check path separator placement
```

## Reading

```text
x_get_leaf          read a leaf value
x_get_tree          get a subtree
x_get_node_type     node kind (returns the kind in the exit status)
x_iter              child iteration into an indexed array
x_walk              callback walk
x_walk_dict_tree    dictionary-oriented walk
x_equals            compare two trees
```

## Writing

```text
x_insert            full validating insert
x_inserts           pairs of inserts
x_qinserts          shared-prefix batch insert
x_insert_dict       trusted object-path fast insert
x_insert_token_dict trusted parent-known fast insert
x_array_push        append to an array node
x_push_leaf / x_unshift_leaf          leaf append/prepend
x_push_tree / x_unshift_tree          subtree append/prepend
x_pop_leaf / x_pop_tree               pop leaf/subtree
x_shift_leaf / x_shift_tree           shift leaf/subtree
x_graft             attach a subtree
```

The fast APIs do less validation. Read
[Reading and writing](write.md) and the implementation comments before using
them with dynamic path data.

## Deletion and transformation

```text
x_delete            idempotent subtree delete
x_push_leaf_fast    append leaves to a known array
x_layer_get_flat    read one fully flat layer into an array or associative array
x_pop_to_flat_*     pop a layer
x_shift_to_flat_*   shift a layer
x_pop_tree          pop a subtree
x_shift_tree        shift a subtree
x_flat_to_tree      replace a tree layer from flat data
x_push_flat         append flat data
x_unshift_flat      prepend flat data
```

## Dump, rebuild, JSON

```text
x_dump              human-readable tree dump
x_rebuild_from_dump rebuild from the dump format
x_to_json / x_from_json   JSON via optional gobolt
x_get_arg_limits    report command-line budgets
x_id_rebuild        write a compacted copy of a tree's IDs to OUT
```

`x_search` is currently an empty placeholder; do not rely on it.

## Important notes

```text
Paths use $X between tokens and normally end with $X.
Empty key deletes/resets the root; ordinary missing delete is a no-op.
Raw CR and NUL are not supported in Windows/Git-Bash tree data.
```

See [Deletion](delete.md), [Walking and dumping](walk.md), and
[JSON and flat conversion](json.md) for detailed behavior.

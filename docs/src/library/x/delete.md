# Deletion

`x_delete` removes a node and every node below it.

```bash
x_delete t "{a}$X{b}$X"
x_delete t "{items}$X[1]$X"
x_delete t ""                 # reset the whole tree, preserving the root kind
```

## What is removed

For the target subtree, `x_delete` removes:

```text
the value key of every leaf
.k / .s / .t node fields
.c.<token> child lookups for object children
the parent's child token entry
```

The parent's `.s` list is rewritten without the deleted token. If no children
remain, `.s` is removed, but the parent's type stays object or array. The result
is therefore an empty object or empty array, not a deleted parent.

## Missing and out-of-range paths

All of these are idempotent and must not modify the tree:

```text
ordinary missing key
positive array index beyond the array
negative array index whose magnitude exceeds the array length
```

The only non-success results are malformed key syntax or invalid token
syntax. A missing path is not an error; this makes cleanup code simpler.

## Checking for dirty keys

`x_delete` is covered by focused tests for complex object keys, nested subtree
removal, arrays, empty containers, root reset, and idempotent misses. The tests
use `x_id_rebuild` and compare the complete associative array, not just a dump,
to catch orphaned `.c`, `.k`, `.s`, `.t`, or value keys.

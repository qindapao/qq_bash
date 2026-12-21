# Deletion

`x_delete` removes a node and every node below it.

```bash
x_delete t "{a}$X{b}$X"
x_delete t "{items}$X[1]$X"
x_delete t ""                 # reset the whole tree, preserving the root kind
```

## What is removed

`x_delete` removes the target node and all of its descendants. It rewrites the
parent's child list and removes any child lookup entries. If no children remain,
the parent stays as an empty object or array; it is not deleted.

## Missing and out-of-range paths

All of these are idempotent and must not modify the tree:

```text
ordinary missing key
positive array index beyond the array
negative array index whose magnitude exceeds the array length
```

The only non-success results are malformed key syntax or invalid token
syntax. A missing path is not an error; this makes cleanup code simpler.

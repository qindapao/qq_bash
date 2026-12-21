# JSON and flat conversion

## JSON round-trip

The JSON helpers are in `xj.sh` and require the optional `gobolt` command:

```bash
. ./src/bashlib/x.sh
. ./src/bashlib/xj.sh

x_to_json t
printf '%s\n' "$REPLY"

declare -A t2=()
x_from_json t2 '{"a":1,"items":[true,null]}'
```

`x_to_json` accepts an optional physical path. `x_from_json` accepts optional
path arguments for extracting a subtree. The JSON layer maps `null`, `true`,
`false`, numbers, strings, objects, and arrays to the `x` tree.

## Flat conversion

`x_to_flat_array`, `x_to_flat_assoc`, and `x_layer_get_flat` expose one fully
flat tree layer as ordinary Bash data: every child must be a leaf or an empty
container. Nested containers return `X_FLAT_IS_NOT_MATCH`; flatten them
separately or walk the tree instead.

`x_graft` attaches a subtree at a prefix. `x_pop_tree` and `x_shift_tree` move a
subtree out. `x_flat_to_tree` is a replacement: it deletes the target subtree
before writing the flat data. These are builder APIs, intentionally separate
from the simple `x_get_leaf` path.

## Important rules

```text
The tree is associative data, not a hidden runtime.
Fast insert APIs require trusted paths and shapes.
Do not rely on raw CR/NUL in Microsoft/Git Bash tree data.
```

For the full node-state machine and performance tradeoffs, read
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-x-tree).

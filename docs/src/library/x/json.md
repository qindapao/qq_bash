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

The JSON tests require a matching gobolt build; older gobolt binaries can have
different gjson/sjson behavior. See the repository's `test_gobolt_xj.sh` for the
version check and quote-key regression cases.

## Flat conversion

`x_to_flat_array`, `x_to_flat_assoc`, and `x_layer_get_flat` expose one tree
layer as ordinary Bash data. Use these when a caller needs plain arrays rather
than tree paths.

`x_graft` attaches a subtree at a prefix. `x_pop_tree` and `x_shift_tree` move a
subtree out. These are builder APIs; they are intentionally separate from the
simple `x_get_leaf` path.

## Important rules

```text
The tree is associative data, not a hidden runtime.
Fast insert APIs require trusted paths and shapes.
Do not rely on raw CR/NUL in Microsoft/Git Bash tree data.
```

For the full node-state machine and performance tradeoffs, read
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-x-tree).

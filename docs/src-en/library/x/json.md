# JSON and flat conversion

The JSON helpers live in `xj.sh` and require the optional `gobolt` executable in
`PATH`. The core tree (`x.sh`) and extension helpers (`xe.sh`) do not depend on
`gobolt` or JSON. Source the layer you need:

```bash
. ./src/bashlib/x.sh >/dev/null   # core
. ./src/bashlib/xe.sh             # flat layers, graft, push/pop, rebuild
. ./src/bashlib/xj.sh             # x_to_json / x_from_json
```

Output: (none; the first load's capability table is suppressed with
`>/dev/null`).

The flat examples use this setup (the same fixture tree as the README). It
produces no output.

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
```

Output: (none; setup only).

## JSON round-trip

```text
x_to_json TREE [PATH]
```

- **Args:** associative-array name; optional path (empty/omitted means the whole
  tree).
- **Reads:** the tree (and optionally the selected subtree).
- **Writes:** `REPLY` = JSON text. `REPLY` is cleared first.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED`;
  `X_RET_ENUM_KEY_PARAMETER_LENGTH_EXCEEDS_LIMIT` (a serialized key exceeds the
  per-argument limit; large trees otherwise fall back to a slower writer);
  `X_RET_ENUM_TREE_NOT_HAVE_ROOT` when the root node has neither object nor
  array type; plus path errors from the walk.
- **Side effects:** none; the tree is unchanged. JSON is pretty-printed by
  `gobolt`.

Values map as follows: a leaf string not ending in `$X` is a JSON string;
`X_VALUE_TRUE`/`X_VALUE_FALSE` are booleans; `X_VALUE_NULL` is `null`;
`X_VALUE_NULL_OBJ`/`X_VALUE_NULL_ARR` are empty containers; and a leaf string
ending in `$X` is written as a raw JSON number. That is why there are two
different values for the number `42` and the string `42`:

```text
"42$X"   -> 42
"42"     -> "42"
```

```bash
declare -A j=()
x_init j "$X_TYPE_OBJ"
x_inserts j "" \
    "{name}$X" "Lattice" \
    "{count}$X" "42" \
    "{ratio}$X" "3.5$X" \
    "{enabled}$X" "$X_VALUE_TRUE" \
    "{missing}$X" "$X_VALUE_NULL" \
    "{items}$X" "$X_VALUE_NULL_ARR" \
    "{items}$X[0]$X" "one"
x_to_json j
printf '%s\n' "$REPLY"
```

Output:

```text
{
    "count": "42",
    "enabled": true,
    "items": [
        "one"
    ],
    "missing": null,
    "name": "Lattice",
    "ratio": 3.5
}
```

`gobolt` is checked before the empty-tree shortcut, so even an empty tree needs
`gobolt` installed. An empty root object produces `{}` and an empty root array
produces `[]`.

```text
x_from_json OUT_ASSOC JSON_STRING [BJSON_PATH ...]
```

- **Args:** output associative-array name; JSON text; optional `gobolt` bjson
  path components selecting a subtree.
- **Reads:** JSON through `gobolt`.
- **Writes:** `OUT_ASSOC`, cleared first, then the parsed tree. Numbers become
  leaves ending in `$X`, booleans/null become the corresponding markers, and
  strings/empty containers become the corresponding x values.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED`;
  `X_RET_ENUM_KEY_BJSON_TYPE_INVALID` when the selected JSON value is not an
  object or array (for example a scalar root); or the first `x_insert` failure
  constant when a key cannot be represented or inserted.
- **Side effects:** none beyond the output tree. It builds the tree with
  `x_insert` and stops at the first failed insertion, returning that failure.
  Nodes inserted before the failure may remain in the output tree, so do not
  treat the tree as complete after a failure.

The JSON root must be an object or an array. The optional arguments are
`gobolt` bjson path components, for example `0` to select the first array
element or `nested` to select an object key.

```bash
declare -A r=()
x_from_json r '{"a":1,"b":[true,null],"s":"x"}'
x_dump r
```

Output:

```text
r(1) ->
    {s}(2) => x
    {b}(3)
        0(4) = true\u001c
        1(5) = null\u001c
    {a}(6) => 1\u001c
    next => 7
```

```bash
declare -A e=()
x_from_json e '[{"a":1},{"b":2}]' 0
x_dump e
```

Output:

```text
e(1) ->
    {a}(2) => 1\u001c
    next => 3
```

`x_get_arg_limits` reports the command-line budget used by `x_to_json`:

```text
x_get_arg_limits OUT_ASSOC [ARG_COUNT]
```

It clears `OUT_ASSOC` and writes `MAX_ARG_STRLEN` and `AVAILABLE` (byte counts).
It returns `X_RET_ENUM_OK` or an error from capturing the environment.

```bash
declare -A lim=()
x_get_arg_limits lim 10
printf 'MAX_ARG_STRLEN=%s AVAILABLE=%s\n' "${lim[MAX_ARG_STRLEN]}" "${lim[AVAILABLE]}"
```

Output:

```text
MAX_ARG_STRLEN=31744 AVAILABLE=31724
```

The values vary by platform and shell; this transcript is from an MSYS2
checkout.

## Flat conversion

A **flat layer** is a node whose direct children are all leaves or empty
containers. The flat APIs do not recursively flatten nested objects or arrays.
Asking for a nested container's layer returns `X_FLAT_IS_NOT_MATCH`; walk the
tree or flatten subtrees separately.

| Constant | Meaning |
|---|---|
| `X_FLAT_IS_MATCH` | node is flat and matches the requested shape |
| `X_FLAT_IS_NOT_MATCH` | wrong shape or a child is not flat |
| `X_FLAT_ARRAY_NULL` | reserved; not produced by the current implementation |
| `X_FLAT_ASSOC_NULL` | reserved; not produced by the current implementation |

`x_layer_get_flat` returns `X_FLAT_IS_MATCH` with an empty output for a target
that is a null leaf. For a normal leaf it returns `X_FLAT_IS_NOT_MATCH`; empty
and non-empty containers are handled according to the requested shape. The
output variable must already be declared as the matching array kind.

JSON arrays have no holes. `gobolt` reports a JSON `null` as a NULL leaf in the
tree, and `x_to_json` writes a tree NULL leaf back as JSON `null`. `x_from_json`
preserves those NULL leaves; `x_to_flat_array` turns array NULL leaves into unset
holes, and `x_flat_to_tree` fills unset holes back with NULL leaves. JSON `null`
array entries therefore follow the tree-NULL/flat-hole mapping through a
round-trip. Note that Bash indexed arrays cannot represent trailing holes:
NULL leaves at the end of a tree array leave no index when flattened and are
not restored when converted back to a tree.

```text
x_layer_get_flat arr|obj TREE PATH OUT_VAR [NODE_ID]
```

- **Args:** expected shape (`arr` or `obj`); tree name; path; output variable
  name (indexed array for `arr`, associative array for `obj`); optional known
  node ID.
- **Reads:** the target layer.
- **Writes:** `OUT_VAR`, cleared first. For `arr`, values at the logical
  indexes; NULL leaves are holes, so those indexes stay unset. For `obj`, keys
  are the object key strings and values are the leaf values. Value markers are
  preserved. Empty containers appear as markers.
- **Returns:** `X_FLAT_IS_MATCH`; `X_FLAT_IS_NOT_MATCH`; the reserved
  `X_FLAT_ARRAY_NULL`/`X_FLAT_ASSOC_NULL`; path errors
  (`X_RET_ENUM_KEY_IS_NOTFOUND`, `X_RET_ENUM_KEY_IS_INVALID`,
  `X_RET_ENUM_KEY_OUT_OF_INDEX`, `X_RET_ENUM_KEY_IS_NULL`); or
  `X_RET_ENUM_KEY_IS_INVALID` for a missing output name.
- **Side effects:** `OUT_VAR` is cleared.

```bash
fixture
declare -A flat=()
if x_to_flat_assoc t "{meta}$X" flat; then
    printf 'count=%s owner=%s\n' "${#flat[@]}" "${flat[owner]}"
else
    printf 'not a flat object\n'
fi
```

Output:

```text
count=1 owner=Ada
```

```bash
fixture
declare -a vals=()
if x_to_flat_array t "{items}$X" vals; then
    printf 'values=%s\n' "${vals[*]}"
else
    printf 'not a flat array\n'
fi
```

Output:

```text
values=one two
```

With the same tree, flattening the non-flat root fails (the reason is reported
on stderr):

```bash
fixture
declare -A nf=()
if x_to_flat_assoc t "" nf 2>/dev/null; then
    printf 'flat\n'
else
    printf 'not flat\n'
fi
```

Output:

```text
not flat
```

The convenience wrappers have these signatures:

```text
x_to_flat_array TREE PATH OUT_ARRAY     [NODE_ID]
x_to_flat_assoc TREE PATH OUT_ASSOC     [NODE_ID]
```

Both wrappers call `x_layer_get_flat`.

The pop/shift flat wrappers read the last/first array element as a flat layer and
then delete it. They act only after the flat read succeeds:

```text
x_pop_to_flat_array   TREE PARENT_PATH OUT_ARRAY
x_pop_to_flat_assoc   TREE PARENT_PATH OUT_ASSOC
x_shift_to_flat_array TREE PARENT_PATH OUT_ARRAY
x_shift_to_flat_assoc TREE PARENT_PATH OUT_ASSOC
```

They return the flat/path/delete constants. For example:

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" \
    "[0]$X" "keep" \
    "[1]$X" "$X_VALUE_NULL_ARR" \
    "[1]$X[0]$X" "x" \
    "[1]$X[1]$X" "y"
declare -a out=()
printf '%s\n' '--- before ---'
x_dump a
x_pop_to_flat_array a "" out
printf 'popped=%s\n' "${out[*]}"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2) = keep
    1(3)
        0(4) = x
        1(5) = y
    next => 6
popped=x y
--- after ---
a(1) ->
    0(2) = keep
    next => 6
```

Changed: the last element was flattened into `out` and removed.

`x_flat_to_tree` writes a flat layer as a subtree. It deletes the target first,
then inserts the flat children, so an existing target is replaced. Empty flat
data creates an empty container. An associative flat array becomes object keys;
an indexed flat array becomes array indexes, with unset indexes filled by NULL
leaves in the tree.

```text
x_flat_to_tree TREE TARGET_PATH FLAT_ARRAY [OUT_ARRAY]
```

- **Args:** tree name; target path; name of an indexed or associative array;
  optional output array.
- **Reads:** `FLAT_ARRAY` and `TREE`.
- **Writes:** replaces the target subtree. If `OUT_ARRAY` is supplied it is
  cleared and receives the target prefix's `node_id physical_key` pair.
- **Returns:** `X_RET_ENUM_OK` or propagated `x_delete`/`x_qinserts` constants
  (including `X_RET_ENUM_KEY_IS_INVALID` for invalid paths).
- **Side effects:** target replacement. A target path containing an array
  insertion token ending in `)$X` is a hook form: the implementation skips the
  pre-delete in that case, so the insert semantics of the token apply.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{list}$X" "$X_VALUE_NULL_OBJ"
x_insert a "{list}$X{old}$X" "1"
declare -a f=("x" "y")
printf '%s\n' '--- before ---'
x_dump a
x_flat_to_tree a "{list}$X" f
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {list}(2)
        {old}(3) => 1
    next => 4
--- after ---
a(1) ->
    {list}(4)
        0(5) = x
        1(6) = y
    next => 7
```

Changed: the old object under `{list}` was replaced by an array of the flat
values.

`x_push_flat` and `x_unshift_flat` add a flat layer as the new last/first element
of an array node:

```text
x_push_flat    TREE ARRAY_PATH FLAT_ARRAY [OUT_ARRAY]
x_unshift_flat TREE ARRAY_PATH FLAT_ARRAY [OUT_ARRAY]
```

The flat array becomes the value of one new array element; it is not spliced
into the parent array's elements. Empty associative flat data creates an empty
object element, and empty indexed data creates an empty array element.
`OUT_ARRAY`, when supplied, is cleared and receives the new element's
`node_id physical_key` pair. Path/insertion constants propagate.

```bash
declare -A c=()
x_init c "$X_TYPE_ARR"
declare -a flatarr=(a b)
printf '%s\n' '--- before ---'
x_dump c
x_push_flat c "" flatarr
printf '%s\n' '--- after ---'
x_dump c
```

Output:

```text
--- before ---
c(1) ->
    []\u001c
    next => 2
--- after ---
c(1) ->
    0(2)
        0(3) = a
        1(4) = b
    next => 5
```

Changed: the flat array became one new array element.

## Search

`x_search` is an empty placeholder. It currently does nothing and returns
`X_RET_ENUM_OK`; do not rely on it. Implement searching with your own `x_walk`
callback, or use `x_iter`/`x_get_leaf` for direct lookups.

## Important rules

```text
The tree is associative data, not a hidden runtime.
Fast insert APIs require trusted paths and shapes.
JSON conversion requires gobolt in PATH and reports X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED when it is missing.
Flat-layer conversion is single-layer only; nested containers are not flattened.
Do not rely on x_search; it is currently a no-op placeholder.
Do not rely on raw CR/NUL in Microsoft/Git Bash tree data.
```

For the full node-state machine and performance tradeoffs, read
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#the-x-tree).

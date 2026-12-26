# API reference

This is the lookup page for the public `x` API. The tutorial pages explain the
model and show longer worked examples; every function here lists its arguments,
what it reads and writes, its return constants, and a runnable example with the
actual output.

## Conventions

- `TREE`, `OUT_ASSOC`, `OUT_ARRAY`, and `OUT_VAR` are **names** of variables
  declared by the caller. `TREE` and `OUT_ASSOC` are associative arrays;
  `OUT_ARRAY` is an indexed array; `OUT_VAR` is a scalar (or an associative
  array where the entry says so).
- `PATH` is a string of tokens ending in `$X`; `""` means the root where the
  function allows it. `VALUE` is a raw leaf string or a value marker such as
  `"$X_VALUE_NULL_ARR"`. `KEY`, `PREFIX`, `ID`, and `SUBTREE` are strings; a
  subtree is the name of another tree array.
- Unless an entry says otherwise, a supplied output array is **cleared** before
  it is filled. `x_insert`'s optional output array is the notable exception: it
  appends. Output pairs are always `node_id` followed by physical key.
- Return values are compared with the symbolic constants, never by number.
  Path-resolution failures come from the token resolver and include
  `X_RET_ENUM_KEY_IS_NOTFOUND` (missing path or positive index past the end),
  `X_RET_ENUM_KEY_IS_INVALID`, `X_RET_ENUM_KEY_OUT_OF_INDEX` (negative index
  past the start), and `X_RET_ENUM_KEY_IS_NULL` (empty or invalid required
  key/separator). The functions below list the constants they can return.
- `x_get_node_type` is special: its exit status is an `X_NODE_KIND_*` value,
  not an `X_RET_ENUM_*` value. Flat-layer results use the separate `X_FLAT_*`
  constants. Root types use `X_TYPE_OBJ` and `X_TYPE_ARR`.

Common operation-result constants:

| Constant | Meaning |
|---|---|
| `X_RET_ENUM_OK` | success |
| `X_RET_ENUM_KEY_IS_LEAF` | target is a leaf where a container was required |
| `X_RET_ENUM_KEY_IS_NOTFOUND` | path not found, or a positive array index past the end |
| `X_RET_ENUM_KEY_IS_INVALID` | invalid token/path |
| `X_RET_ENUM_KEY_OUT_OF_INDEX` | negative array index out of range |
| `X_RET_ENUM_KEY_IS_NOT_LEAF` | target is a container where a leaf was required |
| `X_RET_ENUM_KEY_IS_NULL` | required key/path is empty or its separator is invalid |
| `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` | parent node type conflicts with the operation |
| `X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO` | array is empty (pop/shift) |
| `X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED` | required external tool is missing |
| `X_RET_ENUM_KEY_BJSON_TYPE_INVALID` | selected JSON/bjson value is not an object or array |
| `X_RET_ENUM_KEY_PARAMETER_LENGTH_EXCEEDS_LIMIT` | a serialized key exceeds the process limit |
| `X_RET_ENUM_TREE_IS_INVALID` | tree argument is invalid |
| `X_RET_ENUM_TREE_IS_EMPTY` | tree argument is empty |
| `X_RET_ENUM_TREE_NOT_HAVE_ROOT` | tree argument has no root node |
| `X_RET_ENUM_TREE_IS_NOT_SAME` | the two trees are not logically equal |

The examples below share this setup. It defines the fixture tree `t` and a
small kind-name helper used only by examples. It produces no output.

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

Each example is independent: treat it as a fresh shell with that setup loaded,
or rebuild `t` with `fixture`.

## Creation and validation

### x_init

```text
x_init TREE [ROOT_KIND]
```

- **Args:** existing associative-array name; optional root kind, `X_TYPE_OBJ`
  (default) or `X_TYPE_ARR`.
- **Reads/writes:** replaces `TREE` with a new root node (ID `X_ROOT_ID`) and
  initializes `next` for the next node.
- **Returns:** `X_RET_ENUM_OK`.
- **Side effects:** any previous contents of `TREE` are discarded.

```bash
declare -A u=()
printf 'before entries=%s\n' "${#u[@]}"
x_init u "$X_TYPE_ARR"
x_dump u
```

Output:

```text
before entries=0
u(1) ->
    []\u001c
    next => 2
```

### x_key_is_valid

```text
x_key_is_valid KEY
```

- **Args:** path string.
- **Reads/writes:** nothing.
- **Returns:** `X_RET_ENUM_OK` when `KEY` is non-empty, does not start with
  `$X`, has no adjacent separators, and ends with `$X`; otherwise
  `X_RET_ENUM_KEY_IS_NULL` (and a diagnostic is written to stderr).
- **Side effects:** none. Separator placement only; token shapes are checked by
  the API that parses the path.

```bash
if x_key_is_valid "{a}$X{b}$X"; then
    printf 'valid path\n'
else
    printf 'invalid path\n'
fi
```

Output:

```text
valid path
```

## Reading

### x_get_leaf

```text
x_get_leaf TREE PATH
```

- **Args:** tree name; path.
- **Reads:** the leaf at `PATH`.
- **Writes:** `REPLY`, cleared first, then the raw leaf value (a marker keeps
  its trailing `$X`).
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_NOTFOUND`;
  `X_RET_ENUM_KEY_IS_INVALID`; `X_RET_ENUM_KEY_OUT_OF_INDEX`;
  `X_RET_ENUM_KEY_IS_NOT_LEAF`; `X_RET_ENUM_KEY_IS_NULL`.
- **Side effects:** none. A null leaf is a leaf and returns
  `X_RET_ENUM_OK`.

```bash
fixture
if x_get_leaf t "{items}$X[1]$X"; then
    printf 'value=%s\n' "$REPLY"
else
    printf 'not a leaf\n'
fi
```

Output:

```text
value=two
```

### x_get_tree

```text
x_get_tree OUT_ASSOC TREE PATH [START_ID START_PREFIX]
```

- **Args:** output associative-array name; tree name; path; optional pre-resolved
  start pair (supply both or neither).
- **Reads:** target node and descendants; empty `PATH` copies the whole tree.
- **Writes:** `OUT_ASSOC`, cleared first. The copy root is `X_ROOT_ID`; copied
  child IDs and the source `next` are retained, so IDs may be sparse.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_LEAF`;
  `X_RET_ENUM_KEY_IS_NOTFOUND`; `X_RET_ENUM_KEY_IS_INVALID`;
  `X_RET_ENUM_KEY_OUT_OF_INDEX`; `X_RET_ENUM_KEY_IS_NULL`.
- **Side effects:** `OUT_ASSOC` is cleared even on failure; the source is
  unchanged.

```bash
fixture
declare -A sub=()
if x_get_tree sub t "{items}$X"; then
    printf '%s\n' 'copied subtree:'
    x_dump sub
else
    printf 'not a container\n'
fi
```

Output:

```text
copied subtree:
sub(1) ->
    0(4) = one
    1(5) = two
    next => 8
```

### x_get_node_type

```text
x_get_node_type TREE NODE_OR_PATH [id|path]
```

- **Args:** tree name; node ID or path; optional mode, default `id`. Pass `path`
  to resolve the second argument as a path.
- **Reads:** node metadata.
- **Writes:** nothing (no `REPLY`).
- **Returns:** the kind in the exit status: `X_NODE_KIND_OBJ`,
  `X_NODE_KIND_ARR`, `X_NODE_KIND_OBJ_EMPTY`, `X_NODE_KIND_ARR_EMPTY`,
  `X_NODE_KIND_LEAF`, `X_NODE_KIND_LEAF_NULL`, or `X_NODE_KIND_UNKNOWN`.
- **Side effects:** none.

```bash
fixture
x_get_node_type t "{meta}$X{owner}$X" path
case $? in
    "$X_NODE_KIND_LEAF") printf 'node is a leaf\n' ;;
    "$X_NODE_KIND_OBJ")  printf 'node is an object\n' ;;
    *)                   printf 'other kind\n' ;;
esac
```

Output:

```text
node is a leaf
```

### x_iter

```text
x_iter OUT_ARRAY TREE [PREFIX] [BITMAP] [NODE_ID]
```

- **Args:** indexed output-array name; tree name; optional prefix; optional
  bitmap; optional known node ID.
- **Reads:** direct children of the selected node.
- **Writes:** `OUT_ARRAY`, cleared first, then one element per enabled field per
  child in the fixed order type, index token, value, physical token, node ID.
  Bits: 1 type, 2 index, 4 value, 8 physical token, 16 node ID. Default
  `2#01001` (type and physical token). For arrays the index field is an integer;
  for objects it is `{key}`.
- **Returns:** `X_RET_ENUM_OK`; path errors (`X_RET_ENUM_KEY_IS_NOTFOUND`,
  `X_RET_ENUM_KEY_IS_INVALID`, `X_RET_ENUM_KEY_OUT_OF_INDEX`,
  `X_RET_ENUM_KEY_IS_NULL`).
- **Side effects:** replaces `OUT_ARRAY`. Supplying `NODE_ID` skips prefix
  resolution and must match the prefix.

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

The kind field is an `X_NODE_KIND_*` constant; the example maps it to a name
with `kind_name`. The default bitmap selects only the kind and physical token.

### x_walk

```text
x_walk TREE [PREFIX] [CALLBACK]
```

- **Args:** tree name; optional start path; optional callback name (default
  `x_cb_print`).
- **Reads:** every descendant of the start node, not the start node itself.
- **Writes:** through the callback only; no output variable.
- **Returns:** `X_RET_ENUM_OK`; the callback's non-`X_RET_ENUM_OK` code when it
  stops the walk; path errors (`X_RET_ENUM_KEY_IS_NOTFOUND`,
  `X_RET_ENUM_KEY_IS_INVALID`, `X_RET_ENUM_KEY_OUT_OF_INDEX`,
  `X_RET_ENUM_KEY_IS_NULL`).
- **Side effects:** callback invocations. The callback gets eight arguments:
  node kind, index token, index full path, value, physical token, physical full
  path, node ID, parent ID. A parent is called before all descendants, each node
  once, and a non-`X_RET_ENUM_OK` callback return stops the walk. Sibling order
  is not a contract; use `x_iter` for ordered one-layer traversal.

```bash
fixture
show () {
    printf 'kind=%s index=%s phy=%s value=%s id=%s parent=%s\n' \
        "$(kind_name "$1")" "${3//$X/|}" "${6//$X/|}" "$4" "$7" "$8"
}
x_walk t "" show
```

Output:

```text
kind=leaf index={name}| phy={name}| value=Lattice id=2 parent=1
kind=array index={items}| phy={items}| value= id=3 parent=1
kind=object index={meta}| phy={meta}| value= id=6 parent=1
kind=leaf index={meta}|{owner}| phy={meta}|{owner}| value=Ada id=7 parent=6
kind=leaf index={items}|[0]| phy={items}|<4>| value=one id=4 parent=3
kind=leaf index={items}|[1]| phy={items}|<5>| value=two id=5 parent=3
```

### x_walk_dict_tree

```text
x_walk_dict_tree TREE [PREFIX] [CALLBACK]
```

- **Args:** tree name; optional start path; optional callback (default
  `x_cb_print`).
- **Reads:** descendants of an object-only tree.
- **Writes:** through the callback; the same eight arguments, with object keys
  used for both index and physical token/path.
- **Returns:** `X_RET_ENUM_OK`; callback code; path errors; or
  `X_RET_ENUM_KEY_IS_INVALID` when an array node or unknown node is encountered.
  It does not support array paths or array nodes.
- **Side effects:** callback invocations. Use only on pure object trees.

```bash
declare -A d=()
x_init d "$X_TYPE_OBJ"
x_inserts d "" "{a}$X" "1" "{b}$X" "$X_VALUE_NULL_OBJ" "{b}$X{c}$X" "2"
show () { printf 'kind=%s path=%s value=%s\n' "$(kind_name "$1")" "${3//$X/|}" "$4"; }
x_walk_dict_tree d "" show
```

Output:

```text
kind=leaf path={a}| value=1
kind=object path={b}| value=
kind=leaf path={b}|{c}| value=2
```

### x_cb_print

```text
x_cb_print KIND INDEX_TOKEN INDEX_PATH VALUE PHYS_TOKEN PHYS_PATH NODE_ID PARENT_ID
```

- **Args:** the eight arguments supplied to an `x_walk` callback.
- **Reads/writes:** none beyond its arguments.
- **Writes:** one formatted line per visited node to stdout.
- **Returns:** `X_RET_ENUM_OK`.
- **Side effects:** prints. It is the default callback for `x_walk` and
  `x_walk_dict_tree`; its demo line prints the raw `X_NODE_KIND_*` kind, so
  prefer a custom name-mapping callback in new code.

The empty tree below has no descendants, so the callback line is not produced:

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

### x_equals

```text
x_equals TREE_A TREE_B
```

- **Args:** two tree names.
- **Reads:** both trees.
- **Writes:** nothing.
- **Returns:** `X_RET_ENUM_OK` when logical data is equal;
  `X_RET_ENUM_TREE_IS_NOT_SAME` otherwise.
- **Side effects:** none. Compares root kind, every logical index path, node
  kind, and value, including array order (object key order is not significant).
  Physical IDs and `next` are ignored. A diagnostic is printed on mismatch.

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

## Writing

### x_insert

```text
x_insert TREE PATH VALUE [START_ID START_PREFIX [OUT_ARRAY]]
```

- **Args:** tree name; path; leaf value or marker; optional pre-resolved start
  ID and physical prefix (both or empty strings); optional indexed-array name
  (pass empty strings for the start pair when only collecting output).
- **Reads/writes:** `TREE`; creates missing intermediate nodes and fills missing
  array positions with null leaves.
- **Writes:** updates `TREE`; when `OUT_ARRAY` is supplied, appends
  `node_id physical_key` pairs (it does not clear the array). A null leaf on the
  path is upgraded to object/array; a final leaf can be overwritten or converted
  to an empty container; non-empty containers and ordinary leaf intermediates
  reject conflicting writes.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_INVALID`;
  `X_RET_ENUM_KEY_OUT_OF_INDEX`; `X_RET_ENUM_KEY_IS_NULL`;
  `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`.
- **Side effects:** updates the tree. No `REPLY` is used.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{p}$X" "$X_VALUE_NULL"
printf '%s\n' '--- before ---'
x_dump a
x_insert a "{p}$X{c}$X" "value"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {p}(2) => null\u001c
    next => 3
--- after ---
a(1) ->
    {p}(2)
        {c}(3) => value
    next => 4
```

Changed: null leaf `{p}` became an object and gained child `{c}`.

### x_inserts

```text
x_inserts TREE OUT_ARRAY_OR_EMPTY KEY VALUE [KEY VALUE ...]
```

- **Args:** tree name; output array name or `""`; key/value pairs with full
  `$X`-terminated keys.
- **Reads/writes:** `TREE`.
- **Writes:** applies pairs with `x_insert` in order. A non-empty `OUT_ARRAY` is
  cleared first and receives a `node_id physical_key` pair per inserted leaf.
- **Returns:** `X_RET_ENUM_OK`, or the first `x_insert` result
  (`X_RET_ENUM_KEY_IS_INVALID`, `X_RET_ENUM_KEY_OUT_OF_INDEX`,
  `X_RET_ENUM_KEY_IS_NULL`, `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`).
- **Side effects:** stops at the first failure; earlier pairs stay applied.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
printf '%s\n' '--- before ---'
x_dump a
x_inserts a "" "{role}$X" "admin" "{team}$X" "core"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {}\u001c
    next => 2
--- after ---
a(1) ->
    {role}(2) => admin
    {team}(3) => core
    next => 4
```

Changed: two object children were added.

### x_qinserts

```text
x_qinserts TREE leaves:OUT_ARRAY COMMON_PREFIX KEY VALUE [KEY VALUE ...]
x_qinserts TREE common:OUT_ARRAY COMMON_PREFIX KEY VALUE [KEY VALUE ...]
```

- **Args:** tree name; return spec of `<mode>:<array-name>`; common prefix;
  key/value pairs (keys end in `$X`). With exactly one trailing argument, that
  value is written directly at the prefix.
- **Reads/writes:** `TREE`; resolves the common prefix once and writes the
  remaining pairs relative to the resolved physical prefix/node ID.
- **Writes:** the named array, cleared first. `leaves:` receives every leaf's
  `node_id physical_key` pair; `common:` receives only the common-prefix pair.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_INVALID` for a bad return
  spec/mode; or a propagated `x_insert` result.
- **Side effects:** only the first insertion interprets an array insertion token
  `()` in the common prefix; later keys must not contain `()`. Stops on the
  first failing insert.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{cfg}$X" "$X_VALUE_NULL_OBJ"
declare -a leaves=()
printf '%s\n' '--- before ---'
x_dump a
x_qinserts a "leaves:leaves" "{cfg}$X" "{host}$X" "localhost" "{port}$X" "5432"
printf 'leaves:'
printf ' <%s>' "${leaves[@]//$X/|}"
printf '\n'
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {cfg}(2) => {}\u001c
    next => 3
leaves: <3> <{cfg}|{host}|> <4> <{cfg}|{port}|>
--- after ---
a(1) ->
    {cfg}(2)
        {host}(3) => localhost
        {port}(4) => 5432
    next => 5
```

Changed: the empty `{cfg}` object gained `{host}` and `{port}`; the output array
holds each leaf's node ID and physical key.

### x_insert_dict

```text
x_insert_dict TREE FULL_PHYSICAL_PATH VALUE [START_ID START_PREFIX]
```

- **Args:** tree name; full object path; value; optional matching pre-resolved
  start pair.
- **Reads/writes:** `TREE`; creates missing object-path nodes with `{key}` or
  follows an existing `<id>`.
- **Writes:** updates/inserts the final value. No output variable.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_NOTFOUND` when an `<id>`
  token does not exist; `X_RET_ENUM_KEY_IS_INVALID` for `[i]`/`()` tokens.
- **Side effects:** trusted fast path. It does not check parent node types, leaf
  upgrades, or whether the final node has children; passing such cases can
  produce inconsistent data. Only use paths whose parents are known objects.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
printf '%s\n' '--- before ---'
x_dump a
x_insert_dict a "{meta}$X{team}$X" "core"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {}\u001c
    next => 2
--- after ---
a(1) ->
    {meta}(2)
        {team}(3) => core
    next => 4
```

Changed: the missing object path was created and `{meta}{team}` was written.

### x_insert_token_dict

```text
x_insert_token_dict TREE PARENT_ID_OR_EMPTY PARENT_PREFIX TOKEN VALUE [TOKEN VALUE ...]
```

- **Args:** tree name; existing parent node ID or `""` to resolve it from the
  prefix; physical parent prefix; token/value pairs. Tokens are `{key}` or an
  existing leaf/preallocated `<id>` **without** a trailing `$X`.
- **Reads/writes:** `TREE`; looks up the parent when the ID is empty, then
  creates/updates one level of direct children.
- **Writes:** updates `TREE`; no output variable.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_NOTFOUND` for a missing parent
  path; `X_RET_ENUM_KEY_IS_NULL` for an invalid prefix separator;
  `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` when the auto-located parent is a leaf.
  Token arguments and an explicitly supplied ID/prefix pairing are not
  validated.
- **Side effects:** trusted fast path. `[i]`/`()` are not interpreted as array
  tokens (they become literal object-key data), and trailing `$X` on a token is
  misuse. It also assumes the target path is new or a leaf, not an empty
  container.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{meta}$X" "$X_VALUE_NULL_OBJ"
printf '%s\n' '--- before ---'
x_dump a
x_insert_token_dict a "" "{meta}$X" "{role}" "admin" "{team}" "core"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {meta}(2) => {}\u001c
    next => 3
--- after ---
a(1) ->
    {meta}(2)
        {role}(3) => admin
        {team}(4) => core
    next => 5
```

Changed: `{meta}` became a non-empty object with `{role}` and `{team}`.

### x_array_push

```text
x_array_push TREE ARRAY_PATH VALUE
```

- **Args:** tree name; path to an array node; value.
- **Reads/writes:** `TREE`; appends a new element.
- **Writes:** `REPLY` = the new node ID.
- **Returns:** `X_RET_ENUM_OK`; path errors; `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`
  when the target is not an array.
- **Side effects:** updates the tree.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
printf '%s\n' '--- before ---'
x_dump a
if x_array_push a "" "one"; then printf 'first id=%s\n' "$REPLY"; fi
if x_array_push a "" "two"; then printf 'second id=%s\n' "$REPLY"; fi
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    []\u001c
    next => 2
first id=2
second id=3
--- after ---
a(1) ->
    0(2) = one
    1(3) = two
    next => 4
```

Changed: two elements were appended.

### x_push_leaf_fast

```text
x_push_leaf_fast TREE ARRAY_NODE_ID_OR_EMPTY ARRAY_PREFIX OUT_ARRAY VALUE...
```

- **Args:** tree name; existing array node ID or `""`; physical prefix; output
  array name (may be `""`); leaf values/markers.
- **Reads/writes:** `TREE`; resolves the node from the prefix when the ID is
  empty and appends all values.
- **Writes:** `TREE`; clears `OUT_ARRAY` and appends each new leaf's
  `node_id physical_key` pair.
- **Returns:** `X_RET_ENUM_OK`; path errors.
- **Side effects:** trusted append; it does not verify that the target node is
  an array.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
declare -a out=()
printf '%s\n' '--- before ---'
x_dump a
x_push_leaf_fast a "" "" out "one" "two"
for ((i = 0; i < ${#out[@]}; i += 2)); do
    printf 'id=%s key=%s\n' "${out[i]}" "${out[i+1]//$X/|}"
done
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    []\u001c
    next => 2
id=2 key=<2>|
id=3 key=<3>|
--- after ---
a(1) ->
    0(2) = one
    1(3) = two
    next => 4
```

Changed: two leaf elements were appended; the output pairs report their IDs and
physical keys.

### x_push_leaf

```text
x_push_leaf TREE PARENT_PATH VALUE [OUT_ARRAY]
```

- **Args:** tree name; array parent path; value; optional output array.
- **Reads/writes:** `TREE`; appends at the end. If the parent is missing or a
  null leaf, it falls back to general insertion so the array can be created.
- **Writes:** `TREE`; clears `OUT_ARRAY` and appends one `node_id physical_key`
  pair.
- **Returns:** `X_RET_ENUM_OK`; propagated insert/path errors such as
  `X_RET_ENUM_KEY_IS_NOTFOUND`, `X_RET_ENUM_KEY_IS_INVALID`,
  `X_RET_ENUM_KEY_OUT_OF_INDEX`, `X_RET_ENUM_KEY_IS_NULL`, and
  `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`.
- **Side effects:** updates the tree.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "one"
declare -a out=()
printf '%s\n' '--- before ---'
x_dump a
if x_push_leaf a "" "two" out; then
    printf 'id=%s key=%s\n' "${out[0]}" "${out[1]//$X/|}"
fi
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2) = one
    next => 3
id=3 key=<3>|
--- after ---
a(1) ->
    0(2) = one
    1(3) = two
    next => 4
```

Changed: `"two"` was appended at logical index 1.

### x_push_tree

```text
x_push_tree TREE PARENT_PATH SUBTREE [OUT_ARRAY]
```

- **Args:** target tree; array parent path; source subtree tree name; optional
  output array.
- **Reads/writes:** copies the subtree to a new last element of the target.
- **Writes:** target tree; clears `OUT_ARRAY` and appends the new element's
  `node_id physical_key` pair.
- **Returns:** propagated insertion/graft results, including
  `X_RET_ENUM_TREE_IS_INVALID`, `X_RET_ENUM_TREE_IS_EMPTY`, and
  `X_RET_ENUM_TREE_NOT_HAVE_ROOT`.
- **Side effects:** updates the target; source unchanged.

```bash
declare -A sub=()
x_init sub "$X_TYPE_ARR"
x_insert sub "[0]$X" "x"
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "first"
declare -a out=()
printf '%s\n' '--- before ---'
x_dump a
if x_push_tree a "" sub out; then
    printf 'id=%s key=%s\n' "${out[0]}" "${out[1]//$X/|}"
fi
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2) = first
    next => 3
id=3 key=<3>|
--- after ---
a(1) ->
    0(2) = first
    1(3)
        0(4) = x
    next => 5
```

Changed: a copied subtree was appended at logical index 1.

### x_unshift_leaf

```text
x_unshift_leaf TREE PARENT_PATH VALUE [OUT_ARRAY]
```

- **Args:** tree name; array parent path; value; optional output array.
- **Reads/writes:** `TREE`; inserts at position `0`, shifting existing elements.
- **Writes:** `TREE`; clears `OUT_ARRAY` and appends the new element's
  `node_id physical_key` pair.
- **Returns:** same constants as `x_push_leaf`.
- **Side effects:** existing array indexes shift; the tree is updated.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "one"
printf '%s\n' '--- before ---'
x_dump a
x_unshift_leaf a "" "zero"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2) = one
    next => 3
--- after ---
a(1) ->
    0(3) = zero
    1(2) = one
    next => 4
```

Changed: `"zero"` became the first element and the old element shifted to
logical index 1.

### x_unshift_tree

```text
x_unshift_tree TREE PARENT_PATH SUBTREE [OUT_ARRAY]
```

- **Args:** target tree name; array parent path; source subtree tree name;
  optional output array.
- **Reads/writes:** copies the subtree to a new first element of the target.
- **Writes:** target tree; clears `OUT_ARRAY` and appends the new element's
  `node_id physical_key` pair.
- **Returns:** same constants as `x_push_tree`.
- **Side effects:** target updated; existing array indexes shift; source
  unchanged.

```bash
declare -A sub=()
x_init sub "$X_TYPE_ARR"
x_insert sub "[0]$X" "x"
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "first"
printf '%s\n' '--- before ---'
x_dump a
x_unshift_tree a "" sub
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2) = first
    next => 3
--- after ---
a(1) ->
    0(3)
        0(4) = x
    1(2) = first
    next => 5
```

Changed: a copied subtree became the first element and `"first"` shifted to
logical index 1.

### x_graft

```text
x_graft TARGET_TREE PREFIX SUBTREE_TREE [OUT_ARRAY]
```

- **Args:** target tree name; mount prefix; source subtree tree name; optional
  output array.
- **Reads/writes:** copies all leaves and empty containers from the source under
  the prefix in the target.
- **Writes:** target tree. Clears `OUT_ARRAY` and, on success, stores the mount
  prefix's `node_id physical_key` pair (not one pair per leaf).
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_TREE_IS_INVALID`,
  `X_RET_ENUM_TREE_IS_EMPTY`, or `X_RET_ENUM_TREE_NOT_HAVE_ROOT` for the source;
  propagated walk/insert path errors.
- **Side effects:** target updated; source unchanged. The first insertion may
  create the mount point.

```bash
declare -A src=()
x_init src "$X_TYPE_OBJ"
x_inserts src "" "{a}$X" "1" "{b}$X{c}$X" "2"
declare -A a=()
x_init a "$X_TYPE_OBJ"
declare -a g=()
printf '%s\n' '--- before ---'
x_dump a
x_graft a "{copy}$X" src g
printf 'mount id=%s key=%s\n' "${g[0]}" "${g[1]//$X/|}"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {}\u001c
    next => 2
mount id=2 key={copy}|
--- after ---
a(1) ->
    {copy}(2)
        {a}(3) => 1
        {b}(4)
            {c}(5) => 2
    next => 6
```

Changed: the source subtree was mounted under `{copy}`; the output pair reports
the mount node.

## Deletion and transformation

### x_delete

```text
x_delete TREE PATH [OUT_ARRAY]
```

- **Args:** tree name; path (`""` resets); optional output array.
- **Reads/writes:** removes the target and its subtree from `TREE`.
- **Writes:** `TREE`; clears `OUT_ARRAY` and, when a node is removed, appends the
  removed node ID and physical path. A missing/out-of-range path leaves the
  array empty; an empty path returns `("1" "")`.
- **Returns:** `X_RET_ENUM_OK` for a delete, a missing path, or an out-of-range
  index; `X_RET_ENUM_KEY_IS_INVALID` for an invalid token;
  `X_RET_ENUM_KEY_IS_NULL` for an invalid separator.
- **Side effects:** parent remains empty if its last child is removed; IDs and
  `next` are not reused or compacted.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{a}$X{deep}$X" "1" "{b}$X" "2"
printf '%s\n' '--- before ---'
x_dump a
x_delete a "{a}$X"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {a}(2)
        {deep}(3) => 1
    {b}(4) => 2
    next => 5
--- after ---
a(1) ->
    {b}(4) => 2
    next => 5
```

Changed: the `{a}` subtree was removed; `{b}` and the root `next` were not
renumbered.

### x_pop_leaf

```text
x_pop_leaf TREE PARENT_PATH OUT_VAR
```

- **Args:** tree name; array parent path; output scalar variable name.
- **Reads/writes:** reads the last element, writes it to `OUT_VAR`, then deletes
  it.
- **Returns:** `X_RET_ENUM_OK`; path/read errors; `X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO`
  for an empty array; `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` for a non-array
  parent; `X_RET_ENUM_KEY_IS_INVALID` when the required output name is missing.
- **Side effects:** updates the tree; `OUT_VAR` must be declared.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "one" "[1]$X" "two"
v=''
printf '%s\n' '--- before ---'
x_dump a
if x_pop_leaf a "" v; then printf 'popped=%s\n' "$v"; fi
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2) = one
    1(3) = two
    next => 4
popped=two
--- after ---
a(1) ->
    0(2) = one
    next => 4
```

Changed: the last element was removed; `next` stayed unchanged.

### x_pop_tree

```text
x_pop_tree TREE PARENT_PATH OUT_ASSOC
```

- **Args:** tree name; array parent path; output associative-array name.
- **Reads/writes:** reads the last element as a subtree, writes it to
  `OUT_ASSOC`, then deletes it.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_LEAF` if the element is a
  leaf; path/read/delete errors; `X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO` for an empty
  array; `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` for a non-array parent;
  `X_RET_ENUM_KEY_IS_INVALID` when the required output name is missing.
- **Side effects:** updates the target; `OUT_ASSOC` is cleared by `x_get_tree`.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "$X_VALUE_NULL_OBJ" "[0]$X{k}$X" "v"
declare -A v=()
printf '%s\n' '--- before ---'
x_dump a
x_pop_tree a "" v
printf '%s\n' '--- popped tree ---'
x_dump v
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2)
        {k}(3) => v
    next => 4
--- popped tree ---
v(1) ->
    {k}(3) => v
    next => 4
--- after ---
a(1) ->
    []\u001c
    next => 4
```

Changed: the last element became a separate tree; the parent array is now empty.

### x_shift_leaf

```text
x_shift_leaf TREE PARENT_PATH OUT_VAR
```

- **Args:** tree name; array parent path; output scalar variable name.
- **Reads/writes:** reads the first element, writes its value to `OUT_VAR`, then
  deletes it.
- **Returns:** same constants as `x_pop_leaf`.
- **Side effects:** array updates and later elements shift; `OUT_VAR` is
  required.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "one" "[1]$X" "two"
v=''
printf '%s\n' '--- before ---'
x_dump a
if x_shift_leaf a "" v; then printf 'shifted=%s\n' "$v"; fi
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2) = one
    1(3) = two
    next => 4
shifted=one
--- after ---
a(1) ->
    0(3) = two
    next => 4
```

Changed: the first element was removed; the old second element shifted to
logical index 0 without changing its ID.

### x_shift_tree

```text
x_shift_tree TREE PARENT_PATH OUT_ASSOC
```

- **Args:** tree name; array parent path; output associative-array name.
- **Reads/writes:** reads the first element as a subtree, writes it to
  `OUT_ASSOC`, then deletes it.
- **Returns:** same constants as `x_pop_tree`.
- **Side effects:** array updates and later elements shift; `OUT_ASSOC` is
  cleared by `x_get_tree`.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "$X_VALUE_NULL_OBJ" "[0]$X{k}$X" "v" "[1]$X" "tail"
declare -A v=()
printf '%s\n' '--- before ---'
x_dump a
x_shift_tree a "" v
printf '%s\n' '--- shifted tree ---'
x_dump v
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2)
        {k}(3) => v
    1(4) = tail
    next => 5
--- shifted tree ---
v(1) ->
    {k}(3) => v
    next => 5
--- after ---
a(1) ->
    0(4) = tail
    next => 5
```

Changed: the first element became a separate tree; `tail` shifted to logical
index 0.

### x_layer_get_flat

```text
x_layer_get_flat arr|obj TREE PATH OUT_VAR [NODE_ID]
```

- **Args:** expected shape (`arr` or `obj`); tree name; path; output variable
  name (indexed or associative, matching the shape); optional known node ID.
- **Reads:** one layer whose direct children are leaves or empty containers.
- **Writes:** `OUT_VAR`, cleared first. `arr` writes values at the tree array's
  logical indexes; NULL leaves are holes, so their indexes stay unset and no
  `null$X` value is written. `obj` maps keys to values and preserves value
  markers. Empty containers become their markers. A null-leaf target returns
  `X_FLAT_IS_MATCH` with an empty output.
- **Returns:** `X_FLAT_IS_MATCH`; `X_FLAT_IS_NOT_MATCH`; the reserved
  `X_FLAT_ARRAY_NULL`/`X_FLAT_ASSOC_NULL` constants (not produced by the current
  code); path errors; `X_RET_ENUM_KEY_IS_INVALID` for a missing output name.
- **Side effects:** replaces `OUT_VAR`. It does not recurse into containers.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{host}$X" "localhost" "{port}$X" "5432"
declare -A flat=()
x_layer_get_flat obj a "" flat
printf 'host=%s port=%s\n' "${flat[host]}" "${flat[port]}"
```

Output:

```text
host=localhost port=5432
```

### x_to_flat_array

```text
x_to_flat_array TREE PATH OUT_ARRAY [NODE_ID]
```

- **Args:** tree name; path to an array node; output indexed-array name;
  optional known node ID.
- **Reads:** the target array node's flat layer.
- **Writes:** `OUT_ARRAY`, cleared first, then values at the array's logical
  indexes; NULL leaves become unset holes rather than values.
- **Returns:** same constants as `x_layer_get_flat`.
- **Side effects:** replaces the output array; does not recurse.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "one" "[1]$X" "two"
declare -a vals=()
x_to_flat_array a "" vals
printf 'values=%s\n' "${vals[*]}"
```

Output:

```text
values=one two
```

### x_to_flat_assoc

```text
x_to_flat_assoc TREE PATH OUT_ASSOC [NODE_ID]
```

- **Args:** tree name; path to an object node; output associative-array name;
  optional known node ID.
- **Reads:** the target object node's flat layer.
- **Writes:** `OUT_ASSOC`, cleared first, then key/value entries.
- **Returns:** same constants as `x_layer_get_flat`.
- **Side effects:** replaces the output array; does not recurse.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{host}$X" "localhost"
declare -A flat=()
x_to_flat_assoc a "" flat
printf 'host=%s\n' "${flat[host]}"
```

Output:

```text
host=localhost
```

### x_pop_to_flat_array

```text
x_pop_to_flat_array TREE PARENT_PATH OUT_ARRAY
```

- **Args:** tree name; array parent path; output indexed-array name.
- **Reads:** the last element of the array parent as a flat array.
- **Writes:** `OUT_ARRAY`, cleared first; then deletes the element on success.
- **Returns:** the flat/path/delete constants, including `X_FLAT_IS_MATCH` and
  `X_FLAT_IS_NOT_MATCH`; the delete happens only after a successful flat read.
- **Side effects:** mutates the parent array on success.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" \
    "[0]$X" "keep" \
    "[1]$X" "$X_VALUE_NULL_ARR" \
    "[1]$X[0]$X" "x" \
    "[1]$X[1]$X" "y"
declare -a v=()
printf '%s\n' '--- before ---'
x_dump a
x_pop_to_flat_array a "" v
printf 'popped=%s\n' "${v[*]}"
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

Changed: the last element was flattened into `v` and removed from the array.

### x_pop_to_flat_assoc

```text
x_pop_to_flat_assoc TREE PARENT_PATH OUT_ASSOC
```

- **Args:** tree name; array parent path; output associative-array name.
- **Reads:** the last element of the array parent as a flat object.
- **Writes:** `OUT_ASSOC`, cleared first; then deletes the element on success.
- **Returns:** the flat/path/delete constants; the delete happens only after a
  successful flat read.
- **Side effects:** mutates the parent array on success.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" "[0]$X" "$X_VALUE_NULL_OBJ" "[0]$X{k}$X" "v"
declare -A v=()
printf '%s\n' '--- before ---'
x_dump a
x_pop_to_flat_assoc a "" v
printf 'popped k=%s\n' "${v[k]}"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2)
        {k}(3) => v
    next => 4
popped k=v
--- after ---
a(1) ->
    []\u001c
    next => 4
```

Changed: the last element was flattened into `v` and removed.

### x_shift_to_flat_array

```text
x_shift_to_flat_array TREE PARENT_PATH OUT_ARRAY
```

- **Args:** tree name; array parent path; output indexed-array name.
- **Reads:** the first element of the array parent as a flat array.
- **Writes:** `OUT_ARRAY`, cleared first; then deletes the element on success.
- **Returns:** the flat/path/delete constants; the delete happens only after a
  successful flat read.
- **Side effects:** mutates the parent array and shifts later elements on
  success.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" \
    "[0]$X" "$X_VALUE_NULL_ARR" \
    "[0]$X[0]$X" "x" \
    "[1]$X" "tail"
declare -a v=()
printf '%s\n' '--- before ---'
x_dump a
x_shift_to_flat_array a "" v
printf 'shifted=%s\n' "${v[*]}"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2)
        0(3) = x
    1(4) = tail
    next => 5
shifted=x
--- after ---
a(1) ->
    0(4) = tail
    next => 5
```

Changed: the first element was flattened into `v` and removed; `tail` shifted.

### x_shift_to_flat_assoc

```text
x_shift_to_flat_assoc TREE PARENT_PATH OUT_ASSOC
```

- **Args:** tree name; array parent path; output associative-array name.
- **Reads:** the first element of the array parent as a flat object.
- **Writes:** `OUT_ASSOC`, cleared first; then deletes the element on success.
- **Returns:** the flat/path/delete constants; the delete happens only after a
  successful flat read.
- **Side effects:** mutates the parent array and shifts later elements on
  success.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_inserts a "" \
    "[0]$X" "$X_VALUE_NULL_OBJ" \
    "[0]$X{k}$X" "v" \
    "[1]$X" "tail"
declare -A v=()
printf '%s\n' '--- before ---'
x_dump a
x_shift_to_flat_assoc a "" v
printf 'shifted k=%s\n' "${v[k]}"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2)
        {k}(3) => v
    1(4) = tail
    next => 5
shifted k=v
--- after ---
a(1) ->
    0(4) = tail
    next => 5
```

Changed: the first element was flattened into `v` and removed; `tail` shifted.

### x_flat_to_tree

```text
x_flat_to_tree TREE TARGET_PATH FLAT_ARRAY [OUT_ARRAY]
```

- **Args:** tree name; target path; name of an indexed or associative flat array;
  optional output array.
- **Reads:** the flat array.
- **Writes:** deletes the target (unless the target path contains an insertion
  token ending in `)$X`), then writes the flat children. A cleared `OUT_ARRAY`
  receives the target prefix's `node_id physical_key` pair. Empty flat data
  creates an empty object or array.
- **Returns:** `X_RET_ENUM_OK` or propagated delete/insert constants.
- **Side effects:** target replacement; associative input becomes object keys,
  indexed input becomes array indexes, and unset indexed entries become NULL
  leaves in the tree.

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

### x_push_flat

```text
x_push_flat TREE ARRAY_PATH FLAT_ARRAY [OUT_ARRAY]
```

- **Args:** tree name; array parent path; flat array name; optional output array.
- **Reads/writes:** appends the flat array as one new array element (end).
- **Writes:** tree; clears `OUT_ARRAY` and appends the new element's
  `node_id physical_key` pair.
- **Returns:** propagated path-resolution/insertion constants.
- **Side effects:** updates the tree.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
declare -a f=("a" "b")
printf '%s\n' '--- before ---'
x_dump a
x_push_flat a "" f
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    []\u001c
    next => 2
--- after ---
a(1) ->
    0(2)
        0(3) = a
        1(4) = b
    next => 5
```

Changed: the flat array became one new array element.

### x_unshift_flat

```text
x_unshift_flat TREE ARRAY_PATH FLAT_ARRAY [OUT_ARRAY]
```

- **Args:** tree name; array parent path; flat array name; optional output array.
- **Reads/writes:** inserts the flat array as one new first array element.
- **Writes:** tree; clears `OUT_ARRAY` and appends the new element's
  `node_id physical_key` pair.
- **Returns:** propagated path-resolution/insertion constants.
- **Side effects:** updates the tree; existing array indexes shift.

```bash
declare -A a=()
x_init a "$X_TYPE_ARR"
x_insert a "[0]$X" "tail"
declare -a f=("a" "b")
printf '%s\n' '--- before ---'
x_dump a
x_unshift_flat a "" f
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    0(2) = tail
    next => 3
--- after ---
a(1) ->
    0(3)
        0(4) = a
        1(5) = b
    1(2) = tail
    next => 6
```

Changed: the flat array became the new first element and `tail` shifted.

## Dump, rebuild, JSON

### x_dump

```text
x_dump TREE [PREFIX] [INDENT_WIDTH] [MASK] [FIRST_KEYS_ARRAY_NAME]
```

- **Args:** tree name; optional path; indentation width (default 4); print mask
  (default `2#111`); optional name of an indexed array of object tokens to
  print first at the selected start node. Mask bits: 1 IDs, 2 values, 4 array
  indexes, 8 sort object keys. `FIRST_KEYS_ARRAY_NAME` applies only to an
  object start node, is ignored for array nodes, skips absent tokens, and is
  not propagated to descendants.
- **Reads:** selected node and descendants.
- **Writes:** dump text to stdout; no `REPLY`.
- **Returns:** `X_RET_ENUM_OK`; path errors.
- **Side effects:** prints. Control characters are escaped, object order is
  insertion order unless bit 8 is set, and array order is preserved.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{b}$X" "2" "{a}$X" "1"
x_dump a '' 4 15
```

Output:

```text
a(1) ->
    {a}(3) => 1
    {b}(2) => 2
    next => 4
```

Mask 15 also sorted the object keys; the original insertion order was `{b}` then
`{a}`.

### x_rebuild_from_dump

```text
x_rebuild_from_dump OUT_ASSOC DUMP_STRING
```

- **Args:** output associative-array name; dump text.
- **Reads:** the dump.
- **Writes:** `OUT_ASSOC`, cleared first. The dump's `next` is ignored and
  IDs/`next` are regenerated. Escaped/multiline keys and values, empty
  containers, and arrays are supported.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_TREE_IS_INVALID` for an empty/invalid
  dump; propagated insertion constants.
- **Side effects:** replaces the output tree.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{a}$X" "1" "{b}$X" "2"
x_delete a "{a}$X"
dump=$(x_dump a)
declare -A r=()
printf '%s\n' '--- source ---'
x_dump a
x_rebuild_from_dump r "$dump"
printf '%s\n' '--- rebuilt ---'
x_dump r
```

Output:

```text
--- source ---
a(1) ->
    {b}(3) => 2
    next => 4
--- rebuilt ---
r(1) ->
    {b}(2) => 2
    next => 3
```

Changed: the rebuilt tree uses compact IDs and a compact `next`.

### x_id_rebuild

```text
x_id_rebuild OLD_TREE NEW_TREE
```

- **Args:** source tree name; distinct output associative-array name.
- **Reads:** `OLD_TREE`.
- **Writes:** `NEW_TREE`, cleared first; IDs are reassigned compactly in
  `x_walk` order after `X_ROOT_ID`, and `next` is set accordingly.
- **Returns:** `X_RET_ENUM_OK`.
- **Side effects:** not in-place. Passing the same variable for both arguments
  clears the input. The old tree is unchanged when names differ.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" "{a}$X" "1" "{b}$X" "2"
x_delete a "{a}$X"
declare -A ids=()
printf '%s\n' '--- source ---'
x_dump a
x_id_rebuild a ids
printf '%s\n' '--- rebuilt ---'
x_dump ids
```

Output:

```text
--- source ---
a(1) ->
    {b}(3) => 2
    next => 4
--- rebuilt ---
ids(1) ->
    {b}(2) => 2
    next => 3
```

Changed: IDs and `next` are compact in the new tree; the source remains
sparse.

### x_to_json

```text
x_to_json TREE [PATH]
```

- **Args:** tree name; optional path.
- **Reads:** the selected subtree.
- **Writes:** `REPLY` = JSON text, cleared first.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED`;
  `X_RET_ENUM_KEY_PARAMETER_LENGTH_EXCEEDS_LIMIT`;
  `X_RET_ENUM_TREE_NOT_HAVE_ROOT`; path errors.
- **Side effects:** none. Strings not ending in `$X` are JSON strings, values
  ending in `$X` are raw numbers, and the marker constants map to booleans,
  null, and empty containers. `gobolt` must be in `PATH` even for an empty tree.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_inserts a "" \
    "{name}$X" "Lattice" \
    "{count}$X" "42" \
    "{ratio}$X" "3.5$X" \
    "{enabled}$X" "$X_VALUE_TRUE" \
    "{missing}$X" "$X_VALUE_NULL" \
    "{items}$X" "$X_VALUE_NULL_ARR" \
    "{items}$X[0]$X" "one"
x_to_json a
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

### x_from_json

```text
x_from_json OUT_ASSOC JSON_STRING [BJSON_PATH ...]
```

- **Args:** output associative-array name; JSON text; optional gobolt bjson path
  components selecting a subtree.
- **Reads:** JSON via `gobolt`.
- **Writes:** `OUT_ASSOC`, cleared first, with a tree root that is an object or
  array. Number leaves keep a trailing `$X`; booleans/null use markers.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED`;
  `X_RET_ENUM_KEY_BJSON_TYPE_INVALID` when the selected JSON value is not an
  object or array; or the first `x_insert` failure constant. It stops at that
  first failure.
- **Side effects:** replaces the output tree.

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

### x_get_arg_limits

```text
x_get_arg_limits OUT_ASSOC [ARG_COUNT]
```

- **Args:** output associative-array name; optional argument count (default 0).
- **Reads:** system argument-limit information (`ARG_MAX`, environment size, or
  the Windows/MSYS fallback).
- **Writes:** `OUT_ASSOC`, cleared first, with `MAX_ARG_STRLEN` and `AVAILABLE`
  in bytes.
- **Returns:** `X_RET_ENUM_OK` or an error from capturing the environment.
- **Side effects:** none. Values are platform/argument-count dependent.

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

### x_search

```text
x_search ...
```

- **Args:** any (ignored).
- **Reads/writes:** nothing.
- **Returns:** `X_RET_ENUM_OK`.
- **Side effects:** none. It is a placeholder no-op; implement searches with
  `x_walk`.

```bash
declare -A a=()
x_init a "$X_TYPE_OBJ"
x_insert a "{a}$X" "1"
printf '%s\n' '--- before ---'
x_dump a
x_search a "{a}$X"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {a}(2) => 1
    next => 3
--- after ---
a(1) ->
    {a}(2) => 1
    next => 3
```

The tree is unchanged because `x_search` is a no-op.

## Important notes

```text
Paths use $X between tokens and normally end with $X.
An empty path means the root for APIs that allow it; empty key token {} is invalid.
Fast insert APIs require trusted paths and shapes.
x_id_rebuild is not in-place; use a separate output tree.
JSON requires gobolt and reports X_RET_ENUM_KEY_OTHER_TOOL_NOT_INSTALLED when missing.
x_search is a no-op placeholder.
Raw CR and NUL are not supported in Windows/Git-Bash tree data.
```

See [Node model and paths](nodes.md), [Reading and writing](write.md),
[Deletion](delete.md), [Walking and dumping](walk.md), and
[JSON and flat conversion](json.md) for the detailed behavior.

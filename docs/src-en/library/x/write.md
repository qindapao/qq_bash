# Reading and writing

In the signatures below, `TREE` is the name of a declared associative array,
`PATH` is a path string ending in `$X`, `VALUE` is a leaf string or value marker,
`OUT_ARRAY` is a caller-declared indexed array, `OUT_ASSOC` is a declared
associative array, and `OUT_VAR` is a scalar variable. Output arrays named in
the signature are normally cleared before use; `x_insert`'s optional output
array is the exception (it appends). A `REPLY` value is overwritten.

The examples below assume this setup. It defines the fixture tree `t` and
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

Output: (none; setup only). Each example below starts from a fresh `t` after
`fixture`, unless it creates its own tree.

## Read a leaf

```text
x_get_leaf TREE PATH
```

- **Args:** associative-array name; path string.
- **Reads:** the target leaf in `TREE`.
- **Writes:** `REPLY` = raw leaf value (including any marker's trailing `$X`).
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_NOTFOUND`;
  `X_RET_ENUM_KEY_IS_INVALID`; `X_RET_ENUM_KEY_OUT_OF_INDEX`;
  `X_RET_ENUM_KEY_IS_NOT_LEAF`; `X_RET_ENUM_KEY_IS_NULL`. Path-resolution
  constants come from the token parser.
- **Side effects:** none.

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

`x_get_leaf` is strict. It does not return `"{}"` or `"[]"` for an empty
container; it returns `X_RET_ENUM_KEY_IS_NOT_LEAF`. A null leaf is a leaf, so it
returns `X_RET_ENUM_OK` with `REPLY` equal to `"$X_VALUE_NULL"`. Use
`x_get_node_type` when you need the kind, and `x_get_tree` when the target may
be a container.

## Get a subtree and a node kind

```text
x_get_tree OUT_ASSOC TREE PATH [START_ID START_PREFIX]
```

- **Args:** output associative-array name; tree name; path; optional
  pre-resolved start pair (supply both or neither; ordinary callers omit them).
- **Reads:** the target node and all descendants, or the whole tree when `PATH`
  is empty.
- **Writes:** `OUT_ASSOC`, cleared to an empty array first, then filled with a
  new tree whose root has `X_ROOT_ID`. Copied child IDs and the source
  `max_index` are retained, so they can be sparse.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_LEAF`;
  `X_RET_ENUM_KEY_IS_NOTFOUND`; `X_RET_ENUM_KEY_IS_INVALID`;
  `X_RET_ENUM_KEY_OUT_OF_INDEX`; `X_RET_ENUM_KEY_IS_NULL`.
- **Side effects:** `OUT_ASSOC` is cleared even if the call fails to resolve the
  path. The source tree is not modified.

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
    max_index => 8
```

Use `x_get_leaf` for one leaf value and `x_get_tree` for a nested object or
array. `x_get_tree` does not compact IDs.

```text
x_get_node_type TREE NODE_OR_PATH [id|path]
```

- **Args:** tree name; a node ID or path; optional lookup mode. The default is
  `id`; pass `path` as the third argument to resolve a path.
- **Reads:** node metadata.
- **Writes:** nothing (no `REPLY`).
- **Returns:** the node kind in the exit status: `X_NODE_KIND_OBJ`,
  `X_NODE_KIND_ARR`, `X_NODE_KIND_OBJ_EMPTY`, `X_NODE_KIND_ARR_EMPTY`,
  `X_NODE_KIND_LEAF`, `X_NODE_KIND_LEAF_NULL`, or `X_NODE_KIND_UNKNOWN`.
- **Side effects:** none.

```bash
fixture
x_get_node_type t "{meta}$X{owner}$X" path
case $? in
    "$X_NODE_KIND_LEAF") printf 'node kind: leaf\n' ;;
    "$X_NODE_KIND_OBJ")  printf 'node kind: object\n' ;;
    *)                   printf 'other kind\n' ;;
esac
```

Output:

```text
node kind: leaf
```

See [Node kinds](nodes.md#node-kinds) for the complete list.

## Insert

```text
x_insert TREE PATH VALUE [START_ID START_PREFIX [OUT_ARRAY]]
```

- **Args:** tree name; full path; leaf value or empty-container marker; optional
  pre-resolved start node ID and physical prefix (both or neither); optional
  indexed-array name that receives appended `node_id physical_key` pairs.
- **Reads/writes:** reads and updates `TREE`.
- **Writes:** creates missing intermediate nodes, updates `TREE`, and, if
  `OUT_ARRAY` is non-empty, **appends** a `node_id`, `physical_key` pair. It
  does not clear that array.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_INVALID`;
  `X_RET_ENUM_KEY_OUT_OF_INDEX`; `X_RET_ENUM_KEY_IS_NULL`;
  `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`. Missing intermediate nodes are not
  errors; they are created.
- **Side effects:** the tree is the only data store; `REPLY` is not used.

`x_insert` is the validating insert. Its main cases are:

| Situation | Result |
|---|---|
| Missing intermediate object/array nodes | created automatically |
| Missing array positions before `[n]` | filled with null leaves |
| Null leaf on the path, followed by `{k}` or `[i]` | upgraded to object or array |
| Ordinary scalar leaf on the path, followed by a child | `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`; it cannot be descended into |
| Non-empty container as the final target | `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`; delete it first |
| Empty object/array target with a different value | `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` |
| Leaf target overwritten by a leaf | allowed; value is replaced |
| Leaf target written with an empty-container marker | converts the leaf to that empty container |

A leaf can be replaced by an empty object/array marker, but a non-empty
container cannot be replaced by a leaf or a different container. Null leaves
have the special "pass-through" behavior on a path.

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
    max_index => 3
--- after ---
a(1) ->
    {p}(2)
        {c}(3) => value
    max_index => 4
```

Changed: null leaf `{p}` became an object and gained child `{c}`.

## Arrays

An array node is ordered. Array operations use logical `[i]` paths, not
physical `<id>` tokens:

```text
[i]     access/replace position i; negative counts from the end
[n]     beyond the end extends the array, filling gaps with null leaves
(0)     insert at the head, shifting existing elements
(n)     insert at position n, shifting later elements; n is non-negative
```

```bash
declare -A b=()
x_init b "$X_TYPE_ARR"
printf '%s\n' '--- before ---'
x_dump b
x_insert b "[0]$X" "a"
x_insert b "[3]$X" "d"
x_insert b "(0)$X" "first"
x_insert b "(2)$X" "mid"
printf '%s\n' '--- after ---'
x_dump b
```

Output:

```text
--- before ---
b(1) ->
    []\u001c
    max_index => 2
--- after ---
b(1) ->
    0(6) = first
    1(2) = a
    2(7) = mid
    3(3) = null\u001c
    4(4) = null\u001c
    5(5) = d
    max_index => 8
```

Changed: `[3]` extended the array with nulls, `(0)` prepended `first`, and `(2)`
inserted `mid` with a shift. `(0)` is a real head insertion, not an assignment
to index 0. When an element is inserted or removed, later elements move to new
logical indexes; their physical IDs stay the same. Existing `[i]` indexes are
resolved at call time.

`x_array_push` appends directly to an existing array node:

```text
x_array_push TREE ARRAY_PATH VALUE
```

- **Args:** tree name; path to the array node; value or empty-container marker.
- **Reads/writes:** `TREE`.
- **Writes:** appends a new child and sets `REPLY` to its new node ID.
- **Returns:** `X_RET_ENUM_OK`; `X_RET_ENUM_KEY_IS_NOTFOUND`;
  `X_RET_ENUM_KEY_IS_INVALID`; `X_RET_ENUM_KEY_OUT_OF_INDEX`;
  `X_RET_ENUM_KEY_IS_NULL`; `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` when the target
  is not an array.
- **Example:**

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
    max_index => 2
first id=2
second id=3
--- after ---
a(1) ->
    0(2) = one
    1(3) = two
    max_index => 4
```

These wrappers add ordered push/unshift/pop/shift operations:

```text
x_push_leaf   TREE PARENT_PATH VALUE        [OUT_ARRAY]
x_push_tree   TREE PARENT_PATH SUBTREE      [OUT_ARRAY]
x_unshift_leaf TREE PARENT_PATH VALUE       [OUT_ARRAY]
x_unshift_tree TREE PARENT_PATH SUBTREE     [OUT_ARRAY]
x_pop_leaf    TREE PARENT_PATH OUT_VAR
x_pop_tree    TREE PARENT_PATH OUT_ASSOC
x_shift_leaf  TREE PARENT_PATH OUT_VAR
x_shift_tree  TREE PARENT_PATH OUT_ASSOC
```

`x_push_leaf`/`x_push_tree` and their `unshift` counterparts read the parent
path and write one new element at the end or head. Their optional output array
is cleared and receives the inserted element's `node_id physical_key` pair.
They return the underlying insert/graft constants (`X_RET_ENUM_OK`; path
errors; `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH`; and, for tree pushes, the
subtree-validation constants). `x_push_leaf` falls back to general insertion
when the parent is missing or is a null leaf, so it can create the array;
`x_push_tree` uses `x_graft`.

The `pop`/`shift` wrappers read the last/first element, write its value (for
`leaf`) or a copied subtree (for `tree`) to the output variable, and then delete
it from the array. They return `X_RET_ENUM_KEY_CHILD_CNT_IS_ZERO` when the array
is empty, `X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` for a wrong parent type,
`X_RET_ENUM_KEY_IS_INVALID` if the required output variable name is missing, and
propagate read/delete path constants. See the
[API reference](api.md#x_pop_leaf) for complete per-item examples.

The trusted batch append is:

```text
x_push_leaf_fast TREE ARRAY_NODE_ID_OR_EMPTY ARRAY_PREFIX OUT_ARRAY VALUE...
```

It resolves the node ID from `ARRAY_PREFIX` when the ID argument is empty,
appends every value as a new child of that array node, and appends
`node_id physical_key` pairs to `OUT_ARRAY` (cleared first). It does not check
that the target node is actually an array; the caller must supply a known array
node/prefix. Path-resolution constants propagate; empty-container values are
accepted as markers.

## Fast and trusted inserts

`x_insert` validates paths and container state. Two faster writers are
available when the caller already knows the shape:

```text
x_insert_dict TREE FULL_PHYSICAL_PATH VALUE [START_ID START_PREFIX]
x_insert_token_dict TREE PARENT_ID_OR_EMPTY PARENT_PREFIX TOKEN VALUE [...]
```

`x_insert_dict` walks an existing or missing **object-key** path from the root,
creating missing object nodes. It supports only `{key}` and existing `<id>`
tokens; `[i]`/`()` cause `X_RET_ENUM_KEY_IS_INVALID`. It does not upgrade null
leaves, transform a final leaf into an empty container, or verify that a parent
is an object or that the final target has no children. It writes the value at
the final path and returns `X_RET_ENUM_OK`,
`X_RET_ENUM_KEY_IS_NOTFOUND` for a missing physical `<id>`, or
`X_RET_ENUM_KEY_IS_INVALID` for an unsupported token. Use it only when the path
and parent types are already trusted:

```bash
declare -A d=()
x_init d "$X_TYPE_OBJ"
printf '%s\n' '--- before ---'
x_dump d
x_insert_dict d "{a}$X{b}$X" "1"
printf '%s\n' '--- after ---'
x_dump d
```

Output:

```text
--- before ---
d(1) ->
    {}\u001c
    max_index => 2
--- after ---
d(1) ->
    {a}(2)
        {b}(3) => 1
    max_index => 4
```

`x_insert_token_dict` writes one level of direct children. Tokens are object
keys **without** the trailing `$X`, for example `{a}`, or an existing
leaf/preallocated `<id>` token. With an empty parent-ID argument it resolves the
parent from the physical prefix; with an explicit ID it performs no validation
of the ID/prefix pairing. It returns `X_RET_ENUM_OK`,
`X_RET_ENUM_KEY_IS_NOTFOUND` for a missing parent path,
`X_RET_ENUM_KEY_IS_NULL` for an invalid prefix separator, or
`X_RET_ENUM_KEY_UP_LEV_TYPE_MISMATCH` when the auto-located parent is a leaf.
Token arguments are not validated. It does not interpret `[i]` or `()`: those
would be stored as literal object keys, so do not pass array tokens. Passing a
token with a trailing `$X` is likewise a misuse and produces malformed key data.
Do not use it to overwrite an empty-container target; it assumes the path is a
leaf or is new.

```bash
declare -A k=()
x_init k "$X_TYPE_OBJ"
x_insert k "{meta}$X" "$X_VALUE_NULL_OBJ"
printf '%s\n' '--- before ---'
x_dump k
x_insert_token_dict k "" "{meta}$X" "{role}" "admin" "{team}" "core"
printf '%s\n' '--- after ---'
x_dump k
```

Output:

```text
--- before ---
k(1) ->
    {meta}(2) => {}\u001c
    max_index => 3
--- after ---
k(1) ->
    {meta}(2)
        {role}(3) => admin
        {team}(4) => core
    max_index => 5
```

Use `x_insert` whenever a path may need type upgrades, array semantics, or
untrusted input. For the performance rationale, see
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md#choosing-an-insert-api).

## Delete

```text
x_delete TREE PATH [OUT_ARRAY]
```

- **Args:** tree name; path to remove; optional indexed-array name.
- **Reads/writes:** `TREE`; removes the node and its subtree.
- **Writes:** if `OUT_ARRAY` is non-empty, clears it and, when a node is removed,
  stores two elements: the removed node ID and its physical path. A missing
  path leaves it empty. An empty path resets the tree and returns `("1" "")`.
- **Returns:** `X_RET_ENUM_OK` for a real delete or an idempotent
  missing/out-of-range path; `X_RET_ENUM_KEY_IS_INVALID` for an invalid token;
  `X_RET_ENUM_KEY_IS_NULL` for an invalid separator.
- **Side effects:** the parent remains as an empty container if its last child
  is removed.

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
    max_index => 5
--- after ---
a(1) ->
    {b}(4) => 2
    max_index => 5
```

Changed: the `{a}` subtree was removed; `{b}` and `max_index` were not
renumbered. Deleting an absent key or an out-of-range array index is a
successful no-op. See [Deletion](delete.md) for the full rules and before/after
examples.

## Multiple inserts

```text
x_inserts TREE OUT_ARRAY_OR_EMPTY KEY1 VALUE1 KEY2 VALUE2 ...
```

`x_inserts` clears `OUT_ARRAY` when the name is non-empty and applies each
`KEY VALUE` pair with `x_insert`, in order. Each key is a full `$X`-terminated
path. It stops at the first insertion failure and returns that `x_insert`
constant; pairs already applied remain. With an empty output name it only builds
the tree.

`x_qinserts` is the shared-prefix batch form:

```text
x_qinserts TREE leaves:OUT_ARRAY  COMMON_PREFIX KEY1 VALUE1 ...
x_qinserts TREE common:OUT_ARRAY  COMMON_PREFIX KEY1 VALUE1 ...
```

The common prefix is inserted once; later pairs are written relative to the
resolved physical prefix and node ID. In `leaves` mode the output array receives
one `node_id physical_key` pair per leaf. In `common` mode it receives only the
common prefix node's pair. The output array is cleared. `x_insert` constants
propagate; a missing/unknown return mode or output spec gives
`X_RET_ENUM_KEY_IS_INVALID`. If only one value argument follows the prefix, it is
written directly at the prefix rather than treated as a key/value pair.

The common prefix may contain an array insertion token `(n)`; only the first
insertion interprets it, and later key arguments must not contain `()`.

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
    max_index => 3
leaves: <3> <{cfg}|{host}|> <4> <{cfg}|{port}|>
--- after ---
a(1) ->
    {cfg}(2)
        {host}(3) => localhost
        {port}(4) => 5432
    max_index => 5
```

Changed: the empty `{cfg}` object gained `{host}` and `{port}`; the output array
holds each leaf's node ID and physical key.

## Graft a subtree

```text
x_graft TARGET_TREE PREFIX SUBTREE_TREE [OUT_ARRAY]
```

`x_graft` copies every leaf and empty container of `SUBTREE_TREE` into
`TARGET_TREE` under `PREFIX`. The source is not modified. `OUT_ARRAY` is cleared
and, on success, receives the mount prefix's `node_id physical_key` pair; it is
**not** a per-leaf list. It returns `X_RET_ENUM_OK`, validates the source
(`X_RET_ENUM_TREE_IS_INVALID`, `X_RET_ENUM_TREE_IS_EMPTY`,
`X_RET_ENUM_TREE_NOT_HAVE_ROOT`), and propagates insertion errors. The first
insertion may create the mount point; an array insertion token in `PREFIX` is
only processed on that first insertion.

```bash
declare -A src=()
x_init src "$X_TYPE_OBJ"
x_inserts src "" "{a}$X" "1" "{b}$X{c}$X" "2"
declare -A a=()
x_init a "$X_TYPE_OBJ"
declare -a ginfo=()
printf '%s\n' '--- before ---'
x_dump a
x_graft a "{copy}$X" src ginfo
printf 'mount id=%s key=%s\n' "${ginfo[0]}" "${ginfo[1]//$X/|}"
printf '%s\n' '--- after ---'
x_dump a
```

Output:

```text
--- before ---
a(1) ->
    {}\u001c
    max_index => 2
mount id=2 key={copy}|
--- after ---
a(1) ->
    {copy}(2)
        {a}(3) => 1
        {b}(4)
            {c}(5) => 2
    max_index => 6
```

Changed: the source subtree was mounted under `{copy}`; the output pair reports
the mount node.

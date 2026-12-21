# Deletion

```text
x_delete TREE PATH [OUT_ARRAY]
```

- **Args:** tree name; path to remove (`""` resets the tree); optional
  caller-declared indexed array name.
- **Reads/writes:** `TREE`.
- **Writes:** removes the target and all descendants. If `OUT_ARRAY` is
  non-empty it is cleared first and, when a node is actually removed, receives
  two elements: the removed node ID and its physical path. A missing path leaves
  the array empty. An empty `PATH` resets the tree and returns `("1" "")`.
- **Returns:** `X_RET_ENUM_OK` for a delete or an idempotent
  missing/out-of-range delete; `X_RET_ENUM_KEY_IS_INVALID` for an invalid token;
  `X_RET_ENUM_KEY_IS_NULL` for an empty/invalid separator.
- **Side effects:** the parent remains as an empty container if its last child
  is removed. IDs and `max_index` never decrease, and deleted IDs are not reused.

```bash
declare -A t=()
x_init t "$X_TYPE_OBJ"
x_inserts t "" "{a}$X{deep}$X" "1" "{b}$X" "2"
declare -a removed=()
printf '%s\n' '--- before ---'
x_dump t
x_delete t "{a}$X" removed
printf 'removed id=%s key=%s\n' "${removed[0]}" "${removed[1]//$X/|}"
printf '%s\n' '--- after ---'
x_dump t
```

Output:

```text
--- before ---
t(1) ->
    {a}(2)
        {deep}(3) => 1
    {b}(4) => 2
    max_index => 5
removed id=2 key={a}|
--- after ---
t(1) ->
    {b}(4) => 2
    max_index => 5
```

Changed: the `{a}` subtree was removed; the output pair identifies the removed
node.

## What is removed

`x_delete` removes the target node and every node below it. It rewrites the
parent's child list and removes the child lookup entry for that node. If no
children remain, the parent stays as an empty object or array; it is not
deleted. Existing sibling IDs and logical array indexes are not renumbered.

Removing an array element by its logical index is followed by normal indexing:
if `{items}[0]` is deleted, the old `{items}[1]` becomes the new `{items}[0]`.
Its physical ID does not change.

## Missing and out-of-range paths

All of these are successful no-ops that do not modify the tree:

```text
ordinary missing key
positive array index beyond the array
negative array index whose magnitude exceeds the array length
```

The only non-success results are `X_RET_ENUM_KEY_IS_NULL` for malformed key
separator syntax and `X_RET_ENUM_KEY_IS_INVALID` for an invalid token. A missing
path is not an error; cleanup code can call `x_delete` without checking
existence first. Even on a missing path, a supplied output array is cleared, so
do not use it as a log of previous deletions.

## Resetting the root

An empty path is a legal reset:

```bash
declare -A r=()
x_init r "$X_TYPE_ARR"
x_insert r "[0]$X" "x"
printf '%s\n' '--- before ---'
x_dump r
x_delete r ""
printf '%s\n' '--- after ---'
x_dump r
```

Output:

```text
--- before ---
r(1) ->
    0(2) = x
    max_index => 3
--- after ---
r(1) ->
    []\u001c
    max_index => 2
```

Changed: the root array was kept, its children were removed, and `max_index` was
reset for an empty tree; the root ID stayed `X_ROOT_ID`.

## Removed-node list

The optional output array receives the removed node's physical path, not an
index path. This is useful for tracking IDs, but the path is internal data and
can change after an ID rebuild. The main example above prints
`removed id=2 key={a}|`. For an array element the physical path contains its
`<id>` token (for example, `{items}|<5>|`) rather than a logical `[1]` index.

The pop/shift helpers in [Reading and writing](write.md#arrays) call `x_delete`
after reading the element.

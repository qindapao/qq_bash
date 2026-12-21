# API 索引

这是一份公共 `x` API 的总览。确切的参数与返回码规则见实现注释；本页用于导航。

## 创建与校验

```text
x_init              create an empty root object/array
x_key_is_valid      check path separator placement
```

## 读取

```text
x_get_leaf          read a leaf value
x_get_tree          get a subtree
x_get_node_type     node kind (returns the kind in the exit status)
x_iter              child iteration into an indexed array
x_walk              callback walk
x_walk_dict_tree    dictionary-oriented walk
x_equals            compare two trees
```

## 写入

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

这些快速 API 执行的校验更少。在把动态路径数据传给它们之前，请阅读[读取与写入](write.md)和实现注释。

## 删除与转换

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

## 转储、重建、JSON

```text
x_dump              human-readable tree dump
x_rebuild_from_dump rebuild from the dump format
x_to_json / x_from_json   JSON via optional gobolt
x_get_arg_limits    report command-line budgets
x_id_rebuild        write a compacted copy of a tree's IDs to OUT
```

`x_search` 目前是一个空占位符；请勿依赖它。

## 重要说明

```text
Paths use $X between tokens and normally end with $X.
Empty key deletes/resets the root; ordinary missing delete is a no-op.
Raw CR and NUL are not supported in Windows/Git-Bash tree data.
```

详细行为见[删除](delete.md)、[遍历与转储](walk.md)和 [JSON 与扁平化转换](json.md)。

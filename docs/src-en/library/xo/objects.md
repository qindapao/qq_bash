# Objects and lifecycle

## Born

```bash
# Run xo_init once after all class registrations.
xo_init

xo_obj_born Enemy             # class fields copied in, then Enemy_born runs
xo_obj_born_named OBJ_boss Boss  # stable handle
```

`xo_obj_born` copies the class object's fields into a new object, registers it
in `XO_OBJ_POOL`, and calls `<Cls>_born`. The default `born` hook is a no-op.

The handle is returned in `REPLY`. It is a normal variable name, not a pointer.

## Bury

```bash
xo_obj_bury "$obj"
```

`xo_obj_bury` calls `<Cls>_retire` before freeing the object and removes it from
the pool. Retire means the object leaves the world; owned child objects should
be retired there. A missing `<Cls>_retire` is an error.

Retiring also removes object-level mixin routing, so a reused handle cannot
inherit the previous object's abilities.

## Hire and fire

```bash
xo_obj_hire Enemy             # reuse a fired body, or born if none is available
xo_obj_fire "$obj"            # retire, then keep the body in the resource market
```

`hire` pops a body from the resource market and falls back to `born` when the
market is empty. `fire` retires the object and retains the body for reuse while
the pool has room; when the class's resource limit is full, the body is
destroyed instead. `XO_RES_LIMIT[class]` controls that limit (default 512). This
is a storage optimization for hot, simple objects.

Do not reuse (fire) an object that owns other objects. Its retire function cannot
tell whether it is running inside `bury` or `fire`; reusing it would leave child
names pointing at dead objects. The game uses `hire`/`fire` only for simple
projectile classes.

## Named objects and type checks

```bash
xo_obj_born_named OBJ_boss Boss
xo_class_of OBJ_boss            # REPLY=class name
xo_is_a OBJ_boss BossBase       # inherits from BossBase?
```

Named names are useful for a single stable object. The object table remains
visible in `XO_OBJ_POOL`; there is no hidden memory manager.

## The pool is data

```bash
declare -p XO_OBJ_POOL
xo_fire_stats                   # resource-market summary
xo_fire_clear                   # clear market for tests/reset
```

The pool and market are ordinary associative arrays. This keeps debugging
straightforward, at the cost of the caller managing lifetime explicitly.

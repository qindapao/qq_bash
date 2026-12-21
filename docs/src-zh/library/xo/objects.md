# 对象与生命周期

## 创建

```bash
# Run xo_init once after all class registrations.
xo_init

xo_obj_born Enemy             # class fields copied in, then Enemy_born runs
xo_obj_born_named OBJ_boss Boss  # stable handle
```

`xo_obj_born` 将类对象的字段复制到新对象中，在 `XO_OBJ_POOL` 中注册它，并调用 `<Cls>_born`。默认的 `born` 钩子不执行任何操作。

句柄通过 `REPLY` 返回。它是一个普通变量名，而不是指针。

## 销毁

```bash
xo_obj_bury "$obj"
```

`xo_obj_bury` 在释放对象前调用 `<Cls>_retire`，并将其从对象池中移除。退役意味着对象离开世界；它拥有的子对象应在这里退役。缺少 `<Cls>_retire` 是一个错误。

退役还会移除对象级 Mixin 路由，因此被复用的句柄不会继承前一个对象的能力。

## 复用与回收

```bash
xo_obj_hire Enemy             # reuse a fired body, or born if none is available
xo_obj_fire "$obj"            # retire, then keep the body in the resource market
```

`hire` 从资源市场弹出一个实体，市场为空时回退到 `born`。`fire` 退役对象，并在对象池还有空间时保留该实体以供复用；当该类的资源上限已满时，则销毁该实体。`XO_RES_LIMIT[class]` 控制该上限（默认 512）。这是针对高频、简单对象的存储优化。

不要复用（fire）拥有其他对象的对象。它的 retire 函数无法判断自己是在 `bury` 还是 `fire` 中运行；复用它会让子对象名称指向已销毁的对象。游戏只对简单的弹丸类使用 `hire`/`fire`。

## 具名对象与类型检查

```bash
xo_obj_born_named OBJ_boss Boss
xo_class_of OBJ_boss            # REPLY=class name
xo_is_a OBJ_boss BossBase       # inherits from BossBase?
```

具名名称适用于单个稳定对象。对象表在 `XO_OBJ_POOL` 中保持可见；不存在隐藏的内存管理器。

## 对象池是数据

```bash
declare -p XO_OBJ_POOL
xo_fire_stats                   # resource-market summary
xo_fire_clear                   # clear market for tests/reset
```

对象池和资源市场是普通关联数组。这使调试保持简单，代价是调用方必须显式管理生命周期。

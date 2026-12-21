# 武器、掉落与 Boss

## 武器

槽位 1 是默认的 `.` 射击。其余四个槽位是武器拾取物：

| 拾取物 | 武器 | 持续时间 |
|---|---|---|
| `\|` | Quantum Energy Weapon | 60 秒 |
| `#` | star | 50 秒 |
| `@` | at | 40 秒 |
| `$` | dollar | 30 秒 |

拾取一种武器后，它会成为当前武器，并清除其他武器的计时。其计时结束后，恢复默认的 `.` 射击。目前每个档位各有一种武器类。玩家和敌人的子弹使用不同颜色。

## 掉落与词句

掉落物是可收集的单个字符：

```text
H    heal 3 HP (up to the plane's maximum)
b    bomb: clears enemy bullets/missiles and deals 20 damage
m    homing missiles for 45 seconds
L    extra bullet lane for 60 seconds (up to 4 extra lanes)
S    shield for 30 seconds
W    net: one upward-scanning wave
```

拾取 `b` 掉落物会增加一枚炸弹，但不超过上限。达到五枚炸弹时，再拾取一个 `b` 会立即将其引爆，而不消耗库存。`m` 会开始或刷新 45 秒的自动追踪导弹射击，大约每 10 个 tick 发射一枚，瞄准最近的敌人。触碰下落的词句即可收集并获得得分。

`L` 会增加一条额外弹道；被击中时会移除一条。`W` 会从底部启动一道向上扫描的波，清除其经过的每一行上的敌方子弹和导弹，并对每个敌人造成一次 30 点伤害。`S` 会升起护盾；护盾大小取决于飞机（见[飞机](planes.md)）。Boss 波可以剥离护盾。

`*` 火花表示命中、护盾格挡或玩家受伤。

## Boss

游戏有三个 Boss：

```text
Boss          classic boss, 180 HP, base score 5000
BossSpinner   spinning boss, 300 HP, base score 8000
SkullKing     compact boss, 600 HP, base score 20000
```

所有 Boss 都有四个伤害阶段。SkullKing 会发射五轮齐射，每轮包含一行 8 枚向下的子弹和 7 枚放射状子弹（共 15 枚），然后休息约 2.7 秒。它出现的概率约为其他每个 Boss 的三分之二。同一时间屏幕上最多只有一个 Boss。Boss 死亡时会掉落一个随机拾取物：武器、治疗、炸弹、追踪导弹、额外弹道、护盾或电网。

Boss 得分会乘以飞机的得分百分比，击杀 Boss 还会获得下方固定的 +2000 奖励。

Boss 生成时会获得一种效果，进入新的伤害阶段时还会再获得一种。它最多保留两种；达到上限后，新增效果会移除一个较早的随机效果。部分效果会自行到期。每次阶段转换时，Boss 会无敌 3 秒并变为青色。可能的效果包括无敌、自愈、追踪导弹、扫描红波，以及对玩家的减速效果。生效中的效果会以简短标签显示在 Boss 的 HP 行上。

## 清场与 Boss 奖励

清空场上敌人时，若至少 30 秒没有敌人从底部逃出，就会显示 `YOU ARE AN ACE FIGHTER PILOT! +1000`。王牌奖励有 60 秒冷却，且显示期间不能叠加。击杀 Boss 会显示 `<BOSS NAME> WAS KILLED BY YOU! +2000`。两者都会显示大型 ASCII 艺术字 `EXCELLENT!` 覆盖层。这些奖励是固定的，不会被 Hornet 的得分倍率削减。

# strafe_bash

`strafe_bash` 是一款 ASCII 弹幕射击游戏：节奏明快，你操控飞机、躲避大量子弹并自动射击。它使用 Bash 编写。游戏讲究走位、时机把握、飞机选择，以及在 Boss 战中存活。

![strafe_bash 游戏画面](../../images/strafe_bash.gif)

## 试试 strafe_bash

```bash
cd /path/to/qq_bash
./src/strafe_bash/strafe_bash.sh
./src/strafe_bash/strafe_bash.sh -t light
./src/strafe_bash/strafe_bash.sh -h
```

默认主题为 `auto`；`-t` 可选择 `dark`、`light` 或 `auto`。运行脚本时加上 `-h` 可查看所有选项和操作方式。游戏需要真实终端；建议使用支持 UTF-8 的终端来显示画面字符。

## 基础操作

```text
1-4        choose a plane on the title screen
Enter/Space start with the selected plane
L          load a save while paused, or from the title screen when a save exists
WASD/HJKL  move
Y/U/B/N    diagonal movement
SPACE      use a bomb, after picking up one
P          pause or resume
Q          quit
S          save while paused
```

游戏结束时，按 Enter 重试，按 Q 退出。移动鼠标可移动飞机；按住左键拖动也能移动，右键使用持有的炸弹。指针绘制在飞机下方两格处。游戏进行中启用鼠标捕获，暂停时释放，因此暂停时可以选中终端文本。

## 演示

![strafe_bash 飞机选择](../../images/demos/strafe-plane-select.gif)

![strafe_bash Boss 阶段](../../images/demos/strafe-boss-phase.gif)

## 手册

- [操作与鼠标](controls.md)
- [飞机](planes.md)
- [武器、掉落与 Boss](gameplay.md)
- [存档与读取](save.md)
- [终端与兼容性说明](terminal.md)

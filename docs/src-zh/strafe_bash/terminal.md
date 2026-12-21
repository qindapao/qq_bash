# 终端与兼容性说明

## 主题与选项

```bash
./src/strafe_bash/strafe_bash.sh -t light
./src/strafe_bash/strafe_bash.sh --theme dark
./src/strafe_bash/strafe_bash.sh -h
```

默认的 `auto` 主题遵循 `COLORFGBG`；若没有该变量，`auto` 使用深色调色板。`-h` 会列出当前选项、操作方式、掉落物、武器和作者。

`-d/--debug` 启用类和 Mixin 注册校验。环境变量与选项对应：`STRAFE_THEME`、`STRAFE_DEBUG`、`STRAFE_INPUT_POLL` 和 `STRAFE_ERRLOG`。

## 终端要求

- 支持 ANSI 颜色的真实终端。
- 建议使用支持 UTF-8 的终端来显示画面字符；不要求 UTF-8 locale。
- 已测试的环境包括 Mintty、MSYS2、Git Bash 和 Linux 终端。
- 普通 Windows 控制台无法报告鼠标输入；键盘操作仍然可用。
- WindTerm 可能报告鼠标点击，但无法报告连续移动；点击移动仍然可用。

游戏使用备用屏幕接管整个终端，并在退出时恢复之前的终端内容。游戏进行中启用鼠标捕获，暂停时释放，因此暂停时可以选中终端文本。游戏结束和退出时鼠标捕获也会关闭。

## 运行时错误

运行时错误会写入：

```text
$STRAFE_ERRLOG
```

默认值为 `${TMPDIR:-/tmp}/strafe_bash.err`（通常是 `/tmp/strafe_bash.err`）。每次启动都会截断日志，因此其中只包含当前这次运行的内容。退出时，最后几行会打印在普通屏幕上。

## 时序

推荐使用 Bash 5+。Bash 4.4 的回退计时较慢，但仍然可以游玩。

# 寄存器与剪贴板

寄存器是用于保存单个字符串的命名容器。Lattice 有三个：

```text
WB_A    寄存器 A
WB_B    寄存器 B
WB_C    寄存器 C
```

寄存器不是环境变量。它们不在 `env.conf` 中设置；而是在 Lattice 运行期间通过按键填充。命令通过 `{{WB_A}}`、`{{WB_B}}` 和 `{{WB_C}}` 读取它们。

## 值的来源

| 已有内容 | 按键 | 位置 |
|---|---|---|
| 文件树中选中的文件或目录 | 先按 `@`，再按 `a`、`b` 或 `c` | 文件树窗格 |
| 已在系统剪贴板上的路径或值 | 先按 `Ctrl-b`，再按 `a`、`b` 或 `c` | 任意窗格 |
| 希望先放到剪贴板上的路径 | 按 `y`，之后按 `Ctrl-b a/b/c` | 先文件树，再任意窗格 |

### 直接从文件树填充

1. 将文件树光标移到文件或目录。
2. 按下并松开 `@`。状态栏会要求输入 `a`、`b` 或 `c`。
3. 按 `a` 填充寄存器 A，按 `b` 填充 B，按 `c` 填充 C。

所选**完整路径**会存入该寄存器。文件树必须具有焦点。

```text
选中 src/bashlib/x.sh     @，然后 a     WB_A = /absolute/path/to/qq_bash/src/bashlib/x.sh
选中 src/bashlib/xo.sh    @，然后 b     WB_B = /absolute/path/to/qq_bash/src/bashlib/xo.sh
```

### 从系统剪贴板填充

1. 将文本放入系统剪贴板。在文件树中，`y` 会将所选路径复制到剪贴板；在其他应用程序中，按常规方式复制文本。
2. 按下并松开 `Ctrl-b`，然后按 `a`、`b` 或 `c`。该绑定在 tmux 服务器上的任意窗格或会话中均有效。

```text
复制 /path/to/qq_bash/src/bashlib/x.sh   Ctrl-b a   WB_A = /path/to/qq_bash/src/bashlib/x.sh
复制 /path/to/qq_bash/src/bashlib/xo.sh  Ctrl-b b   WB_B = /path/to/qq_bash/src/bashlib/xo.sh
```

`Ctrl-b a/b/c` 读取的是**系统剪贴板**，而不是执行器中的当前行或文件树中选中的行。要使用只出现在执行器某一行上的路径，请先将该文本复制到系统剪贴板，再按 `Ctrl-b a/b/c`。

Lattice 在整个服务器范围内绑定 `Ctrl-b c`。只要该绑定存在，它就会覆盖该 tmux 服务器上每个会话通常用于新建窗口的绑定，而不仅限于执行器内。恢复方法请参阅 [tmux 集成](tmux.md)。

如果剪贴板为空，寄存器也会变为空。如果读取剪贴板失败，命令会退出，并保留寄存器原来的值不变。

## 验证与预览

`Ctrl-b v` 只刷新状态区域中的剪贴板预览。A/B/C 显示的是已保存寄存器文件中的内容。预览值超过十个字符时，只显示最后十个字符，并在前面加上 `...`。

寄存器保存完整值，尽管状态预览很短。它们保存在状态目录中，文件如下：

```text
wb-register-A
wb-register-B
wb-register-C
```

因此，在覆盖它们之前，它们会在 Lattice 重启后保留下来。没有单独的“清除寄存器”按键；填入新值即可替换它。命令历史记录也会保存完全展开后的命令，因此敏感的寄存器值可能出现在历史记录中。

## 在命令中使用寄存器

```bash
lattice_command 'diff A B' 'dir' 'pane' 'diff -u {{WB_A}} {{WB_B}}'
lattice_command 'diff3 A B C' 'dir' 'pane' 'diff3 {{WB_A}} {{WB_B}} {{WB_C}}'
```

填充 A 和 B 后：

1. 打开命令面板。
2. 选择 `diff A B`。该命令定义在可选的 `commands.user.example.conf` 中；如果命令面板中没有显示，请先将其添加到 `commands.user.conf`。
3. 命令会立即使用这两个已保存的完整路径。

## 剪贴板占位符

`{{WB_CLIP}}` 与寄存器不同。它在生成命令时读取当前系统剪贴板，而不会将剪贴板内容复制到寄存器。

```text
{{WB_CLIP}}    当前系统剪贴板；按需读取
{{WB_A}}       已保存的寄存器 A
```

剪贴板预览缓存是 `wb-clip`。它只保存简短预览；`{{WB_CLIP}}` 会按需读取完整剪贴板。将相同文本复制到剪贴板并按 `Ctrl-b v` 只会刷新该预览，不会更改 A、B 或 C。

## 完整示例

1. 在文件树中选中 `src/bashlib/x.sh`，然后按 `@a`。
2. 仍在文件树中选中 `src/bashlib/xo.sh`，然后按 `@b`。
3. 按 `:` 打开命令面板，然后运行 `diff A B`。

生成的命令为：

```text
diff -u /absolute/path/to/qq_bash/src/bashlib/x.sh /absolute/path/to/qq_bash/src/bashlib/xo.sh
```

如果路径已经在剪贴板上，可以在任意窗格中改用 `Ctrl-b a` 和 `Ctrl-b b` 填充相同的寄存器。

## 安全边界

寄存器和剪贴板的值是运行时数据，不是设置。不要将它们放入 `env.conf`。不要在命令模板中使用 `$WB_A`、`$WB_B`、`$WB_C` 或 `$WB_CLIP`；请使用上面展示的花括号形式，以便 Lattice 正确为其加引号。

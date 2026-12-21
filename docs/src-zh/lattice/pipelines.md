# 管道骨架

管道用 `|` 连接命令：

```bash
find . -type f | grep -n 'x' | sort
```

Lattice 发送的是 shell 文本，因此管道就是普通的 Bash。请使用执行器提示符中显示的目录；下面的示例使用 `find .`，因此不依赖特定项目根目录。Lattice 的实用功能是**仅插入管道骨架**：它粘贴一个管道片段而不按 Enter，这样你可以先补全并检查管道。

## 内置片段

`config/commands.conf` 内置以下仅插入命令：

| 命令 | 插入 | 用途 |
|---|---|---|
| `@pipe` | `| ` | 任意自定义过滤器 |
| `@grep` | `| grep -n ` | 搜索前一个输出 |
| `@awk` | `| awk ` | 选择字段 |
| `@sort` | `| sort ` | 排序输出 |
| `@uniq` | `| uniq -c ` | 统计相邻的相同行 |
| `@xargs` | `| xargs ` | 把参数传给另一个命令 |
| `@jq` | `| jq ` | 过滤 JSON；需要安装 `jq` |

可选的用户示例还添加了 `@ssh`，它是另一个骨架，但不是管道片段。所有示例见[命令类型与示例](builtin-commands.md)。

## 工作流程

1. 在执行器中输入管道的**左侧部分**，例如：

   ```text
   find . -type f
   ```

   暂时不要按 Enter。

2. 把焦点从执行器移到 Lattice TUI：

   ```text
   Ctrl-b，然后左方向键
   ```

   执行器中的行保持不变。

3. 用 `:` 打开命令面板。

4. 选择 `@grep`；Lattice 会粘贴 `| grep -n ` 并把焦点交回执行器。

5. 输入过滤器的其余部分，例如 `'x'`。

6. 在执行器中按 Enter。

完成的命令是：

```bash
find . -type f | grep -n 'x'
```

当需要未内置的过滤器时，使用 `@pipe`。例如，在输入 `find . -type f` 后，插入 `@pipe`，然后输入：

```text
head -20
```

结果是：

```bash
find . -type f | head -20
```

你可以串联这些片段。在执行器行中已有 `find . -type f` 时，插入 `@grep`，输入 `'x'`，插入 `@sort`，然后按 Enter。结果是：

```bash
find . -type f | grep -n 'x' | sort
```

## 为什么是仅插入

插入片段时命令不会执行。你可以在按 Enter 前检查完整的管道、修正缺失的引号或添加另一个阶段。这是交互式 shell 操作预期的安全模型。

- 使用 `@pipe` 或某个特定过滤器；不要意外拼出两个开头的管道符。
- `@uniq -c` 统计相邻相同行的连续段。当顺序无关紧要时，先排序。
- `@jq` 需要在 `PATH` 中有 `jq` 程序。
- 按 Enter 前先阅读完成的命令行。

如何定义自己的骨架见[定义命令](commands.md)。一般的仅插入行为见[命令面板](palette.md)。

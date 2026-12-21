# 测试

从仓库根目录运行测试套件：

```bash
./test.sh
```

默认情况下，测试套件会打印实时输出，且不创建报告文件。使用 `-r` 保存一个自动命名的 `test_report_<timestamp>.txt`：

```bash
./test.sh -r
```

常用选项：

```text
-b, --bash PATH    使用指定的 Bash 解释器运行测试
-v, --exclude DIR  排除 test/ 下的某个目录
-r, --report       保存报告
-h, --help         显示帮助
```

Bash 5.3+ 的性能测试在较旧的 Bash 上会自动跳过。JSON 测试需要匹配的 `gobolt`；它们覆盖 gjson、sjson 和 pretty 输出，包括带引号的键。

## 测试套件覆盖的内容

```text
库单元测试
x 树及删除边界情况
xo 类、对象、Mixin、方法分派
strafe_bash 游戏规则和渲染辅助函数
Bash 能力测试
```

失败的测试会打印其失败函数名。你不需要为测试套件设置任何环境变量。要调查单个脚本，请从其所在目录运行：

```bash
cd test/bashlib
bash test_x.sh
```

### Bash 4.4 兼容性

测试套件和游戏支持 Bash 4.4.23 作为兼容性下限，但当前性能目标是 Bash 5+。仅涉及性能的探测可能会跳过较旧的 shell。游戏会检测到缺少 `EPOCHREALTIME`，并在 4.4 上使用较慢的回退方案。

当前测试基线和特定环境的注意事项见 [`HANDOFF.md`](https://github.com/qindapao/qq_bash/blob/main/HANDOFF.md)。

# 开发

用户指南有意解释行为，而不是每一处实现取舍。更深入的材料位于仓库中：

- [`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md)——架构、对象/树契约、渲染、性能以及终端相关说明
- [`CONSTITUTION.md`](https://github.com/qindapao/qq_bash/blob/main/CONSTITUTION.md)——项目规则与约定
- [`TODO.txt`](https://github.com/qindapao/qq_bash/blob/main/TODO.txt)——进行中的工作和推迟的清理
- [`HANDOFF.md`](https://github.com/qindapao/qq_bash/blob/main/HANDOFF.md)——环境与会话交接说明

## 构建与测试

仓库提供的是 Bash 脚本。运行测试：

```bash
./test.sh
```

生成报告：

```bash
./test.sh -r
```

该库要求 Bash 4.4.23 或更高版本；Bash 5+ 是性能目标。可选的 `gobolt` 命令仅在 JSON 互操作及其测试中需要。

## 文档构建

本站点使用 mdBook 构建为两本地位平级的书：英文位于 `en/`，中文位于 `zh/`：

构建输出为 `docs/en/` 和 `docs/zh/`，两者都被 Git 忽略。图片只保存在
`docs/images/` 一处，由两种语言共享。

直接构建并打开一种语言：

```bash
mdbook build docs/config/en --open
mdbook build docs/config/zh --open
```

两种语言都构建后，用浏览器打开 `docs/index.html`，默认进入英文文档。每个页面顶部都有
`English | 简体中文` 切换。

`mdbook serve` 只服务一本书，并且不会包含这种目录结构下的共享
`docs/images/`；请使用上面的构建并打开命令。

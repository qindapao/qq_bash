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

```bash
bash docs/build.sh
```

构建输出为 `docs/en/` 和 `docs/zh/`，两者都被 Git 忽略。图片只保存在
`docs/images/` 一处，由两种语言共享。搜索索引在书籍构建之后由 Pagefind 单独生成：

```bash
npx --yes pagefind@1.6.0 --site docs
```

搜索包写入 `docs/pagefind/`。这一步需要 Node 与 `npx`；GitHub Pages workflow 会在 `docs/build.sh` 之后运行它。

要在本地预览并搜索：

```bash
bash docs/serve.sh
```

直接构建并打开一种语言：

```bash
mdbook build docs/config/en --open
mdbook build docs/config/zh --open
```

这些直接的 mdBook 命令只生成书籍 HTML，不会生成 Pagefind 搜索包。本地需要搜索预览时使用 `bash docs/serve.sh`。

两种语言都构建后，用浏览器打开 `docs/index.html`，默认进入英文文档。每个页面顶部都有
`English | 简体中文` 切换。Pagefind 需要 HTTP 站点，因此直接通过文件路径打开 `docs/index.html` 时搜索不会运行。

`mdbook serve` 只服务一本书，并且不会包含这种目录结构下的共享
`docs/images/`；完整本地预览请使用 `bash docs/serve.sh`。

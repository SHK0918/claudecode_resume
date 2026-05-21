# ccr — Claude Code 历史会话选择器

在终端里通过 `fzf` 挑选 Claude Code 历史会话，**实时显示完整对话内容**，回车一键恢复。

## 解决什么问题

Claude Code 内置的 `/resume` 选择器只显示每个会话的"首句话"，但首句往往是「帮我看下这个文件」「这个 bug 怎么改」这种通用开场，看不出是哪个会话。

`ccr` 用 `fzf` 的预览窗口，光标停在哪条上面，右侧立刻显示那条会话的完整对话（自动过滤工具调用和 thinking 块），让你**靠真实内容**而不是首句去识别。

```
┌─────────────────────────────────┬─────────────────────────────────────────┐
│ > 05-20 22:55  9e32ca0a  fix t..│ === 9e32ca0a-cce9-... | 05-20 22:55 === │
│   05-20 15:56  0344d076  改 tcv..│  [user] 我有个问题,通过 /rewind 查看历史│
│   05-20 14:42  4db90b7d  router │  [asst] 老板好。关于 /rewind 找不准...  │
│   05-19 21:17  8c2f3a4e  路由 5..│  [user] 用 /resume 在 UI 里也不好找... │
│   ...                            │  ...（继续往下滚预览）                  │
└─────────────────────────────────┴─────────────────────────────────────────┘
  ↑/↓ 切换 · Enter 恢复 · / 模糊搜索 · Ctrl-/ 切换预览位置
```

## 安装

### 标准安装

```bash
git clone git@gitlab.qima-inc.com:sunhaokai/claude-code-resume.git
cd claude-code-resume
./install.sh
```

安装脚本会：

1. 检查依赖 `jq` 和 `fzf`，缺失时询问用 `brew` 安装
2. 把 `bin/ccr` 复制到 `~/.claude/bin/ccr`
3. 把 `~/.claude/bin` 追加到 `~/.zshrc` 的 PATH（幂等，重复执行不会重复写）

完成后 **新开一个终端**（或 `source ~/.zshrc`）即可使用 `ccr` 命令。

### 镜像模式（网络无法访问 GitHub/Homebrew）

公司内网或 GitHub 访问受限时，`brew install fzf` 可能因为 ghcr.io 拉不动而失败。这种情况用：

```bash
./install.sh --mirror
```

会从 `gh-proxy.com` 镜像下载 fzf 二进制到 `~/.claude/bin/fzf`，不走 brew。

> 注：`jq` 不在镜像范围内（macOS 自带，且 `xcode-select --install` 也带）。如果你确实没有 `jq`，请单独 `brew install jq`。

## 依赖

| 工具 | 用途 | 安装 |
|---|---|---|
| [`fzf`](https://github.com/junegunn/fzf) | 交互式列表 + 预览面板 | `brew install fzf` 或 `./install.sh --mirror` |
| [`jq`](https://jqlang.github.io/jq/) | 解析 JSONL 对话记录 | `brew install jq`（macOS 通常已自带） |
| [`claude`](https://docs.claude.com/en/docs/claude-code/overview) | Claude Code CLI | 参考官方文档 |

## 用法

在**任意项目目录**下运行：

```bash
ccr
```

弹出 fzf 选择器后：

| 操作 | 说明 |
|---|---|
| `↑` / `↓` | 上下切换会话（右侧预览实时更新） |
| 输入文字 | 模糊搜索（在时间/UUID/首句三列里匹配） |
| `Enter` | 恢复选中会话 |
| `Ctrl-/` | 把预览面板从右侧切到下方 |
| `Esc` / `Ctrl-C` | 取消并退出 |

## 工作原理

Claude Code 把每个会话以 `<uuid>.jsonl` 形式存到本地，按"项目目录的斜杠转横杠"分文件夹：

```
~/.claude/projects/<slugified-cwd>/<session-uuid>.jsonl
```

例如当前目录是 `/Users/foo/projects/bar`，对应的会话目录就是：

```
~/.claude/projects/-Users-foo-projects-bar/
```

`ccr` 做的事很简单：

1. 把当前 `pwd` 按上述规则 slugify
2. 列出该目录所有 `*.jsonl`，按修改时间倒序
3. 抽出每个会话的第一条用户消息作为列表标题
4. 在 `fzf` 预览栏里调 `jq` 实时渲染选中会话的完整对话
5. 选中后执行 `claude --resume <uuid>`

## 注意事项

- 必须在**项目根目录**下运行 `ccr`，否则会提示 "当前目录无历史会话"。Claude Code 把会话按 pwd 分组，跨目录看不到对方的会话。
- 必须在**真正的终端**（iTerm / Terminal.app / Warp 等）里运行，**不要**在已经打开的 Claude Code 会话内用 `!ccr` 调起——内嵌 shell 不是完整 PTY，fzf 渲染会异常，且 `exec claude --resume` 无法切换外层会话。
- 历史会话数 < 几百个时性能没问题；超过 1000 个会话时启动会有点慢（每次都全量 `jq` 解析），后续可加缓存。

## 卸载

```bash
rm ~/.claude/bin/ccr
# 然后手动从 ~/.zshrc 删掉 "ccr: Claude Code 历史会话选择器" 那两行
```

## License

MIT，详见 `LICENSE`。

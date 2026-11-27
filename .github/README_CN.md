<h4 align="right"><a href="README.md">English</a> | <strong>简体中文</strong></h4>

# dotfiles

这套完整配置只支持 Apple Silicon Mac。日常使用的 Claude Code、Codex 和 Pi 共用大部分 instructions 和 skills，多台 Mac 之间由 [chezmoi](https://www.chezmoi.io/) 保持同步。

## 如何使用

每个 skill 都能单独使用。只需要其中一个时，从 [`dot_agents/skills/`](../dot_agents/skills/) 把对应目录复制到自己 agent 的 skills 目录即可。整套配置用到了我的 YubiKey 和 Maskey 条目。如果想安装，先[按英文安装指南在自己的 fork 里调整加密文件和凭据配置](SETUP.md#adapt-it)。

## 主要内容

### 共享的 instructions

三个 agent [共用一套全局 instructions（英文设计说明）](CONCEPTS.md#shared-agent-instructions)，Markdown 片段按主题放在 [`.chezmoitemplates/agents/`](../.chezmoitemplates/agents/)。chezmoi 用它们生成 `~/.claude/CLAUDE.md`、`~/.codex/AGENTS.md` 和 `~/.pi/agent/AGENTS.md`，其中针对 Claude Code 还加了几条有关它自身工具的规则，比如 LSP、WebFetch 和 sandbox。一处修改，所有 agent 同时生效。

### 共享的 skills

skill 覆盖 commit、code review、code cleanup、PR 描述、review comment 和 skill 编写等场景，所有 agent 都从 `~/.agents/skills` 加载。如果改了 skill 的触发条件或输出，发布前会让新旧版本在相同任务上做 [A/B 对比](../dot_agents/skills/write-skill/references/evaluation.md)。

### agent-guard 与 sandbox

[agent-guard](https://github.com/Entwining/agent-guard) 会拦截扫描整个 home 目录、读取已知凭据路径等操作，并告诉 agent 可以改用什么命令。[三个 agent 都用它检查 shell 调用](CONCEPTS.md#agent-guard)。Claude Code 和 Pi 也用它检查文件工具的调用。三者的命令 sandbox 共用[允许访问的域名和 Unix socket 列表](../.chezmoitemplates/sandbox/)。

### Credentials 不进仓库

API key 存在 [Maskey](https://github.com/Entwining/maskey) 的 `icloud` store 里，底层是 iCloud Keychain。命令运行时才通过环境变量拿到 key。带有私人信息的文件（比如 SSH config 的一部分）[加密](CONCEPTS.md#identity-and-encrypted-data)后提交，只有我的 YubiKey 能解密。

### 在 Rex 里做 agent orchestration

我用 [Rex](https://www.superlogical.com/rex) 的 pane 和 [Rexume](https://github.com/Entwining/rexume) 来协调多个 agent。orchestrator 可以把 review、调研或实现交给其他 agent 当 worker，比如让 Codex review Claude Code 的改动。每个 worker 都是独立 pane 里完整的 CLI 会话，需要时可以直接接手。orchestrator 不必守着 worker：任务完成后，Rexume 会保存结果并通知它。Rex server 重启后，Rexume 会把每个 pane 里的对话重新打开：被打断的 turn 继续执行，模型、effort 和权限模式保持不变。[`setup-rex`](../dot_local/bin/executable_setup-rex) 负责安装 Rex 和 Rexume 的 skill，Rex 的设置和 hook 由这个仓库[统一管理](CONCEPTS.md#rex-integration)。

### 一条命令配置好新设备

[新机安装命令](SETUP.md#set-up-a-new-mac)会部署 dotfiles，包括 agent 共用的 instructions 和 skills，也会安装 Homebrew 包、App Store 里的 App 和 coding agent。中途需要登录账号、输入 `sudo` 密码，解密文件时还要插上 YubiKey 输入 PIN。如果使用 Rex，还需要单独安装 App 并运行 `setup-rex`。

## 注意事项

同步 dotfiles 时，chezmoi 不会逐个检查工具是否还在。例如，手动删掉 Pi 后，需要[重新运行安装脚本](SETUP.md#rerun-a-setup-script)才能装回来。旧 Mac 上不再使用的配置不会自动删除，需要[自己检查后清理](SETUP.md#update-an-existing-mac)。App 的运行状态和登录信息由 [App 自己管理](CONCEPTS.md#configuration-ownership)。各个工具按[各自的渠道](CONCEPTS.md#package-and-tool-ownership)更新，不统一锁定版本。

## 参与贡献

修改前请先阅读 [`AGENTS.md`](../AGENTS.md)。欢迎提 [issue](https://github.com/liby/dotfiles/issues/new) 或 [pull request](https://github.com/liby/dotfiles/pulls)。

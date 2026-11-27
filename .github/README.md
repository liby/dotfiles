<h4 align="right"><strong>English</strong> | <a href="README_CN.md">简体中文</a></h4>

# dotfiles

My coding-agent setup supports Apple Silicon Macs only. Claude Code, Codex and Pi share most of their instructions and skills. [chezmoi](https://www.chezmoi.io/) keeps it in sync across my Macs.

## Use it

Each [skill in this repository](../dot_agents/skills/) works on its own. To use one, copy its directory into your agent's skills directory. The full setup depends on my YubiKey and Maskey entries. Before installing it, [adapt the encrypted files and credential settings in your fork](SETUP.md#adapt-it).

## What's inside

### Shared instructions

The [global instructions](CONCEPTS.md#shared-agent-instructions) are short Markdown sections in [`.chezmoitemplates/agents/`](../.chezmoitemplates/agents/). chezmoi builds `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md` and `~/.pi/agent/AGENTS.md` from them. Claude Code's copy adds rules for its own tools, such as LSP, WebFetch and its sandbox. Change a shared rule once and every agent gets it.

### Shared skills

The skills cover workflows such as commits, code review, cleanup, PR descriptions and review comments, and writing skills. Every agent loads them from `~/.agents/skills`. When a change affects a skill's trigger or output, I [test both versions on the same tasks](../dot_agents/skills/write-skill/references/evaluation.md) before release.

### agent-guard and sandboxes

[agent-guard](https://github.com/Entwining/agent-guard) blocks home-directory scans and reads of known credential paths. It suggests an alternative when it blocks a call. [All three agents run the guard on shell calls](CONCEPTS.md#agent-guard). Claude Code and Pi also run it on file tools. All three command sandboxes use [shared lists of allowed domains and Unix sockets](../.chezmoitemplates/sandbox/).

### Credentials stay out of the repository

API keys live in [Maskey](https://github.com/Entwining/maskey), whose `icloud` store keeps them in iCloud Keychain. A command receives its key as an environment variable when it runs. Files with private details, such as part of the SSH config, are committed [encrypted](CONCEPTS.md#identity-and-encrypted-data), and only my YubiKey can decrypt them.

### Agent orchestration in Rex

I use [Rex](https://www.superlogical.com/rex) panes and [Rexume](https://github.com/Entwining/rexume) for multi-agent work. An orchestrator can hand review, research, or implementation to other agents as workers, such as Codex reviewing a Claude Code change. Each worker is a full CLI session in its own pane that you can step into. The orchestrator does not have to wait on its workers: Rexume saves each result and notifies it when a worker finishes. When the Rex server restarts, Rexume reopens the conversation in every pane: an interrupted turn continues, and the model, effort, and permission mode stay as they were. [`setup-rex`](../dot_local/bin/executable_setup-rex) installs the skills for Rex and Rexume, and this repository [manages Rex's settings and hooks](CONCEPTS.md#rex-integration).

### A new Mac in one command

The [chezmoi setup command](SETUP.md#set-up-a-new-mac) deploys the dotfiles, including the agents' shared instructions and skills. It also installs Homebrew packages, App Store apps and the coding agents. Setup asks for sign-ins, `sudo` and the YubiKey's PIN to decrypt files. If you use Rex, install the app separately and run `setup-rex`.

## What it does not do

Syncing dotfiles does not check that every tool is still installed. For example, if you remove Pi, [rerun its installer](SETUP.md#rerun-a-setup-script) to restore it. Old Macs keep retired configuration until you [review and remove it](SETUP.md#update-an-existing-mac). [Apps keep their own runtime state and sign-ins](CONCEPTS.md#configuration-ownership). Tools follow [their own update channels](CONCEPTS.md#package-and-tool-ownership) instead of one pinned snapshot.

## Contributing

Read [`AGENTS.md`](../AGENTS.md) before changing anything. Open an [issue](https://github.com/liby/dotfiles/issues/new) or a [pull request](https://github.com/liby/dotfiles/pulls).

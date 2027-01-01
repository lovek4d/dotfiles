# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Zsh dotfiles for macOS and Ubuntu. Sourced via `source $HOME/dev/dotfiles/zshrc/init.zsh` in `~/.zshrc`.

## Structure

`zshrc/init.zsh` is the entrypoint, with a module per domain beside it. What the files don't say themselves:

- `zshrc/local/*.zsh` — machine-specific extensions (gitignored, not tracked).
- `configs/claude-permissions.json` — `cinit` merges it into `~/.claude/settings.json` and removes only the entries its `retired` lists name, so an entry dropped from `allow` or `deny` goes there too.
- `configs/agents/skills/*/SKILL.md` — hand-authored agent skills; `cinit` symlinks each into both `~/.claude/skills/` and `~/.codex/skills/` (npx-managed skills in `~/.agents/skills/` are left untouched).

## Conventions

- **Help functions as passthroughs**: `g`, `tm`, `ts`, `c`, `co`, `d`, `v`, `s`, `z` print help when called with no args, otherwise delegate to the underlying tool (e.g., `g log` → `git log`). Each domain's help text is the canonical alias reference.
- **fzf pattern**: Functions that accept an optional argument use it directly if given, otherwise pipe a list into `__pick` (e.g., `gsw`, `tms`, `gdb`, `dlog`). Never call `__fzf` directly — `__pick` owns the empty/cancelled contract, returning non-zero so callers can `|| return 1`.
- **Testing**: `tests/run.zsh`. Modules invoke external tools as a bare command word — that word is the seam. `stub git` shadows it with a recording function; assert with `assert_called`. Avoid `xargs` in module code: it spawns a new process, so stubs do not apply and tests hit the real binary. Why: `docs/adr/2026-12-30-1625-command-seam.md`.
- **`__git_default_branch()`**: Auto-detects `main` vs `master` — used by `gmm`, `gdm`, `gswm`.
- **Platform abstraction**: Use `clipcopy`/`clippaste` instead of `pbcopy`/`pbpaste`, and `__notify` instead of `osascript`. Platform helpers live in `zshrc/platform.zsh`.
- **Zoxide navigation**: `j`/`ji` for directory jumping (uses `--cmd j` to avoid conflict with `z` help function).

## Claude Rules

- To update global Claude Code rules, edit `configs/AGENTS.md` — **never** edit `~/.claude/CLAUDE.md` directly (it is a symlink to this file).

## Setup

`zinit` bootstraps a new machine. Agent settings and skills are separate: run `ainit`.

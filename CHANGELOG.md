# Changelog

## v1.0.0 (2026-12-07)

First public release.

- `git pushdiff [base-ref] [vscode|intellij] [--plan]`: red/green diff of `<base>...HEAD`.
  Base: the argument, else the upstream, else origin's main branch for a never-pushed branch
  (a stale origin/HEAD falls back to origin/main or origin/master); a base with no shared history
  is an error, not "nothing to show".
- Viewers: VS Code or IntelliJ on Windows (chosen from the repo: a remote URL containing
  `bitbucket` or a Maven/Gradle build file means IntelliJ; `diff.tool`, repo or global, pins it);
  delta (or plain `git diff`) on WSL/Linux.
- `--plan`: a stable plan line describing the compare, optional `pushdiff: note:` and
  `pushdiff: nothing to show` lines, exit codes 0/1/2.
- Added and deleted files open in Windows viewers (an empty file stands in for `/dev/null`).
- Safety: the viewer no longer inherits `GIT_DIR`/`GIT_WORK_TREE`; a guard compares the repo
  before and after the viewer and exits 3 with `pushdiff: WARNING:` lines if it changed. See
  INCIDENT-2026-12-05.md.
- IntelliJ: the highest version under `C:\Program Files\JetBrains`, else a per-user or Toolbox
  install, or `PUSHDIFF_IDEA`. A launch failure is reported instead of hidden.
- The fetch never opens a password or credential-manager prompt; background status checks do
  not take git's index lock.
- `install.sh` (Git Bash on Windows, WSL/Linux; honours `CLAUDE_CONFIG_DIR`) and the Claude Code
  `/pushdiff` command.
- Tests: `sh tests/test.sh`. Tested on Windows 11 (Git for Windows 2.49) and WSL Ubuntu 24.04
  (git 2.43, delta 0.16.5).

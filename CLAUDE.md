# git-pushdiff: project notes

- Logic: `git-pushdiff.sh` (POSIX sh). Installer: `install.sh`. Claude Code command: `pushdiff.md`.
- Tests: `sh tests/test.sh` on Windows (Git Bash) and in WSL. Never test a viewer on a real repo.
- The `--plan` output, exit codes, hint lines, how the real run behaves, and the global `pushdiff`
  alias are an interface used by claude-tracker (its `docs/diff-provider.md`): agree any change
  with claude-tracker first.
- Releases: follow the "Releases" section of README.md (semver rules, CHANGELOG, tag, `gh release`).

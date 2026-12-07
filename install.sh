#!/bin/sh
# Install git pushdiff + /pushdiff for this environment (run once in Git Bash on
# Windows, and once in WSL with: sh install.sh, from a copy of this folder).
set -e
here=$(cd "$(dirname "$0")" && pwd)
# The script stays in ~/.claude/scripts (the alias and /pushdiff point there); the
# command goes where Claude Code reads commands (CLAUDE_CONFIG_DIR if set).
cmds="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/commands"
mkdir -p "$HOME/.claude/scripts" "$cmds"
cp "$here/git-pushdiff.sh" "$HOME/.claude/scripts/git-pushdiff.sh"
cp "$here/pushdiff.md" "$cmds/pushdiff.md"
git config --global alias.pushdiff '!sh ~/.claude/scripts/git-pushdiff.sh'
echo "installed: ~/.claude/scripts/git-pushdiff.sh, $cmds/pushdiff.md, git alias pushdiff"

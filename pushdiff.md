---
description: Red/green diff of this branch against its remote copy (VS Code or IntelliJ on Windows, delta in WSL/Linux). Works out the branch and viewer itself.
argument-hint: "[base-ref] [vscode|intellij]"
allowed-tools: Bash(sh ~/.claude/scripts/git-pushdiff.sh:*)
---
<!--
Source: https://github.com/singhrohit90/git-pushdiff (install.sh copies this file and the
script into ~/.claude on Windows and WSL). Without Claude, type `git pushdiff`.
-->

1. Run `sh ~/.claude/scripts/git-pushdiff.sh --plan $ARGUMENTS` in the current repo.
2. Act on the result:
   - **Exit 2 (no upstream and no main branch found):** relay the hints in one line and ask
     me which ref to compare with; rerun step 1 with it. Never push for me.
   - **"nothing to show" or exit 1:** relay the script's message in one line and stop.
   - **Viewer `vscode` or `intellij`:** run `sh ~/.claude/scripts/git-pushdiff.sh $ARGUMENTS`
     (plus the chosen ref, if any) with `run_in_background: true`; the viewer waits for each
     tab to close. Tell me: how many files will open one after another (the plan line's count), and to
     close each tab to get the next. When the background run ends with exit 3 or prints any `pushdiff: WARNING`
     line, show me those lines word for word at once: the repo changed while the viewer was
     open, which can mean lost files. Restore nothing without my yes.
   - **Viewer `delta` or `plain` (WSL/Linux):** do not run it yourself; your output does not
     reach my terminal. Tell me to type `git pushdiff` (plus any argument) in my WSL or Linux terminal,
     and `q` to exit. For `plain`, also give `sudo apt install -y git-delta`.
3. Reply in at most three lines: what is compared (`<base>...HEAD`, file count) and the viewer.

#!/bin/sh
# git pushdiff: red/green diff of what this branch has that its remote copy does
# not.
#   Windows (Git for Windows): opens VS Code or IntelliJ, one file at a time.
#   WSL / Linux: side by side in the terminal with delta (plain git diff without it).
#
# Usage: git pushdiff [base-ref] [vscode|intellij] [--plan]
#   base-ref   compare against this instead of the branch's upstream (@{u})
#   vscode|intellij   force the viewer (Windows only)
#   --plan     print what would be compared and with which viewer; open nothing
#   A branch never pushed (no upstream) is compared with origin's main branch
#   (origin/HEAD, else origin/main or origin/master), with a note on stderr.
# Exit codes: 0 ok or nothing to show; 2 no upstream and no main branch to fall
# back to (pass a base-ref); 1 error (also with --plan when the Windows viewer is
# missing); 3 the repo (branch, index or files) changed while the VS Code or
# IntelliJ viewer was open: WARNING lines on stderr; 130 interrupted (INT, TERM,
# HUP) with nothing changed; any other
# code is git difftool's (Windows) or git diff's (WSL/Linux), passed through.

base='' tool='' plan=0
for a in "$@"; do
  case "$a" in
    --plan) plan=1 ;;
    vscode|intellij) tool="$a" ;;
    -*) echo "pushdiff: unknown option $a" >&2; exit 1 ;;
    *) base="$a" ;;
  esac
done

git rev-parse --git-dir >/dev/null 2>&1 || { echo "pushdiff: not inside a git repository" >&2; exit 1; }
top=$(git rev-parse --show-toplevel)
branch=$(git symbolic-ref --short -q HEAD || echo detached)
if [ "$branch" = detached ]; then what='this detached HEAD'; else what="branch '$branch'"; fi

# Environment
if [ -n "$WSL_DISTRO_NAME" ] || uname -r | grep -qi microsoft; then env=wsl
else case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) env=windows ;; *) env=linux ;; esac
fi

# Refresh the remote copy: no terminal or credential-manager password prompt
# (an SSH key passphrase can still ask), at most 20 s where `timeout` exists.
if command -v timeout >/dev/null 2>&1; then
  GIT_TERMINAL_PROMPT=0 timeout 20 git -c credential.interactive=never fetch --quiet 2>/dev/null || stale=1
else
  GIT_TERMINAL_PROMPT=0 git -c credential.interactive=never fetch --quiet 2>/dev/null || stale=1
fi
[ -n "$stale" ] && echo "pushdiff: fetch failed; comparing with the last fetched copy" >&2

# Base: argument, else the upstream of this branch.
if [ -z "$base" ]; then
  base=$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)
  if [ -z "$base" ]; then
    # Never pushed (normal for a new feature branch): compare with the remote's
    # main branch instead, i.e. what this branch changed since it split off.
    def=$(git symbolic-ref --short -q refs/remotes/origin/HEAD 2>/dev/null)
    # origin/HEAD can point at a branch the remote no longer has.
    [ -n "$def" ] && ! git rev-parse -q --verify "refs/remotes/$def" >/dev/null && def=''
    if [ -z "$def" ]; then
      for c in origin/main origin/master; do
        git rev-parse -q --verify "refs/remotes/$c" >/dev/null && { def=$c; break; }
      done
    fi
    if [ -z "$def" ]; then
      echo "pushdiff: $what has no remote copy (upstream), and there is no origin/main or origin/master to compare with." >&2
      echo "  compare with a ref:  git pushdiff <ref>" >&2
      if [ "$branch" = detached ]; then echo "  or check out a branch and push it: git push -u origin <branch>" >&2
      else echo "  or push it first:    git push -u origin $branch" >&2; fi
      exit 2
    fi
    echo "pushdiff: $what is not on the remote yet; comparing with $def" >&2
    base=$def
  fi
fi
git rev-parse -q --verify "$base^{commit}" >/dev/null || { echo "pushdiff: unknown ref '$base'" >&2; exit 1; }

git merge-base "$base" HEAD >/dev/null 2>&1 || { echo "pushdiff: '$base' and HEAD share no history; nothing to compare" >&2; exit 1; }
range="$base...HEAD"   # only the changes made on this side since it split from base
files=$(git diff --name-only "$range" | wc -l | tr -d ' ')

# Viewer
if [ "$env" = windows ]; then
  if [ -z "$tool" ]; then
    tool=$(git config diff.tool 2>/dev/null)   # repo or global pin
    case "$tool" in vscode|intellij) ;; *) tool='' ;; esac
  fi
  if [ -z "$tool" ]; then
    if git remote -v | grep -qi bitbucket || [ -e "$top/pom.xml" ] || [ -e "$top/build.gradle" ] || [ -e "$top/build.gradle.kts" ]; then
      tool=intellij
    else
      tool=vscode
    fi
  fi
  # An added or deleted file arrives as /dev/null, which a Windows program cannot
  # open: swap in an empty temp file for that side (removed afterwards).
  # git difftool exports GIT_DIR, GIT_WORK_TREE and other GIT_* variables. A viewer
  # that inherits them points its own git work at this repo: on 2026-12-05 IntelliJ's
  # Backup and Sync (JGit) checked its settings repo out over this work tree and
  # deleted 983 files. Drop the variables that point git at a repo and difftool's
  # own ones before starting the viewer; the user's own (GIT_SSH_COMMAND, ...) stay.
  sides='for v in $(env | sed -n -E "s/^(GIT_(DIR|WORK_TREE|INDEX_FILE|OBJECT_DIRECTORY|ALTERNATE_OBJECT_DIRECTORIES|COMMON_DIR|PREFIX|NAMESPACE|CEILING_DIRECTORIES|DISCOVERY_ACROSS_FILESYSTEM|CONFIG_PARAMETERS|CONFIG_COUNT|CONFIG_KEY_[0-9]+|CONFIG_VALUE_[0-9]+|EXTERNAL_DIFF|DIFF_TOOL|DIFFTOOL_[A-Z_]+|DIFF_PATH_[A-Z_]+))=.*/\1/p"); do unset "$v"; done; L=$LOCAL R=$REMOTE E=; if [ "$L" = /dev/null ] || [ "$R" = /dev/null ]; then E=$(mktemp); fi; [ "$L" = /dev/null ] && L=$E; [ "$R" = /dev/null ] && R=$E;'
  if [ "$tool" = intellij ]; then
    # PUSHDIFF_IDEA (path to idea64.exe) wins. Else the highest version under
    # Program Files\JetBrains (the 64-bit one, also from a 32-bit Git); only if
    # there is none, a per-user or Toolbox install under LOCALAPPDATA.
    newest() {  # paths on stdin; prints the one whose install folder has the highest trailing version
      awk -F/ '{ n = $(NF-2); v = n; sub(/.* /, "", v); print v "\t" $0 }' | sort -V | tail -n 1 | cut -f2-
    }
    if [ -n "$PUSHDIFF_IDEA" ]; then
      idea=$PUSHDIFF_IDEA
      [ -f "$idea" ] || { echo "pushdiff: PUSHDIFF_IDEA='$idea' is not a file; point it at idea64.exe, unset it to search, or use: git pushdiff vscode" >&2; exit 1; }
    else
      pf=$(cygpath -u "${ProgramW6432:-${PROGRAMFILES:-C:\\Program Files}}") la=$(cygpath -u "${LOCALAPPDATA:-C:\\}")
      idea=$(ls -d "$pf/JetBrains/"*/bin/idea64.exe 2>/dev/null | grep -i idea | newest)
      [ -n "$idea" ] || idea=$(ls -d "$la/Programs/"*/bin/idea64.exe "$la/JetBrains/Toolbox/apps/"*/*/*/bin/idea64.exe 2>/dev/null | grep -i idea | newest)
      [ -n "$idea" ] && [ -f "$idea" ] || { echo "pushdiff: IntelliJ (idea64.exe) not found; set PUSHDIFF_IDEA to its path, or use: git pushdiff vscode" >&2; exit 1; }
    fi
    export PUSHDIFF_IDEA="$idea"
    # Windows paths for IntelliJ; its startup log goes nowhere. It returns when the diff window is closed.
    cmd="$sides"' "$PUSHDIFF_IDEA" diff "$(cygpath -w "$L")" "$(cygpath -w "$R")" >/dev/null 2>&1; r=$?; [ $r -ge 126 ] && echo "pushdiff: IntelliJ could not start (exit $r): $PUSHDIFF_IDEA" >&2; [ -n "$E" ] && rm -f "$E"; true'
  else
    command -v code >/dev/null 2>&1 || { echo "pushdiff: VS Code 'code' command not on PATH" >&2; exit 1; }
    cmd="$sides"' code --wait --diff "$L" "$R"; [ -n "$E" ] && rm -f "$E"; true'
  fi
  viewer=$tool
else
  if command -v delta >/dev/null 2>&1; then viewer=delta; else viewer=plain; fi
fi

echo "pushdiff: $env | branch $branch | $range | $files file(s) | viewer $viewer"
[ -n "$(git --no-optional-locks status --porcelain)" ] && echo "pushdiff: note: uncommitted changes are not included"
[ "$files" -eq 0 ] && { echo "pushdiff: nothing to show"; exit 0; }
[ "$plan" -eq 1 ] && exit 0

# Snapshot helpers for the guard below. Paths are taken from the top of the repo.
head_state() { echo "$(git -C "$top" rev-parse -q --verify HEAD) $(git -C "$top" symbolic-ref -q HEAD || echo detached)"; }
index_hash() { git -C "$top" ls-files -s | git hash-object --stdin; }
tree_hash()  { git -C "$top" diff HEAD --binary --no-ext-diff --no-textconv --no-color | git hash-object --stdin; }
status_all() { git --no-optional-locks -C "$top" status --porcelain -uall; }
list() {  # $1 heading, $2 lines: print at most 20 lines and the total
  [ -n "$2" ] || return 0
  n=$(printf '%s\n' "$2" | wc -l | tr -d ' ')
  echo "pushdiff: WARNING: $1 ($n):"
  printf '%s\n' "$2" | head -n 20 | sed 's/^/  /'
  if [ "$n" -gt 20 ]; then echo "  ... and $((n - 20)) more"; fi
}
guard_check() {  # $1 exit code to use when nothing changed
  trap - INT TERM HUP
  a_head=$(head_state) a_index=$(index_hash) a_tree=$(tree_hash) a_status=$(status_all)
  [ "$b_head$b_index$b_tree$b_status" = "$a_head$a_index$a_tree$a_status" ] && exit "$1"
  {
    echo "pushdiff: WARNING: the repo $top changed while the viewer was open (by you, another program or the viewer):"
    [ "$b_head" != "$a_head" ] && echo "pushdiff: WARNING: the branch or commit moved: was '$b_head', now '$a_head' ('git reflog' shows the move)"
    [ "$b_index" != "$a_index" ] && echo "pushdiff: WARNING: the staged files (index) changed"
    [ "$b_tree" != "$a_tree" ] && echo "pushdiff: WARNING: the content of tracked files changed"
    list "status lines new since the viewer opened" "$(printf '%s\n' "$a_status" | grep -vxF -e "$b_status")"
    list "status lines gone since the viewer opened (reverted or wiped)" "$(printf '%s\n' "$b_status" | grep -vxF -e "$a_status")"
    if [ "$b_head" != "$a_head" ] || [ "$b_index" != "$a_index" ]; then
      # Restoring from a moved index would bring back the wrong content.
      echo "pushdiff: WARNING: do not restore from the index; your files are in commit '${b_head%% *}' (see 'git reflog')"
    else
      # Only files deleted while the viewer was open, not those deleted before.
      dels=$(git -C "$top" ls-files -d | grep -vxF -e "$b_dels")
      if [ -n "$dels" ]; then
        f="$(git -C "$top" rev-parse --absolute-git-dir)/pushdiff-deleted.txt"
        printf '%s\n' "$dels" > "$f"
        echo "pushdiff: WARNING: $(printf '%s\n' "$dels" | wc -l | tr -d ' ') tracked file(s) were deleted while the viewer was open (list: $f). To bring back only those, other edits stay:"
        echo "  git --literal-pathspecs -C \"$top\" restore --pathspec-from-file=\"$f\""
      fi
    fi
    echo "pushdiff: WARNING: if you did not make these changes, check 'git -C \"$top\" status' before anything else"
  } >&2
  exit 3
}

case "$viewer" in
  vscode|intellij)
    # Guard: a diff viewer must never change the repo. Record the branch and
    # commit, the index, the content of tracked files and the status (with every
    # untracked file) before and after; on any change, warn on stderr and exit 3.
    # Also checked on Ctrl-C, TERM or HUP while the viewer is open (not kill -9).
    # Not covered: the content of untracked files and ignored files.
    b_head=$(head_state) b_index=$(index_hash) b_tree=$(tree_hash) b_status=$(status_all) b_dels=$(git -C "$top" ls-files -d)
    trap 'guard_check 130' INT TERM HUP
    git -c difftool."$tool".cmd="$cmd" -c difftool.prompt=false difftool -t "$tool" "$range"
    guard_check $? ;;
  delta) exec git -c core.pager='delta --side-by-side' diff "$range" ;;
  *) echo "pushdiff: delta not installed; showing a plain diff. Install it: sudo apt install -y git-delta" >&2
     exec git diff --color "$range" ;;
esac

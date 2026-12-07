#!/bin/sh
# Tests for git-pushdiff.sh. No real viewer starts: on Windows a stand-in `code`
# command goes first on PATH for every check (so neither VS Code nor IntelliJ is
# needed); elsewhere only --plan and the plain/delta output run.
# Usage: sh tests/test.sh    (from anywhere; needs git and sh; on Windows, Git Bash)
# Prints one line per check and "N passed, M failed"; exits 1 if any check failed.

here=$(cd "$(dirname "$0")/.." && pwd)
script="$here/git-pushdiff.sh"
root=$(mktemp -d) || exit 1
# Isolate from the caller: no inherited repo variables (a hook or worktree can set
# them), no user or system git config, and never find a repo above $root.
for v in $(env | sed -n -E 's/^(GIT_(DIR|WORK_TREE|INDEX_FILE|OBJECT_DIRECTORY|ALTERNATE_OBJECT_DIRECTORIES|COMMON_DIR|PREFIX|NAMESPACE|CONFIG_PARAMETERS|CONFIG_COUNT))=.*/\1/p'); do unset "$v"; done
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_CEILING_DIRECTORIES="$root"
trap 'rm -rf "$root"' EXIT
pass=0 fail=0
ok()  { pass=$((pass + 1)); echo "ok   $1"; }
bad() { fail=$((fail + 1)); echo "FAIL $1"; [ -n "$2" ] && printf '%s\n' "$2" | sed 's/^/     /'; }
check() { if eval "$2"; then ok "$1"; else bad "$1" "$out$err"; fi; }
run() {  # run the script in $PWD; sets out, err, rc
  out=$(sh "$script" "$@" 2>"$root/err"); rc=$?; err=$(cat "$root/err")
}
g() { git -c user.name=test -c user.email=test@example.com "$@"; }

windows=0
case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) windows=1 ;; esac
if [ $windows -eq 1 ]; then
  # Stand-in viewer: records the GIT_* variables it sees; can run an action.
  mkdir "$root/bin"
  printf '%s\n' '#!/bin/sh' \
    'env | grep "^GIT_" | cut -d= -f1 > "$FAKE_LOG"' \
    '[ -n "$FAKE_ACTION" ] && (cd "$FAKE_REPO" && eval "$FAKE_ACTION")' \
    'exit 0' > "$root/bin/code"
  chmod +x "$root/bin/code"
  PATH="$root/bin:$PATH"; export PATH FAKE_LOG="$root/vars" FAKE_REPO="$root/work"
fi

# A bare "origin", a clone with main pushed, then one commit ahead.
set -e   # setup must not fail silently
git init -q --bare -b main "$root/origin.git"
git clone -q "$root/origin.git" "$root/work" 2>/dev/null
cd "$root/work"
printf 'a\n' > f.txt; printf 'k\n' > keep.txt
g add . && g commit -qm one && git push -q -u origin main
printf 'b\n' > f.txt; g commit -qam two
set +e

# `vscode` forces the viewer on Windows (whatever diff.tool says); ignored elsewhere.
run --plan vscode
check "plan: exit 0" '[ $rc -eq 0 ]'
check "plan: first stdout line" 'printf "%s\n" "$out" | head -n 1 | grep -Eq "^pushdiff: (windows|wsl|linux) \| branch main \| origin/main\.\.\.HEAD \| 1 file\(s\) \| viewer (vscode|delta|plain)$"'

git push -q origin main 2>/dev/null
run --plan vscode
check "nothing ahead: exit 0" '[ $rc -eq 0 ]'
check "nothing ahead: nothing to show" 'printf "%s\n" "$out" | grep -qx "pushdiff: nothing to show"'

g switch -q -c feature; printf 'c\n' > f.txt; g commit -qam three
run --plan vscode
check "never pushed: exit 0" '[ $rc -eq 0 ]'
check "never pushed: note on stderr" 'printf "%s\n" "$err" | grep -q "^pushdiff: branch .feature. is not on the remote yet; comparing with origin/"'

git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/gone
run --plan vscode
check "dangling origin/HEAD: falls back to origin/main" '[ $rc -eq 0 ] && printf "%s\n" "$err" | grep -q "comparing with origin/main"'
git symbolic-ref -d refs/remotes/origin/HEAD

git checkout -q --orphan other && g commit -qm other && git checkout -q feature
run --plan other
check "no shared history: exit 1, not 'nothing to show'" '[ $rc -eq 1 ] && printf "%s\n" "$err" | grep -q "share no history"'

run --plan no-such-ref
check "unknown ref: exit 1" '[ $rc -eq 1 ] && printf "%s\n" "$err" | grep -q "^pushdiff: unknown ref"'
run --plan --bogus
check "unknown option: exit 1" '[ $rc -eq 1 ] && printf "%s\n" "$err" | grep -q "^pushdiff: unknown option --bogus"'

mkdir "$root/lonely" && cd "$root/lonely" && git init -q -b main && printf 'x\n' > x && g add . && g commit -qm x
run --plan
check "no remote: exit 2" '[ $rc -eq 2 ]'
check "no remote: two indented hints" '[ "$(printf "%s\n" "$err" | grep -c "^  ")" -eq 2 ] && [ -z "$out" ]'
git checkout -q --detach
run --plan
check "detached: hint does not name a branch 'detached'" '[ $rc -eq 2 ] && ! printf "%s\n" "$err" | grep -q "origin detached"'

cd "$root" && run --plan
check "not a repo: exit 1" '[ $rc -eq 1 ] && printf "%s\n" "$err" | grep -q "not inside a git repository"'

cd "$root/work" && g switch -q main && printf 'd\n' > f.txt && g commit -qam four
if [ $windows -eq 1 ]; then
  run vscode
  check "viewer: exit 0 when nothing changes" '[ $rc -eq 0 ]'
  check "viewer: no GIT_DIR or GIT_WORK_TREE reaches it" '[ -s "$root/vars" ] && ! grep -Eq "^GIT_(DIR|WORK_TREE|INDEX_FILE)$" "$root/vars"'
  FAKE_ACTION="rm keep.txt" run vscode
  check "guard: exit 3 when a file is deleted" '[ $rc -eq 3 ]'
  check "guard: WARNING lines name the file" 'printf "%s\n" "$err" | grep -q "^pushdiff: WARNING:" && printf "%s\n" "$err" | grep -q " D keep.txt"'
  git restore keep.txt
  PUSHDIFF_IDEA="$root" run --plan intellij
  check "PUSHDIFF_IDEA pointing at a folder: exit 1 with its value" '[ $rc -eq 1 ] && printf "%s\n" "$err" | grep -q "PUSHDIFF_IDEA=.* is not a file"'
else
  run
  # Without delta the diff is coloured: strip the colour codes before matching.
  check "terminal diff: exit 0 and shows the change" '[ $rc -eq 0 ] && printf "%s\n" "$out" | sed "s/$(printf "\033")\[[0-9;]*m//g" | grep -q "^+d"'
fi

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]

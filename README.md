# git-pushdiff

`git pushdiff` shows a red/green diff (side by side in every viewer except the plain fallback) of
what your branch has committed that its remote copy does not have yet: what a `git push` would send. It works out the branch, what to
compare with and which viewer to use. In [Claude Code](https://docs.claude.com/en/docs/claude-code)
(Anthropic's coding assistant) the same thing is the `/pushdiff` slash command.

| Where you run it | Viewer |
|---|---|
| Windows (Git Bash), a remote URL containing `bitbucket`, or a `pom.xml` / `build.gradle` / `build.gradle.kts` | IntelliJ IDEA |
| Windows (Git Bash), any other repo | VS Code |
| WSL or Linux | [delta](https://github.com/dandavison/delta), a terminal diff viewer, side by side (`q` quits); a plain (not side-by-side) `git diff` if delta is missing |

Use cases: review your own commits before pushing; see what a feature branch changed since it
split from main; give another tool (for example [claude-tracker](https://github.com/singhrohit90/claude-tracker))
a "what would I push" check with `--plan`. claude-tracker is a local web page listing Claude Code
sessions; its **diff** button runs git-pushdiff.

## Use

```
git pushdiff                 # this branch vs its remote copy
git pushdiff origin/main     # vs another ref (for example a feature branch vs main)
git pushdiff intellij        # force the viewer (Windows only; ignored in WSL/Linux)
git pushdiff --plan          # say what would be compared and with which viewer; open nothing
```

`vscode` and `intellij` are always read as the viewer, never as a ref name.

- **What is compared:** `<base>...HEAD`, i.e. only the commits made on this branch since it
  split from `<base>`. Uncommitted changes are not included (a `pushdiff: note:` line on stdout
  says so).
- **Base:** the argument; else the branch's upstream (`@{u}`); else, for a branch that was never
  pushed, the remote's main branch (`origin/HEAD`, else `origin/main`, else `origin/master`),
  with a note on stderr.
- **Fetch:** it runs `git fetch` first, limited to 20 s where the `timeout` command exists (Git
  for Windows and Linux have it), and with git's HTTPS password prompt turned off (an SSH key
  passphrase may still ask). If the fetch fails, for example off VPN, you see `pushdiff: fetch
  failed; comparing with the last fetched copy` (also when the repo has no remote) and the diff
  still opens.
- **Pin the viewer (Windows):** `git config diff.tool intellij` (or `vscode`) in one repo, or
  `git config --global diff.tool intellij` for all repos. Other `diff.tool` values are ignored.
- **IntelliJ somewhere unusual:** set `PUSHDIFF_IDEA` to the full path of `idea64.exe`. By
  default it takes the highest version under `C:\Program Files\JetBrains` (64-bit, even from a
  32-bit Git); only if there is none, a per-user or
  [JetBrains Toolbox](https://www.jetbrains.com/toolbox-app/) install under `%LOCALAPPDATA%`.
  To keep the setting, add `export PUSHDIFF_IDEA="/c/path/to/bin/idea64.exe"` to `~/.bashrc`.
- **`--plan` checks the viewer too:** on Windows it ends with exit 1 if VS Code or IntelliJ (the
  one it would open) is missing, so a "go" from `--plan` means the real run can open it.

The first stdout line, the **plan line**, says what will happen:

```
pushdiff: windows | branch feature/x | origin/main...HEAD | 3 file(s) | viewer vscode
```

`windows`, `wsl` or `linux`; the branch; the range; how many files differ; the viewer
(`vscode`, `intellij`, `delta` or `plain`). On Windows the files then open one after another:
close a diff tab or window to get the next one. It can be followed by `pushdiff: note:
uncommitted changes are not included` and, when nothing is waiting to be pushed, by
`pushdiff: nothing to show`.

### Exit codes

| Code | Meaning | Output |
|---|---|---|
| 0 | ok, or nothing to show | plan line on stdout |
| 1 | error | a `pushdiff: ...` line on stderr, possibly after a fetch note (not a git repo, unknown option, unknown ref, no shared history with the base, Windows viewer not found); in a Windows viewer run also `git difftool`'s own errors |
| 2 | nothing to compare with: no upstream and no `origin/main` or `origin/master` | a stderr line plus two **hint lines** indented by two spaces |
| 3 | Windows viewer run only: the repo changed while the viewer was open | `pushdiff: WARNING:` lines on stderr (see Guarantees) |
| 130 | interrupted (Ctrl-C, or a TERM/HUP signal), nothing changed | |
| other | passed through from `git difftool` (Windows) or `git diff` (WSL/Linux) | |

## Install

Tested on Windows 11 with Git for Windows 2.49 (Git Bash), and on WSL Ubuntu 24.04 with git
2.43 and delta 0.16.5. Other Linux distributions should work but are not tested.

### Windows

1. Git for Windows (gives Git Bash), and VS Code or IntelliJ IDEA. In PowerShell:
   ```
   winget install --id Git.Git -e
   winget install --id Microsoft.VisualStudioCode -e
   ```
   VS Code's installer puts `code` on PATH; open a new Git Bash window afterwards. For IntelliJ,
   any edition works (`winget install --id JetBrains.IntelliJIDEA.Community -e`). With only VS
   Code installed, repos that would pick IntelliJ (Bitbucket, Maven/Gradle) fail with "IntelliJ
   not found": pin VS Code once with `git config --global diff.tool vscode`.
2. In **Git Bash**, clone and install:
   ```
   git clone https://github.com/singhrohit90/git-pushdiff.git
   cd git-pushdiff
   sh install.sh
   ```

### WSL or Linux

No WSL yet? In an administrator PowerShell: `wsl --install` (installs Ubuntu), restart, then open
the Ubuntu app. The commands below are for Ubuntu/Debian (`apt`); on other distributions install
`git` and `delta` with their package manager.

```
sudo apt update && sudo apt install -y git
sudo apt install -y git-delta      # optional; older releases have no git-delta package
git clone https://github.com/singhrohit90/git-pushdiff.git
cd git-pushdiff
sh install.sh
```

Without delta it still works and shows a plain coloured diff.

### What install.sh does

- copies `git-pushdiff.sh` to `~/.claude/scripts/git-pushdiff.sh` and `pushdiff.md` to
  `~/.claude/commands/pushdiff.md`, or to `$CLAUDE_CONFIG_DIR/commands` when that is set (the
  Claude Code command; harmless without Claude Code);
- sets the global git alias: `git config --global alias.pushdiff '!sh ~/.claude/scripts/git-pushdiff.sh'`.

Nothing else in your git config changes; viewer settings are passed per run. If you already
have a `pushdiff` alias, it is replaced. Running `install.sh` again is safe.

### Verify

```
git config --global --get alias.pushdiff
```
prints `!sh ~/.claude/scripts/git-pushdiff.sh`. Then, inside any git repo with a remote:
```
git pushdiff --plan
```
prints a plan line starting `pushdiff: windows |` (or `pushdiff: wsl |`, `pushdiff: linux |`),
possibly followed by `pushdiff: nothing to show`. The git-pushdiff clone itself works for this.
Outside a repo it prints `pushdiff: not inside a git repository`. On Windows, if the viewer it
would pick is missing, you get no plan line but an exit-1 message (see Troubleshooting).

## Update, pin, go back

From the folder you cloned into:

```
cd path/to/git-pushdiff
git pull && sh install.sh                  # latest
git checkout v1.0.0 && sh install.sh       # a specific release (also how you go back)
git checkout main && sh install.sh         # back to the latest after pinning
```

## Uninstall

In each environment you installed it in (Git Bash and WSL are separate):

```
git config --global --unset alias.pushdiff
rm -f ~/.claude/scripts/git-pushdiff.sh ~/.claude/commands/pushdiff.md
```

## Guarantees

- It never commits, pushes, checks out or changes your files. It runs `git fetch`, which updates
  only remote-tracking refs. On Windows it uses temp files (git's copies of each side, an empty
  file for an added or deleted file) and removes its own after each file (an interrupted run can
  leave one in the temp folder); the guard may write
  `.git/pushdiff-deleted.txt` (see below).
- The viewer gets no `GIT_DIR`, `GIT_WORK_TREE` or other variable that points git at your repo
  (see [INCIDENT-2026-12-05.md](INCIDENT-2026-12-05.md) for why this matters).
- **Guard (Windows viewers):** it records the branch and commit, the index, the content of
  tracked files and the status before and after the viewer, also on Ctrl-C. If anything changed
  (by you, another program or the viewer), it prints `pushdiff: WARNING:` lines with the changes
  and exits 3. If tracked files were deleted while the viewer was open, it lists them in
  `<repo>/.git/pushdiff-deleted.txt` and prints a command that restores only those. If the branch
  or the index moved, it gives no restore command (restoring from a moved index would bring back
  the wrong content) and names the commit your files are in instead.
- The `--plan` output and exit codes are a stable interface (see below).

## Known limits

- Only committed changes are compared.
- Windows: install and run it from Git Bash (the script is POSIX `sh`). Running `git pushdiff`
  from PowerShell or cmd is not tested.
- On Windows the command waits until the last diff window is closed.
- In WSL/Linux the viewer is always the terminal (no VS Code/IntelliJ).
- The guard does not see changes to the content of untracked files or to ignored files, and
  WSL/Linux runs have no guard (the terminal viewer cannot change files).
- macOS is not tested.

## Troubleshooting

| You see | Cause | Fix |
|---|---|---|
| `git: 'pushdiff' is not a git command` | not installed in this environment (Windows and WSL are separate) | run `sh install.sh` there |
| `pushdiff: not inside a git repository` | run outside a repo | `cd` into the repo |
| exit 2 with `compare with a ref` / `push it first` hints | no upstream and no `origin/main`/`origin/master` | `git pushdiff <ref>`, or push the branch |
| `pushdiff: unknown ref '<x>'` | the ref does not exist locally | `git fetch`, check the name |
| `pushdiff: fetch failed; comparing with the last fetched copy` | remote unreachable (VPN, offline) | fine to ignore; reconnect for a fresh compare |
| `pushdiff: VS Code 'code' command not on PATH` | VS Code not installed, or `code` not on PATH | install VS Code, open a new Git Bash; or `git pushdiff intellij` |
| `pushdiff: IntelliJ (idea64.exe) not found` | IntelliJ installed somewhere else, or not at all | `export PUSHDIFF_IDEA="/c/path/to/bin/idea64.exe"` (add to `~/.bashrc` to keep it), or `git pushdiff vscode`, or `git config --global diff.tool vscode` |
| `pushdiff: PUSHDIFF_IDEA='...' is not a file` | the path is wrong or out of date (IntelliJ folders change name on upgrade) | fix it, or `unset PUSHDIFF_IDEA` to let it search |
| `pushdiff: '<ref>' and HEAD share no history` | the base and your branch have no common commit | compare with a related ref |
| plain diff in WSL with an install hint | delta not installed | `sudo apt install -y git-delta` |
| `pushdiff: WARNING: ...` and exit 3 | the repo changed while the viewer was open | read the lines; if you did not make the change, check `git status` before anything else |

## Used by claude-tracker (keep this output stable)

[claude-tracker](https://github.com/singhrohit90/claude-tracker)'s **diff** button uses git-pushdiff
as its default *diff provider* (the program its diff button runs). The interface it relies on (the `--plan` lines, exit codes, hint
lines, and how the real run behaves) is defined in claude-tracker's
[docs/diff-provider.md](https://github.com/singhrohit90/claude-tracker/blob/main/docs/diff-provider.md).
The tracker shows the button only where it finds the global git alias `pushdiff`, which
`install.sh` defines: keep that alias. Any change to the output or exit codes is agreed with claude-tracker first, as that
page describes.

## Development

- All logic is in `git-pushdiff.sh` (POSIX `sh`). Files stay LF (`.gitattributes`); CRLF breaks `sh`.
- Tests: `sh tests/test.sh` (throwaway repos; on Windows a stand-in `code` command, so no real
  viewer opens). Run them on Windows (Git Bash) and in WSL before a release.
- Never test a viewer change on a real repo; use a throwaway repo.

## Releases

Semantic versioning: **major** = a change to the `--plan` output, exit codes, hint lines or how it
is installed (the global `pushdiff` alias); **minor** = a new option or viewer with the output unchanged;
**patch** = fixes. The version lives only in the git tag and `CHANGELOG.md`.

Prerequisites: push rights to the repo, [GitHub CLI](https://cli.github.com/) `gh` installed and
logged in (`gh auth login` once; `gh auth status` checks it), on `main` with a clean tree.

1. Add a `## vX.Y.Z (YYYY-MM-DD)` section at the top of `CHANGELOG.md` and commit it on `main`.
2. Run `sh tests/test.sh` in Git Bash on Windows and in WSL/Linux; both must pass. To test the
   unpushed commit in WSL, clone the Windows folder there (for example
   `git clone /mnt/c/path/to/git-pushdiff /tmp/gp && sh /tmp/gp/tests/test.sh`).
3. In Git Bash or WSL:
   ```
   v=vX.Y.Z
   git push origin main
   git tag -a "$v" -m "$v" && git push origin "$v"
   awk -v t="## $v" 'index($0,t)==1{f=1;next} /^## v/{f=0} f' CHANGELOG.md > /tmp/notes.md
   gh release create "$v" --title "$v" --notes-file /tmp/notes.md
   ```

## License

[MIT](LICENSE)

#!/usr/bin/env bash
# Test command for a run in WSL or on Linux. On Windows run  sh tests/test.sh  in Git Bash: it also checks the viewer.
set -u
cd "$(dirname "$0")/.." || exit 1
sh tests/test.sh

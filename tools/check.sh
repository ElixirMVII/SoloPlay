#!/usr/bin/env bash
# Every offline check for this repository, in one command. Run it from any folder:
#
#   bash tools/check.sh
#
# 1. rojo build   - the Rojo project builds (output: build/check.rbxlx, gitignored)
# 2. stylua       - formatting (`stylua src tests` fixes it)
# 3. selene       - lint with the real Roblox standard library
# 4. lune         - every tests/*.spec.luau unit test
#
# The exit code is 0 only when every step passes. Nothing is written outside build/.
#
# selene needs the Roblox standard library, roblox.yml (about 800 KB, gitignored).
# selene creates it on its first run when it can reach the internet; to create it
# yourself, run `selene generate-roblox-std` in the repository folder. Or set
# SELENE_STD_DIR to a folder that already holds roblox.yml and a selene.toml with
# std = "roblox"; selene then runs from that folder.
set -u

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO" || exit 2
mkdir -p build
status=0

echo "== rojo build"
if rojo build default.project.json -o build/check.rbxlx >/dev/null; then
	echo "ok"
else
	status=1
fi

echo "== stylua --check"
if stylua --check src tests; then
	echo "ok"
else
	status=1
fi

echo "== selene"
if [ -n "${SELENE_STD_DIR:-}" ]; then
	(cd "$SELENE_STD_DIR" && selene --display-style Quiet "$REPO/src")
else
	selene --display-style Quiet src
fi
if [ $? -eq 0 ]; then
	echo "ok"
else
	status=1
fi

echo "== lune tests"
passed=0
failed=0
for spec in tests/*.spec.luau; do
	[ -e "$spec" ] || continue
	output="$(lune run "$spec" 2>&1)"
	code=$?
	printf '%s\n' "$output"
	# Harness.finish prints "<Suite>: <n> passed, <m> failed".
	counts="$(printf '%s\n' "$output" | sed -n 's/.*: \([0-9][0-9]*\) passed, \([0-9][0-9]*\) failed$/\1 \2/p' | tail -n 1)"
	if [ -n "$counts" ]; then
		passed=$((passed + ${counts% *}))
		failed=$((failed + ${counts#* }))
	fi
	if [ $code -ne 0 ]; then
		echo "FAILED: $spec (exit $code)"
		status=1
	fi
done
echo "== total: $passed passed, $failed failed"
if [ $failed -ne 0 ]; then
	status=1
fi

if [ $status -eq 0 ]; then
	echo "== all checks passed"
else
	echo "== some checks FAILED"
fi
exit $status

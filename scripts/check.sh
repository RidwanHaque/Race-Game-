#!/usr/bin/env bash
# Static gates for this repo. Fast, deterministic, no Studio required.
# They prove the code parses, lints clean, type-checks and still builds into a
# place file. They do NOT prove the game works: playtest with the Studio MCP.

set -euo pipefail
cd "$(dirname "$0")/.."

echo "== stylua (format) =="
stylua --check src

echo "== selene (lint) =="
selene src

echo "== rojo (build) =="
mkdir -p build
rojo build default.project.json -o build/race.rbxlx

echo "== luau-lsp (types) =="
LUAU_FILES=$(find src -type f \( -name '*.lua' -o -name '*.luau' \) | wc -l | tr -d ' ')
if [ "$LUAU_FILES" -eq 0 ]; then
	# Nothing to analyse is not the same as a check that could not run.
	echo "no Luau sources in src yet — type analysis is vacuous"
	TYPES="vacuous, no sources"
else
	# A skipped check is not a pass, so a missing definitions file fails the
	# gate instead of quietly reporting success.
	if [ ! -f build/globalTypes.d.luau ]; then
		echo "FAIL: build/globalTypes.d.luau missing. Run ./scripts/fetch-types.sh first." >&2
		exit 1
	fi
	rojo sourcemap default.project.json -o build/sourcemap.json

	# luau-lsp exits non-zero on errors but prints warnings either way. Count
	# every diagnostic so a run that reports problems never reads as "passed".
	ANALYZE_OUT=$(
		luau-lsp analyze \
			--sourcemap=build/sourcemap.json \
			--definitions=build/globalTypes.d.luau \
			src 2>&1
	) || {
		printf '%s\n' "$ANALYZE_OUT" | grep -vE '^\[(INFO|WARN)\]'
		echo "FAIL: type analysis reported errors" >&2
		exit 1
	}
	DIAGNOSTICS=$(printf '%s\n' "$ANALYZE_OUT" | grep -cE '\([0-9]+,[0-9]+\):' || true)
	printf '%s\n' "$ANALYZE_OUT" | grep -vE '^\[(INFO|WARN)\]' | sed '/^[[:space:]]*$/d' || true
	# Zero tolerance: a diagnostic printed above must not read as a pass.
	if [ "$DIAGNOSTICS" -gt 0 ]; then
		echo "FAIL: $DIAGNOSTICS type diagnostic(s)" >&2
		exit 1
	fi
	TYPES="passed"
fi

echo "== powershell (syntax) =="
# The tools/ scripts are behaviour too, and nothing else parses them.
PS_BIN=$(command -v pwsh || command -v powershell || true)
if [ -z "$PS_BIN" ]; then
	echo "powershell not available — tools/*.ps1 syntax unchecked"
else
	PS_FILES=0
	for f in tools/*.ps1; do
		[ -e "$f" ] || continue
		PS_FILES=$((PS_FILES + 1))
		"$PS_BIN" -NoProfile -NonInteractive -Command \
			"\$t = \$null; \$e = \$null; [void][System.Management.Automation.Language.Parser]::ParseFile('$f', [ref]\$t, [ref]\$e); if (\$e.Count -gt 0) { \$e | ForEach-Object { Write-Error (\$_.Message) }; exit 1 }" ||
			{
				echo "FAIL: $f has syntax errors" >&2
				exit 1
			}
	done
	if [ "$PS_FILES" -eq 0 ]; then
		# Same rule as the Luau branch: nothing to parse is not a pass.
		echo "no tools/*.ps1 — nothing to parse (not a pass)"
	else
		echo "$PS_FILES script(s) parse"
	fi
fi

echo "== static gates passed: format, lint, build | types: $TYPES =="

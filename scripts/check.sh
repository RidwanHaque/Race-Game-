#!/usr/bin/env bash
# Static gates for this repo. Fast, deterministic, no Studio required.
# They prove the code parses, lints clean and still builds into a place file.
# They do NOT prove the game works: playtest with the Studio MCP for that.

set -euo pipefail
cd "$(dirname "$0")/.."

echo "== stylua (format) =="
stylua --check src

echo "== selene (lint) =="
selene src

echo "== rojo (build) =="
mkdir -p build
rojo build default.project.json -o build/race.rbxlx

echo "== types =="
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
	luau-lsp analyze \
		--sourcemap=build/sourcemap.json \
		--definitions=build/globalTypes.d.luau \
		src
	TYPES="passed"
fi

echo "== static gates passed: format, lint, build | types: $TYPES =="

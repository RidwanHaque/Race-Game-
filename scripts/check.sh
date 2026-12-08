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
if [ -f build/globalTypes.d.luau ]; then
	rojo sourcemap default.project.json -o build/sourcemap.json
	luau-lsp analyze \
		--sourcemap=build/sourcemap.json \
		--definitions=build/globalTypes.d.luau \
		src
else
	echo "skipped: build/globalTypes.d.luau missing (see scripts/fetch-types.sh)"
fi

echo "== all static gates passed =="

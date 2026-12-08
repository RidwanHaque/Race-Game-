#!/usr/bin/env bash
# Fetch the Roblox API definitions luau-lsp needs to type-check game code.
# Regenerate when Studio ships a new API surface; the file is gitignored
# because it is large and machine-generated.

set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build

TYPES_URL="https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau"

echo "fetching $TYPES_URL"
if curl -fsSL "$TYPES_URL" -o build/globalTypes.d.luau; then
	echo "saved build/globalTypes.d.luau ($(wc -c < build/globalTypes.d.luau) bytes)"
else
	echo "could not fetch the definitions; luau-lsp analysis stays skipped" >&2
	rm -f build/globalTypes.d.luau
	exit 1
fi

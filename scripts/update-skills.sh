#!/usr/bin/env bash
# Re-vendor the third-party agent skills into .agents/skills.
#
# The packs are committed, so the workflow works offline and cannot change
# under us. This script exists to make the checkout reproducible and to make a
# deliberate upgrade a one-line change.
#
# Bump a SHA, read that pack's CHANGELOG, run this, commit the diff.

set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SKILLS="$REPO/.agents/skills"

# Pinned sources. Reviewed 2026-12-08.
EL4CTEO_URL="https://github.com/EL4CTEO/roblox-skills.git"
EL4CTEO_SHA="726361be30971bc58076b9fc0d3b71b089c1e54c"

ROCLICKS_URL="https://github.com/zriptic/roclicks-skills.git"
ROCLICKS_SHA="a8b66c1bb9cad59cc7c188a0688e80a0637a9f55"
ROCLICKS_SKILLS=("roblox-game-pipeline" "roblox-ui-maker" "studify")

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "== EL4CTEO/roblox-skills @ $EL4CTEO_SHA =="
git clone -q "$EL4CTEO_URL" "$TMP/el4cteo"
git -C "$TMP/el4cteo" checkout -q "$EL4CTEO_SHA"

echo "== zriptic/roclicks-skills @ $ROCLICKS_SHA =="
git clone -q "$ROCLICKS_URL" "$TMP/roclicks"
git -C "$TMP/roclicks" checkout -q "$ROCLICKS_SHA"

# Rebuild the folder from scratch so a removed upstream skill actually goes away.
rm -rf "$SKILLS"
mkdir -p "$SKILLS"

cp -R "$TMP/el4cteo/skills/." "$SKILLS/"
cp "$TMP/el4cteo/LICENSE" "$SKILLS/LICENSE-EL4CTEO-roblox-skills.txt"
printf '%s\n' "$EL4CTEO_SHA" > "$SKILLS/.source-EL4CTEO-roblox-skills"

for skill in "${ROCLICKS_SKILLS[@]}"; do
	cp -R "$TMP/roclicks/$skill" "$SKILLS/$skill"
done
cp "$TMP/roclicks/LICENSE" "$SKILLS/LICENSE-ROCLICKS-skills.txt"
printf '%s\n' "$ROCLICKS_SHA" > "$SKILLS/.source-roclicks-skills"

echo "== installed =="
echo "$(find "$SKILLS" -maxdepth 2 -name SKILL.md | wc -l | tr -d ' ') skills"
echo "done: $(du -sh "$SKILLS" | cut -f1) in $SKILLS"

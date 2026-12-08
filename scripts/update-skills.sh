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

# Cloning on Windows with the machine's default core.autocrlf would write CRLF
# into the copies and produce a hundred-file whitespace diff against the
# committed LF bytes. Force LF for the clone and the checkout.
clone() {
	git -c core.autocrlf=false -c core.eol=lf clone -q "$1" "$2"
}

echo "== EL4CTEO/roblox-skills @ $EL4CTEO_SHA =="
clone "$EL4CTEO_URL" "$TMP/el4cteo"
git -C "$TMP/el4cteo" checkout -q "$EL4CTEO_SHA"

echo "== zriptic/roclicks-skills @ $ROCLICKS_SHA =="
clone "$ROCLICKS_URL" "$TMP/roclicks"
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

COUNT=$(find "$SKILLS" -maxdepth 2 -name SKILL.md | wc -l | tr -d ' ')
echo "== $COUNT skills, $(du -sh "$SKILLS" | cut -f1) =="

# The point of vendoring at a pinned SHA is byte-for-byte reproducibility. If
# the refresh produced a diff, either a SHA was bumped (commit it) or the
# checkout was rewritten (fix it) — say so instead of leaving it to be noticed.
# A freshly written file is stat-dirty but byte-identical, which makes git
# report phantom modifications until the cache is refreshed. Staging identical
# content changes nothing in the index; it only rewrites the stat cache.
git -C "$REPO" add --renormalize -- .agents/skills >/dev/null

# Compare against the commit, not the index: staged bytes are always equal, so
# an index comparison would never fail.
UNTRACKED=$(git -C "$REPO" ls-files --others --exclude-standard -- .agents/skills)
if ! git -C "$REPO" diff --quiet HEAD -- .agents/skills || [ -n "$UNTRACKED" ]; then
	echo "" >&2
	echo "NOTICE: .agents/skills does not match the committed bytes." >&2
	echo "Expected only after bumping a SHA above; review and commit the diff:" >&2
	git -C "$REPO" status --short --untracked-files=all -- .agents/skills | head -20 >&2
	exit 1
fi

echo "vendored skills match the committed bytes"

# Race Game

Team racing with a gunner. Two players per car: one drives, one shoots.
Three laps, weapons on the track.

## Status

**Status lives in [`GAME.md`](GAME.md).** Read it first; it is the only place
that says what exists and what is next.

## Start here

| File | What it is |
|---|---|
| [`AGENTS.md`](AGENTS.md) | Rules for any agent working here: skills, the loop, honesty rules |
| [`GAME.md`](GAME.md) | Phase status, decisions, place and universe ids |
| [`docs/WORKFLOW.md`](docs/WORKFLOW.md) | The toolchain and skill stack, with sources and verdicts |
| [`docs/GAME-DESIGN.md`](docs/GAME-DESIGN.md) | The game: loop, roles, powerups, milestones |
| [`docs/Tunables.md`](docs/Tunables.md) | Tuning spec for the first slice — not code yet |
| [`docs/SKILLS.md`](docs/SKILLS.md) | One line per vendored skill, generated from the packs |

## Commands

```bash
rokit install              # pinned toolchain: rojo, stylua, selene, luau-lsp
./scripts/fetch-types.sh   # Roblox API definitions for luau-lsp (once, ~900 KB)
./scripts/check.sh         # format, lint, build, type-check — all static gates
./scripts/update-skills.sh # re-vendor the pinned agent skills

rojo serve                 # then connect the Rojo plugin on 127.0.0.1:34872
```

`./scripts/check.sh` runs every static gate; `docs/WORKFLOW.md` lists them and
says what each one proves. None of them can tell you the car drives well or the
track looks right — that needs a playtest and a screenshot through the Studio
MCP.

## Layout

```
AGENTS.md        rules for agents
GAME.md          phase status, decisions, ids
.agents/skills/  vendored agent skills (MIT, pinned) — see docs/WORKFLOW.md
docs/            design, tuning, workflow
scripts/         static gates and skill vendoring
src/shared/      ReplicatedStorage.Shared (empty until slice 1)
src/server/      ServerScriptService.Server
src/client/      StarterPlayer.StarterPlayerScripts.Client
```

`default.project.json` maps `src/` into the DataModel and deliberately does
**not** map Workspace, so a sync never deletes the built world.

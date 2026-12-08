# AGENTS.md — racing

Team racing with a gunner: two players per car, one drives, one shoots, three
laps, weapons on the track. This repo is the source of truth. Studio is where
the place is built and tested, not where the code lives.

**Current state:** workflow and scaffolding only. `src/` is empty on purpose:
the earlier prototype was deleted from the tree and is recoverable at `52505ff`.
Nothing gets built until the workflow and the first slice are agreed. The Studio
place is **not linked** to the experience yet — save it into the experience
before publishing anything.

## Where things are

| Path | Maps to |
|---|---|
| `src/shared` | `ReplicatedStorage.Shared` — Config, remotes, types |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| `.agents/skills/` | vendored agent skills, MIT, pinned — see `docs/WORKFLOW.md` |
| `docs/` | design, tunables, workflow |
| `GAME.md` | phase status, decisions, ids — read it first, update it last |

`default.project.json` maps `src/` and deliberately does **not** map Workspace:
the built place is Studio's, so a sync never deletes the world.

## Read a skill before writing Roblox code

Roblox changes faster than any model's memory. What you remember about the
engine is regularly missing, renamed or superseded — `BodyVelocity`,
`Lighting.Technology` and legacy `Chat` are all in that category.

Order of authority:

1. **Studio's own `rbx-*` skills**, over the MCP: `list_roblox_skills`, then
   `get_roblox_skill`. These are first-party and dated. Use them for engine
   facts, performance, profiling, device testing, assets and Open Cloud.
2. **The vendored packs** in `.agents/skills/` — read
   `.agents/skills/<name>/SKILL.md` before working in that area:

   | Area | Skill |
   |---|---|
   | Luau, types, idioms | `roblox-luau` |
   | Services, ownership, boot | `roblox-architecture` |
   | Remotes, replication | `roblox-networking` |
   | Vehicles, constraints, physics | `roblox-physics` |
   | GUI, layout, controller/mobile | `roblox-ui`, `roblox-ui-maker` |
   | Map, lighting, atmosphere, post FX | `roblox-world-building`, `studify` |
   | Driving Studio through MCP | `roblox-studio-mcp` |
   | rokit, Rojo, luau-lsp, CI | `roblox-tooling` |
   | Tests, playtest evidence | `roblox-testing` |
   | Review before commit | `roblox-code-review` |
   | Whole-game sequencing | `roblox-game-pipeline` |

3. **`http_get` the creator docs** (`create.roblox.com/docs/...`) when the two
   above conflict, are silent, or the API is newer than the skill.

Never invent a property, method or enum item. If the skill does not cover it,
look it up; do not guess from a name that sounds right.

## The loop

1. `list_roblox_studios` — confirm which place is open before any write.
2. `script_grep` / `script_read` the scripts you are about to touch, plus their
   requirers. Read before writing.
3. Edit files here. Push to Studio with `multi_edit` (`datamodel_type = Edit`),
   or `rojo serve` + the plugin when working interactively.
4. Static gates: `./scripts/check.sh` — StyLua, selene, `rojo build`.
5. Playtest with the MCP: `start_stop_play`, then `get_console_output`;
   assert real state with `execute_luau` in `Server` or `Client`; use
   `screen_capture` for anything visual.
6. `start_stop_play` off when finished. Leave the place in Edit mode.

## Honesty rules

- Compiling is not working. A passing check against a mock is not working.
- A visual change is unverified until a screenshot has been captured and looked
  at. Say so when it has not.
- Report what failed, what was skipped and what was never exercised, in the same
  message as the result. Never describe an untested path as verified.
- If a check cannot run, say why. A missing check is not a pass.

## Building rules

- Geometry and balance come from `Config` and generated code, not from
  hand-placed parts — except art, which is allowed to be hand-made and saved in
  the place.
- The server owns outcomes: laps, positions, damage, pickups. The client owns
  presentation and prediction.
- One slice at a time. A slice is playable and verified before the next starts.
- No new dependency, service or generated asset without a stated reason.

## Git

- One slice or one fix per commit. Subject: what changed. Body: why.
- Run `./scripts/check.sh` before committing.
- Push to `origin/main` once a slice passes.

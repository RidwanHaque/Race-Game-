# AGENTS.md — racing

Team racing with a gunner: two players per car, one drives, one shoots, three
laps, weapons on the track. This repo is the source of truth. Studio is where
the place is built and tested, not where the code lives.

**Current state:** [`GAME.md`](GAME.md) is the only place that tracks what is
built. Read it before assuming anything exists, and do not restate its status
in this file or any other — that is how the docs drifted last time.

## Where things are

| Path | Maps to |
|---|---|
| `src/shared` | `ReplicatedStorage.Shared` — Config, remotes, types (all to be built) |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| `.agents/skills/` | vendored agent skills, MIT, pinned — index in `docs/SKILLS.md` |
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
4. Static gates: `./scripts/check.sh`. The list of gates lives in
   `docs/WORKFLOW.md`; do not restate it, it drifts.
5. Playtest with the MCP: `start_stop_play`, then `get_console_output`;
   assert real state with `execute_luau` in `Server` or `Client`; use
   `screen_capture` for anything visual. One exception: a full-size Studio window
   is larger than the transport will carry, and `screen_capture` answers
   `media omitted: too large to send to Cloud` with no size option. Then use
   `tools/studio-capture.ps1`, which writes a bounded PNG to `ui/shots/` instead.
   See `docs/WORKFLOW.md` → Seeing the Studio render.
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

## Art: Blender, not Studio parts

Everything a player can see is modelled in Blender and imported as a mesh.
Script-created parts are for invisible things — gates, sensors, spawns, kill
planes — and for placing meshes. Decided 2026-12-10, after the generated circuit
looked bad to the owner while its logic worked.

- Render every asset headless and look at the render before it goes in game:
  `blender -b "X.blend" --python tools/render-car.py -- ui/shots/out.png 35`.
- Then look at it in Play mode next to the car: a render proves shape, not scale.
- Export rules: `roblox-blender-pipeline` account skill (−Z forward, Y up, origin
  at the feet, transforms applied, palette colours as sRGB).
- Vault note: `Racing/10-Pipelines/Blender-First-Modelling.md`.

## Vault upkeep — do it without being asked

The Obsidian vault section `Racing/` is context for the next session, and it goes
stale fast. Update it in the same session as the work, before the final message:

1. Rewrite `Racing/60-Agent-Handoff/Racing-Handoff.md` if the state changed.
2. Add a dated note in `Racing/50-Session-Log/`.
3. Add every lesson that cost time to `Racing/70-Lessons/Lessons-Learned.md`.
4. Keep `GAME.md` as the only status owner; the vault links to it.

A session is not finished until the vault says what the session did. Vault home:
`Racing/Racing.md`.

## Git

- One slice or one fix per commit. Subject: what changed. Body: why.
- Run `./scripts/check.sh` before committing.
- Push to `origin/main` once a slice passes.

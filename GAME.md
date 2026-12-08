# GAME — racing (working title)

Single source of truth for phase, decisions and ids. Read this first in any new
session; update it at the end of every phase and whenever a decision lands.

## Pitch

Two players per car: one drives, one shoots. Three laps, weapons on the track.
The driver's threat is always ahead, the gunner's always behind — one vehicle,
two people who cannot do each other's job.

## Phase status

| # | Phase | State |
|---|---|---|
| — | **Workflow** | **done** — repo, toolchain, skills, static gates |
| 0 | Concept / study | not started |
| 1 | Design + economy | not started |
| 2 | World | not started |
| 3 | Models | not started |
| 4 | Systems | not started |
| 5 | UI | in progress — style kit + driver HUD **built in Studio** (`StarterGui.RaceUI`); gunner HUD, lobby, results, pause, touch not built |
| 6 | VFX | not started |
| 7 | Audio | not started |
| 8 | QA | not started |
| 9 | Launch | not started — place is linked (`126647410698170`), nothing published |

Nothing gets built past a phase until the phase before it is signed off.

## Decisions so far

- **New universe, new place.** Not a PortalPalooza mode.
- **GitHub + Rojo from day one.** Files are the source of truth.
- **Hover chassis**, not wheels: `LinearVelocity` + `AlignOrientation`. No
  tipping, one config file to tune, replicates predictably.
- **Gunner faces backwards.** Damage hits the car, never the player.
- **Checkpoint 1 is the finish line**, and the car starts past it, so reversing
  cannot farm laps.
- **Placement-weighted powerups.** Back of the pack draws stronger items.
- **Slices, each playable before the next.** Driving → one weapon → a real race
  → theme pass.
- **Workflow before content.** No game code until the toolchain and skills are
  settled. (This phase.)
- **Art direction: tropical cartoon.** Bright island circuit — warm sand, lagoon
  teal, mango and hibiscus accents, chunky dark-brown outlines, rounded shapes.
  No neon, no sci-fi, no glass panels. The world and the UI share this one
  style.
- **UI is HTML-first, then exported.** Screens are designed in `ui/` with the
  vendored `roblox-ui-maker` pipeline, approved as HTML, exported to native
  ScreenGuis and bundled as `.rbxmx`. Gemini or any other model may supply
  reference art and copy; it does not write the UI code.
- **The bundle goes into Studio as module source, not as an uploaded Model.**
  The Assets API refuses Models (`Creating Model from a application/octet-stream
  file is not supported yet`), so `Builder` + `Data_*` + `AssetIds` are fetched
  from the local preview server and written to `ServerStorage.RaceUIBuild`.
  See `docs/WORKFLOW.md` → Importing the UI into Studio.

## Ids

| Thing | Value |
|---|---|
| Repo | <https://github.com/RidwanHaque/Race-Game-.git> |
| Studio place | `Place3`, Edit mode, saved to Roblox |
| Place id | `126647410698170` |
| Universe id | `10782278050` |
| UI build in Studio | `ServerStorage.RaceUIBuild` (Builder, Data_HUD, Data_Manifest, AssetIds, PropertySweep) |
| UI ScreenGui | `StarterGui.RaceUI` |

## Open questions

- Does the gunner need a separate camera, or does a wider chase cam cover it?
- Can the driver defend at all, or is that exclusively the gunner's job?
- Cars per server: 4 (8 players) for a first test; the layout assumes 6 (12).

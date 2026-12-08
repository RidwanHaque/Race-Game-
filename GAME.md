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
| 5 | UI | not started |
| 6 | VFX | not started |
| 7 | Audio | not started |
| 8 | QA | not started |
| 9 | Launch | blocked: place not linked to the experience |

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

## Ids

| Thing | Value |
|---|---|
| Repo | <https://github.com/RidwanHaque/Race-Game-.git> |
| Studio place | `Place2`, `PlaceId 0`, **not linked to the experience** |
| Place id | — |
| Universe id | — |

## Open questions

- Does the gunner need a separate camera, or does a wider chase cam cover it?
- Can the driver defend at all, or is that exclusively the gunner's job?
- Cars per server: 4 (8 players) for a first test; the layout assumes 6 (12).
- Art direction: neon night circuit first (cheapest to make look good), or a
  stylised daylight track (easier to read)?

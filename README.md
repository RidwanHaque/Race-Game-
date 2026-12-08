# Race Game

Team racing with a gunner. Two players per car: one drives, one shoots.
Eight players, four cars, three laps, weapons on the track.

- Repo: <https://github.com/RidwanHaque/Race-Game->
- Design and milestone plan: [docs/GAME-DESIGN.md](docs/GAME-DESIGN.md)
- Tunables reference: [docs/Tunables.md](docs/Tunables.md)

Roblox experience: **not yet linked** — the Studio session this was built in is
an unsaved local place. Save it into the new experience, then record the place
and universe IDs here.

## Running it

```bash
rokit install     # installs the pinned Rojo version
rojo serve        # then connect the Rojo Studio plugin to 127.0.0.1:34872
```

`default.project.json` maps `src/` into the DataModel and deliberately does
**not** include `Workspace`, so the Studio-built track is never overwritten by
a sync.

| Path | Goes to |
|---|---|
| `src/shared` | `ReplicatedStorage.Shared` |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |

## What works today

Slice A: one hover car, a generated ring circuit, ordered checkpoints, lap
counting, and a HUD. No weapons, no teams, one car on the grid.

## Layout

```
docs/            design and tuning reference
src/shared/      Config — every balance number
src/server/      CarFactory, CarController, TrackBuilder, CheckpointService, Main
src/client/      Main — HUD
```

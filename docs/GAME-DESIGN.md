# Project: racing

Team racing with a gunner. Working title — rename when the game has a name.

## The loop

Eight players, four cars, two per car. One drives, one shoots. Three laps.
Powerups on the track turn the race into a fight. First car across wins.

The driver never stops driving. The gunner never drives. That split is the
whole game: two people who cannot do each other's job, sharing one vehicle.

## Roles

| | Driver | Gunner |
|---|---|---|
| Controls | steering, throttle, brake, drift | turret aim, fire |
| Sees | the road ahead, racing line | a wider arc, behind and beside |
| Powerup | picks up and holds | fires it |
| Pressure | track, walls, other cars | incoming fire, choosing when to spend |

The gunner faces **backwards**. That single decision does most of the work:
the driver's threat is always ahead, the gunner's is always behind, and both
players are looking at different halves of the screen.

## Race rules

- 3 laps, checkpoints in order, finish line last.
- Car takes damage, not the players. Damage slows and eventually spins the car
  out; it never kills. Nobody sits out a race they queued for.
- Respawning is a short reset to the last checkpoint, with a 2 second penalty.
- Winner is the first car across. Remaining places by distance to finish.

## Powerups

Drawn from pads on the track. One held at a time, timing decides when to use it.

| Item | Effect | Counter |
|---|---|---|
| Homing missile | Locks the car ahead, big damage | Shield, sharp corner |
| Mine | Dropped behind, spins out the next car | Visible, avoidable |
| Oil slick | Removes grip for 3s | Drive through slowly |
| Machine gun | Sustained chip damage, no lock | Cover, distance |
| Shield | Absorbs one hit | — |
| Boost | 2s of extra top speed | Wall, corner entry |
| EMP | Disables the target gunner for 4s | Shield |

Placement-weighted: back of the pack draws stronger items. That keeps a losing
team driving rather than quitting, and it is the single biggest lever on how
the race feels.

## Track themes

Each track is a theme first and a layout second, so they are memorable by name.

1. **Neon circuit** — night, wet asphalt, tight technical corners. The easy one.
2. **Canyon run** — wide open, long straights, big air over gaps. High speed.
3. **Foundry** — industrial, moving hazards, ramps over molten channels.
4. **Sky docks** — elevated, no guardrails, falling is the punishment.

Build order: Neon circuit only, until the loop is proven.

## Technical shape

Server-authoritative for everything that decides the race. Clients predict
their own car and their own shots; the server has the final say.

```
ReplicatedStorage/Shared
  Config        tunables
  Remotes       RemoteEvent/Function definitions
  Types         shared type definitions

ServerScriptService/Server
  Main          boot
  RaceService   state machine: Lobby > Countdown > Racing > Results
  CarService    spawning, seats, role assignment, ownership
  CheckpointService  ordered checkpoints, lap and finish validation
  PowerupService     pads, pickup validation, inventory
  WeaponService      projectile spawn, hit detection, damage
  DamageService      car health, slow, spinout, respawn

StarterPlayerScripts/Client
  Main
  CameraController  chase cam, gunner cam
  HudController     speed, lap, held item, damage
  InputController   driving and aiming input
```

### What exists

| Module | Status |
|---|---|
| `Config` | built |
| `CarFactory`, `CarController` | built — hover chassis, two seats, debug-input override |
| `TrackBuilder`, `CheckpointService` | built — ring circuit, ordered checkpoints, laps |
| `Main` (server), `Main` (client) | built — boot, seating, laps, finish, restart, HUD |
| `RaceService`, `CarService`, `PowerupService`, `WeaponService`, `DamageService` | planned, slices B-D |
| `CameraController`, `InputController` | planned |
| `Remotes`, `Types` | planned |

Everything above the two `Main` scripts is a target, not a description of the
tree today. Slice A runs a single car from one boot script.

### Rules that keep it honest

- The client never decides a lap, a hit, or a pickup. It sends intent; the
  server validates against its own positions.
- Checkpoints must be hit **in order**. A missed checkpoint invalidates the lap.
- Pickups validate distance server-side and are consumed atomically, so two
  cars cannot take the same pad.
- Damage is applied on the server only. The client shows effects and nothing else.

### Car physics

Hover chassis, not wheels: `LinearVelocity` + `AlignOrientation` on the
chassis, tuned rather than simulated. Reasons — wheel physics fights you on
kerbs and ramps, replicates badly under latency, and is very hard to make feel
the same for eight players at once. A hover car is predictable, tunable from
Config, and one developer can make it feel good.

Network ownership is *planned* to go to the driver's client so their driving is
responsive; Slice A is server-owned and has not tested a client-owned car yet.
The gunner's aim will be replicated as a target, so their turret looks smooth to
everyone else without moving the car.

## Milestones

1. **Slice A — one car, one lap.** Hover car, two seats, ring track, checkpoint
   order, HUD lap counter. No weapons. Prove the driving feels good.
2. **Slice B — one weapon.** Machine gun plus one pad. Prove the gunner has
   something worth doing.
3. **Slice C — a real race.** Four cars, teams, results, respawn, placement
   weighting.
4. **Slice D — theme pass.** Neon circuit art, sound, track-side signage.

Nothing beyond a milestone gets built until the one before it is playable.

## Open questions

- Does the gunner need a separate camera mode, or does a wider chase cam cover it?
- Should the driver be able to fire a rear-facing horn/defence, or is that the
  gunner's exclusive right? Leaning exclusive: it makes the roles matter.
- Cars per server: 4 (8 players) for a first test, but the layout assumes 6 (12).

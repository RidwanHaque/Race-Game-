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
| 1 | Design + economy | rules v1 written (`GAME.md` → Race rules); economy not started |
| 2 | World | in progress — 44 stud road with tagged walls on both sides, bedroom props built from the path (`TrackProps`); geometry is still parts, so it is queued for a Blender art pass |
| 3 | Models | in progress — HexTech imported, scaled and placed in `Workspace.Cars`; Aquatic and Cybertronian are still Blender-only |
| 4 | Systems | in progress — race state machine, checkpoint validation, HUD binding and the hover car (`CarService`, `CarClient`) in `src/`, gated |
| 5 | UI | in progress — style kit + driver HUD in Studio (`StarterGui.RaceUI`), lobby/vote/car-select drawn by `LobbyClient`, motion pass on cards, chips, countdown, HUD and results; gunner HUD, pause and touch not built |
| 6 | VFX | not started |
| 7 | Audio | not started |
| 8 | QA | not started |
| 9 | Launch | not started — place is linked (`126647410698170`), nothing published |

Nothing gets built past a phase until the phase before it is signed off.

## Decisions so far

- **Visible art is modelled in Blender, not built from parts.** Decided 2026-12-10 after the owner looked at the generated circuit: the geometry and the lap logic held up, the look did not. Script-created parts are now for invisible things (gates, sensors, spawns) and for placing meshes. Every asset gets a headless Blender render that is looked at before import (`tools/render-car.py`), then a second look in Play mode for scale next to the car. Vault: `Racing/10-Pipelines/Blender-First-Modelling.md`.
- **New universe, new place.** Not a PortalPalooza mode.
- **GitHub + Rojo from day one.** Files are the source of truth.
- **Hover chassis**, not wheels — but moved kinematically, not by actuators. The
  `LinearVelocity` + `AlignOrientation` build hit its target speed exactly on an
  empty part and collapsed to a crawl on the real car: a seated player welds a
  client-simulated Humanoid into the assembly, and its replicated CFrame wins the
  tug of war. `CarService` now integrates the position and sets the CFrame each
  step — exact speed, no tipping, one config file to tune. The cost is that world
  geometry does not stop the car yet; a raycast collision response is owed.
- **The car's nose is its local −Z.** `forwardFrom(h) = (sin h, 0, cos h)`,
  `heading = atan2(d.X, d.Z)`, and the body is set with `CFrame.lookAt(pos, pos +
  forward)` so the nose leads. The first build assumed +Z, which is why W drove the
  car tail-first and A/D steered mirrored. Angle helpers live in the header of
  `CarService`; do not flip them without re-measuring travel against the nose.
- **Speed eases, it does not snap.** Throttle sets a target (`MaxSpeed` /
  `ReverseSpeed`) and the car approaches it at `Acceleration`, coasts down at
  `CoastDeceleration`, brakes at `BrakeDeceleration`, and steering fades in with
  speed (`TurnSpeedFloor`) so a parked car cannot pivot on the spot.
- **The driver sits on the model's own brown cushion,** found by dropping a
  marker grid in the cabin and reading the cushion's coordinates off the
  viewport: `DriverSeatX = -1.05, DriverSeatY = 0.2, DriverSeatZ = -0.15`.
  `Model:ScaleTo` is a silent no-op on the playtest avatar (R15, reports the new
  scale, parts never change), so the avatar cannot be shrunk; the seat sits at
  `DriverSeatY = -0.75`, below the cushion, so in first person the eye clears the
  bodywork and the windscreen rail is in frame.
- **A long physics step is clamped.** The console caught steps of 546, 464, 535
  ms right after a script push, decaying back to 55 ms. Integrating one of those
  moves the car dozens of studs in a single frame — that was the "judder". The
  car now integrates at most `MAX_STEP_SECONDS` (50 ms) per step; a hitch makes
  the car lose a little ground instead of teleporting. `ReplicatedStorage.FrameDt`
  carries the worst recent step and R publishes `NetRTTSeconds`.
- **The chase camera frames the car by its own size** (0.85 of its length behind,
  0.45 above) rather than fixed studs, so it cannot drift from the imported mesh.
- **Drift is a velocity vector, not a scripted slide.** The car keeps a horizontal
  velocity that is *not* forced onto its nose: steering turns the heading, grip
  pulls the sideways part of the velocity back in line at `GripRate` (1/s), and
  **Shift** is the handbrake that drops grip to `HandbrakeGripRate` and sharpens
  the lock. It is not Space: Space is Roblox's jump, and jumping while seated
  throws you out of the car, which is exactly what a test found. Measured at top speed: 166°/s of steering with ~15° of slip, and ~38° of
  slide on the handbrake. Turning that is not slippery feels wrong on a hover
  racer, so this is deliberate — tune `GripRate` first if it is off.
- **Chase camera is a smoothed rig with velocity feed-forward.** Plain lerping
  trails a 75 stud/s car by `speed/response` studs (~16), which is why the camera
  read as "miles away" at full speed. The target is now fed forward by the measured
  car velocity so distance stays fixed at 17 studs behind / 6.8 above. **V**
  toggles first person while seated; `ReplicatedStorage.CarCameraMode` ("first" /
  "chase") forces a mode for scripted tests.
- **Plain `Seat`, not `VehicleSeat`,** for both seats. A VehicleSeat runs its own
  vehicle controller and fights anything else that moves the car.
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
- **Cars travel as GLB → Open Cloud Model asset.** The Assets API still refuses
  `.rbxmx`/octet-stream, but a `.glb` Model uploads and approves. The importer
  lands a car at 1 m = 1 stud (3.57× too small) with an arbitrary yaw, so scale,
  orientation and anchoring are corrected after insert. `tools/export-car.py`
  records triangles, metres and facing beforehand so the import can be checked
  against the source rather than eyeballed.

## Race rules (v1)

The contract the code implements. Numbers live in `src/shared/Config.luau`; this is
the shape, not the tuning.

- **Grid:** one car per player, up to six. A race starts when the minimum number of
  players is present (1 while testing, 2 for real).
- **Countdown:** 3 seconds, server-timed. Cars cannot score before `Racing`.
- **Laps:** 3, shown as `LAP n/3`.
- **Gates:** a lap counts only by touching every checkpoint **in order** and arriving
  back at gate 1. Gate 1 is the start/finish line and cars start past it, so
  reversing over the line touches gate 1 while gate 2 is expected — ignored.
  Accepted touches are rate-limited to one per 1.5 s per racer, so sitting on a gate
  cannot farm progress.
- **Integrity:** starts at 100 and is only spent by being hit. Slice 1 has no
  weapons, so it holds at 100; the bar is already live so damage has somewhere to go.
- **Finish:** the race ends when every racer has completed the laps; finishers stop
  being timed. 8 s of results, then back to the lobby.
- **Positions:** server-ranked by laps, then by gates reached, tie-broken by name so
  the HUD does not flicker.
- **Authority:** the server owns phase, lap, place and integrity. Clients read
  attributes and never write them. There are no RemoteEvents in slice 1 — an
  attribute cannot be spoofed and needs no validation; a remote earns its place when
  the gunner starts sending input.

## Ids

| Thing | Value |
|---|---|
| Repo | <https://github.com/RidwanHaque/Race-Game-.git> |
| Studio place | `Place3`, Edit mode, saved to Roblox |
| Place id | `126647410698170` |
| Universe id | `10782278050` |
| UI build in Studio | `ServerStorage.RaceUIBuild` (Builder, Data_HUD, Data_Manifest, AssetIds, PropertySweep) |
| UI ScreenGui | `StarterGui.RaceUI` |
| Car models | `C:\Users\ridwa\Documents\Roblox Blender Projects\Racing Project Models` — `Aquatic Car.blend`, `Cybertronian Car.blend`, `HexTech Car.blend`, plus `arcane` / `cybertron` / `spongebob` `.glb` + brushstroke atlas PNGs |
| HexTech car | asset `116861207258035` (Model), texture auto-imported as `90286253564656`, in place as `Workspace.Cars.HexTechCar`, 8.83 × 5.34 × 14.98 studs, nose on −Z |

## The car

- `Workspace.Cars.HexTechCar`, one mesh, 8.83 × 5.34 × 14.98 studs, nose on −Z.
- Controls: **W/S** or up/down throttle, **A/D** or left/right steer. Input goes
  through one clamped remote (`ReplicatedStorage.Remotes.CarInput`) at 20 Hz; the
  server owns the motion and the client only sends intent.
- 75 studs/s forward (270 km/h on the HUD), 28 reverse, 2.7 rad/s turn. The belly
  sits `HoverClearance = 0.12` above the road it is on, measured from the hull's own
  half-height — measured in Studio as 0.12 studs (it used to be 0.53, which read as
  floating).
- **`body.CFrame.LookVector` is the travel direction.** The car is set with
  `CFrame.lookAt(ridePosition, ridePosition + forward, up)`, so the body looks down
  the track and the chase camera — which sits on the body's own +Z — is behind it.
  W sends throttle +1 and must move the car along `LookVector`. This was flipped
  once to "look away from travel" and W read as reverse on the spot: the camera
  ended up in front of the car. Check it in one number after any change here:
  `LookVector:Dot((gate2.Position - body.Position).Unit)` ≈ 1.
- The car rides the surface: **up** is state, not a constant. A ray cast along the
  car's own up finds the road, the nose is carried around by the same rotation that
  carries up, so the same code climbs ramps, banks and the vertical loop (inside the
  loop, up points at the loop's centre). The ray filter must exclude characters:
  the driver is welded into the seat, and without that the car rides its passenger.
- Two seats: driver forward, gunner backwards. Only the driver seat is wired.
- Debug: set the `ReplicatedStorage` attribute `CarDebugThrottle` (and
  `CarDebugSteer`) to a number to drive the car from the server without a
  keyboard. Unset them to hand control back.

## The bedroom circuit

- The map is generated at run time (`src/server/RoomBuilder.luau`,
  `src/server/TrackBuilder.luau`, `src/server/World.server.luau`): a 520 × 520 stud
  child's bedroom, the car is a 15 stud toy, the teddy is 150 studs tall.
- Room: floor, four walls, window with sky, bed + pillows + blanket, teddy sitting on
  the bed, desk with lamp and monitor, bookshelf, toy chest, rug, giant toy car, toy
  blocks, marbles, and the lobby stage on the floor at the foot of the room.
- Circuit: closed ribbon, `Deck_N` parts in path order, **44 studs wide** (four
  cars abreast). It starts under the desk, climbs a giant open book (rise 42),
  corners sharply past a wall of dominoes, passes through a shoe box, takes the
  vertical loop (radius 44, 88 studs tall) and hills over the rug on a stack of
  books. Four 90° corners, banked 24/10/22/22. 12 checkpoint arches.
- The shape is checked before it ships: a throwaway turtle simulation must report a
  closure gap near zero and bounds inside the room, or the numbers change. Current
  build: 118 segments, x -126..140, z -116..200.
- **A wall down both sides of every segment** (tagged `RaceBarrier`, capped). The
  car is moved by script, so the wall is enforced in `CarService`: the car's
  lateral offset is read in the road segment's own frame and clamped to
  `Width/2 - WallInset` (16 studs). Measured pressing into a wall: 16.5 studs
  including the 4 stud height offset, and the car stayed on the deck.
- Gate 1 is on the first node, so the start line, the lap line and the car's start
  are the same place. The periodic gates keep clear of both ends; otherwise one
  lands on the start line and you see two arches in one place.
- The bedroom has a ceiling, a door with jambs and a handle, curtains and a rail on
  the window, and two posters: the door especially is the human-scale object that
  makes the car read as a toy.
- The design is authored at room size. The old `FOOTPRINT_SCALE = 0.8` is gone:
  scaling the path moved it off the props fitted to it.
- Items: 60 crates in rows of five along the track, tagged `RaceItem`, respawning
  after `ItemLifetime`. Kinds alternate Bolt / Boost / Shield. Crates are 4.2
  studs and cut at 45°: 6 stud neon cubes read as a glowing wall across the road.
- Scenery that the track runs over is built by `src/server/TrackProps.luau` from
  the path itself: the book ramp, its spine and book-pile supports, the shoe-box
  tunnel with its lid and label, the dominoes outside the sharp corner, and the
  book stack under the hill. Move a node and the toys move with it.
- Map vote changes the circuit variant (mirror X, or swap X/Z) **and** the lighting
  (`Config.Maps`: Saturday Morning, Rainy Afternoon, After Bedtime).

## Items

- Pickup is server-side proximity against the hull's box, not `Touched`: a `Touched`
  event does not fire reliably for an anchored, non-collidable hull.
- `ReplicatedStorage.Remotes.UseItem` (E) — the server checks the sender is in the
  car, and that the gunner is the one spending it when a gunner is seated.
- Boost multiplies the car's target speed for 2.5 s (`BoostUntil`). Bolt fires a
  visible projectile. Shield puts a ForceField bubble on the car for 6 s.

## Lobby flow

- `Lobby.server.luau` is the state machine: `Lobby` → `Vote` (20 s) → `CarSelect`
  (16 s) → `Race`. Everything is published as attributes (`GamePhase`, `PhaseEndsAt`,
  `VoteCountN`, per-player `Vote`, `CarPreset`) so any client can render it.
- `LobbyClient.client.luau` draws it natively (dark backdrop, cream card, teal header,
  colour chips per map/car). Play / vote / pick are requests on
  `Remotes.LobbyAction`; the server decides.
- Race start is gated on `ReplicatedStorage.RaceArmed`, which only the lobby sets, so
  a race can never start while people are still voting.
- Checkpoints resolve the *driver* of the car that crossed (the car is not a
  character), and are also polled at 10 Hz because `Touched` is unreliable for the
  hull.
- A race ends on `RaceSeconds` (240) even if nobody finishes, then the lobby takes
  everyone back and a new vote can start. `RaceSecondsOverride` on
  `ReplicatedStorage` shortens it for testing.
- `RaceArmed` is an **arm, not a flag**: `RaceService` clears it the moment it
  starts a race. Both loops wait on their own restart timers, so a stale `true`
  would otherwise arm a second race nobody asked for while the lobby is still
  handing characters back.
- The race service moves the car to `StartCFrame` (published by the world) when it
  takes the arm, so every race starts on the line with a countdown, not wherever
  the last one stopped.

## Falling off

- The loop is the one place you can leave the road, and leaving it used to be
  permanent: an inverted car's own `up` points at the sky, so its ground probe
  could never find the floor. After 0.35 s of air the car now levels out toward
  world up and looks for a floor straight down, so it lands.
- Grip only applies on the ground: in the air the same damping was holding the
  fall to a steady 45 studs/s instead of letting gravity build it up.
- Below `Car.FallResetY` (-80) the car is put back on the last gate it crossed.
  **R** asks for that reset while seated (`Remotes.CarRespawn`).
  `Remotes.CheckpointHit` is the link: `RaceService` fires it on every accepted
  gate, `CarService` creates and listens to it. It must exist, or the checkpoint
  never moves and every reset goes back to the start line (that is what happened
  before the second audit).
- A respawn lifts the car 2 studs and keeps the gate as the checkpoint, so
  repeated resets do not creep upward.
- Air speed is capped at 400 studs/s so a step can never outrun the ground probe.

## Items, revised

- The item belongs to whoever is *shooting*: the gunner's socket when a gunner is
  seated, otherwise the driver's. `UseItem` spends the sender's own socket, so
  the role check is implicit. Two-client play is untested (one Studio client).
- The boost is published as `BoostMultiplier` on `ReplicatedStorage` and read by
  `CarService`, so there is one number, not two.

## Parked (do later, don't lose)

- **Spin the wheels.** They are baked into the car's single mesh, so there is
  nothing to rotate. Needs the wheel meshes split out in Blender and re-exported,
  then a motor per wheel in `CarService`. Vault note: `Racing/10-Pipelines/
  Spinning-Wheels.md`. Next good moment: once the car has a real circuit.

## Open questions

- Does the gunner need a separate camera, or does a wider chase cam cover it?
- Can the driver defend at all, or is that exclusively the gunner's job?
- Cars per server: 4 (8 players) for a first test; the layout assumes 6 (12).

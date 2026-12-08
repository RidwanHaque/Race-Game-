# Tunables

Every balance number lives in `src/shared/Config.lua`. Change it there, never in
a system file, and the HUD, server and future tests all follow. Part sizes and
constraint gains (chassis 8x1.6x16, seat spacing, `Responsiveness`, force
limits) are still hardcoded in `CarFactory`, because they are shape rather than
balance — moving them is Slice D work if the car ever needs a second model.

## Vehicle

| Setting | Value | What it does |
|---|---|---|
| `maxSpeed` | 105 | Top speed, studs/s |
| `reverseSpeed` | 30 | Reverse cap |
| `acceleration` | 70 | Studs/s gained per second |
| `coastDeceleration` | 30 | Slowdown with no throttle |
| `brakeDeceleration` | 110 | Slowdown holding backwards while moving |
| `turnRate` | 1.7 | Radians/s at full lock and speed |
| `minSpeedFactor` | 0.4 | Share of turn rate available near standstill |
| `hoverHeight` | 4 | Chassis centre above the road |
| `hoverStiffness` | 9 | Spring gain — proportional only, see note |
| `hoverMaxCorrection` | 60 | Clamp on hover velocity |
| `hoverRayLength` | 30 | How far below the car the ground probe looks |
| `fallAcceleration` | 140 | Drop rate with nothing underneath |
| `outOfBoundsY` | -40 | Below this the car returns to its last gate |

## Track

| Setting | Value | What it does |
|---|---|---|
| `radius` | 150 | Circuit radius |
| `segments` | 24 | Corners, and therefore checkpoint count |
| `width` | 28 | Road width |
| `thickness` | 2 | Road slab thickness |
| `wallHeight` | 6 | Barrier height **from the road surface** |
| `wallThickness` | 1 | Barrier slab thickness |
| `gateHeight` | 14 | Checkpoint gate height |
| `gateThickness` | 6 | Gate depth — must exceed one frame of travel |

Three of those are load-bearing rather than taste:

- **`wallHeight` is measured from the road top.** Sized from the segment centre
  the barrier tops out at 2 studs, the chassis underside hovers at 3.2, and the
  car drives straight over the wall.
- **`gateThickness` must beat one frame of travel.** At `maxSpeed` the car
  covers 1.75 studs a frame; a thin gate can be stepped clean over.
- **Hover has no damping term, and that is deliberate.** The vertical velocity
  is commanded through `LinearVelocity`, so the body already moves exactly as
  asked; adding derivative gain feeds the previous command back in and the car
  oscillates between the road and ten studs up.

## Race

| Setting | Value |
|---|---|
| `laps` | 3 |
| `restartDelay` | 6 | Seconds the FINISH screen holds before the next race |

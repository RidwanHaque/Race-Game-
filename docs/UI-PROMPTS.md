# UI — how it gets made, and what to ask Gemini for

> **Status:** `ui/` exists — style kit (`style.html`) and driver HUD (`hud.html`),
> designed as HTML and reviewed, not yet exported or imported. Nothing in
> `src/client` yet. `GAME.md` owns what is actually built.
>
> **Direction (decided):** tropical cartoon. Bright island circuit, warm sand,
> lagoon teal, mango/hibiscus accents, chunky dark-brown outlines, rounded
> shapes. No neon, no sci-fi, no glass panels, no chamfers, no scanlines.
> World and UI share it.

## Are we doing this wrong?

No. HTML is the *required* first step in the UI skill vendored in this repo
(`.agents/skills/roblox-ui-maker`): every screen, including runtime pieces like
toasts and touch buttons, is designed in HTML, approved by you, then exported
into native Roblox instances. Gemini giving you HTML is that step working.

What was wrong was my framing, in three ways:

1. **A Gemini HTML file is a picture, not a deliverable.** It has none of the
   export contract the converter reads (`grp()`, `data-n`, `data-btn`,
   `data-opens`, `hid`, `.plate`, `.ot`). So none of it can be imported as-is:
   ~90% of the CSS gets thrown away and someone rebuilds it by hand. That is the
   whole reason it feels like a dead end.
2. **We designed screens before choosing a look.** The skill's order is style
   reference → tokens → kit → first screen. We did screens → theme. That is
   backwards, and it is why the first set had to be thrown out.
3. **Nine screens was speculative.** Slice A needs the driver HUD and the
   countdown. Building a lobby, results, pause and touch UI for a game that does
   not drive yet is decoration, not progress.

Gemini cannot touch Studio unless something connects it, so it can never hand
you a working GUI. The output that *does* land in Studio is a `.rbxmx` bundle,
and that is produced by this repo's pipeline, not by a chat model.

## The route we should use (recommended)

1. **Reference.** One or two screenshots of a game look you like, or a generated
   mood image. Saved as `ui/ref.png`. This is the only design input the skill
   requires.
2. **Tokens.** `scripts/read_reference.py` reads the palette, outline widths,
   radius, texture and type into CSS variables. Tropical preset first, reference
   tweaks second.
3. **Kit.** `ui/style.html`: palette, type, one treatment per element type
   (stat block, bar, badge, card, plate, socket, button). You check this once.
4. **Screens in `ui/build.py`.** Generated HTML with export markers. You review
   at 1920×1080 and on a phone layout. Nothing is imported before you say yes.
5. **Export.** `export.mjs` → `gen.py` → upload ledger → `bundle.py` →
   `GameUIBuild.rbxmx` → Studio import → `Builder.fit()` twice.
6. **Verify.** Offline mock diff, property sweep at PC/phone sizes, then a
   playtest. A screenshot or it did not happen.

The reason this is the right route: steps 5 and 6 are mechanical and repeatable,
and step 4 is the only part that needs taste. Gemini helps with taste; the
pipeline is what makes it a game.

Alternatively, in order of how much I would trust the result:

| Route | Good | Bad |
|---|---|---|
| This repo's pipeline (above) | Reproducible, verifiable, tokens shared with the world | Screens are generated, not hand-placed |
| Studio Assistant with your Gemini API key | Talk to it inside Studio, it edits the data model directly | No export contract, no fit pass; output is whatever it invents, and someone still has to make it responsive |
| Figma + a free importer (Porter Buddy, UILint, FigBloxUI) | Real visual editing, native frames land in Studio | Extra tool and account, imports still need scale/phone/fit work, and our tokens live in CSS |
| Gemini writes `.rbxmx` XML directly | One file, double-click into Studio | Hand-authored XML with no validation; one wrong property and the whole import fails |

## Style block — tropical cartoon

Use this in every prompt. It is the token set the pipeline will carry.

```
DIRECTION
Bright tropical cartoon: a sunny island race, painted signage, chunky rounded
shapes, thick warm outlines. Think beach-town arcade racer, not sci-fi HUD.
Readable at a glance, friendly, slightly toy-like. Depth comes from thick
outlines, a darker lip under every plate and a hard offset shadow — not from
glows, blur or transparency.

COLOURS
outline / ink   #3B2314  (warm dark brown; never pure black)
panel           #FFF4DC  (sand cream, 92-96% opaque)
panel-2         #FFE7BC  (deeper sand)
text            #3B2314
muted           #8A6A4F
driver          #12B5A5  (lagoon teal)
gunner          #FF8A3D  (mango)
danger          #E8453C  (hibiscus red)
ok              #4CAF50  (palm green)
boost           #B24BD8  (bougainvillea)
sun             #FFC93C
sky             #6FD3F2
deep            #0E7C86  (deep water, for shadows inside panels)

TYPE
Display + numerals: Fredoka One (rounded, heavy). Labels and body: Nunito 800.
Labels 14px uppercase with .08em spacing (not 10px micro-type: cartoon UI reads
big). Values 48-96px. Numbers tabular so nothing jitters.
Text gets a 3px #3B2314 outline only on display type over the world, never a
glow.

SHAPE
Corner radius 28px on panels, 20px on plates, 40px on pills. Outline 6px at
design scale. Under each plate: a 10px darker lip, then a 4px hard offset
shadow. Rounded, never chamfered, never skewed.

TEXTURE
Optional low-opacity canvas grain or wood grain on header plates only.
No studs unless the reference has them. No scanlines, no noise over text.

LAYOUT
48px margin inside Roblox's safe area. Keep the centre 40% clear on any screen
that sits over driving. Max three focal points. Role colour (teal / mango)
identifies whose screen it is at a glance.

RULES
Inline CSS and inline SVG only, no external fonts, images, scripts or CDNs, no
emoji, no lorem ipsum. Fixed 1920x1080 stage, pixel units, one artboard per
state. Every element that becomes a Roblox Instance gets data-name="Pascal" and
a wrapper with data-anchor="TL|TC|TR|BL|BC|BR|CENTER"; anything the game toggles
gets class "hid" plus .hid{opacity:0}.
```

## Screens, and only these for now

| # | Screen | Needed for | When |
|---|---|---|---|
| 1 | Driver HUD | Slice A | now |
| 2 | Race overlays (countdown, lap, finish, respawn) | Slice A | now |
| 3 | Gunner HUD | Slice B | after the car drives |
| 4 | Powerup slot + pickup toast | Slice B/C | with the weapon |
| 5 | Lobby / seat select | Slice C | when teams exist |
| 6 | Results | Slice C | when places exist |
| 7 | Pause + settings | Slice C | when leaving matters |
| 8 | Touch controls | Slice C | before a phone test |
| 9 | First-race card | Slice C | onboarding |

Deferred on purpose: shop, currency, inventory, battle pass, leaderboards,
chat. None of them exist in the design.

---

## Prompt 0 — style reference image

Use image generation, not code. This becomes `ui/ref.png`; the tokens above are
read against it.

```
A screenshot-style mockup of a video game HUD for a bright tropical kart racer,
1920x1080, over a sunny island coastal road: turquoise water, palm trees,
painted beach-town buildings, warm sand.

HUD in the corners only, centre of the frame clear of UI:
- bottom left: a chunky cream speedometer plate with a big rounded dark-brown
  number, a small teal boost bar under it
- top left: a lap/position plate, cream with a thick dark-brown outline and a
  darker lip underneath, small palm-green "LAP 1/3"
- top right: a car damage plate with a segmented bar
- bottom right: an empty item socket, dashed outline

Style: cartoon, thick 6px warm dark-brown outlines, 28px rounded corners, flat
cream plates with a subtle painted texture, hard offset shadows, no glow, no
glass, no sci-fi. Rounded display lettering. Cheerful, toy-like, readable at a
glance. No text baked into decorative art beyond short labels.
```

## Prompt 1 — driver HUD (P0)

```
[STYLE BLOCK]
Continue the racing UI in this style. Output ONE self-contained HTML file:
1920x1080 artboards stacked vertically, one per state, each
<section class="screen" data-state="...">. No explanation, no external assets.

CONTEXT
Two players share one car. This is the DRIVER's screen: speed, position, lap,
damage, held item. The gunner has their own screen; nothing here is about
aiming. The centre is the road.

LAYOUT (48px margin)
BOTTOM-LEFT "SpeedCluster": cream plate, radius 32, 6px outline, 10px lip;
speed 96px Fredoka in dark brown, unit "KM/H" 16px muted; below it a 3-segment
boost bar in bougainvillea with a small "BOOST READY" label.
TOP-LEFT "PositionStack": "P2" 64px with "/4" 20px muted; "LAP 1/3" row; race
time "00:42.18" 18px muted.
TOP-CENTRE "LapProgress": 560x18 cream track, 6px outline, 24 rounded checkpoint
pips, filled portion in lagoon teal, "START"/"FINISH" 12px at the ends.
TOP-RIGHT "IntegrityBlock": label "INTEGRITY", value "92%", 10 rounded segments;
last three turn hibiscus red when low.
BOTTOM-RIGHT "ItemSocket": 220x120 cream card, dashed 4px outline, "NO ITEM".
CENTRE-TOP "WarningBanner": space reserved, hidden in the normal state.

STATES
1 normal, 2 boosting, 3 damaged at 28%, 4 wrong way (red banner + soft red
vignette at 12%), 5 lap complete ("LAP 2/3" flash + "00:41.02" delta).

CONSTRAINTS
No crosshair, no minimap, no times list. Max three focal points. Runtime
elements get data-name and "hid" where hidden.
```

## Prompt 2 — race overlays (P0)

```
[STYLE BLOCK]
Same style. ONE self-contained HTML file, 1920x1080 artboards, centre-only
overlays on a 30% warm-brown scrim that fades out at the edges.

ARTBOARDS
1 "3" — 320px rounded numeral with a paint-splash ring around it, one third
  filled.
2 "2", 3 "1" — same, ring progressive.
4 "GO" — 320px in palm green, ring complete, small "LAP 1/3" under it.
5 "FINAL LAP" — 96px mango banner on a cream plate with a dark lip.
6 "FINISH" — "1st" 200px over FINISH 48px, three muted rows: "BEST LAP
  00:39.84", "TOTAL 02:04.11", "NEXT RACE IN 6".
7 "RESPAWNING" — 48px with "2.0" counting down 96px, and "2s PENALTY" muted.
8 "WRONG WAY" — 72px hibiscus red with two chunky chevrons pointing back.

RULES
Centred on 960,540 with transform. Tabular numerals. No buttons. Every element
data-name, every artboard data-state.
```

## Prompt 3 — gunner HUD (P1)

```
[STYLE BLOCK]
Same style, but this is the GUNNER's screen, who sits backwards. ONE HTML file,
1920x1080 artboards, centre-focused. Accent colour is mango; the driver's screen
is lagoon teal, so the two are never confused.

LAYOUT
CENTRE "Reticle": 220px ring, 5px teal, four 24px ticks, 6px centre dot; a
120px inner ring shows lock progress.
BOTTOM-CENTRE "WeaponBlock": cream plate, label "MACHINE GUN", 420x14 heat bar
running palm green -> mango -> hibiscus, "HEAT 42" and "HITS 7" beneath.
AROUND RETICLE "DamageArcs": four 90-degree arcs at 400px radius, one per
quadrant, only for the quadrant fire came from.
TOP-LEFT "RoleBadge": mango pill "GUNNER" + "CAR 3" muted.
TOP-CENTRE "LapChip": small "LAP 1/3".
TOP-RIGHT "StatusStack": pills "SHIELD" (palm) and "DISABLED" (hibiscus), each
hideable.
BOTTOM-RIGHT "ItemSocket": filled cream card, icon, name, "FIRE [E]" chip.
NEAR RETICLE "HitMarker": four chunky ticks + "+12".

STATES
1 idle, 2 firing (heat 62), 3 overheated (bar red, reticle dimmed, "OVERHEAT"),
4 lock acquired (brackets snap out, inner ring mango, "LOCK"), 5 hit confirmed,
6 under fire from rear-right (arc + vignette), 7 disabled ("DISABLED 4s" 72px,
reticle desaturated).

RULES
No speed, no throttle, no position. Heat is the readable resource, not ammo.
Every runtime element data-name; hidden ones "hid".
```

## Prompt 4 — powerup slot + pickup toast (P1)

```
[STYLE BLOCK]
Same style. ONE HTML file with two rows: driver variant and gunner variant.

DRIVER
- empty socket 220x120, dashed
- filled socket: 96px icon, item name 20px, "HOLDING" muted
- pickup toast, top-centre, 420x70 cream plate: 40px icon, "PICKED UP" 12px
  above "HOMING MISSILE" 20px, a mango progress rule draining over 2s

GUNNER
- filled socket same geometry, bottom row is a "FIRE [E]" chip in mango
- an "EMPTY" frame right after firing, with a 200ms cream flash

ITEM ICONS — inline SVG, 3px stroke, currentColor, chunky and rounded, no emoji,
no text inside: homing missile (rocket + chevrons), mine (disc + spikes), oil
slick (droplet + ripple), machine gun (three bullets), shield, boost (double
chevron), EMP (rings + bolt).

ALSO
One artboard "toast over race": the toast at 48px below the top safe area over a
blurred bright coastal road stand-in, HUD corners dimmed to 40%.

RULES
One icon family. No rarity system beyond a 2px edge colour. Every element
data-name.
```

## Prompt 5 — lobby / seat select (P1)

```
[STYLE BLOCK]
Same style. ONE HTML file, 1920x1080.

CONTEXT
Eight players, four cars, two per car: driver and gunner. This screen picks a
seat and readies up.

LAYOUT
TOP "Header": "RACING" 40px over "ISLAND CIRCUIT" muted.
LEFT 60% "CarList": four cream rows, 112px, each with a 8px car-colour swatch,
"CAR 1", and two seat cells DRIVER / GUNNER — empty ("+ SEAT"), you ("YOU",
teal outline), or taken (name + "READY" pill).
RIGHT 40% "TrackCard": 16:9 cream card with one continuous SVG circuit outline
in lagoon teal, "3 LAPS", "8 PLAYERS", "NO WEAPONS YET" rows, and the hint
"Driver: throttle and line. Gunner: everything behind you."
BOTTOM "ReadyBar": "YOU ARE: GUNNER, CAR 1", primary "READY", secondary
"CHANGE SEAT".

STATES
1 browsing, 2 seat selected, 3 ready ("WAITING 5/8"), 4 starting ("STARTING IN
3", everything dims to 40%).

RULES
No chat, shop, currency or levels. Max 8 seats. Every element data-name.
```

## Prompt 6 — results (P1)

```
[STYLE BLOCK]
Same style. ONE HTML file, two 1920x1080 artboards.

LAYOUT
TOP "ResultHeader": "FINISH" 24px muted over winner line "CAR 3 — 02:04.11"
48px.
CENTRE-LEFT "Podium": three cream plinths, 1st tallest, car-colour band,
"1st/2nd/3rd", car number, driver and gunner names.
CENTRE-RIGHT "ResultTable": four rows — PLACE, CAR, DRIVER, GUNNER, BEST LAP,
TOTAL; your row has a 4px teal left edge and a slightly warmer panel.
BOTTOM "NextBar": "NEXT RACE IN 6" with a draining rule, "RACE AGAIN",
"LEAVE".

STATES
1 results, 2 waiting for the last car (row 4 shows "—" with a pulsing dot).

RULES
No confetti, stars, currency or XP. Best lap is the only extra time column.
Every element data-name.
```

## Prompt 7 — pause + settings (P2)

```
[STYLE BLOCK]
Same style. ONE HTML file, two 1920x1080 artboards.

LAYOUT
55% warm-brown scrim. Centred cream panel 720x640, radius 32, dark lip.
Header "PAUSED" 40px, "CAR 3 — GUNNER" muted 14px.
Rows 68px, 1px sand separators:
RESUME (primary full width) / AIM SENSITIVITY slider at 55 / INVERT AIM toggle
on / CAMERA SHAKE 3-position control / MASTER VOLUME slider at 70 / LEAVE RACE
outlined in hibiscus.
Footer hints "ESC RESUME", "DPAD NAVIGATE" 12px.

STATES
1 pause, 2 leave confirm: 520x280 card "LEAVE RACE?" + "You lose your
position." + "STAY" / "LEAVE".

RULES
No tabs, no graphics menus, no rebinding. Every interactive element data-name
and a 4px teal focus ring.
```

## Prompt 8 — touch controls (P2)

```
[STYLE BLOCK]
Same style. ONE HTML file, two 844x390 landscape artboards side by side.

DRIVER
Left thumb: 150px steering arc with a 64px knob, "STEER" 11px. Right thumb:
88px "GO" and 72px "BRAKE" stacked. Above left thumb: 56px "BOOST" with a
3-segment ring. Top-left: "P2/4" 24px + "LAP 1/3" 12px. Top-right: 120x8
integrity bar. Above the pedals: 64px item socket, read-only.

GUNNER
Right thumb: 92px mango "FIRE" with a hold ring. Left thumb: 64px "ITEM".
Centre: 120px reticle, same silhouette. Top-left "GUNNER" chip. Bottom-centre:
240x8 heat bar.

RULES
44px minimum targets, nothing within 24px of an edge, labels >= 11px, high
contrast. No joystick base plate — the steering arc only. Every element
data-name.
```

---

## Before any of this is built

- One style reference in `ui/ref.png` (or say "use the tropical preset").
- The icon source. The skill takes icons from one licensed pack you own, never
  emoji and never AI-drawn; powerup glyphs may need mapping to the closest pack
  icon. Tell me which pack, or pick one before the gunner HUD.
- The font check in Studio: `FredokaOne` and `Nunito` are the intended families;
  confirm both resolve before screens are approved.

## If you keep using Gemini

Let it explore the look freely — it is cheap and fast. Treat every file it
returns as a **comp**, not code: `ui/ref.png` or a layout idea. Then the screen
is rebuilt in `ui/build.py` with the export markers so it can actually become
instances. Keep the same style block in every prompt so the screens share one
palette; drift between screens is the failure mode the whole pipeline exists to
prevent.

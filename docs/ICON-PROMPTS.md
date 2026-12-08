# Missing icons — prompts and rules

> **Best practice, short version:** AI-generated icons are the *last* resort, not
> the first. The UI skill's rule is one licensed icon pack per project, never
> AI-drawn icons, because generated sets drift in stroke weight, corner rounding
> and silhouette between images, and a HUD with two icon languages looks cheap.
>
> Order of preference:
> 1. A second licensed pack that has the glyphs (monochrome SVG is ideal, so we
>    can tint to our brown). One pack per *role*: menu glyphs from
>    `no_outline`, game-object glyphs from the new set.
> 2. I draw the 12 as one SVG family to a single spec — same weight, same
>    rounding, tinted with `ImageColor3`. Deterministic, tiny, no licence issue.
> 3. AI generation, treated as **drafts**: generate to the strict spec below, I
>    threshold the white to alpha, thin/thicken to one stroke weight, and
>    re-tint. Expect to discard a third of them.
>
> AI is genuinely good at #3's *ideas* (a spiky mine, a rocket with fins) and
> bad at consistency, which is the thing that matters here.

## What is actually missing

`no_outline` covers menu/HUD verbs (play, settings, trophy, warning, coin,
check, arrow, sound, lock, close) and three we already use (`action_aim`,
`lightning_bolt`, `stats`). It has **no** game-object glyphs:

| slug | used by | what it must read as |
|---|---|---|
| `missile` | powerup slot, hit feed | rocket with fins, small flame |
| `mine` | powerup slot | spiked disc, flat, obvious |
| `oil_slick` | powerup slot | droplet over a puddle ripple |
| `machine_gun` | gunner HUD, item | three bullets or a barrel, side view |
| `shield` | gunner HUD status | heater shield, blank face |
| `boost` | driver HUD | double chevron pointing up |
| `emp` | powerup slot | concentric rings with a bolt |
| `flag` | lap / finish overlay | checkered flag on a pole |
| `speedometer` | driver HUD (optional) | half-dial with a needle |
| `steering_wheel` | lobby, driver seat | three-spoke wheel |
| `turret` | lobby, gunner seat | mounted gun on a ring base |
| `wrench` | integrity / repair | open-end wrench, 45° |
| `podium` | results | three steps, 1 tallest |

## Master prompt (paste first, then one icon per message)

```
You are drawing icons for a cartoon tropical kart-racing game UI.

Draw ONE icon per image, 1024x1024, centred, with 12% empty margin on all sides.

FLAT TWO-TONE ONLY: shapes filled #3B1D0A (dark warm brown) on a pure white
background (#FFFFFF). No other colour. No gradients, no shading, no highlights,
no reflections, no glow, no drop shadow, no texture, no paper or noise, no
background scene, no text, no numbers, no watermark, no border or frame around
the image.

STYLE: chunky cartoon, thick uniform strokes about 7% of the image width,
rounded stroke ends and joins, simple bold silhouette that still reads at 48
pixels. Solid shapes are allowed where they make the silhouette clearer.

CONSISTENCY: every icon you draw must use the same stroke weight, the same
corner rounding and the same visual density. No perspective, no 3D, no isometric
view: straight-on, flat, front or side view.

Output the image only.
```

## Per-icon prompts (append to the master prompt)

- **missile** — "A homing missile pointing up and to the right: a rounded
  bullet-shaped body, two triangular tail fins, a small flame at the back. Side
  view, flat."
- **mine** — "A naval mine seen from above: a round disc with eight short
  triangular spikes evenly spaced around the rim and one small circle in the
  middle. Flat, straight-on."
- **oil_slick** — "A fat droplet above a wide flat puddle, with two curved
  ripple lines under the puddle. Front view, flat."
- **machine_gun** — "Three rifle bullets side by side, upright, rounded tips,
  seen from the side. Flat."
- **shield** — "A heater shield (wide at the top, pointed at the bottom) with a
  plain face and a 6px inner border line. Front view, flat."
- **boost** — "Two thick chevrons stacked, both pointing up, rounded ends.
  Flat."
- **emp** — "Three concentric circles with a lightning bolt through the middle.
  Front view, flat."
- **flag** — "A checkered racing flag on a short pole, waving once, seen from
  the side. The checkers are a 3x3 grid. Flat."
- **speedometer** — "A half-round gauge with tick marks around the inside edge
  and a short needle pointing up-right. Flat."
- **steering_wheel** — "A racing steering wheel, front view: a thick ring, a
  centre hub and three spokes. Flat."
- **turret** — "A gun turret seen from the side: a short thick barrel on a
  rounded ring base. Flat."
- **wrench** — "An open-end wrench lying at 45 degrees, rounded handle, two
  flat jaws. Flat."
- **podium** — "Three rectangular steps, the middle one tallest, with a small
  star above the middle step. Front view, flat."

## Folder convention

Put finished PNGs in one folder, named by slug:

```
C:\Users\ridwa\Documents\roblox icon packs\racing\
    missile.png  mine.png  oil_slick.png  machine_gun.png  shield.png
    boost.png    emp.png   flag.png       speedometer.png  steering_wheel.png
    turret.png   wrench.png podium.png
```

1024×1024 or 512×512, PNG, white background is fine — do not try to cut it out
yourself. I run the same copy step with a second mapping, convert white to
alpha, re-tint to `#3B1D0A`, and normalise stroke weight so the set matches
`no_outline`'s density.

Do not rename files after they are uploaded: the slug is the asset-ledger key.

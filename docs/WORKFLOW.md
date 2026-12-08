# Workflow

What this project uses to build a Roblox game with an agent, why each piece is
here, and what was deliberately left out. Reviewed 8 December 2026.

## The stack

| Layer | Tool | Why this one |
|---|---|---|
| Sync | **Rojo 7.7.1** (rokit) | Files are the source of truth, diffs work, CI can build. Script Sync can't round-trip attributes/tags. |
| Toolchain | **rokit** | Pins every binary in `rokit.toml`, one `rokit install` on any machine. |
| Format | **StyLua 2.6.0** | Deterministic formatting, so diffs are about behaviour. |
| Lint | **selene 0.33.0**, `std = "roblox"` | Catches the Roblox-specific footguns the compiler allows. |
| Types | **luau-lsp 1.70.1** | Strict Luau analysis against a Rojo sourcemap. |
| Studio bridge | **Roblox Studio MCP** (built in) | Reads and edits the DataModel, runs Luau in Edit/Server/Client, playtests, reads the console, captures the viewport. The only way to verify a change actually works. |
| Agent skills | **studio `rbx-*` + `.agents/skills/`** | Current engine guidance. See below. |

## The four gates

`./scripts/check.sh` is the only place this list lives. In order:

1. **Format** — `stylua --check src`.
2. **Lint** — `selene src`, `std = "roblox"`, warnings are failures.
3. **Build** — `rojo build default.project.json -o build/race.rbxlx`.
4. **Types** — `luau-lsp analyze` against a Rojo sourcemap and the pinned
   Roblox definitions. The analyzer applies strict checking itself; `.luaurc`
   records the same mode so editors and the CLI agree. Any diagnostic fails the
   gate, so a run that prints a problem can never read as passed. Vacuous (and
   said so) while `src/` has no Luau.

The same script runs in CI (`.github/workflows/ci.yml`). Between them they catch
syntax, lint, type and build breakage; they cannot catch "the car drives badly"
or "it looks wrong". Only a playtest and a screenshot do that.

## Skills: what is installed and why

Third-party packs are **vendored** into `.agents/skills/` and committed, pinned
by commit SHA, MIT licensed. That means the workflow travels with the repo, works
offline, and cannot silently change under us. Refresh deliberately with
`./scripts/update-skills.sh`.

### 1. Roblox's own skills — first-party, always current

Studio's MCP exposes 14 `rbx-*` skills. They are dated against the Studio
release you are actually running, so they beat any vendored pack on engine facts.
Load with `list_roblox_skills` then `get_roblox_skill`.

`rbx-docs-search`, `rbx-debug`, `rbx-perf-profiling`, `rbx-network-simulator`,
`rbx-device-simulator-lua`, `rbx-unit-test`, `rbx-scene-analysis`,
`rbx-import-asset`, `rbx-open-cloud-usage`, `rbx-permissions`,
`rbx-instrument-analytics`, `rbx-configs-experimentation`,
`rbx-ugc-validation`, `rbx-create-skill`.

### 2. EL4CTEO/roblox-skills — the main reference pack

<https://github.com/EL4CTEO/roblox-skills> · 23 skills · MIT · CI-verified ·
`726361be`

The strongest general pack found. Every Luau example is type-checked in CI,
deprecated APIs are flagged weekly, and releases track Studio versions (v1.1.4
was "Studio 0.748, November 2026"). Skills are ~150 tokens of routing plus a
reference body, so the whole pack costs almost nothing until used. Covers Luau,
architecture, networking, security, physics, UI, world building, testing,
performance, code review and the Studio MCP loop.

### 3. RoClicks skills — the production and art pack

<https://roclicks.gg/skills> · <https://github.com/zriptic/roclicks-skills> ·
MIT · `a8b66c1b`

Three taken, because they cover what the code packs do not:

- `roblox-game-pipeline` — the conductor: phases from concept to launch, each
  with a produced artefact and an approval gate. Ships a `GAME.md` tracker,
  which is why this repo has one.
- `roblox-ui-maker` — designs UI in HTML against a style reference, then builds
  a real `ScreenGui` with Luau. This is the answer to "the HUD looks like crap".
- `studify` — stud-style building recipes: palette, materials, silhouette, and
  a screenshot-checked workflow for matching a reference. This is the answer to
  "the world looks like crap".

Not taken from the same pack: `roblox-vfx`, `roblox-game-score`,
`roblox-trailer` (useful later, not now) and the `meshlab` toolkit (needs a
different Python pipeline).

## What was evaluated and left out

| Candidate | Verdict |
|---|---|
| [gogolumo/rbsmithy](https://github.com/gogolumo/rbsmithy-roblox-claude-skill) | **Skip for now.** Good production guardrails and a solid Blender→MeshPart workflow, but the free edition is one large skill covering ground EL4CTEO already covers with 23 focused ones. The useful half (3D asset forge) is only worth loading when we actually model custom cars. MIT. |
| [SyphoDev-yt/roblox-ai-skills](https://github.com/SyphoDev-yt/roblox-ai-skills) | **Optional, asset stage only.** Wide scope (mesh gen, textures, VFX, animation) but young — 5 commits — and every stage needs Python 3.11+, Blender 4.x and a Hugging Face account. Its `roblox-map` skill ("prove a map is playable") is the interesting part. Revisit when we need generated meshes. |
| [Roblox avatar & UGC creator](https://mcpmarket.com/tools/skills/roblox-avatar-ugc-creator) | **Skip.** Avatar accessories, cages, 4,000-triangle limits. Nothing to do with a racing game. 2 GitHub stars. |
| [MSayib/roblox-dev-skill](https://github.com/MSayib/roblox-dev-skill) | **Runner-up.** The most current single skill found (verified against Studio 0.749 on 6 Dec 2026, 20 references, type-checked examples) and the best if we ever want one big curated file. Overlaps EL4CTEO heavily; Studio's own `rbx-*` skills already cover the currency angle. Keep in reserve. |
| [TabooHarmony/roblox-brain](https://github.com/TabooHarmony/roblox-brain) | **Runner-up.** 29 skills in four libraries, `npx skills add TabooHarmony/roblox-brain`. Comparable to EL4CTEO; EL4CTEO won on CI type-checking and release cadence. |
| [JoCoding-Inc/roblox-skills](https://github.com/JoCoding-Inc/roblox-skills) / [RoDesignerAI/roblox-skills](https://github.com/RoDesignerAI/roblox-skills) | **Not now.** Same lineage, aimed at market research and store art. `roblox-match-flow` and `roblox-combat-tools` become relevant at the weapons/multiplayer stage. |
| [andrian-syh/roblox-best-practices-skill](https://github.com/andrian-syh/roblox-best-practices-skill) | **Skip.** A 12-rule coding standard; EL4CTEO's `roblox-luau` and `roblox-code-review` already say it, with more depth. |

Rule of thumb applied: adopt a pack only if it adds an area nothing else covers.
Two packs that both explain RemoteEvents are one pack plus noise.

## MCP servers in play

| Server | Use |
|---|---|
| `Roblox_Studio` | Everything in Studio: tree, scripts, Luau, playtest, console, screenshots, assets, Open Cloud. |
| `blender` | Custom car and prop meshes → FBX → `rbx-import-asset`. Later. |
| `obsidian` | Project notes and decisions, if we keep a vault alongside the repo. |

## Refreshing the vendored skills

```bash
./scripts/update-skills.sh   # re-clones the pinned SHAs into .agents/skills,
                            # and regenerates docs/SKILLS.md
./scripts/check.sh           # every static gate, listed above
```

Both SHAs live at the top of `update-skills.sh`. Bump one, read its changelog,
commit the result.

## UI export on this machine (Windows)

The UI skill's commands assume macOS and `python3`. Here:

- **Python:** `python3` is the Microsoft Store stub. Use `py -3`. `Pillow` and
  `numpy` are installed for the UI scripts.
- **Browser:** no Chrome installed. Edge is Chromium at
  `C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`; export and
  mockshot honour `CHROME`, so set it to that path.
- **Path bug:** the vendored `export.mjs` / `mockshot.mjs` build their own
  directory from `new URL(import.meta.url).pathname`, which on Windows yields
  `C:\C:\...` and fails. `.agents/skills` stays pinned and untouched; patched
  copies live in `ui/.tools/` (one-line `fileURLToPath` fix). Never edit the
  vendored skill for this — `update-skills.sh` would revert it.
- **Order**, run from `ui/` with the preview server on `rbx.json`'s port:

```bash
py -3 build.py
CHROME=<edge path> node .tools/export.mjs
py -3 .tools/gen.py
py -3 .tools/mock.py && py -3 .tools/mockdiff.py     # mean 1-3 / 255 is healthy
# upload rbx/out/upload_list.json through Studio, then:
py -3 .tools/assets.py
py -3 .tools/bundle.py                              # -> rbx/out/RaceUIBuild.rbxmx
```

Icons: `py -3 .tools/copy_icons.py icons.json --pack <pack folder> --size 256`.
The pack is not committed; `icons.json` and the copy command are.

## Importing the UI into Studio

The Assets API cannot create Models — `POST /assets/v1/assets` returns
`400 INVALID_ARGUMENT: Creating Model from a application/octet-stream file is not
supported yet`, and the same for `application/xml`. So `RaceUIBuild.rbxmx` is not
uploaded anywhere. The build is written into Studio as module source and built in
place instead:

1. Copy `roblox/ui/*.luau` plus the skill's `Builder.luau` and `PropertySweep.luau`
   into `ui/ui_build/`. The preview server serves it on `127.0.0.1:8870`.
2. Allow `127.0.0.1:8870` in Studio → Assistant Settings → MCP Permissions → HTTP
   (one-time; without it `HttpService` refuses the domain).
3. `execute_luau` fetches each file and writes it to a `ModuleScript` under
   `ServerStorage.RaceUIBuild`. Byte counts must match the files on disk — that is
   the check that nothing was mangled in transit.
4. `require(...Builder).build()`, then `fit()` twice with the ScreenGui enabled.
   The second pass must move no label at all; a repeating "resized" percentage is
   the reporter's rounding, not convergence.
5. `PropertySweep.atSizes(root, {1920x1080, 1366x768, 844x390})` and read every
   report line. `IMG_NOTLOADED` only matters for *visible* images.

`ui/ui_build/` is a generated staging copy and is gitignored.

## Seeing the Studio render

`screen_capture` is the default for anything visual (`AGENTS.md` step 5), but a
full 2576×1424 Studio window is larger than the cloud transport will carry: it
answers `media omitted: too large to send to Cloud`, with no size option. Use the
local capture instead:

```bash
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/studio-capture.ps1 -Restore
```

It writes `ui/shots/studio-hud.png`. The script owns that default, so pass `-OutFile` only for a different render.

- Targets the `RobloxStudioBeta` process **exactly**. A `*Studio*` match also catches
  Visual Studio, Android Studio and Studio3T, and picking the largest window would
  then capture one of those.
- Grabs its largest window with `PrintWindow`, and falls back to a screen copy **only**
  when `PrintWindow` comes back black *and* Studio is already the foreground window.
  No other window is ever captured.
- Downscales to `-MaxWidth`. The default 1400 gives 570-640 KB, under
  the 768 KB read limit. At 1600 the same view produced 782 KB, which cannot be
  opened, so 1600 *can* exceed it — the default is chosen to stay below.
- Prints JSON: `path`, `window`, `saved`, `bytes`, `method`, `printWindowOk`,
  `blackFrac`. Anything above 90% black **throws** rather than saving a blank image.
- `-Restore` un-minimises the window with `SW_SHOWNOACTIVATE`, which does not take
  focus. It is opt-in because it changes what is on the user's screen. Without it a
  minimised window (a 160×28 rect) fails with a clear message — no capture can read a
  minimised window.
- The write is atomic: a partial file is moved into place only on success, so a failed
  run leaves the previous image untouched rather than replacing it with a blank. That
  also means **check the exit code** — a stale render stays readable, and only the
  status distinguishes it from a current one.
- Output goes to `ui/shots/`, which is gitignored.

To inspect one element, crop and upscale it with Pillow and keep the result under
~768 KB. Verify colours by sampling pixels (`Counter(crop.getdata())`) rather than
squinting at a downscaled shot: a 2px ink outline around cream type reads as "brown
text" at 1600px wide and is not.

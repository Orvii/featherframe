# Featherframe

A client-side performance module for Roblox that skips work nobody can see. It never lowers quality to gain speed.

```lua
local Featherframe = require(game.ReplicatedStorage.Featherframe)
Featherframe.Start()
```

That one call manages every `SurfaceGui` in the workspace. The rest is opt-in.

## What it does

| Part | What it skips | When |
|---|---|---|
| **Signs** | Enabled `SurfaceGui`s, which the engine pays for even behind the camera | Outside the view, facing away, or under one pixel |
| **Gate** | CFrame writes to scripted trains, boats, lifts | Out of view, or moved less than half a pixel |
| **IsVisible** | Your own animation work | Whenever you ask |
| **Load** | Pointless graphics cuts | Tells you whether the CPU or the GPU is the limit |

A sign that comes into view is switched on in the same frame, before it is drawn.

## What it does not do

- It does not change lighting, shadows, textures, materials, streaming or part counts.
- It does not check occlusion. A sign behind a wall but inside the view stays on.
- It cannot speed up the engine's own drawing. If your scene is heavy because of its geometry, fix the geometry.

## Measured

One large map (363 SurfaceGuis, two scripted trains, NPCs), in Studio on Linux through Wine, highest graphics tier,
2026-12-22. The figures are CPU instructions per frame, in millions, median of three windows. Instructions are used
because milliseconds changed with whatever else the computer was doing. "After" includes using Gate and IsVisible in
that game's own scripts, not just `Start()`.

| Scene | Main thread | All threads |
|---|---|---|
| Castle, wide view | 52.7 → 50.5 (−4%) | 135.8 → 119.1 (−12%) |
| Classroom | 43.3 → 41.8 (−3%) | 110.6 → 95.5 (−14%) |
| Town square | 42.0 → 40.4 (−4%) | 119.7 → 114.4 (−4%) |
| Arena | 23.0 → 22.5 (−2%) | 82.0 → 80.7 (−2%) |
| Train nearby, not in view | 18.8 → 15.0 (−20%) | 57.7 → 34.3 (−41%) |

Read these with care:

- The main thread usually decides the frame rate, and there the gain is small unless a scripted mover is involved.
- The arena windows overlap before and after, so that row is within noise. The all-threads column is noisy in general:
  single windows are off by up to 2x. Every window is in [bench/results](bench/results/2026-12-22.csv).
- Expect more in games with many signs or scripted movers, and close to nothing in games without them.
- Not measured on phones or low-end processors.

The module itself cost about 0.15 ms per frame. In the visibility check (361 signs, 288 of them off on average), 40,254
checks found no sign switched off while its centre was on screen.

To repeat it on your own game (Linux, Studio playtest):

1. `python3 bench/sample.py <studio pid> 60 before.jsonl`, and meanwhile run `bench/scenes.luau` on the client with
   your own camera positions.
2. `python3 bench/report.py <studio pid> before.jsonl <studio log> before`
3. Add the module, repeat with another tag, and run `bench/visibility.luau` to check that nothing visible is off.

## API

### `Featherframe.Start(options?)` / `Featherframe.Stop()`
`Stop` restores everything that was switched off.

| Option | Default | Meaning |
|---|---|---|
| `Root` | `workspace` | Where to look for SurfaceGuis |
| `Margin` | `1.25` | How much wider than the screen counts as visible |
| `Near` | `24` | Signs this close are never switched off |
| `Linger` | `0.5` | Seconds out of sight before switching off |
| `MinPixels` | `1` | Signs smaller than this are switched off |
| `TargetFps` | `60` | Used by the load measurement |
| `Window` | `3` | Seconds per load measurement |
| `ManageSigns` | `true` | `false` only measures and answers visibility questions |

### `Featherframe.Gate(options)`
Returns a gate. Call `gate:Check(pose, force?)` each step and write the pose only when it returns `true`.
Options: `Radius` (required), `Near` (80), `Pixels` (0.5), `MaxStale` (1 second).
Within `Near` studs of the camera or the character the gate always passes, so standing on a mover stays exact.

### `Featherframe.IsVisible(position, radius?)`
`true` when a sphere could be on screen. Allow for shadows: an object just out of view can still cast one into it.

### `Featherframe.Pixels(position, size)`
Approximate size on screen, in pixels.

### `Featherframe.GetLoad()` and `Featherframe.Measured`
`{ Fps, FrameMs, GpuMs, Limit }`, where `Limit` is `"None"`, `"CPU"`, `"GPU"` or `"Unknown"`. `Measured` fires once per
window.

### `Featherframe.GetStats()`
`{ Running, Signs, SignsOff, CostMs }`

## Good to know

- If your game sets `Enabled` on a SurfaceGui itself, switching it off is respected. While Featherframe has a sign
  off, your scripts read `Enabled == false`. Add the attribute `FeatherIgnore` to opt a sign out before `Start`.
- SurfaceGuis containing a `VideoFrame` are left alone.
- The module only sees SurfaceGuis under `Root`, not those kept in `PlayerGui` with an `Adornee`.

## Install

Copy `src` into a ModuleScript named `Featherframe` in `ReplicatedStorage` (`init.luau` is the module, the other files
are its children), or build it with [Rojo](https://rojo.space): `rojo build -o Featherframe.rbxm`.

To run the tests, paste `tests/Featherframe.spec.luau` into the command bar with the module in `ReplicatedStorage`.

## Licence

MIT

---

Orvii — Open, Research, Vision, Innovation & Ideas.

# How to write a title look (for wave-2 helpers C1–C3)

B1, 2026-10-12. The render core is in `StarterPlayer.StarterPlayerScripts.Client.UI.Titles`. Reference looks:
`Looks.FrostGlint` (sparkles + shine), `Looks.GoldVolt` (bolts, flash, jolt), `Looks.FreshInk` (team-ink drips).
Local copies are in `reference/titles/build/B1/src/`.

## 1. The module

```lua
--!strict
local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)
local hex, hash, lerp, clamp01 = TitleMath.hex, TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E

local FILL = { Stops = { { 0, hex("#fff07a") }, { 1, hex("#fff6c8") } }, Rotation = 90 } -- build tables ONCE

return {
	Id = "MyTitle",
	Font = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold),
	SizeClass = "Standard",   -- Set 1 + Developer; "Showcase" for Set 2
	TextScale = 1,            -- engine.js drawName size multiplier (HighRoller 1.06, BloodMoon 1.1, VoidShards 1.12)
	Tracking = 0,             -- engine.js tracking in px AT SIZE 32 (Inferno: 32 * 0.03 = 0.96). ~= 0 forces letters
	PerLetter = false,        -- true when engine.js passes `letters:` (hop / wave / plop / ignite / typing / pop / fade)
	Bounds = nil,             -- optional { w, h } at Size 1 (default Standard 10 x 4.375, Showcase 13.75 x 6.875)
	Build = function(ctx) ... end,       -- once, after the text layout: static name style
	Draw = function(ctx, t) ... end,     -- every step, t >= 0 (t < 0 never reaches you)
	Rig = nil,                -- optional function(ctx, world) -> cleanup; 3-D extras, Overhead + Full LOD only
}
```

`ctx = { P = painter, Name = name, S = { size, ink, row, surface, world, cam, name, seed, t, dt }, State = {}, M =
TitleMath, Sh = TitleShapes, Lite = bool, Look }`. Keep per-render state in `ctx.State`, never in module locals
(many players share one module).

## 2. Porting engine.js line by line

| engine.js | Roblox |
|---|---|
| `const { t, size } = S; if (t < 0) return;` | `local size = ctx.S.size` (t < 0 is handled for you) |
| `nameBox(ctx, S, FONTS.x).W`, `L.chars[i].cx / .w` | `ctx.Name.Width`, `N:LetterX(i)`, `N:LetterW(i)`; characters: `N.Chars`, `N.Count` |
| `solidLetters(S.name)` | `TitleMath.solidLetters(N.Chars)` (1-based; compute in Build, keep in State) |
| `hash`, `eachEvent`, `E.*`, `springKick`, `mix`, `HSV`, `boltPoints`, `bez`, `periodic`, `sampleSeq` | `TitleMath.*` — same hash, same seeds. **Indices:** keep the 0-based `k`/`i` you pass to `hash`; only table lookups get `+ 1` |
| colours `"#ff6ad5"` | `hex("#ff6ad5")` at module top (Color3) |
| `S.row` / `S.ink` / `S.cam` / `S.world` | `ctx.S.row` / `.ink` / `.cam` / `.world` |
| `ctx.save(); ctx.translate(x,y); ctx.rotate(r); ctx.scale(sx,sy); ctx.globalAlpha *= a` | `P:Push(x, y, sx, sy, r, a)` … `P:Pop()` (canvas order: translate, rotate, scale) |
| `star4(ctx, x, y, r, rot, c, a, glow)` and every other shape | `ctx.Sh.star4(P, x, y, r, rot, c, a, z, glow)` — painter first, **z last** |
| `softDot`, `dot`, `drop`, `drip`, `bubble`, `ring`, `flame`, `flameC`, `diamond`, `splat`, `star5`, `card`, `shard`, `ribbon`, `firework`, `beam`, `puffCloud`, `strokePath` | `Sh.<same name>` (see TitleShapes header). `strokePath` takes `minSeg` (decimation) + an optional UIStroke rim |
| `ctx.fillRect(x - s/2, y - s/2, s, s)` | `P:Rect(x, y, s, s, 0, color, a, z)` (centre-anchored) |
| `drawName(ctx, S.name, { fill, stroke, glow, shadow, shine, letters })` | Build: `N:SetFill / SetStroke / SetGlow / SetShadow`; Draw: `N:SetTransform(x, y, scale, rot, alpha)`, `N:SetShine(...)`, `N:SetLetters(fn)` |
| the canvas transform in force when drawName runs | `N:SetTransform` with the same numbers (the name is not inside `P:Push`) |
| `ctx.globalCompositeOperation = "lighter"` | no additive blending in UI: draw normally (maybe a little brighter) |
| off-screen canvases (Glitch, AcidSplat) | `N:SetSplit`, `N:SetSlices`, textures (`SplatHoles`), layering |

Name setters are **retained**: set static style once in Build; in Draw only call what changes (transform, shine,
per-step fills). Painter calls are **immediate**: re-issue every effect every Draw.

## 3. Layers (z)

The name sits at **z 10**. Behind it: 0–9 (drips 5, splash 4, clouds 1–3). In front: 11–20 (bolts 13, twinkles 15).
z keeps one decimal (ZIndex = round(z * 10)); within one z, calls of the same kind draw in call order, different kinds
don't — so put a shape's highlight at `z + 0.1` (the Sh shapes already do).

## 4. Name specs

- Fill: `Color3` or `{ Stops = { { p, Color3 } }, Rotation = deg (default 90 = top→bottom), Offset = n,
  Periodic = true, Shift = n }`. A scrolling gradient = keep ONE table and change `spec.Shift` each Draw, then call
  `N:SetFill(spec)` (cheap: the sequence is rebuilt only when Shift/Offset/Rotation change).
- Vertical gradients are mapped onto the em box like the canvas; horizontal per-letter gradients get each letter's
  share of the word gradient; other angles use the whole gradient per letter.
- Stroke `N:SetStroke(px, Color3 | spec, alpha?)` is its own layer under the fill (a gradient fill never tints it).
- Glow `N:SetGlow({ { px, Color3, alpha }, ... })`: up to 3, back to front in list order.
- Shadow `N:SetShadow(dx, dy, Color3, alpha)` (it gets the stroke's width too, like drawName).
- Shine `N:SetShine(pos, alpha, width, rotDeg, color?)`, `pos < 0` = off. engine.js `shine: { pos, alpha, width, rotation }`.
- Letters `N:SetLetters(function(i) return { dx, dy, s, r, a, ch, fill } end)` (i is **1-based**: use `i - 1` where
  engine.js uses `i`). Return `nil` for a letter at rest. Per-letter labels show only while some letter is off rest.
- Glitch: `N:SetSplit(dxCyan, dxMagenta, alpha)` (copies under the main text), `N:SetSlices({ { y0, y1, dx }, ... })`
  (clipped bands of the name in title px; nil = off). Bands show the split copies + the main text as WORD labels
  (letter `ch` swaps are kept, Tracking is not), so keep slices to short bursts.
- Small text (DEV badge, glyphs): `P:Label(text, x, y, size, font, color, alpha, z, { Width = px, Color = c, Alpha = a })`.

## 5. Sizes match the preview

`S.size` is the preview's canvas font size (an em). The core already turns it into the right Roblox TextSize (Roblox
TextSize is the line height: Montserrat 32 → TextSize 39) and raises the name to the canvas "middle" baseline, so
every engine.js number (`size * 0.3` drips, `-size * 0.25` bolts) lands where it did in the videos. If a font is not
in `TitleText` EM_FACTORS / BASELINE_SHIFT (Montserrat, FredokaOne, Builder*, LuckiestGuy, Bangers, Oswald,
Merriweather, TitilliumWeb, DenkOne, GrenzeGotisch, Arimo, PermanentMarker, Zekton, Roboto), ask B1/the coordinator.
Montserrat Black = `Enum.FontWeight.Heavy`.

## 6. Budget and surfaces

- ≤ ~80 GuiObjects at Size 32 for a 4–8 letter name. Check `TitleRender.new(...):Stats()` (or `TitlePreview` output:
  `total=` counts every instance, `painter=` pooled effect objects).
- Per-letter looks cost (#glows + 2 [+1 shadow] [+1 shine]) labels per letter: keep PerLetter looks to ≤ 2 glows.
- Bolts / ribbons / fireworks are Lines: decimate (`Sh.strokePath(..., minSeg)`), use fewer firework streaks (`n`).
- `S.row`: the TAB row (clipped, ~22 px): fewer/smaller particles, exactly as the engine.js row branches.
- Lite LOD skips every painter call by itself; don't special-case it.

## 7. Preview and compare

```lua
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local TP = F.new():Require(game.ServerStorage.DevTools.TitlePreview)
TP.Show({ "MyTitle" }, 5.4, { Owner = "C1", Size = 78, At = Vector2.new(620, 430), Background = Color3.fromRGB(160, 170, 186) })
-- screen_capture, compare with media/stills/tag_MyTitle.png (the stills are t = 5.4, "Liam", size 32 x 2.45 zoom)
TP.Show("MyTitle", { 0.05, 0.15, 0.3, 0.5, 0.8, 1.2, 2.4 }, { Owner = "C1", Size = 40, Rows = true }) -- entrance + row
TP.Clear("C1")
```
Always pass your own `Owner` so helpers don't clear each other's previews, and clear when done.

# Lobby UI scale pass — tools

- `measure.lua` — the measuring library (`_G.LSP.M`): drawn parts (all ancestors Visible, something to draw),
  ClipsDescendants clipping, words-only rect for see-through text boxes, OFF / TEXT / CUT / SMALL / OVER checks,
  rendered text size (TextSize x every ancestor UIScale; TextScaled solved like Roblox, FontFace-only labels from their
  drawn bounds), and the 13 sizes.
- `harness.lua` — `_G.LSP.stage(src, W, H)` (a SurfaceGui canvas of exactly W x H: its AbsoluteSize = the canvas, so a
  binder lays the screen out for that size), `LSP.show(cells)` (copies laid-out stages into a shrink-to-fit ScreenGui
  with the unsafe strips in red and Roblox's top-bar buttons box in yellow), `LSP.clear()`. SurfaceGuis don't draw in an
  Edit `screen_capture`, hence the copy. Runtime parts a binder makes with `Archivable = false` are marked archivable
  on the STAGE (never the template) before copying.
- `load_lsp.lua` — one paste that loads both into Studio (`execute_luau`, Edit).
- Per-screen specs (in the session's execute_luau calls, recorded in CHANGES.md "How it was measured"): each binds the
  live binder (FreshRequire) on a stage, forces the device the binder's own way (Tasks Input / SetDevice, HudPolished
  ForceDevice, SettingsTabs app.GetDevice + TabsBridge TenFoot, Weapons `_mode`, Inventory SetDevice, ShopNew ctx
  Device, SelectAMode SetDevice), steps it to rest and runs `UiScale.Attach` as UiScreens does live.
- `specs.lua` — the 8 screen specs (LSP.defineSpecs re-requires fresh binders; LSP.run(spec, sizes, keep)). `playtest.lua` — the live check blocks.
- `splice.py` + `edits_r*.py` — checksum-gated exact-string pushes (`../push_r*.lua`, `_dry`, `_rollback`): refuse if
  the live source changed, an anchor is missing / doubled, the result's bytes + sum differ, or it doesn't compile; all
  or none; read-back checked.

# 10-27 polish build: XP Feed + NewCrossHair (CONTRACT)

The user (2026-10-27): "Studio is open, go with the recommendations and make it live. 1. make sure to import it from
figma first into studio 2. Make sure its scaled for all devices Mobile, Console, and PC". Every decision D31-D42 in
`reference/final_gameplay_hud/PLAN.md` §16 takes its ★ recommendation. The motion tables there (XP1-XP9, H1-H11) are
the spec; the plan's preview `reference/final_gameplay_hud/preview/src/final.js` (search "2026-10-27") has the exact
numbers every video shows.

Lead: this session (Figma import, template, swap, suite, playtest, records). Pieces:
- `crosshair/` — the NewCrossHair style in CrosshairRig (+ CrosshairConfig.New), its spec.
- `xpfeed/` — the new `Final.XPFeed` binder, its hooks in `Final` and `Final.Coins`, its spec.

## Studio
- WIP place, studio_id `87a4f889-7d3b-41f3-a567-3233cc3a6c10` since the 23:44Z Team Create reconnect (was 0c16ae08-…, before that ec7f323e-…; call list_roblox_studios if this one fails). Load tools:
  `ToolSearch select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__get_studio_state`
- Live sources as pulled at the start (exact, `name bytes checksum`): `build/polish/pull/` (= `before/`):
  CrosshairRig 80150 2054044846 · CrosshairConfig 15610 3619421187 · GameplayScreen 228640 2929813250 ·
  GameplayHUDNew 93357 3962750928 · Final 35060 2937090382 · Final.Coins 83189 568390642 · MatchHud 152025 2108705947 ·
  KillRewards 6418 684129529 · specs CrosshairRig 76728 808432163, FinalCoins 50205 3184657767, FinalHud 29625 58613765,
  HudPolish 67455 1648279615.
- Local file server: `http://127.0.0.1:8891/` serves `build/polish/` (POST /save works too: see
  `~/.claude/skills/roblox-ui-go-live/scripts/serve.py`). Checksum = `(h*31+byte) % 2^32` over the bytes.
- Specs: `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Hud/X" })`
  (print only the report's first line + Failures). Long runs: task.spawn + an attribute on ServerStorage.DevTools.

## Shared-Studio rules (both pieces)
- Read `/Users/liamsantos/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` first.
- Edit EXISTING scripts only with `multi_edit` exact strings, after checking the script still matches your `before/`
  copy (re-pull + merge if not). New scripts: create with `multi_edit` (className) or push whole through the server with
  a checksum check. Keep every pushed file in `build/polish/<piece>/after/` with its bytes + checksum.
- Never start or stop a playtest. Run FILTERED specs only (your own + the neighbours named below), never the full suite.
- Files you may edit: crosshair → CrosshairRig, CrosshairConfig, new spec `Hud/CrosshairNew.spec` (+ CrosshairRig.spec
  only if a Rig-style test needs a fix you can explain). xpfeed → new `Final.XPFeed`, `Final`, `Final.Coins`, new spec
  `Hud/FinalXPFeed.spec` (+ FinalCoins / FinalHud specs only if needed). Nobody touches MatchHud, GameplayScreen,
  Final.Roster, Final.Announce, the template (lead) or the other piece's files.
- Don't write memory. Write `build/polish/<piece>/CHANGES.md` (what, why, checksums, specs run + results, owed live
  checks) and end with a short report.

## Template (the lead builds `StarterGui.UI.Drafts.GameplayHUDScreen_FinalV2`, swapped live at the end)
Same as today's live `UI.GameplayHUDScreen` (Design "Final") plus:
- ScreenGui attribute `Version = "FinalV2"` (today's is "FinalV1"; the parked copy keeps it).
- `Screen.Crosshair` attribute `CrosshairStyle = "New"` (rollback: "Rig"). No new parts: the rig draws NewCrossHair.
- `Screen.CoinFeed` attribute `Style = "XP"` (absent / "Goo" = today's orange line). CoinFeed stays in the template.
- `Screen.XPFeed` (Frame, AnchorPoint 0.5, Scale units, transparent): the Figma XP Feed raised 60 px (D32): design box
  centre (945.65, 800.04), 257.28 x 70.08 (= the two drawn lines). Attributes:
  `DesignX 945.65, DesignBottom 817.8` (the newest line's centre y), `LineStep 35.5`, `MaxLines 4`, `Life 3`,
  `Clear 0.1`, `Stagger 0.18`, `TouchMaxLines 2`, `TouchDY -98.8` (design px: rides up with TouchAbilities (0.5, 0.79)),
  `Icon_Kill`, `Icon_Headshot`, `Icon_Dominating`, `Icon_Assist` (asset ids below), `IconGap 10`.
  - `XPFeed.Templates` (Frame, Visible = false) > `Line` (Frame 257.28 x 34.56 design, transparent) holding:
    `Blot` (ImageLabel, white blob, ImageColor3 = team ink at runtime, 44 x 44 design, centred on the icon, ZIndex below),
    `BlotRim` (ImageLabel, dark rim, same box), `Icon` (ImageLabel 34 x 34 design at the line's left),
    `Words` (Frame) > `Shadow` (TextLabel, dark copy 0/1.8 down) + `Text` (TextLabel with UIGradient white -> #F1E2D8
    top to bottom and UIStroke 1 px black at 28 %), FredokaOne, as the import's TextFrames.
  - Positions inside Line are in Scale of the Line; the binder sets each clone's Position / Size (Scale of XPFeed).

## Pictures (uploaded 2026-10-27, `build/polish/import/assets_extra.json`)
- XP icons (2x, off-white #F4ECEA with the drawn hard 0/2 shadow baked): Kill rbxassetid://78052185367506 (74x70 px),
  Headshot rbxassetid://80477072316444 (70x72), Dominating (crown, new) rbxassetid://86754218727371 (70x63),
  Assist (skull + badge, new) rbxassetid://80339633883974 (70x65). Blot rbxassetid://124841341279463 (88x88, white),
  BlotRim rbxassetid://86353517125578 (88x88, dark #0A0712 1.4 px rim).
- NewCrossHair (2x, white with the drawn glows baked; tint with ImageColor3): Ring rbxassetid://71385350160873
  (138x138 px = a 69 design px box; the ring's stroke centre r 29.2, 2 px, white at 48 % -> the art is already at 48 %),
  Dot rbxassetid://101600187796117 (38 px = 19 design px box, dot diameter 8.4), spread lines (62 px = 31 design px
  boxes, a 17.68 px diagonal, 5 px round caps): TL "/" rbxassetid://90526589149233, TR "\" rbxassetid://82634968309458,
  BL "\" rbxassetid://126226550603299, BR "/" rbxassetid://93523841522781.
- The Figma import with every part as drawn: `StarterGui.UI.Drafts.NewPolishedHUDScreen_Import` (checked at 11 sizes,
  0.00 px).

## Code contract
- **CrosshairRig**: when the Crosshair box has `CrosshairStyle = "New"` (and the module attribute `NewStyle` is not
  false), every weapon class draws NewCrossHair (D38) with the H1-H11 motion; the ink arc sits at the drawn spot
  (offset +19.91, +3.11 design px from `CrosshairConfig.Arc.Path`'s spot) and keeps turning with the squid tilt (it
  stays at full strength while the rest dims); the hit ticks are off (the lines are the marker). Same public API.
  `Inspect().New` describes it (On, Spread factor, Diamond 0..1, Ring scale, line centres, Land progress).
- **Final.XPFeed** (child of Final): `XPFeed.new(childCtx)` -> nil unless `Screen.XPFeed` exists and
  `Screen.CoinFeed:GetAttribute("Style") == "XP"`. Methods: `OnReward(lines, now)`, `Step(frame, info, entry)`,
  `OnEvent`, `Reset`, `Inspect` (`Design = "XP"`, lines with Kind / Amount / Shown / Y), `Destroy`, and
  `CoinOrigin(kind?) -> Vector2?` (absolute screen px of the newest line's number, for the flying coins).
- **Final**: builds XPFeed beside Roster / Announce / Coins; `OnReward` goes to XPFeed and Coins.
- **Final.Coins**: with `Style = "XP"` it shows no orange line; the pill and the flying coins work as today, the coins
  starting at `XPFeed:CoinOrigin()` (Final wires the two).

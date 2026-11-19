# Titles build contract (2026-10-12)

Making `reference/titles/PLAN.md` live in the **WIP** place. The look of every title is already designed and coded in
JavaScript in `reference/titles/preview/src/` (`engine.js` helpers, `tags.js` = Set 1 + Developer, `tags2.js` = Set 2).
The Roblox code **ports those draw functions** (same timings, colours and sizes) onto pooled GuiObjects. The videos
in `reference/titles/media/` are the target look.

## 0. Decisions used (the user said "make this live" without picking; every plan recommendation applies)

| | Decision |
|---|---|
| D1 | All 23 titles + Developer, names and looks as in the plan. |
| D2 | Your own title floats over your lobby pedestal puppet. No new lobby player list in v1. |
| D3 | Only players with a title show one overhead. Nobody else gets a plain name. |
| D4 | Saved: ownership in `OwnedCosmetics`, the equipped title in a new profile field `EquippedTitle` (schema **v7**). |
| D5 | Developers (`TitleService.Developers`, defaulting to 2353469988 and 68666864) own `Developer`, which is equipped on load when they have nothing equipped. They can switch. Nobody else can own or equip it. |
| D6 | Not sold yet. Placeholder prices live in TitleConfig. |
| D7 | Admin command `title` (alias `givetitle`). The existing `nametags` command is untouched. |
| D8 | Detail drops with Graphics Quality; no new setting. |
| D9 | Bots never get titles by themselves. `title <id> <bot>` sets a bot's record for that round only. |
| D10 | Two size classes: Standard (Set 1 + Developer) and Showcase (Set 2). |
| D11 | Everything is built now. Selling waits for the shop. |

**Rendering choice for v1:** everything is UI (BillboardGui overhead, Frames in TAB rows / lobby), with normal alpha
blending. That one renderer works on every surface. The only 3-D extras are optional `Rig` hooks (Shadow Aura
beams down the body, Inferno embers), and only on Full-LOD overhead titles.

## 1. Ownership (who may edit what)

| Area | Owner | Scripts |
|---|---|---|
| A. Data + server + admin | helper **A** | `ReplicatedStorage.Shared.Config.TitleConfig` (new); `Shared.Types.Keys` (add `TitleId` to CombatantAttributes and PlayerAttributes only); `Shared.Config.ItemCatalog` (title cosmetics); `Server.Services.InventoryService.Ownership` (auto-unlock exclusion); `DataService.ProfileSchema` / `Migrations` (v7 `EquippedTitle`); `Shared.Types.Player`; `Server.Services.TitleService` (new unit + children); `AdminService.Commands.title` (new); their specs + fixtures |
| B1. Render core | helper **B1** | `StarterPlayer.StarterPlayerScripts.Client.UI.Titles` (new Folder): `TitleRender`, `TitlePainter`, `TitleText`, `TitleMath`, `Looks` (Folder) + the looks **FrostGlint, GoldVolt, FreshInk**; `ServerStorage.DevTools.TitlePreview` (Edit-mode preview helper); specs `Titles/Render*` |
| B2. Placement | helper **B2** | `Client.Controllers.TitleController` (new unit) + children (`OverheadTitles`, `RowTitles`, `LobbyTitle`, …); the hooks in `MatchHud.Screens.LeaderboardScreen`, `MatchHud.Store` (TitleId field), `LobbyController.LobbyView` (pedestal); specs `Titles/Controller*`, `Titles/Overhead*`, `Titles/Rows*` |
| C. Looks (wave 2) | helpers **C1–C3** | `Client.UI.Titles.Looks.<Id>`: one file each for their assigned titles |
| Art | coordinator | `ReplicatedStorage.Shared.Config.TitleTextures` (asset ids) |

Never edit another owner's script. If you need a change, describe it in your report.

## 2. Shared data (A)

```lua
-- ReplicatedStorage.Shared.Config.TitleConfig (deep-frozen, pure data)
export type Rarity = "Common" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Developer"
export type Entry = { Id: string, DisplayName: string, Rarity: Rarity, Set: number, SizeClass: "Standard" | "Showcase",
                      DevOnly: boolean, SortOrder: number, Price: number }
TitleConfig.List   -- 24 entries in plan order: 10 Set 1, 13 Set 2, Developer last
TitleConfig.ById   -- Id -> Entry
TitleConfig.None = ""   TitleConfig.DeveloperId = "Developer"
TitleConfig.IsTitle(id: any): boolean
```
Ids and names, in order: FreshInk "Fresh Ink" Common, BubblegumPop "Bubblegum Pop" Rare, FrostGlint "Frost Glint" Rare, TidalWave "Tidal Wave" Epic,
ToxicOoze "Toxic Ooze" Epic, Inferno Epic, GoldVolt "Gold Volt" Legendary, Glitch Legendary, HoloFoil "Holo Foil" Legendary,
CosmicOrbit "Cosmic Orbit" Mythic | NebulaDrift Epic, HighRoller Legendary, RoyalFireworks Epic, GoldRush Legendary, FangCrest Mythic,
BloodMoon Legendary, Eclipse Mythic, Hexfire Epic, VoidShards Legendary, AcidSplat Rare, SwampGas Rare, StormVortex Legendary,
ShadowAura Mythic | Developer "Developer" Developer (DevOnly). Prices (placeholder coins): Common 500, Rare 1500, Epic 4500,
Legendary 10000, Mythic 25000, Developer 0.

- `Keys.CombatantAttributes.TitleId = "TitleId"` and `Keys.PlayerAttributes.TitleId = "TitleId"`. Value: a title id, or nil = none.
- **TitleService** (server unit) is the only writer of both attributes. It writes the Player attribute from the
  profile, and copies it onto every `ReplicatedStorage.Combatants.<id>` record whose UserId is that player, when the
  record appears and when the title changes. Bot records are set only by `:SetBotTitle`.
- Public API: `:GetTitle(player): string`, `:Equip(player, id): (boolean, string?)` ("" = unequip; must own; Developer only for developers),
  `:Grant(player, id, source): (boolean, string?)`, `:GiveAndEquip(player, id, source)`, `:SetBotTitle(combatantId, id?)`,
  `:IsDeveloper(player): boolean`, `Changed: Signal<(Player, string)>`.

## 3. Render API (B1 implements; B2 and C use)

All coordinates are **title px**: the origin (0, 0) is the centre of the name, +y is down, and the size is the name's
TextSize `S.size`. Rotation is in radians, alpha is opacity 0..1, and `z` is a layer (the name is at z 10;
lower = behind, higher = in front).

```lua
-- Client.UI.Titles.TitleRender
TitleRender.new(parent: GuiObject, titleId: string, displayName: string, opts: {
    Size: number,            -- TextSize in px (overhead 32; rows fit the cell)
    Surface: "Overhead" | "Row" | "Preview",
    Ink: Color3?,            -- team ink (FreshInk, rows)
    Seed: number?,
}) -> Render
Render:Step(t: number, dt: number, lod: "Full" | "Lite" | "Off")   -- t = seconds since equip (negative = hidden)
Render:SetCam(cam: number)    -- HoloFoil: the viewer's camera turn, -1..1
Render:SetWorld(world: { HeadTop: Attachment?, Root: BasePart? }?)  -- for Rig hooks (overhead only)
Render.Width / Render.Height  -- laid-out name size in px (after Ready)
Render.Ready: boolean         -- false until the async text layout is done (TextService bounds)
Render:Destroy()
TitleRender.Bounds(titleId): (w: number, h: number) -- billboard room a look needs at Size 1 (multiply by Size)
```

The **look module** (one per title, `Client.UI.Titles.Looks.<Id>`):
```lua
return {
    Id = "FrostGlint",
    Font = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold),
    SizeClass = "Standard",          -- or "Showcase"
    TextScale = 1,                   -- name size multiplier (HighRoller 1.06, BloodMoon 1.1 …)
    Tracking = 0,                    -- extra px between letters (at size 32)
    PerLetter = false,               -- true = per-letter labels (hop / wave / plop / ignite / typing / pop)
    Build = function(ctx) end,       -- optional: once after layout (static styling)
    Draw = function(ctx, t) end,     -- every step
    Rig = nil,                       -- optional: function(ctx, world) -> (() -> ()) cleanup; 3-D extras
}
-- ctx = { P = Painter, Name = TitleText, S = { size, ink, row, world, cam, name }, State = {}, M = TitleMath }
```
**Painter** (`ctx.P`, immediate mode: every Draw re-issues its calls; unused pooled objects hide at the end):
```lua
P:Image(key, x, y, w, h, rot, color, alpha, z)     -- key = a TitleTextures name ("Star4", "SoftDot", …)
P:Dot(x, y, r, color, alpha, z)                     -- soft radial glow, diameter 2r ("SoftDot")
P:Circle(x, y, r, color, alpha, z)                  -- solid disc
P:Ring(x, y, r, width, color, alpha, z)
P:Rect(x, y, w, h, rot, color, alpha, z, corner?)   -- centre-anchored
P:Line(x0, y0, x1, y1, width, color, alpha, z)      -- round-capped
P:Poly(points, width, color, alpha, z)              -- Line per segment
P:Label(text, x, y, size, font, color, alpha, z, stroke?)  -- small text (DEV badge, glitch glyphs)
```
**TitleText** (`ctx.Name`, the name):
```lua
N.Width, N.Height, N.Count, N:LetterX(i), N:LetterW(i)
N:SetFill(spec)        -- Color3 or { Stops = {{p, Color3}}, Rotation = deg, Offset = n, Periodic = bool, Shift = n }
N:SetStroke(px, colorOrSpec, alpha?)   -- UIStroke (+UIGradient when spec)
N:SetGlow({ { px, Color3, alpha } })   -- stacked stroke copies behind
N:SetShadow(dx, dy, Color3, alpha)
N:SetShine(pos, alpha, width, rotationDeg, color?)   -- moving band copy (UiFx.Shine style); pos < 0 = off
N:SetTransform(x, y, scale, rot, alpha)               -- whole name
N:SetLetters(fn(i) -> { dx, dy, s, r, a, ch, fill }?)  -- PerLetter looks only
N:SetSplit(dxCyan, dxMagenta, alpha)                   -- Glitch RGB copies
N:SetSlices({ { y0, y1, dx } }?)                       -- Glitch tears (clipped copies)
```
`TitleMath` ports engine.js: `hash`, `clamp`, `clamp01`, `lerp`, `inv`, the `E` easings, `springKick`, `eachEvent`,
`mix`, `sampleSeq`, `periodic`, `HSV`, `boltPoints`, `bez`. **Use the same hash, so seeds match the videos.**

## 4. Textures (coordinator; `ReplicatedStorage.Shared.Config.TitleTextures`)

`TitleTextures[key] = "rbxassetid://…"`. They are white unless the key says otherwise, so tint them with
`ImageColor3`. Keys: Star4, SoftDot, Drop, Bubble, Flame (coloured fire), FlameWhite, Diamond, Splat1, Splat2, Splat3,
SplatHoles, Smoke1, Smoke2, Star5, CardDiamond, CardHeart, CardBack (coloured), Shard, Moon (coloured), Corona,
SoftLine, Scanlines, WingL, WingR (coloured), CrestFace (coloured), Fang. Until the ids land, every value is "" and
the Painter draws a soft dot instead.

## 5. Placement (B2)

- **Overhead:** one pooled BillboardGui per combatant whose record has `TitleId`. It is adorned to
  `CharacterVisualController:GetAttachment(id, "HeadTop")` (`"SquidTop"` in squid form), with
  `StudsOffsetWorldSpace (0, 1.05, 0)` and `SizeOffset (0, 0.5)`, so the name's bottom edge sits above the 0.55 health bar.
  - Size: Standard 320×140 px, Showcase 440×220 px (from `TitleRender.Bounds`).
  - `AlwaysOnTop = false`, `MaxDistance` 120.
  - Hidden for: the local player's own character, splatted players, enemies hidden in ink (EnemyBars' rule), and puppets hidden at match end.
- **LOD:**
  - Full: the nearest 6 Standard / 3 Showcase on-screen titles within 60 studs.
  - Lite (name + motion, no Painter effects): the rest within 120 studs.
  - Off: everything else.
  - Graphics Quality ≤ 3: Full becomes Lite.
  - One RenderStepped connection drives every title, with effects at ≤ 30 Hz.
- **TAB rows:**
  - `LeaderboardScreen`: decorate in `_entry`, restyle in `_rebuild` after the highlight code (keyed by row id).
  - Hide `Bar.Player.Text` / `Shadow` and mount a Row render in the Player cell, sized to fit 230×40 design px. Force white TextColor under gradients.
  - The effects go under `Bar`, which clips. Step only while the board is shown.
  - Store: add `TitleId` to `apply` + `ROSTER_FIELDS`.
- **Lobby:** your title over your `LobbyView` pedestal puppet (Overhead surface, Full LOD).
- **Public:** `TitleController:MountRow(container, titleId, name, ink) -> handle { SetShown(bool), Destroy() }`,
  `TitleController:MountOverhead(attachment, titleId, name, ink) -> handle`, `TitleController:GetTitle(combatantId)`.

## 6. Admin (A)

`AdminService.Commands.title`:
- Args: `title` (Choice: TitleConfig ids + "none"); `players` (Players, Optional, Default "me", Bots = true).
- Players: grant if missing, then equip (TitleService:GiveAndEquip), and the Studio store note like `give`. `none` unequips.
- Bots: `:SetBotTitle`, for this round only.
- Developer: developers only.
- Group "Data", Order 435, Description "Give and equip a title (none = take it off)".

## 7. Ports, folders, tests

- Local http servers: A 8861, B1 8862, B2 8863, C1 8864, C2 8865, C3 8866 (the coordinator uses 8860).
- Notes and local copies: `reference/titles/build/<area>/` (CHANGES.md: checksums before/after, what changed).
- Specs go in `ServerStorage.Tests.Titles` (A: `Titles/Data*`, `Titles/Service*`, `Admin/Title*`; B1: `Titles/Render*`;
  B2: `Titles/Controller*`, `Titles/Overhead*`, `Titles/Rows*`). Run only filtered specs.

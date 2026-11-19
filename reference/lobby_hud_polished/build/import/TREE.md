# `Drafts.LobbyScreen_Polished` — the runtime template (lhp-import, 2026-11-02)

`StarterGui.UI.Drafts.LobbyScreen_Polished` in WIP, built by [`template_v3.lua`](template_v3.lua) (19217 bytes,
checksum 2281101096) from the checked Figma import `Drafts.LobbyScreen_PolishedImport` (Figma `1256:83`
LobbyHUDNewPolished + the page-level Leaderboard `1443:69` and TopBar `1522:1791`; record
`reference/lobby_hud_polished_figma_export/README.md`). CONTRACT §2 is the spec; this file is what was built.

- **ScreenGui:** `Enabled = false`, `IgnoreGuiInset = true`, `ScreenInsets = DeviceSafeInsets`,
  `ZIndexBehavior = Sibling`, `ResetOnSpawn = false`, `DisplayOrder = 0`; children `Scaler` (LocalScript, copied from
  the live `LobbyScreen`) and `Screen`.
- **Attributes:** `Version = "LobbyHUDNewPolished"`, `Figma = "1256:83 LobbyHUDNewPolished"`, `FigmaNode`,
  `DesignWidth = 1920`, `DesignHeight = 1080`, `Built = "2026-11-02 template_v3.lua (...)"` and the switches with their
  defaults: `CurrencyScale = 0.8`, `LitRest = "Loadout"`, `LightInk = "Tab"`, `BadgeDim = false`, `LabelFont = "Fredoka"`,
  `StatusStyle = "Figma"`, `PlayersRows = "Top4You"`, `PlayersArrow = "Slide"`, `PhoneLayout = "Touch"`, `TvSafe = 0.9`,
  `TvScale = 1.12`, `Glide = true`, `FocusStepBack = true`, `SoonStyle = "Bubble"`, `TopBarRest = "Gear"`. (The lead
  copies the live gui's other attributes, e.g. `SpawnAction`, at the swap.)
- **Layout:** every GuiObject is anchored at 0.5, 0.5 (0 exceptions) and sized / placed in Scale of its parent. Each
  top-level section (Hotbar, SpawnBtn, Status, Players, TopBar, Party, Currency) is aspect-locked
  (`UIAspectRatioConstraint`, FitWithinMaxSize) and centred on its design spot, as the importer builds a HUD (no Board);
  `Scrim` is screen-relative (live copy). HudPolished / HudCorner do the per-device layout (PLAN §8, CONTRACT §3.1).
- **Boxes below:** design px at 1920 × 1080 (left–right × top–bottom), read back from Studio (`dumps/template_1920x1080.json`,
  laid out off-viewport). Every part that came from the import sits exactly on its import box (0.000 px); picture boxes
  include Figma's render margins (shadows, 1 px).

## The tree

```
Screen
Scrim                  Frame       0–1920 × 760–1080           live copy: the soft dark fade under the bottom row (ZIndex 0)
Hotbar                 Frame       583–1339 × 898–1080         section (CONTRACT box: holds the raised icon, badges and glow)
  Plate                ImageLabel  632–1290 × 953–1054         bar + halftone + grain + edge, one picture (R1)
  Light                Frame       681–766 × 946–1035          the lit splat; ZIndex between Plate and Categories
    Glow               ImageLabel  582–857 × 897–1133          WHITE blurred glow (X3), ImageColor3 = ink
    Shadow             ImageLabel  675–760 × 958–1047          WHITE splat (X1), ImageColor3 = ink, ImageTransparency 0.7
    Holder             ImageLabel  681–766 × 946–1035          WHITE/grey splat (X1), ImageColor3 = ink
      Gloss            ImageLabel  681–766 × 946–1035          the splat's white highlights (X2): NEVER tinted
  Categories           Frame       665–1257.9 × 950–1048       the five tabs (Figma's own cells, Inventory is 134 wide)
    LoadoutBtn         ImageButton 665–789 × 950–1047.8
      IconShadow       ImageLabel  662.9–779.2 × 926.7–1004.9  black copy of the icon 3 px down (Figma's lit-icon shadow)
      Icon             ImageLabel  662.9–779.2 × 923.7–1001.9  full colour; LOADOUT is lit as drawn (raised 24.5 px)
      Title            TextLabel   682.6–779.1 × 1029.7–1050.5 "LOADOUT" FredokaOne 18 (TextSize 20.79), #E8F4FF
      Badge            Frame       764–799 × 944–979
        Dot            Frame       767.3–795.7 × 947.3–975.7   #FF3333, UICorner 0.5, UIStroke 2.19 #0A0712 (centre)
        Count          TextLabel   768.5–794.5 × 950.5–973.6   "2" FredokaOne 20 (23.1), 1.5 px #0A0712 stroke
    InventoryBtn       ImageButton 774–908 × 950–1048          (same parts; Icon 792.6–908.9 × 946–1024.2, 27 %)
    ShopBtn            ImageButton 897.5–1021.5 × 950–1047.8   (Icon 901.4–1017.7 × 950.6–1028.8, 27 %)
    GamemodesBtn       ImageButton 1013.7–1137.7 × 950–1047.8  (Icon 1017.6–1133.9 × 950.6–1028.8, 27 %)
    PassBtn            ImageButton 1133.9–1257.9 × 950–1047.8  (Icon 1137.8–1254.1 × 946.7–1024.9, 27 %)
SpawnBtn               ImageButton 836–1086 × 818–928.7         section
  Keycap               Frame       1021–1071 × 803.4–853.4     hidden; live copy { Key "F" } (50 design px)
  Blob                 Frame       836–1086 × 817.9–928.6
    Bubble1–6          ImageLabel  (Bubble5 / Bubble6 are the two drips, 1003.5–1025.5 / 878–900 × 905.2–932.2)
    Body               ImageLabel  847.5–1066.5 × 819.7–919.7  the lime jelly + 3.5 px outline; attribute ShineMask
    Rim                ImageLabel  851–1063 × 823.2–916.2      extra: Figma's second Body layer (inner white rim + glow)
    Shade              Frame       855.6–1044 × 824.4–914.4    empty, as in Figma
    Swirls             ImageLabel  854.7–1058.7 × 828.8–911.8
    Shine              ImageLabel  854.5–1056.5 × 830.9–905.9
  Title                Frame       860.1–1052.1 × 846.1–892.3  { Shadow, Text } "SPAWN" FredokaOne 40 (46.2), 3 px stroke, shadow 0 2
Status                 Frame       1261–1679.7 × 37–63          section (Figma's CURRENT spot; see "Status" below)
  Region               TextLabel   1261–1377.4 × 39–58.9       "Los Angeles" Montserrat ExtraBold 16.3 (19.9), #C9CBCF 55 %
  Pin                  ImageLabel  1375.9–1392.9 × 40–63       picture, 55 %
  Ping                 TextLabel   1415–1482.6 × 36.9–62.6     "62ms" 21.1 (25.7), #C9CBCF 55 %
  Fps                  TextLabel   1480.3–1567 × 36.9–62.6     "60 FPS" 21.1 (25.7), #1FB24A 75 %
  Version              TextLabel   1559.7–1690.9 × 40–62.9     "Version 0.41" 18.8 (22.9), #C9CBCF 55 %
Players                Frame       1546–1886 × 77–323           section (the Leaderboard overlay)
  Header               Frame       1585–1841 × 77–111
    Bar                ImageLabel  1580.2–1846.2 × 74.1–118.1  notched both ends (picture, Stretch)
    Title              TextLabel   1596–1778 × 85.2–102.5      "PLAYERS [25 / 25]" FredokaOne 15 (17.3), left
    Trophy             ImageLabel  1784.1–1818.1 × 77–111
  Slot1                Frame       1585–1841 × 119–153         rows 43 px apart (Slot5 41)
    Bar                ImageLabel  1580.2–1846.2 × 116.1–160.1 dark 9-slice (R29)
    PlayerName         TextLabel   1596–1770 × 127.2–144.5     "LiamBorn" FredokaOne 15 (17.3), left, 174 wide
    Wins               TextLabel   1776.2–1826.2 × 127.2–144.5 "10", centred, 50 wide
  Slot2                Frame       1580–1841 × 162–196         Bar 1575.2–1846.2 × 159.1–203.1
  Slot3                Frame       1580–1841 × 205–239         Bar 1575.2–1846.2 × 202.1–246.1 (HIDDEN: sample "you" row)
  Slot4                Frame       1580–1841 × 248–282         Bar 1575.2–1846.2 × 245.1–289.1
  Slot5                Frame       1582–1841 × 289–323         Bar 1577.2–1846.2 × 286.1–330.1
  YouBar               ImageLabel  1547.2–1891.2 × 201.1–247.1 the white "you" bar (334 × 36 + shadow), 9-slice, ZIndex 0
  Arrow                ImageButton 1538.3–1575.3 × 75.7–119.7  ▶ (white, drop shadow baked)
TopBar                 Frame       1647–1854 × 29–93            section (the TopBar overlay, Figma's OPEN layout)
  Pill                 Frame       1647–1841 × 29–63           #121418 at 95 %, UICorner 17, UIShadow 0 2 r4 40 %
  SettingsBtn          ImageButton 1777–1807 × 31–61           { Hover (hidden), Icon 30 px }
  NewsBtn              ImageButton 1745–1775 × 31–61           { Hover (hidden), Icon 30 px }
  DailyRewardsBtn      ImageButton 1713–1743 × 31–61           { Hover (hidden), Icon 30 px }
  CodesBtn             ImageButton 1681–1711 × 31–61           { Hover (hidden), Icon 24 px }
  PlaytimeRewardsBtn   ImageButton 1649–1679 × 31–61           { Hover (hidden), Icon 28 px }
  Tip                  Frame       1754–1854 × 60.9–93         HIDDEN; drawn under SettingsBtn as in Figma
    Pill               Frame       1754–1854 × 68.8–93         white, UICorner 15
    Label              TextLabel   1749–1859 × 72.2–89.5       "Settings" FredokaOne 15 (17.3), black
    Pointer            ImageLabel  1790.4–1808.4 × 59–70       white triangle pointing up (apex ≈ x 1795)
  CloseBtn             TextButton  1809–1839 × 31–61           "X" FredokaOne 20, white
Party                  Frame       1097–1203 × 843–893          section
  Me                   Frame       1097–1147 × 843–893         the dark square
    Headshot           ImageLabel  1099–1145 × 844–890         EMPTY (HudPolished sets your headshot), ScaleType Crop
  InviteBtn            ImageButton 1153–1203 × 843–893         the dark square
    Plus               ImageLabel  1170–1186 × 860–876         white + tinted #6A6A6A
Currency               Frame       19–289 × 898–1040.5          section, at FRAME size (HudPolished applies CurrencyScale 0.8)
  Coins                Frame       25–289 × 898–958
    Holder             Frame       56–289 × 902–954            #0E0E0E at 90 %, UICorner 3.13
    AddBtn             ImageButton 242.2–284.2 × 906.8–948.8   its Image is the yellow tile
      Icon             ImageLabel  252.9–274.9 × 917.6–938.6   white + tinted #1A1A1A
    Counter            TextLabel   78.4–238.8 × 905.7–950.3    "999,999" FredokaOne 38.6 (44.6), centred
    Icon               ImageLabel  25–85 × 898–958             the coin
  Gems                 Frame       19–289 × 967.1–1040.6
    Holder             Frame       56–289 × 978–1030
    AddBtn             ImageButton 239.8–281.2 × 982.7–1024.1  its Image is the blue tile { Icon }
    Counter            TextLabel   88.1–229.9 × 981.3–1025.9   "999,999"
    Icon               ImageLabel  25.8–85.8 × 973.9–1033.9    the gem, Rotation 15 (Figma −15°)
```

The full listing with every part, box and asset id: [`tree_dump.txt`](tree_dump.txt).

## Notes for the binders

**Light (lhp-hud, ★ D2).** Move `Hotbar.Light` to the lit tab (its box is the splat's; Loadout at rest). Tint
`Glow`, `Shadow` and `Holder` with `ImageColor3` = the tab's ink; `Holder.Gloss` holds the splat's white highlights and
is never tinted: give it the Holder's `ImageTransparency` when you fade the light. Holder × ink + Gloss rebuilds the
drawn splat; the inks below reproduce the plan preview's tinted splats within ~2/255 (`art/check_tints.png`):

| `Light` attribute | Ink (ImageColor3) |
|---|---|
| `InkLoadout` | 20, 176, 255 (the drawn blue) |
| `InkInventory` | 255, 23, 39 |
| `InkShop` | 255, 207, 11 |
| `InkGamemodes` | 255, 130, 23 |
| `InkPass` | 171, 35, 255 |

The preview's `TABS[].ink` values in hud.js (#258cf7 …) are other colours (rings / drops); for the splat use these.

**Tabs.** Dim icons are `ImageTransparency 0.73` (27 %), the lit one 0; titles #E8F4FF lit / #6C6D73 dim. Each tab has
an `IconShadow` (black copy, 3 px down; attribute `LitTransparency = 0.55`): 0.55 on the lit tab, 1 on dim tabs.
Badges are at full strength on every tab (★ D3, `BadgeDim = false`); Figma drew them at 27 % on the dim tabs.
Titles are FredokaOne 18 for all five (★ D4), centred on the preview's label centres, boxes fitted to each word.

**SPAWN.** `Blob.Body` has `ShineMask = rbxassetid://80312964130239` (white silhouette of the uploaded Body picture,
same framing). `Rim` is an extra layer (Figma's second Body: the inner white rim and glow); scale / fade it with Body.

**Party.** `Me` and `InviteBtn` are the dark squares (native: UIStroke 2 px #666666 inside, faded in from the top by a
UIGradient; UIShadow 0 7 r5 35 %). `Headshot.Image` is empty; attribute `SampleImage` keeps Figma's sample.

**Status (lhp-corner).** The group sits where Figma has it NOW (1261–1680 × 37–63; the user moved it level with the
bar). CONTRACT §1's rule places the right-aligned row 14 px left of the pill on y 46. The text boxes are Figma's
sample widths (TextScaled): size them from TextBounds for live values. Montserrat ExtraBold loads from Roblox's
servers: preload it.

**Players (lhp-corner).** Sample state as drawn: you = row 3 → `YouBar` sits under `Slot3` (ZIndex 0, under every row),
`Slot3.Bar.Visible = false`, Slot3's texts #141418 (`Players` attributes `YouSlot = 3`, `YouText`, `RowText`). Move
`YouBar` to your row (same x; 36 tall, centred on the row), hide that row's `Bar`, darken its texts, and restore the
others. Every `Slot*.Bar` uses one dark 9-slice picture (R29, `SliceCenter 32,0,522,88`) and `YouBar` the white one
(R30, `SliceCenter 32,0,666,92`); `SliceScale = 0.5` is right at 1080p only: keep
`SliceScale = AbsoluteSize.Y / SliceHeight` (attribute: 88 / 92) in `Refit`, as JudgingMeterScreen does. `Header.Bar`
is a plain picture.

**TopBar (lhp-corner).** The template is Figma's OPEN layout: centre line y 46, buttons 32 px apart, centres right to
left CloseBtn 1824, SettingsBtn 1792, NewsBtn 1760, DailyRewardsBtn 1728, CodesBtn 1696, PlaytimeRewardsBtn 1664;
`Pill` 1647–1841 (194 × 34). Rest (`TopBarRest = "Gear"`): the gear alone in the X slot (centre 1824) in a 34 px pill
(1807–1841). Every `Hover` starts hidden (show it at `BackgroundTransparency 0.25`, attribute `HoverTransparency`).
`CloseBtn` is a TextButton: its own background is its hover circle (#C9C9C9; 1 at rest, 0.25 hovered; a child would
cover the X). `Tip` starts hidden; Figma draws the pill 12 px right of the button centre with the pointer's apex
≈ 3 px right of it (every hidden Description is drawn the same way); the plan centres the pill under the button and
sizes it to the name (Settings, News, Daily Rewards, Codes, Playtime Rewards, See more / See less, Soon!).

## Pictures (asset ids)

| Part | Asset | Key |
|---|---|---|
| Hotbar.Plate | 115164306027248 | R1 |
| Light.Holder / Light.Shadow (white splat) | 91880491965778 | X1 |
| Light.Holder.Gloss | 99697612870993 | X2 |
| Light.Glow (white) | 132187367138024 | X3 |
| SpawnBtn Body ShineMask | 80312964130239 | X4 |
| Loadout / Inventory / Shop / Gamemodes / Pass Icon (+ IconShadow) | 118247423631342 / 129209190631898 / 88495255795837 / 121914134635947 / 109766753752958 | R5 R7 R9 R11 R13 (LobbyHUDNew's uploads, pixel-identical) |
| SPAWN Bubble1 / 2 / 3 / 4–6 | 110547948718380 / 84209463061183 / 139477652120703 / 80127049845159 | R15–R20 |
| SPAWN Body / Rim / Swirls / Shine | 91804491133261 / 93011333767558 / 140061352423756 / 71438584118810 | R21–R24 |
| Status Pin | 116317270625202 | R25 |
| Players Header.Bar / Trophy / Arrow | 86824988123910 / 74266135015636 / 106895643467385 | R27 R28 R33 |
| Players Slot1–5 Bar (dark 9-slice) | 89435490100362 | R29 |
| Players YouBar (white 9-slice) | 121936300807246 | R30 |
| TopBar Settings / News / Daily Rewards / Codes / Playtime Rewards Icon | 87269882894021 / 109752726061338 / 131606417600308 / 125271364512985 / 112055665226306 | R36 R39 R41 R43 R45 |
| TopBar Tip.Pointer | 118827383288466 | R46 |
| Party Plus | 111394863007931 | R50 |
| Coins AddBtn tile / Gems AddBtn tile / both AddBtn Icon (+) | 120074651072654 / 102149696488941 / 110793993585052 | R52 R56 R53 |
| Coin / gem icon | 93848657319439 / 79625077946047 | R54 R58 |
| Headshot sample (SampleImage only) | 132848446092332 | R48 |
| Import only (the original blue splat / glow, the per-row bars) | 83099814038535 (R3), 75267916021575 (R2), 103194460355511 (R26), 71078854003507 (R32) | |

## Not in this template (CONTRACT: others own it)

The binders, the dispatcher branch, `SpawnAction` and the other live attributes (the lead copies them at the swap),
the Matching Bar (lhp-matchbar), `Notice` / the version line / `LobbySettingsBtn` of today's screen (not in the
CONTRACT tree).

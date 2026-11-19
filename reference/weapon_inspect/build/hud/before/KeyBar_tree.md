# The KeyBar template before this build

`StarterGui.UI.GameplayHUDScreen.Screen.KeyBar`, read on 2026-11-10 (GameplayHUDScreen `Version = "FinalV4"`).
An exact copy is parked in Studio at `ServerStorage.WeaponInspect_Rollback_Hud.KeyBar_before` (57 descendants).

## KeyBar (Frame)

- Position `{0.824141, 0}, {0.96713, 0}` · Size `{0.313177, 0}, {0.0287037, 0}` · AnchorPoint 0.5, 0.5 · ZIndex 13 ·
  BackgroundTransparency 1 · Visible true
- Attributes: `DesignW = 601.299991607666`, `DesignH = 31.000000834465027`, `HintLook = "Pills"`,
  `FigmaNode = "Key Hints 1785:452 (Weapons Frame & Settings 1785:38), 2026-11-07"`
- No `LastPill`, no `LastPillNote`
- Children, in order: `UIAspectRatioConstraint`, `LobbyBtn`, `GrenadeBtn`, `BoardBtn`, `SettingsBtn`

## The four buttons (ImageButton, no image, BackgroundTransparency 1, AnchorPoint 0.5, 0.5, all Visible)

| Button | ZIndex | Position X scale | Size X scale | DW | DX | Fold | Key | Word |
|---|---|---|---|---|---|---|---|---|
| `SettingsBtn` | 1 | −0.0519196 | 0.237946 | 143.0769 | 1178.9423 | false | K | Settings |
| `BoardBtn` | 2 | 0.279718 | 0.361876 | 217.5962 | 1341.0961 | true | TAB | Leaderboard |
| `GrenadeBtn` | 3 | 0.611355 | 0.237946 | 143.0769 | 1577.7692 | false | G | Grenade |
| `LobbyBtn` | 4 | 0.881027 | 0.237946 | 143.0769 | 1739.9230 | **true** | L | Lobby |

Every button: Position Y scale 0.5, Size Y scale 1, `DH = 31.000000834465027`, `DY = 1029.000019133091`,
`PadShift = 0`.

## Inside each button

- `Pill` (Frame, colour 5, 5, 7, ZIndex 1) with `UICorner` (0.5), `UIStroke` (colour 43, 46, 53, thickness 1.19,
  `BaseThickness = 1.1923`, Border) and `Flash` (white Frame, BackgroundTransparency 1, ZIndex 2, its own `UICorner`)
- `Keycap` (Frame, ZIndex 3) with `Key` (TextLabel, FredokaOne, white, `FitLine = true`, a dark `UIStroke` of 2.98).
  `GrenadeBtn` also has `Keycap.LightClip.Light.KeyDark` (anchors 0.5, 1) and a grey `Key`
- `Label` (Frame, ZIndex 4) with `Text` (TextLabel, FredokaOne, colour 238, 238, 238, `FitLine = true`)
- `Splat` (ImageLabel `rbxassetid://70566078588928`, colour 5, 5, 7, ZIndex 0, Visible false, Position 0.04, 0.5,
  Size 0.68, 3.15, with a `UIAspectRatioConstraint`)

`LobbyBtn` boxes: Keycap Position `0.10625, 0.411538` Size `0.2125, 1.523077`; Label Position `0.39375, 0.538462`
Size `0.395833, 0.665385`.

## What this build changed here

- Added `InspectBtn` (a copy of `LobbyBtn`: key V, word Inspect, `Fold = false`, Keycap Position X 0.133333 / Size X
  0.266667, Label Position X 0.479167 / Size X 0.458333, a `Note` attribute)
- `LobbyBtn.Visible = false`
- KeyBar attributes `LastPill = "Inspect"` and `LastPillNote`

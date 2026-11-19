# Lobby Minimal — redesign plan for every InkShot lobby frame (temp)

**Status (2026-10-29): plan + videos only. Nothing changed in Studio or Figma.** Decisions are ★ recommended, none
chosen yet. Say "go with the recommendations" (or pick per decision) and "build it" when you want it in WIP.

## 0. The ask

> Redesign all the lobby Frames focusing much on UX based and very minimalistic design style, and simple colors —
> 1. Weapons/loadout (no equip buttons) 2. Inventory 3. Shop (coming soon) 4. Gamemodes 5. Pass (coming soon).
> Keep the Gameplay looking as how it currently looks. Also do a very simplistic UI for the crate openings. … this
> will all be temp once I come up with a design style to match how the gameplay looks.

Read as: **one quiet, flat style for the 5 lobby frames + the crate opening, built cheap to add and cheap to replace**.
The match HUD, crosshair, join loadout pick (EquipScreen), death screen, Top 3, map vote and teleport screens are not
touched. The lobby HUD itself (hotbar, SPAWN, currency, party) is not in the list and stays (D1).

## 1. At a glance

| Frame | Today (live in WIP) | Minimal version | Videos |
|---|---|---|---|
| **Style** | each frame its own look (goo, slime, art cards, Fredoka) | one shell: Back + title + tabs + currency, dark flat surfaces, one lime accent, Builder Sans, 80–250 ms motion | `style_guide.mp4` |
| **Weapons / Loadout** | InkShot Loadout (WeaponsScreenV2) | §4 | see §4 |
| **Inventory** | Figma Inventory (InventoryScreenV2) | §5 | see §5 |
| **Crate opening** | 3D show on the lobby plate + CrateOverlay | §6 | see §6 |
| **Shop** | WeaponShopScreen (bundles, Group 364) | coming soon + "Open Loadout" (§3) | `shop_soon.mp4` |
| **Gamemodes** | InkShot Gamemodes art cards + matchmaking | §7 | see §7 |
| **Pass** | this week's quests (PassScreen, 10-19 D2) | coming soon (§3) | `pass_soon.mp4` |
| **All of it** | | the lobby tour: every frame in a row | `lobby_tour.mp4` |

## 2. The style — "InkShot Minimal (temp)"

The full spec is `CONTRACT.md` (tokens, type, layout, motion ids) and the kit `kit/` renders it. In short:

- **Colours:** surfaces `#15161C` / `#1D1F27` / `#272A35`, text `#F2F3F5` / `#A3A8B5` / `#6B7080`, one accent
  **`#C5F23A`** (the SPAWN lime: primary buttons, focus ring, active tab, "selected"), coin `#FFC83D` and gem
  `#59C8FF` only on their icons and prices, `#FF5A5F` only for errors. Rarity colours appear only as a 3 px card
  edge, a dot or a label, never a fill. No gradients, glows, goo, drips, splats or textures.
- **Type:** Builder Sans (built into Roblox): Title 40, H2 28, H3 22, Body 18, Small 15, Label 13 caps.
- **Shell (same on every frame):** `‹ Back` + title top-left, tabs next to it, coins / gems top-right (read-only;
  the + top-ups stay on the lobby HUD), key hints bottom-right that follow the input (keyboard / gamepad; none on
  touch). The lobby stays visible behind, blurred 12 + 78 % dark.
- **Motion (K1–K10):** open 220 ms rise + fade with a 30 ms stagger, close 140 ms, tab slide 200 ms, hover 120 ms,
  press 80 + 120 ms, select ring 120 ms, toast 200 ms in / 2.4 s / 200 ms out, numbers count 400 ms, deny = a 240 ms
  shake + red reason, dialogs scale 0.98 → 1 in 160 ms. Nothing loops except a spinner.
- **Scaling:** one rule, `scale = min(W/1920, H/1080)`, anchor 0.5 / 0.5. Phones (< 500 pt tall) get their own stacked
  layout on a 1097 × 507 canvas shown ×1.75, so body text ≈ 14 pt and primary buttons ≈ 43 pt.
- **Input:** Backspace / B = Back (Esc stays Roblox's menu), Q / E or LB / RB = tabs, Enter / A = select, a default
  gamepad selection on every frame, the accent ring as the focus look.

## 3. Shop + Pass — coming soon

**Today.** The hotbar's ShopBtn → `Open("Shop")` → LobbyFlow (mode "Shop") → **WeaponShopScreen** (Group 364, bundles,
OpenWipe, Menu 43; its badge counts bundles on sale you don't own). PassBtn → **PassScreen** (`Version = "QuestsPass"`,
the Tab board's quest panel ×1.55 filled by QuestController via PassController, Menu 39; 10-19 D2).

**Minimal.** Both open the same **coming-soon frame**: the shell, a 96 px icon tile, "COMING SOON" in the accent,
one headline, one line, what's coming as 3 quiet rows, and **one useful action**:
- **Shop:** "The Shop is on its way" · "Weapon skins, bundles and crates will be sold here. You can already buy guns
  with coins in Loadout." · rows Weapon skins and bundles / Crates / Gems and coin packs · **Open Loadout →**.
- **Pass:** "The Pass is on its way" · "Play matches to level up a season of rewards: skins, titles and crates." ·
  rows Level up by playing matches / Free rewards every few levels / A new season, new rewards · the line "Weekly
  quests are on the board during a match (Tab)".
- Phones: headline + line + the action only (rows dropped).

| Id | Trigger | Motion |
|---|---|---|
| S-M1 | open | K1: lobby blurs + dims 180 ms; top bar, then icon → label → title → line → rows → action, 30 ms apart, 220 ms each |
| S-M2 | hover / focus the action | K4 / K6 |
| S-M3 | Back (button, Backspace, B) | K2 140 ms, the lobby HUD returns |

**Input.** Gamepad default = the action (Shop) / Back (Pass); B / Backspace = Back; Enter / A = the action.

**Build.** One template `StarterGui.UI.SoonScreen` built by code from the kit module (§9), with a `Topic` attribute
("Shop" / "Pass") that picks the strings; Menu layer, no OpenWipe (D2). LobbyFlow: mode "Shop" opens `SoonScreen`
(Topic Shop) instead of WeaponShopScreen when `LobbyStyle = "Minimal"`; PassBtn opens it with Topic Pass instead of
PassScreen. WeaponShopScreen and PassScreen stay in the place untouched (rollback = flip `LobbyStyle` back). The Shop
badge is hidden while Shop is coming soon (D9). Specs: SoonScreen.spec (both topics, Back, default selection, the
Open Loadout hand-off, no badge), LobbyFlow routing under both styles.

| Id | Decision | ★ Recommended | Alternative |
|---|---|---|---|
| S1 | What the hotbar Shop opens | ★ the coming-soon frame (your ask) | keep WeaponShopScreen |
| S2 | The bundle card that pops on every join (MonetizationPackScreen) | ★ keep it (it's the only place bundles show; separate from the hotbar) | stop the auto-pop while the Shop is coming soon |
| S3 | Pass | ★ coming soon + the "quests are on Tab in a match" line — **reverses your 10-19 D2** (quests in Pass), as you asked | coming soon + this week's 3 quests listed under it (`stills/pass_quests_alt.jpg`) |
| S4 | Shop's one action | ★ "Open Loadout →" (where coins can be spent today) | no action, Back only |
| S5 | One frame for both | ★ one `SoonScreen` with a Topic | two templates |

## 4. Weapons / Loadout — (from `screens/weapons/NOTES.md`)

_pending: merged when lm-weapons reports._

## 5. Inventory — (from `screens/inventory/NOTES.md`)

_pending._

## 6. Crate opening — (from `screens/crates/NOTES.md`)

_pending._

## 7. Gamemodes — (from `screens/gamemodes/NOTES.md`)

_pending._

## 8. Global decisions

| Id | Decision | ★ Recommended | Alternative |
|---|---|---|---|
| D1 | The lobby HUD (hotbar, SPAWN, coins/gems, party row) | ★ unchanged (not in your list) | give it the minimal look too |
| D2 | Opening a frame | ★ the K1 fade + rise (≈ 0.25 s). **Reverses your 10-13 pick** ("the same spawning-into-a-match effect" on every UI frame) for these frames only; the OpenWipe flag stays on the screens' ScreenPolicy behind `LobbyStyle` | keep the SPAWN splat wipe (≈ 2.5 s) · the wipe's Reveal style (≈ 0.9 s) |
| D3 | Font | ★ Builder Sans (Roblox's own, clean, reads well small) | Fredoka (the gameplay font) |
| D4 | Accent | ★ InkShot lime `#C5F23A` (= SPAWN) | your team ink colour · white |
| D5 | What's behind a frame | ★ the lobby, blurred 12 + 78 % dark | an opaque dark background |
| D6 | Switching | ★ one switch, `LobbyStyle = "Minimal"` / `"Current"` (attribute on LobbyController), so all frames flip together and back; each screen still has its own `Version` dispatcher | per-screen switches only |
| D7 | Settings (also opened in the lobby) | ★ unchanged (not in your list) | same shell later |
| D8 | Sounds | ★ the existing UiHover / UiClick / UiConfirm / UiBack / UiError / UiOpen / UiClose | quieter set |
| D9 | Hotbar badges for Shop / Pass | ★ none while they're coming soon (no badges that lead nowhere) | keep the Shop bundle badge |

## 9. Build plan (when you say build)

Everything is new code behind switches; the current frames stay in the place as the rollback.

| Step | What | Notes |
|---|---|---|
| B0 | `ReplicatedStorage.Shared.Config.MinimalStyle` (tokens: colours, type sizes, radii, motion ms) + `Client.UI.MinimalKit` (builders: Shell, Button, Tabs, Card, Chip, Price, Toast, Popover, ComingSoon, KeyHints; motion helpers K1–K10 on TweenService; Lighting BlurEffect 12 while a frame shows; input-mode hint swap) | templates are built by code (no Figma design to import); every GuiObject in Scale, anchor 0.5 / 0.5, UIScale for phones; Builder Sans via `Font.new("rbxasset://fonts/families/BuilderSans.json", weight)` |
| B1 | Shop + Pass `SoonScreen` | smallest frame; proves the kit, LobbyFlow routing and `LobbyStyle` |
| B2 | Gamemodes | new template + binder behind GamemodesController (`Version = "Minimal"`) |
| B3 | Inventory + crate opening UI | InventoryScreen dispatcher → V3; CrateController's opener UI behind a style switch |
| B4 | Weapons | WeaponsScreen dispatcher → V3; no Equip anywhere |
| B5 | Swap + checks | park current templates in `Drafts`, `LobbyStyle = "Minimal"`; device check at 11 sizes, gamepad paths, suites (Lobby, UIKit, Inventory, Crates, Equip), one live playtest |

Rollback: `LobbyStyle = "Current"` (no code change); per screen the `Version` dispatchers still pick the old binders.

## 10. Videos

| File | Length | Shows |
|---|---|---|
| `videos/style_guide.mp4` | 16 s | colours, type, buttons, tabs, cards, the buy dialog, toast, count, select, deny, gamepad focus |
| `screens/shoppass/videos/shop_soon.mp4` | 7.5 s | lobby → Shop → coming soon → hover Open Loadout → Back |
| `screens/shoppass/videos/pass_soon.mp4` | 7.5 s | lobby → Pass → coming soon → Backspace |
| stills | | `screens/shoppass/stills/` shop_gamepad, shop_phone, pass_phone, pass_quests_alt |

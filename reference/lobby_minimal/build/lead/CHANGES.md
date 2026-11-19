# Lobby Minimal — lead build record (B0 kit, B1 Shop + Pass, swap, checks)

User, 2026-10-29: "After the plan is completely finished please look everything over and implement all of the UI, make
sure everything is scaled for Mobile, Console, and PC." → every ★ pick of `../../PLAN.md`. Contract:
`../BUILD_CONTRACT.md` (ownership, Studio rules, kit updates log, decisions log). Screens: `../weapons`, `../inventory`,
`../crates`, `../gamemodes` (each its own CHANGES.md).

## The one switch (rollback)

`ReplicatedStorage.Shared.Config.MinimalStyle` attribute **`LobbyStyle`**: absent / `"Minimal"` = the minimal frames
bind (where a screen's gui has a `Minimal` child); **`"Current"` = every screen binds its pre-2026-10-29 design**, the
menus get their splat wipe and transitions back, Shop opens the bundle shop and Pass this week's quests. No code change.

## B0 — style + kit (pushed 2026-10-30 ~01:03Z, Edit)

| Script | Bytes | Checksum | Notes |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.MinimalStyle` | 6002 | 1501666347 | NEW. Tokens, type, radii, K1-K10 times, design sizes, `isMinimal()`, rarity = `ItemRarity.Color` (D10; Common stays grey) |
| `StarterPlayer.StarterPlayerScripts.Client.UI.MinimalKit` | 51133 | 4225262318 | NEW (v1 49384 → v2 49766 comingSoon order → v3 50595 fader fix + Quiet → v4 LayoutHidden / Rebase / phone Back) |

Icons: 30 white line icons (`icons/*.png`, rendered by `icons/render_icons.mjs` from the HTML kit's paths) + coin + gem
uploaded 2026-10-30; ids in `icons/ids.json` and `Kit.Icons`, `Kit.Coin` (71380295552106), `Kit.Gem` (133025753349175).

Kit smoke (Studio drawing, 01:05Z): `captures/kit_smoke_studio.jpg` (shell, tabs, coming-soon block, Legendary card
selected, primary button focused).

## B1 — Shop + Pass "coming soon" (S1-S5 ★)

| Script | Bytes | Checksum | Was |
|---|---|---|---|
| `Client.Controllers.PassController.SoonMinimal` | 12322 | 3898701489 | NEW: builds + binds PassScreen.Minimal (Topic Shop / Pass) |
| `Client.Controllers.PassController` | 34932 | 4259114182 | 30793 / 3412949528: binds SoonMinimal when the gui has Minimal and LobbyStyle is Minimal (bind / shown / hidden / step / press / inspect / default) |
| `Client.Controllers.LobbyController` | 118363 | 1919279470 | 116986 / 853390135: `LobbyController.minimalSoon()`, `.soonRoute(screen)` (Shop / Pass → flow "Pass" + gui Topic), Hud Open + OpenScreen route through it, Shop badge 0 while coming soon (D9). No new top-level locals |
| `Client.Controllers.UiScreens` | 28839 | 1710517764 | 27824 / 1843097722: `showsMinimal(gui)` → Show / Hide use no splat wipe and no transition (D2; the frame plays K1 itself) |
| `ServerStorage.Tests.Lobby.SoonMinimal.spec` | 7170 | 2704579166 | NEW: 9 passed, 0 failed |

Template: `StarterGui.UI.Drafts.LobbyMinimal.PassScreen` (Folder) > `Minimal` (76 descendants, every anchor 0.5) —
moved into `StarterGui.UI.PassScreen` at the swap. Until then everything above is inert (no Minimal child → today's
quests, bundle shop, wipe).

Device check (dump_layout.lua → render_dump.py, Studio not drawing): Shop + Pass at 11 sizes — 1920×1080, 2560×1440,
3840×2160, 1366×768, 1280×720, 1024×768, 1180×820 (desktop board, letterboxed on 4:3) and 932×430, 844×390, 800×360,
667×375 (phone layout: rows drop, short line, Back 112×56). No off-screen parts, no small taps; only small text = the
13 px caps label at 7.9-10 pt on the smallest phones (bumped to 15 px on phones). `captures/device/*.jpg|html`.

Known limit: on 4:3 / 16:10 screens the 16:9 board is letterboxed (top bar not at the very top; scrim covers all).

## Swap — DONE 2026-10-30 ~01:35Z (Edit, one recording; `push_swap.lua` then `swap_run.lua`)

| Change | Bytes | Checksum | Was |
|---|---|---|---|
| `Shared.Types.Keys` + `UiScreens.CrateOpenScreen` | 19544 | 3028320394 | 19396 / 3752866938 |
| `UiScreens.ScreenPolicy` + `CrateOpenScreen = { Menu, Order -2 (DisplayOrder 38), None, no cues }` | 11745 | 1292037286 | 11388 / 1243448429 |
| `Tests.UIKit.UiScreens.spec` 24 → 25 screens | 17783 | 3169083434 | 17679 / 1558009653 |
| `Tests.UIKit.Contracts.spec` 24 → 25 screens | 18776 | 1475961830 | 18708 / 1220547304 |
| `Tests.Lobby.PassScreen.spec` clones drop `Minimal` (quests path stays tested) | 20725 | 889164364 | 20420 / 505005947 |

`swap_run.lua` (1883 / 4240012675): moved `Drafts.LobbyMinimal.<X>.Minimal` into `StarterGui.UI.<X>` for PassScreen (76
desc), GamemodesScreen (295), InventoryScreen (274), WeaponsScreen (369); moved `CrateOpenScreen` (ScreenGui) into
`StarterGui.UI` (25 ScreenGuis = #Keys.UiScreens); set `MinimalStyle.LobbyStyle = "Minimal"`. The empty draft folders
stay in `Drafts.LobbyMinimal`.

Screen sessions' own records (scripts, specs, device checks): `../weapons/CHANGES.md`, `../inventory/CHANGES.md`,
`../crates/CHANGES.md`, `../gamemodes/CHANGES.md`.

**W3 (skins worn per gun) — DONE 2026-10-30.** The answer (b, additive `SkinByGun`, no version bump) reached lm-weapons
at ~11:42Z on the user's go. Its server half is pushed (record: `../weapons/CHANGES.md` "W3 server half" / "W3 push
result": ProfileSchema, Types, RequestSchemas, Remotes, InventoryService.SkinWear + Inventory, ProfileAdapter,
Data/WearSkin.spec). The lead's half (`push_w3.json`):

| Script | Bytes | Checksum | Was |
|---|---|---|---|
| `Client.Controllers.LobbyController` | 119322 | 2729015171 | 118363 / 1919279470: actions `WearSkin` → `RequestWearSkin { ItemId, SkinId }` (profile not loaded → "Your profile is still loading"); Notify `WearSkinResult` refused → Loadout notice (SkinNotOwned / NotOwned / UpdateFailed / else "Skin not saved"). No new top-level locals |
| `Tests.UIKit.Contracts.spec` | 18973 | 111155307 | 18776 / 1475961830: REQUESTS + RequestWearSkin, validators 13 → 14 |
| `Tests.QA.Integration.RemoteFuzz.spec` | 24702 | 684685183 | 24369 / 2299238686: template RequestWearSkin (QaNoSuchItem + QaNoSuchSkin) |

Now any gun's owned skin is worn from the Loadout (the W3 B fallback "pick it at match join" only shows if
`actions.WearSkin` is missing).

**Match-join cards (user: "Yes, fix it", 2026-10-30)** — the LoadoutSelect v2 frame (UI.EquipScreen, EquipViewV4) showed
"Default" for a gun in no saved loadout, though it spawns in its saved skin. Now (`push_equip.json`):

| Script | Bytes | Checksum | Was |
|---|---|---|---|
| `EquipController.EquipModel` | 31192 | 229263143 | 29923 / 1955915906: draft input / state `SkinByGun` (no "Default" entries), `dSavedSkin(state, id)`; `dPick` of a gun the card doesn't hold takes its saved skin (was: default) |
| `EquipController.EquipViewV4` | 45245 | 4178811501 | 45107 / 3167029938: a gun card that isn't the slot's pick shows its saved skin (3D render) |
| `Client.Controllers.EquipController` | 59065 | 1076355697 | 58870 / 420663865: draft gets `data.SkinByGun`; `repairSlots` gives the replacement gun its saved skin |
| `Tests.Equip.EquipDraft.spec` | 40536 | 608394544 | 39150 / 1719416494: + "a gun picked off its card wears its saved skin" |

Equip 181/0. Live (join preview): Koi Pond worn on the Ink AK → the AK card draws Koi Pond, the others their art
(`captures/live/19_*`); picking the AK fills slot 1 with Ink AK + `InkAK_KoiPond` (`20_*`). The frame saves every
pick into the selected loadout (its D11 rule), so the test profile's loadout 1 was put back (Sniper, no skins) and the
AK back to Default; no client / server warnings.

Runs (W3 lead half): UIKit/Contracts 10/0 (was 9/1 until the count), Core/Contracts 10/0, WeaponsScreen
45/0, Lobby/Loadout 95/0, Data/WearSkin 12/0. **Live check (playtest, ~12:05Z):** Ink AK (in no loadout) → Skins →
Koi Pond: worn at once, still worn after the 5 s overlay (the profile's SkinByGun agreed), toast "Koi Pond on the Ink
AK", list icon in Koi Pond (`captures/live/18_wear_skin_non_loadout_gun.jpg`); put back to Default (held); client: no
warnings or errors. Left alone (lm-weapons' note): the match-join LoadoutSelect card of a gun in no saved
loadout still reads "Default", although the gun spawns in its saved skin (GetSpawnLoadout). Live now: W3's fallback — a skin on the gun in your loadout saves through the
existing loadout save; other guns say "Pick the <gun> when you join a match to wear its skins".

## Checks (2026-10-30, Studio not drawing)

**Full suite after the swap:** 6817 passed, 24 failed, 94 skipped (167 s). Ours, fixed and re-run green:
- `Lobby/WeaponsScreenV2` (13): its clones now drop `Minimal` (29346 / 4033884331, was 29070 / 552684915) → 17/0.
- `Lobby/PassScreen` anchors / Scale walk skips `Minimal` (21102 / 2617563331) → 22/0.
- `UIKit/UiScreens` authored design size: `StarterGui.UI.CrateOpenScreen` got `DesignWidth = 1920`, `DesignHeight = 1080`
  → 16/0. Contracts 10/0, Crates 165/0, SoonMinimal 9/0.
Left (not ours / need Studio drawing): Maps/TidewaterPlaza TestingMap (known), Foundation/Schema timing (0.0508 < 0.05),
UIKit/UiFx ×2, UIKit/UiFxOoze, Lobby/LobbyDrips, Lobby/LobbySpawnShine ×2 (real-time tweens), InputCamera/KeyBindsRuntime
HudKeycaps (the HUD clean-up session's area), UIKit/OpenWipe hold (filtered run; real-time wait).

Per-screen filtered runs (sessions): Weapons Min 19/0 + model 21/0, WeaponsScreen 45/0, LoadoutStage 21/0; Inventory
192/0 (Min 15/0); Crates 165/0 + Inventory/CrateHandoff 7/0; GamemodesMinimal 23/0, GamemodesScreen 25/0, Matchmaking 32/0.

**Device checks:** every screen at 11 sizes through layout dumps (screen_capture times out while Studio is in the
background): see each session's `captures/`.

## Live playtest — PASSED 2026-10-30 ~11:45Z (Studio in front, 15 fps, viewport 1464 × 721)

Captures: `captures/live/01-17_*.jpg`. Every frame opened from the real lobby hotbar (LobbyController DevBridge
`Press { Screen = "LobbyScreen", Path = "Screen.Hotbar.Categories.<X>Btn" }`).

| Step | Result |
|---|---|
| Loadout | opens 0.02 s after the press, `Design` Min; 141,379 coins, 4 / 4 owned, Ink Sniper "IN YOUR LOADOUT", no Equip button anywhere (01) |
| Wear a skin (W3 fallback) | Nebula on the Sniper: loadout `Skins.Primary = InkSniper_Nebula`, save sent and acked in 0.4 s, toast "Nebula on the Ink Sniper" (02); set back to Default (`Skins = []`) |
| PREVIEW → BACK | the showroom try-out opens (03); its BACK returns to the Loadout exactly as left: Sniper, Skins view (04) |
| Slot tabs / Back | Secondary 1 owned, Utility 2, Abilities "2 COMING SOON"; Back → lobby at once |
| Inventory | consumables ×4 / ×3 / ×2, RichText tab counts draw right (05); an admin-given Koi Crate arrives live: Crates 1 + NEW chip, odds rows, "Open ×1" (06) |
| Crate round trip | Open ×1 → CrateOpenScreen up at 0.11 s, Summary: Golden Carp (Epic, Ink Sniper) duplicate +2,500, "No Koi Crates left" (07); Done → frame gone 0.21 s, Inventory back, coins count 141,379 → 143,879 by 0.62 s, empty Crates tab falls back to Consumables |
| Shop | PassScreen.Minimal, Topic Shop, "The Shop is on its way" (08); Open Loadout → WeaponsScreen; Back → lobby |
| Pass | Topic Pass, "The Pass is on its way", quests line (09); Back → lobby |
| Gamemodes | list + details (10); Play TDM: screen stays with "SEARCHING 0:00", Studio matchmaking finds at 1.2 s, screen closes 1.3 s later, TELEPORTING banner, the Studio trip loads TDM / Tidewater Plaza as before (11) |
| Queue hand-off (client-faked status, `MatchmakingController.DevBridge "Status"`) | 1v1 row clock + "Switch to Team Deathmatch" (12); Back → banner lands 0.2 s later on the same clock (13); reopen → banner steps aside, 1v1 picked, "Searching 1v1 · 0:59" + Cancel (14); Cancel → idle, Play again, banner gone |
| Gamepad | D-pad links up / down through the rows; focus drew Roblox's default blue box (15) → **fixed** (kit v5 below), now the lime K6 ring (17) |
| Phone | Gamemodes root forced to 844 × 390 live: Phone mode, Fit 0.769, section tabs + short rows + big Play (16); restored |
| Logs | client: no warnings from any minimal frame; server: `Queue.Rejected Leave: NotQueued` (expected: the faked queue), bots' `Movement.Flight` (not ours), known TurfGridService line |

**What the Studio test profile spent / got:** +1 Koi Crate (admin `crate`), opened → Golden Carp duplicate, **+2,500
coins** (141,379 → 143,879). Nebula worn then put back to Default. Nothing else changed.

**Found + fixed live — kit v5:** `MinimalKit.wire` now sets each button's `SelectionImageObject`: blank when the binder
draws its own focus (`OnFocus`), else the K6 lime ring (shared images), so a pad never shows Roblox's blue box.
MinimalKit 51133 / 4225262318 → **52084 / 3124902407** (`push_kit5.json`). Filtered runs after it: Minimal 64/0,
WeaponsScreenMin 19/0, InventoryScreenMin 15/0, CrateOpen 18/0, SoonMinimal 9/0, Crates 165/0.

**Small things seen → settled (user: "Yes, fix them", 2026-10-30):**
- Gamemodes' footer said "Enter Play" while the button read "Switch to …" or the search block showed. **Fixed** by the
  lead in lm-gamemodes' binder (it was idle): the Enter / A hint follows the button. "Switch" while it reads "Switch to …",
  and no hint when Enter does nothing (your own search, match found, Locked / Off / Busy). GamemodesMinimal 45071 /
  1334047277 → **45457 / 1181266009**; GamemodesMinimal.spec 32156 / 209382046 → **32481 / 3009963573** (3 new
  HintLabels checks). `../gamemodes/push6.json`. Runs: GamemodesMinimal 23/0, GamemodesScreen 25/0, Matchmaking 41/0.
- "Map: Tidewater" on the arcade cards is **right, not changed**. Arcade matches use `GetQuickPlayMaps`, which skips
  test maps (TestingMap is `IsTestMap`), so Play always starts on Tidewater Plaza (the live TDM match did). The TestingMap
  in the screen's rotation state was the lobby server's own background round.

**Playtest trap (cost one restart):** LobbyController DevBridge `"Profile"` is a SETTER (`onProfile(arg)`): calling it
with no argument empties the client's profile view (coins 0, 1 gun). Server data untouched; a new playtest restores it.

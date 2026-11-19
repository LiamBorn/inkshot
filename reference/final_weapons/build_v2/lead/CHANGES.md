# FinalWeapons rework + FiringRangeUI (2026-11-08)

The user: "Replace the Current Weapon/Loadout Frame with the new one located within Figma / Its labeled as 'Final Weapons' ... scaled
correct for Mobile, Console, and PC ... keep all the same effects, animations, and tweens ... Then within the Test Range replace the UI with
the new one / Its labeled as 'FiringRangeUI' ..."

## What's live in WIP (Edit-checked; not published)

**Weapons screen (UI.WeaponsScreen.Final, Design = Final):** the reworked Figma group 1639:2455 (new parts rebuilt on the live template,
unchanged parts keep their pictures and spots): centre column (name, kills, gun) centred on the board; cards 175 x 175 (no Lvl tag, no name
tag; locked = shade + 17 % lock + the item's short name, e.g. SNIPER), halftone on every card; the Selected look = its own tilted pictures +
white edge (crossfade in M5, the card pops); bottom row FAVORITE | EDIT | PREVIEW, coin pill above EDIT on a locked item.
- PREVIEW = the old TEST. EDIT = the old SKINS (label reads ALL GUNS in the skins view; a gun with passives but no skins opens its passives).
  PASSIVES now shows in FAVORITE's place in the skins view. The coin pill = the old BUY (one press), hidden unless locked.
- FAVORITE is new: saved per gun (RequestSetFavorite, server by the favorite helper, build_v2/favorite/CHANGES.md), white + its splat while on
  (the design's two looks), optimistic with a 3 s hold, hidden on locked guns.
- All the old motion stays (M1-M13, ink, sheen, press / hover). PRIMARY tab's halftone and PREVIEW's halftone are gone (removed from your Figma).

**Test Range (UI.GunPreviewScreen.Range.Firing):** FiringRangeUI 1817:774 in Scale + aspect locks: BACK (the old EXIT, same red splat), coins /
gems (live, + says Soon!), the weapon's info (name, rarity pill in its colour, WEAPON / UTILITY / ABILITY, the real description), FAVORITE and
EDIT (EDIT returns to the Weapons screen on that gun's skins), the coin pill in their place on a locked gun.
- Pad: frame at 92 % (title-safe). Touch: Hud.touchLayout (BACK / FAVORITE / EDIT 44 pt+ at the bottom left of the touch buttons, info top
  centre, or under Roblox's top bar on narrow phones).
- Kept from the old HUD because the range needs them (not in the Figma frame): crosshair, scope, touch buttons, the key-hint row (now also F
  Favorite, E Edit, Alt Cursor; pad D-pad left / right), the notice line. Hidden (still built): TEST RANGE title, chip, name tag, status line, DPS
  meter (old Board frame, Visible = false; rollback = remove Firing).
- New keys: F Favorite / E Edit (D-pad left / right). The Touch Reset button moved on screen (it was off the top on 390 pt phones).

## Scripts (bytes / checksum after, 2026-11-08)

| Script | Bytes | Checksum |
|---|---|---|
| LobbyController (try-out hooks Favorite / Edit, State Favorite / Gems; Weapons action Favorite; the Weapons screen now gets the profile's gems) | 131762 | 302032660 |
| Screens.WeaponsScreenFinal | 144192 | 752908644 |
| WeaponsFinalModel | 22564 | 3272259862 |
| WeaponsMotion | 36634 | 2019584496 |
| WeaponsFinalLayout | 51678 | 551744585 |
| Showroom.Range (FAVORITE / EDIT, info to the HUD, poll) | 50927 | 2572136000 |
| Showroom.Range.Hud | 30837 | 3475341511 |
| Showroom.Range.Input | 15183 | 1052222836 |
| Tests.Lobby.WeaponsFinalLayout.spec | 21568 | 3746629916 |
| Tests.Lobby.WeaponsFinalModel.spec | 22519 | 2164916106 |
| Tests.Lobby.WeaponsScreenFinal.spec | 37084 | 2927627923 |
| Tests.Lobby.FiringRangeHud.spec (new) | 7778 | 856376516 |

Server half (RequestSetFavorite): build_v2/favorite/CHANGES.md (Remotes, RequestSchemas, Types.Net, InventoryService, Inventory, Contracts.spec,
RemoteFuzz.spec, Data/SetFavorite.spec).

## Templates

- `StarterGui.UI.Drafts.WeaponsScreen_V3` / `FiringRangeUI_V1`: the built drafts (template_weapons.lua, template_firing.lua: rebuildable).
- `lead/swap.lua` ran 2026-11-08 12:07 EST. Old Final parked: `UI.Drafts.WeaponsScreen_FinalV1`.
- Art uploaded (art/uploads.json, 14 pictures; art/final/, tools/render.py + post.py; boxes art/boxes.json).

## Checks

- `Lobby/Weapons` 220 / 0; `Lobby/TestRange` 22 / 0; `Lobby/ShowroomTryOut` 24 / 0; `Lobby/ShowcaseHud` 12 / 0; `Lobby/FiringRangeHud` 9 / 0;
  `UIKit/Contracts` 12 / 0; `Data/SetFavorite` 10 / 0.
- Full suite: 7,953 passed, 11 failed, 94 skipped (185 s, 2026-11-08 12:17 EST; none from this rework). The 11: 8 need Studio drawing (Mac locked: Hud/HudScreens CombatText x2, Lobby/LobbyDrips, Lobby/LobbySpawnShine x2, UIKit/UiFx Button x2, UIKit/UiFxOoze); Maps/TidewaterPlaza TestingMap (known since 10-18); InputCamera/Settings SettingsSchema (PartyInvites, PartyUI build); Data/ItemRarity match HUD name gradients (nothing here touches the HUD).
- Touch layout numbers checked on 8 phones / tablets: everything on screen, buttons >= 44 pt, no overlaps, touch buttons clear.
- Edit-mode pictures of the Weapons frame only (the Mac's screen locked before the Test Range preview: screen_capture times out). **No live
  playtest yet.**

## Rollback

`lead/rollback.lua` (templates) + `lead/rollback_code_edits.json` (reverse edits for the 5 UI modules; apply with multi_edit, make_rollback.py verified them against
`before/`). The Range / Input / LobbyController additions are inert on the old templates and can stay. Quicker partial rollback: Design = "Minimal" on UI.WeaponsScreen
(the temp frame, its binder is untouched); removing Range.Firing + Range.Board.Visible = true brings the old Test Range HUD back (Hud handles both).

## Live playtest (2026-11-08, 12:39-12:48 EST, Studio Play, test profile)

Passed on PC, by real presses / keys: LOADOUT opens the new frame; FAVORITE on (white + splat, still on after the 3 s hold = the server saved it); EDIT -> skins view
(stars, locked sources, PASSIVES | ALL GUNS | PREVIEW); PASSIVES pop-up; ALL GUNS back; PREVIEW -> Test Range (weapon info, real description, coins and gems, key row); F
toggles FAVORITE off; E goes back to Weapons on that gun's skins; BACK (Alt + real click) returns to Weapons as it was. Console clean of errors from this work.

Found and fixed after that run (Edit, then `Lobby` specs 1000 / 0 / 1, `UIKit/Contracts` 12 / 0, `Data/SetFavorite` 10 / 0):
- the Weapons screen's gems read 0 (LobbyController passed nil; now the profile's gems);
- a gun already favourited lost its splat after the open animation (PlayIntro; the binder resets it now);
- the Test Range's white text was hard to read against the bright hall: thin dark outlines on the name, kind, description and key labels (template_firing.lua).

Not checked live: a pad and a touch screen can't be emulated from here (their layouts were checked in Edit previews: captures/preview_*.jpg, and by the specs); the locked-gun coin
pill (the test profile owns every gun: Edit preview + specs only). Assets uploaded today may show blank for the first minutes while Roblox processes them.

## Not done / open

- Real-device check on a phone / console when you publish.
- My calls, flagged to the user: EDIT = skins (PASSIVES beside it in the skins view), FAVORITE saves a flag only (no sorting or filter), the key-hint row stays in the Test Range,
  DPS meter hidden.


## Legendary shine (2026-11-08)

Legendary cards carry a looping band like the lobby PLAY button (`UI.CardShine`, `WeaponsMotion.LegendaryShine`). Record: `reference/game_loadout/build/CHANGES.md`. This reverses D25's no idle loops for Legendary only.

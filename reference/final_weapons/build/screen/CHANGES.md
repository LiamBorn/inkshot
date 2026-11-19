# wf-screen: FinalWeapons binder, model and motion (2026-11-04)

Session "FinalWeapons: binder, model and motion" (wf-screen) of the FinalWeapons build (lead "Detailed Inventory plan with
weapons"; contract `../CONTRACT.md`; API `API.md`). Three NEW ModuleScripts under
`StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController`; nothing existing was edited.

| Module | Bytes | Checksum `(h*31+byte) % 2^32` | Local copy |
|---|---|---|---|
| `WeaponsFinalModel` | 21,786 | 1261511548 | `code/WeaponsFinalModel.lua` |
| `WeaponsMotion` | 36,523 | 3448001353 | `code/WeaponsMotion.lua` |
| `Screens.WeaponsScreenFinal` | 136,988 | 1083060348 | `code/WeaponsScreenFinal.lua` |

Pushed with `multi_edit` (Studio's HttpService can't reach localhost today, CONTRACT rule 11); each checked in Studio by
the checksum of its `.Source` and `loadstring` (compiles). `before/WeaponsScreenMin.lua` = the minimal binder read for
its API (4089551258, unchanged).

Push record of the binder:
1. A background agent pushed it in chunks behind an end marker (`--@@WF_PUSH_END@@`); the Claude app restarted at
   131,230 B (prefix = the local file's first 131,213 B, checked by the lead, 1067898135).
2. The lead finished it (one `multi_edit`: the marker -> the local file's last 5,327 bytes) and fixed a compile error
   in both copies: line 1055 began with `(` straight after an expression statement (Luau "Ambiguous syntax"); now
   `local stageImage = stageHost :: any` / `local before = stageImage.ImageTransparency` / `stageImage.ImageTransparency = 1`
   -> 136,563 B, 1334656662, compiles. The lead then ran `preview/preview.lua` on the draft: binds cleanly (Desktop, 4
   cards, stats, BUY -> two Buy calls, PASSIVES + HandleBack, SKINS 14 cards + ALL GUNS + back, 4 tabs, TEST ->
   Preview(InkAK), all five `_mode` values, HandleBack close -> one Back, Clean leaves nothing).
3. wf-screen's z-order fixes (three exact-string `multi_edit` edits, same in the local copy) -> 136,988 B, 1083060348:
   card parts z = Edge 1 (under the Plate, as TREE.md; it was over it), Plate 2, Face 3, Shade 4, Texture 5, Render 6,
   Sheen 7, Lock 8, Tag 9, NameTag 10; press splats (BACK, SKINS, PASSIVES, BUY) under every template sibling.

## What it does

- **WeaponsFinalModel** (pure): tabs; the tab's items owned first, then price, then rarity (Ability: Tidal Slam, Ink
  Tempest, then the two SOON); the frame's five card colours = ItemRarity (+ SOON dark); Lvl = 1 + floor(kills / 5), max 50
  (D6); the six stats per kind with the D21 fixes (ability COOLDOWN from `SpecialConfig.Specials.<Id>.Cooldown` 20 s / 16 s,
  KEY X; the RPG's sustained DPS 17.5 + COOLDOWN 8s, FIRE MODE ROCKET); skins in today's order with stars and the source
  line; passives; the side buttons' rule (D12); the toasts.
- **WeaponsMotion**: PLAN §5 as data (`T.Open/Tab/Hover/Press/Select/Side/Buy/Passives/Skins/Scroll/Test/Close/Focus/
  Toast`), the switches (`InkFx`, `Textures`, `CornerSplats`, `RaritySheen`, `TestSplat`, `ClickSplatSide`,
  `SelectSplat`), tween helpers, a Step-driven clock that copies the preview's `K.val` (deterministic, no TweenService),
  a subtree fader (no CanvasGroups) and the ink (the game's `Client.UI.InkSplat` curves at Size 0.6: splats that land /
  hold / dry, droplets).
- **WeaponsScreenFinal**: the binder (WeaponsScreenMin's API). See `API.md` for the API, Inspect and test hooks.

## Decisions made while building (tell the lead / user)

1. **HandleBack plays the close**: with nothing open it starts M12 and returns true; the binder calls `actions.Back()`
   when the fold ends, so Backspace / B / BACK all close the same way (PLAN M12). The contract said "else false".
2. **One-press BUY** without a LobbyController edit: the binder calls `actions.Buy(entry)` twice (ShopModel arms on the
   first, sends on the second).
3. **Scaling through Size, never a second UIScale** (UiFx keeps a `UiFxScale` on every button); a `WFCloseScale` UIScale on
   the Board only for M12's 0.985 (the layout scales the Board by Size, not UIScale).
4. **Soft grid ends (E8) are off**: the real template shows the board's pattern behind the grid (`Grid.Fade` hidden), so a
   solid overlay would cover it; the grid clips with a straight edge (as the preview's clip at rest).
5. The 3-D gun in the centre is `LoadoutStage` with `Calm` (no idle loops, E11); its swap is the stage's 0.15 s cross-fade
   plus the binder's scale pop (0.85 -> 1, Back Out); the -6° turn is left out (a ViewportFrame doesn't rotate).
6. Card part boxes come from the template itself (Card2 rest, Card1 Selected at slot + (-11, 0), Card3's Lock).
7. The PASSIVES pop-up and the toast are stand-ins built from template pictures (PanelRight, the Kills panel, the tab
   shape), as D11 says until the user designs them.

## Checks done

- Edit preview of the draft template (`preview/preview.lua`, run by the lead on the 136,563 B build): binds cleanly in
  every `_mode`, the button / pick / HandleBack flows behave (see the push record above).
- wf-specs' filtered runs on the final build (Studio log): `Lobby/WeaponsScreenFinal` 45 / 0 / 0,
  `Lobby/WeaponsFinalModel` 37 / 0 / 0, `Lobby/WeaponsFinalLayout` 18 / 0 / 0.
- The lead accepted 136,988 B / 1083060348 as the build's final binder (2026-11-04, ~00:00 UTC).

## Still to check (live, by the lead's playtest)

- No Edit capture of the z-order fix was taken: the Mac ran out of memory and the lead paused Studio calls. Check the
  selected card's white edge (it should show round the plate, not cover it) in the playtest.
- The open wipe -> M1, the buy round trip (unlock + toast + coin count-down), WearSkin round trip, TEST -> Test Range and
  back, the gamepad graph + ring + glyphs, touch drag on the grid, the PASSIVES pop-up toggles against the server.
- A preview leftover may sit in Edit (`StarterGui.WFPreview_WeaponsScreen` + `_G.WFP`, non-Archivable): the lead removes
  it when Studio is back.

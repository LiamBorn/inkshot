# Weapons (lobby, minimal temp) — lm-weapons notes, 2026-10-29

Plan only: nothing in Studio or Figma was touched. Style, tokens and motion ids (K1–K10) are the shared kit's
(`../../CONTRACT.md`, `../../kit/`). Decision ids here are `W1…`; global ones are the lead's `D…`.

The user's rule for this screen (2026-10-29): **no Equip button anywhere** ("There is not going to be any Equip
button"); players pick their loadout when they join a match, in the LoadoutSelect (`UI.EquipScreen`, out of scope). So
this screen lets you browse guns per slot, compare stats, buy locked guns with coins (gems = soon), open PREVIEW (the try-out
room) and pick the skin each gun wears.

Files: `record.html` + `weapons.js` (the preview, on the kit), `art/` (game renders, skins, abilities, the live try-out
room capture, the HUD coin patch), `videos/`, `stills/`.

## 1. Today

**Live screen** (the InkShot Loadout, LIVE since 2026-10-15). Record: `reference/loadout_inkshot/build/CHANGES.md`.
Audit: `reference/weapons_inkshot/code_map/PARITY.md`. Map: `…/code_map/MAP.md`. LC = `StarterPlayerScripts/Client/
Controllers/LobbyController`.

| Part | What it is |
|---|---|
| Template | `StarterGui.UI.WeaponsScreen`, gui attribute `Version = "LoadoutV2"` (Figma build copy 938:147); the 10-13 temp frame is parked as `Drafts.WeaponsScreen_Temp` (rollback `loadout_inkshot/build/lead/rollback.lua`) |
| Dispatcher | `LC/Screens/WeaponsScreen.lua`: V2 when `Version == "LoadoutV2"`, else V1 (`WeaponsScreenV1`, the temp binder) |
| Binder | `LC/Screens/WeaponsScreenV2.lua` (55,654 bytes): `Refresh`, `SetCurrency`, `PlayIntro`, `Step`, `CycleTab`, `HandleBack`, `GetDefault`, `GetSelection`, `Notice`, `SetInkColor`, `SetCategory`, `Select`, `Inspect`, `Destroy`, `.Preview`, hooks `_press` / `_pick` |
| Helpers | `LC/LoadoutModel.lua` (tiers, list + search, skins list, card rows ▲/▼, buttons, toasts), `LC/LoadoutStage.lua` (3D gun, padlock, unlock burst), `LC/WeaponsModel.lua`, `LC/WeaponPreview.lua`, `LC/ShopModel.lua` (two-press buy), `LC/Showroom.lua` + `LC/Screens/GunPreviewScreen.lua` (the PREVIEW try-out room) |
| Opened by | the lobby hotbar **Loadout** button (`HudNew.lua:832` `actions.Open("Loadouts")` → LobbyFlow `ScreenNames.Loadouts = "WeaponsScreen"`), Menu layer, SPAWN splat OpenWipe + Pop, intro on OnReveal |
| Actions | `Equip`, `Buy`, `SelectLoadout` (never called), `SetPassives`, `MarkSeen` (never called), `Bundle`, `Soon`, `Preview`, `Back` (LC.lua 2577-2627) |
| Server | `RequestPurchaseItem {ItemId, SkinId?}` → Notify `PurchaseResult`; `RequestSaveLoadout` (Equip); `RequestSetPassives`; nothing new since 10-15 |

**What it shows** (two pages on one screen):
- **Home**: 3 slot cards (455×150, the equipped item + slot skin), 3 ability tiles (Ability 1 = the Special, 2–3 SOON),
  a stats card far left (picture + 6 rows), the big 3D gun (1000×500), a kills pill, coin / gem counters with "+"
  (coming soon), a red BACK and the version line.
- **Select** (click a slot card): a row of 115 px tiles at the bottom and a 1,108 px search bar. The buttons are EQUIP /
  EQUIPPED · PREVIEW · SKINS, or for a locked gun the gold price → SURE? (3 s) → BUYING… + PREVIEW. SKINS swaps the
  tile row for the gun's skins.

**Data** (ItemCatalog, WeaponConfig; prices in coins):

| Slot | Items (price, rarity, class) |
|---|---|
| Primary | Ink AK (starter, Common, Assault rifle) · Ink Burst Rifle (1,500, Uncommon) · Ink Shotgun (2,000, Rare) · Ink Sniper (3,000, Epic) |
| Secondary | Ink Pistol (starter, Common) |
| Utility | Ink Grenade (starter, Common) · Ink RPG (3,500, Legendary, Launcher) |
| Ability (the Special) | Tidal Slam (Rare), Ink Tempest (Epic): owned by level, never priced · slots 2–3 = SOON placeholders (Rain Cloud, Splash art) |

**Stats** (today's 6 rows):
- Guns (DPS / damage / headshot / RPM / studs / mode): AK 340 / 34 / 60 / 600 / 64 / AUTO · Burst 273 / 40 / 70 / 409
  / 77 / BURST · Shotgun 213 / 16×8 / 24×8 / 100 / 36 / PUMP · Sniper 133 / 120 / 210 / 67 / 138 / CHARGE · Pistol 213
  / 32 / 56 / 400 / 59 / SEMI · RPG 107 / 150 / 150 / 43 / 98 / SINGLE.
- Grenade: 140→40 damage, 12 studs, 50 ink, throw 72, fuse 0.95 s.
- Tidal Slam 360→110, 20.8 studs, instant. Ink Tempest 68/s, 13.6 studs, 6.5 s. Both lock 10 s after a use (5 s after
  a spawn); today's card wrongly reads 5 s.

**Skins:** AK 13 + Default, Pistol 10, Shotgun 8, Sniper 8, Burst 7, RPG 4, Grenade 0. All come from 4 crates or the Koi
bundle; **there are no coin skins**.

**Passives:** 3 per gun, unlocked at 10 / 50 / 150 kills, 2 on at a time (`PassiveConfig`). Kills per gun are kept in
`profile.WeaponKills`. Gems don't exist (always 0).

**UX problems I see:**

| # | Problem | Where |
|---|---|---|
| P1 | **It has an EQUIP button** (and EQUIPPED); the user's 10-29 rule removes it, and without it Home has no job left (it only previews what is equipped) | V2 Select buttons; PARITY §3.7 #57–65 |
| P2 | Two pages to compare two guns: open a slot, then the stats sit far left, the tiles at the bottom and the gun in the middle, so the eye crosses the whole screen for every pick | Home → Select hand-off |
| P3 | Status is a tiny overlay on a 115 px picture (padlock + price over the art, a small green check for "equipped"); names shrink to fit | tiles |
| P4 | ▲ / ▼ compare against "the equipped item" but never say which one, and show no amount | card rows |
| P5 | You only find out you can't afford it by pressing (shake + red toast); SURE? appears with no hint that a second press buys | price button |
| P6 | SKINS replaces the weapon list, so you lose track of which gun you're on; wearing a skin = EQUIP (puts the gun in the slot) | skins mode |
| P7 | A skin is stored per **slot** (`Loadout.Skins[slot]`): pick another gun at match join, then pick this one back, and its skin is gone (LR:168-172) | LoadoutRules |
| P8 | Passives are three 30 px "I / II / III" badges on the card picture; what they do only shows in a toast after a press | card picture |
| P9 | A 1,108 px search bar for at most 4 items per slot (9 in all) | Select |
| P10 | No key or button hints anywhere: LB / RB, X and "/" are invisible to players | whole screen |
| P11 | The phone layout (10-15 D14) was never built: the 16:9 board just scales down, so tiles are ≈ 40 pt and stat text ≈ 6 pt | CHANGES "Not done" |
| P12 | Heavy, repeated motion: SPAWN wipe + a 0.85 s dropdown on every open, idle gun bob / sway / roll, padlock bounce, shard burst | V2 Motion, LoadoutStage |
| P13 | The lobby button's red "!" (an affordable gun, an unseen skin or passive) has nothing inside that says what is new | CTL:531-539; PARITY #121 |
| P14 | The version line repeats the lobby HUD's ("v… (BETA) • country • ping") | V2 Version |
| P15 | The big 3D gun's frame eats clicks, so nothing pressable may sit under it | WeaponPreview |

## 2. What changes

Goals:
1. **One page, no Equip.** Slot tabs on top, the slot's weapons as a list on the left, the shown weapon's details on
   the right. Every row says plainly **In loadout**, **Owned** or **🔒 price** (P1–P3).
2. **"In loadout" is information, not an action.** It shows as a chip on the row, a status chip and state line in the
   details, and a note under the list: "You pick your loadout when you join a match." (W2).
3. **Compare honestly.** Stats are bars + numbers set against the gun in your loadout for that slot. A caption names
   that gun, a lime tick marks its value and the amount shows ("▲ 13", "▼ 67") (P4, W4).
4. **Buy with no surprises.** The price is on the button. If you're short it says "You need 1,900 more coins" *before*
   you press. The first press turns the button into "Confirm · 1,500" for 3 s (P5, W6–W7). Gems sit beside it as "Soon".
5. **Skins and passives without losing the list.** The details have a 3-way switch: Stats · Skins · Passives. A press
   on a skin you own wears it (W3, W5). Passives are rows that say what they do, how close they are to unlocking, and
   have an on / off switch (W12).
6. **Quiet.** Only kit motion, only on input, no idle loops; the 3D gun stays still unless dragged (P12, W9).
7. **Every input, every device.** Visible key hints, a gamepad focus graph and a phone layout (P10, P11).

| Kept (from today) | Dropped (why) |
|---|---|
| Weapons per slot, owned-first order, rarity, class, kills | **EQUIP / EQUIPPED**: the user's 10-29 rule |
| Today's 6 stat rows (now bars + numbers) and passive-adjusted numbers | The **Home page** (slot cards + ability tiles): with no Equip it only repeats the tabs (W1) |
| Coin buying, two presses, server pricing, every refusal text | The kills **pill** → "38 kills" in the meta line (W13) |
| PREVIEW → today's try-out room (unchanged), which returns you as you left it | The version line here: the lobby HUD already shows it (W14, reverses 10-15 D17 for this frame only) |
| Search across every slot, "/" to focus (the user's 10-15 ask), a slot label on hits | The dropdown intro, page hand-off, gun bob / sway / roll, padlock bounce, shard burst and the 6-toast stack (kit rules) |
| Skins (Default, owned rarest first, locked rarest first; crate / bundle source) | SKINS mode that swaps out the list → the Skins view (W5) |
| Passives (3 per gun, 2 on, 10 / 50 / 150 kills, today's toasts) | Coin / gem "+" here: the top-ups stay on the lobby HUD (contract) |
| Abilities: Tidal Slam, Ink Tempest, 2 SOON slots (10-15 D8) | PREVIEW on abilities: the room can't play them yet (W11) |
| The 3D gun (LoadoutStage) for skin looks, drag to spin | — |

## 3. Layout

**Desktop 1920 × 1080** (canvas px; the kit shell gives Back, title, tabs, currency, the divider at y 112 and the hint
bar):

| Part | Box (x, y, w, h) | Notes |
|---|---|---|
| ‹ Back · "Weapons" · tabs · coin / gem chips | kit shell top bar (0–112) | tabs Primary · Secondary · Utility · Abilities right after the title; a 8 px accent dot on a tab = something new inside |
| **List panel** | 64, 136, 560, 832 | `--s1`, radius 16 |
| · Search | 88, 160, 512, 48 | `--s2`; "Search all weapons"; a "/" key chip |
| · Count | 88, 224, 512, 18 | Label: "4 WEAPONS · 2 OWNED" / "1 FOUND" |
| · Rows | 80, 256 + 112 n, 528, 104 | kit card; picture 144×72 at +16,+16; name H3 at +176,+20 (+ accent NEW dot); meta Small at +176,+56 "● Common · Assault rifle" (search hits lead with the slot: "UTILITY · …"); status right-aligned at −16: **IN LOADOUT** chip (accent dot) · "Owned" `--t3` · 🔒 + coin + price (`--coin`) · "Soon" |
| · Note | 88, 912, 512, 40 | ⓘ "You pick your loadout when you join a match." Small `--t2` |
| · Empty search | 88, 296, 512, 120 | 'Nothing matches "zzz"' + ghost "Clear search" |
| **Details panel** | 648, 136, 1208, 832 | `--s1`, radius 16, padding 40 |
| · Name / meta | 688, 166 (H2) / 688, 208 (Small) | meta: "● Epic · Sniper · 0 kills" (kills only when owned; abilities "Owned from level 1") |
| · Status chip | right-aligned to 1816, y 170 | IN YOUR LOADOUT (accent dot) · OWNED · 🔒 LOCKED · SOON |
| · Gun stage | 688, 244, 1128, 324 | the 3D gun (game) / render 270 tall (videos); locked = dimmed + a static 72 px lock badge; "↻ Drag to spin" `--t3` bottom-right; nothing pressable under it |
| · View switch | 688, 580, 504, 48 | kit tabs, 3 × 168: Stats · Skins 14 · Passives 1/2 (hidden for abilities) |
| · View area | 688, 648, 1128, 216 | **Stats**: caption "● Compared with your Ink AK (in your loadout)", then 2 columns × 3 rows (544 wide, 60 apart): Label, number (22 Bold, right), delta (15 Bold `--t2`, 70 px slot), a 6 px bar (`--s3` track, `--t1` fill, a 3×16 accent tick at the loadout gun's value). **Skins**: 7 × 2 cards 152×100 (gaps 10 / 16), rarity top edge, 🔒 on locked (picture 35 %), worn = s3 + ring + ✓; more than 14 scroll. **Passives**: 3 rows 1128×64, 76 apart: tier circle, name H3, "what it does · real numbers", right: switch or "🔒 Unlocks at 50 kills · 38 / 50" + a 96 px bar |
| · Action row | 688, 880, 1128, 56 | left: the state line (Body `--t2`, `--danger` when short); right-aligned buttons: owned → [Preview]; locked → [Preview] [💎 Soon] [Buy 🪙 1,500] (primary, rightmost; secondary look when short) |
| Key hints | kit hint bar, bottom-right | Q E Slot · ↑ ↓ Browse · Enter Select · / Search · Backspace Back (pad: LB RB · A · Y View · X Preview · B) |
| Toast | bottom-centre, bottom 40 | kit K7 with `{ bottom: 40 }` (at the kit's 112 it covers the action row) |

**Phone** (kit phone mode: a 1097 × 507 canvas at desktop px, shown ×1.75; content 57, 84, 983 × 411). Two columns
stay; everything on screen is ≥ 18 px (≈ 14 pt):

| Part | Box (content-relative) | Change from desktop |
|---|---|---|
| List | 0, 0, 316, 411 | rows 300×72, 80 apart: picture 80×40, name 18 Bold, status under the name (18 px, "● In loadout" / "Owned" / 🔒 🪙 1,500); **no search, count or note** (≤ 4 items per tab) |
| Details | 332, 0, 651, 411 | name H3; no meta line or status chip (the state line carries it) |
| · Stage | 20, 46, 611, 116 | picture 100 tall, no drag hint |
| · View switch | 20, 166 (3 × 132) | same views |
| · View area | 20, 216, 611, 128 | stats: 2 × 3 rows 40 apart, labels 18 px sentence case, ticks kept, **no deltas or caption**; skins 5 × 2 cards 113×58, no names; passives rows 58 tall, no description, "38 / 50 kills" |
| · Action row | 20, 352, 611, 52 | short state line ("In your loadout", "Need 400 more"); buttons 48 / 56 tall (≈ 37 / 43 pt) |
| Hints | none (touch) | |

## 4. Walkthrough (`videos/weapons_tour.mp4`, 52 s)

1. **0–1.1 s** The lobby (live HUD; the coin counter is patched to the example balance, 2,600). The cursor clicks the hotbar
   **Loadout** (638, 985).
2. **1.1** K1 open: scrim + blur, the top bar and both panels rise and fade in, 30 ms apart. Opens on **Primary** with your
   loadout's Ink AK selected (accent ring) in the Stats view ("This is the one in your loadout").
3. **3.4–11** The parts: rows with their statuses (IN LOADOUT · Owned · 🔒 1,500 / 3,000), a hover (K4), the note
   "You pick your loadout when you join a match", caption "example balance: 2,600 coins".
4. **11.6** Pick **Ink Shotgun** (owned): K6 ring; the numbers count (K8) against "your Ink AK", the lime ticks show the
   AK; state line "Owned · pick it when you join a match". The NEW dot (a passive just unlocked) clears.
5. **14.8** Pick **Ink Burst Rifle** (locked): dimmed + lock badge, range ▲ 13, DPS ▼ 67; [Preview] [💎 Soon]
   [Buy 🪙 1,500].
6. **17.6–21** E → Secondary (Pistol in its Stencil skin), E → Utility (Grenade in loadout, RPG locked); click Primary.
7. **22.4** Skins view on the AK (14): press **Rice Paper** (owned) → worn (ring + ✓), the gun changes, toast "Rice Paper
   on the Ink AK"; press **Koi Pond** (locked) → shown dimmed, "Koi Pond · drops from the Koi Crate" + toast.
8. **29** Passives view: Quick Mag on; Steady Grip "Unlocks at 50 kills · 38 / 50"; Deep Mag "… 38 / 150".
9. **33.4–37** Burst Rifle: Buy → "Confirm · 1,500" (3 s) → Confirm → "Buying…" → toast "Ink Burst Rifle unlocked · pick
   it at match join". The coin chip counts 2,600 → 1,100 (K8) and the row turns Owned ("4 WEAPONS · 3 OWNED").
10. **40–43** Ink Sniper (3,000): the state line already says "You need 1,900 more coins" and Buy is in the secondary
    look. A press → K9 shake + toast "Not enough coins · you need 1,900 more". 💎 Soon → "Gems - coming soon".
11. **45–48** Ink Shotgun → **Preview**: today's try-out room (the live 10-15 capture), its BACK → back as you left it.
12. **49.6–52** ‹ Back → K2 close → the lobby (the HUD counter now reads 1,100).

## 5. States

| State | Row | Details / action row |
|---|---|---|
| Owned, in your loadout | IN LOADOUT chip | chip IN YOUR LOADOUT · "In your loadout · change it when you join a match" · [Preview] |
| Owned, not in loadout | "Owned" | chip OWNED · "Owned · pick it when you join a match" · [Preview] |
| Locked, affordable | 🔒 🪙 1,500 | chip LOCKED, gun dimmed + lock badge · "Buy it once, keep it for good" · [Preview] [💎 Soon] [Buy 🪙 1,500] |
| Locked, can't afford | same | state line "You need 1,900 more coins" (`--danger`); Buy in the secondary look; press → K9 + error toast |
| Buy armed | — | "Confirm · 🪙 1,500" for 3 s (then back to the price), line "Press again to buy" |
| Buying | — | "Buying…" + kit spinner, off, up to 8 s (today's ShopModel timeout) |
| Bought | → Owned, count updates | toast "Ink Burst Rifle unlocked · pick it at match join"; coin chip counts down; lock fades; Skins / Passives open up |
| Refused by the server | unchanged | error toast with today's reason ("Not enough coins", "You already own it", "Not for sale", "Please wait a moment", "The price changed - try again", "Purchase failed") |
| No answer (8 s) | unchanged | error toast "Purchase failed - no answer" |
| Profile still loading | rows drawn as `--s2` placeholder bars | state line "Loading your profile…"; anything that sends stops with "Your profile is still loading" (today's) |
| Ability (owned by level) | "Owned" / IN LOADOUT | no view switch; spec rows (Effect, Damage, Area, Lasts, Lock after use 10 s, Key); caption "In your loadout: Tidal Slam"; no buttons (W11) |
| Ability slot Soon | "Soon", art at 25 % | chip SOON, art dimmed, "This slot opens when new abilities arrive…"; no buttons |
| Different kinds (RPG vs your Grenade) | — | caption "Your Ink Grenade is a different kind · nothing to compare"; bars, no ticks or deltas |
| Grenade skins | — | "No skins for the Ink Grenade yet." |
| Skin: Default / owned / worn | card normal / worn = ring + ✓ | press an owned one → worn + toast "Rice Paper on the Ink AK"; line "Wearing Rice Paper · press a skin you own to wear it" |
| Skin: locked | dimmed + 🔒 | press → shown on the gun (dimmed); line + toast "Drops from the Koi Crate" / "Comes with the Koi bundle" (bundle → today's bundle card via `actions.Bundle`) |
| Skins of a gun you don't own | — | you can look; a press says "Buy the Ink Burst Rifle first to wear its skins" |
| Passive locked / off / on / a third | row | "🔒 Unlocks at 50 kills · 38 / 50" + bar · switch off · switch on + toast "Quick Mag on · Reload 1.6 s → 1.36 s" · K9 + "Two passives at a time: turn one off first" |
| Search hit from another slot | "UTILITY · ● Legendary · Launcher" | picking it switches the tab |
| Search: nothing | empty state | 'Nothing matches "zzz"' + Clear search |
| NEW (the lobby "!") | accent dot after the name + on the tab | clears when shown (`actions.MarkSeen`, already wired, never used today) |
| PREVIEW can't open | — | error toast "The preview room isn't ready yet" (today's) |
| A match takes you away while open | — | today's LobbyFlow rule: menus close under the round results |

## 6. Input

| Input | Mouse | Touch | Keyboard | Gamepad |
|---|---|---|---|---|
| Slot tabs | click | tap | Q / E | LB / RB |
| Rows | hover K4, click selects | tap | ↑ / ↓ | D-pad ↑ / ↓ |
| Details view | click Stats / Skins / Passives | tap | → into the details, ← / → on the switch, Enter | Y cycles; or D-pad → then A |
| Skin card / passive switch | click (wears / toggles) | tap | arrows move (only looks), Enter wears / toggles | D-pad moves, A wears / toggles |
| Buy (two presses) · Preview · 💎 Soon | click | tap | Enter on the focused button | A on the focused button; X = Preview from anywhere |
| Search | click | — (no field on phones) | "/" | D-pad ↑ from the first row, A (on-screen keyboard) |
| Spin the gun | drag | one-finger drag | — | right stick |
| Back | ‹ Back closes | ‹ Back | Backspace (in steps) | B (in steps) |

- **Default selection:** your loadout gun's row on Primary (after PREVIEW: what was focused).
- **D-pad graph:** search ↕ rows (no wrap) · row → the view switch (current view) · ↓ the view's items (skin cards 7
  across, passive switches; Stats has none, so ↓ goes to the action row) · ↓ the action buttons (← / →) · ← from
  anywhere in the details → the selected row. Tabs only by LB / RB.
- **Focus look:** in the list the selected row's own ring *is* the focus. In the details a floating K6 ring moves
  between targets (120 ms), and the shown row drops to the `--s2` fill so only one ring is lime.
- **Back order** (Backspace / B): search focused → release; a query → clear; focus in the details → the row; else
  close to the lobby. Esc stays Roblox's menu.
- **Hints** swap to pad glyphs while a pad is used (`hint.set(PAD, true)`); hidden on touch.

## 7. Motion (kit vocabulary only; nothing moves unless the player did something)

| Id | Trigger | What moves | ms | Easing |
|---|---|---|---|---|
| W-M1 | open (hotbar Loadout) | K1: scrim + blur in; top bar, list panel, details panel rise 16 px + fade, 30 ms apart | 180 / 220 | out-cubic |
| W-M2 | ‹ Back / B from the list | K2: content fades + 8 px; scrim out | 140 | in-cubic |
| W-M3 | slot tab | K3: accent bar slides; rows fade in from 12 px on the tab's side; details cross-fade | 200 / 150 | out-cubic |
| W-M4 | hover a row / card / button | K4: fill to `--s2` (buttons lift 2 px) | 120 | out-quad |
| W-M5 | press | K5: 1 → 0.97 → 1 | 80 + 120 | out-quad |
| W-M6 | select a row | K6: ring + `--s3`; the details view fades in from 8 px (K3 cross-fade) | 120 / 150 | out-quad / out-cubic |
| W-M7 | gun picture change | old fades out, new fades in with a 6 px rise (K3 cross-fade); dim + lock badge fade | 150 / 120 | out-cubic |
| W-M8 | stats change | K8: numbers count, bars and ticks slide to the new values; deltas fade in after 120 ms | 400 / 150 | out-cubic |
| W-M9 | view switch | K3: bar slides; old view fades out 12 px, new fades in 12 px from the other side | 200 / 100 + 150 | out-cubic |
| W-M10 | wear a skin | K5 press; K6 ring + ✓ move to it; K7 toast | 120 | out-quad |
| W-M11 | passive switch | K5 press; knob + track fill (K6 timing); a refused third: K9 on the row | 120 / 240 | out-quad / linear |
| W-M12 | buy | K5; label → "Confirm" (no motion); "Buying…" kit spinner (the one loop); bought: K8 coin chip, lock fades, K7 | 400 | out-cubic |
| W-M13 | can't afford / refused | K9: Buy shakes ±6 px × 3, the danger line flashes; K7 error toast | 240 | linear |
| W-M14 | toast | K7: bottom-centre (bottom 40), y +24 → 0 + fade, holds 2.4–2.8 s | 200 / 200 | out-cubic |
| W-M15 | pad / key focus | the floating K6 ring moves + resizes to the next target | 120 | out-quad |
| W-M16 | NEW seen | the accent dot fades | 120 | out-quad |
| — | PREVIEW | the try-out room's own transition (Showroom TV-on, 0.58 s), unchanged | — | — |
| — | idle | **nothing**: the 3D gun rests (no bob / sway / roll); a drag spins it with today's inertia and it eases back | — | — |

Sounds (existing cues): UiOpen / UiClose (open, close), UiHover (buttons, tabs; not every row), UiClick (row, tab,
view, skin, first Buy press), UiConfirm (bought, skin worn, passive on), UiBack (Back steps, passive off), UiError
(short of coins, a refusal, a third passive).

## 8. Build outline (when the user says go)

1. **Template.** `StarterGui.UI.WeaponsScreen` gets a native runtime template built from the shared kit's Luau module
   (the lead's tokens + Button / Card / Tabs / Chip / Toast builders), gui attribute `Version = "Minimal"`. There is no
   Figma import, because the style is temporary. Parts: `Shell` (kit), `List` {`Search` (TextBox), `Count`, `Rows`
   (one `Row` template: `Pic`, `Name`, `New`, `Meta`, `Status`), `Note`, `Empty`}, `Details` {`Name`, `Meta`, `Chip`,
   `Stage` (the LoadoutStage ViewportFrame), `Lock`, `ViewTabs`, `Stats` (6 `Stat` rows: `Label`, `Value`, `Delta`,
   `Bar`/`Fill`/`Tick`), `Skins` (ScrollingFrame + `SkinCard` template), `Passives` (3 `Passive` rows + `Switch`),
   `Action` {`State`, `PreviewBtn`, `GemBtn`, `BuyBtn`}}, `Toast`, `Focus`. Every GuiObject is in Scale with AnchorPoint
   0.5, 0.5; a `Phone` layout table moves / resizes the same parts under 500 pt tall (§3).
2. **Park + rollback.** Today's template → `Drafts.WeaponsScreen_V2` (the 10-15 InkShot Loadout). `rollback.lua`
   swaps them back and the dispatcher binds V2 by Version, with no code edit (the 10-15 pattern). The 10-13 temp
   frame stays parked as it is.
3. **Dispatcher.** `LC/Screens/WeaponsScreen.lua`: `Version == "Minimal"` → `WeaponsScreenMin`, `"LoadoutV2"` → V2,
   else V1.
4. **Binder** `LC/Screens/WeaponsScreenMin.lua` with V2's whole API (`Refresh`, `SetCurrency`, `PlayIntro` = K1,
   `Step`, `CycleTab`, `HandleBack → boolean`, `GetDefault`, `GetSelection`, `Notice` → K7, `SetInkColor` no-op,
   `SetCategory`, `Select`, `Inspect`, `Destroy`, `.Preview`, `_press`, `_pick`). `Notice` / `GetDefault` /
   `GetSelection` never throw, and Step-driven motion never animates template transparency (UiScreens restores it), as
   in V2.
   - Reuses `LoadoutModel`: tiers, list order, search (`matchTier` / `rank`), skins order and sources, stat rows. It
     adds numeric deltas and the compare caption, state lines per state with no EQUIP state, and statuses.
   - Reuses `LoadoutStage` with a new `Calm = true` option: no idle bob / sway / roll, no padlock drop, no shard burst;
     the lock becomes the static badge.
   - Unchanged: `WeaponPreview` (drag spin), `ShopModel` (two-press buy), `Showroom.tryOutBundle` (PREVIEW).
5. **Actions** (LobbyController `actions`, inside the existing table: LC is at Luau's 200-local limit).
   - Kept: `Buy`, `SetPassives`, `MarkSeen` (now used for the NEW dots), `Bundle`, `Soon`, `Preview`, `Back`.
   - `Equip` stays in the table for V2 / V1 (rollback), but **the Minimal binder never calls it**.
   - New `WearSkin(itemId, skinId)` (W3).
6. **Server work: only for W3 ★A** (say so to the user; nothing else needs the server).
   - Profile field `SkinByGun = { [itemId] = skinId }`, schema v12 → v13. The migration copies today's
     `Loadout.Skins[slot]` for the gun in each slot of each loadout.
   - Remote `RequestWearSkin {ItemId, SkinId}`: checks you own the skin, max 1 a second (like saves), answers
     `WearSkinResult`.
   - `LoadoutRules.withItem` takes `SkinByGun[item]` when a gun lands in a slot, so the join-time LoadoutSelect and
     respawns wear it. `LobbyData` sends `SkinByGun`.
   - W3 B needs none of this: it uses the existing `RequestSaveLoadout` for the gun already in the slot.
7. **Specs** (`ServerStorage.Tests.Lobby`):
   - New `WeaponsScreenMin.spec`:
     - template contract (parts, anchors 0.5, Version);
     - **no Equip anywhere**: no GuiButton named or labelled Equip / Equipped, and `actions.Equip` is never called
       across every item × state × view;
     - the status per row; the compare caption, ticks and deltas (AK vs Burst: range +13, DPS −67);
     - Buy two presses, can't-afford text before a press, refusal / no-answer texts;
     - skins wear (A: `WearSkin` called; B: Equip path only for the loadout gun); passives (2 at a time);
     - search across tabs + empty; the Back order; pad default selection + graph;
     - phone boxes inside the safe area at 11 sizes; Step deterministic; **nothing moves 1 s after the last input**.
   - Changed: `WeaponsScreen.spec` (the dispatcher picks Min; V2 / V1 still bind when parked), `LoadoutModel.spec`
     (deltas, state lines, statuses), `LoadoutStage.spec` (`Calm`). A: a `SkinByGun` migration +
     `RequestWearSkin` spec.
8. **Swap + playtest.** `swap.lua` / `rollback.lua` (checksum-guarded loaders, as on 10-15). Lobby playtest: open, every
   tab, pick, compare, buy with the Studio profile (admin `give <p> coins n`), short of coins, refusal, Preview →
   back, skins wear → join a match → the skin is on, passives, search, pad (Studio emulator), phone emulator. Then the
   full suite, and CHANGES.md in `reference/lobby_minimal/build/weapons/`.

Rollback line: **`rollback.lua` → the 10-15 InkShot Loadout is back as it was; `SkinByGun` stays in the profile and is
harmless (V2 ignores it).**

## 9. Decisions (★ = recommended; the videos show the ★ picks)

| # | Question | Options |
|---|---|---|
| W1 | Page structure | **★A** one page: slot tabs + list + details (replaces Home + Select; the 10-15 Figma Loadout stays parked as the rollback) · B keep a Home page of slot cards, then a list |
| W2 | No Equip (the user's call, 10-29) | Not a question: no Equip anywhere. **★A** shows "in your loadout" as a row chip + a status chip + the state line + the note "You pick your loadout when you join a match" · B also a read-only loadout strip in the top bar |
| W3 | Wearing skins without Equip | **★A** a press on a skin you own wears it, saved **per gun** (`SkinByGun`, schema v13, `RequestWearSkin`; the join-time pick applies it). It is the same need as the Figma Weapons plan's D43, so it gets built once, outlives this temp screen and fixes P7. It is the only server work here · B no server work: wearing works only on the gun that's in your loadout now (the existing save keeps the gun and sets `Skins[slot]`); other guns' skins say "Pick the Ink Sniper when you join a match to wear its skins" · C skins are view-only here |
| W4 | Stats | **★A** today's 6 rows as bars + numbers against your loadout's gun in that slot: a caption names it, a lime tick marks its value, the amount in `--t2` ("▲ 13 / ▼ 67") · B numbers only (today) · C green / red deltas (colours the kit doesn't have) |
| W5 | Skins + passives | **★A** a Stats · Skins · Passives switch inside the details, so the list stays · B today's SKINS mode, which replaces the list |
| W6 | Buy confirm | **★A** two presses: Buy → "Confirm · 🪙 1,500" (3 s) → Buying… (today's ShopModel rule, 10-15 D12) · B a confirm popover (K10) · C one press |
| W7 | Can't afford | **★A** said before the press ("You need 1,900 more coins" in `--danger`, Buy in the secondary look); a press → K9 + toast · B a disabled Buy |
| W8 | Gems | **★A** a "💎 Soon" button beside Buy (disabled look) → "Gems - coming soon" (the user's 10-15 stand-by and their 10-29 "Buy With Gems" button) · B hide it until gems exist |
| W9 | The big gun | **★A** today's 3D stage (real model in its skin, drag to spin) with `Calm`: no idle bob / sway / roll, no padlock drop or shards · B 2D renders (skins would need a generated picture each) |
| W10 | Search | **★A** keep it, compact, in the list header, across every slot, "/" focuses (the user's 10-15 ask); no field on phones · B drop it (only 9 items; reverses the 10-15 ask) |
| W11 | Abilities | **★A** Tidal Slam + Ink Tempest (owned by level, spec rows, "Lock after use 10 s" fixed) + 2 Soon rows; no Preview (the room can't play specials yet) · B Preview with the room's "can't be tried yet" note |
| W12 | Passives | **★A** a Passives view: 3 rows with what each does, the real numbers, unlock progress and an on / off switch, 2 at a time (today's rules and toasts) · B leave them off this screen (then nothing can change them) |
| W13 | Kills | **★A** in the meta line ("38 kills") and in the passive progress · B today's kills pill |
| W14 | Version line | **★A** dropped from this frame: the lobby HUD shows the same line under the hotbar (reverses 10-15 D17 for this frame only) · B a `--t3` line in the footer |
| W15 | NEW dots | **★A** an accent dot on the tab and the row (and skin / passive) for whatever lit the lobby "!", cleared on sight through the already-wired MarkSeen · B none (today) |
| W16 | Open state | **★A** Primary, your loadout's gun, Stats; back from PREVIEW keeps everything; a fresh open resets (today's rule) · B reopen where you left off |
| W17 | List order | **★A** today's (owned first, then shop order); no re-sort after a buy until the next open, so rows don't jump · B by price |
| W18 | Title | **★A** "Weapons" (what's here; the hotbar label "Loadout" is the lead's D1, which could rename it "Weapons") · B "Loadout" to match the hotbar |
| W19 | The try-out room's HUD | **★A** unchanged (GunPreviewScreen is the PREVIEW room, not this frame) · B restyle its banner + price button to the kit |
| W20 | Phone | **★A** the two columns kept on the phone canvas, simplified: no search, count or note, no deltas or caption, no passive descriptions, skins 5 across, all text ≥ 18 px · B list and details stacked (one at a time, with a back arrow) |
| W21 | Toast position | **★A** bottom 40 (kit `UI.toast(stage, { bottom: 40 })`), one at a time · B the kit default (bottom 112), which covers the action row |

Lead / peer items: W18 touches D1 (the hotbar label). D2 (the open wipe) applies here unchanged: the videos have no
wipe.

## 10. Videos and stills

| File | Length | Shows |
|---|---|---|
| `videos/weapons_tour.mp4` (+ `.jpg`) | 52 s | the main video, §4: lobby → Loadout → tabs, rows, compare, locked gun, keys, skins (wear + locked), passives, buy (two presses, success), can't afford, gems soon, PREVIEW room and back, Back → lobby. Example balance 2,600 coins (the lobby HUD counter is patched to match; the lead puts this screen last in the joined tour) |
| `videos/weapons_states.mp4` (+ `.jpg`) | 40 s | abilities (owned by level, Soon slots), Utility (RPG vs Grenade: no compare), grenade with no skins, search across slots + nothing found + clear, two passives at a time (refused third, swap), skins of a gun you don't own, a server refusal ("The price changed - try again") |
| `videos/weapons_gamepad.mp4` (+ `.jpg`) | 26 s | pad hints; focus on your loadout's gun; D-pad rows; → into the details; the buttons; A buys (two presses); B back to the list; Y Skins; D-pad over skin cards (moving only looks), A wears; RB slot; B closes |
| `stills/phone_stats.jpg` | — | phone: Ink Sniper locked, Stats, "Need 400 more", Buy in the secondary look |
| `stills/phone_skins.jpg` | — | phone: Ink AK Skins view, 5 × 2 cards |
| `stills/gamepad_focus.jpg` | — | pad: focus ring on a skin card (Rice Paper), Default worn, pad hints |
| `stills/desktop_compare.jpg`, `stills/desktop_skins.jpg`, `stills/desktop_cant_afford.jpg` | — | key desktop moments from the tour |

The lobby picture, the try-out room (live capture, 2026-10-15) and the gun / skin pictures are context. The game draws
the gun as the 3D model (W9). Kills, coins and what you own are an example profile; the items, prices, stats, skins and
passives are the game's.

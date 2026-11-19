| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | Where does this screen go? | ★ A new look in `UI.InventoryScreen`, `Look = "Tabs"`; the live Pages look (11-12) stays the rollback (`Look = "Pages"`) | replace Pages outright; park this frame |
| D2 | The pace | ★ every control ≤ 300 ms, the open ≈ 0.6 s after the wipe (the measured menu pace, as WEAPONS) | the ink's quarter pace for everything (slow) |
| D3 | Ink effects | ★ none on this screen (your 11-17 "Remove the ink splats" on WEAPONS; `InkFx = false`) | the menus' ink set: a click splat at a bar's left end in its own colour (your 11-04 rules) |
| D4 | What ALL shows | ★ everything you own in your 11-11 order (crates by value, boosts, skins newest first, titles best rarity first), then emotes and effects; no locked items | everything, locked included; ALL = crates only |
| D5 | Order in a category tab | ★ what you own in that live order, then locked (rarest first), then the empty slots; each tab opens on its equipped item | equipped first; hide locked items |
| D6 | Empty placeholder slots | ★ fill the last row, never fewer than two rows (your 11-16 placeholders); they don't react and the pad skips them | no empty slots; always three rows |
| D7 | The outline's colour | ★ your gold (= the Legendary plate) marks the selection on every card, like WEAPONS' gold slot | `OutlineByRarity = true`: the outline in the item's rarity (your five variants match the game's plates) |
| D8 | Locked items | ★ show what has an in-game source (crates and boosts: no, D28; titles: Fresh Ink, Tidal Wave; skins: their crate), selectable: your avatar previews it, no button (your 11-04 rule), the line says where it comes from | show every catalog item (21 titles would read "not available"); not selectable |
| D9 | Centre stage | ★ a `ViewportFrame` display puppet of your character: the emote on loop (local only), the title over its head, the effect once; crates, boosts and skins show their picture | your own lobby walker with camera framing (heavier, the menu camera holds still); nothing (your frame's empty middle) |
| D10 | The action button | ★ one button in your teal for every action: EQUIP · UNEQUIP · OPEN · USE; hidden when locked | a colour per action (green EQUIP, teal UNEQUIP, gold OPEN) |
| D11 | OPEN | ★ hands over to your crate opening (today's crate frame; the crate-opening plan once built); back on this card with the count down | open inside this screen |
| D12 | Counts (your 11-11 ask) | ★ the green count splat on crates, boosts, skins and titles ("x1" on one-of-a-kind things); none on emotes or effects (your frame draws none) and none on locked cards | plain "x7" text, no splat; counts on stacks only (reverses 11-11) |
| D13 | The description font | ★ Builder Sans Bold (Roblox has no Rubik) | FredokaOne |
| D14 | Weapon skins (your 11-11 D2) | ★ kept: skins sit in ALL, newest first, with INSPECT and EQUIP / UNEQUIP; WEAPONS keeps its own SKINS view | a SKINS tab here (a 6th tab); skins only on WEAPONS (reverses 11-11, switch `Skins = false`) |
| D15 | EMOTES and EFFECTS (no ownership exists) | ★ EMOTES now: your six (Wave · Cheer · Dance · Point · Laugh · Salute; DEFAULT DANCE = Dance) with the preview (🆕); then 🔧 emotes as items: wheel slots, new emotes from crates / Missions shown locked, EQUIP = onto your wheel. EFFECTS: 🔧 its own plan (your splat burst = what your victims burst into); until then the tab shows GOO BURST, today's burst, equipped, and nothing locked | hide EFFECTS until its system exists; build both systems first |
| D16 | NAME TAG | ★ = your titles (renamed 10-12); the tab keeps your 11-17 word "NAME TAG"; cards show your name in each look; UNEQUIP = no title | label the tab TITLES (your 10-12 rename) |
| D17 | Gamepad | ★ LB / RB tabs (the live `CycleTab`), the arrows through the cards, A select, X the action, Y CONTENTS / INSPECT, B close (CONTENTS first) | a bumper per row |
| D18 | Phone | ★ one screen: grid left at 80 %, your avatar centre, the item right with the wallet under it, amounts over the button; 44 pt hit frames on the tabs and X | two panes with a toggle |
| D19 | Scroll or pages (reverses your 11-11 pages) | ★ scroll, as your frame draws a scroll bar (`Pages = false`) | pages of 9 with the Pages look's pager (`Pages = true`) |
| D20 | Copy | ★ the game's own names: Dance for DEFAULT DANCE; RATDANCE / 6-7, CONFETTI / GRAVESTONE stay stand-ins until D15's systems exist | keep the other game's names |
| D21 | New things | ★ shine once (your 11-11 Pages pick), no NEW badge | a NEW badge |
| D22 | Hover | ★ your 11-11 pop: the outline pops over the hovered card (`SelectPop`) | hover only grows the card |
| D23 | Coins and gems | ★ keep the lobby's coin + gem pills bottom-left, "+" → the Shop's packs (as the Pages look) | hide them (the lobby shows them after close) |
| D24 | CONTENTS (your 11-12 audit call) | ★ a blue CONTENTS pill at the item line's right end on crates; the odds open over the stage | a second button beside OPEN; a small "i" on the card |
| D25 | Amounts (your 11-04 rule) | ★ chips beside OPEN / USE with only the usable amounts (x1 · x5 · max ≤ 10), x1 chosen; they fold when they stop being usable | OPEN opens one; a stepper |
| D26 | INSPECT / PREVIEW | ★ skins keep INSPECT (your try-out room) as a pill beside the button; a title's PREVIEW is the stage itself | keep a PREVIEW pill for titles too |
| D27 | Boosts (no tab in the frame) | ★ in CRATES, after the crates (both are things you spend) | ALL only; a 6th tab |
| D28 | An emptied stack (your 11-04 D12) | ★ its card leaves and the rest slide in; crates and boosts you have none of don't show locked | show it locked with where to get it |
| D29 | BACK | ★ retired: your X top-right does the same; Backspace and pad B still go back | keep a BACK button bottom-left |

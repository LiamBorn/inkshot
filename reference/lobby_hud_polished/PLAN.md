# LobbyHUDNewPolished in Roblox: look, motion and scaling plan

2026-11-02 · **BUILT + LIVE in WIP the same day** (both screens; record `build/lead/CHANGES.md`, rollback `build/lead/rollback.lua`; live playtest owed). The plan below is what was built. **Your ★ picks are the plan, with your three corrections on top** (see "Your corrections" below).

**2026-11-12 · Missions Panel added (§14) and BUILT + LIVE in WIP the same day** (record `build/missions/CHANGES.md`, rollback `build/missions/rollback_missions.lua`; not yet seen on screen: Studio drew no frames, so the on-screen check is owed). Your Figma panel `2062:140` (in the LobbyHUDNewPolished1 copy `2062:38`) on the lobby's left: DAILY and WEEKLY, the 3 most complete missions of each, animated, scaled for every screen, and VIEW ALL MISSIONS opens the full Missions page. Videos: `missions.mp4`, `missions_halfspeed.mp4`, `missions_top3.mp4`, `missions_devices.mp4` (§14.1). Decisions D28–D42 (★ shown). Later
on 11-12 your **[Arrow]** `2079:337` was added: ◀ tucks the panel away, ▶ brings it back (M26). **★ picks applied
(11-12, later): D28–D42 are chosen** (§14.0); your Figma panel now shows the real mission text and the % in the rings.

**2026-11-18 · The new lobby (§15): BUILT + LIVE in WIP the same night** (record `build/newlobby/CHANGES.md`, rollback
`build/newlobby/rollback_newlobby.lua`; its specs pass, the full suite's one failure is an unrelated death-screen timing flake
that passes alone; **seen on screen on 2026-11-19** (PC playtest: rows, hover, click → Missions page → BACK, PLAY → SELECT A MODE,
the Matching Bar in Luckiest Guy, back from a duel), captures in `build/newlobby/captures/`). Every lobby text is Luckiest Guy (§15.0). Only the lobby HUD was built: the TASKS
page and Settings waited, as you asked, and went live later on 2026-11-19 in their own builds (a quest row now opens TASKS at the top; TASKS D28, opening it on the clicked quest, is not built in the lobby). Your NewInkShot frame `2214:2094`: Quest Progress
(3 rows: 2 dailies + 1 weekly) replaces the Missions Panel, a green PLAY, new coin / gem counters and Luckiest Guy text.
Videos: `newlobby.mp4`, `newlobby_halfspeed.mp4`, `newlobby_quests.mp4`, `newlobby_devices.mp4`. Built from
`build/newlobby/`; every ★ (Q-D1–Q-D12) was built.

**Figma** (Splatoon UI › InkShot):
- the group **LobbyHUDNewPolished** `1256:83` (1920 × 1080);
- the **Leaderboard** group `1443:69`. It sits on the page over the frame, not inside it, so Figma's own export of the frame leaves it out. The plan treats it as part of the design (it is in your screenshot).
- the **TopBar** group `1522:1791` (added 11-02, also on the page over the frame): Playtime Rewards, Codes, Daily Rewards, News, Settings and X, with a name pill under the hovered button. Its motion copies your recording (`source/topbar_reference.mov`). See "The top bar".
- the **Matching Bar** group `1528:1946` (inside the frame, added later on 11-02). It replaces the notched "Full Screen Dialog" box `1443:102` as the matchmaking banner. See "The Matching Bar".

**Replaces:** today's lobby HUD, `StarterGui.UI.LobbyScreen` = LobbyHUDNew `1049:606`, live since 2026-10-19 (binder `LobbyScreen.HudNew`). Its matchmaking banner is `StarterGui.UI.MatchmakingScreen`, live since 10-21.

**Videos** (`videos/`, 1920 × 1080 at 30 fps; re-rendered with the Matching Bar; earlier rounds are in `videos/v1_before_picks/`, `videos/v2_all_picks/`, `videos/v3_corrections/` and `videos/v4_topbar/`): your exported Figma layers, drawn with Roblox's own font files from RobloxStudio.app (FredokaOne is what Figma's Fredoka Bold becomes), over a real capture of the lobby.

| Video | What it shows |
|---|---|
| `tour.mp4` (20.6 s) | Arriving: the full opening → rest → hover along the bar (the lit splat glides) → SPAWN drips → a menu and Back → party + "Soon!" → the top bar: See more → open → names drop → Settings |
| `topbar.mp4` (15.4 s) | Zoomed: the top bar at rest, See more, open (the server line slides left), every name (the players list drops), Codes → Soon!, off the bar, X closes, open again → Settings |
| `tour_halfspeed.mp4` | The same tour at half speed, to study the motion |
| `matchmaking.mp4` (17.8 s) | SPAWN → Gamemodes → 1v1 → your Matching Bar lands → it docks over a menu → the ✖ cancels → search again → Match found! (the ✖ turns into a lime ✓) → Teleporting… → wipe |
| `deploy.mp4` (14 s) | The Equip frame with the HUD stepped back → deploy exit → the match → back in the lobby with the full opening |
| `players.mp4` (18 s) | Zoomed: the players list (join, wins change, your row moves, leave, the ▶ slide-away) and the server status colours |
| `currency.mp4` (14.4 s) | Zoomed: coins +250, gems +15, the + buttons, badges landing / punching / clearing, the badge nudge |
| `console.mp4` (19.4 s) | TV: the safe area, D-pad along the bar, SPAWN, the party +, the Matching Bar's ✖, coins / gems +, then ▲ to the top bar (A opens, ◀ along it, B closes) |
| `phone.mp4` (18.6 s) | Phone 844 × 390 pt with the touch layout: 44 pt touch areas, the players list tucked away, taps, Soon, the top bar (×2.4), a menu |
| `scaling.mp4` (16.2 s) | The same HUD on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV, side by side, then each full screen |

Every number in this plan is the one the videos use. The menus, the Equip frame, Settings and the match are live captures, labelled as stand-ins. This plan does not change them.

**A note on your message:** it also said "these settings will allow a player to edit personal preferences". That line matches your FinalSettings request from earlier today. This plan treats LobbyHUDNewPolished as the lobby HUD. Settings opens with K or pad Start, and on every device from the top bar's gear (D5).

## ★ picks applied (2026-11-02, later the same day)

You said "add the recommended suggestions to the plan". The ★ choices in §10 became the plan, and your corrections below then replaced three of them (D5, D6, D10) and added D19.

## Your corrections (2026-11-02, later)

1. **The row next to SPAWN is the party: your headshot and the +, nothing else.** The gear, admin and bundle-offer squares from round 2 are gone. Settings opens with K or pad Start, the admin dashboard with `]`. That left two gaps. Your top bar (below) answers D5, Settings on touch. D6 is still open: a new bundle has no button of its own (the Shop badge counts it, but Shop says "coming soon" today).
2. **The status line above the players list keeps your transparency:** #C9CBCF at 55 %, FPS at 75 %, no shadow. The FPS / ping warning colours (D11) use the same transparency. R3 is withdrawn.
3. **The coins and gems bars are ×0.8** of the frame, from the bottom-left corner (switch `CurrencyScale`): numbers 31 px, bars 186 × 42, icons 48 / 59 px, + tiles 34 px.

The videos and stills show all three. Round 2 (with the extra squares and the solid status line) is kept in `videos/v2_all_picks/`.

**Still true from round 2:** on a phone the coins row moves up (now 33 px, because the bars are smaller) so the coins + and gems + touch areas clear each other.

## The top bar (added 2026-11-02)

Your TopBar `1522:1791` adds buttons for **Settings, Playtime Rewards, Codes, News and Daily Rewards**, and an **X**. Your three rules: clicking Settings shows the whole bar (as in your recording); the server line moves left so it never touches the bar; and when a button's name drops down, the players list moves down so the name never covers it.

**What your recording shows** (`source/topbar_reference.mov`, 856 × 462 at 53 fps; frame sheets in `source/frames/`):

| Moment | What happens | Measured |
|---|---|---|
| At rest | only the gear shows, at the right end; the server line sits to its left | — |
| Hover the gear | a grey circle behind it and a white pill under it: "See more" | instant (≤ 1 frame) |
| Click the gear | the gear moves one slot left, an X takes its place, the other buttons appear to its left | ≤ 1 frame (19 ms) |
| | the server line slides left, clear of the buttons | ~130 px in ~60–80 ms |
| Hover any button | its grey circle and its pill ("Change your crosshair & hotkeys", "Read the latest news", "See less" on the X) | instant |
| Click X | the buttons vanish, the server line slides back | ~80 ms / ~120 ms |
| | no bounces, nothing idles | — |

**Your frame's parts** (design px):

| Part | Figma | Look |
|---|---|---|
| Bar | `Bar` 1647–1841 × 29–63 (194 × 34) | #121418 at 95 %, radius 17, shadow 0 2 r4 40 % (the players rows' look) |
| Buttons, right to left | X (1824), Settings (1792), News (1760), Daily Rewards (1728), Codes (1696), Playtime Rewards (1664), centre line y 46 | white icons 30 px (Codes 24, Playtime 28), 32 px apart; the X is Fredoka Bold 20 |
| Hover circle | `Selection` 30 × 30 | #C9C9C9 at 75 %, round |
| Name pill | `Description`: pointer 15 × 8 at y 61, pill 24 px tall at y 69, radius 15 | white, Fredoka Bold 15 black, centred under the button; your pills all read "Settings" (placeholder) |

**How it behaves** (★ D20–D24):
- **At rest** the gear sits alone in a 34 px dark circle where the X will go (★ D20). Hover says **See more**.
- **Click the gear** (or A on a pad, or a tap): the bar opens. The gear moves to its Settings slot, the X appears at the right end, then News, Daily Rewards, Codes and Playtime Rewards.
- **Hover a button** (pad: select it): its name drops below it: Settings, News, Daily Rewards, Codes, Playtime Rewards, and **See less** on the X (★ D21).
- **Settings** opens Settings with today's open wipe (10-13). K and pad Start still open it directly.
- **Playtime Rewards, Codes, News, Daily Rewards** aren't built yet. A press shakes the button and its pill reads **Soon!** for 1.35 s (★ D22). A "Soon!" bubble below would sit on the players list.
- **X** (or B on a pad) closes the bar. It stays open through menus until then (★ D24), as in your recording.
- **This answers D5:** Settings now has a button on every device, touch included.

**Motion** (TweenInfo: time, style, direction):

| # | Moment | What moves |
|---|---|---|
| T1 | Hover / select | grey circle fades in 0.08 s; the pill drops 6 px and fades in, 0.12 s Cubic Out; moving between buttons glides the pill 0.09 s and swaps its text; off the bar it fades in 0.10 s |
| T2 | Open | the dark pill grows left from 34 to 194 px, 0.16 s Cubic Out; the gear slides one slot left with it; the X pops in after 0.04 s, then the other four right to left 30 ms apart (each ×0.55 → 1, 0.14 s Back Out) |
| T3 | Close | the buttons fade in 0.08 s; the pill shrinks back, 0.14 s Cubic InOut after 0.04 s; the gear slides back |
| T4 | Press | 0.93 → 1.06 → 1 in 0.26 s; "Soon!" buttons shake ±10° over 0.45 s and the pill pops ×1.12 |
| T5 | Opening (M1), quick pop (M2), exit (M15), Equip step-back (M14) | the top bar goes with the top-right group: it lands at +0.50 s, pops at +0.09, fades on deploy, and dims to 30 % behind the Equip frame |

Your recording's buttons appear in one frame. The plan keeps that speed (all under 0.2 s) but lets the eye follow the bar opening.

**Your two layout rules:**
- **The server line follows the bar.** It always sits 14 px left of the bar's left edge, on the bar's centre line (y 46; your Figma moved it level with the bar). At rest that is 105 px left of the frame's spot. When the bar opens, it slides another 160 px left with the bar's edge, in the same 0.16 s, so it never touches the bar. A 3-digit ping or a long city name still fits, because the line is a right-aligned row.
- **The players list drops while a name shows.** The pill's bottom is at y 93 and the list's top at y 77 (your Figma moved the list down 3 px). So while any name shows, the whole list moves down **24 px** (0.16 s Cubic Out) and comes back 0.08 s after the name hides (0.18 s). On a phone the same rule gives 44 list px.

**Devices:**
- **PC:** as designed.
- **TV:** ×1.12 inside the safe area. ▲ from SPAWN (or from the Matching Bar's ✖) selects the gear, A opens the bar, ◀ ▶ move along it with the name showing, and B closes it.
- **Tablet:** ×1.22, buttons 51 px apart: icons ≈ 26 pt, 44 pt apart (★ D23).
- **Phone:** ×2.4, buttons 51 px apart: icons ≈ 26 pt, 44 pt apart. The open bar is ≈ 250 pt wide. With no hover, a tap shows the name for 1.4 s. The server line (ping + FPS) moves left with the bar, and the players list is tucked away under it.

**Before the build, only you can do one thing:** for D9 (the server's city), turn on **Allow HTTP Requests** (Game Settings › Security) and pick a geo-IP service whose terms allow use in a game with paid items. Until then the line shows your country, as today's version line does.

## The Matching Bar (replaced 2026-11-02)

You said "replace the current matchmaking with the new one". In your frame, the **Matching Bar** `1528:1946` now sits where the notched "Full Screen Dialog" box `1443:102` was. The plan, the preview, the videos and the stills use it. The searching, cancel, found and teleport states (B1–B12) keep today's timings, refitted to the new parts.

**Your bar's parts** (design px in the 1920 × 1080 frame; the group is 661–1261 × 77–253):

| Part | Figma | Look |
|---|---|---|
| Pill | `Pill Outline` 700–1139 × 105–232 | a white capsule (439 × 127) with a small notch on its top and bottom edges |
| Rank card | `Card Art` 706–884 × 111–226 | a picture in a card shape (rounded left end, slanted right edge), grey as drawn |
| Mode | `Rank` "1v1" | Fredoka Bold 60, black at 52 % with a 5 px white **outside** stroke, centred on the card (x 802) |
| Character | `Character (Art)` 661–792 × 77–198 | a picture that pops out of the card's top-left corner, past the pill |
| Status panel | `Panel` + `Grunge` 870–1108 × 113–225 | #1E1E1E, slanted ends, white 9 % splotches and two ink splats |
| Status | `Hourglass Icon` 17 × 21 + `Status` "Matching..." | white; Fredoka Bold 30 |
| Clock | `Count` "0:45" | Fredoka Bold 40, centred on x 989 |
| Cancel | `Cancel Button` 170 px at 1091–1261 × 83–253 | a white rim, a #023846 ring, a radial pink face #FE00B7 → #FD0070 with a white 30 % halftone, a white X 60 px. It covers the pill's right end |

**How it moves** (the live B1–B12; the full table is M11 in §6):
- **Lands** as an ink splat (×4) with a white ring and dark drops. Then, in order: the card slides in, the character pops up out of it, "1v1" stamps, the status slides in, the clock stamps, and the ✖ pops in with its X spinning from −90°.
- **Searching:** "Matching" with 1–3 dots, and the clock (m:ss) punching each second.
- **✖ hover / pad select:** ×1.06, brighter, and the X turns 90°.
- **Cancel:** a pink ring and drops at the ✖, a shake, "Cancelled", then it dries away.
- **Match found!:** lime text, the clock stops, the character hops, the white outline flashes lime, a lime ring and drops. The ✖ spins out and the button turns lime with a ✓ (★ D25). If it dried away as today, the pill's flat right end would show.
- **Teleporting…** in lime, then the lime SPAWN wipe from the bar's centre.
- **Over a menu** it docks at ×0.8 against the top edge (pulled up 62 px, because it is taller than the old box).

**Text that changes** (your frame has samples): "1v1" becomes the mode you queued. A longer name (CTF, FFA, TDM) keeps "1v1"'s left edge and grows right, shrinking to fit 100 px, so it never runs under the character (D27). "Match found!" and "Teleporting..." shrink to stay clear of the button. "0:45" is the search clock.

**Devices:** the bar scales with the top centre. PC as drawn. TV ×1.12 inside the safe area. Phone ×1.25: the bar is about 271 × 79 pt, the ✖ about 77 pt (well over 44 pt), and the status text 13.5 pt. It clears the players list, the top bar and Roblox's own buttons on every layout (stills on the page).

**One thing to settle before it ships (D26):** the **card picture and the character are Fall Guys-style beans**, another studio's characters. The preview shows them as you drew them. They need InkShot art before the game is published (see the 10-12 IP review). My suggestion, not drawn anywhere: the card shows the mode's own art from your Gamemodes cards, and the character is the player's own avatar picture (Roblox's avatar thumbnail, nothing to upload).

![The Matching Bar's states](page/stills/banner_states.jpg)

---

## 0. In one look

| | |
|---|---|
| **What changes on screen** | A compact icon tab bar with one tab lit, in place of the five jelly buttons. A smaller SPAWN with your two party squares beside it (you and +). New, smaller coin / gem bars (×0.8). A server status line and your top bar at the top right. Your players list comes back. Your Matching Bar replaces the matchmaking banner. |
| **What stays** | Everything each button does today. SPAWN opens Gamemodes (the matchmaking switch). The menus, the Equip frame, and the matchmaking states (search, cancel, found, teleport) with today's timings. |
| **Motion** | Today's choreography refitted to the new frame: the full opening, the quick pop, the calm rest, SPAWN's breath, shine and drips, the badges, the coin count-up and the deploy exit. New: the lit splat glides between tabs like goo, the players list moves (rows glide, your row follows your rank, ▶ slides it away), and the status line colours. |
| **Devices** | PC as designed. TV inside the safe area at ×1.12. Tablet as designed, with 44 pt touch areas. Phone gets a touch layout: the bottom row ×1.5 and the rest sized up so nothing is under about 10 pt. |
| **Build** | A new template and a new binder, `LobbyScreen.HudPolished`, behind the same `Version` dispatcher. LobbyHUDNew is parked as the rollback. `MatchmakingScreen` gets your Matching Bar's parts; its controller, remotes and states stay. |

---

## 1. The frame, part by part

All positions are design px in the 1920 × 1080 frame, from Figma's render bounds.

| Part | Figma layers | Where / size | Look |
|---|---|---|---|
| **Matching Bar** | `1528:1946`: Pill Outline, Rank Card (Card Art, Rank, Character), Status Panel (Panel, Grunge, Hourglass, Status, Count), Cancel Button | 661–1261 × 77–253 (pill 700–1139 × 105–232) | white notched pill; grey card picture with "1v1" Fredoka Bold 60 (black 52 % + 5 px white outside stroke); a character popping out top-left; #1E1E1E panel with grunge, "Matching..." 30 and "0:45" 40 white; a 170 px pink ✖ (white rim, #023846 ring, halftone). Details in "The Matching Bar" |
| **Bottom bar** | Group 522 `1256:393`: Bar, Halftone, Grain, Bar Edge | 633–1289 × 954–1052, a trapezoid (top edge 31 px in on each side) | navy gradient (#171B2D transparent at the top → #10131F 97 %), halftone 16 %, grain 6 %, 4 px edge 60 % black |
| **Tabs** | Loadout / Inventory / Shop / Gamemodes / Pass Button | 124 × 98 cells; icons 116 × 78 at x 663, 793, 901, 1018, 1138 | lit (LOADOUT): full colour, raised 24.5 px, a blue ink splat behind it ([Holder] 85 × 89, [Shadow] 30 %, [Glow] blurred 80). Dim: icons 27 %, labels #6C6D73 |
| **Tab labels** | Label | baseline row y ≈ 1038 | LOADOUT Fredoka Bold 18.6 #E8F4FF · INVENTORY Fredoka Bold 17 · SHOP / GAMEMODES / PASS **Luckiest Guy** 18.4 / 17.1 / 15.9 |
| **Badges** | Check (Glyph + Counter) | 28 px red #FF3333 dots, 2.2 px #0A0712 ring, top right of each icon | "2" Fredoka Bold 20, 1.5 px stroke; 27 % on the dim tabs |
| **SPAWN** | Group 440 › Group 368: Bubble 1–6, Body ×2, Shade, Swirls, Shine, "SPAWN" | 836–1086 × 818–929 (body 852–1061 × 824–915) | the lime slime: 9-stop gradient + 2 textures + an inner glow #F0FF2D; "SPAWN" Fredoka Bold 40, 3 px stroke, hard shadow 0 2. Bubbles 5 and 6 are the two drips |
| **Squares** | AudioCategory ×2 `1510:1357` / `1510:1363` | 50 × 50 at (1097, 843) and (1153, 843) | #1A1A1A, a 2 px stroke fading in from the top, shadow 0 7 r5. Left: your headshot. Right: a grey + |
| **Coins** | Coins [Holder] `1456:202` | icon 60 at (25, 898); bar 56–289 × 902–954; + 42 px at (242, 907) | bar #0E0E0E 90 %, r 3; "999,999" Fredoka Bold 38.6 white, centred; yellow textured + tile |
| **Gems** | Gems [Holder] `1456:195` | icon 73 at (19, 967), turned −15°; bar 56–289 × 978–1030; + at (240, 983) | same, blue + tile |
| **Status** | Server Status `1456:210` | 1467–1886 × 26–52 | Montserrat ExtraBold: "Los Angeles" 16.3 + pin, "62ms" 21.1, "60 FPS" 21.1 #1FB24A 75 %, "Version 0.41" 18.8; the rest #C9CBCF 55 % |
| **Players** | Leaderboard `1443:69` | 1546–1886 × 74–320 | ▶ arrow 23 × 34; a header bar notched at both ends, "PLAYERS [25 / 25]" Fredoka Bold 15 + trophy; 5 rows 34 px tall, 42–44 px apart, slanted left end, #121418 95 %, shadow 0 2 r4. **Row 3 (You)** is white with dark text, 334 wide (it sticks out on both sides) |
| Background | the Roblox baseplate picture | preview only, not imported | |

**Checked:** the preview draws this frame on top of Figma's own render to within a few px (`checks/figma_vs_preview.png`, `checks/lb_vs.png`). The only difference is the ★ label font. The Matching Bar matches Figma's render to about 1 px.

---

## 2. What is different from today's lobby (LobbyHUDNew)

| | Today (LobbyHUDNew, live since 10-19) | LobbyHUDNewPolished |
|---|---|---|
| Menu buttons | five jelly buttons 156 × 160, titles Fredoka 35 | an icon tab bar 656 × 98: one tab lit, four dim |
| SPAWN | 308 × 145, title 50 | 250 × 111, title 40 |
| Party | two 75 px slots above SPAWN | 50 px squares right of SPAWN |
| Coins / gems | jelly counters, round + buttons | dark bars, big icons, square textured + tiles, at ×0.8 of the frame |
| Version line | bottom centre, "v… (BETA) • United States • 31ms" | the top-right **status line**: region, ping, FPS, version |
| Players list | removed (your 10-19 pick D4) | **back**, top right, with your row in white |
| Settings gear (+K), Admin badge, bundle chest | top-right corner | not in your frame and not added: K / Start open Settings, `]` the admin dashboard (touch Settings and the bundle offer: D5, D6, open) |
| Matchmaking banner | Figma `1160:242` (offset lavender shadow, top edge) | your **Matching Bar** `1528:1946`: a white pill with a rank card ("1v1" and a character popping out), a dark status panel and a round pink ✖ |

![today vs polished](page/stills/today_vs_polished.jpg)

---

## 3. What every part does

| Part | Today | In this plan |
|---|---|---|
| **SPAWN** · F · pad X | SPAWN opens **Gamemodes** (matchmaking switch `SpawnAction = "Matchmaking"`). With `"Deploy"`: the Equip frame first, then the deploy wipe; between rounds the press is queued (SPAWNING…). | Same. |
| **Loadout / Inventory / Gamemodes** | open their minimal frames (no wipe, 10-29) | Same. The tab lights as it is pressed. |
| **Shop / Pass** | open the "coming soon" frame (10-29) | Same. |
| **Badges** | real counts: Loadout = new items or "!", Inventory = unopened crates + new consumables, Shop = new bundles | Same counts, full strength on dim tabs (★ D3); cleared when the screen is opened. |
| **Your square** | your headshot (rbxthumb AvatarHeadShot), no action | Same. |
| **+ square** | "Soon!" (parties aren't built) | Same. |
| **Settings** | the corner gear, K, pad Start | The top bar's gear: at rest it opens the bar, then its Settings button opens Settings with today's open wipe (10-13). K and pad Start still open it directly. |
| **Top bar: Playtime Rewards, Codes, News, Daily Rewards** | (none) | "Soon!" in the name pill until their screens exist (D22). News has your Figma design 926:295; Codes can open FinalSettings' Redeem Code (its D11) once that's built. |
| **Admin dashboard** | the shield badge by the gear, `]` | `]` (admins play on PC) |
| **Bundle offer** | the chest under the gear | no button in your frame; new bundles show on the Shop badge (D6, open) |
| **Coins + / gems +** | shake + "Soon!" | Same. The gems bubble sits to the right, because the coins row is above it. |
| **The Matching Bar's ✖** | `RequestLeaveQueue`; in the pad path above the row, no key cap (10-21 D18) | Same. Once a match is found it turns into a lime ✓ and does nothing (D25). |
| **Players list** | (none) | Everyone in the server, most wins first (`Wins` Player attribute, still synced since 10-12). Top 4 + you (★ D7). The ▶ arrow slides it away (★ D8). |
| **Status line** | (the bottom version line) | Region, ping (every 1 s), FPS (averaged over 1 s), version (★ D9–D12). Display only. |

**Gamepad graph** (the select look is the hover look; no glyphs):
- SPAWN is selected first.
- ▼ from SPAWN → Shop (the middle tab); ◀ ▶ move along the bar; ▲ from the bar → SPAWN.
- ▶ from SPAWN → the party + square.
- ▲ from the + → the Matching Bar's ✖ while a search can be cancelled (live D18).
- ▲ from SPAWN, or from the bar's ✖, → the top bar's gear. A opens the bar, ◀ ▶ move along it (the name shows), B closes it.
- ◀ from SPAWN → coins +; ▼ → gems +.
- The players list toggles with the pad's View button (no selection stop, so the graph stays short).

---

## 4. Your earlier picks: kept, reversed, added

**Kept** (from memory, with dates):
- **10-09:** splats use the 1/4-speed ink look (InkSplat `TimeScale 4`). Feedback (hover, press) runs at full speed.
- **10-10:** SPAWN plays the respawn SplatWipe.
- **10-12 calm screen:** only SPAWN idles (a 1.6 % breath every 2.2 s, a shine every 2 s). One badge nudges every 6 s, a + shine every 8 s.
- **10-12:** hover = the gamepad-select look.
- **10-12:** SPAWN is always pressable; between rounds the press is queued.
- **10-12 follow-up:** SPAWN's two drops drip while it is hovered or selected.
- **10-12 / 10-19 D12:** badges show real counts only.
- **10-12:** Reduce Motion is ignored game-wide.
- **10-13:** Settings opens with the SPAWN wipe. **10-29 D2:** the minimal menus open with no wipe. Both stay as they are.
- **10-18:** free mouse in the lobby, so no full-screen `Active` frame. Only the lobby's own SPAWN / F deploys.
- **10-19:** D1 Gamemodes opens its screen, D5 "Loadout", D6 the Soon bubble, D7 the focus step-back, D10 no SPAWN key cap, D13 the gems row shown.
- **10-21:** `SpawnAction = "Matchmaking"`; the banner's motion B1–B12; D18 the ✖ in the pad path.

**Your newer frame changes these** (no switch needed: your frame is the newer pick):
- 10-19 D4 dropped the players list. Your frame brings it back.
- 10-19 D9 version line (bottom, white 55 %). It moves into the status line.
- 10-19 D3 gear at the top-right corner. That corner is now the status line and the list (see D5).
- The banner's look (Figma `1160:242`, then your notched box `1443:102` earlier on 11-02) becomes your Matching Bar `1528:1946`. B1–B12 keep their timings on its parts.

**Reversed by your ★ picks (chosen 2026-11-02).** Each one is still behind a switch:

| # | What | Your frame | ★ | Switch |
|---|---|---|---|---|
| R1 | Badges on dim tabs | 27 % | full strength (a dim red dot is easy to miss) | `BadgeDim` |
| R2 | Tab label font | Fredoka on LOADOUT / INVENTORY, Luckiest Guy on SHOP / GAMEMODES / PASS | FredokaOne for all five | `LabelFont = "Figma"` |
| ~~R3~~ | Status line | #C9CBCF 55 %, FPS 75 % | **withdrawn on 11-02:** your transparency stays | (`StatusStyle = "Solid"` would bring the solid look back) |
| R4 | 10-19 D11 phone scale ×1.2 | — | the touch layout (§8): the new parts are smaller, so ×1.2 leaves labels at ~7.8 pt | `PhoneLayout = "Scale"` |
| R5 | 10-19 D8 goo trail (a puddle under the jelly buttons) | — | the lit splat itself glides with a taffy stretch (D15) | `GooTrail = false` |

**Added** (not in the frame): today's bottom scrim (D18), today's notice line (y 628), and even gaps in the status line (Figma's FPS–Version gap is 2.6 px, so they read as one word).

---

## 5. How it will look in Roblox

The look is your frame, drawn the way the importer draws a HUD (no `--board`: each section anchored to its own edge):

- **Text:** FredokaOne for Fredoka Bold, at the importer's rule (Roblox TextSize ≈ Figma px × 1.155), sized to the Figma boxes. Luckiest Guy exists in Roblox too (`Enum.Font.LuckiestGuy`). The status line uses `Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)`. ExtraBold loads from Roblox's servers, so preload it with ContentProvider. Strokes use UIStroke. Drop shadows use a Shadow + Text pair, because Roblox text has no shadow.
- **Pictures:** the bar slab (one picture: bar, halftone, grain and edge flattened), the five icons (**the same pictures LobbyHUDNew already uploaded**), the SPAWN parts, the coin / gem icons and + tiles, the Matching Bar's pieces (the pill and its lime copy, the card picture, the character, the panel with its grunge, the hourglass, the ✖ button in pink and in lime, the X and the ✓), the player rows' slanted bars (9-slice, so widths can vary), the trophy, the arrow and the pin.
- **The lit splat:** one **white** splat picture tinted with `ImageColor3` per tab (D2), plus a soft white glow picture tinted the same way. The shadow is the splat at 70 % transparency, offset (−6, +12).
- **Native parts:** the dark squares (Frame + UICorner 5 + UIStroke with a UIGradient), the coin / gem bars (#0E0E0E, 10 % transparency, UICorner 3), the badge dots (Frame + UICorner + UIStroke).
- **The Matching Bar's text:** "Matching..." and the clock are FredokaOne TextLabels. "1v1" is FredokaOne, black at 52 % (TextTransparency 0.48), with a white 5 px UIStroke. Check in Studio that the stroke stays outside the letters under the see-through fill; if it shows through, use one picture per mode instead.
- **Roblox's own player list stays off** (`SetCoreGuiEnabled(PlayerList, false)`), so it never doubles yours.

**Screen structure** (one ScreenGui, `IgnoreGuiInset`, `ScreenInsets = DeviceSafeInsets`, every GuiObject AnchorPoint 0.5, 0.5):

```
LobbyScreen (Version = "LobbyHUDNewPolished", Figma = "1256:83")
├ Scrim                 soft dark fade under the bottom row (kept)
├ Currency              anchored bottom-left, UIScale 0.8 (CurrencyScale) · Coins, Gems { Holder, Icon, Counter, AddBtn }
├ Hotbar                anchored bottom-centre · Plate, Light { Glow, Shadow, Holder }, Categories › 5 × { Icon, Title, Badge { Dot, Count } }
├ SpawnBtn              anchored bottom-centre · Blob { Bubble1–6, Body [ShineMask], Gloss }, Title, Keycap (hidden)
├ Party                 anchored bottom-centre · Me (Headshot), InviteBtn
├ Status                anchored top-right     · right-aligned UIListLayout: Region, Pin, Ping, Fps, Version
├ Players               anchored top-right     · Arrow, Header { Bar, Title, Trophy }, Slot1–5 { Bar }, YouBar, Rows (runtime); moved down by TipDrop
├ TopBar                anchored top-right     · Pill (Frame #121418, UICorner 17), Close (TextButton "X"), Settings, News, DailyRewards, Codes, PlaytimeRewards (ImageButtons, each with a Hover circle), Tip { Pointer, Pill, Name }
└ Notice                today's notice line (y 628)
MatchmakingScreen (DisplayOrder 54) › Bar { Pill, PillLime, Card { Art, Mode }, Character, Panel { Hourglass, Status, Clock }, Cancel { Base, BaseLime, X, Check } }
```

**Copy fixes in the videos** (your frame still has placeholders):

| Placeholder | Becomes | Why |
|---|---|---|
| "2" on every badge | real counts, hidden at 0 | 10-12 / 10-19 D12 |
| 999,999 / 999,999 | your coins / gems | |
| "LiamBorn · 10" × 5, 25 / 25 | real names (display names), real wins, the real player count / MaxPlayers | |
| "Los Angeles", "62ms", "60 FPS", "Version 0.41" | live values (D9–D12) | |
| "1v1" | the mode you queued (1v1, 2v2, …), shrunk to fit 100 px (D27) | the live banner's mode text |
| "Matching..." / "0:45" | "Matching" + 1–3 dots / the search clock from the server's start | live B2 |

---

## 6. Motion: every tween

Times are seconds; "TweenInfo" = time, EasingStyle, EasingDirection. "×4" means the InkSplat curve at the game's 1/4 speed (TimeScale 4). Splats use it, feedback doesn't (10-09).

**M1 Full opening** (first arrival and after a match; `PlayIntro`, about 1.9 s):

| t | Part | Motion |
|---|---|---|
| 0.00 | Bar | rises 150 px + fades in (0.12 s); 0.45 s Back Out |
| 0.10 / 0.18 / 0.26 | icons: Shop / Inventory + Gamemodes / Loadout + Pass | InkSplat **Splat** land ×4 (×0.2 → 1.12 → 1, ±24° → 0) + an ink ring (56 px) and 5 drops in each tab's ink |
| icon + 0.25 | its label | fades in, 0.2 s |
| 0.42 | the lit splat | **Dot** land ×3 (0 → 1.15 → 1); glow fades in 0.4 s |
| 0.42 | SPAWN | Splat land ×4 + a lime ring (118 px) + 8 drops |
| 0.50 / 0.58 | coins / gems rows | slide in 90 px from the left, 0.35 s Cubic Out; the numbers count up from 0 over 0.6 s (Cubic Out) |
| 0.55 | status line | fades in, 0.4 s |
| 0.60 → 0.96 | players: header, then rows 0.06 s apart, your row last | slide in 40 px from the right + fade, 0.28 s Cubic Out; your row pops ×0.9 → 1.04 → 1 |
| 0.62 / 0.70 | party squares: you, + | Dot land ×3 |
| 0.86 | SPAWN title | stamps ×1.35 → 0.95 → 1 (0.3 s) |
| 1.10 + 0.06 each | badges | Dot land ×3 |
| 2.00 | SPAWN shine | first sweep, then every 2 s |
| (searching) 0.20 | Matching Bar | B1 below |

**M2 Quick pop** (Back from a menu): each group ×0.15 → 1, 0.26 s Back Out (overshoot 1.6). Delays: bar 0, SPAWN 0.04, coins and squares 0.07, top right 0.09.

**M3 Rest** (the calm screen, 10-12):
- **SPAWN:** a ±1.6 % breath every 2.2 s; a shine every 2 s (a 0.8 s linear sweep through the body's ShineMask); its bubbles bob ±1.4 px.
- **Badges:** one nudges every 6 s (a 5 px hop and a ±9° wobble, 0.4 s).
- **+ tiles:** a shine every 8 s.
- **Status line:** its values change once a second; nothing moves.
- **Matching Bar** (searching): only its dots and clock.

**M4 Hover / pad select on a tab** (D1, D15):
- The lit splat glides to the new tab: 0.26 s Back Out (overshoot 1.25). It stretches like taffy on the way (up to ×1.3 wide, ×0.85 tall) and settles with a ±7 % wobble (6 Hz).
- Its ink cross-fades from the old tab's to the new tab's as it travels.
- The new icon goes 27 % → 100 % and rises 24.5 px; its label #6C6D73 → #E8F4FF. The old tab does the reverse. All 0.16 s Cubic Out.
- Off the bar, the light glides back to LOADOUT after 0.5 s.

**M5 Press on a tab:** icon 0.93 → 1.06 → 1 in 0.26 s, an ink ring (64 px) + 6 drops in the tab's ink, then the menu opens (as today, no wipe).

**M6 SPAWN hover / select:** ×1.06 and 4 px up (0.18 s in, 0.16 s out); the bubbles drift a little; **the drips run**: each drop stretches ×1.6 from its top (0.62 s), lets go and falls behind the bar (1100 px/s²), snaps to ×0.78 and wobbles back. 1.4 s a cycle, the second drop half a cycle later; the cycle finishes after the hover ends.

**M7 SPAWN press:** squash 1.1 × 0.86 in 0.07 s, then a damped wobble (4.2 Hz); a lime ring (128 px) + 10 drops.
- With `"Matchmaking"`: Gamemodes opens.
- With `"Deploy"`: the title becomes SPAWNING with 1–3 dots cycling 3 × a second (×0.72 to fit) and the shine stops.
- Queued between rounds: the breath grows to ±3 % every 0.7 s and the shine runs every 0.9 s.

**M8 Squares:** hover ×1.08 + 35 % brighter (0.16 s); press 0.93 → 1.06 → 1; stand-by (+): a ±10° shake over 0.45 s and the "Soon!" bubble (lands, dries 1.35 s after the press).

**M9 Coins / gems:**
- **Coins:** the number counts up over 0.6 s (Cubic Out) and punches ×1.1; the coin flips twice (0.7 s); a gold ring + 7 drops; "+250" rises 30 px to the right of the bar and fades (1.3 s).
- **Gems:** the icon punches ×1.22 and a four-point star twinkles (0.6 s).
- **+ tiles:** hover ×1.1 + 20 % brighter; press = shake + "Soon!".

**M10 Badges:** the first count lands (Dot ×3); a change punches ×1.32 and stamps the number; over 9 it shows "9+"; "!" is the Loadout alert; at 0 it dries away (×2).

**M11 Matching Bar** (the live B1–B12, on your Matching Bar's parts):

| # | Moment | Motion |
|---|---|---|
| B1 | Land | Splat land ×4 (×0.2 → 1.12 → 1, tilt −6° → 0), a white ring (320 px) + 9 dark #1E1E1E drops. Then: the card slides in 30 px +0.18 (0.25 s Cubic Out); the character rises 26 px out of it +0.26 (0.32 s Back Out 1.8); "1v1" stamps +0.32 (×1.5 → 0.95 → 1, 0.28 s); the status slides in 16 px +0.38; the clock stamps +0.44; the ✖ pops +0.48 (0 → 1.15 → 1, 0.3 s) while its X spins in from −90° (Back Out) |
| B2 | Searching | "Matching" + 1–3 dots (3 × a second); the clock m:ss from the server's start, a ×1.12 punch each second |
| B3 | ✖ hover / select | ×1.06, 12 % brighter, a small wobble; the X turns 90° (Back Out) |
| B4 | Cancel | a press dip, a pink ring + 8 pink drops at the ✖, ±9 px shake (13 Hz, 0.4 s), "Cancelled" in #FF4F6D; dries at +0.85 s |
| B7 | Match found! | "Match found!" stamps in lime (×1.18 → 0.97 → 1, shrunk to fit beside the button), the clock stops, the bar punches ×1.05, the character hops 14 px (0.45 s); the white pill flashes lime (0.8 s); a lime ring + 14 drops; the X spins out (0.16 s), the face turns lime (0.2 s) and a dark #023846 ✓ pops in (D25) |
| B8 | Teleporting… | 1.2 s later, lime; then the lime SPAWN wipe from the bar's centre |
| B11 | Dock | over a menu: ×0.8 from the top centre, pulled up 62 px (0.32 s Back Out); back on Back |
| B12 | Layout | top centre, never under Roblox's top bar; per device in §8 |

**M12 Players list:**
- **A player joins:** their row slides in 40 px from the right + fades (0.3 s Cubic Out) at its place; the rows below glide down (0.38 s Cubic Out); "PLAYERS [24 / 25]" → 25 with a ×1.15 punch.
- **Wins change:** the number stamps (×1.45 → 0.94 → 1, 0.32 s) and shows lime for 0.4 s, fading back to white over 0.4 s; rows glide to their new places (0.38 s Cubic Out).
- **Your row:** the white bar glides with you (0.42 s Sine InOut); the dark bar under it fades.
- **A player leaves:** their row slides 50 px right and fades (0.28 s); the rest close up.
- **▶ arrow** (D8): the header and rows slide off the right edge, 0.08 s apart, 0.42 s Cubic InOut; the arrow travels to the edge and turns into ◀. ◀ brings them back (Cubic Out).

**M13 Status line:** values update once a second with no motion. FPS green #3CCF63 ≥ 50, yellow #FFC428 30–49, red #FF5A48 < 30. Ping grey < 150 ms, yellow < 250, red above (D11).

**M14 Focus step-back** while the Equip frame is open over the lobby (10-19 D7):
- the bar sinks 170 px and fades;
- the coins slide 70 px left and fade;
- the squares shrink 25 % and fade;
- the top right fades to 30 %;
- the scrim halves;
- SPAWN stays and pulses ×1.035 every 0.9 s (it confirms).
- Over 0.3 s Cubic Out; back in 0.25 s if the frame closes without a deploy.

**M15 Exit** (deploy): the tabs drop 170 px edges-first (Loadout + Pass, then Inventory + Gamemodes, then Shop, 0.05 s apart, 0.4 s Cubic In); the bar follows at +0.12; the coins slide out left; the squares dry; the top right slides out right; SPAWN dries last (+0.25, 0.32 s). Then today's SPAWN wipe.

**M16 Touch:** no hover. A tap is the press (M5 / M7 / M8) starting on touch-down; the light jumps to the tab you tap.

**M17 Reduced motion:** ignored game-wide (10-12). If `HonorReducedMotion` is ever switched on, HudPolished's reduced paths apply: no opening or glides, values set at once.

---

## 7. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **Ink splat land** (1/4 speed) | tab icons, SPAWN, squares, badges, Matching Bar | `InkSplat` land / dry / punch (today's module) |
| E2 | **Ink rings + drops** in the part's own ink | opening, presses, coins, Matching Bar states | today's `LobbyInkFx` spray layer |
| E3 | **The lit splat** + glow + shadow | the bar | your art, tinted per tab (D2) |
| E4 | **Goo glide** | between tabs | the splat's Position + Size, stretched by its glide progress |
| E5 | **SPAWN shine, breath, bubbles, drips** | SPAWN | `UiFx.Shine` + today's drip code |
| E6 | **Coin flip, gold ring, "+N"; gem twinkle** | currency | today's coin motion; a four-point star picture for the twinkle |
| E7 | **"Soon!" bubble** | +, coins +, gems + | `Client.UI.SoonBubble` (live since 10-19); gems to the right |
| E8 | **Matching Bar states** | Matching Bar | live B1–B12 on its parts: the character pop and hop, the lime pill flash (a lime copy of the pill), the ✖ → ✓ (a lime copy of the button) |
| E9 | **Row glides, the white bar, the count punch** | players list | new, ported from the 10-12 Players list (`Motion.slot`) |
| E10 | **Status colours** | status line | TextColor3 by threshold |
| E11 | **SplatWipe** | SPAWN deploy, Settings, teleport | today's `Client.UI.SplatWipe` |
| E12 | **UI sounds** | hover tick, press, badge, coin, cancel, found | the cues in your gameplay SFX plan (10-30), on the UI bus |

Left out on purpose:
- idle motion other than SPAWN, the badge nudge and the + shine (10-12);
- any motion on the status line or the players list at rest.

---

## 8. Scaling: PC, console, tablet and phone

**One rule:** scale = screen height ÷ 1080. Each section is anchored to its own edge: status line and players list top-right, Matching Bar top-centre, SPAWN + squares + bar bottom-centre, coins / gems bottom-left. So wider screens spread the corners and the centre stays put. The 3D lobby fills the screen behind it.

| Device | Layout | Sizes (what a player sees) |
|---|---|---|
| **PC 16:9** (1920 × 1080 and up) | as designed | labels 18 px, players 15 px, status 16–21 px; mouse hover (M4); K opens Settings |
| **Ultrawide 21:9** | as designed | the corners move out, nothing stretches |
| **Console / TV** (`GuiService:IsTenFootInterface()`) | inside the **90 % title-safe area** (5 % in from each edge), every section **×1.12** | labels 20 px, players 17 px, status 18–24 px at 1080p; the gamepad graph (§3); select look = hover look, no glyphs |
| **Tablet** (touch, ≥ 500 pt tall; iPad 1024 × 768 pt) | as designed | labels 12.8 pt, tabs 88 × 70 pt; the party + (36 pt) and the coin / gem + tiles (24 pt) get **invisible 44 pt touch areas** |
| **Phone** (touch, < 500 pt tall; 844 × 390 pt) | the **touch layout** (★ D13) | see below |

**Phone touch layout** (844 × 390 pt, 1 design px = 0.36 pt before these factors):

| Part | Factor | Result |
|---|---|---|
| SPAWN + party squares + bar (from the bottom centre) | ×1.5 | tabs 67 × 53 pt, labels 9.8 pt, SPAWN 135 × 60 pt, party squares 27 pt (the + has a 44 pt touch area) |
| Coins / gems (from the bottom-left corner) | ×1.4 of their ×0.8 size | numbers 15.6 pt, + tiles 17 pt with 44 pt touch areas; the coins row moves up 33 px so the two + areas clear each other |
| Matching Bar (top centre) | ×1.25 | the bar ≈ 271 × 79 pt; "1v1" 27 pt, status 13.5 pt, clock 18 pt, ✖ 77 pt |
| Players list (top right) | ×2, **starts tucked away** (only ◀ shows) | names 10.8 pt, rows 24.5 pt tall |
| Status line | ×1.5, **ping + FPS only** | 11.4 pt |

- Safe insets (the notch, the home bar) are respected through `DeviceSafeInsets`.
- The lobby-walk JUMP button (bottom right, `WalkTouch`) and its thumbstick zone (left 45 %) stay clear: the coins sit low on the left and are buttons, so a thumb on them never starts the stick.
- iPhone SE (667 × 375 pt) fits with 63 px to spare between the coins and the bar.
- The plain scaled frame (the alternative to D13) would leave tab labels at ≈ 6.5 pt and the bar's status text at ≈ 10.8 pt.

Stills: `page/stills/*.jpg` (PC, TV, tablet, phone).

---

## 9. Videos and stills

The videos are listed at the top. The stills (`page/stills/`) are your frame in Figma vs the preview, rest on PC, every tab lit, the Matching Bar's states (and docked, and on a phone), the players list states, the top bar, and the phone, tablet and TV layouts.

They are rendered from `preview/`:
- `hud.js` draws the HUD, with every motion above as code;
- `demos.js` holds the video scripts;
- `art/parts/` is your exported Figma layers.

`tools/render_videos.sh` re-renders them all (headless Chrome on port 9331, the `kit/mp4` encoder).

The lobby picture is the 10-12 capture with its old paint-out repaired (`tools/fix_bg.py` redraws the floor ring). A fresh capture can replace it once Studio is open.

---

## 10. Decisions (★ chosen on 2026-11-02; the videos show them. D25 and D27 are new ★ suggestions; D6 and D26 are open)

| # | Question | ★ Chosen | Other options (each a switch away) |
|---|---|---|---|
| **D1** | Which tab is lit | LOADOUT at rest (your frame). The light follows the mouse / pad focus and glides back to LOADOUT 0.5 s after it leaves the bar. On touch it jumps to the tab you tap. | it stays on the last tab used · all five lit at rest |
| **D2** | The lit splat's colour | Each tab's own ink: Loadout blue (as drawn), Inventory red, Shop yellow, Gamemodes orange, Pass purple | always blue |
| **D3** | Badges on dim tabs | Full strength (R1) | 27 % as drawn |
| **D4** | Tab label font | FredokaOne for all five (R2) | keep the Fredoka / Luckiest Guy mix |
| **D5** | Settings in the lobby | **Answered by your top bar (11-02):** its gear opens the bar, then Settings. K and pad Start still work. | — |
| **D6** | Admin badge and bundle chest (live, not in your frame) | **Admin: `]` only (11-02). Bundle offer: open.** The Shop badge counts new bundles, but Shop says "coming soon" today, so a new bundle can't be opened from the lobby. | the top-left corner · leave it until the Shop is built |
| **D7** | Players list rows | Top 4 + you (your row is always there) | top 5 only · everyone (it scrolls) |
| **D8** | The ▶ arrow | Slides the list off the right edge (▶ → ◀), remembered for the session. Phones start with it tucked away. | folds the rows up under the header |
| **D9** | Region text | The match server's city: one geo-IP lookup when a server starts, kept in a ReplicatedStorage attribute. Needs **Allow HTTP Requests** (Game Settings › Security) and a geo service whose terms allow a game. Falls back to your country. | your country (no setup; what today's version line shows) |
| **D10** | Status line look | **Your 55 % / 75 %, no shadow (your call, 11-02).** Items sit in a right-aligned row with even gaps, so a 3-digit ping never overlaps | solid colours + a hard shadow (`StatusStyle = "Solid"`) |
| **D11** | FPS / ping colours | FPS green ≥ 50, yellow 30–49, red < 30; ping grey < 150 ms, yellow < 250, red above | fixed colours as drawn |
| **D12** | Version text | "Version " + the published place version (automatic; "Version 0" in Studio) | a hand-typed "0.41" in config |
| **D13** | Phone | The touch layout (§8, R4) | the plain scaled frame |
| **D14** | Console | 90 % title-safe area, ×1.12, select look = hover look, no glyphs | as PC |
| **D15** | The goo trail | The lit splat glides with a taffy stretch (R5) | it jumps to the new tab |
| **D16** | The matchmaking banner | **Your Matching Bar (11-02)** on today's B1–B12 timings, refitted to its parts | rework its motion too |
| **D17** | The lobby FPS vs the FinalSettings "Show FPS" toggle | The lobby line always shows FPS (it's your design); the toggle drives the in-match counter (FinalSettings D18) | the toggle hides the lobby FPS too |
| **D18** | The bottom scrim | Keep today's soft fade under the bottom row | drop it |
| **D19** | Coins / gems size | **×0.8 of the frame (your call, 11-02)**, from the bottom-left corner | any other factor (`CurrencyScale`) |
| **D20** | Top bar at rest | The gear alone, at the right end (your recording) | the whole bar always open |
| **D21** | Name pill text | The button names (Settings, News, Daily Rewards, Codes, Playtime Rewards), "See more" on the gear at rest and "See less" on the X (your recording's words) | longer descriptions like the recording ("Change your crosshair & hotkeys") |
| **D22** | Buttons not built yet | "Soon!" in the name pill + a shake | hide them until their screens exist |
| **D23** | Top bar on touch | Icons ≈ 26 pt, 44 pt apart (phone ×2.4, tablet ×1.22) | the PC size (icons ≈ 16 pt, 17 pt apart) |
| **D24** | When the bar closes | Only with X / B (your recording); it stays open through menus | it closes when one of its screens opens |
| **D25** | The Matching Bar's ✖ once a match is found | It stays, spins its X out and turns lime with a ✓ (cancelling is over; the button closes the pill's right end) | it dries away as today, and the pill's flat right end shows (`FoundButton = "Dry"`) |
| **D26** | The card picture and the character (Fall Guys-style placeholders, another studio's characters) | **Open, your call.** Suggestion: the mode's own art from your Gamemodes cards, and the player's avatar as the character (Roblox's avatar thumbnail) | an InkShot mascot drawn per mode · a squid-kid in the team's ink |
| **D27** | Mode names longer than "1v1" (FFA, CTF, TDM) | They keep "1v1"'s left edge and grow right, shrinking to fit 100 px, so they never run under the character | a smaller size for every mode |

---

## 11. Building it (when you say go)

**B0. Pull and announce.**
- Studio is closed today, so the live code was **not** re-read. The code facts here come from the 10-19 → 10-30 build records.
- Re-pull `LobbyController`, `LobbyScreen`, `HudNew` (+ `Motion`), `MatchmakingController.Banner`, `SoonBubble`, `Keys`, `ScreenPolicy` and their specs. Check their checksums before any push.
- Tell any peer session which files you'll edit.

**B1. Import** with `figma-roblox-ui-import`, HUD mode (no `--board`):
- LobbyHUDNewPolished `1256:83` without its Background, plus the Leaderboard `1443:69`;
- into `Drafts.LobbyScreen_PolishedImport`, checked at the importer's 11 screen sizes.
- The five icons reuse LobbyHUDNew's uploads (same pictures). The splat and glow are exported white, for tinting.

**B2. Template** `template_v3.lua` → `Drafts.LobbyScreen_Polished`:
- the structure in §5;
- today's part names wherever a part still exists, so specs and LobbyController keep working;
- gui attributes: `Version = "LobbyHUDNewPolished"`, `Figma = "1256:83"`, and the switches `LitRest`, `LightInk`, `BadgeDim`, `LabelFont`, `StatusStyle` (default "Figma"), `CurrencyScale` (0.8), `PlayersRows`, `PlayersArrow`, `PhoneLayout`, `TvSafe`, `TvScale`, `GooTrail`.

**B3. Binder** `LobbyScreen.HudPolished` (+ `Motion`): HudNew's interface, plus
- the lit tab and its glide;
- the players list: port the 10-12 `Hud` roster code (`SetRoster`, the `Wins` watcher, slot glides) to top 4 + you and the arrow;
- the status line: `GetNetworkPing` each second, FPS from RenderStepped averaged over 1 s, `ServerRegion`, `game.PlaceVersion`;
- per-device section scales and 44 pt touch areas.
- `LobbyScreen` dispatches on `Version` as today, so LobbyHUDNew (`HudNew`) and LobyHUD (`Hud`) still bind their templates.

**B3b. Top bar:** import TopBar `1522:1791` (the five icons uploaded; pill, circles and the name pill native). It joins HudPolished:
- open / close / hover / press (T1–T5);
- the Status row placed from the pill's left edge every frame while it animates;
- the Players frame offset by `TipDrop`;
- per-device scale and spacing (D23);
- the pad links (▲ from SPAWN / the ✖).

The Settings button calls LobbyController's Settings action; the other four call `SoonBubble`'s text variant (D22).

**B4. Matching Bar:** import your Matching Bar `1528:1946` into `MatchmakingScreen` as `Bar` (§5): pictures for the pill and its lime copy, the card art, the character, the panel with its grunge, the hourglass, the ✖ base and its lime copy, the X and the ✓; text for the mode, status and clock. `MatchmakingController.Banner` binds the new parts (feature-detected, so the old Panel still works as the fallback) and runs B1–B12 on them, with the ✓ state (D25) and the 100 px fit (D27). The card art and the character wait for D26.

**B5. ServerRegion** (D9): a small server module. One pcall'd `HttpService:GetAsync` when a server starts, then the `ServerRegion` attribute. Only if you turn on HTTP requests and pick the service.

**B6. LobbyController:**
- the party row is `Me` + `InviteBtn` only; K / pad Start keep opening Settings and `]` the admin dashboard (D5 and D6 decide any buttons);
- on phones the coins row moves up so the two + touch areas clear (§8);
- it is at 194 / 200 top-level locals, so new state goes in tables.

**B7. Specs:**
- New `Lobby/LobbyHudPolished.spec`:
  - the template contract and the dispatcher;
  - the glide and its ink weights;
  - top 4 + you, joins, leaves and the arrow;
  - the status reflow and thresholds;
  - layouts at 844 × 390, 667 × 375, 1024 × 768, 1920 × 1080, TV and 21:9, with every touch area ≥ 44 pt;
  - the opening, quick pop and exit timings.
- `LobbyHudNew.spec` binds the parked copy.
- The matchmaking banner's spec gets the new parts and the found → ✓ state.
- `UiScreens`, `LobbyLayout` and `Contracts` specs stay green.

**B8. Swap:**
- park LobbyHUDNew as `Drafts.LobbyScreen_LobbyHUDNew`;
- write a new `swap.lua` / `rollback.lua` (rollback = swap back, no code change).

**B9. Playtest** with Studio in front:
- the opening, hover / glide and every tab;
- SPAWN → Gamemodes → the Matching Bar → cancel, and found (the ✓);
- the Equip step-back and the deploy exit;
- back from a match;
- the players list with a second player;
- the status values;
- phone 844 × 390 and 667 × 375, tablet, gamepad;
- your Player (Reduce Motion on; it must change nothing).

## 12. Risks and notes

- **Not seen in the game:** everything here comes from Figma, the build records and the preview engine.
- **Montserrat ExtraBold** loads from Roblox's servers (`rbxassetid://11598118540`). Preload it, or the first frame shows the fallback face.
- **The region** needs HTTP requests on and a geo service (D9). Without them it reads your country.
- **MaxPlayers:** the header shows the real `Players.MaxPlayers` (your frame says 25). The 10-12 audit still owes setting it to 20.
- **Roblox's own player list** must stay off.
- **Placeholder art in the Matching Bar:** the card picture and the character are Fall Guys-style beans from your reference. They can't ship (another studio's characters; see the 10-12 IP review). D26 picks their replacement.
- **Specs that pin today's template** (LobbyHudNew, UiScreens, LobbyLayout) need the dispatcher branch, as on 10-19.

## 13. Files

| Path | What it is |
|---|---|
| `figma/` | Figma's render of the frame (`polished_full.png`; the one before the Matching Bar is `polished_full_before_mm2.png`), the Leaderboard, the top bar, the Matching Bar (`matching_bar.png`), a parts sheet, the splat tints |
| `preview/` | the engine: `hud.js`, `demos.js`, `hud.css`, `record.html`, `art/` (parts, backgrounds, stand-ins) |
| `kit/` | clock / tween / cursor kit and recorder (from final_settings; ports 9331 videos / 9332 stills), `mp4` encoder, Roblox's font files |
| `tools/` | `render_videos.sh`, `fix_bg.py` |
| `checks/` | Figma-vs-preview comparisons and test frames |
| `videos/` | the videos, a poster `.jpg` each |
| `page/` | the plan page and its stills |

---

## 14. The Missions Panel (added 2026-11-12; BUILT + LIVE in WIP 2026-11-12: build/missions/CHANGES.md)

You (Figma screenshot of the panel): "Look at the 'LobbyHUDPolished1' and add to the plan the Missions Frame (Make sure to
add included videos to show what it'll look like) The Missions sidebar will show all the daily Missions 1. Make sure to have
the Missions show all daily & weekly, and it'll it the 3 most complemented missions that will appear for weekly and daily
2. Make sure its scaled for all devices 3. Make sure to add Animations, Tweens, and effects to the Frame 4. The button 'View
All Missions' will directly make it so that the player can see the whole mission page."

**Figma:** "Missions Panel" `2062:140` in the copy of LobbyHUDNewPolished1 `2062:38` (the rest of that copy is `1256:83`).
It sits at (36, 316), 300 × 448, centred on the screen's middle line: Backing, DAILY header + 3 rows, WEEKLY header + 3 rows,
and "VIEW ALL MISSIONS" (`2062:205`, a #F25A7A bar with a dark notch). Art exported to `preview/art/missions/`
(transparent page, 2×; the TEMP pages were deleted).

### 14.0 ★ picks applied (2026-11-12, later)

You: "Add all the recommended picks to the plan and then show me what it looks like within claude". Every ★ in §14.10
(D28–D42) is now **chosen**; the videos already showed them, so they stay as rendered.

| Where | What changed |
|---|---|
| **Figma** (Missions Panel `2062:140`, in the LobbyHUDNewPolished1 copy `2062:38`) | **D31:** the six rows show real mission text instead of the samples (SLIDE 100 TIMES, RUN 1,000 METERS, …): SPLAT 15 ENEMIES ✓, GET 5 HEAD-HIT SPLATS, BOUNCE OFF A JUMP PAD 10 TIMES; WIN 2 TEAM DEATHMATCH ROUNDS ✓, INK 3,000P OF TURF, COMPLETE ALL 3 WEEKLY QUESTS. All at Fredoka Bold 14.4 in a 186 px box (2 lines max), centred in their rows. **D30:** each ring shows the % done (80, 40, 35, 33) and its arc matches. Layer names kept; nothing added or removed. Render: `figma/missions_panel_picks.png` |
| **The plan** | §14.10 reads "★ Chosen"; the build (§14.9) takes these as its spec, switches defaulting to them (`MissionsSize` 1.25, `MissionsPhone` "Drawer", `MissionsHideClaimed` false, `MissionsRemember` true) |
| **Still open elsewhere in this plan** | D6 (a button for a new bundle) and D26 (the Matching Bar's card art and character) have no ★: they are your call. D25 and D27 were built on 11-02 |

### 14.1 Videos

Same engine rules as the rest of this plan: your exported Figma layers, Roblox's FredokaOne, the real lobby capture. The
lobby around the panel is today's LIVE lobby (PLAY ×1.55, bar ×1.25, coins ×0.8, players list ×1.3, gear + status line),
measured from the 11-06 Edit preview.

| Video | What it shows |
|---|---|
| `missions.mp4` (30 s) | The lobby opens and the panel with it (M18) → the top-3 rule → progress since your last look (M21) → BOUNCE OFF A JUMP PAD finishes (M22) and moves up (M23) → GET 20 ASSISTS takes a WEEKLY spot (M23) → your arrow: ◀ tucks it away, ▶ brings it back (M26) → VIEW ALL MISSIONS: hover, click splat, menu wipe → the Missions page → Back (M19) → PLAY: it leaves with the HUD (M20) |
| `missions_halfspeed.mp4` (60 s) | The same at half speed, to study the motion |
| `missions_top3.mp4` (16.2 s) | Every daily and weekly mission ranked beside the panel: DEAL 2,500 DAMAGE jumps to 92 % and takes a spot, GET 5 HEAD-HIT SPLATS finishes and stays on top, then the daily reset (M24) |
| `missions_devices.mp4` (23.6 s) | PC 16:9, ultrawide 21:9, tablet 4:3 (44 pt touch area), phone (starts tucked away, your ▶ opens the drawer ×1.75, a tap outside closes it), console / TV (safe area, D-pad ◀ from PLAY to VIEW ALL, A; ▲ to the arrow, A tucks it away and brings it back) |

The first round (before the arrow) is kept in `videos/v5_missions_before_arrow/` and `page/stills/missions/v5_before_arrow/`.

Stills: `page/stills/missions/`. Check against Figma (`checks/missions_figma_vs_preview.jpg`): the panel at MissionsSize 1
lands on your frame's pixels; FredokaOne is about 5 % wider than Figma's Fredoka Bold, so its sizes are 0.95 × Figma's
(rows 13.7, headers 23.5, VIEW ALL 21.8).

### 14.2 Your earlier picks this keeps

- **Calm at rest** (10-12, "At rest only SPAWN moves"; PLAY now): the panel never moves on its own. Motion comes only from
  the opening, a change in your missions, the reset, or you.
- **Splats at a bar's LEFT end, only on a click, in the button's own colour** (11-04): VIEW ALL's splat is #F25A7A at its
  left end, on click only (E17).
- **Figma's colours on hover** (11-06, PLAY): VIEW ALL keeps its pink when hovered; it lifts and grows instead.
- **No red notification bubbles** (11-05, `Badges = false`): a finished but unclaimed mission gets no badge (D41).
- **The menu wipe at 3×** (wipe-speed) for VIEW ALL, like every other menu.
- **The 10-12 sizes, BottomDrop 18, the coins ×0.8, TV ×1.12 + safe area, 44 pt touch areas**: the panel is sized and
  placed against them.
- **The players list's ▶ (D8)**: your Missions arrow moves the same way (0.42 s, the arrow rides to the edge and flips),
  and phones start tucked away like the list.

### 14.3 What it shows

- **DAILY** ranks the 6 daily challenges + the special "COMPLETE 3 DAILY CHALLENGES" (7 candidates). **WEEKLY** ranks the
  3 weekly quests + "COMPLETE ALL 3 WEEKLY QUESTS" (4 candidates).
- **The 3 most complete of each show** (your rule 1, ★ D28): ranked by % done. Finished missions come first (unclaimed
  before claimed); ties go to the one with the fewest left to do, then the Missions page's order (★ D29).
- **A row:** the tag strip (DAILY / WEEK), the mission's own text in capitals (2 lines, then "…"; ★ D31), and a ring that
  shows the % done with the number in it (★ D30). A finished row is your full-colour row: cyan #3FE0DC (DAILY) or purple
  #C952F8 (WEEKLY), dark text, the stripe and the ✓.
- **VIEW ALL MISSIONS** opens the full Missions page, the screen PASS opens today (PassScreen, Version Missions), on its
  CHALLENGES tab (★ D34). The rows are not buttons (★ D33).
- **Your arrow** (`[Arrow]` `2079:337`, a white rounded ◀ with a soft shadow, 7 px right of the DAILY header): ◀ tucks the
  panel off the left edge and leaves the arrow at the edge as ▶; ▶ brings it back (M26). Your choice is remembered
  (★ D42).

The sample player in the videos is the one on the Missions page still (so the page matches the panel):

| DAILY candidate | Done | Shown | WEEKLY candidate | Done | Shown |
|---|---|---|---|---|---|
| SPLAT 15 ENEMIES | 15 / 15 ✓ | 1st | WIN 2 TEAM DEATHMATCH ROUNDS | 2 / 2 ✓ | 1st |
| GET 5 HEAD-HIT SPLATS | 4 / 5 (80 %) | 2nd | INK 3,000P OF TURF | 1,050 / 3,000 (35 %) | 2nd |
| BOUNCE OFF A JUMP PAD 10 TIMES | 4 / 10 (40 %) | 3rd | COMPLETE ALL 3 WEEKLY QUESTS | 1 / 3 (33 %) | 3rd |
| EARN 500 COINS FROM ROUNDS | 120 / 500 (24 %) | — | GET 20 ASSISTS | 3 / 20 (15 %) | — |
| INK 1,000P OF TURF | 135 / 1,000 (13 %) | — | | | |
| DEAL 2,500 DAMAGE | 63 / 2,500 (2 %) | — | | | |
| COMPLETE 3 DAILY CHALLENGES | 0 / 3 | — | | | |

### 14.4 The Roblox look

```
LobbyScreen.Screen.Missions            Frame, anchor (0, 0.5) at the safe area's left edge, aspect 300 : 448, UIScale = MissionsSize
  Backing                              ImageLabel: your #1A1822 shape + drop shadow (r 7.7, y 3.8, 45 %)
  Daily / Weekly
    Header                             ImageLabel (white box + notches) + Title TextLabel (FredokaOne, #141418)
    Row1..Row3                         from one Row template (below), placed in Figma's slots
  ViewAll                              ImageButton: the pink bar + notch; Label (FredokaOne, white); Splat (under the bar); Shine
  (Backing, Daily, Weekly, ViewAll sit in a Body frame that slides away; the arrow moves on its own)
  Arrow                                ImageButton: your white ◀ (rotates 180° to ▶), its shadow a separate ImageLabel that
                                       doesn't turn; touch area ≥ 44 pt

Row (Frame, ClipsDescendants)
  Bg      Frame + UIGradient #34373A → #262829 (top → bottom)
  Strip   Frame #1E2022, 19 px; Tag TextLabel "DAILY" / "WEEK" rotated -90°, #AAA4AB
  Text    TextLabel FredokaOne white, TextWrapped, 2 lines, TextTruncate AtEnd
  Ring    Disc (#18191B, 30 px, shadow) + Arc (two half-ring images + UIGradient = the fill) + Count (TextLabel)
  Flood   Frame (ClipsDescendants) in the section colour, holding a dark copy of Strip / Tag / Text
  Stripe  ImageLabel (your parallelogram)       Check  ImageLabel (your ✓) + UIGradient transparency sweep
```

| Part | Figma | Roblox colour / size |
|---|---|---|
| Daily done row / strip / ✓ | #3FE0DC / #1D8E8C 45 % / #8CF6F6 | #3FE0DC / #30BBB8 / your ✓ picture |
| Weekly done row / strip / ✓ | #C952F8 / #8A26B8 45 % / #E9A2FF | #C952F8 / #AC3EDB / your ✓ picture |
| Rings | #3FE0DC (daily), #A354C1 (weekly), inner radius 0.78 | the same, 3.3 px ring on a 30 px disc |
| Text | Fredoka Bold 14.4 (rows), 24.7 (headers), 23.3 (VIEW ALL) | FredokaOne 13.7, 23.5, 21.8 |

### 14.5 Where each part's data comes from

| Part | Live source | Status |
|---|---|---|
| DAILY rows | `ProfileView.Missions.Daily` (Slot, Id, Title, Progress, Target, Done, Claimed), the same rows the Missions page lists | ✅ live |
| COMPLETE 3 DAILY CHALLENGES / COMPLETE ALL 3 WEEKLY QUESTS | `Missions.Special` (Daily3, Weekly3) | ✅ live |
| WEEKLY rows | the 3 weekly quests (QuestService; the TAB quest panel's data) | ✅ live (they pay on completion, so "claimed" doesn't apply) |
| The order | new pure function `MissionsPanel.top(list, 3)` | 🆕 small client work |
| The ring % | Progress ÷ Target | 🆕 client |
| Progress since your last look | the values the panel last drew, kept for the session | 🆕 client |
| VIEW ALL | the PASS tab's route (LobbyFlow "Pass" → PassScreen Version Missions), asked for the CHALLENGES tab | ✅ route live, 🆕 the tab argument |

### 14.6 Motion: M18–M26

At rest nothing moves. Times are seconds; the numbers are the videos' (`MP.M` in `preview/missions.js`).

**M18 Opening** (inside the lobby's opening M1, about 1.4 s; the first lobby of a session):

| t | Part | Motion |
|---|---|---|
| +0.55 | panel | slides in from 380 px left, 0.30 s Quart Out; fades in 0.12 s |
| +0.67 / +0.775 | DAILY / WEEKLY header | stamps ×1.12 → 1, 0.16 s Back Out |
| +0.73, +0.765, +0.80 | daily rows | drop 10 px and fade in, 0.16 s Cubic Out, 35 ms apart |
| +0.835, +0.87, +0.905 | weekly rows | the same |
| +0.94 | VIEW ALL MISSIONS | drops in like a row |
| row +0.10 | its ring | fills 0 → its %, 0.40 s Cubic Out; the number counts up |
| row +0.16 | a finished row | lands already coloured; the stripe slides in from the right (0.20 s Cubic Out), the ✓ draws left → right (0.22 s, from +0.08) |

**M19 Back from a menu:** the panel pops ×0.15 → 1 in 0.26 s Back Out and fades in 0.10 s, like the rest of the HUD. Rows
come back as they were (no refill unless something changed: then M21 / M22).

**M20 Exit** (PLAY, a menu tab, VIEW ALL, deploy): slides 380 px left, 0.22 s Cubic In, fading out over the last 0.12 s.

**M21 Progress since your last look** (★ D36): the ring tweens from the % you last saw to now, 0.45 s Cubic Out; a white
glow on the ring fades over 0.30 s and the number pops ×1.2 → 1 (0.20 s). Then M23 if the order changed.

**M22 A mission finishes** (about 1.25 s):

| t | Motion |
|---|---|
| +0.00 | the ring fills to 100 %, 0.30 s Cubic InOut |
| +0.30 | the ring pops out: ×1 → 1.25 and fades, 0.15 s |
| +0.40 | the colour floods left → right, 0.30 s Cubic InOut; the text and tag turn dark exactly where the edge passes (E14) |
| +0.62 | the stripe slides in from the right, 0.22 s Cubic Out |
| +0.74 | the ✓ draws left → right, 0.25 s Cubic Out (E15) |
| +0.95 | the row punches ×1.04 → 1 (0.20 s) and splashes ink in its colour (E16) |
| +1.25 | M23 if the order changed |

**M23 The top 3 change:** rows glide to their new slot, 0.38 s Cubic Out. A row that drops out slides 40 px left and fades
(0.22 s Cubic In); the one that takes its place drops in 0.18 s later like an M18 row, its ring filling from 0.

**M24 The reset** (★ D39; daily at the daily reset, weekly at the weekly one): the section's rows dry (fade + shrink to
×0.9, 0.22 s Cubic In, 40 ms apart); at +0.40 its header stamps and the new rows drop in (35 ms apart) with empty rings.

**M25 VIEW ALL MISSIONS:**
- Hover / pad focus: lifts 2 px and grows ×1.04 (0.18 s in, 0.16 s out, Cubic Out); one white shine (28 %) crosses it in
  0.35 s (E18). The pink stays (★ D35).
- Press: ×0.93 → 1.06 → 1 in 0.26 s (PLAY's pop) and the splat at its left end (E17).
- Then the menu open wipe (lime, 3×: covers in 0.21 s, holds 0.12 s, the hole opens in 0.32 s), the HUD leaves under the
  ink (M20) and the Missions page is there when the hole opens. Back closes the page and the HUD pops back (M19).

**M26 Your arrow** (11-12, later; the same feel as the players list's ▶, D8):

| Moment | Motion |
|---|---|
| Hover / pad focus | the arrow grows ×1.12 (0.12 s Cubic Out) |
| ◀ pressed | it pops 0.93 → 1.06 → 1 (0.26 s); the panel slides 380 px off the left edge, 0.42 s Cubic InOut; the arrow rides to 10 px from the edge and turns into ▶ over the last 45 % (its shadow stays below it) |
| ▶ pressed | the panel slides back, 0.42 s Cubic Out, rows as they were; the arrow returns and turns back into ◀ in the first 45 % |
| While tucked away | progress is not drawn; when it comes back, anything that changed plays M21 / M22 (★ D36) |
| Lobby opening / quick pop / exit | a tucked-away panel shows only its ▶, which lands, pops and leaves with the HUD (M18–M20) |

No splat on the arrow: it is an icon, like the players list's ▶ (your splat rule is for bars).

**Phone drawer** (★ D37, revised 11-12): phones start tucked away. Your ▶ at the safe edge opens the panel as a ×1.75
drawer over a 45 % dim (M26 timing); ◀, a tap outside or Back closes it. **Pad focus ring:** lime 4 px, ×1.15 → 1 in
0.12 s.
**Reduced motion:** ignored game-wide (M17). If it is ever switched on: no slide, drop, flood or glide; rings set at once.

### 14.7 Effects: E13–E19

| # | Effect | Where | Roblox |
|---|---|---|---|
| E13 | Ring fill + count-up | every ring | two half-ring ImageLabels with a rotating UIGradient (or a 60-frame sprite) + the Count TextLabel |
| E14 | Colour flood with a dark text copy | a finishing row | the Flood frame (ClipsDescendants) grows left → right; the dark copy inside stays put, so the colour change follows the edge |
| E15 | ✓ draw | finished rows | UIGradient Transparency on the ✓, Offset X −1 → 1 |
| E16 | Ink burst in the row's colour | the ✓, on finishing | today's LobbyInkFx: a 40 px ring + 8 drops |
| E17 | Click splat at VIEW ALL's left end, #F25A7A, click only | VIEW ALL | InkSplat Dot land, under the bar; dries after 0.9 s if no menu opens |
| E18 | One shine pass on hover | VIEW ALL | UiFx.Shine, one pass (not looping: calm at rest) |
| E19 | Progress glow + number pop | a ring that moved | UIStroke transparency + a UIScale on the Count |

### 14.8 Scaling: every screen

The rule: anchored to the safe area's left edge, centred on its middle, never under Roblox's buttons and never within
24 px of the coins (pushed up first, shrunk only if the screen is too short).

| Screen | Panel | Where | Notes |
|---|---|---|---|
| PC 16:9 (1920 × 1080) | 375 × 560 px (MissionsSize 1.25) | left + 45 px, y 260–820 | 129 px above the coins, 389 px left of PLAY |
| Ultrawide 21:9 | the same (scale = height ÷ 1080) | left-centre | the corners spread, the panel keeps its size |
| Tablet 4:3 (1024 × 768 pt) | 200 × 299 pt | inline, left-centre | text ≈ 9 pt; VIEW ALL's touch area padded to 44 pt |
| Phone 19.5:9 (844 × 390 pt) | drawer 190 × 283 pt (×1.75) | starts tucked away: your ▶ at the safe edge, level with where the DAILY header sits (13 × 18 pt drawn, 44 pt touch); the drawer slides inside a clip that starts at the safe edge | inline it would be 108 × 162 pt with 6.5 pt text (★ D37) |
| Console / TV (1920 × 1080) | ×1.12: 420 × 627 px | in the 90 % safe area, pushed up to y 191–818 to stay clear of the coins | D-pad ◀ from PLAY (or LOADOUT) → VIEW ALL; from it ▶ PLAY, ▼ the coins' +, ▲ the arrow; A presses (★ D38). Tucked away, ◀ from PLAY reaches the arrow |

### 14.9 Building it (when you say go)

- **B13 Template.** Import `2062:140` with figma-roblox-ui-import (HUD mode) into a copy of the live lobby,
  `Drafts.LobbyScreen_PolishedMissions`, as `Screen.Missions`: one Row template, 6 slots, the art uploaded (backing, 2
  headers, 2 stripes, 2 ✓, the VIEW ALL bar, the half-ring pictures). Anchors 0.5 inside, the section left-centre.
- **B14 Model.** `MissionsPanel` (pure): `top(list, n)`, the %, the tie rules, and the diff between what was drawn and the
  new data (which rows fill, finish, move, leave, arrive). Specs with a property loop (never more than 3, always the 3
  highest %, finished first, stable on ties).
- **B15 Binder.** HudPolished gets the Missions section (MissionsSize, TV ×1.12, the coins cap, the phone drawer and tab),
  `Motion.Missions` = §14.6 as data, the data from ProfileView (dailies, specials, weekly quests) with refresh on change,
  VIEW ALL → the PASS route with the CHALLENGES tab, the arrow (M26) with its saved state, the pad graph links.
- **B16 Prove it.** Specs on a clone, the Edit preview at 11 sizes, the swap (`swap_missions.lua`; rollback
  `MissionsEnabled = false` or the parked PLAY lobby), Lobby + UIKit suites, a playtest (PC, phone emulator, pad).
- **Switches:** `MissionsEnabled` (rollback), `MissionsSize` (1.25), `MissionsPhone` ("Drawer" / "Hidden"),
  `MissionsHideClaimed` (false, D28), `MissionsCount` (3), `MissionsRemember` (true, D42).

### 14.10 Decisions (★ chosen on 2026-11-12; the videos show them)

| # | Question | ★ Chosen | Other options (each a switch away) |
|---|---|---|---|
| **D28** | Which 3 show | The 3 highest % of each section; finished first (unclaimed before claimed) | claimed ones step aside so the in-progress ones show (`MissionsHideClaimed`) |
| **D29** | Ties | the fewest left to do, then the page's order | the page's order only |
| **D30** | The number in the ring | the % done (always fits, matches the ring) | the amount done (135, 2.3K) |
| **D31** | The text | each mission's real text in capitals, 2 lines, then "…" (your frame's "SLIDE 100 TIMES", "DEFEAT THE CHRONOS BOSS…" are samples) | one line, shrunk to fit |
| **D32** | Size | MissionsSize 1.25, like the bar / party (1.25) and the players list (1.3) you picked on 10-12 | 1 = your frame's size (300 × 448) |
| **D33** | Rows tappable | no: only VIEW ALL opens the page (one target, calm) | a row opens the page at that mission |
| **D34** | Where VIEW ALL goes | the Missions page (the PASS screen) on CHALLENGES, with the menu wipe | its REWARDS tab |
| **D35** | VIEW ALL on hover | your pink stays; it lifts, grows and one shine passes | it brightens |
| **D36** | Progress since your last look | rings fill from what you saw (this session) to now; finishes play M22 on the next lobby | always fill from 0 |
| **D37** | Phone (revised 11-12: your arrow replaced my MISSIONS tab) | starts tucked away; your ▶ opens the drawer ×1.75 over a dim | the labelled MISSIONS tab · inline at the phone size (6.5 pt text) · hidden (PASS only) |
| **D38** | Gamepad | D-pad ◀ from PLAY or LOADOUT reaches VIEW ALL, ▲ from it the arrow | a pad button (Y) opens Missions |
| **D39** | A reset while you're in the lobby | M24 plays at the reset | the new rows appear on the next lobby opening |
| **D40** | Roblox's chat window (opens top-left over the panel's top) | leave it: chat draws on top while open and fades when idle | the panel moves down while the chat window is open |
| **D41** | Finished but unclaimed | no extra marker (calm; no red bubbles since 11-05) | a small CLAIM! tag on the row |
| **D42** | Does a tucked-away panel stay tucked away | yes: remembered with your settings, so it stays closed next time (`MissionsRemember`) | it opens again in every new server |

### 14.11 Risks and notes

- **Not seen in the game:** the panel comes from Figma and the preview engine; the lobby around it is the 11-06 layout.
- **The chat window** (D40) covers the panel's top while it is open.
- **Weekly quests** pay on completion, so they are never "claimed"; only dailies can be finished-but-unclaimed.
- **The LOADOUT glow** in the videos is your frame's lit state; the live lobby lights a tab only on hover.
- **Long names:** 2 lines then "…" (TextTruncate AtEnd; see the Update List "…" lesson).

### 14.12 Files

| Path | What it is |
|---|---|
| `preview/missions.js`, `missions_demos.js`, `missions.css`, `record_missions.html` | the Missions engine and its three demos (+ `mcheck`, the Figma check) |
| `preview/art/missions/` | the panel art, the live HUD layers it sits among, the Missions page still; `arrow_figma.svg` = your [Arrow] |
| `tools/render_missions.sh` | renders the four videos (ports 9331 videos / 9332 stills) |
| `figma/missions_frame*.png`, `figma/missions_panel_arrow.png` | Figma's render of the copy frame; the panel with your arrow |
| `checks/missions_figma_vs_preview.jpg` | Figma (left) vs the preview (right) |
| `page/stills/missions/` | stills for the plan page |

## 15. The new lobby (added 2026-11-18; BUILT + LIVE in WIP 2026-11-18, seen on screen 11-19: build/newlobby/CHANGES.md)

You (Figma screenshot of the NewInkShot page): "Redesign the HUD matching the new lobby design (See Image)", then (asked
what to change) "Lobby HUD in the game", then "Show me the new plan within Claude with the new rendered videos".

**Figma:** "LobbyHUDNewPolished1 copy" `2214:2094` on the **NewInkShot** page (1920 × 1080). It is the live lobby's frame
`1256:83` with your new parts: **Quest Progress** `2336:38` (it replaces the Missions Panel), the green **PLAY**
(`2336:78`, named "Unequip Button"), the **Coin Counter** `2368:245` and **Gem Counter** `2356:223`, and **Luckiest Guy**
text on the bar labels, the Matching Bar, the leaderboard and the Settings tip. The two party squares beside PLAY are
gone from the frame (Q-D3), and a "Gem Counter · Purple Crystal" variant is hidden (not used). Art exported 2× on a TEMP
page with a transparent background (deleted; lock taken and released) to `build/newlobby/art/final/` and
`preview/art/newlobby/`; the coin and gem icons are the same pictures as today's (same Figma image hashes).

### 15.0 Every lobby text in Luckiest Guy (added 2026-11-18, later)

You: "Change the fonts within the Lobby to be "Luckiest Guy"" (after "Build it"; Studio was still closed, so this round is
the plan, your Figma frame and the build list). **Q-D6 is now yours: every text in the lobby is Luckiest Guy.**

| Where | What changed |
|---|---|
| **Figma** (`2214:2094`, lock taken + released) | the last 10 texts that weren't Luckiest Guy: the Server Status line (Region "Los Angeles", Ping "62ms", FPS "60 FPS", Version "Version 0.41", Montserrat ExtraBold → Luckiest Guy, same sizes and colours, the row right-aligned at its old right edge 1840.7 with your gaps), the top bar's "X" and its 5 name tips ("Settings" ×4, "Update List"; Fredoka Bold → Luckiest Guy). Layer names unchanged |
| **Each text keeps its own case** (★ Q-D12) | your frame types "Get 15 wins", "LiamBorn", "Matching...", "Los Angeles": Luckiest Guy draws lowercase as small capitals, so the preview and the build keep each text's case instead of forcing capitals (the Missions Panel's D31 "in capitals" was for FredokaOne) |
| **The preview** | the status line, the leaderboard names, the Matching Bar's status and the quest rows in Luckiest Guy with their own case; videos re-rendered (the first round is in `videos/v6_newlobby_before_all_luckiest/`, its stills in `page/stills_before_all_luckiest/`) |
| **The build** (§15.9) | one switch on the lobby, gui `TextFont = "Luckiest"`: HudPolished (the five tab labels, "+250", the party-leader bubble, the "Soon!" bubbles in the lobby), HudCorner (the status line with Luckiest Guy widths, the top bar's name tips, the X, the leaderboard rows), HudQuests (already), and the same switch on `MatchmakingScreen` for the Matching Bar (its sizes become Figma's 60 / 30 / 40: no FredokaOne factor) |

### 15.1 Videos

Same engine rules as the rest of this plan: your exported Figma layers, Roblox's own Luckiest Guy font file, the real
lobby capture. The lobby keeps today's live switches (bar ×1.25 with BottomDrop 18, coins ×0.8, players list ×1.3, gear
+ status line, nothing lit at rest, tabs at full strength).

| Video | What it shows |
|---|---|
| `newlobby.mp4` (33 s) | The lobby opens (Q1) → which 3 quests show → hover a row → progress (Q4) → a quest finishes (Q5) → the closest move up (Q6) → the green PLAY: hover, click → SELECT A MODE → searching: your Matching Bar in Luckiest Guy → ✖ cancels → coins +250 → a quest row opens the Missions page → Back |
| `newlobby_halfspeed.mp4` (66 s) | The same at half speed, to study the motion |
| `newlobby_quests.mp4` (21 s) | The rows up close (×1.75): the top-3 rule, progress that changes a row (Q4 → Q6), a new day (Q7), a long quest shrinking to one line then "…", a click |
| `newlobby_devices.mp4` (26 s) | PC 16:9, ultrawide 21:9, tablet 4:3 (44 pt touch areas), phone 844 × 390 (44 pt rows), console / TV (safe area; D-pad ◀ from PLAY to the bottom row, ▲ ▼ along the rows, A opens, ▼ to the coins' +, ▶ back to PLAY) |

Check against Figma (`page/stills/nl_figma_vs_preview.jpg`, `checks/newlobby/cmp_*.jpg`): with every size at 1 the
preview lands on your frame's pixels for the quest rows, PLAY, the bar labels, the coins and the Matching Bar.
Luckiest Guy measures the same in Roblox's font file as in Figma ("1/15" at 16.09 px = 29 px in both), so its sizes are
Figma's (no 0.95 factor as with Fredoka). The only differences are live switches: nothing lit at rest (your frame lights
LOADOUT), the live corner (gear + status line instead of the full top bar).

### 15.2 What changes, part by part

| Part | Today (live) | New (your frame) | In Roblox |
|---|---|---|---|
| Left panel | Missions Panel: DAILY / WEEKLY headers, 3 + 3 rows with rings, VIEW ALL, your ◀ arrow | **Quest Progress**: 3 dark rows with a pink glow (DAILY, DAILY, WEEKLY), the quest text, a cyan bar and "done/goal", a gift icon on the first row's corner; no headers, no VIEW ALL, no arrow | `Screen.Quests` + `LobbyScreen.HudQuests` (new); the Missions Panel lobby is parked for rollback |
| PLAY | white ticket border, #141418 fill, FredokaOne "PLAY" | **green**: rim #04FF98 → #3BFFE4, plate #11D386 → #29D2B2 (both slanted), "PLAY" Luckiest Guy 45 white with a 4.5 px #058A62 outline | `SpawnBtn.Body` { `Border` = the rim picture, `Fill` = the plate picture + `ShineMask` }, `Title` Luckiest Guy + UIStroke |
| Coins / gems | dark holders, Fredoka numbers, round + | **dark slanted pills** #00051A, Luckiest Guy 34.9 amounts, **gold / blue slanted + buttons**; the icons as today, both rows 42 px higher | `Currency.Coins` / `.Gems` rebuilt with the same part names (Icon, Counter, AddBtn + ShineMask) |
| Bar labels | FredokaOne (D4) | **Luckiest Guy** 18.6 on all five | gui `LabelFont = "Luckiest"` |
| Matching Bar | FredokaOne "1v1", "Matching...", "0:45", the X picture | **Luckiest Guy** (1v1 keeps its 52 % black + 5 px white outline), the ✖ is Luckiest Guy's "X" with a dark shadow | `MatchmakingScreen` text fonts (template) |
| Leaderboard, Settings tip | FredokaOne | **Luckiest Guy** | the template's name / wins labels and the tip label |
| Status line (region, ping, FPS, version) | Montserrat ExtraBold | **Luckiest Guy** (11-18, your ask), right-aligned as before | HudCorner's status labels + Luckiest Guy widths |
| Party squares (headshot, +) | right of PLAY | not in the frame | kept, moved right of the bigger PLAY (★ Q-D3) |

### 15.3 Your earlier picks this keeps (and what your frame reverses)

- **Sizes:** HotbarSize 1.25, CurrencyScale 0.8 (★ Q-D5), PlayersSize 1.3, TopBarSize 1.75, StatusSize 1.25, BottomDrop 18,
  LitRest None, DimTabs false, badges off. The new PLAY takes SpawnSize **1.25** = the bar's scale (★ Q-D4: your frame's
  PLAY is 313 × 95, so today's 1.55 would make it 485 × 147).
- **The 3 closest quests** (D28 / D29, the Missions Panel's rule): finished first (unclaimed before claimed), then %, fewest
  left, the page's order. The new frame has 3 rows (DAILY, DAILY, WEEKLY), so it shows the 2 closest dailies + the closest
  weekly (★ Q-D1).
- **Splats at a button's LEFT end, only on a click, in its own colour** (11-04): a quest row's splat is its glow pink
  #FF4FA3 at its left end, on click only.
- **Figma's colours on hover** (11-06): rows, PLAY and the + buttons keep your colours; they lift, grow and shine instead.
- **Calm at rest:** the rows never move on their own; PLAY keeps today's breath and shine (live since 11-06).
- **QuestsSize 1.25** follows MissionsSize 1.25 (D32).
- **Reversed by your frame (2026-11-18, your design):** the Missions Panel (11-12) → Quest Progress; the white PLAY (11-06)
  → the green PLAY; FredokaOne labels (D4, 10-12) → Luckiest Guy. Each is a template swap (rollback below), not a code revert.

### 15.4 The Roblox look

```
StarterGui.UI.LobbyScreen (the new template: Drafts.LobbyScreen_NewLobby, then live)
  Screen.Quests            (ZIndex 8, LayoutDecor; Panel parts in design px, sized by Panel.Scale)
    Panel  372 × 342 = Figma (14, 382)-(386, 724): Scale (UIScale), Rows, Gift (+ Pose), Fx, Hits (runtime: 3 slot buttons)
    Templates.Row (hidden)  315.84 × 85.44: Pose, Splat (behind), Card (the glow picture), Shine (+ Band), Flash, Tag (-90°),
                            Text, Track { Fill (UIGradient #E3FDFF → #7BE7F2) }, Count (+ Pose)
  SpawnBtn                 box = the rim 804-1117.44 × 833-927.56, Pivot (960.72, 927.56)
    Body { Border = play_rim, Fill = play_plate (@ShineMask = play_plate_mask) }, Title { Text "PLAY" + UIStroke }, Keycap
  Party                    moved: squares at 1132.44 / 1188.44, centred on PLAY (y 855-905)
  Currency { Coins, Gems } { Pill, Icon, Counter (Luckiest Guy), AddBtn (@ShineMask = plus_mask) }
  (Hotbar / Players / TopBar / Status as today, fonts → Luckiest Guy)
gui attributes: SpawnSize 1.25, SpawnDesign "PlayGreen", LabelFont "Luckiest", QuestsSize 1.25, QuestsPhoneSize 1.45
```

Art (2×, in `build/newlobby/art/final/`): quest_card (744 × 283, the card with its pink glow), quest_shape_mask,
quest_body_mask, gift_icon, play_rim, play_plate, play_plate_mask, play_rim_mask, pill, coin_plus, gem_plus, plus_mask.

### 15.5 Where the rows' data comes from

The same as the Missions Panel: `MissionsController:GetView()` (6 dailies + COMPLETE 3 DAILY CHALLENGES) and
`QuestController:GetQuests()` (3 weekly quests + COMPLETE ALL 3 WEEKLY QUESTS). Text = the quest's own, in capitals;
count = done / goal (12.5K above 10,000); bar = % done; a finished weekly is paid at once (never "claimed").

### 15.6 Motion

| # | When | What moves (numbers = the videos = `HudQuests.Motion`) |
|---|---|---|
| Q1 | the lobby opens | after the bar (0.55 s) the panel slides in from −400 px (0.30 s Quart Out); rows drop in 35 ms apart (0.16 s: ×0.85 → 1, 10 px down); each bar fills from what you last saw (0.40 s Cubic Out, +0.10 s); the gift pops (0.24 s Back Out) |
| Q2 | back from a menu | the panel pops ×0.15 → 1 (0.26 s Back Out), rows as they were |
| Q3 | PLAY / a match | it slides out −400 px (0.22 s Cubic In) |
| Q4 | progress while you watch | the bar grows (0.45 s Cubic Out), the count pops ×1.2 → 1 (0.20 s), a soft white flash (0.30 s) |
| Q5 | a quest is done | the bar fills (0.30 s), the row flashes white 45 % (0.40 s) and punches ×1.04 → 1 (0.20 s), 8 cyan drops from the bar's end, the gift wiggles ±8° (0.45 s) |
| Q6 | the 3 change | rows glide to their new slot (0.38 s Cubic Out); one that drops out slides 40 px left and shrinks (0.22 s); a new one drops in (+0.18 s) and fills |
| Q7 | a new day | the daily rows dry (0.22 s, 40 ms apart); the new dailies drop in empty (+0.40 s); the weekly glides to its slot |
| — | hover / pad focus on a row | up 2 px, ×1.03 (0.18 s in / 0.16 s out), one white shine pass through the row's own shape (0.35 s, 40 %) |
| — | click a row | the press pop 0.93 → 1.06 → 1 (0.26 s), the pink splat at its left end (pops 1.15 → 1, holds 0.9 s, dries 0.4 s), the menu wipe → the Missions page on CHALLENGES |
| — | the green PLAY | today's PLAY motion: lands with the bar (×1.2 → 1 Back Out), hover up 4 px ×1.06, the press pop, a breath +1.2 % every 2.2 s, one shine pass (0.8 s, 28 %) every 2 s through the plate's own shape; the press ring + drops in its own green #04FF98 (★ Q-D7) |
| — | coins / gems | count up 0.6 s + ×1.1 punch, the coin flips twice (0.7 s), "+250" rises 30 px (1.3 s); the + buttons shine through their own shape every 8 s (gems 4 s after coins) |
| — | Matching Bar | today's B1-B12 unchanged; only the text is Luckiest Guy (MATCHING + 1-3 dots, the clock m:ss with a ×1.12 punch each second) |

### 15.7 Effects

| # | Effect | Roblox |
|---|---|---|
| E20 | a row's shine pass | `Templates.Row.Shine`: the white shape mask + a UIGradient `Band` moved by its Offset |
| E21 | a finish: the flash + 8 cyan drops | `Flash` (the shape mask, ImageTransparency 1 → 0.55 → 1) + runtime drops in `Panel.Fx` |
| E22 | the click splat | `Splat` (InkSplat.Art.Splats[1], #FF4FA3, −18°) behind the card at its left end |
| E23 | PLAY's shine inside the slant | HudPolished's band through `Fill`'s `ShineMask` (the plate's white silhouette) |
| E24 | the + buttons' shine | the same band through `AddBtn`'s `ShineMask` (already supported) |
| E25 | PLAY's press ink in its own green | the press ring + drops recoloured #04FF98 (one colour constant) |

Transparencies are written only on these effects and only between the screen's fades (as the Missions Panel).

### 15.8 Scaling: every screen

| Screen | Quest rows | PLAY | Coins | Notes |
|---|---|---|---|---|
| PC 16:9 1920 × 1080 | 395 × 107 px each (×1.25), x 17-482, y 343-753, 148 px above the coins | 392 × 118 px | ×0.8 | |
| Ultrawide 21:9 | the same sizes (scale = height ÷ 1080), left edge | the same | the same | the corners spread |
| Tablet 4:3 1024 × 768 | ×1.25 × 0.71: rows 76 pt tall | 279 × 84 pt | ×0.8 | every touch area ≥ 44 pt |
| Phone 844 × 390 | ×1.45 × 0.36 (QuestsPhoneSize): rows 45 pt (≥ 44 pt), the block 98-270 pt, 8 pt above the coins | ×1.5 (touch) | ×1.12 | Roblox's buttons stay clear (64 pt band) |
| Console / TV | ×1.25 × 1.12 inside the 90 % title-safe area | ×1.12 | ×0.8 × 1.12 | D-pad graph below |

**Gamepad:** D-pad ◀ from PLAY reaches the bottom row; ▲ / ▼ move along the rows (the focus ring is the row's outline);
A opens the Missions page; ▼ from the bottom row reaches the coins' +; ▶ from any row returns to PLAY.

### 15.9 Building it (prepared on 2026-11-18 while Studio was closed; BUILT the same night, record build/newlobby/CHANGES.md)

Ready in `build/newlobby/`: `code/HudQuests.lua` (the binder, same interface as HudMissions), `code/HudPolished.lua`
(6 edits: hosts HudQuests when the template has `Screen.Quests`, LabelFont "Luckiest", PLAY's masked shine; 117133 →
118487 bytes against the live 11-13 copy), `code/specs/LobbyHudQuests.spec.lua` (pick rule + property loop vs
HudMissions.top, counts, bar, text fit, template, Q1 / Q4-Q7, hover / click, pad, every screen, rollback, Destroy),
`swap_newlobby.lua` / `rollback_newlobby.lua` (DRY by default), `tools/dump_live.lua`, `tools/hud_edits.py`. Still to do in
Studio: upload the 12 pictures, build `Drafts.LobbyScreen_NewLobby` from the live lobby, push the code with checksums,
the fonts (gui `TextFont = "Luckiest"`: HudPolished, HudCorner, the lobby's Soon! bubbles, MatchmakingScreen; Luckiest Guy advances in `build/newlobby/tools/luckiest_advances.txt`), the specs + the Lobby / UIKit / Settings suites, the swap, an on-screen
playtest. Rollback: `rollback_newlobby.lua` puts the white PLAY + Missions Panel lobby back (no code change).

### 15.10 Decisions (★ recommended; the videos show the ★)

| # | Question | ★ Recommended | Other choices |
|---|---|---|---|
| **Q-D1** | Which 3 quests | the 2 closest dailies + the closest weekly (your frame's DAILY, DAILY, WEEKLY), by the Missions Panel's rule (D28 / D29) | the 3 closest of any kind · hide finished-and-paid ones |
| **Q-D2** | What a row does | a click opens the Missions page (no VIEW ALL in the new frame) | rows do nothing (PASS opens the page) |
| **Q-D3** | The party squares (not in your frame) | keep them, right of the bigger PLAY: they are the only way into the Party screen you built on 11-17 | remove them as in your frame (the Party screen then has no entry in the lobby) |
| **Q-D4** | PLAY's size | SpawnSize 1.25 = the bar's scale (your frame's proportions; 392 × 118 px at 1080p) | 1.55 (today's) · 1 (Figma's 313 × 95) |
| **Q-D5** | Coins / gems size | keep CurrencyScale 0.8 (your 11-02 pick; the new counters are the same width as the old ones) | 1 (your frame's size) |
| **Q-D6** | Fonts | **yours (11-18): every lobby text in Luckiest Guy**, the status line and the top bar's tips included | — |
| **Q-D7** | PLAY's press ink | its own green #04FF98 (your button-colour rule) | today's lime |
| **Q-D8** | The gift icon ("placeholder" in your frame) | keep it as decoration: it pops in with the rows and wiggles when a quest is done | hide it until real art |
| **Q-D9** | The Missions Panel's saved ◀ / ▶ setting | leave it (unused; the panel is parked for rollback) | delete it |
| **Q-D10** | Phone size | QuestsPhoneSize 1.45 (rows just over 44 pt) | 1.75 (the Missions drawer's size; tighter against the coins) |
| **Q-D11** | Long quest text | one line: shrink to 13 px, then "…" | wrap to 2 lines (the row has no room under the text) |
| **Q-D12** | Capitals | each text in its own case, as your frame (Luckiest Guy's lowercase = small capitals: "Get 15 wins") | all capitals (the Missions Panel's D31) |

### 15.11 Risks and notes

- **Built and seen on screen (2026-11-18 / 19):** live in WIP, its specs pass (full suite: one unrelated timing flake), and the PC
  playtest matched your frame. Phone and console layouts are spec-checked only.
- **The Missions Panel goes away** with this frame (your design); its lobby is parked as `Drafts.LobbyScreen_PolishedMissions`.
- **The Matching Bar lives in MatchmakingScreen**, a different screen: its font change is a separate, small template edit.
- **SELECT A MODE and the Missions page** in the videos are stand-ins (the 11-17 plan still and the live page capture).

### 15.12 Files

| Path | What it is |
|---|---|
| `preview/newlobby.js`, `newlobby_demos.js`, `newlobby.css`, `record_newlobby.html` | the new lobby engine and its demos (+ `nlcheck`, the Figma check; `nlrest`, a still at rest) |
| `preview/art/newlobby/` | the new art + the 11-05 bar and Matching Bar pictures |
| `tools/render_newlobby.sh` | renders the four videos (ports 9331 videos / 9332 stills) |
| `checks/newlobby/` | Figma's render, the side-by-side checks, contact sheets |
| `page/stills/nl_*.jpg` | stills for the plan page |
| `build/newlobby/` | the prepared build (code, specs, art, swap / rollback) |

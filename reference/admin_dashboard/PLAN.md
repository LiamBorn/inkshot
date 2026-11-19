# INKSHOT Admin Dashboard: plan

2026-10-14. **BUILT + LIVE in WIP the same day** (all ★ recommendations): record `build/CHANGES.md`. It is based on your Figma frame **AdminPanel** (Splatoon UI › Gameplay HUD,
group `822:2425`, 1920×1080 at 4974, 13171).

"Equipping Frame" in point 1 is read as **this AdminPanel frame**, because the request text matches the Equip frame request.

| | |
|---|---|
| Interactive preview + videos | `preview/` (`python3 preview/build.py`, then open `preview/index.local.html` over a local http.server), published as an Artifact |
| Videos | `videos/admin_{lobby,match,tabs,motion}.mp4`, rendered by `tools/render_videos.sh` (headless Chrome on port 9381 → `tools/mp4`) |
| Figma read-out | `figma/adminpanel_1920.png` (render), `figma/user_screenshot.webp` (your screenshot) |
| Code facts | From the newest local mirror, `reference/weapons_redesign/code/mirror` (2026-10-13). Studio was **not connected** while planning, so re-check every line number against the live place before building. |

---

## 1. What you asked for, and the short answer

| # | You asked | The plan |
|---|---|---|
| 1 | Animate, tween and add effects to the frame | Open and close cascade, hover lift and shine, toggle pop and ring, slider grab, dropdown unfold, server OK and refused flashes, tab page flip, and toasts. Every timing is in §6. The videos show all of them. |
| 2 | Every command works in the match **and** the lobby, plus new commands | Your 6 rows become a **Powers** page with 10 new rows. Four more pages (**Players, Match, Data, Moderation**) hold all 41 commands that exist today. There are **15 new commands** (§5.2). In the lobby, the rows that need a body are armed and start the moment you deploy (§4). |
| 3 | Make sure they all work | A spec for every command, a spec that fails if any dashboard row points at a missing command, and a live test matrix: every row × lobby / match alive / match splatted × me / bot / 2nd player (§8). |
| 4 | Open it from a button on the dashboard (admins only) and with `]` | **Lobby:** a gold Admin badge left of the gear, with `]` under it, like the gear's `K`. **Match:** an `Admin ]` row above `Lobby L`. Both show only when the server marks you `IsAdmin` (UserIds 2353469988, 68666864). `]` is not used anywhere in the game today. |

---

## 2. Your design, part by part

All positions are relative to the 1920×1080 frame. Font: Fredoka Bold. In Roblox this becomes **Fredoka One**, the closest face Roblox ships; the preview uses it too.

| Part | Figma | Size / place | Look |
|---|---|---|---|
| Background | `822:2426` Rectangle | 1920×1080, r 50, 10 px #BFBFBF stroke | The baseplate screenshot. It is the "screen", not part of the UI. |
| Plate (×16) | `Rectangle 9755` vectors in Groups 500–515 | 428×68, r 10. Columns x 519 / 983 (36 px gap). Rows y 87 + 77·n, n = 0–7 | Black linear fill at 80 % |
| Title | TEXT | x +18, y +0, 27 px, white | |
| Subtitle | TEXT | x +18, y +24, 17 px, #9A9A9A | |
| Toggle (`Group 499`) | white pill 85×40 r 5 at x +316, y +14 | red #FF000E square at +8 / +5, green #44FF00 square at +49 / +5, both 30×30 r 5 | Your design doesn't show which side is on. **Plan:** the active square is full colour and the other is dimmed to 25 % and 0.8 scale. |
| Speed bar (`Speedbar`) | track 326×7 at x +18, y +53 | lime gradient fill #DAFA19 → #6AF105 with a 1.5 px white stroke; knob 7×14 white with a black stroke; "1.00x" at x +354, 15 px | |
| Dropdown (`831:2672`) | white 136×40 r 5 at x +265, y +14 | label 15 px black ("Assault Rifles"), ▼ 15×15 at the right | |
| Rows drawn | Infinite Ink, Explosives?, Movement Speed, Auto Aim, Invincibility, Equip Weapon | | **10 plates are empty** (left rows 4–8, right rows 4–8) |

---

## 3. Changes to draw in Figma (C1–C9)

Draw these in a **copy** (for example "AdminPanel v2"). Your frame stays as it is. Each change is in the preview and the videos.

| # | Change | Why |
|---|---|---|
| C1 | **Tab rail:** 5 plates of 100×68 at x 405, aligned with rows 1–5: Powers, Players, Match, Data, Moderation. Each has an icon and a label; the active tab is white with black content. | 41 + 15 commands don't fit in 16 plates. The rail keeps your grid exactly where it is. |
| C2 | **Close plate** at the foot of the rail (x 405, y 626, 100×68) with a `]` keycap. | A Close pill at the top right would sit on the match kill feed (x 1505–1890, y 95–150). |
| C3 | **Toast line** under the grid, centred at y 724: a black 46 px pill with a green ✓ or red ✗ disc. Up to 3 stack downward. | The server's answer to every click ("Infinite Ink on · starts when you deploy", "TestAdmin is an admin · admins can't be kicked"). |
| C4 | **10 new Powers rows** in the empty plates (§5.1). | Your empty plates. |
| C5 | **States board:** toggle on / off; ON row = 6 px green left edge + green tint fading out by 62 % of the width; hover = 2 px white edge; pending = small spinner at the top right; OK = green edge flash; refused = red edge; confirm button armed = red "Sure?" with a 3 s drain bar; dimmed button; dropdown list (white, 250 px, r 8, class headers, gun chips, current = green dot); stepper `− 2:00 +`; text box + Send. | Everything the game switches between. Layer names become the template names on import. |
| C6 | **Pages** Players, Match, Data, Moderation, using the same 16 plates (§5.3). Pages that act on someone get a **Target / Player** row in the top-left plate with a lime inner edge. | All of today's commands, clickable. |
| C7 | **HUD entry points:** the lobby Admin badge (104 px, gold shield + star, droplets like the gear) at (1297, 118) with `]` under it and a red count badge; the match `Admin ]` row at y 405 with a lime "N ON" chip. | Requirement 4. |
| C8 | **Movement Speed range 0.50x–3.00x** in 0.25 steps. The 1.00x knob moves from 45 % of the track to 20 %. | "Lets see how fast you can go". Your knob position would mean a top speed of only ~2x (see D3). |
| C9 | Text: "explode **a view** people" → "a few people". Your other subtitles stay in your voice. | Typo. |

---

## 4. Lobby and match

**Facts that shape this (from the code):**
- In the lobby you have **no character and no combatant**. RotationService holds lobby players out of the world.
- The lobby plate walker (LobbyPlateService / LobbyWalk) is a display puppet that movement checks never see.
- The client tells lobby from match by the Player attribute `Deployed`.

**Rules:**
- **Powers are kept on you, not on your body.** The server stores each power per player for the server session and mirrors it in a Player attribute. The powers survive lobby ↔ match, respawns and new rounds, and end when you leave (D2).
- **In the lobby, body powers are armed.** The toast says "· starts when you deploy". They switch on the moment you deploy.
- **Movement Speed and Super Jump also apply to the lobby walker.** It is cosmetic and not validated, and you see the change right away.
- **Equip Weapon in the lobby** = the gun you will spawn with (today's `weapon` skips lobby players).
- **Quick Actions in the lobby:** Heal and Refill are dimmed and refuse with "needs a round · deploy first". Respawn becomes **Deploy**.
- **Spectate** works from the lobby: watch any player in the round.
- **Match, Data and Moderation pages work from anywhere.** Match acts on the running rotation round.
- **While the panel is open:**
  - The lobby HUD steps aside, as it does for the Shop.
  - In a match, the round keeps playing behind the panel, with a light 20 % dim and no blur.
  - The mouse is freed. You can still walk.
  - Clicks never fire your gun.

| Row | Lobby | Match (alive) | Match (splatted) |
|---|---|---|---|
| Infinite Ink, Invincibility, Explosives?, Auto Aim, One-Shot, Rapid Fire, Big Ink, Infinite Special, Fly | armed → at deploy | now | at respawn |
| Movement Speed, Super Jump | lobby walker now + at deploy | now | at respawn |
| Instant Respawn | armed | next splat | this splat |
| Equip Weapon | your spawn gun | now (swaps your main gun) | at respawn |
| Name Tags, Spectate | now | now | now |
| Quick Actions | Deploy only | Heal / Refill / Respawn | Respawn = respawn now |

---

## 5. Commands

### 5.1 Powers page (you)

| Plate | Row | Control | Command | New? |
|---|---|---|---|---|
| L1 | Infinite Ink | toggle | `infink` | **new** |
| L2 | Movement Speed | slider 0.50–3.00x | `speed` | **new** |
| L3 | Invincibility | toggle | `god` + an on/off argument | changed |
| L4 | Fly | toggle | `fly` + an on/off argument | changed |
| L5 | Super Jump | slider 1.00–4.00x | `jump` | **new** |
| L6 | Rapid Fire | slider 1.00–3.00x | `firerate` | **new** |
| L7 | One-Shot Splats | toggle | `oneshot` | **new** |
| L8 | Instant Respawn | toggle | `fastrespawn` | **new** |
| R1 | Explosives? | toggle | `explosive` | **new** |
| R2 | Auto Aim | toggle | `autoaim` | **new** |
| R3 | Equip Weapon | dropdown, grouped by class | `weapon` + lobby + "until changed" | changed |
| R4 | Infinite Special | toggle | `infspecial` | **new** |
| R5 | Big Ink | toggle | `bigink` | **new** |
| R6 | Name Tags | dropdown Off / Just me / Everyone | `nametags` | existing |
| R7 | Spectate | dropdown Off / players | `spectate` | **new** |
| R8 | Quick Actions | Heal · Refill · Respawn | `heal`, `refill`, `respawn` | existing |

**Equip Weapon list:**
- The class names come from CrosshairConfig: **Assault Rifles** (Ink AK, Ink Burst Rifle), **Shotguns**, **Snipers**, **Pistols** and **Explosives** (Ink RPG).
- "My Loadout" at the top clears the override.
- Only implemented guns are listed. The hidden Roller, Slosher and Splatling stay out until `WeaponService:IsImplemented` says yes, and an SMG appears by itself when one exists.
- WeaponConfig has no class field today. The plan adds an optional `Class` and falls back to the CrosshairConfig map.

### 5.2 New and changed commands (server)

Every power takes `[players = me]` and an explicit `[on | off | toggle]` (sliders take a number). A dashboard click is never ambiguous, and every command still works when typed in the `\` bar.

| # | Command | What it does | Where it hooks in (one place each where possible) |
|---|---|---|---|
| N1 | `infink` | No ink cost, no reloads | `CharacterService:TryConsumeInk` returns true without spending for flagged combatants. That one choke point covers shots, reloads, the grenade, Roller and Dualies. The `AddInk(-cost)` TopUp drain is skipped too. After each shot, WeaponService `_SetAmmo` keeps the magazine full. Client ArsenalPredictor + ink gauge read `AdminInfInk`, so they never predict empty. |
| N2 | `explosive` | Every shot that lands explodes | WeaponService impact path for a flagged owner: a new `WeaponService:AdminBlast(ownerId, centre)` that uses `ServerKit.Splash` with the RPG's numbers (radius 10, 90 → 25 damage) plus a paint burst of radius 11 and the Blaster's explosion FX. Once per impact, server only, so the NoClientDamage invariant holds. |
| N3 | `speed` | Walk / swim / dry-squid / wall speed × 0.5–3 | Client: `CharacterDriver` input `SpeedScale` multiplies KidMovement's `MoveSpeed or RUN.TopSpeed` and SquidMovement's DRY/SWIM top speeds. Server: `MovementValidationService:SetExempt(id, true, "AdminSpeed")` while ≠ 1 (the API fly already uses; D4). Lobby: the LobbyWalk walker speed. |
| N4 | `jump` | Jump height × 1–4 | `JumpVelocity` × √multiplier (height grows with the square of speed; D8). Exempt reason `"AdminJump"`, because `MaxRiseSpeed` 48 would flag it. |
| N5 | `autoaim` | Aim assist on mouse, at full strength | `CameraController.AimSolver.deviceStrength` returns the gamepad strength for KeyboardMouse when `AdminAutoAim` is set, and `isAimed` treats KeyboardMouse like Gamepad. Today assist is pad/touch only and its device override is Studio-only. Client only; hit checks are unchanged (D5). |
| N6 | `god`, `fly` | + an `on/off/toggle` argument, + a Player attribute `AdminGod` | Today both toggle only, and god sets no attribute, so a panel couldn't show its state. |
| N7 | `weapon` | + lobby support, + "until changed" | Today it skips `Deployed == false` players and lasts one life. Dashboard: `AdminWeapon` attribute, re-equipped on every spawn and deploy; "My Loadout" clears it. The Players page keeps today's "until their next spawn". |
| N8 | `infspecial` | Special always ready | On the special's end (and a 0.5 s check): `SpecialService:SetCharge(id, 1)` + `ClearLock`. |
| N9 | `bigink` | Paint radius × 2 | `PaintService:Paint(source, spec)` scales `spec` radius / stripe width when `source.CombatantId` is flagged. One entry point covers every shot, grenade and special. |
| N10 | `oneshot` | Every hit splats | `DamageService:ApplyDamage`: a flagged attacker's Weapon / Bomb damage = the victim's current health. Invulnerable, SpawnProtected and friendly-fire rules still apply. |
| N11 | `firerate` | Fire interval ÷ 1–3 | WeaponService divides `interval` before `FireValidator.CheckRate`. The client WeaponController cadence does the same from `AdminFireRate`. |
| N12 | `fastrespawn` | No wait after a splat | RespawnService per-combatant delay: RESPAWN NOW is ready at once, and auto respawn comes after 1.5 s. The Equip frame still shows (D7). |
| N13 | `spectate` | Watch a player's camera | The server only checks the target and answers with its CombatantId; the camera follow is client-side. Works from the lobby; Off restores your camera. |
| N14 | `pausetimer`, `freezebots`, `fillink`, `rotation` | Match tools | `MatchMachine` PauseClock / ResumeClock (moves `RegulationEndsAt`); BotService brains pause; `TurfGridService:FillOwners(team)` (listed as "later" in the bar plan); RotationService suspend / resume (the Tests suspension, made public). |
| N15 | `shutdown` | Warn everyone, then close the server | Confirm; an announcement banner with a 10 s countdown, then every player is kicked with the message. |

**Bots:**
- The server-side powers work on bots too: infink, explosive, oneshot, bigink, god, freeze, infspecial and fastrespawn. The flag lives on the combatant.
- The client-side ones (speed, jump, fly, autoaim, spectate) are players only and refuse bots with a reason, as `fly` already does.

### 5.3 The other pages (all of today's 41 commands)

| Page | Left column | Right column |
|---|---|---|
| **Players** (Target: Everyone / Others / Bots / Team / a player) | Target · Teleport (Bring, Go To) · Freeze · Invincibility · Fly · Movement Speed · Infinite Ink · Explosives? | Splat or Respawn · Patch Up (Heal, Refill, Charge) · Team · Weapon · Teleport To · Spectate · Give Coins · Title |
| **Match** | Round Timer (stepper) · Pause Timer · Skip Phase · End Round (Sure?) · New Round (Sure?) · Next Map · Next Mode · Bot Fill | Freeze Bots · Clear Ink (Sure?) · Paint Map · Rotation · Announce · 3 free plates |
| **Data** (Player) | Player · Give Coins · Give XP · Set Level · Give Item · Title · Give Boost · Stats | Give Crate · Open Crates · Rig Next Crate · Quests · Finish a Quest · New Quests · Reset Data (Sure?) · 1 free |
| **Moderation** (Player) | Player · Reason · Kick (Sure?) · Ban Length · Ban (Sure?) · Unban | Admin Log · Admins · Command Bar (opens `\`) · Shutdown (Sure?) |

Today's commands and their home:

| Commands | Page |
|---|---|
| bring, to, tp, freeze, unfreeze, kill, respawn, heal, refill, charge, team, weapon, god, fly | Players |
| startround, endround, skip, time, map, mode, bots, clearink, announce | Match |
| give, setlevel, stats, resetdata, title, crate, opencrate, craterig, quest, quests, questweek, item | Data |
| kick, ban, unban, logs, admins | Moderation |
| nametags | Powers (Name Tags) |
| help | Command Bar |

**Free plates:** Match 3, Data 1, Moderation 6. A new command is one config line (§7), so they fill without new UI work.

---

## 6. Motion and effects

Every value is the one in the preview and the videos. They are design seconds at full speed. The panel uses full speed, not the 1/4-speed ink look of the HUD.

| Moment | What moves | Timing |
|---|---|---|
| **Open** (`]` or the button) | Scrim to 36 % in the lobby + 5 px blur, 20 % and no blur in a match. The tab rail stamps in from the left (Stamp preset, 30 ms apart). Plates land column by column with InkSplat Panel (0.7 → 1.04 → 1), sliding 46 px in from their outer side. | 0.25 s fade; row n starts 0.06 + 0.035 n s, right column +0.06 s; whole panel ≈ 0.55 s |
| **Close** | Plates "dry" (scale → 0.85, fade) in reverse row order. The rail and scrim follow. | 0.18 s per plate, all done in ≈ 0.4 s |
| **Hover** | The plate lifts 2 px and scales ×1.012, gets a 2 px white edge, and one shine band sweeps across. | in 0.1 s / out 0.14 s; shine 0.5 s once per hover |
| **Toggle** | The switch squashes (0.93 → 1.06 → 1). The new square pops ×1.2 with a colour ring that bursts out; the old one dims to 25 % at 0.8 scale. The 6 px green edge grows and the green tint fades in. | press 0.26 s; ring 0.44 s; state ease 0.14 s |
| **Pending → OK / refused** | A spinner at the top right while the server answers. OK = a green edge flash; refused = a red edge plus a shake (±8 px, 3 swings). A toast always follows. | flash 0.65 s; shake 0.45 s |
| **Slider** | The knob grows ×1.6 × 1.35 while held, the fill glows lime, the value snaps to 0.25 steps and punches ×1.28 on every step. The value turns lime when not 1.00x. Sent once, on release. | knob ease 0.08 s; punch 0.22 s |
| **Dropdown** | The box presses, the arrow turns 180°, and the list unfolds from the box (scaleY 0.25 → 1, out-back). Rows ripple in, 18 ms apart. The hovered row turns lime. On a pick the row flashes green, the list folds, and the label flips (scaleY 1 → 0 → 1) to the new value. | unfold 0.22 s; fold 0.12 s; flip 0.22 s |
| **Stepper** | − / + press; the number punches; sent 0.45 s after the last click. | |
| **Confirm** ("Sure?") | First click: the button turns red and says "Sure?", wobbles slightly, and a white bar drains for 3 s. Second click runs it. | 3 s window |
| **Tab switch** | The white highlight slides to the new tab and stretches while moving. The old page folds shut row by row; the new one unfolds 0.1 s later (out-back). | fold 0.12 s; unfold 0.22 s, 25 ms per row |
| **Toasts** | Pop in (0.92 → 1, out-back) under the grid; older ones slide down; each fades after 2.9 s; max 3. | 0.18 s in, 0.3 s out |
| **HUD entry** | Lobby badge: idle bob ±1.5 px, hover lift + tilt −6°, glow ring while open. The count badge punches ×1.35 when it changes. Match row: hover nudge, the keycap sinks when `]` is pressed, and the "N ON" chip punches. | |

Reduce Motion: the dashboard ignores it, like the rest of the game since 2026-10-12 (`HonorReducedMotion`). Your Roblox Player has it on.

---

## 7. How it is built

**Client**
- **Template:** your AdminPanel v2 (after C1–C9), imported with the figma-roblox-ui-import skill into `StarterGui.UI.Drafts.AdminDashboardScreen`.
  - Row templates: `Plate_Toggle`, `Plate_Slider`, `Plate_Dropdown`, `Plate_Buttons`, `Plate_Stepper`, `Plate_Confirm`, `Plate_Text` and `Plate_Empty`.
  - Plus `Tab`, `ClosePlate`, `Toast` and `DropList`.
  - Every part has AnchorPoint 0.5, 0.5 and scale units.
- **Rows are data:** `Shared.Config.AdminDashboardConfig` lists each page's 16 plates.
  - Each row has `{ Col, Row, Kind, Title, Sub, Command, Args, State = attribute, Body, Confirm }`.
  - **A new command on the dashboard = one line here + one command module.** The binder builds the plates from it.
- **Controller:** `Client.Controllers.AdminDashboardController`, with Model (pure), View (binder), Motion and HudEntry (lobby badge + match row).
  - API: `:Open() :Close() :Toggle() :IsOpen()`, plus a DevBridge (Open / Page / Press / State) for tests and playtests.
- **Sending:** a new public `AdminController:Run(name, args, onResult)` shares the bar's one-request-at-a-time queue (3 s timeout).
  - Results come back on Notify `AdminResult`, matched by `Data.Command`.
  - The dashboard coalesces per row, so the latest value wins.
  - Sliders send on release and steppers 0.45 s after the last click. That keeps it far under the DebugCommand limit (burst 10, 5 per second).
- **State:** every row reads its state from the Player attributes the server writes.
  - Existing: `AdminFly`, `AdminFrozen`, `AdminNameTags`.
  - New: `AdminGod`, `AdminInfInk`, `AdminExplosive`, `AdminSpeed`, `AdminJump`, `AdminFireRate`, `AdminOneShot`, `AdminFastRespawn`, `AdminInfSpecial`, `AdminBigInk`, `AdminAutoAim`, `AdminWeapon`.
  - The attributes go through the Keys integrator (Keys is a frozen contract).
  - The panel never trusts its own state: it shows what the server set.
- **Keys:** `]` is read with `UserInputService` `Enum.KeyCode.RightBracket`, ignored while a TextBox has focus. Esc closes.
  - It is **not** an InputConfig action, the same reason as `\`: the Glyphs / Coverage specs require every action on every device.
- **Other devices:**
  - Gamepad: no free button ("every pad button is taken", KeyHints), so the panel opens from the HUD row with UI navigation and B closes it (D9).
  - Touch: the Admin badge / row. KeyHints hides keycap rows on touch, so the Admin row keeps its label without the cap.
- **Layer:** DisplayOrder 88, above the transitions (70/71) and below the `\` bar (90), so the bar can open on top from "Command Bar".

**Server**
- `AdminService.Powers` (new module) holds each player's powers for the session.
  - It mirrors them to Player attributes and combatant flags.
  - It re-applies them on deploy and respawn (as `god` does today) and clears them on leave.
- One command module per new command in `AdminService/Commands`, picked up automatically.
- Engine hooks are additions only, behind `AdminService.Powers:Has(id, power)`. With no admin powers on, every hook is one table lookup and changes nothing.
- **Security:** nothing new is trusted.
  - The server re-checks the UserId list, re-parses every argument and runs Guards and the audit for every click.
  - A non-admin firing `Admin.*` is refused and reported (ForgedRequests).
  - D1 A keeps the dashboard template off non-admin clients entirely.

**Rollback:** `AdminDashboardController` attribute `Enabled = false` hides the button and `]`. The `\` bar and every command keep working.

---

## 8. Making sure every command works

**Specs (Edit mode, `ServerStorage.Tests.Admin` + the engine folders)**

| Spec | Proves |
|---|---|
| `Admin/Powers.spec` | Each power: on / off / toggle, attribute written, lobby → armed → on at deploy, kept through respawn and new round, cleared on leave, bots vs players |
| `Admin/Catalog.spec` (updated) | The 15 new commands are valid (names, args ≤ 8, no functions in the catalog) |
| `Admin/DashboardConfig.spec` | **Every dashboard row's Command exists in the catalog and its args parse.** No dead buttons, ever. |
| `Admin/DashboardModel.spec` | State from attributes, pending / OK / refused, confirm 3 s window, slider-on-release, stepper debounce, per-row coalescing, target pages |
| `Admin/DashboardView.spec` | 16 plates per page at the Figma sizes, tab and close hit areas, toast stack; tween timing only while Studio draws |
| `Admin/ForgedRequests.spec` (updated) | A non-admin firing each new command is refused and reported |
| `Weapons/InfiniteInk.spec`, `Weapons/FireRate.spec`, `Weapons/AdminBlast.spec` | Ink never drops, the magazine never empties, the rate limit follows the multiplier, one blast per impact, no self / team damage |
| `Damage/OneShot.spec`, `Paint/BigInk.spec`, `Respawn/FastRespawn.spec`, `Movement/AdminScale.spec` | Each hook, including that nothing changes without the flag |
| `Damage/NoClientDamage`, `CrossPlatform/Glyphs`, `CrossPlatform/Coverage` | Still pass unchanged |
| Full suite | No regressions; Studio in front, so tween specs time correctly |

**Live (playtest with Studio in front)**
1. A temp server Script runs `AdminService:Dispatch` for **every command** and reads back the attribute / effect. Results go in `TESTS.md`.
   - Rows: every command.
   - Columns: lobby, match alive and match splatted, each × me, a bot and a 2nd player (Studio 2-player test).
2. A click-through: the DevBridge `Press` drives every dashboard row; screen captures are saved per page.
3. Feel checks you can do: Explosives on the TestingMap bots, Speed 3x through enemy ink, Super Jump 4x onto the tallest wall, Auto Aim with a mouse, Infinite Ink with the RPG.
4. Items still open from the `\` bar build:
   - `Integration/AdminLive.spec` has never run.
   - The real `\` key retest.
   - **kick / ban / unban / shutdown only really run on a published server** (Studio dry-runs them), so: a private server with a 2nd account.
5. A published-server check: a non-admin account sees no badge, `]` does nothing, and nothing admin is in its PlayerGui.

---

## 9. Build order

| Step | Work | Notes |
|---|---|---|
| M0 | Draw C1–C9 + the states board in a copy of AdminPanel | Your frame untouched |
| M1 | Server: `Powers` module, N1–N15 command modules, state args on god / fly / weapon, Keys attributes | Integrator owns Keys |
| M2 | Engine hooks, one helper per area in parallel (ink + ammo + fire rate + blast in WeaponService; movement; aim; paint; damage; respawn; special; match / rotation / bots) | `multi_edit` only, no playtests, filtered specs (parallel agents workflow) |
| M3 | Import AdminPanel v2 → `Drafts.AdminDashboardScreen` | figma-roblox-ui-import skill, 11 screen sizes |
| M4 | Client: controller, model, view, motion, HUD entry points, `AdminController:Run` | Lobby HUD + match HUD templates get the new button / row |
| M5 | Specs, full suite, live matrix, published-server check | §8 |
| M6 | `CHANGES.md`, rollback script, memory | Every Studio-only change listed for re-apply after a sync |

---

## 10. Risks

- **Shared files:**
  - WeaponService, MovementController, CameraController, DamageService and RespawnService are edited by other sessions.
  - Pull fresh copies, check checksums before every push, and announce the files.
  - LobbyController is at 199 of Luau's 200 top-level locals: put new lobby state in a table.
- **Anti-cheat:**
  - Speed / jump / fly use exemptions, so a compromised admin account could move freely.
  - Acceptable for the two developer accounts; D4 B scales the limits instead.
- **Rate limit:** 5 requests per second. The dashboard's debounce and one-in-flight queue keep under it, and a spec checks it.
- **Ranked / rewards:**
  - Today `endround` already pays nothing.
  - D6 A stops an admin earning XP, coins or quest progress in a round where they used a power.
  - Ranked still rates admin-ended matches: an open item from the bar build.
- **Reduce Motion:** your Player has it on. The dashboard ignores it, like the rest of the UI.

---

## 11. Decisions (★ = recommended)

| # | Question | Options |
|---|---|---|
| D1 | Where the dashboard UI lives | **★ A** ServerStorage, cloned into admins' PlayerGui only (non-admins never receive it) · B StarterGui.UI like other screens (the screen count +1) |
| D2 | How long powers last | **★ A** the server session (survives lobby ↔ match and respawns; gone when you leave) · B until the round ends · C saved to your profile |
| D3 | Movement Speed range | **★ A** 0.50x–3.00x (the 1.00x knob sits at 20 %) · B 0.25x–2.00x (keeps your knob at ~45 %) · C 1x–5x |
| D4 | Anti-cheat with movement powers | **★ A** exempt while on (`SetExempt`, as fly does) · B scale the speed / rise limits by the multiplier |
| D5 | Auto Aim | **★ A** the pad's aim assist at full strength on mouse · B a hard lock-on to the nearest enemy |
| D6 | Rewards while powers are on | **★ A** that admin earns nothing for that round · B normal rewards |
| D7 | Instant Respawn | **★ A** RESPAWN NOW ready at once, auto in 1.5 s; the Equip frame still shows · B skip the death screen entirely |
| D8 | Super Jump 2x means | **★ A** twice the height · B twice the take-off speed (4x height) |
| D9 | Gamepad | **★ A** open from the HUD with UI navigation · B hold VIEW for 1 s |
| D10 | The `\` command bar | **★ A** keep it; the dashboard's Command Bar opens it · B retire it |
| D11 | Explosives size | **★ A** the RPG's blast (10 studs, 90 → 25) · B the grenade's (12 studs, 140 → 40) |
| D12 | Can others see admin powers? | **★ A** no · B a small "ADMIN" tag over your head |

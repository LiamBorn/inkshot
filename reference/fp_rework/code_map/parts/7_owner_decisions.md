# 7. Owner decisions that bear on the FP + fast-movement + per-gun animation + crosshair rework

fp-code-map helper, 2026-10-20. Read-only. Sources are every `CHANGES.md` / `PLAN.md` / `NOTES.md` / `FINDINGS.md` /
`DIGEST.md` under `reference/` (`fp_rework/` skipped except `CONTRACT.md`), plus the memory notes in
`~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/` (cited as `mem:<file>`). Paths are relative to `reference/`.

**Who decided, in the Decision column:**
- **user**: the user's own words or an explicit pick (quoted when the doc records it, ≤ 15 words).
- **★-default**: the user said "go with all the recommendations" / "make it live" / "start on the plan" without picking,
  so the plan's ★ became the build. These still count as owner picks: later plans treat them as "your Dn pick"
  (src: tester_build/PLAN.md §12, 10-18).
- **session**: an implementer's own design choice that the user never ruled on. It is listed only when a rework would
  collide with it.

**Status:** live (in WIP) / live-Studio-only / reverted / planned-not-built / open (asked, no answer) / superseded.

---

## 0. The reversal this rework must state, in one line

| Date | What | Status | Switch | Source |
|---|---|---|---|---|
| 2026-10-11 | user, bug #8: "should only be visible while in Studio but Not inside the game". First person became Studio-only: `FirstPerson.allowedView` returns "Third" outside Studio, and the Camera view row is hidden live. The saved "First" value is kept. | live | `CameraConfig.FirstPerson.StudioOnly = true` (set `false` = live first person + row back) | aim_assist_settings/CHANGES.md |
| 2026-10-15 | ★-default, Settings D4 A: "Third Person Camera" row "stays Studio-only as you decided on 2026-10-11". The user's own Figma frame has the row (InkShotSettings1 "Third Person Camera OFF/ON"). | live | same | settings_inkshot/PLAN.md §8, build/coordinator/CHANGES.md |
| 2026-10-18 | tester plan L10 (Later, M): "First person for everyone ... only if you ask". It "needs arms, recoil and a draw on the view gun". | planned-not-built | — | tester_build/PLAN.md §8 |
| 2026-10-20 | user: FP rework, plus "give the user the option to ... switch from 3rd and 1st person". **This reverses the 10-11 pick (reconfirmed 10-15) because the user now asks for it.** Keep `StudioOnly` as the rollback. | open (this plan) | `StudioOnly` | fp_rework/CONTRACT.md |
| 2026-10-08 | user, showroom S2: the inspect room shows the gun "in third person, the way it looks in gameplay", not the reference's first-person arms. That is the only recorded owner ruling on FP arms. | live (showroom) | — | weapon_showroom/PLAN.md §1 ("Your change (S2)"), mem:weapon-showroom-plan |

---

## 1. Camera (1st / 3rd person, Studio-only, FOV, bob / lean, lobby, map and death cameras)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-10 | user: "add a feature ... change it from 3rd person to 1st person". Choice row 3RD PERSON / 1ST PERSON; `SettingsConfig.CameraView` "Third" (**default**) / "First", saved in the profile. | live-Studio-only (since 10-11) | restore code/before | settings_live/CHANGES.md |
| 10-10 | user: "add the gun to first person view". `ViewGun` places the puppet's OWN held gun in camera space (Grip, −Z barrel, Grip.Muzzle = the visible tip). There are **no arms or hands**. Kid hidden from blend 0.6. EyeHeight 5.4 → 3.45 after the playtest. | live-Studio-only | delete ViewGun + specs (rollback §2) | settings_live/CHANGES.md |
| 10-10 | session: third person kept in squid form, swim, Super Jump flight and (first) gun inspect. Blend 9/s ≈ 0.35 s, eased cubic. | live | `CameraConfig.FirstPerson.ThirdPersonBoomKeys` | settings_live/CHANGES.md |
| 10-10 | user: "Change the camera within the 1st person to look like the video reference". FOV = setting **+38° h** (82 → 120° h ≈ 88° v, cap 125). Lean 3° into a strafe, 5° into a turn, max 8°, damped 7/s. Bob 0.08-stud dip, 0.04 side, 0.5° roll, 3 steps/s. Gun Offset (1.05,−1.15,−1.75), HipAngles yaw 6 / pitch 2 / cant 7. | live-Studio-only; strafe lean never seen live (playtest stopped) | `CameraConfig.FirstPerson` FovExtra / Lean* / Bob*, `.Gun` | first_person_camera/CHANGES.md |
| 10-10 / 11 | session (gun-inspect + settings sessions): the inspect plays in first person; `ThirdPersonBoomKeys = {}` (was `{"Inspect"}`). | live-Studio-only | put "Inspect" back in the list | gun_inspect/CHANGES.md, mem:gun-inspect-plan |
| 10-11 | user: "fade the shot trail's near end in first person". Own rounds within 9 studs of the camera draw from 7 studs out, with the head faded over 3. | live | `ShotVfxConfig.Trail` NearSpawn / NearStart / NearFade | trail_near_fade/CHANGES.md |
| 10-11 | user, bug #8: Studio-only first person (see §0). | live | `StudioOnly` | aim_assist_settings/CHANGES.md |
| 10-11 | user, bug #7: aim assist on "console and Mobile Players. PC -users cannot use this." Pad 1, touch 0.8, mouse 0, only while "aimed". It works in first person too (aim-origin angles). | live | `MagnetRate = 0` gives the old feel; `HideOnOtherDevices` | aim_assist_settings/CHANGES.md |
| 10-15 | ★-default, Settings D2 A: keep the game's FOV units: 65–100 horizontal, default 82. The user's frame had 60–90 vertical (70 ≈ 102° h). | live | — | settings_inkshot/PLAN.md §8 |
| 10-15 | ★-default: Aiming Sensitivity 0.2–3, Aiming FOV Scale 0–1 and Toggle Aim (rows from the user's frame). These are camera only; server accuracy is unchanged. | live | defaults = old behaviour | settings_inkshot/build/zoom/CHANGES.md |
| 10-16 / 17 | ★-default D3 A, "Look-to" map camera. Then user: "turn left, right, up, and down more ... smoother", giving motion V2 (bank 17.4°·x, tilt 13°·y). | live | `MapCamera` `LookTuning = "V1"`, `LookStyle = "Lean"`; `MapView` `Motion = "Classic"` | teleport_inkshot/build/CHANGES.md |
| 10-17 | ★-default, death screen K17: the death camera is unchanged. It holds 0.7 s, swings to the killer (≤ 1.2 s) and follows from behind and above, "like your RIVALS screenshot". | live | — | deathscreen_inkshot/PLAN.md K17, §12 |
| 10-09 | ★-default, death goo D5: the full burst, camera-safe, on your own death. The killer's view is NOT camera-safe (tester VFX-16). | live | — | death_vfx/CHANGES.md; tester_build/audit/DIGEST.md VFX-16 |
| 10-18 | user: "Fix the camera movement within the lobby to match how the gameplay looks". A locked mouse was built first, then replaced the same day ("just be free mouse"). Walkers are unarmed. The lobby's boom key "Lobby" sits in ThirdPersonBoomKeys, so the **lobby is always third person**. | live | LobbyWalk `CameraStyle = "Orbit"`, `LobbyGun = true` | lobby_camera/CHANGES.md, mem:lobby-camera |
| 10-07 | session/INKWAVE port: holding M swoops the camera to an overhead diorama of the stage, for Super Jump. The IP plan flags this (map-family patents, '698). | live | — | teleporting_live/CHANGES.md; ip_safe_redesign/PLAN.md §3.1 |
| 10-20 | user: FP "smooth and clean like the video references", plus a 1st/3rd switch. | open | — | fp_rework/CONTRACT.md |

## 2. Gun motion and animation (walk anim, two-handed hold, inspect, muzzle on the visible barrel)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-08 | user, S2: the showroom uses the third-person character, not FP arms. It has motion keys Draw / Inspect / Reload (display character only). | live | — | weapon_showroom/PLAN.md |
| 10-10 | ★-default I1–I7 (user: "start on the plan", no picks). I1 A: push in over the shoulder (3rd). I2 A: everyone sees it (InspectEndsAt). I3: V / d-pad down / touch INSPECT. I4 A: V restarts. **I5 A: one motion for all guns, long guns lift a little more (B, a flourish per gun, was not chosen)**. I6 A: soft clicks. I7 A: matches only. | live | InspectConfig; rollback code/lead/before | gun_inspect/PLAN.md §11, CHANGES.md |
| 10-10 | user: "make it smoother". The inspect uses a monotone cubic per channel, with peak 934°/s (was 2170). | live | before copies code/lead/smooth/before | mem:gun-inspect-plan |
| 10-11 | user: "Fix the walking/running animation ... 1st & 3rd person ... gun look more smoothly", and inspect "more natural". FP ViewGun layers: stride bob on the head-bob clock, run carry (> 55 % of top speed), inertia spring (ω 11, ζ 0.5, 4° strafe roll, landing kick > 20 studs/s), look slide, breathing (0.22 Hz). Head-bob dip is s². FP inspect: left side → turned round → right side, no full spin. 3rd person: chest carry plus a **two-handed hold via IK** (`AvatarRig.reachArm`). | live; **FP walk bob never seen in a live playtest** | code/before + manifest swap | walk_anim/CHANGES.md, mem:walk-anim-polish |
| 10-11 | user: "Add a VFX shot effect from the muzzle of each gun", then "move the muzzle splash to the gun barrel in first person & 3rd person". The rig rides the visible barrel. Tips are measured because the guns are yawed 16° and Grip.Muzzle sits 0.26–0.48 studs off the tip. FP barrel within 5 studs: size × 0.7. Open: FP globs and drips fall in front of the view gun. | live (0.000 studs both views) | the old splash stays as the fallback | muzzle_vfx/CHANGES.md, muzzle_barrel_check/NOTES.md, mem:muzzle-shot |
| 10-14 | ★-default D7 A: Quick Melee is a gun-butt swing played in both views (MeleeMotion). | live | `MeleeConfig` attribute `Enabled` | gameplay_new_live/melee/CHANGES.md |
| 10-14 | ★-default D8 A: slide skid pose on the **local puppet only** (remote players see an upright glide). | live (partial) | `SlideConfig.Enabled` | gameplay_new_live/slide/CHANGES.md; tester MOVE-6 / CHAR-2 |
| 10-19 | ★-default WeaponSlots D29 A: "The row stays still" while shooting. This is the HUD gun card (B, a small kick per shot, was not chosen), not the 3D gun. | live | build/weapons/rollback.lua | gameplay_hud_trythis/PLAN.md §7b |
| 10-18 | tester plan, all planned-not-built: AN1 3rd-person reload (local + remote), AN2 draw on switch (reuse the showroom's 0.6 s Draw), AN3 others see the slide, AN7 melee pose by eye, MD8 / CHAR-11 `Grip.Support` on every gun + per-archetype holds (rifle chest, pistol two-hand low, RPG shoulder, sniper cheek), CHAR-12 clipping pass, **CHAR-18 FP view gun has no arms, recoil kick or draw** (P2, P1 if FP ships), WEAPONS-10 no reload / switch animation live. | planned-not-built | — | tester_build/PLAN.md §6, audit/DIGEST.md CHAR / WEAPONS |

## 3. Weapons (ADS zoom, straight shots, grenade, recharge, passives)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-03 | user wants the Ivory_Arsenal guns and mechanics (Burst / Pellets / Rocket / SemiAuto). The stats were Claude's. | live | — | mem:ivory-arsenal-weapons, arsenal/CHANGES.md |
| 10-07 | user ("Controls decision (asked)"): **hold RMB = zoom**; the quick grenade moves to **G** (E no longer throws). Pad: L3 toggles zoom (the tester plan calls this "your 10-07 L3-click zoom"). Touch: ZOOM toggle. Zoom accuracy is server-side. Per-gun `Zoom` blocks: FovKick, Boom, SpreadScale, MoveSpeed (e.g. AK −18 / −7 / 0.4 / walk 15; Sniper −40 ≈ ×2.8). | live | — | aim_zoom/CHANGES.md, mem:gun-zoom-ads |
| 10-07 | user: "The only way a user can see how much ammo ... the bar next to the scope". No ammo count. | live | template `AmmoCount = false` | ability_icons/CHANGES.md |
| 10-10 | user: grenade range up (Throw.Speed 54 → 72, kept). The 2-per-life limit was **REVERTED** the same evening, so grenades are unlimited at InkCost 50. Don't reintroduce caps unasked. | reverted (limit) / live (range) | code in grenade_limit/code/after | grenade_limit/CHANGES.md, mem:grenade-limit |
| 10-11 | user: "reloading is per each gun and keeps their ammo as it is". No idle auto-reload: reload only when empty or on R. | live | — | no_idle_reload/CHANGES.md |
| 10-12 | user: "remove the bullet/ink drop", "But add a little bit". Rounds fly straight across Range, then gravity 100 (RIVALS reference). | live (in-match visual check not done) | reference/bullet_drop/backup | bullet_drop/CHANGES.md, mem:straight-shots |
| 10-12 | user: the gun recharges when you stop firing. Built, then **reverted** the same evening ("change the reloading and firing like how it was before": ink ran out faster), then rebuilt on request ("if a user stops firing it'll recharge") with `AddInk` so tank regen isn't paused. TopUpDelay 0.5 s. | live | Arsenal / WeaponService before copies (build/refill) | crosshair_redesign/build/CHANGES.md, mem:crosshair-redesign-plan |
| 10-13 | ★-default D1–D16 (temp Weapons frame). Passives are live with combat effects (the tester plan: "you turned the effects on 10-13"). **Move-speed perks were left out on purpose**, because the anti-cheat scores speed. | live | `WeaponTuning` Enabled; `PassiveConfig` | weapons_redesign/PLAN.md (line ~259); tester_build/PLAN.md D32 |
| 10-16 | ★-default D9 A / D10 A: Special 10 s use lock (5 s spawn lock). Grenade 10 s cooldown + 50 ink. RPG no cooldown. | live | `SpecialConfig.Lock.UseSeconds`, `SubWeaponConfig.GrenadeCooldown = 0` | gameplay_hud_new/PLAN.md, build/lead/CHANGES.md |
| 10-18 | tester plan (planned): C1 balance outliers, D12 RPG 6–10 s re-arm, D13 keep the pace, D14 melee ~5 studs + lunge (reverses 10-14 D7 on tester servers only), WEAPONS-15 pad zoom (L3) vs LT = squid, WEAPONS-18 round pips, the asset list's "Sniper scope overlay: missing" (P2). | planned-not-built | G17 TesterBuild | tester_build/PLAN.md §5 / §12, audit/DIGEST.md WEAPONS |

## 4. Crosshair and HUD (CrosshairRig, squid tilt, no RELOADING / LOW INK, gauge vs ink arc, Figma looks)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-07 | user: "Reduce the size of the crosshair". The gauge works and hides ~2 s after the last shot. | live (behaviour kept in the rig) | — | crosshair_ink/CHANGES.md |
| 10-10 | user: "Remove the '+1' next to the enemy". Nothing pops beside the crosshair. | live | — | crosshair_points_off/CHANGES.md |
| 10-11 | user: the HUD key column went back to plain labels + caps (no pills), and the "+p" feed moved clear of the crosshair line. | live | pills in Drafts.HudRedesignBackups | mem:hud-redesign-plan |
| 10-12 | user: "make this live" (★-default D1–D9) gives the per-class **CrosshairRig**: Rifle (AK, Burst), Pistol (D5 compact cross), Shotgun (D6 pellet ring), Sniper "( · )" brackets + charge ring, Explosive (RPG), SMG (D8, ready for a future SMG); D7 hit ticks; bloom open 30/s, close 14/s. User follow-up: the squid tilt goes **±20° toward the way you move** (0.05 s snap). | live | `Screen.Crosshair` `CrosshairStyle = "Classic"` | crosshair_redesign/PLAN.md §2 / §4, build/CHANGES.md |
| 10-12 | user: "Remove the reloading text chat". No RELOADING text and no reload bar; a reload shows as the gauge rising. | live | — | crosshair_redesign/build/CHANGES.md |
| 10-12 | user: "Also remove the low ink text". **No LOW INK text** (the tester plan's owner-picks review protects this). | live | — | crosshair_redesign/build/CHANGES.md; mem:owner-picks-in-plans |
| 10-12 | user: "Change the color of the ink bar to the color of the team". This **reverses ★ D3 (white)**. | live | — | crosshair_redesign/build/CHANGES.md |
| 10-12 | user: "Crosshair shifting right and left when in squid mode". The side comes from sideways movement only (`Motion.SideTurn` removed). | live | — | mem:crosshair-redesign-plan, mem:live-reduce-motion |
| 10-15 | ★-default D5 A / D6 A: the player's crosshair settings (dot, width, length, colour, outline) restyle **every** gun's crosshair and keep the shapes. Defaults = today's look. | live | CrosshairRig attribute `UseSettings` | settings_inkshot/build/crosshair/CHANGES.md |
| 10-16 | **user (Decided) D19: "the live CrosshairRig, with your hit colours"**. ★-default D22 A (yellow = headshot or 60+ damage), D23 A (white with a faint soft edge; the navy outline went), D24 A (bubbles and bar in team ink), recharge bubbles. | live | `CrosshairConfig.Switches.SoftEdge / Bubbles / HitTint = false` | gameplay_hud_new/PLAN.md §9, build/crosshair/CHANGES.md |
| 10-16 | user (Decided) D4: the gun row is "just bigger ... no effects" (keep their Figma look). ★-default **D14 A: rows not in the frame (Reload, Slide, Inspect, Lobby) keep working with no hint**. The user wants the bottom rows big like RIVALS (BigRows 1.25). | live | `BigRows`; rollback.lua | gameplay_hud_new/PLAN.md, mem:gameplay-hud-new-plan |
| 10-11 | user pattern: the quest banner glow was added on request, then "Just remove the glow". | live (no glow) | Drafts.Backups.QuestBannerGlow | quest_toast_live/CHANGES.md |
| 10-19 | user: Trythis "Ink recharging" is replaced by the Figma **Ink Arc** (right of the crosshair, replacing the drop + pill). ★-default D12 A: it shows the magazine, topped up from the tank. D13 A: in on use, out 2 s after full. D19 A: only 4 key hints (Settings, Leaderboard, Grenade, Lobby); F / B work with no hint. D22 A: Settings shows **K**, not the drawn S (S walks back). | live | `Crosshair.GaugeStyle = "Arc"`; module attribute `GaugeStyle = "Pill"`; rollback.lua | gameplay_hud_trythis/PLAN.md §8, build/arc + build/lead/CHANGES.md |
| 10-18 | tester plan (planned): U4 tips beside the crosshair gauge (explicitly not the removed LOW INK text), U5 the G slot greys out with no text, U6 no new HUD caps for Squid / Slide, WEAPONS-18 round pips, sniper scope overlay (missing asset). | planned-not-built | — | tester_build/PLAN.md §5 / §12 header |

## 5. Movement (slide, melee, jump pads, Super Jump, respawn grace, InCombat lock, anti-cheat)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-01 | session (INKWAVE port): squid swim speed lines (FXController.SpeedLines). They are scaled by Camera Shake. | live | — | speedlines/CHANGES.md; DIGEST MOVE "now" |
| 10-09 | user: "make these jump pads work ... launched up". 40-stud launch; server `MovementValidator.GrantLaunch`, no remote. User verified 5 launches with 0 flags. **TestingMap only**; bots never use pads. | live | `JumpPadConfig` | jump_pads/CHANGES.md, mem:jump-pads |
| 10-11 | user: "only see 4 jumping ways". Super Jump pins 1–9, Base moved 4 → 0. | live | — | super_jump_all_pins/CHANGES.md |
| 10-11 | user: auto-respawn "after 5 seconds" past 0. `RespawnReadyAt` + AutoGrace 5; shortest death 5 s. | live | — | respawn_grace/CHANGES.md |
| 10-11 | user picked "out of combat only" for Lobby [L]. QuitCombatLock 5 s (`InCombat`). L is one press (lobby_leave_instant). | live | RotationService `AllowQuit` / `QuitCombatLock` | mem:lobby-button, mem:bugfix-batch-2026-10-11 |
| 10-12 | user picked **every** live-audit fix. Stall tolerance (MaxStall 3 s). Sustained over-speed pull-back (2 s window, cap × 1.3). Flag-drop rules (`ShouldDropCarried` on Teleport / Flight / pull-backs). Full speed below 24 fps (MaxFrameDt 0.2). Shot origin carried along the observed velocity (≤ 0.35 s, ≤ 36 studs) for "the shooter moving fast (jump pads, falls, ping)". Anti-cheat enforces only outside Studio. | live | per-fix rollbacks in live_audit_2026-10-12/FIXES.md | live_fix_movement, live_fix_shots/CHANGES.md, mem:live-audit-2026-10-12 |
| 10-13 | session (weapons redesign): no move-speed perks, because the anti-cheat speed watch and bots make per-player speed changes costly. | design rule | — | weapons_redesign/PLAN.md |
| 10-14 | ★-default D8 A (B, a squid-dash, was not chosen): **Slide** in kid form, grounded, moving. 0.45 s at ×1.6 (24 → 38.4 studs/s), 1.6 s cooldown, camera dip 1 stud. **Firing allowed.** No slide on enemy ink. Server `GrantSlide` 38.4 for 1.25 s (server cooldown 1.3 s). C / LB / touch SLIDE; LCtrl spare from 10-15. | live (no sound, local pose only) | `SlideConfig.Enabled` | gameplay_new/PLAN.md D8, gameplay_new_live/slide/CHANGES.md |
| 10-14 | ★-default D6 A / D7 A: **Quick Melee F** / R3 / touch. 70 damage, 2.6 studs, 0.25 s wind-up, 0.9 s cooldown, kid form only. | live | `MeleeConfig` attribute `Enabled` | gameplay_new_live/melee/CHANGES.md |
| 10-18 | user: Test Arena removed. The rotation is Tidewater + TestingMap, so pads exist only on TestingMap. | live | — | mem:test-arena-removed |
| 10-18 | tester plan (planned): C4 finish the slide (sound, replicated pose, skid trail, deny tick), MOVE-2 false Flight reports drop flags, MOVE-8 FOV pulses not scaled by Camera Shake, MOVE-12 near-camera self fade, V5 / MD2 / S11 readable jump pads, L8 bots use pads, N1 / WEAPONS-12 lag pass on shots fired off pads and falls, G12 / D19 anti-cheat log-only for testers. | planned-not-built | G17 | tester_build/PLAN.md, audit/DIGEST.md MOVE |

## 6. Input (keys)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-07 | user: RMB hold zoom, G grenade (E freed), pad L3 zoom toggle, touch ZOOM. | live | — | aim_zoom/CHANGES.md |
| 10-10 | ★-default I3: V inspect, d-pad down tap, touch INSPECT. | live | — | gun_inspect/PLAN.md |
| 10-11 | user: L lobby (keyboard only, no pad button). Super Jump 1–9 / 0 on the held map. | live | — | mem:lobby-button, super_jump_all_pins |
| 10-14 | ★-default GameplayNew input: B emote (pad d-pad down hold 0.3 s; a tap = inspect), C / LB slide, F / R3 melee, RB cycle, **hold Left Alt frees the cursor** (D13 A, firing paused). | live | InputConfig attribute `GameplayNewInput = false` | gameplay_new_live/input/CHANGES.md |
| 10-15 | ★-default rebind D7 A / D9 A / **D10 A**: keyboard and mouse only; 20 rebindable rows; WASD, Esc, K and Super Jump 1–9 fixed. **The user's own frame had "Crouch / Slide (C / SHIFT)" and "Aim (RMB / Q)". These were changed because Shift is squid and Q was the Special.** | live | — | settings_inkshot/PLAN.md §2 / §8 |
| 10-16 | ★-default D8 A: **Special → X** (4 and Q freed), G grenade, **Z = Ability 2 SOON (unbound)**. D6 A: B drops the flag while carrying. D7 A: Menu hint K. | live | InputConfig attribute `HudNewInput = false` | gameplay_hud_new/build/input/CHANGES.md |
| 10-17 | ★-default LoadoutSelect D14 A (Q / E + arrows; arrows hidden 10-18 via `ShowArrows`), D15 A (keys 1–5), D19 A (X / Z). These are menu context. | live | `ShowArrows` | loadout_select/PLAN.md, mem:loadout-select-plan |
| 10-19 | ★-default Trythis D22 A: the Settings cap reads K. | live | — | gameplay_hud_trythis/PLAN.md |
| 10-11 | weapon-ideas D2 proposed E and C for ability slots 2 and 3. **Superseded**: C = slide (10-14), Z = Ability 2 (10-16). | superseded | — | weapon_ideas/PLAN.md §5 |
| 10-18 | tester D29 ★: phone Toggle Squid ON, **PC Q as a 2nd squid key**, pad "FPS" preset opt-in only (LT zoom, B / L3 squid); L3 zoom stays the pad default. | planned-not-built | — | tester_build/PLAN.md §12 |

**Key map today** (DIGEST MOVE "now", 10-18; GameplayNew / HudNew input):
- Keyboard: LMB fire, **Shift squid**, Space jump, G grenade, X special, R reload, RMB zoom, C / LCtrl slide, F melee,
  B emote, V inspect, M map (tap latch), 1–3 slots, Tab board, L lobby, K settings, LAlt cursor.
- Pad: RT fire, LT squid, A jump, B grenade, Y special, X reload, LB slide, RB cycle, L3 zoom, R3 melee, View map,
  d-pad slots / emote / inspect. Every pad button is taken (HudKeycaps note in DIGEST MOVE-3).
- Free in gameplay (docs): Q, 4 (Gameplay; still pin 4 on the map), E (inferred: freed 10-07, used only in menus).
  Z is reserved (SOON). There is no CameraView keybind (only the Settings row; aim_assist_settings/CHANGES.md).

## 7. Motion and accessibility

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-09 | user: UI ink-splat motion at **1/4 speed** (`InkSplat.TimeScale 4`). UI only, not 3D or camera. | live | `MotionStyle = "Goo"` | ui_motion/PLAN.md, mem:ui-motion-plan |
| 10-12 | user: "Full death animation playing" live. | live | `FullMotion = true` on SplattedScreen + SplatWipe (`false` = rollback) | live_bugs_2026-10-12/CHANGES.md |
| 10-12 | **user: "ignore it game-wide ... One switch; can be reverted."** Reduce Motion is ignored for everyone. The user's own Player has Reduce Motion ON. | live | `HonorReducedMotion = false` on `Client.UI.UiFx` and `ReplicatedFirst.LoadingScreen` | live_fix_motion/CHANGES.md, mem:live-reduce-motion |
| 10-12 | ★ D9 "no tilt with reduced motion" is in effect superseded by the game-wide ignore (inferred: it depends on CrosshairRig reading `UiFx.IsReducedMotion`). | superseded (inferred) | — | crosshair_redesign/PLAN.md D9 |
| existing | Camera Shake 0–1 scales shake, the kill FOV punch and speed lines. It does **not** scale the swim / takeoff / flight FOV kicks, the landing dip or the slide dip (MOVE-8). | live | — | tester_build/audit/DIGEST.md MOVE-8 |
| 10-18 | tester M3 / D30 ★: our own "Screen effects" toggle, **OFF by default** ("everyone gets the full motion you chose"). It would calm FOV pulses, speed lines, kill flash, wipes and goo. | planned-not-built | — | tester_build/PLAN.md §5 / §12 |

## 8. IP safety (`ip_safe_redesign/PLAN.md`, 2026-10-12/13; nothing built; D1–D9 still open on 10-18)

**Flagged as patent risk (Nintendo US patents, most to 2034–2044), relevant to movement:**
- Movement or look that depends on the colour underfoot ('492, '767): fast swim in your own ink, climbing inked walls,
  hiding in ink, enemy ink slowing or hurting you. **The live slide's "no slide on enemy ink" rule is on the tester
  plan's patent-close list (I2).**
- A form-change button while on your own colour ('986): the squid on Shift.
- Charge-and-launch up an inked wall ('991 / '666), a direction-reversing jump out of hiding ('265), three-team mode
  ('136): "Don't build them".
- Ink rails you paint yourself: rejected ("close"). Keeping the squid and renaming it: rejected.
- Dead → overhead stage view → pick a teammate to land on ('698, to ~2043) plus the map family (3D stage filmed by a
  second camera): today's respawn Super Jump and diorama map. The tester plan (I2) notes the user rebuilt Super Jump on
  10-11 and 10-16, so this "waits for your answer" (IP D6).
- One shot that paints and attacks ('953), paint pattern per weapon ('879), victim burst ('230), paint rendering ('186):
  these are not movement, but the rework's ink FX must not add colour rules.
- weapon_ideas B11 "Ink Trail" (a strip of your ink "for instant swim routes") is a colour-underfoot idea (inferred
  against the rules above).

**Recommended (★, open):**
- D1 A **Ink Surge**: a stamina slide on any surface, on the same Shift action. Burst ~40, settling to ~32 over 0.8 s.
  Stamina 0–100, drain 30/s, refill 35/s after 0.6 s, needs ≥ 20 to start. Slide-jump keeps speed.
  **No shooting while sliding.** A crouch-height collider. Stamina shown as a thin arc beside the crosshair gauge.
  Rollback `PlayerConfig.Movement.Style = "Surge"/"Classic"`.
- D2 **wall-run (≤ 1.0 s) + mantle (≤ ~6 studs) on any wall**. The other options are Ink Grapple or pads only.
- §5.2 D: **Ink Grapple as an ability** is "Far" from the patents (vertical ✔, size L), and "A, with D as an optional
  utility ability, is the strongest mix". It "fits the Roblox-FPS direction: RIVALS-style slides".
- D3 a Camo ability. D6 a: base respawn + launch pads (the JumpPads code). D7 a combat-charged special. A flat 2D map.
- No US claim was found for: ink refill in your own paint, a special gauge, a mid-life jump without death or overhead
  view, a flat 2D minimap.
- §9 keeps "the RIVALS-style crosshair and loading screen".

## 9. Tester build (10-18; plan only, nothing built). Items that touch camera, FP, movement, crosshair or gun animation

| ID | What | Recommendation | Source |
|---|---|---|---|
| L10 | First person for everyone | Later, M; "only if you ask"; needs arms, recoil, draw | PLAN §8 |
| CHAR-18 | FP view gun has no arms, recoil kick or draw (no Fire / switch / throw inputs) | P2; P1 if FP opens | DIGEST CHAR |
| CHAR (question) | "Should first person stay Studio-only for testers?" | asked, unanswered | DIGEST CHAR questions |
| VFX (question) | "Will testers ever play in first person?" It decides muzzle-glob and point-blank goo tuning near the camera | asked, unanswered | DIGEST VFX questions |
| WEAPONS-10 / CHAR-1 / AN1 | No reload pose live (only the FP ViewGun dip) | port the showroom Reload keys via ReloadEndsAt | DIGEST, PLAN §6 |
| CHAR-10 / AN2 | No draw on slot switch | the showroom's 0.6 s Draw on ActiveSlot change | DIGEST, PLAN §6 |
| CHAR-11 / MD8 | One generic hold; no `Grip.Support` on any of the 7 models | Support attachments + per-archetype holds | DIGEST, tables.md |
| CHAR-12 | Clipping (inspect behind the tank, barrels through walls in 3rd person) | 10-avatar sheet | DIGEST |
| C4 / MOVE-6 / ABIL-4 / ABIL-5 / ABIL-14 / AN3 / V16 / S3 | Slide: silent, local pose only, no cooldown readout, silent refusals | skid SFX, replicated pose, trail, deny tick; **no C cap (D14)** | PLAN §5, DIGEST |
| C3 / MOVE-7 / ABIL-10 / AN7 / V9 / D14 | Melee reach 2.6 misses moving targets | ★ ~5 studs + small lunge (tester servers, reverses 10-14) | PLAN §5 / §12 |
| M1 / MOVE-4 | Phone swim-jump with one thumb | ★ Toggle Squid ON on phones (D29) | PLAN §5 |
| M2 / MOVE-5 | Shift opens Windows Sticky Keys | ★ Q as a 2nd squid key (D29) | PLAN §5 |
| M3 / MOVE-8 / D30 | Comfort: FOV kicks and dips not scaled | ★ own "Screen effects" toggle, off by default | PLAN §5 / §12 |
| M4 / D35 | No haptics | ★ on for pads, light on phones | PLAN §5 / §12 |
| M5 / WEAPONS-15 | Pad LT = squid, zoom = L3 | ★ opt-in FPS preset only | PLAN §5 / §12 |
| M6 / MOVE-12 / MOVE-13 | Close camera doesn't fade your character; stale labels ("Crouch / Slide", Special 4 / Q, LCtrl = Mac right-click) | fade under ~5 studs; fix text | PLAN §5, DIGEST |
| MOVE-1 / G6 / U1 / U4 / U6 | Nothing teaches squid, refill, slide or Super Jump | controls card + tips; no new HUD caps | PLAN §4 / §5 |
| MOVE-2 | False Movement.Flight reports drop CTF flags | fix probe / exemption | DIGEST |
| MOVE-9 | Pull-backs invisible | count per player; "connection hiccup" toast | DIGEST |
| MOVE-10 / G9 | No real pad / phone pass | checklist incl. slide, melee, L3 zoom | DIGEST, PLAN §4 |
| MOVE-11 / V5 / MD2 / S11 / L8 | Jump pads have no own feedback; bots ignore them | geyser, sound, prop; bots later | PLAN §6 / §8 |
| N1 / WEAPONS-12 | Lag pass on shots fired off pads and falls | measure at 150–250 ms | PLAN §7 |
| VFX-16 / V11 | Killer's view not camera-safe at point blank | CameraSafe within ~6 studs | DIGEST, PLAN §6 |
| F10 / VFX-6 / VFX-7 | Double shakes; slam shake mid-air | fix | PLAN §6 |
| V10 | Hit-stop 40–70 ms on melee / slam; near-miss whiz | add (P2) | PLAN §6 |
| WEAPONS-18 + asset | Round pips for low-capacity guns; **sniper scope overlay missing** | add (P2) | DIGEST WEAPONS |
| U4 / U5 / U3 | Tips beside the crosshair gauge; the G slot greys with no text; ink colour already on the gauge | keep the owner's HUD rules | PLAN §5 |
| D19 / G12 | Anti-cheat kicks | ★ log-only for the closed test | PLAN §12 |
| D26 | Devices | ★ PC + phone + pad on PC (consoles off) | PLAN §12 |
| G17 | Tester-only reversals | one TesterBuild switch | PLAN §4 |
| I2 / I3 / D22 | Patent-close rules (incl. "the slide blocked by enemy ink"); squid / paint / map decisions | after IP D5 / D6; I3 before launch | PLAN §7 / §12 |

---

## 10. General working preferences the docs record

| Preference | Evidence (date) | Source |
|---|---|---|
| Never silently undo an earlier pick. State each reversal with its date, keep it behind a switch, and list all reversals in one place. | 10-18 tester review found ~10 quiet reversals | mem:owner-picks-in-plans; tester_build/PLAN.md §12 header |
| The user trims additions and keeps their Figma looks. | gun row "just bigger ... no effects" (10-16); quest glow removed (10-11); key pills reverted (10-11); grenade cap reverted (10-10); SpawnCut reverted (10-10); refill reverted, then rebuilt to the user's spec (10-12); lobby locked mouse replaced (10-18) | mem:gameplay-hud-new-plan, quest_toast_live, mem:hud-redesign-plan, grenade_limit, spawn_in, crosshair_redesign/build, lobby_camera |
| Every new thing ships behind a rollback switch or attribute (dispatcher + V1 for UI). | user's own words 10-12: "One switch; can be reverted."; go-live skill; kill-switch sheet | live_fix_motion/CHANGES.md; mem:roblox-ui-go-live-skill; tester_build/PLAN.md §11 |
| "Go with all the recommendations" is common, so ★ picks become builds. Mark ★ carefully, because they are later read as the user's picks. | inspect, crosshair, weapons, settings, teleport, Trythis, HUDNew | the CHANGES.md headers listed above |
| The user wants to see the look and motion first (videos / previews), and build only if they like it. | 10-11 HUD redesign; titles | mem:hud-redesign-plan, mem:titles-plan |
| "Open multiple chats/worktrees" = parallel agents with Studio-sharing rules; the coordinator runs suites and playtests one at a time. | 10-11, 10-14, 10-19 | mem:parallel-agents-workflow |
| The user playtests in the same Studio and stops other playtests ("I'll test it myself"). | 10-11, 10-12, 10-18 | mem:muzzle-shot, mem:crosshair-redesign-plan, mem:lobby-camera |
| Live-vs-Studio matters: the user's Player has Reduce Motion ON; anti-cheat enforces only live. | 10-12 | mem:live-reduce-motion, mem:live-audit-2026-10-12 |
| Ink is the limit (no per-life caps); ink economy and firing feel must not change by side effect. | 10-10, 10-12 | mem:grenade-limit, mem:crosshair-redesign-plan |
| RIVALS is the recurring reference (crosshair, straight shots, weapons, death screen, bottom rows). | 10-12..10-20 | crosshair_redesign, bullet_drop, weapons_redesign, deathscreen_inkshot, mem:gameplay-hud-new-plan |
| No extra key caps or hints. New keys work without a hint unless the user draws one. | HUDNew D14 (10-16), Trythis D19 (10-19) | gameplay_hud_new/PLAN.md, gameplay_hud_trythis/PLAN.md |
| No added effects on gun selection; keep slime to abilities, roster, points and call-outs. | 10-16 | mem:gameplay-hud-new-plan |
| Don't add Splatoon terms, colour-underfoot rules or teammate-pick respawns. | 10-12 | mem:ip-risk-review |

---

### Unverified
- Whether `CameraConfig.FirstPerson.StudioOnly` is still `true` today. The last confirmation is the tester audit
  (CameraConfig:316-319, 10-18); nothing after 10-18 mentions it.
- The current `ThirdPersonBoomKeys` contents: `{}` on 10-11, with "Lobby" added 10-18 (inferred from lobby_camera).
- The Studio test profile (LiamBorn) CameraView value: left on "First" on 10-10 (first_person_camera), restored to
  "Third" in settings_live. Its current value is unknown.
- Whether CrosshairRig's squid tilt still checks `UiFx.IsReducedMotion` (D9) after the 10-12 game-wide ignore.
- The pad L3 zoom: aim_zoom/CHANGES.md records only RMB + G as "asked". The tester plan calls L3 "your 10-07" pick.
- Whether the user ever answered IP D1–D9 in the Claude Doc's "Your pick" dropdowns (artifact 6aee74d6…). Local docs
  say open as of 10-18.
- E key in gameplay: free per aim_zoom (10-07); not re-checked against today's InputConfig.
- Showroom S2 status: memory says the showroom was BUILT on 10-08 (not re-read here).

### Risks (owner-decision side, for an FP + fast-movement rework)
- **Reversal risk:** opening FP reverses 10-11 + 10-15 picks. Say so, keep `StudioOnly` as the rollback, and default
  CameraView to "Third" unless the user says otherwise.
- **FP arms:** the only owner ruling (10-08 S2) preferred the third-person character to the reference's FP arms. The new
  references show hands, so ask rather than assume.
- **Per-gun animation vs I5:** the 10-10 ★ was "one motion for all guns". Per-gun FP sets are a new ask for run / fire,
  so leave the inspect alone unless asked.
- **HUD drift:** the rework must not bring back RELOADING / LOW INK text, ammo numbers, extra key caps, a white gauge
  (team ink since 10-12), the navy outline (D23), or effects on the gun row. Crosshair changes must keep the live
  CrosshairRig + hit colours (user-decided D19) and the player crosshair settings (D5). The Trythis ink arc is the live
  gauge.
- **Motion:** Reduce Motion is ignored game-wide by the user. FP bob, lean, roll and speed lines play for everyone;
  only Camera Shake (0–1) and the planned "Screen effects" toggle (off by default) can calm them.
- **Movement and IP:** any speed tied to ink colour, a form-change button on own colour, charge-launch up inked walls
  or ink rails is flagged. The live slide's enemy-ink block is already patent-close. Grapple, wall-run / mantle, a
  stamina slide on any surface and launch pads are the IP plan's safe set.
- **Movement and anti-cheat:** fast movement needs server grants (pattern: `GrantLaunch`, `GrantSlide`). The 10-12
  sustained pull-back (2 s × 1.3), the flag-drop rules and the shot-origin carry (≤ 36 studs) were fixes the user
  approved; faster moves must fit them. Move-speed perks were avoided on purpose (10-13).
- **Shift conflict:** Shift = squid today, and IP D1 A (Ink Surge) would reuse Shift. A Shift sprint collides with both.
  The user's own Figma frame put Slide on SHIFT (changed 10-15).
- **Shooting while sliding:** the live slide allows it (10-14). IP Ink Surge says no. The RIVALS reference fires on the
  move.

### Open questions for the lead
1. **Default view**: should new players start in first person or third? Existing profiles keep "Third" unless the plan
   changes the default. Should the switch be offered on every device (phone / pad), or PC first?
2. **Keep the Studio-only switch** as the rollback (`StudioOnly = true` brings back 10-11), and say "reverses your
   10-11 pick (reconfirmed 10-15)" in the plan?
3. **A key to toggle 1st / 3rd** mid-match, or only the Settings row? Free keys are Q, 4, E (inferred). HUD rule: no
   extra caps.
4. **Sprint**: is there one at all (run 24 is the top speed today)? Hold or toggle? Which key, given Shift = squid
   (and Ink Surge), LCtrl / C = slide, Q free but proposed as a 2nd squid key (tester D29), and every pad button taken
   (L3 = zoom toggle, the user's 10-07)?
5. **Which RIVALS moves**: grapple (IP §5.2 D as an ability: on Z, today "SOON"?), a longer / faster slide (today 0.45 s
   ×1.6, 1.6 s cooldown), slide-jump momentum, wall-run / mantle (IP D2), double jump / dash (weapon ideas B1 / B3)?
   Each needs a server grant.
6. **Squid in FP**: keep today's pop to third person on Shift / swim / Super Jump / inspect-off, or a first-person squid
   view? This is tied to the open IP D1 (Ink Surge vs Goo Form).
7. **Shoot while sliding** (live) or not (IP Ink Surge)?
8. **FP hands / arms** (gloved like ref2 or bare), or keep the floating gun? This is against the 10-08 S2 "third person,
   not FP arms" showroom choice.
9. **Per-gun animation scope**: FP only, or also third-person puppets (AN1 reload, AN2 draw, CHAR-11 per-gun holds)?
   Keep the inspect as one motion for all guns (I5 A)?
10. **Recoil kick on the view gun and camera** (CHAR-18): how strong, per gun? Keep the HUD gun card still (D29)?
11. **Crosshair**: keep the live per-class rig (D19) as is in FP, or change shapes "if needed" (e.g. RIVALS brackets for
    rifles, spread while moving)? Add a **full-screen sniper scope** like ref1 (today: zoom ×2.8 + brackets ±70; the
    tester audit lists a scope overlay as missing)? The ink arc stays where it is?
12. **Bob / lean / roll / speed-line strength**, and should the Camera Shake slider or the planned "Screen effects"
    toggle scale them (Reduce Motion stays ignored)?
13. **FOV**: keep FP = setting +38° h (10-10 reference) or retune to the new references? Settings range 65–100 (D2 A).
14. **Shot origin in FP**: stay at the gameplay muzzle (chest + right 1 + forward 2, trail fade 7 studs) or move to the
    eye / visible barrel? The latter touches the 10-12 origin checks.
15. **Lobby, death cam, map / Super Jump flight**: stay third person (10-18 lobby = match camera, unarmed; 10-17 death cam
    unchanged; 10-17 map V2)?
16. **Testers**: does FP ship to the closed test? If so, CHAR-18 (arms / recoil / draw) moves to P1, and muzzle globs
    and point-blank goo near the lens need tuning (tester questions).

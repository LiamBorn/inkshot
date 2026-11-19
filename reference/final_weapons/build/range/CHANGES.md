# wf-range — the Test Range (FinalWeapons PLAN §5f) — CHANGES

2026-11-04. Session "FinalWeapons: the Test Range" (wf-range). API for specs: `API.md`. LobbyController edit asked of the
lead: `LEAD_EDITS.md`. Local copies of everything pushed: `code/` (`code/CHECKSUMS.txt`); before copies: `before/`.
Checksum = `(h*31 + byte) % 2^32` over the source bytes.

## What TEST does now

TEST (the binder's `actions.Preview` → LobbyController `openRoom` → `Showroom:Open { TryOut = true }`) opens the **Test
Range** instead of the grey try-out room, while the Showroom ModuleScript's attribute `TryOutScene` is not `"Room"`.
Bundles (`BundleId`) always open the room. If the range can't open (module error, `ReplicatedStorage.TestRange` missing)
the try-out falls back to the room (one warning).

**Rollback:** set attribute `TryOutScene = "Room"` on
`StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom` (no code change). Full revert: push
`before/Client.Controllers.LobbyController.Showroom*.lua` back (Showroom 3105417433, TestFire 577957089, Character
1488913071) and delete `Showroom.Range`, `ReplicatedStorage.TestRange`, `StarterGui.UI.GunPreviewScreen.Range`.

## Instances

| Path | What | Built by |
|---|---|---|
| `ReplicatedStorage.TestRange` | the hall: 64 × 170, lanes (x ±12), marks 12 / 25 / 50 / 100 (green bars + floor numbers), spawn pad + rim, red EXIT pad (z +5.5), pillars, crates, TEST RANGE back wall, `Anchor` attachments `Spawn` / `Wide`; lighting preset as attributes (Brightness 2.25, EnvironmentDiffuseScale 0.5, fog 140–420, shadows) | `range_build.lua` (60 parts) |
| `StarterGui.UI.GunPreviewScreen.Range` | the range HUD (Visible = false; sibling of `Screen`): Scope, Board (Title, Chip, NameTag, Status, Meter Row1–3, Keys + KeyTemplate, Exit, Buy + Coin, Notice), Crosshair (Ring, Charge 24 dots, ticks, dot), Touch (stick + 7 buttons), Flash | `hud_build.lua` (175 instances) |

The HUD's shapes are **plain rounded frames until wf-import sends the FinalWeapons pictures** (Panel Right, ribbon, BACK
shape, name tag, tab shape, TEST shape): re-run `hud_build.lua` with the ids in its `ART` table (the binder doesn't care
which it gets). Coin = the lobby's coin icon 93848657319439; click splat = InkSplatterScreen Splat1 100490368720940.

## Scripts (all under `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController`)

| Script | Status | Bytes | Checksum |
|---|---|---|---|
| `Showroom` | edited (10 exact-string edits, shared with the Shop build) | 44569 | 2765481810 |
| `Showroom.TestFire` | edited (7 additive edits: optional `HitTargets` / `CastTargets` / `OnHit` hooks, nil in the room) | 17941 | 4256886060 |
| `Showroom.Character` | edited (additive: `SetFeet`, `SetAirborne`) | 12392 | 3942743333 |
| `Showroom.Range` | new: the session (open/close, wipe, arrival, render step, firing → dummies, G/X, T, EXIT, BUY, describe) | 44960 | 3987972356 |
| `Showroom.Range.Meter` | new (pure DPS meter) | 1695 | 1413644607 |
| `Showroom.Range.Dummies` | new (4 dummies, hit zones, HP bars, red Ink numbers, goo burst, sink/rise) | 32556 | 2819624083 |
| `Showroom.Range.Scene` | new (clone at (0, 3000, 1000), lighting preset, ink discs; tolerant restore) | 10199 | 176379670 |
| `Showroom.Range.Body` | new (walker + camera: shoulder rig, first person, zoom, recoil/shake, arrival) | 16169 | 2429668310 |
| `Showroom.Range.Kit` | new (grenade + Tidal Slam + Ink Tempest through the match's sims and visuals) | 16875 | 3673215178 |
| `Showroom.Range.Input` | new (keys / pad / mouse-look / touch stick, CAS priority 3090, sunk) | 14295 | 494628413 |
| `Showroom.Range.Hud` | new (binds the Range frame; hides `Screen` while up, puts it back on Hide) | 19833 | 1881660528 |

### Showroom: the lines changed (for the Shop lead; `showroom.diff` has the exact text)

All additive; the bundle room's paths are untouched (every new branch is behind `range ~= nil and range:GetPhase() ~=
"Closed"` or `args.TryOut == true and args.BundleId == nil`). Line numbers in the after file:
1. L60–67 header: a "Test Range" paragraph.
2. L116–117 `OpenArgs`: `TryOutHooks: any?`, `Loadout: any?`.
3. L178–188 `Showroom.TryOutScene = "Range"` + `function Showroom.tryOutScene()` (the attribute).
4. L316 in `new`: `local range: any = nil`.
5. L973–1021 `local function openRange(args)` (lazy `require(script.Range)`, `Range.new{ OnExit = exitRequested:Fire,
   OnChanged = state.Open sync + fireChanged }`) + `self.Open` (L1025 guard, L1028–1031 the branch): the guard also waits for a closing range, then
   `if args.TryOut == true and args.BundleId == nil and Showroom.tryOutScene() == "Range" and openRange(args) then return end`.
6. L1093–1104 `self.Close`: a range that is open closes there (its wipe); `OnClosed` sets `state.Open = false`.
7. L1171–1174 `self.SetFiring`, L1214–1217 `self.Celebrate`: forwarded to an open range.
8. L1248–1252 `self.Destroy`: destroys the range session.
9. L1323–1324 `_describe`: `TryOutScene`, `Range = range:Describe()` while open.

## Numbers used (PLAN §5f / preview/range.js / BalanceConfig)

Dummies 12 / 25 / 50 + Mover 35 (±5, 1.3 rad/s), lanes −5 / 4 / 13 / −2; 200 HP; the kid hurtbox (5.8 × 1.52; Limb < 2.4,
Head ≥ 4.6) with `HitZones` (head ×1.75, limb ×0.8, the shotgun's falloff; rockets no zones); hit number ×1.35 → 1 in
0.25 s, +26 px, 2 s running total, 64 / 48 px, −6° / −3°; flash 0.12; bar 0.20 Quad Out; sink 0.30, puddle 3.2, rise 0.45
Cubic Out; marks fade 0.35. Arrival: fall 46 studs / 0.55 s Quad In, landing at reveal + 0.3, camera blend 1.1 s InOut
Cubic from reveal + 0.15, landing splat 6.5 + ring 3 + JumpRipple ×1.8, HUD fade 0.22 Quad Out at reveal + 0.9. Camera:
pivot 4.4, shoulder (3.3, 1.7, 10.5); scope (1.0, 0.6, 0.5); zoom 0.22 in / 0.18 out Cubic Out; FOV = the FieldOfView
setting (Showroom.Camera.matchFov) − the gun's Zoom.FovKick × 0.8; pitch −60.2…65.9°. Grenade: ThrowMath + BombSim +
BlastMath (the match's 140 → 40 curve, full inside 2). Slam: TidalSlamSim (220 inside 8, ring to 60 at 16). Tempest:
InkTempestSim (76 / s ticks in the column). RPG: direct 140, splash 80 → 25 over 10 (linear) to the others. Meter: total /
max(1 s, time since the first hit), counts 0.30 Quad Out.

## My calls (not in the plan; easy to change)

- **Practice cooldowns** in the range: grenade 1 s, ability 2 s (`Kit.Cooldowns`), not the match's 10 / 20 / 16 s.
- **Hold Alt** frees the mouse to click EXIT / BUY (the match uses Alt for its free cursor too); B / Backspace / Esc exit.
- **Gamepad BUY** on D-pad up (PLAN §6 lists no pad key for BUY).
- 1 / 2 / 3 switch to the loadout's primary / secondary / utility gun; G with an RPG in the utility slot takes the RPG in hand.
- Status without the lead's hooks reads "YOURS · range kills don't count" and BUY stays hidden (no ownership data yet).
- First person (CAMERA VIEW = First) hides your avatar and fires from a point at the lower right of the view; the FPS
  template arms (`FpsViewModel`) are **not** in the range yet (owed).

## Found and fixed: Lighting left changed (2026-11-04, ~22:45 UTC)

My first Edit open/close test left `Lighting.Brightness` 2.2 and `EnvironmentDiffuseScale` 0.4 in the place: Lighting
stores float32, so the preset's 2.2 read back 2.2000000477 and the room's exact-compare `restorePlan` skipped it. Restored
at once to the place's values from an older session's snapshot (**Brightness 3, EnvironmentDiffuseScale 1**; every other
property was already back). Fixed twice: `Range.Scene.restorePlan` compares within 1e-4, and the hall's preset is
float32-exact (2.25 / 0.5). Re-tested: open/close leaves 0 Lighting differences.

## Checks done (Edit mode, Studio not drawing: the Mac's screen was locked)

- Every module compiles through FreshRequire.
- Dummies: 120 body + 210 head = 330 total and a splat; AK body / head / limb 34 / 60 / 27; shotgun pellet head at 30
  studs 14; grenade curve; reset back to 200; meter 330 → 110 DPS after 3 s.
- `Range.slots`: Sniper → held Sniper, P Sniper / S Pistol / U Grenade / X TidalSlam; RPG held; Tempest → held AK, X Tempest.
- `Showroom:Open { TryOut }` with stubbed puppet / settings / audio: the range opens synchronously (no wipe in Edit), 4
  dummies at 12 / 25 / 35 / 50 with 200 HP, step bound, scene lit, input bound; `Showroom:Close` runs OnCovered +
  OnClosed, removes `Workspace.InkTestRange`, restores Lighting exactly, `describe().Range` → nil; `TryOutScene = "Room"`
  switches back.
- `Lobby/ShowroomTryOut`: 20 / 4 / 0 — the 4 failures are the room try-out tests, which now get the range by default.
  Fix (spec side, for wf-specs / the lead): set `Room:SetAttribute("TryOutScene", "Room")` around those 4 tests (or in
  `roomWith()`), clear it after.

## Owed (needs a playtest or a drawing Studio)

- Visual pass on screen: the hall, the dummies, the numbers, the HUD layout (Edit captures timed out: screen locked).
- Live: walking + mouse lock + Alt cursor; every gun's firing onto the dummies (zones, the sniper beam's `CastTargets`, the
  shotgun's pellets, the RPG direct + splash); zoom / scope; G / X sims and visuals; T; the exit pad; EXIT and the return to
  Weapons as it was; the wipe in the rarity colour both ways; gamepad and touch; BUY once the lead's hooks are in.
- The FinalWeapons art ids for the HUD (wf-import), then re-run `hud_build.lua`.
- FPS template arms in first person.

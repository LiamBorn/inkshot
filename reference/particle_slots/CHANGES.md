# FXController particle slots: same-frame emissions no longer stack (WIP place, 2026-10-08)

Follow-up to the engine gotcha found in `reference/shot_vfx/CHANGES.md`:
`ParticleEmitter:Emit()` places its particles where the emitter is **when the frame draws**, not at the
call. `FXController.Particles` kept ONE attachment per ink colour and moved it before every emit, so
same-colour effects played in one frame all drew on the last effect's spot: several remote hits,
`PaintImpactBig` records, `CoinSplat` puffs from coins landing together, death bursts, and a death
burst's own ground ring vs its body burst.

## What changed

| Script | Change |
|---|---|
| `StarterPlayerScripts.Client.Controllers.FXController.Particles` | A bank (one per ink colour) now holds up to 16 **slots** (Attachment + that colour's emitters, one per style, made on first use). Each `Emit` takes a slot that has not emitted this frame. A slot that already emitted at exactly the same spot this frame, but not this style, is shared, so a recipe's lines at one spot use one attachment. Otherwise it creates a slot up to the cap, else reuses the least recently used one (counted as `Overflow`, those particles stack). New `Step()` ends the frame. `Particles.new(anchor, maxBanks, clock?, maxSlots?)`: the optional 4th argument is new (default 16). `GetStats()` gains `Slots` and `Overflow`. Public API otherwise unchanged (Emit / SetMaxBanks / SetTimeScale / GetStats / Clear / Destroy). Attachments are named `Bank_<r>_<g>_<b>#<n>`. |
| `StarterPlayerScripts.Client.Controllers.FXController` | Two edits only: (1) `RunService.PreRender:Connect(...)` → `particles:Step()` in `Start()`, after the Heartbeat connection (maid-cleaned); (2) the `GetStats()` fallback table gains `Slots = 0, Overflow = 0`. Nothing coin-related touched. |
| `ServerStorage.Tests.AudioFX["FxUnits.spec"]` | Particles tests updated to the slot structure, plus 3 new tests (see below). |

## Why the frame ends in `PreRender` (measured in Studio, 2026-10-08)

The slot rule "free again next frame" is only exact if the frame counter ticks between the last emit
before a draw and the first emit after it. FX emits come from every phase of a frame: remote events
(hit sparks, paint records, HP drops), `Heartbeat` (wakes, footsteps, glow, coin landings) and the
render step (`CharacterVisualController` at Camera+1 and `WeaponController` at Camera+2 are
`BindToRenderStep` callbacks: bursts, form splashes, muzzle puffs). A tick at the start of FX's own
`Heartbeat` would split a remote-event emit and a `Heartbeat` emit drawn in the same frame into two
"frames", and they could share a slot again.

Order probe in Studio (execute_luau, Edit):
- `BindToRenderStep` callbacks run by priority (−50, 0, 2000, 2001).
- Then all `RenderStepped` connections run, newest first.
- Then all `PreRender` connections run, newest first, whatever order the two events were connected in.
- Edit mode drew only every 4th `Heartbeat`. That explains the shot-VFX note that "even emits a few
  `task.wait()`s apart all landed on the final spot".

No client script uses `PreRender`, so FX's `PreRender` connection is the last Lua before the draw. Every
emission between two draws shares one frame number. If someone later connects to `PreRender` and plays
FX from it, connecting after FXController starts keeps it correct (newest runs first).

## Tests

New in FxUnits.spec:
- three same-colour emits in one frame use three attachments at the three positions; after `Step()` the
  same three are reused (moved), no new instances
- a recipe's lines at one spot share a slot. The same style twice at one spot, or another direction,
  takes another slot. Each keeps its own Speed / SpreadAngle. `SetTimeScale` reaches every slot.
- past the cap (3 in the test) a frame reuses the least recently used slots (`Overflow` 2). The next
  frame has free slots again, and evicting a colour removes all of its slots.

Updated:
- "one bank per colour…" now reuses its emitter across frames (`Step`) and checks Slots / Overflow
- the eviction test steps a frame between emissions; names are `Bank_…#1`
- "instances stay bounded" (the old descendant-count test, `3 + 3 * 2`). At 4 effects a frame the
  slots settle at 3 banks × 2 and stay put through another 400 effects. 400 effects in ONE frame stop
  at 3 × 16 slots, with 352 overflows.

## Verified (2026-10-08, Edit mode)

- Push: every Studio source checked against its pulled checksum first, then pushed and re-checked.
  - Particles: 3043119821 → **4062046764**
  - FxUnits.spec: 504447852 → **3901049167**
  - FXController: 2098274399 → **266023736** (the coin-drop session was told)
- AudioFX: **134 passed, 0 failed, 1 skipped**. FxUnits: 13 / 0 / 0 (9 Particles tests, 3 of them new).
- Full suite: **3471 passed, 0 failed, 89 skipped** (87.7 s).
  - An earlier full run had 1 failure (3470 / 1 / 89, 112 s, throttled). I couldn't see which test: that
    blocking execute_luau call timed out and hung the MCP websocket, so `Failures` never came back.
  - It didn't reproduce. Run the full suite inside `task.spawn` and store the result in an attribute
    (`ServerStorage.DevTools` "ParticleSlotsSuite", removed after); the log only prints the summary line.
- Edit-mode screenshots (`code/preview.lua`): three orange Glob bursts emitted in ONE frame at x = 0 / 8 / 16,
  white balls mark the spots, frozen after 0.25 s.
  - `screens/before_three_bursts_one_spot.jpg`: old module, 1 attachment, all 72 particles on x = 16.
  - `screens/after_three_bursts_three_spots.jpg`: new module, attachments `#1..#3` at 0 / 8 / 16, one burst
    on each ball.

## Live (not my playtest, read-only)

- A playtest started right after the push (TDM on TidewaterPlaza, 23:35–23:36 UTC). The client booted all 20
  units, FXController included, with the new `PreRender` hook. The Studio log shows no FXController /
  Particles errors (only the usual asset / social-API noise).
- Not done yet: a live read of `FXController.DevBridge:Invoke("Stats").Particles` after a minute of play.
  If `Step` ticks, Slots stays small and Overflow ~0. If it never ticked, every bank would sit at 16 slots
  and Overflow would climb.
- Also not done: three same-colour `DeathBurst`s through `DevBridge "Play"` in one call + `FreezeOn`, then
  a capture. That playtest ended after ~40 s before I read anything, and I didn't start one of my own.

## Re-apply after an InkSync / Rojo overwrite

`code/`:
- `before/` (sources before), `new/` (after)
- `apply_fxcontroller.py` (re-patches a fresh FXController; each anchor must match once)
- `apply_fxunits_spec.py` (the same for the spec)
- `FXController.patch`, `FxUnits.spec.patch` (unified diffs)
- `Particles.lua` is a whole-file replacement (`new/Particles.lua`)
- `server.py` (port 8841: GET serves `new/`, POST saves into `received/`)
- `checksum.py`, `strip.py` (script_read dump → exact source)
- `push.lua` (checks every Studio checksum first, then pushes)
- `preview.lua` (the Edit-mode screenshot set-up)

# Test Range: API (wf-range, 2026-11-04)

For **wf-specs** (`TestRange.spec`) and the lead. Status: **design fixed, code being written** — module paths and the calls
below are what will land; numbers come from PLAN §5f / `preview/range.js`. I'll message when the modules are in Studio.

## Where it lives

```
StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom   (shared with the Shop build)
  attribute TryOutScene   "Range" (default: unset = Range) | "Room" (rollback = today's grey try-out room)
  └─ Range            ModuleScript  the Test Range session (open / close / step / exits / describe)
     ├─ Scene         clones ReplicatedStorage.TestRange far from the lobby + its lighting preset (undone on close)
     ├─ Dummies       the four dummies: HP, hit zones, damage, blasts, splat, rise, HitTargets for the renderer
     ├─ Meter         pure: the DPS meter
     ├─ Body          local walker (WASD / stick / jump) + camera (third person shoulder | first person, D27), zoom, arrival
     ├─ Kit           G grenade (BombSim + ThrowMath + BombVisuals) and X ability (TidalSlamSim / InkTempestSim + SpecialVisuals)
     ├─ Hud           the Range frame in PlayerGui.GunPreviewScreen (title, chip, name tag, status, meter, keys, EXIT, BUY,
     │                crosshair + charge ring, scope, HP bars + red Ink hit numbers, touch buttons)
     └─ Input         keys / pad / touch at ContextActionService priority 3090 (the room's), sunk
ReplicatedStorage.TestRange                      Model: the 64 x 170 hall (built once in Edit by build/range/range_build.lua)
StarterGui.UI.GunPreviewScreen.Range             Frame 1,0,1,0, Visible = false (sibling of Screen)
```

No remote, no `Net`, no `FireServer` / `InvokeServer` anywhere under `Showroom.Range` (statically checkable). The only server
contact in the range is BUY, which calls the lobby's own purchase hook (`OpenArgs.TryOutHooks.Buy`, = LobbyController's
`buy(entry)`, the same call the PREVIEW HUD makes today). Range kills / damage / XP never leave the client (D22).

## The switch

`Showroom.tryOutScene() -> "Range" | "Room"` reads the Showroom ModuleScript's attribute `TryOutScene` (anything but "Room"
= "Range"). `Showroom.TryOutScene = "Range"` is the default constant. A try-out (`OpenArgs.TryOut == true`) opens the range
when it says "Range"; a bundle (`BundleId`) always opens the room. If `Showroom.Range` fails to require, or
`ReplicatedStorage.TestRange` is missing, the try-out falls back to the room (one warning). Rollback = set the attribute
to "Room" in Studio (no code change).

## Showroom (existing API, unchanged shape)

The range runs inside the same `Showroom` object LobbyController already holds, so `openRoom` / `closeRoom` /
`ExitRequested` / `Changed` keep working:
- `room:Open(args)` with `args.TryOut == true` and the switch on "Range" → the range opens (the room's TV transition,
  views, turntable and room input are not used). Optional new `OpenArgs` fields (the lead adds them in `openRoom`):
  `TryOutHooks: GunPreviewScreen.TryOutHooks?` (State / Buy / Results: BUY in the range; without them BUY stays hidden) and
  `Loadout: LoadoutRules.Loadout?` (1 / 2 / G / X; default `LoadoutRules.Default`).
- `room:Close(args)`, `room:IsOpen()`, `room:GetState()` (`TryOut = true`, `Open`), `room:SetFiring(on)`,
  `room:Celebrate()`, `room:Destroy()` all reach the range while it is open.
- `room.ExitRequested` fires on EXIT (button, B, Backspace, Esc, the EXIT pad); LobbyController's handler calls
  `closeRoom(true)` exactly as for the room (try-out → back to Weapons as it was, never to a bundle card).
- `Showroom.describe(room).Range` = the range's `Describe()` (below) while it is open or closing, else nil.

## Range (session)

```lua
local Range = require(Showroom.Range)
local session = Range.new({
	View = lobbyView?, CharacterVisualController = cvc, CameraController = cc?,
	OnExit = function() ... end,          -- Showroom passes exitRequested:Fire
})
session:Open(args: Showroom.OpenArgs) -> boolean   -- false = could not open (caller falls back to the room)
session:Close(args: Showroom.CloseArgs?)            -- OnCovered while covered, OnClosed at the end (several callers share one)
session:IsOpen() -> boolean                          -- true from Open until the close is covered
session:GetPhase() -> "Closed" | "Opening" | "Open" | "Closing"
session:SetFiring(on: boolean)                       -- touch FIRE / LobbyController's release on close
session:Reset()                                      -- T: dummies back, ink fades, meter to 0
session:Exit()                                       -- what EXIT does: OnExit()
session:Celebrate()                                  -- after a buy lands (chip flash in the rarity colour)
session:Describe() -> Description
session:Destroy()
```

Transition: the SPAWN splat wipe in the item's rarity colour (D18) through `UiScreens.OpenWipe.Open(inkSplatterScreen, …,
{ Color = face })`. When it can't play (Edit mode / specs: no PlayerGui InkSplatterScreen, or another wipe owns it) the
open and the close run **synchronously**: `OnCovered` → build → reveal → `OnOpened` (close: teardown → `OnCovered` →
`OnClosed`) inside the call. So a spec can open and close in one frame.

`Description`:
```lua
{
	Open = boolean, Phase = string, ItemId = string, SkinId = string, Kind = "Gun" | "Utility" | "Special",
	Tier = "Common" | ..., Color = "hex" (the face colour: chip + wipe), Owned = boolean?, Status = "TRY BEFORE YOU BUY" | "YOURS · range kills don't count",
	View = "Third" | "First", Zoomed = boolean, Scope = boolean,
	Feet = Vector3?, Held = string? (the item in the hands), Slot = "1" | "2" | "G" | "X",
	Dummies = { { Id = "Near" | "Mid" | "Mover" | "Far", Hp = number, Alive = boolean, Distance = number, Total = number } },
	Meter = { Dps = number, Total = number, Heads = number },
	Fire = TestFire:GetStats(), Kit = { Grenades = n, Abilities = n, Busy = boolean },
	Hud = { Shown = boolean, Buy = boolean, Exit = boolean, Keys = string },
	Arrival = { Done = boolean, T = number },
	Network = 0,   -- always 0: calls the range made to any remote (there are none)
}
```

## Dummies (`Showroom.Range.Dummies`)

```lua
Dummies.MaxHp            -- 200 (PlayerConfig.Health.Max = BalanceConfig Rules.HP)
Dummies.Height           -- PlayerConfig.Hurtbox.KidHeight (the match's kid hurtbox, 5.8)
Dummies.Spots            -- { { Id = "Near", Distance = 12, Lane = -5 }, { Id = "Mid", Distance = 25, Lane = 4 },
                         --   { Id = "Mover", Distance = 35, Lane = 13, Strafe = 5 }, { Id = "Far", Distance = 50, Lane = -2 } }
                         -- Distance = studs ahead of the spawn pad (-Z of the range origin), Lane = studs right (+X)
Dummies.StrafeSpeed      -- 1.3 rad/s (x = Lane + Strafe * sin(1.3 t))
Dummies.SinkTime, Dummies.RiseTime, Dummies.PuddleSize   -- 0.30 s, 0.45 s, 3.2 studs
Dummies.HoldTotal        -- 2 s: the hit number's running total window (10-28 / 10-29 rule)

Dummies.new({ Parent: Instance?, Origin: CFrame?, Spots: { Spot }?, Effects: Effects? }) -> Field
	-- Parent nil = the dummy models are built but never parented (detached; specs). Origin = the spawn pad's floor
	-- point, facing down the lanes (default CFrame.identity). Effects (optional) = the goo burst / ink mark drawers.
field:Hit(id: string, amount: number, zone: ("Head" | "Body" | "Limb")?) -> HitResult?
	-- amount is the FINAL damage (already zoned): HP -= amount (floored at 0); nil when the dummy is splatted / unknown
field:Shot(def: any, id: string, base: number, p0: Vector3, p1: Vector3, distance: number?) -> HitResult?
	-- a direct hit like the match: zone = HitZones.ForSegment(p0, p1, feet, Height), damage = Dummies.damageFor(...)
field:HitSegment(p0: Vector3, p1: Vector3, radius: number?) -> (string?, number?)   -- first dummy on the segment, fraction
field:Targets() -> { { Feet: Vector3, Height: number, CombatantId: number } }       -- ProjectileRenderer HitTargets
field:IdOf(combatantId: number) -> string?                                          -- the targets' ids are -1 .. -4
field:Blast(center: Vector3, radius: number, max: number, min: number, full: number?) -> { HitResult }
	-- grenade / RPG splash: no zones; damage = Dummies.blastDamage(distance, radius, max, min, full)
field:Damage(id, amount) -> HitResult?        -- area damage without a zone (Tidal Slam ring, Tempest rain ticks)
field:Step(dt: number)                          -- strafe, hit flash, sink / rise, HP bars
field:Reset()                                   -- every dummy back to 200 (splatted ones rise 0.45 s), marks fade 0.35 s
field:Get(id) -> DummyState?    field:List() -> { DummyState }    field:Destroy()

HitResult  = { Id, Damage, Zone: string?, Hp, Splatted: boolean, Total: number (2 s running total), Head: boolean }
DummyState = { Id, Hp, Alive, Feet: Vector3, Distance, Lane, Total, Model: Model? }

-- pure
Dummies.damageFor(def: any, zone: string?, base: number, distance: number?) -> number
	-- HitZones.Apply(base * HitZones.Falloff(def, distance or 0), zone, def): AK body 34, head 60, limb 27; Sniper 120 / 210
Dummies.blastDamage(distance, radius, max, min, full?) -> number   -- max inside `full`, linear to min at `radius`, 0 beyond
Dummies.strafeX(t, lane, amplitude, speed) -> number
Dummies.zoneOf(p0, p1, feet) -> (string, number)                   -- HitZones.ForSegment with the kid height
```

## Meter (`Showroom.Range.Meter`, pure)

```lua
local meter = Meter.new()
meter:Add(amount: number, head: boolean, now: number)
meter:Read(now: number) -> { Dps: number, Total: number, Heads: number }   -- Dps = Total / max(1, now - firstHit); 0 before a hit
meter:Reset()
Meter.dps(total: number, firstAt: number?, now: number) -> number
```

## Stubbing for specs (Edit mode, nothing in Workspace / Lighting)

Same pattern as `Lobby/ShowroomTryOut.spec` (FreshRequire `_cache[module] = { value = stub }`):
- `Room.Range.Scene` → `{ new = function() return { Open = function() return frames end, Close = function() end,
  GetModel = function() return model end, IsLit = function() return lit end } end, Origin = CFrame.new(0, 3000, 600) }`
  where `frames = { Model = detachedModel, Origin = CFrame, Spawn = CFrame, ExitPad = BasePart?, Bounds = { Min = Vector3,
  Max = Vector3 }, Solids = { BasePart }, Floor = number }`.
- `Room.Range.Input` → `{ new = function(handlers) probe.Handlers = handlers; return { Bind = function() end,
  Unbind = function() end, IsBound = function() return false end } end }` (call `handlers.Action("Reset", true)` etc.).
- `Room.Range.Hud` can stay real: without `PlayerGui.GunPreviewScreen` it is a no-op (Describe().Hud.Shown = false). Or
  stub it with `{ new = function() return { Show = ..., Hide = ..., Step = ..., Inspect = ... } end }`.
- `Controllers.SettingsController`, `Controllers.AudioController` as ShowroomTryOut.spec does.
- `deps.CharacterVisualController` = a stub with `CreateDisplayPuppet(options)` returning a handle table (SetCFrame,
  SetAim, PlayAction, SetWeapon, SetWeaponOffset, SetState, GetAttachment → nil, Destroy).
Action names for `handlers.Action(name, began)`: "Fire", "Zoom", "Reload", "Grenade", "Ability", "Reset", "Exit", "Jump",
"Slot1", "Slot2", "Buy", "Cursor".

## LobbyController edits (asked of the lead; the range works without them, minus BUY and the real loadout)

In `openRoom`, hoist the try-out hooks table into a local and also hand it (and the selected loadout) to `room:Open`:
`TryOutHooks = <the same table hud:Open gets>`, `Loadout = selectedLoadout()`. Exact text in `build/range/LEAD_EDITS.md`.

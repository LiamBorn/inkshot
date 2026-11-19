-- audit-server rollback part 6 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part6") or Instance.new("StringValue")
part.Name = "Part6"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.WeaponService", 404289208, 833221792, {
	{ [==[⇥⇥and ArchetypeRegistry.Exists(definition.Archetype) -- (audit 2026-11-13, round 4: shared#23) the module is there; the server never requires it
]==], [==[⇥⇥and ArchetypeRegistry.Get(definition.Archetype) ~= nil
]==] },
	{ [==[⇥⇥-- (audit 2026-11-13, Lows: server_match#42) only the charge the archetype resolved: a shooter's raw client
⇥⇥-- Charge was echoed to the other players (their shot cues read it)
⇥⇥Charge = resolved.Charge,
]==], [==[⇥⇥Charge = resolved.Charge or fire.Charge,
]==] },
	{ [==[⇥local ok, resolved = pcall(behaviour.Resolve, context, shot)
⇥if not ok then
⇥⇥log:Error("%s behaviour failed to resolve a shot: %s", definition.Archetype, tostring(resolved))
⇥⇥-- (audit 2026-11-13, Lows: server_match#42) a refused shot: the tank ink it paid comes back (a magazine round,
⇥⇥-- like the shot's fire-rate slot, stays spent)
⇥⇥if paidInk > 0 then
⇥⇥⇥CharacterService:AddInk(combatantId, paidInk)
⇥⇥end
⇥⇥return reject(combatantId, "ResolveFailed")
⇥end
⇥if resolved == nil then
⇥⇥if paidInk > 0 then -- (audit 2026-11-13, Lows: server_match#42) as above
⇥⇥⇥CharacterService:AddInk(combatantId, paidInk)
⇥⇥end
⇥⇥return reject(combatantId, "ResolveFailed")
⇥end
]==], [==[⇥local ok, resolved = pcall(behaviour.Resolve, context, shot)
⇥if not ok then
⇥⇥log:Error("%s behaviour failed to resolve a shot: %s", definition.Archetype, tostring(resolved))
⇥⇥return reject(combatantId, "ResolveFailed")
⇥end
⇥if resolved == nil then
⇥⇥return reject(combatantId, "ResolveFailed")
⇥end
]==] },
	{ [==[⇥local usesMagazine = arsenal ~= nil and Arsenal.UsesMagazine(arsenal)
⇥local paidInk = 0 -- (audit 2026-11-13, Lows: server_match#42) the tank ink this shot took (back if Resolve fails)
⇥if usesMagazine then
⇥⇥CharacterService:MarkInkUse(combatantId)
⇥else
⇥⇥local inkCost = if behaviour.InkCost ~= nil then behaviour.InkCost(definition, fire, runtime) else definition.InkCost
⇥⇥if not CharacterService:TryConsumeInk(combatantId, inkCost) then
⇥⇥⇥return reject(combatantId, "NoInk")
⇥⇥end
⇥⇥paidInk = inkCost
⇥end
]==], [==[⇥local usesMagazine = arsenal ~= nil and Arsenal.UsesMagazine(arsenal)
⇥if usesMagazine then
⇥⇥CharacterService:MarkInkUse(combatantId)
⇥else
⇥⇥local inkCost = if behaviour.InkCost ~= nil then behaviour.InkCost(definition, fire, runtime) else definition.InkCost
⇥⇥if not CharacterService:TryConsumeInk(combatantId, inkCost) then
⇥⇥⇥return reject(combatantId, "NoInk")
⇥⇥end
⇥end
]==] },
	{ [==[⇥runtime.Behaviour = behaviour
⇥runtime.ArchetypeState = if behaviour ~= nil and definition ~= nil then behaviour.NewState(definition) else {}
⇥-- (audit 2026-11-13, Lows: server_match#42) an archetype that acts outside fire requests (the Roller's rolling,
⇥-- which Arsenal.CheckFire never sees) declares SlotReadyAt: it gets when the slot in hand may act (its Arsenal
⇥-- ReadyAt, a switch's end) and waits for it, as the client's weapon does
⇥if arsenal ~= nil and runtime.ArchetypeState.SlotReadyAt ~= nil then
⇥⇥runtime.ArchetypeState.SlotReadyAt = arsenal.ReadyAt
⇥end
⇥record.ZoomSince = nil -- (2026-10-07) the zoom belongs to the gun in hand
]==], [==[⇥runtime.Behaviour = behaviour
⇥runtime.ArchetypeState = if behaviour ~= nil and definition ~= nil then behaviour.NewState(definition) else {}
⇥record.ZoomSince = nil -- (2026-10-07) the zoom belongs to the gun in hand
]==] },
	{ [==[⇥⇥setAmmo(combatantId, math.huge)
]==], [==[⇥⇥WeaponService:_SetAmmo(combatantId, math.huge)
]==] },
	{ [==[⇥⇥setAmmo(combatantId, math.huge, index)
]==], [==[⇥⇥self:_SetAmmo(combatantId, math.huge, index)
]==] },
	{ [==[⇥⇥publishArsenal(combatantId, record)
⇥end
end

-- Wave H (Chat 32, specs only): setAmmo for specs.
function WeaponService:_SetAmmo(combatantId: CombatantId, ammo: number, index: number?)
⇥assert(RunService:IsStudio(), "WeaponService:_SetAmmo is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
⇥setAmmo(combatantId, ammo, index)
end

-- Admin panel 2026-10-08 (players helper, additive; CONTRACT.md §1 wave 2): fills every slot's magazine.
-- Each slot goes through setAmmo(id, math.huge, slot): math.huge clamps]==], [==[⇥⇥publishArsenal(combatantId, record)
⇥end
end

-- Admin panel 2026-10-08 (players helper, additive; CONTRACT.md §1 wave 2): fills every slot's magazine.
-- Each slot goes through _SetAmmo(id, math.huge, slot): math.huge clamps]==] },
	{ [==[-- Wave H (Chat 32): ammo of a slot (default: the active one; math.huge = a full magazine),
-- cancelling that slot's running reload, published at once. (audit 2026-11-12, server_match#54) RefillAmmo and
-- Infinite Ink (keepLoaded) call this; the method :_SetAmmo is the Studio-only spec hook.
local function setAmmo(combatantId: CombatantId, ammo: number, index: number?)
]==], [==[-- Wave H (Chat 32, specs only): ammo of a slot (default: the active one; math.huge = a full magazine),
-- cancelling that slot's running reload, published at once.
function WeaponService:_SetAmmo(combatantId: CombatantId, ammo: number, index: number?)
]==] },
	{ [==[function WeaponService:_StepInspects(time: number?)
⇥assert(RunService:IsStudio(), "WeaponService:_StepInspects is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function WeaponService:_StepInspects(time: number?)
]==] },
	{ [==[function WeaponService:_SetSequence(combatantId: CombatantId, stream: string, seq: number)
⇥assert(RunService:IsStudio(), "WeaponService:_SetSequence is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function WeaponService:_SetSequence(combatantId: CombatantId, stream: string, seq: number)
]==] },
	{ [==[function WeaponService:SetLatencyOverride(override: ((player: Player) -> number?)?)
⇥assert(RunService:IsStudio(), "WeaponService:SetLatencyOverride is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function WeaponService:SetLatencyOverride(override: ((player: Player) -> number?)?)
]==] },
	{ [==[function WeaponService:_SetFireSequence(combatantId: CombatantId, seq: number)
⇥assert(RunService:IsStudio(), "WeaponService:_SetFireSequence is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function WeaponService:_SetFireSequence(combatantId: CombatantId, seq: number)
]==] },
	{ [==[function WeaponService:_StepMelee(time: number?): number
⇥assert(RunService:IsStudio(), "WeaponService:_StepMelee is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function WeaponService:_StepMelee(time: number?): number
]==] },
	{ [==[local MAX_MUZZLE_DISTANCE = ValidationConfig.Network.MaxMuzzleOffset + VALIDATION.MuzzleSlack]==], [==[local MAX_MUZZLE_DISTANCE = NetworkConfig.MaxMuzzleOffset + VALIDATION.MuzzleSlack]==] },
	{ [==[local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local VALIDATION = ValidationConfig.Weapon
]==], [==[local VALIDATION = FRAMEWORK.Validation
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
	{ [==[⇥-- Chat 24B (W2 / W7): the archetype judges the shot at its latency-bounded time. (audit 2026-11-12, D2 /
⇥-- server_match#4 #5) never a time ahead of the server's: CheckClock lets a ClientTime run MaxFutureSkew ahead, which
⇥-- would cut a switch, a reload, a cooldown or a wind-up short by that much (Arsenal.CheckFire / Fire, Validate, Resolve)
⇥local timed = anchored(player, fire, time)
⇥if timed.ClientTime > time then
⇥⇥timed = table.clone(timed)
⇥⇥timed.ClientTime = time
⇥end]==], [==[⇥-- Chat 24B (W2 / W7): the archetype judges the shot at its latency-bounded time.
⇥local timed = anchored(player, fire, time)]==] },
} },
{ "ServerScriptService.Server.Services.WeaponService.Archetypes.Charger", 506000596, 2621387327, {
	{ [==[⇥⇥if not state.TriggerHeld and (released == nil or clientTime > released + params.ChargeTolerance) then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local held = math.max(0, clientTime - start + params.ChargeTolerance)]==], [==[⇥⇥if not state.TriggerHeld and (released == nil or request.ClientTime > released + params.ChargeTolerance) then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local held = math.max(0, request.ClientTime - start + params.ChargeTolerance)]==] },
	{ [==[⇥Validate = function(_context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)
⇥⇥local definition = runtime.Definition :: WeaponDefinition
⇥⇥local params = ChargerRules.Params(definition)
⇥⇥-- (audit 2026-11-12, D2 / server_match#4) the charge is judged at a time never ahead of the server's clock
⇥⇥local clientTime = math.min(request.ClientTime, time)]==], [==[⇥Validate = function(_context: ServerContext, runtime: Runtime, request, _time: number): (boolean, string?, string?)
⇥⇥local definition = runtime.Definition :: WeaponDefinition
⇥⇥local params = ChargerRules.Params(definition)]==] },
} },
{ "ServerScriptService.Server.Services.WeaponService.Archetypes.Roller", 2123185326, 2418261698, {
	{ [==[⇥⇥and now >= rollAllowedAt(definition, state)
⇥⇥and now >= (state.SlotReadyAt or -math.huge) -- (audit 2026-11-13, Lows: server_match#42) the slot's switch is over
⇥if not canRoll or root == nil then
]==], [==[⇥⇥and now >= rollAllowedAt(definition, state)
⇥if not canRoll or root == nil then
]==] },
	{ [==[⇥⇥⇥ObservedVelocity = Vector3.zero,
⇥⇥⇥SlotReadyAt = -math.huge, -- (audit 2026-11-13, Lows: server_match#42) WeaponService sets the switch's end
⇥⇥}
]==], [==[⇥⇥⇥ObservedVelocity = Vector3.zero,
⇥⇥}
]==] },
	{ [==[⇥ObservedVelocity: Vector3, -- W6: horizontal feet velocity over RollGateWindow
⇥-- (audit 2026-11-13, Lows: server_match#42) declared here, set by WeaponService (activate): when the slot in hand
⇥-- may act (its Arsenal ReadyAt, a switch's end); -math.huge = nothing to wait for
⇥SlotReadyAt: number?,
}
]==], [==[⇥ObservedVelocity: Vector3, -- W6: horizontal feet velocity over RollGateWindow
}
]==] },
	{ [==[⇥"Stripe" band splats across the drum. Busy (kid refill blocked) while winding up or rolling.
⇥(audit 2026-11-13, Lows: server_match#42) Rolling also waits for the slot's switch to end (SlotReadyAt, set
⇥by WeaponService on a switch), as the client's rolling does.
]==], [==[⇥"Stripe" band splats across the drum. Busy (kid refill blocked) while winding up or rolling.
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
	{ [==[⇥⇥-- (audit 2026-11-12, D2 / server_match#4) the wind-up is judged at a time never ahead of the server's clock
⇥⇥local clientTime = math.min(request.ClientTime, time)
⇥⇥local press = pressFor(definition, state, clientTime)
⇥⇥if press == nil then
⇥⇥⇥return false, "NoPress", "Weapon.Timing"
⇥⇥end
⇥⇥local windup = clientTime - press]==], [==[⇥⇥local press = pressFor(definition, state, request.ClientTime)
⇥⇥if press == nil then
⇥⇥⇥return false, "NoPress", "Weapon.Timing"
⇥⇥end
⇥⇥local windup = request.ClientTime - press]==] },
	{ [==[⇥Validate = function(context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)]==], [==[⇥Validate = function(context: ServerContext, runtime: Runtime, request, _time: number): (boolean, string?, string?)]==] },
} },
{ "ServerScriptService.Server.Services.WeaponService.Archetypes.Splatling", 1511205842, 2143612495, {
	{ [==[⇥⇥if start == nil or clientTime < start - params.StreamTolerance then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local released = state.ReleasedAt
⇥⇥if not state.TriggerHeld and (released == nil or clientTime > released + params.ChargeTolerance) then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local allowed = SplatlingRules.ChargeAt(definition, clientTime - start + params.ChargeTolerance)]==], [==[⇥⇥if start == nil or request.ClientTime < start - params.StreamTolerance then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local released = state.ReleasedAt
⇥⇥if not state.TriggerHeld and (released == nil or request.ClientTime > released + params.ChargeTolerance) then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local allowed = SplatlingRules.ChargeAt(definition, request.ClientTime - start + params.ChargeTolerance)]==] },
	{ [==[⇥⇥local stream = streamFor(definition, state, clientTime)
⇥⇥if stream ~= nil then]==], [==[⇥⇥local stream = streamFor(definition, state, request.ClientTime)
⇥⇥if stream ~= nil then]==] },
	{ [==[⇥Validate = function(_context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)
⇥⇥local definition = runtime.Definition :: WeaponDefinition
⇥⇥local params = SplatlingRules.Params(definition)
⇥⇥-- (audit 2026-11-12, D2 / server_match#4) the spin-up is judged at a time never ahead of the server's clock
⇥⇥local clientTime = math.min(request.ClientTime, time)]==], [==[⇥Validate = function(_context: ServerContext, runtime: Runtime, request, _time: number): (boolean, string?, string?)
⇥⇥local definition = runtime.Definition :: WeaponDefinition
⇥⇥local params = SplatlingRules.Params(definition)]==] },
} },
{ "ServerStorage.Tests.Security.WeaponTiming.spec", 3364019628, 3919646211, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
	{ [==[Variant = "FlickVertical" }, press + params.FlickWindup))).toBe(]==], [==[Variant = "FlickVertical" }, fake.Now))).toBe(]==] },
	{ [==[⇥⇥⇥⇥{ ClientTime = press + params.FlickWindup, Variant = "FlickVertical" },
⇥⇥⇥⇥press + params.FlickWindup -- (audit 2026-11-12, D2) arrives at its ClientTime
⇥⇥⇥)]==], [==[⇥⇥⇥⇥{ ClientTime = press + params.FlickWindup, Variant = "FlickVertical" },
⇥⇥⇥⇥fake.Now
⇥⇥⇥)]==] },
	{ [==[⇥⇥⇥⇥-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime
⇥⇥⇥⇥return roller.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = "Flick" }, math.max(fake.Now, clientTime))]==], [==[⇥⇥⇥⇥return roller.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = "Flick" }, fake.Now)]==] },
	{ [==[⇥⇥⇥⇥-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime (Validate never looks past the server clock)
⇥⇥⇥⇥return charger.Validate(fake.Context, runtime, { ClientTime = clientTime, Charge = charge }, math.max(fake.Now, clientTime))]==], [==[⇥⇥⇥⇥return charger.Validate(fake.Context, runtime, { ClientTime = clientTime, Charge = charge }, fake.Now)]==] },
} },
{ "ServerStorage.Tests.Weapons.Archetypes.Charger.spec", 1513454322, 2266541073, {
	{ [==[⇥⇥⇥⇥-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime (Validate never looks past the server clock)
⇥⇥⇥⇥return behaviour.Validate(fake.Context, runtime, { ClientTime = clientTime, Charge = charge }, math.max(fake.Now, clientTime))]==], [==[⇥⇥⇥⇥return behaviour.Validate(fake.Context, runtime, { ClientTime = clientTime, Charge = charge }, fake.Now)]==] },
} },
{ "ServerStorage.Tests.Weapons.Archetypes.Roller.spec", 3335064441, 2250436272, {
	{ [==[⇥⇥⇥⇥-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime (Validate never looks past the server clock)
⇥⇥⇥⇥return behaviour.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = variant or "Flick" }, math.max(fake.Now, clientTime))]==], [==[⇥⇥⇥⇥return behaviour.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = variant or "Flick" }, fake.Now)]==] },
} },
{ "ServerStorage.Tests.Weapons.Archetypes.Splatling.spec", 3100249029, 2607736795, {
	{ [==[⇥⇥t.expect((select(2, behaviour.Validate(fake.Context, runtime, late, late.ClientTime)))).toBe("NotCharging")]==], [==[⇥⇥t.expect((select(2, behaviour.Validate(fake.Context, runtime, late, fake.Now)))).toBe("NotCharging")]==] },
	{ [==[⇥⇥t.expect((select(2, behaviour.Validate(fake.Context, runtime, extra, extra.ClientTime)))).toBe("BurstShots") -- (audit 2026-11-12, D2) arrives at its ClientTime]==], [==[⇥⇥t.expect((select(2, behaviour.Validate(fake.Context, runtime, extra, fake.Now)))).toBe("BurstShots")]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Powers", 3923907311, 1589911653, {
	{ [==[-- A new round starts: only powers still ON count against the next round.
function Powers.ResetRound()
⇥table.clear(usedThisRound)
end

-- (audit 2026-11-12, D3 / server_meta#8 #9) Turns every power off: every player's (only the non-admins' when
-- `exceptAdmins`) and every bot's, one SetForPlayer / SetForCombatant each (Changed fires, so the effects undo).
-- Returns how many powers it turned off.
function Powers.ClearAll(exceptAdmins: boolean?): number
⇥local cleared = 0
⇥local users: { number } = {}
⇥for userId in byUser do
⇥⇥table.insert(users, userId)
⇥end
⇥for _, userId in users do
⇥⇥local player = playerOf[userId]
⇥⇥if player ~= nil and not (exceptAdmins == true and player:GetAttribute("IsAdmin") == true) then
⇥⇥⇥local names: { string } = {}
⇥⇥⇥for name in byUser[userId] or {} do
⇥⇥⇥⇥table.insert(names, name)
⇥⇥⇥end
⇥⇥⇥for _, name in names do
⇥⇥⇥⇥if Powers.SetForPlayer(player, name, nil) then
⇥⇥⇥⇥⇥cleared += 1
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥end
⇥local bots: { number } = {}
⇥for combatantId in byCombatant do
⇥⇥table.insert(bots, combatantId)
⇥end
⇥for _, combatantId in bots do
⇥⇥local names: { string } = {}
⇥⇥for name in byCombatant[combatantId] or {} do
⇥⇥⇥table.insert(names, name)
⇥⇥end
⇥⇥for _, name in names do
⇥⇥⇥if Powers.SetForCombatant(combatantId, name, nil) then
⇥⇥⇥⇥cleared += 1
⇥⇥⇥end
⇥⇥end
⇥end
⇥return cleared
end]==], [==[-- A new round starts: only powers still ON count against the next round.
function Powers.ResetRound()
⇥table.clear(usedThisRound)
end]==] },
	{ [==[function Powers.UsedThisRound(player: Player): boolean
⇥-- (audit 2026-11-12, D3 / server_meta#9) any player, not only admins
⇥if usedThisRound[player.UserId] == true then]==], [==[function Powers.UsedThisRound(player: Player): boolean
⇥if player:GetAttribute("IsAdmin") ~= true then
⇥⇥return false
⇥end
⇥if usedThisRound[player.UserId] == true then]==] },
	{ [==[⇥⇥(audit 2026-11-12, D3 / server_meta#9) every player counts, admin or not: a non-admin an admin gave a power earns
⇥⇥nothing for that round either (this reverses the review fix of 2026-10-14). Spectate (watching) is not using a power.
⇥(audit 2026-11-12, D3 / server_meta#8 #9) Powers.ClearAll(exceptAdmins?) -> number   turns every power off (every
⇥⇥player's, or only the non-admins' and bots', and every bot's), each through SetForPlayer / SetForCombatant so the effects
⇥⇥undo: AdminService calls it when a ranked match starts and (exceptAdmins) when the last admin leaves.]==], [==[⇥⇥(review fix 2026-10-14) only IsAdmin players count: a non-admin an admin gave a power keeps their rewards.
⇥⇥Spectate (watching) is not using a power.]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Actions", 2662408759, 4099405130, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
	{ [==[⇥-- (audit 2026-11-12, D3 / server_meta#8 #9 #46) Ends every freeze (the body is handed back) and every fly: a ranked
⇥-- match starts, or (exceptAdmins: an admin's own stay) the last admin left. Returns how many it ended.
⇥function actions.ReleaseAll(exceptAdmins: boolean?): number
⇥⇥local function kept(player: any): boolean
⇥⇥⇥if exceptAdmins ~= true or player == nil then
⇥⇥⇥⇥return false
⇥⇥⇥end
⇥⇥⇥local ok, admin = pcall(function(): any
⇥⇥⇥⇥return player:GetAttribute("IsAdmin")
⇥⇥⇥end)
⇥⇥⇥return ok and admin == true
⇥⇥end
⇥⇥local ended = 0
⇥⇥local ids: { number } = {}
⇥⇥for id in frozen do
⇥⇥⇥table.insert(ids, id)
⇥⇥end
⇥⇥for _, id in ids do
⇥⇥⇥local entry = frozen[id]
⇥⇥⇥if entry ~= nil and not kept(entry.Player) and pcall(releaseFreeze, id, true) then
⇥⇥⇥⇥ended += 1
⇥⇥⇥end
⇥⇥end
⇥⇥table.clear(ids)
⇥⇥for id in flying do
⇥⇥⇥table.insert(ids, id)
⇥⇥end
⇥⇥for _, id in ids do
⇥⇥⇥local entry = flying[id]
⇥⇥⇥if entry ~= nil and not kept(entry.Player) and pcall(stopFly, id, true) then
⇥⇥⇥⇥ended += 1
⇥⇥⇥end
⇥⇥end
⇥⇥return ended
⇥end

⇥-- Drops this instance's fly / freeze bookkeeping and lifecycle connections (no attribute or state writes;
⇥-- pending bot settle exemptions end now).
⇥function actions.Reset()]==], [==[⇥-- Drops this instance's fly / freeze bookkeeping and lifecycle connections (no attribute or state writes;
⇥-- pending bot settle exemptions end now).
⇥function actions.Reset()]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 6 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"

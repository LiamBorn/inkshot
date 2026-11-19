local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.SecurityService.ValidationConfig", 2184587333, 1439841537, {
	{ [==[⇥⇥FlightPullBack = true,
⇥⇥-- (audit 2026-11-14, round 8: server_match#50 noclip) switch, OFF (false = today: no wall check). true: continuous client
⇥⇥-- motion (a moving sample at most NoclipMaxGap after the previous movement: a stall catch-up's straight line is not
⇥⇥-- its path) whose straight path passes THROUGH solid geometry is a teleport: reported (Movement.Teleport, Medium) and
⇥⇥-- pulled back to the last validated position. Solid = what the squid collider collides with, at the squid ball's
⇥⇥-- centre height (grates, rails, characters and non-colliding parts never count); through = the exit face roughly
⇥⇥-- opposite the entry face (NoclipOppositeDot: not a corner or an edge a chord clipped), or the path ending at least
⇥⇥-- NoclipMinDepth inside the solid. One raycast per judged sample, a second only after a hit. Bots, grace windows,
⇥⇥-- exemptions and scripted states: never. A walk-through whose first sample inside lands shallower than
⇥⇥-- NoclipMinDepth is missed (the next samples start inside the part, which a raycast does not see).
⇥⇥NoclipCheck = false,
⇥⇥NoclipMaxGap = 0.25, -- s: a sample at most this long after the previous movement is judged (continuous motion)
⇥⇥NoclipOppositeDot = -0.7, -- the entry and exit normals' dot at most this: through a wall
⇥⇥NoclipMinDepth = 0.1, -- studs: a path ending inside solid geometry at least this far behind the entry face
]==], [==[⇥⇥FlightPullBack = true,
]==] },
} },
{ "ServerScriptService.Server.Services.MovementValidationService.MovementValidator", 1500353453, 2660607478, {
	{ [==[⇥⇥-- (audit 2026-11-14, round 8: server_match#50 noclip) ValidationConfig.Movement.NoclipCheck: continuous motion (at most
⇥⇥-- NoclipMaxGap after the previous movement; a stall catch-up's straight line is not its path) through solid geometry
⇥⇥-- (the probe) is a teleport: reported and pulled back like the one above. Bots: never.
⇥⇥local noclipProbe = self._noclipProbe
⇥⇥if self._noclipCheck and noclipProbe ~= nil and not track.ServerDriven and still <= V.NoclipMaxGap then
⇥⇥⇥local blocked, wall = noclipProbe(id, last.Position, position)
⇥⇥⇥if blocked then
⇥⇥⇥⇥if pending ~= nil and now < track.CorrectionUntil then
⇥⇥⇥⇥⇥return demote, pending -- M1: the client has not received the pull-back yet: pull back again, silently
⇥⇥⇥⇥end
⇥⇥⇥⇥self._report(
⇥⇥⇥⇥⇥id,
⇥⇥⇥⇥⇥"Movement.Teleport",
⇥⇥⇥⇥⇥"Medium",
⇥⇥⇥⇥⇥string.format("moved %.1f studs through solid geometry (%s)", displacement, wall or "solid geometry")
⇥⇥⇥⇥)
⇥⇥⇥⇥track.Correction = last.Position
⇥⇥⇥⇥track.CorrectionUntil = now + SECURITY.CorrectionHold
⇥⇥⇥⇥track.LastMoveTime = now -- the client moves on from the pull-back target once it has it
⇥⇥⇥⇥track.SpeedStrikes = 0
⇥⇥⇥⇥track.AirSince = nil
⇥⇥⇥⇥track.MoveSpeed = 0
⇥⇥⇥⇥track.HoldEnd = -math.huge
⇥⇥⇥⇥distrust(track, now)
⇥⇥⇥⇥return demote, last.Position
⇥⇥⇥end
⇥⇥end
⇥⇥-- (2026-10-12) the catch-up after a stall (or a stand): it anchors the speed windows below (Hold: the average
]==], [==[⇥⇥-- (2026-10-12) the catch-up after a stall (or a stand): it anchors the speed windows below (Hold: the average
]==] },
	{ [==[function MovementValidator.SetFence(self: Validator, fence: Fence?)
⇥self._fence = fence
end

-- (audit 2026-11-14, round 8: server_match#50 noclip) installs (or with nil removes) the probe Observe asks while
-- NoclipCheck is on (see the header).
function MovementValidator.SetNoclipProbe(self: Validator, probe: NoclipProbe?)
⇥self._noclipProbe = probe
end

--[[
⇥(audit 2026-11-14, round 8: server_match#50 noclip) Whether the straight path from `origin` to `target` passes
⇥THROUGH solid geometry as `raycast` sees it: the forward cast hits, and then either the backward cast from `target`
⇥hits a face roughly opposite the entry face (the normals' dot at most `oppositeDot`: through a wall, not a corner or
⇥an edge a long chord clipped), or finds nothing because `target` is inside the solid, at least `minDepth` behind the
⇥entry face. Returns (true, the hit part's name) or (false, nil). One cast, a second only after a hit.
]]
function MovementValidator.ThroughWall(
⇥raycast: Raycast,
⇥origin: Vector3,
⇥target: Vector3,
⇥oppositeDot: number,
⇥minDepth: number
): (boolean, string?)
⇥local path = target - origin
⇥local entry, entryNormal, entryPart = raycast(origin, path)
⇥if entry == nil or entryNormal == nil then
⇥⇥return false, nil
⇥end
⇥local exit, exitNormal = raycast(target, -path)
⇥local through = false
⇥if exit ~= nil and exitNormal ~= nil then
⇥⇥through = entryNormal:Dot(exitNormal) <= oppositeDot
⇥else
⇥⇥through = (target - entry):Dot(-entryNormal) >= minDepth
⇥end
⇥if not through then
⇥⇥return false, nil
⇥end
⇥local name = if entryPart ~= nil then (entryPart :: any).Name else nil
⇥return true, if type(name) == "string" then name else "solid geometry"
end
]==], [==[function MovementValidator.SetFence(self: Validator, fence: Fence?)
⇥self._fence = fence
end
]==] },
	{ [==[⇥⇥_flightPullBack = V.FlightPullBack,
⇥⇥_noclipCheck = V.NoclipCheck, -- (audit 2026-11-14, round 8: server_match#50 noclip)
⇥⇥_noclipProbe = nil,
⇥} :: ValidatorData, MovementValidator)
]==], [==[⇥⇥_flightPullBack = V.FlightPullBack,
⇥} :: ValidatorData, MovementValidator)
]==] },
	{ [==[⇥_flightPullBack: boolean, -- server_match#22 FlightPullBack
⇥-- (audit 2026-11-14, round 8: server_match#50 noclip) NoclipCheck's copy (a spec turns it on) and the probe (SetNoclipProbe)
⇥_noclipCheck: boolean,
⇥_noclipProbe: NoclipProbe?,
}
]==], [==[⇥_flightPullBack: boolean, -- server_match#22 FlightPullBack
}
]==] },
	{ [==[export type Fence = (combatantId: CombatantId, position: Vector3) -> boolean
-- (audit 2026-11-14, round 8: server_match#50 noclip) true = the straight path between two root positions passes through solid
-- geometry (the service: ThroughWall over its squid-collider raycast), with what it hit
export type NoclipProbe = (combatantId: CombatantId, from: Vector3, to: Vector3) -> (boolean, string?)
-- (audit 2026-11-14, round 8: server_match#50 noclip) a raycast as MovementTypes.Environment has it
export type Raycast = (origin: Vector3, direction: Vector3) -> (Vector3?, Vector3?, Instance?)
]==], [==[export type Fence = (combatantId: CombatantId, position: Vector3) -> boolean
]==] },
	{ [==[⇥  #22 a second flight report without touching the ground pulls back to the last grounded position. Bots: never.
⇥  (audit 2026-11-14, round 8: server_match#50 noclip) switch ValidationConfig.Movement.NoclipCheck, OFF:
⇥  #50 continuous motion whose straight path passes through solid geometry (SetNoclipProbe; the service's probe is
⇥      ThroughWall) is a teleport: reported (Movement.Teleport, Medium) and pulled back. Bots, grace windows,
⇥      exemptions, scripted states and stall catch-ups (more than NoclipMaxGap since the last movement): never.
]==], [==[⇥  #22 a second flight report without touching the ground pulls back to the last grounded position. Bots: never.
]==] },
} },
{ "ServerScriptService.Server.Services.MovementValidationService", 3512266855, 3271643116, {
	{ [==[⇥environment = MovementEnvironment.new({})
⇥-- (audit 2026-11-14, round 8: server_match#50 noclip) the probe (the validator asks it only while NoclipCheck is on)
⇥noclipEnvironment = MovementEnvironment.new({})
⇥validator:SetNoclipProbe(noclipProbe)
]==], [==[⇥environment = MovementEnvironment.new({})
]==] },
	{ [==[⇥root.AssemblyLinearVelocity = Vector3.zero
⇥root.CFrame = root.CFrame.Rotation + target
end

--[[
⇥(audit 2026-11-14, round 8: server_match#50 noclip) MovementValidator's noclip probe, asked only while
⇥ValidationConfig.Movement.NoclipCheck is on: the straight path between two root positions, at the squid ball's height
⇥and with the squid collider's collision group (grates and rails never count, nor characters or non-colliding parts),
⇥passes through solid geometry (MovementValidator.ThroughWall). Its own environment: the shared one keeps each
⇥sample's form.
]]
local function noclipProbe(_id: CombatantId, from: Vector3, to: Vector3): (boolean, string?)
⇥noclipEnvironment.ApplyForm("Squid") -- a no-op once the squid group is applied
⇥return MovementValidator.ThroughWall(
⇥⇥noclipEnvironment.Raycast,
⇥⇥from + NOCLIP_LIFT,
⇥⇥to + NOCLIP_LIFT,
⇥⇥V.NoclipOppositeDot,
⇥⇥V.NoclipMinDepth
⇥)
end
]==], [==[⇥root.AssemblyLinearVelocity = Vector3.zero
⇥root.CFrame = root.CFrame.Rotation + target
end
]==] },
	{ [==[local feetOffset = CharacterRig.GetFeetOffset()
-- (audit 2026-11-14, round 8: server_match#50 noclip) the probe runs at the squid ball's centre above the feet (every gap
-- a squid fits through is open at that height): this far from the root (feetOffset above the feet)
local SQUID_FORM = CharacterRig.GetFormExtents("Squid")
local NOCLIP_LIFT = Vector3.new(0, SQUID_FORM.Bottom + SQUID_FORM.Radius - feetOffset, 0)
]==], [==[local feetOffset = CharacterRig.GetFeetOffset()
]==] },
	{ [==[local environment: MovementEnvironment.RobloxEnvironment = nil :: any
-- (audit 2026-11-14, round 8: server_match#50 noclip) the noclip probe's own environment (the squid form)
local noclipEnvironment: MovementEnvironment.RobloxEnvironment = nil :: any
]==], [==[local environment: MovementEnvironment.RobloxEnvironment = nil :: any
]==] },
	{ [==[⇥(audit 2026-11-14, round 8: server_match#50 noclip) ValidationConfig.Movement.NoclipCheck (OFF): the validator's noclip
⇥probe (noclipProbe, MovementValidator.ThroughWall): with the switch on, a client move whose path passes through solid
⇥geometry is pulled back as a teleport.
⇥Owner: Chat 03 (ink sampling, squid rules, latency fix: Chat 06; forms, grates: Chat 06B).
]==], [==[⇥Owner: Chat 03 (ink sampling, squid rules, latency fix: Chat 06; forms, grates: Chat 06B).
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "NoclipCheck.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("NoclipCheck.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")

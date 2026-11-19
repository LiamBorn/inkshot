--!strict
--[[
	JumpMarkers — every client's view of every Super Jump from SuperJumpEvent (INKWAVE 53b9aa3
	src/game/actor.js:745-746, src/fx/fxHooks.js:458-465, src/net/netmatch.js:386): the landing marker
	is public, enemies see it too.
	  * Charge: a marker (ring + light column) at the target, in the jumper's ink colour; with
	    TargetCombatantId (Chat 28) it follows the teammate until the launch snapshots the spot.
	  * Launch: the marker moves to the snapshotted landing spot; a ring pulse (MarkerRadius) is emitted
	    every MarkerPeriod and fades over MarkerLife until the landing time.
	  * Land / Cancel: the marker goes; the map mark lingers MarkerLinger.
	  * (audit 2026-11-12) A Charge whose Launch / Cancel was lost goes CHARGE_LOST s after its charge time.
	World visuals are client-only HandleAdornments on Workspace.Terrain (no parts, no physics), pooled.
	(teleport, 2026-10-09, the user's request; reference/teleport_vfx/CHANGES.md) With `effects` (MapController wires
	ProjectileRenderer's ink VFX: the look of the user's commSplats2 pack; tuning in ShotVfxConfig.SuperJump):
	  * the flight: the jumper draws the ink rounds' trail (thin for the jumper's own camera), with teardrops hanging
	    along the arc and ink-mesh goo dripping off; it follows the visible body (the arc from the event while the
	    body isn't streamed in);
	  * the launch: an ink splash pointing up and a flat swirl ripple on the ground;
	  * the marker: an ink column with teardrops and specks rising from its ring (ShotVfx Field) replaces the light
	    column, and flat swirl ripples replace the ring pulses, in the charge too (the ring stays: the warning);
	  * the landing: the big splat (swirl, specks, sparks, globs), a ring of globs racing out along the ground and a
	    swirl ripple, once the visible jumper comes down (LandWait at most after the Land event).
	Without `effects` it draws the old marker only.
	`GetMarks` feeds the tactical map and the minimap.
	Owner: Chat 13 (private helper of MapController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)

type SuperJumpEvent = NetTypes.SuperJumpEvent

local CONFIG = PlayerConfig.SuperJump
local INK = ShotVfxConfig.SuperJump
local FOLDER_NAME = "InkSuperJumpMarkers"
local COLUMN_HEIGHT = 90
local COLUMN_RADIUS = 0.35
local RING_THICKNESS = 0.9
local RING_HEIGHT = 0.12
local MARKER_LIFT = 0.2
local MAX_PULSES = 24
local UP = Vector3.yAxis
local TRAIL_KEY = "superjump:"
local FIELD_KEY = "jumpmarker:"
local CHARGE_LOST = 5 -- (audit 2026-11-12, client_gameplay#20) s past the charge time: the Launch / Cancel was lost

export type Mark = {
	CombatantId: number,
	Phase: "Charge" | "Launch" | "Done",
	Position: Vector3, -- feet point of the (expected) landing
	From: Vector3?,
	StartTime: number,
	LandTime: number?,
	Color: Color3,
	EndsAt: number?, -- server time after which the mark disappears (Done)
	TargetId: number?, -- (Chat 28) the teammate a charge follows (nil = spawn pad / fixed spot)
}

-- (teleport) ProjectileRenderer's ink VFX, as MapController hands them over (every call is cosmetic).
export type Effects = {
	Carry: (key: string, position: Vector3, color: Color3, preset: string) -> (),
	Drop: (key: string) -> (),
	Drip: (position: Vector3, velocity: Vector3, color: Color3, width: number, style: string) -> (),
	Splat: (position: Vector3, normal: Vector3, color: Color3, size: number) -> (),
	Ring: (center: Vector3, radius: number, color: Color3) -> (),
	Spray: (position: Vector3, direction: Vector3, color: Color3, set: string, scale: number, range: number?) -> (),
	Field: (key: string, position: Vector3, radius: number, color: Color3, preset: string) -> (),
	Muzzle: (position: Vector3, direction: Vector3, color: Color3, scale: number) -> (),
}

type Marker = {
	Ring: CylinderHandleAdornment,
	Column: CylinderHandleAdornment,
}

type Pulse = {
	Ring: CylinderHandleAdornment,
	Born: number,
	Busy: boolean,
}

-- (teleport) a jump in the air: its ink follows the jumper until it comes down
type Flight = {
	From: Vector3,
	To: Vector3,
	StartTime: number,
	LandTime: number,
	Color: Color3,
	Mine: boolean, -- the local player's own jump (thin trail: the camera rides behind)
	Last: Vector3?, -- where the ink was last frame
	Drops: number, -- studs flown since the last teardrops
	Goo: number, -- studs flown since the last goo drop
	LandBy: number?, -- Land seen: the landing plays when the jumper is down, or at this server time
}

export type JumpMarkers = {
	OnEvent: (self: JumpMarkers, event: SuperJumpEvent, color: Color3) -> (),
	Step: (self: JumpMarkers, now: number) -> (),
	GetMarks: (self: JumpMarkers) -> { Mark },
	GetMark: (self: JumpMarkers, combatantId: number) -> Mark?,
	Destroy: (self: JumpMarkers) -> (),
}

local JumpMarkers = {}

-- (Chat 28) What the map says when the server refuses or cancels your jump (SuperJumpEvent.Reason).
local REASON_TEXT: { [string]: string } = {
	TargetDead = "Your teammate was splatted",
	TargetLost = "Your teammate was splatted",
	TargetJumping = "Your teammate is super jumping",
	TargetUntrusted = "Can't jump to that teammate right now",
	NotTeammate = "You can only jump to teammates",
	NoSpawn = "No spawn point to jump to",
	ControlsLocked = "Can't super jump right now",
	State = "Can't super jump from here",
	Busy = "Already super jumping",
	NoCharacter = "Can't super jump right now",
	PlansDisabled = "Super Jump plans are off in this mode",
	PlanNeedsTeammate = "Pick a teammate to jump to",
	PlanTargetLost = "Super Jump plan cancelled",
	PlanExpired = "Super Jump plan cancelled",
}

-- Friendly text for a refusal / cancel reason, nil for reasons that need no message.
function JumpMarkers.reasonText(reason: any): string?
	if type(reason) ~= "string" then
		return nil
	end
	return REASON_TEXT[reason]
end

-- (teleport) The jump's feet point at server time `now`: the server's arc (SuperJumpService.SuperJumpMath, same
-- PlayerConfig.SuperJump rules) = lerp(from, to, easeInOut(k)) + up * sin(pi * k^ArcExponent) * apex.
function JumpMarkers.arcPoint(from: Vector3, to: Vector3, startTime: number, landTime: number, now: number): Vector3
	local duration = landTime - startTime
	local k = if duration > 0 then math.clamp((now - startTime) / duration, 0, 1) else 1
	if k ~= k then
		k = 1
	end
	local ease = if k < 0.5 then 2 * k * k else 1 - (-2 * k + 2) ^ 2 / 2
	local apex = CONFIG.ApexBase + CONFIG.ApexPerStud * (to - from).Magnitude
	return from:Lerp(to, ease) + UP * (math.sin(math.pi * (k ^ CONFIG.ArcExponent)) * apex)
end

local function flatRing(parent: Instance, radius: number, inner: number): CylinderHandleAdornment
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Name = "Ring"
	ring.Adornee = Workspace.Terrain
	ring.Radius = radius
	ring.InnerRadius = inner
	ring.Height = RING_HEIGHT
	ring.AlwaysOnTop = false
	ring.ZIndex = 1
	ring.Transparency = 0.2
	ring.Visible = false
	ring.Parent = parent
	return ring
end

-- A CylinderHandleAdornment's axis is its CFrame's LookVector: lay rings flat (axis up).
local function flatCFrame(position: Vector3): CFrame
	return CFrame.new(position) * CFrame.Angles(math.rad(90), 0, 0)
end

local function finite(v: Vector3?): boolean
	return v ~= nil and v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e9 and math.abs(v.Y) < 1e9 and math.abs(v.Z) < 1e9
end

-- `resolveFeet` (Chat 28): a combatant's current feet point, so a charge marker follows its teammate (and, with
-- effects, the flight's ink follows the visible jumper). `effects` / `localId` (teleport): the ink VFX and the
-- local player's combatant id.
function JumpMarkers.new(
	resolveFeet: ((combatantId: number) -> Vector3?)?,
	effects: Effects?,
	localId: (() -> number?)?
): JumpMarkers
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = Workspace

	local marks: { [number]: Mark } = {}
	local markers: { [number]: Marker } = {}
	local pulses: { Pulse } = {}
	local lastPulse: { [number]: number } = {}
	local flights: { [number]: Flight } = {}
	local lastNow: number? = nil

	-- every ink call is cosmetic: a failure must never stop the markers (the map reads them)
	local function ink(name: string, ...: any)
		local fx = effects
		if fx == nil then
			return
		end
		local fn = (fx :: any)[name]
		if type(fn) == "function" then
			pcall(fn, ...)
		end
	end

	local function markerFor(id: number): Marker
		local existing = markers[id]
		if existing ~= nil then
			return existing
		end
		local ring = flatRing(folder, CONFIG.MarkerRadius, CONFIG.MarkerRadius - RING_THICKNESS)
		local column = Instance.new("CylinderHandleAdornment")
		column.Name = "Column"
		column.Adornee = Workspace.Terrain
		column.Radius = COLUMN_RADIUS
		column.Height = COLUMN_HEIGHT
		column.AlwaysOnTop = false
		column.Transparency = 0.55
		column.Visible = false
		column.Parent = folder
		local created: Marker = { Ring = ring, Column = column }
		markers[id] = created
		return created
	end

	local function hideMarker(id: number)
		local marker = markers[id]
		if marker ~= nil then
			marker.Ring.Visible = false
			marker.Column.Visible = false
		end
	end

	-- A finished jump releases its marker (combatant ids are never reused).
	local function releaseMarker(id: number)
		local marker = markers[id]
		if marker ~= nil then
			markers[id] = nil
			marker.Ring:Destroy()
			marker.Column:Destroy()
		end
	end

	local function emitPulse(position: Vector3, color: Color3, now: number)
		local slot: Pulse? = nil
		for _, pulse in pulses do
			if not pulse.Busy then
				slot = pulse
				break
			end
		end
		if slot == nil then
			if #pulses >= MAX_PULSES then
				return
			end
			local created: Pulse = { Ring = flatRing(folder, CONFIG.MarkerRadius, CONFIG.MarkerRadius - RING_THICKNESS), Born = now, Busy = false }
			table.insert(pulses, created)
			slot = created
		end
		local pulse = slot :: Pulse
		pulse.Busy = true
		pulse.Born = now
		pulse.Ring.Color3 = color
		pulse.Ring.CFrame = flatCFrame(position + Vector3.new(0, MARKER_LIFT, 0))
		pulse.Ring.Visible = true
	end

	-- (teleport) the flight's ink stops; `landed` plays the landing where it came down
	local function finishFlight(id: number, landed: boolean)
		local flight = flights[id]
		if flight == nil then
			return
		end
		flights[id] = nil
		ink("Drop", TRAIL_KEY .. id)
		if landed then
			local to = flight.To
			ink("Splat", to, UP, flight.Color, INK.LandSize)
			ink("Ring", to, CONFIG.MarkerRadius, flight.Color)
			ink("Spray", to + UP * 0.1, UP, flight.Color, "JumpRipple", INK.RippleScale, INK.Range)
		end
	end

	-- (teleport) one frame of a flight: the trail follows the jumper; teardrops and goo fall off it
	local function stepFlight(id: number, flight: Flight, now: number, dt: number)
		local feet = if resolveFeet ~= nil then resolveFeet(id) else nil
		if not finite(feet) then
			feet = JumpMarkers.arcPoint(flight.From, flight.To, flight.StartTime, flight.LandTime, now)
		end
		local landBy = flight.LandBy
		if landBy ~= nil and (now >= landBy or ((feet :: Vector3) - flight.To).Magnitude <= INK.LandNear) then
			finishFlight(id, true)
			return
		end
		local at = (feet :: Vector3) + UP * INK.Lift
		ink("Carry", TRAIL_KEY .. id, at, flight.Color, if flight.Mine then INK.SelfTrail else INK.Trail)
		local last = flight.Last
		flight.Last = at
		if last == nil then
			return
		end
		local moved = (at - last).Magnitude
		if moved < 1e-3 or moved > INK.MaxFlightSpeed * math.max(dt, 1 / 30) then
			return -- standing still, or a snap: no ink along it
		end
		local direction = (at - last) / moved
		flight.Drops += moved
		if flight.Drops >= INK.DropsEvery then
			flight.Drops = 0
			ink("Spray", at, -direction, flight.Color, "JumpTrail", 1, INK.Range)
		end
		flight.Goo += moved
		if flight.Goo >= INK.GooEvery then
			flight.Goo = math.min(flight.Goo - INK.GooEvery, INK.GooEvery)
			local velocity = if dt > 0 then direction * (moved / dt) else Vector3.zero
			ink("Drip", at, velocity, flight.Color, INK.GooWidth, "JumpGoo")
		end
	end

	local self: JumpMarkers
	self = {
		OnEvent = function(_self: JumpMarkers, event: SuperJumpEvent, color: Color3)
			local id = event.CombatantId
			if type(id) ~= "number" then
				return
			end
			local phase = event.Phase
			if phase == "Charge" then
				local to = event.To or event.From
				if to == nil then
					return
				end
				local targetId = event.TargetCombatantId
				marks[id] = {
					CombatantId = id,
					Phase = "Charge",
					Position = to,
					From = event.From,
					StartTime = event.StartTime,
					LandTime = nil,
					Color = color,
					EndsAt = nil,
					TargetId = if type(targetId) == "number" then targetId else nil,
				}
				lastPulse[id] = -math.huge
			elseif phase == "Launch" then
				local to = event.To
				if to == nil then
					return
				end
				marks[id] = {
					CombatantId = id,
					Phase = "Launch",
					Position = to,
					From = event.From,
					StartTime = event.StartTime,
					LandTime = event.LandTime,
					Color = color,
					EndsAt = nil,
				}
				lastPulse[id] = -math.huge
				-- (teleport) the jump's ink: a splash where it leaves, then the flight
				local from = event.From
				local landTime = event.LandTime
				if effects ~= nil and finite(from) and finite(to) and type(landTime) == "number" then
					finishFlight(id, false)
					local start = from :: Vector3
					ink("Muzzle", start + UP * 0.3, UP, color, INK.LaunchScale)
					ink("Spray", start + UP * 0.1, UP, color, "JumpRipple", INK.RippleScale, INK.Range)
					local mine = false
					if localId ~= nil then
						local ok, own = pcall(localId)
						mine = ok and own == id
					end
					flights[id] = {
						From = start,
						To = to,
						StartTime = event.StartTime,
						LandTime = landTime,
						Color = color,
						Mine = mine,
						Last = nil,
						Drops = 0,
						Goo = 0,
						LandBy = nil,
					}
				end
			elseif phase == "Land" or phase == "Cancel" then
				local mark = marks[id]
				if mark ~= nil then
					mark.Phase = "Done"
					mark.EndsAt = Workspace:GetServerTimeNow() + (if phase == "Land" then CONFIG.MarkerLinger else 0)
				end
				hideMarker(id)
				lastPulse[id] = nil
				local flight = flights[id]
				if flight ~= nil then
					if phase == "Land" then
						-- (teleport) the landing splashes when the visible jumper comes down (the body replicates a
						-- little behind the server's event)
						if finite(event.To) then
							flight.To = event.To :: Vector3
						end
						flight.LandBy = Workspace:GetServerTimeNow() + INK.LandWait
					else
						finishFlight(id, false)
					end
				end
			end
		end,

		Step = function(_self: JumpMarkers, now: number)
			local dt = if lastNow ~= nil then math.clamp(now - (lastNow :: number), 0, 0.1) else 0
			lastNow = now
			for id, mark in marks do
				if mark.Phase == "Done" then
					if mark.EndsAt == nil or now >= mark.EndsAt then
						marks[id] = nil
						releaseMarker(id)
					end
					continue
				end
				local followed = mark.TargetId
				if mark.Phase == "Charge" and followed ~= nil and resolveFeet ~= nil then
					-- (Chat 28) the landing follows the teammate until the launch snapshots it
					local feet = resolveFeet(followed)
					if feet ~= nil then
						mark.Position = feet
					end
				end
				local marker = markerFor(id)
				local base = mark.Position + Vector3.new(0, MARKER_LIFT, 0)
				local pulse = 0.5 + 0.5 * math.sin((now - mark.StartTime) * 12)
				marker.Ring.CFrame = flatCFrame(base)
				marker.Ring.Color3 = mark.Color
				marker.Ring.Transparency = 0.15 + 0.25 * pulse
				marker.Ring.Visible = true
				if effects ~= nil then
					-- (teleport) the ink column with rising teardrops instead of the light column, swirl ripples
					-- instead of the ring pulses (in the charge too)
					marker.Column.Visible = false
					ink("Field", FIELD_KEY .. id, mark.Position, CONFIG.MarkerRadius, mark.Color, INK.Field)
					local every = if mark.Phase == "Launch" then INK.PulseEvery.Launch else INK.PulseEvery.Charge
					if now - (lastPulse[id] or -math.huge) >= every then
						lastPulse[id] = now
						ink("Spray", base, UP, mark.Color, "JumpRipple", INK.PulseScale, INK.Range)
					end
				else
					marker.Column.CFrame = flatCFrame(base + Vector3.new(0, COLUMN_HEIGHT / 2, 0))
					marker.Column.Color3 = mark.Color
					marker.Column.Visible = true
				end
				local landTime = mark.LandTime
				if mark.Phase == "Launch" and landTime ~= nil and now < landTime then
					if effects == nil and now - (lastPulse[id] or -math.huge) >= CONFIG.MarkerPeriod then
						lastPulse[id] = now
						emitPulse(mark.Position, mark.Color, now)
					end
				elseif mark.Phase == "Launch" and landTime ~= nil and now > landTime + 1 then
					-- the Land event was lost: expire the marker
					mark.Phase = "Done"
					mark.EndsAt = now
				elseif mark.Phase == "Charge" and now > mark.StartTime + CONFIG.ChargeTime + CHARGE_LOST then
					-- (audit 2026-11-12, client_gameplay#20) the Launch / Cancel was lost: expire the charge's ring
					mark.Phase = "Done"
					mark.EndsAt = now
					hideMarker(id)
					lastPulse[id] = nil
				end
			end
			for _, pulse in pulses do
				if pulse.Busy then
					local age = (now - pulse.Born) / CONFIG.MarkerLife
					if age >= 1 or age < 0 then
						pulse.Busy = false
						pulse.Ring.Visible = false
					else
						local radius = CONFIG.MarkerRadius * (0.35 + 0.65 * age)
						pulse.Ring.Radius = radius
						pulse.Ring.InnerRadius = math.max(0, radius - RING_THICKNESS)
						pulse.Ring.Transparency = 0.1 + 0.9 * age
					end
				end
			end
			-- (teleport) flights; one whose Land event was lost ends a second after its landing time
			for id, flight in flights do
				if now > flight.LandTime + 1 then
					finishFlight(id, true)
				else
					stepFlight(id, flight, now, dt)
				end
			end
		end,

		GetMarks = function(_self: JumpMarkers): { Mark }
			local list: { Mark } = {}
			for _, mark in marks do
				table.insert(list, mark)
			end
			table.sort(list, function(a: Mark, b: Mark): boolean
				return a.CombatantId < b.CombatantId
			end)
			return list
		end,

		GetMark = function(_self: JumpMarkers, combatantId: number): Mark?
			return marks[combatantId]
		end,

		Destroy = function(_self: JumpMarkers)
			for id in flights do
				ink("Drop", TRAIL_KEY .. id)
			end
			table.clear(flights)
			table.clear(marks)
			table.clear(markers)
			table.clear(pulses)
			folder:Destroy()
		end,
	}
	return self
end

return JumpMarkers

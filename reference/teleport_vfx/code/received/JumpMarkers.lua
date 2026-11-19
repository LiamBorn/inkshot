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
	World visuals are client-only HandleAdornments on Workspace.Terrain (no parts, no physics), pooled.
	`GetMarks` feeds the tactical map and the minimap.
	Owner: Chat 13 (private helper of MapController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)

type SuperJumpEvent = NetTypes.SuperJumpEvent

local CONFIG = PlayerConfig.SuperJump
local FOLDER_NAME = "InkSuperJumpMarkers"
local COLUMN_HEIGHT = 90
local COLUMN_RADIUS = 0.35
local RING_THICKNESS = 0.9
local RING_HEIGHT = 0.12
local MARKER_LIFT = 0.2
local MAX_PULSES = 24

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

type Marker = {
	Ring: CylinderHandleAdornment,
	Column: CylinderHandleAdornment,
}

type Pulse = {
	Ring: CylinderHandleAdornment,
	Born: number,
	Busy: boolean,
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

-- `resolveFeet` (Chat 28): a combatant's current feet point, so a charge marker follows its teammate.
function JumpMarkers.new(resolveFeet: ((combatantId: number) -> Vector3?)?): JumpMarkers
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = Workspace

	local marks: { [number]: Mark } = {}
	local markers: { [number]: Marker } = {}
	local pulses: { Pulse } = {}
	local lastPulse: { [number]: number } = {}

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
			elseif phase == "Land" or phase == "Cancel" then
				local mark = marks[id]
				if mark ~= nil then
					mark.Phase = "Done"
					mark.EndsAt = Workspace:GetServerTimeNow() + (if phase == "Land" then CONFIG.MarkerLinger else 0)
				end
				hideMarker(id)
				lastPulse[id] = nil
			end
		end,

		Step = function(_self: JumpMarkers, now: number)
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
				marker.Column.CFrame = flatCFrame(base + Vector3.new(0, COLUMN_HEIGHT / 2, 0))
				marker.Column.Color3 = mark.Color
				marker.Column.Visible = true
				local landTime = mark.LandTime
				if mark.Phase == "Launch" and landTime ~= nil and now < landTime then
					if now - (lastPulse[id] or -math.huge) >= CONFIG.MarkerPeriod then
						lastPulse[id] = now
						emitPulse(mark.Position, mark.Color, now)
					end
				elseif mark.Phase == "Launch" and landTime ~= nil and now > landTime + 1 then
					-- the Land event was lost: expire the marker
					mark.Phase = "Done"
					mark.EndsAt = now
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
			table.clear(marks)
			table.clear(markers)
			table.clear(pulses)
			folder:Destroy()
		end,
	}
	return self
end

return JumpMarkers

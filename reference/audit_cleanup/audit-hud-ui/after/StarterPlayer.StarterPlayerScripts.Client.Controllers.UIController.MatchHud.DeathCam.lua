--!strict
--[[
	DeathCam — the camera while the viewer is splatted (Chat 40; WAVE_H §1 "Death flow"). It puts
	CameraController in its Spectate mode (CameraController/ModeRigs: a short look at the splat spot, then a
	smooth third-person follow behind and above the killer, looking where they look, with the gameplay
	camera's collision) and keeps the target current every frame:

	  Killer    the killer is present, alive and has a character root  -> follow them
	  LastSeen  the killer died, left or lost their character after being followed -> orbit their last position
	            (latched: the cam stays there for the rest of this death, even if they come back)
	  Spot      no killer (environment, sea, self-splat) or a killer never seen -> a slow orbit of the splat spot

	It only TAKES the camera from Follow (the lobby's / menus' Scripted or Overview cameras win) and only GIVES
	it back while it is still in Spectate. Stop(true) is the cut back to the player under the respawn
	splatter's cover; Stop(false) blends back (the death ended some other way).
	Owner: Chat 40.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

export type Target = "Killer" | "LastSeen" | "Spot"

-- What chooseTarget decides from (pure; the object gathers it every frame).
export type TargetFacts = {
	KillerId: number?,
	LocalId: number?,
	KillerPresent: boolean, -- the killer's record exists
	KillerAlive: boolean,
	HasRoot: boolean, -- their character root is in the world
	Lost: boolean, -- they were followed and lost earlier in this death
	Seen: boolean, -- a last position of theirs is known
}

export type Options = {
	Camera: any?, -- CameraController: GetMode, SetMode(mode, instant?), SetSpectateTarget(position?, focus?)
	FindRoot: ((combatantId: number) -> BasePart?)?, -- default: players' characters and Workspace.BotCharacters
}

type Store = {
	Get: (self: any, id: number?) -> any,
}

type Fields = {
	_options: Options,
	_active: boolean,
	_spot: Vector3?,
	_killerId: number?,
	_localId: number?,
	_target: Target?,
	_lost: boolean,
	_lastSeen: Vector3?,
	_root: BasePart?,
	_rootSearchAt: number,
	_applied: { Target: Target?, Root: BasePart?, Spot: Vector3? },
}

local ROOT_SEARCH_GAP = 0.25 -- seconds between searches for a killer root that is not in the world
local CHARACTER_ID = Keys.CharacterAttributes.CombatantId

local DeathCam = {}
DeathCam.__index = DeathCam

export type DeathCam = typeof(setmetatable({} :: Fields, DeathCam))

-- The death cam's target (see the header).
function DeathCam.chooseTarget(facts: TargetFacts): Target
	local killer = facts.KillerId
	if killer == nil or killer == facts.LocalId then
		return "Spot"
	end
	if not facts.Lost and facts.KillerPresent and facts.KillerAlive and facts.HasRoot then
		return "Killer"
	end
	return if facts.Seen then "LastSeen" else "Spot"
end

local function rootOf(model: Instance): BasePart?
	if not model:IsA("Model") then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart
end

-- A combatant's gameplay root: player characters and bot characters carry the CombatantId attribute.
function DeathCam.findRoot(combatantId: number): BasePart?
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil and character:GetAttribute(CHARACTER_ID) == combatantId then
			return rootOf(character)
		end
	end
	local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if bots ~= nil then
		for _, model in bots:GetChildren() do
			if model:GetAttribute(CHARACTER_ID) == combatantId then
				return rootOf(model)
			end
		end
	end
	return nil
end

function DeathCam.new(options: Options): DeathCam
	local fields: Fields = {
		_options = options,
		_active = false,
		_spot = nil,
		_killerId = nil,
		_localId = nil,
		_target = nil,
		_lost = false,
		_lastSeen = nil,
		_root = nil,
		_rootSearchAt = -math.huge,
		_applied = { Target = nil, Root = nil, Spot = nil },
	}
	return setmetatable(fields, DeathCam)
end

local function cameraMode(camera: any): string?
	local ok, mode = pcall(function(): any
		return camera:GetMode()
	end)
	return if ok and type(mode) == "string" then mode else nil
end

local function call(camera: any, method: string, ...: any)
	local ok, err = pcall(camera[method], camera, ...)
	if not ok then
		warn("[MatchHud] DeathCam " .. method .. " failed: " .. tostring(err))
	end
end

--[[
	The viewer was splatted at `spot` by `killerId` (nil: nobody). Called again for the same death when better
	facts arrive (the elimination message after the record's Alive): the target is refined, the cam goes on.
	Returns true while the cam runs.
]]
function DeathCam.Start(self: DeathCam, spot: Vector3, killerId: number?, localId: number?): boolean
	if self._active then
		self._spot = spot
		if killerId ~= self._killerId then
			self._killerId = killerId
			self._root = nil
			self._rootSearchAt = -math.huge
			self._lost = false
			self._lastSeen = nil
			self._target = nil
		end
		self._localId = localId
		return true
	end
	local camera = self._options.Camera
	if camera == nil or cameraMode(camera) ~= "Follow" then
		return false -- the lobby / menus / a scripted camera own it
	end
	self._active = true
	self._spot = spot
	self._killerId = killerId
	self._localId = localId
	self._target = nil
	self._lost = false
	self._lastSeen = nil
	self._root = nil
	self._rootSearchAt = -math.huge
	self._applied = { Target = nil, Root = nil, Spot = nil }
	call(camera, "SetSpectateTarget", spot, nil)
	call(camera, "SetMode", "Spectate")
	return true
end

function DeathCam.IsActive(self: DeathCam): boolean
	return self._active
end

-- The killer's root: an injected FindRoot is asked every frame (specs); the default search is cached,
-- re-validated every frame and repeated at most every ROOT_SEARCH_GAP seconds.
local function killerRoot(self: DeathCam, killerId: number, now: number): BasePart?
	local inject = self._options.FindRoot
	if inject ~= nil then
		local ok, found = pcall(inject, killerId)
		return if ok and typeof(found) == "Instance" and found:IsA("BasePart") then found else nil
	end
	local root = self._root
	if root ~= nil then
		local model = root.Parent
		if model ~= nil and root:IsDescendantOf(Workspace) and model:GetAttribute(CHARACTER_ID) == killerId then
			return root
		end
		self._root = nil
	end
	if now - self._rootSearchAt < ROOT_SEARCH_GAP then
		return nil
	end
	self._rootSearchAt = now
	local ok, found = pcall(DeathCam.findRoot, killerId)
	root = if ok and typeof(found) == "Instance" and found:IsA("BasePart") then found else nil
	self._root = root
	return root
end

-- Keeps the camera's spectate target current (`now` in seconds, any clock).
function DeathCam.Step(self: DeathCam, store: Store, now: number)
	if not self._active then
		return
	end
	local camera = self._options.Camera
	if camera == nil then
		return
	end
	if cameraMode(camera) ~= "Spectate" then
		-- someone else took the camera (lobby, scripted shots): the death cam is over for this death
		self._active = false
		-- (2026-11-12, audit client_ui_hud#58) and its target goes: CameraController drops the killer's root from its
		-- spectate slot (only that slot; the camera's mode stays the new owner's)
		self._root = nil
		call(camera, "SetSpectateTarget", nil, nil)
		return
	end
	local killerId = self._killerId
	local entry = if killerId ~= nil then store:Get(killerId) else nil
	local root: BasePart? = nil
	if killerId ~= nil and killerId ~= self._localId and not self._lost then
		root = killerRoot(self, killerId, now)
	end
	local target: Target = DeathCam.chooseTarget({
		KillerId = killerId,
		LocalId = self._localId,
		KillerPresent = entry ~= nil and entry.Present == true,
		KillerAlive = entry ~= nil and entry.Alive == true,
		HasRoot = root ~= nil,
		Lost = self._lost,
		Seen = self._lastSeen ~= nil,
	})
	if self._target == "Killer" and target ~= "Killer" then
		self._lost = true -- latched: stay on their last position
	end
	self._target = target
	if target == "Killer" and root ~= nil then
		self._lastSeen = root.Position
	end
	local spot = if target == "LastSeen" then self._lastSeen else self._spot
	local focus = if target == "Killer" then root else nil
	local applied = self._applied
	if applied.Target ~= target or applied.Root ~= focus or applied.Spot ~= spot then
		applied.Target = target
		applied.Root = focus
		applied.Spot = spot
		call(camera, "SetSpectateTarget", spot, focus)
	end
end

--[[
	The death is over: the camera goes back to the player (`instant`: a cut, under the respawn cover; else the
	camera's own blend). Only while the camera is still in Spectate (someone else may own it by now).
]]
function DeathCam.Stop(self: DeathCam, instant: boolean)
	local wasActive = self._active
	self._active = false
	self._root = nil
	local camera = self._options.Camera
	if not wasActive or camera == nil then
		return
	end
	if cameraMode(camera) == "Spectate" then
		call(camera, "SetMode", "Follow", instant)
	end
	call(camera, "SetSpectateTarget", nil, nil)
end

function DeathCam.Inspect(self: DeathCam): { [string]: any }
	return {
		Active = self._active,
		Target = self._target,
		KillerId = self._killerId,
		Lost = self._lost,
		Spot = self._spot,
		LastSeen = self._lastSeen,
		Root = if self._root ~= nil then (self._root :: BasePart):GetFullName() else nil,
	}
end

return DeathCam

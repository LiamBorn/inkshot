--!strict
--[[
	Showroom.Character — the player's own INKWAVE character in the weapon showroom (weapon showroom, 2026-10-08;
	PLAN.md §5, S2; stream D): a CharacterVisualController display puppet (UserId = the local player: their avatar, the
	ink backpack, both halves of the held gun, its skin through Puppet:SetWeaponModel) standing on the room's
	CharacterPoint, seen in third person like gameplay.
	  * Aim: the character aims at a point (the cursor's / stick's point on the back wall): DisplayPuppet:SetAim with
	    the world yaw / pitch from its chest (Framework.ChestHeightKid), so the head follows it and shots raised by the
	    match's "Fire" action point there. The aim pose is held while the trigger is down (PlayAction "AimStart" /
	    "AimEnd") or a motion asks for it.
	  * Motions (Showroom.Motion, procedural, no animation assets): Draw on spawn and on an item switch, Inspect, Reload
	    stretched to the magazine's ReloadTime. Each frame the motion's pose overrides the cursor aim by its Weight,
	    turns the body (SetCFrame about the feet) and poses the held gun (SetWeaponOffset). A cancelled motion fades out
	    over FadeTime instead of snapping.
	  * Hidden (Item Only view): the puppet waits HiddenDrop studs under the floor (out of view, still loaded).
	  * Muzzle: the arsenal guns sit yawed GunYaw (16 deg) inside their models and Grip.Muzzle is not at the barrel
	    tip (stream A, A_NOTES.md): shots leave the measured tip (MuzzleTips, grip space) or, for the other guns, the
	    Muzzle attachment turned GunYaw about the gun body's centre (within ~0.07 studs of the measured tips).

	  Character.new(cvc) -> Character
	  c:Spawn(feet, item, color) -> boolean   c:SetItem(item)   c:Play(kind, duration?)   c:Cancel()   c:IsPlaying(kind?)
	  c:SetAimTarget(point?)   c:SetTrigger(down)   c:Fire()   c:SetHidden(hidden)   c:Step(dt) -> Motion.Pose
	  c:GetMuzzle() -> (Vector3?, Vector3?)   c:GetChest() -> Vector3   c:GetFocus() -> Vector3   c:Destroy()
	(2026-11-04, FinalWeapons Test Range, wf-range) c:SetFeet(feet) moves the character (the walker: its facing is the
	feet's look; the puppet's run animation follows the anchor's motion); c:SetAirborne(air) = DisplayPuppet:SetState
	KidAir / KidGround (jumps and the Super Jump landing). The room never calls them.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

local Motion = require(script.Parent.Motion)

local Character = {}

Character.FadeTime = 0.15
Character.HiddenDrop = 600
Character.ChestHeight = WeaponConfig.Framework.ChestHeightKid
Character.MaxAimPitch = math.rad(55)
Character.GunYaw = math.rad(16) -- the guns' yaw inside their models (barrel toward the grip's -X side)
-- the barrel tips measured on the meshes by stream A (grip space)
Character.MuzzleTips = table.freeze({
	InkAK = Vector3.new(-0.364, 0.439, -2.050),
	InkPistol = Vector3.new(-0.256, 0.564, -1.572),
} :: { [string]: Vector3 })

-- The barrel tip in grip space: the measured tip, else the Muzzle attachment (grip space) turned GunYaw about the
-- gun body's centre (grip space).
function Character.tipOffset(weaponId: string?, muzzle: Vector3, bodyCentre: Vector3?): Vector3
	local exact = if weaponId ~= nil then Character.MuzzleTips[weaponId] else nil
	if exact ~= nil then
		return exact
	end
	if bodyCentre == nil then
		return muzzle
	end
	local turned = CFrame.Angles(0, Character.GunYaw, 0):VectorToWorldSpace(muzzle - bodyCentre)
	return bodyCentre + turned
end

export type Item = { ItemId: string, SkinId: string }

export type Character = {
	Spawn: (self: Character, feet: CFrame, item: Item, color: Color3) -> boolean,
	SetItem: (self: Character, item: Item) -> (),
	Play: (self: Character, kind: Motion.Kind, duration: number?) -> (),
	Cancel: (self: Character) -> (),
	IsPlaying: (self: Character, kind: Motion.Kind?) -> boolean,
	SetAimTarget: (self: Character, point: Vector3?) -> (),
	SetTrigger: (self: Character, down: boolean) -> (),
	Fire: (self: Character) -> (),
	SetHidden: (self: Character, hidden: boolean) -> (),
	SetFeet: (self: Character, feet: CFrame) -> (), -- (2026-11-04, Test Range) the walker moves it
	SetAirborne: (self: Character, air: boolean) -> (), -- (2026-11-04, Test Range) KidAir / KidGround
	SetColor: (self: Character, color: Color3) -> (),
	Step: (self: Character, dt: number) -> Motion.Pose,
	GetMuzzle: (self: Character) -> (Vector3?, Vector3?),
	GetChest: (self: Character) -> Vector3,
	GetFocus: (self: Character) -> Vector3,
	GetModel: (self: Character) -> Model?,
	GetState: (self: Character) -> { [string]: any },
	Destroy: (self: Character) -> (),
}

-- Roblox yaw / pitch of a direction (Spread.ToYawPitch's convention: + yaw turns left).
function Character.yawPitch(direction: Vector3): (number, number)
	local unit = if direction.Magnitude > 1e-6 then direction.Unit else Vector3.new(0, 0, -1)
	return math.atan2(-unit.X, -unit.Z), math.asin(math.clamp(unit.Y, -1, 1))
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

function Character.new(cvc: any): Character
	local display: any = nil
	local feet = CFrame.identity
	local facing = 0
	local item: Item? = nil
	local color = Color3.fromRGB(178, 240, 44)
	local target: Vector3? = nil
	local trigger = false
	local holding = false
	local hidden = false
	local kind: Motion.Kind? = nil
	local elapsed = 0
	local duration = 1
	local fading: Motion.Pose? = nil
	local fadeT = 0
	local last: Motion.Pose = Motion.rest()

	local self = {} :: Character

	local function call(method: string, ...: any)
		local current = display
		if current == nil then
			return
		end
		local fn = current[method]
		if type(fn) == "function" then
			pcall(fn, current, ...)
		end
	end

	local function setHold(wanted: boolean)
		if wanted ~= holding then
			holding = wanted
			call("PlayAction", if wanted then "AimStart" else "AimEnd")
		end
	end

	function self.Spawn(_self: Character, at: CFrame, wanted: Item, ink: Color3): boolean
		self:Destroy()
		feet = at
		facing = Character.yawPitch(at.LookVector)
		item = wanted
		color = ink
		local player = Players.LocalPlayer
		local ok, result = pcall(function(): any
			return cvc:CreateDisplayPuppet({
				CFrame = at,
				UserId = if player ~= nil then player.UserId else nil,
				WeaponId = wanted.ItemId,
				Skin = wanted.SkinId,
				Color = ink,
				Emote = "None",
				-- Parent stays the CharacterVisuals folder: a pooled puppet must never be destroyed with the room
			})
		end)
		if not ok or result == nil then
			warn("[Showroom] display character failed: " .. tostring(result))
			return false
		end
		display = result
		holding = false
		self:Play("Draw")
		return true
	end

	function self.SetItem(_self: Character, wanted: Item)
		item = wanted
		call("SetWeapon", wanted.ItemId, wanted.SkinId)
		self:Play("Draw")
	end

	function self.Play(_self: Character, motion: Motion.Kind, length: number?)
		if kind ~= nil then
			fading = last
			fadeT = 0
		end
		kind = motion
		elapsed = 0
		duration = Motion.duration(motion, length)
	end

	function self.Cancel(_self: Character)
		if kind ~= nil then
			fading = last
			fadeT = 0
			kind = nil
		end
	end

	function self.IsPlaying(_self: Character, which: Motion.Kind?): boolean
		if kind == nil then
			return false
		end
		return which == nil or which == kind
	end

	function self.SetAimTarget(_self: Character, point: Vector3?)
		target = point
	end

	function self.SetTrigger(_self: Character, down: boolean)
		trigger = down
	end

	function self.Fire(_self: Character)
		call("PlayAction", "Fire")
	end

	function self.SetHidden(_self: Character, value: boolean)
		hidden = value
	end

	-- (2026-11-04, Test Range) the walker's feet and facing (the next Step places the puppet there)
	function self.SetFeet(_self: Character, at: CFrame)
		feet = at
		facing = Character.yawPitch(at.LookVector)
	end

	-- (2026-11-04, Test Range) the kid on the ground or in the air (the animator times jumps and landings)
	function self.SetAirborne(_self: Character, air: boolean)
		local ok, ids = pcall(function(): any
			return (require(ReplicatedStorage.Shared.Types.CharacterState) :: any).Id
		end)
		if ok and type(ids) == "table" then
			call("SetState", if air then ids.KidAir else ids.KidGround)
		end
	end

	function self.SetColor(_self: Character, ink: Color3)
		color = ink
		call("SetColor", ink)
	end

	function self.Step(_self: Character, dt: number): Motion.Pose
		local step = if dt == dt and dt > 0 then math.min(dt, 0.1) else 0
		local pose = Motion.rest()
		if kind ~= nil then
			elapsed += step
			local u = elapsed / math.max(duration, 1e-3)
			pose = Motion.sample(kind :: Motion.Kind, u)
			if u >= 1 then
				kind = nil
			end
		end
		local fade = fading
		if fade ~= nil then
			fadeT += step
			local w = fadeT / Character.FadeTime
			if w >= 1 then
				fading = nil
			else
				-- the cancelled pose fades into whatever plays now
				pose = Motion.blend(fade, pose, w)
			end
		end
		last = pose
		local current = display
		if current == nil then
			return pose
		end
		-- the cursor aim, relative to the body's facing
		local chest = feet.Position + Vector3.new(0, Character.ChestHeight, 0)
		local aimYaw, aimPitch = 0, 0
		local point = target
		if point ~= nil then
			local yaw, pitch = Character.yawPitch(point - chest)
			aimYaw = wrap(yaw - facing)
			aimPitch = math.clamp(pitch, -Character.MaxAimPitch, Character.MaxAimPitch)
		end
		local w = math.clamp(pose.Weight, 0, 1)
		local relYaw = aimYaw + (pose.AimYaw - aimYaw) * w
		local relPitch = aimPitch + (pose.AimPitch - aimPitch) * w
		local body = pose.BodyYaw
		local stand = feet * CFrame.Angles(0, body, 0)
		if hidden then
			stand = stand - Vector3.new(0, Character.HiddenDrop, 0)
		end
		call("SetCFrame", stand)
		call("SetAim", facing + body + relYaw, relPitch)
		call("SetWeaponOffset", if pose.Gun == CFrame.identity then nil else pose.Gun)
		setHold(not hidden and (trigger or pose.Hold))
		return pose
	end

	function self.GetMuzzle(_self: Character): (Vector3?, Vector3?)
		local current = display
		if current == nil or hidden then
			return nil, nil
		end
		local ok, attachment = pcall(function(): any
			return current:GetAttachment("Muzzle")
		end)
		if ok and typeof(attachment) == "Instance" and attachment:IsA("Attachment") then
			local grip = attachment.Parent
			if grip ~= nil and grip:IsA("BasePart") then
				local body = if grip.Parent ~= nil then grip.Parent:FindFirstChild("Dark") else nil
				local centre = if body ~= nil and body:IsA("BasePart") then grip.CFrame:PointToObjectSpace(body.Position) else nil
				local tip = Character.tipOffset(if item ~= nil then (item :: Item).ItemId else nil, attachment.Position, centre)
				local forward = grip.CFrame:VectorToWorldSpace(CFrame.Angles(0, Character.GunYaw, 0).LookVector)
				return grip.CFrame:PointToWorldSpace(tip), forward
			end
			return attachment.WorldPosition, nil
		end
		return nil, nil
	end

	function self.GetChest(_self: Character): Vector3
		return feet.Position + Vector3.new(0, Character.ChestHeight, 0)
	end

	-- the inspect dolly's target: the held gun (its muzzle's part), else the chest
	function self.GetFocus(_self: Character): Vector3
		local muzzle = self:GetMuzzle()
		if muzzle ~= nil then
			return muzzle:Lerp(self:GetChest(), 0.5)
		end
		return self:GetChest()
	end

	function self.GetModel(_self: Character): Model?
		local current = display
		return if current ~= nil then current.Model else nil
	end

	function self.GetState(_self: Character): { [string]: any }
		return {
			Spawned = display ~= nil,
			Item = if item ~= nil then (item :: Item).ItemId .. "/" .. (item :: Item).SkinId else nil,
			Motion = kind,
			MotionTime = elapsed,
			MotionDuration = duration,
			Hidden = hidden,
			Holding = holding,
			Trigger = trigger,
			Selection = if display ~= nil and type(display.GetSelection) == "function" then display:GetSelection() else nil,
			Color = color:ToHex(),
		}
	end

	function self.Destroy(_self: Character)
		local current = display
		display = nil
		kind = nil
		fading = nil
		holding = false
		if current ~= nil then
			pcall(function()
				current:SetWeaponOffset(nil)
				current:SetAim(nil, nil)
				current:Destroy()
			end)
		end
	end

	return self
end

return table.freeze(Character)

--!strict
--[[
	Showroom.Range.ViewGun — first person in the Test Range (FinalWeapons PLAN D27, wf-range 2026-11-04): with the CAMERA
	VIEW setting on First, the range shows the match's first-person look: the FPS template arms
	(CharacterVisualController.FpsViewModel: Idle / Equip / Shoot / Reload, the bob, aiming down sights) holding a copy of
	the item's own gun in its skin (LobbyController.WeaponModels.clone), placed each frame at the grip the rig returns, so
	shots leave the barrel on screen (GetMuzzle: the measured tip, Showroom.Character.tipOffset). Guns without a rig (none
	in the arsenal today) show nothing in hand.

	  ViewGun.new(options?) -> ViewGun   options = { PlayCue: ((cue) -> ())? }
	  vg:Step(camera, dt, input) -> boolean     input = { WeaponId, SkinId, Velocity, Zoomed, Fov, ReloadLeft? }
	  vg:GetMuzzle() -> (Vector3?, Vector3?)   vg:OnShot()   vg:Hide()   vg:IsShown()   vg:Destroy()
	Owner: wf-range (FinalWeapons build).
]]

local Workspace = game:GetService("Workspace")

local Showroom = script.Parent.Parent
local Lobby = Showroom.Parent
local Controllers = Lobby.Parent
local Character = require(Showroom.Character)

export type Input = {
	WeaponId: string?,
	SkinId: string?,
	Velocity: Vector3,
	Zoomed: boolean,
	Fov: number,
	ReloadLeft: number?, -- seconds left of a running reload
}

export type ViewGun = {
	Step: (self: ViewGun, camera: CFrame, dt: number, input: Input) -> boolean,
	GetMuzzle: (self: ViewGun) -> (Vector3?, Vector3?),
	OnShot: (self: ViewGun) -> (),
	Hide: (self: ViewGun) -> (),
	IsShown: (self: ViewGun) -> boolean,
	Destroy: (self: ViewGun) -> (),
}

local ViewGun = {}

type Held = {
	Key: string,
	ItemId: string,
	Render: any,
	Model: Model,
	Grip: BasePart?,
	GripToPivot: CFrame, -- the model's pivot in the Grip's frame
	Length: number, -- Grip -> Muzzle along the barrel
	Center: Vector3, -- the visible box centre, grip space
	Muzzle: Vector3?, -- the barrel tip, grip space
}

function ViewGun.new(options: { PlayCue: ((cue: string) -> ())? }?): ViewGun
	local opts = options or {}
	local vm: any = nil
	local held: Held? = nil
	local shown = false
	local gripWorld: CFrame? = nil
	local destroyed = false

	local self = {} :: ViewGun

	local function viewModel(): any
		if vm == nil then
			local ok, created = pcall(function(): any
				local FpsViewModel = require(Controllers.CharacterVisualController.FpsViewModel) :: any
				return FpsViewModel.new({ PlayCue = opts.PlayCue })
			end)
			vm = if ok and created ~= nil then created else false
		end
		return if vm ~= false then vm else nil
	end

	local function dropHeld()
		local current = held
		held = nil
		if current ~= nil then
			pcall(function()
				current.Render:Destroy()
			end)
		end
	end

	local function makeHeld(itemId: string, skinId: string?): Held?
		local ok, render = pcall(function(): any
			local WeaponModels = require(Lobby.WeaponModels) :: any
			return WeaponModels.clone(itemId, skinId)
		end)
		if not ok or render == nil then
			return nil
		end
		local model = render.Model :: Model
		local grip = model:FindFirstChild("Grip", true)
		local gripPart = if grip ~= nil and grip:IsA("BasePart") then grip else nil
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		local gripFrame = if gripPart ~= nil then gripPart.CFrame else model:GetPivot()
		local muzzleAttachment = model:FindFirstChild("Muzzle", true)
		local muzzleLocal: Vector3? = nil
		if muzzleAttachment ~= nil and muzzleAttachment:IsA("Attachment") then
			local body = model:FindFirstChild("Dark", true)
			local centre = if body ~= nil and body:IsA("BasePart") then gripFrame:PointToObjectSpace(body.Position) else nil
			muzzleLocal = Character.tipOffset(itemId, gripFrame:PointToObjectSpace(muzzleAttachment.WorldPosition), centre)
		end
		local box = model:GetBoundingBox()
		local length = if muzzleLocal ~= nil then math.max(0.5, -(muzzleLocal :: Vector3).Z) else 2
		return {
			Key = itemId .. "|" .. tostring(skinId),
			ItemId = itemId,
			Render = render,
			Model = model,
			Grip = gripPart,
			GripToPivot = gripFrame:ToObjectSpace(model:GetPivot()),
			Length = length,
			Center = gripFrame:PointToObjectSpace(box.Position),
			Muzzle = muzzleLocal,
		}
	end

	function self.Step(_self: ViewGun, camera: CFrame, dt: number, input: Input): boolean
		if destroyed or input.WeaponId == nil then
			self:Hide()
			return false
		end
		local key = (input.WeaponId :: string) .. "|" .. tostring(input.SkinId)
		local current = held
		if current == nil or current.Key ~= key then
			dropHeld()
			current = makeHeld(input.WeaponId :: string, input.SkinId)
			held = current
		end
		local rig = viewModel()
		if rig == nil or current == nil then
			self:Hide()
			return false
		end
		local now = Workspace:GetServerTimeNow()
		local ok, grip = pcall(function(): any
			return rig:Step({
				Camera = camera,
				Dt = dt,
				WeaponId = input.WeaponId,
				Velocity = input.Velocity,
				Zoomed = input.Zoomed,
				Clearance = nil,
				Length = current.Length,
				MuzzleOffset = current.Muzzle,
				Inspect = nil,
				Center = current.Center,
				FieldOfView = input.Fov,
				ReloadEndsAt = if input.ReloadLeft ~= nil then now + input.ReloadLeft else nil,
				Now = now,
			})
		end)
		if not ok or typeof(grip) ~= "CFrame" then
			self:Hide()
			return false
		end
		gripWorld = grip
		local model = current.Model
		if model.Parent ~= Workspace.CurrentCamera then
			model.Parent = Workspace.CurrentCamera
		end
		model:PivotTo((grip :: CFrame) * current.GripToPivot)
		shown = true
		return true
	end

	function self.GetMuzzle(_self: ViewGun): (Vector3?, Vector3?)
		local current = held
		local grip = gripWorld
		if not shown or current == nil or grip == nil then
			return nil, nil
		end
		local tip = current.Muzzle or Vector3.new(0, 0, -current.Length)
		return (grip :: CFrame):PointToWorldSpace(tip), (grip :: CFrame).LookVector
	end

	function self.OnShot(_self: ViewGun)
		local rig = if vm ~= nil and vm ~= false then vm else nil
		if rig ~= nil and shown then
			pcall(function()
				rig:OnShot()
			end)
		end
	end

	function self.Hide(_self: ViewGun)
		if not shown then
			return
		end
		shown = false
		gripWorld = nil
		local rig = if vm ~= nil and vm ~= false then vm else nil
		if rig ~= nil then
			pcall(function()
				rig:Hide()
			end)
		end
		local current = held
		if current ~= nil then
			current.Model.Parent = nil
		end
	end

	function self.IsShown(_self: ViewGun): boolean
		return shown
	end

	function self.Destroy(this: ViewGun)
		if destroyed then
			return
		end
		this:Hide()
		destroyed = true
		dropHeld()
		local rig = if vm ~= nil and vm ~= false then vm else nil
		if rig ~= nil then
			pcall(function()
				rig:Destroy()
			end)
		end
	end

	return self
end

return table.freeze(ViewGun)

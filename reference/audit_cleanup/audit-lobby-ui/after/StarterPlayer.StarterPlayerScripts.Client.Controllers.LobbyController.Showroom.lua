--!strict
--[[
	Showroom — the weapon showcase room (weapon showroom, user request 2026-10-08; plan in
	reference/weapon_showroom/PLAN.md §§3-5, 7; work split in reference/weapon_showroom/WORKPLAN.md). Stream D's
	implementation of the lead's API contract (the shape below is unchanged); stream C's screens call it from the
	bundle card and the showcase HUD.

	  Showroom.new(deps: Deps) -> Showroom
	  showroom:Open(args: OpenArgs)          TV-on transition. args.OnCovered() runs while the screen is fully
	                                         dark (the caller swaps its screens there); args.OnOpened() runs when
	                                         the reveal ends. Builds the room, takes the camera, shows the
	                                         player's character holding Items[Index].
	  showroom:Close(args: CloseArgs?)       TV-off transition. args.OnCovered() while dark (the caller swaps
	                                         screens back), args.OnClosed() at the end. Restores camera/lighting.
	  showroom:SetItem(index: number)        switch the gun/skin in the character's hands (plays Draw)
	  showroom:SetView(view: View)           "Shoulder" | "Front" | "Item"
	  showroom:CycleView() -> View           Front -> Shoulder -> Item -> Front (the room opens in Front)
	  showroom:SetFiring(on: boolean)        hold / release the trigger (touch FIRE button; mouse/RT are bound
	                                         by the room itself while open)
	  showroom:Reload()                      play the reload (touch RELOAD button)
	  showroom:Inspect()                     play the inspect (touch INSPECT button)
	  showroom:Celebrate()                   purchase success moment (inspect + rarity flash)
	  showroom:IsOpen() -> boolean
	  showroom:GetState() -> State
	  showroom:Destroy()
	  showroom.Changed: Signal<(State)>      item or view changed (Q/E, V, or the calls above)
	  showroom.ExitRequested: Signal<()>     Esc / ButtonB in the room; the screen owner calls Close

	How it works (children of this module):
	  Transition  the TV-on / TV-off overlay (its own ScreenGui at DisplayOrder 71; a fade with reduced motion).
	              In: OnCovered at 0.12 s, the reveal (panels opening) from 0.33 s, OnOpened at 0.58 s (+ at most 0.6 s
	              held dark while the room preloads). Out: OnCovered at 0.30 s, OnClosed at 0.45 s.
	  Scene       ReplicatedStorage.Showroom.Room cloned at Scene.Origin (far above every map) + the room's lighting
	              preset; both undone under the TV-off cover.
	  Camera      LobbyView:Suspend() (its camera binding and depth of field), InkwaveShowroomCamera bound at
	              Camera+2 (this module's render step), the Shoulder / Front / Item views with 0.6 s Quint Out glides,
	              the match's FOV, recoil and shake; LobbyView:Resume() on close. CameraController stays "Scripted".
	  Character   the player's own display puppet holding Items[Index] (skin included), aiming at the cursor's point
	              on the back wall; procedural Draw / Inspect / Reload (Motion).
	  TestFire    client-only shots with the weapon's real numbers (Gun) and the match's visuals; ink splats on the
	              back wall (Splats). Only in the Shoulder view (a click, the trigger or the touch FIRE button in
	              the Front view goes there first); no remote, no damage.
	  Turntable   the Item Only view: the gun alone, turned like the loadout's WeaponPreview (drag / stick / zoom, idle spin).
	              The camera fits the whole gun into args.ItemArea() (the HUD's free area left of the stats card).
	  Input       the room's keys at a priority above the lobby's (sunk), pointers, wheel, pinch; sticks polled here.
	Celebrate = Inspect (a flourish on the turntable in the Item view) + the back wall's glow in the rarity colour.
	If the lobby view stops while the room is open (the player left the lobby), the room tears down at once and
	fires ExitRequested.
	Showroom.describe(showroom) -> { [string]: any }: debug state for DevBridge / playtests (not part of the API).
	showroom:Preload({ BundleId?, Items? }) (optional extra, yields): the lobby calls it when the bundle card opens
	(PLAN §3: no pop-in when the TV opens): the room template, the items' WeaponModels and WeaponSkins looks.

	Try-out (2026-10-15, InkShot Loadout D13, reference/loadout_inkshot/build/tryout): the Weapons screen's PREVIEW opens
	the room for one item without a bundle. Showroom.tryOutBundle(itemId, skinId?, name?) -> TryOutBundle? is the
	request LobbyController's openRoom takes (a pseudo-bundle: Id "TryOut", one Item, plus Kind / CanFire / HasModel);
	OpenArgs.TryOut = true (no BundleId) opens it, State.TryOut says so. In a try-out room the views follow what the room
	can do with the item (Showroom.viewsFor): a gun it can fire gets all three; a model it can't fire (the grenade: no
	WeaponConfig entry) gets Front and Item Only; no model (the specials) gets Front alone, empty-handed, no test fire.
	Bundles keep every view.

Test Range (2026-11-04, FinalWeapons PLAN §5f, wf-range; reference/final_weapons/build/range/API.md): a try-out opens the
Test Range (Showroom.Range: a separate client-only hall, dummies, the gun's real numbers) instead of this room while this
ModuleScript's attribute TryOutScene is not "Room" (Showroom.tryOutScene(); "Room" = the rollback to the grey room).
Bundles always open the room. OpenArgs.TryOutHooks (the PREVIEW HUD's purchase hooks: BUY in the range) and
OpenArgs.Loadout (1 / 2 / G / X) are optional. While the range is open, Close / SetFiring / Celebrate / IsOpen / GetState
/ Destroy reach it, ExitRequested fires on its EXIT, Showroom.describe(room).Range is its Describe(). A range that can't
open (the module or ReplicatedStorage.TestRange missing) falls back to this room.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

local Controllers = script.Parent.Parent
local SettingsController = require(Controllers.SettingsController)
local UiFx = require(Controllers.Parent.UI.UiFx)
local LoadoutRules = require(script.Parent.LoadoutRules) -- (try-out) the default skin's id

local Camera = require(script.Camera)
local Character = require(script.Character)
local Input = require(script.Input)
local Scene = require(script.Scene)
local Splats = require(script.Splats)
local TestFire = require(script.TestFire)
local Transition = require(script.Transition)
local Turntable = require(script.Turntable)

export type View = "Shoulder" | "Front" | "Item"

export type Item = { ItemId: string, SkinId: string }

export type Deps = {
	View: any, -- the LobbyView instance (LobbyController owns it); the room suspends it while open
	CharacterVisualController: any,
	CameraController: any,
}

export type Area = Turntable.Area -- viewport pixels { Min, Max }

export type OpenArgs = {
	BundleId: string?, -- (2026-10-15) nil for a try-out room
	TryOut: boolean?, -- (2026-10-15) the Weapons screen's PREVIEW: one item, no bundle; its views follow the item
	Items: { Item },
	Index: number?, -- default 1
	InkColor: Color3?, -- the player's ink (character and test-fire splats)
	OnCovered: (() -> ())?,
	OnOpened: (() -> ())?,
	ItemArea: (() -> Area?)?, -- Item Only: the HUD's free area (viewport pixels); the gun is fitted into it
	TryOutHooks: any?, -- (2026-11-04, Test Range) the PREVIEW HUD's purchase hooks: BUY inside the range (R11)
	Loadout: any?, -- (2026-11-04, Test Range) the selected loadout: 1 / 2 / G / X in the range
}

export type CloseArgs = {
	OnCovered: (() -> ())?,
	OnClosed: (() -> ())?,
}

export type State = {
	Open: boolean,
	BundleId: string?,
	TryOut: boolean, -- (2026-10-15) the last Open was a try-out (kept until the next Open)
	Index: number,
	Item: Item?,
	View: View,
}

-- (2026-10-15, try-out) what the room can do with one item, and the request openRoom takes
export type TryOutKind = "Gun" | "Utility" | "Special"
export type TryOutInfo = { Kind: TryOutKind, CanFire: boolean, HasModel: boolean }
export type TryOutBundle = {
	Id: string,
	TryOut: boolean,
	DisplayName: string,
	Items: { Item },
	Kind: TryOutKind,
	CanFire: boolean,
	HasModel: boolean,
}

export type Showroom = {
	Changed: Signal.Signal<State>,
	ExitRequested: Signal.Signal<()>,
	Open: (self: Showroom, args: OpenArgs) -> (),
	Close: (self: Showroom, args: CloseArgs?) -> (),
	SetItem: (self: Showroom, index: number) -> (),
	SetView: (self: Showroom, view: View) -> (),
	CycleView: (self: Showroom) -> View,
	SetFiring: (self: Showroom, on: boolean) -> (),
	Reload: (self: Showroom) -> (),
	Inspect: (self: Showroom) -> (),
	Celebrate: (self: Showroom) -> (),
	IsOpen: (self: Showroom) -> boolean,
	GetState: (self: Showroom) -> State,
	Destroy: (self: Showroom) -> (),
}

type Phase = "Closed" | "Opening" | "Open" | "Closing"

local VIEWS: { View } = { "Front", "Shoulder", "Item" } -- Camera.Views' order: V cycles from the opening view

local Showroom = {}

Showroom.DefaultInk = Color3.fromRGB(178, 240, 44) -- LobbyView's pedestal default
Showroom.ClickPixels = 8 -- a press that moves less than this and ...
Showroom.ClickTime = 0.35 -- ... ends within this many seconds is a click (Front view: to Shoulder)
Showroom.CursorSpeed = 0.65 -- gamepad aim cursor: screen heights per second at full deflection
Showroom.StickDeadzone = 0.15
Showroom.StickZoom = 3 -- zoom notches per second at full left-stick deflection
Showroom.OpenView = Camera.OpenView :: View -- the view the room opens in (Front; see Camera.OpenView)
Showroom.TryOutId = "TryOut" -- (2026-10-15) a try-out request's pseudo-bundle id
Showroom.TryOutScene = "Range" -- (2026-11-04) what a try-out opens: "Range" (the Test Range) | "Room" (this room)

-- (2026-11-04, Test Range) the try-out scene: this ModuleScript's attribute TryOutScene ("Room" = the rollback), else
-- Showroom.TryOutScene
function Showroom.tryOutScene(): string
	local value = script:GetAttribute("TryOutScene")
	if value == "Room" or value == "Range" then
		return value
	end
	return Showroom.TryOutScene
end

-- (2026-10-15, try-out) What the room can do with one item: test fire needs a WeaponConfig gun held in the hands (the
-- grenade has no WeaponConfig entry: held, not thrown); holding it needs a WeaponModels model (the specials have none:
-- the character stands empty-handed). nil = nothing the room can show (cosmetics, unknown ids).
function Showroom.tryOutInfo(itemId: string): TryOutInfo?
	local item = (ItemCatalog.Items :: any)[itemId]
	local def = WeaponConfig.Weapons[itemId]
	if type(item) ~= "table" and def == nil then
		return nil
	end
	local catalogKind = if type(item) == "table" then item.Kind else nil
	local slot = if type(item) == "table" and type(item.Arsenal) == "table" then item.Arsenal.Slot else nil
	local kind: TryOutKind = "Gun"
	if catalogKind == "Special" then
		kind = "Special"
	elseif catalogKind == "SubWeapon" or slot == "Utility" then
		kind = "Utility"
	elseif def == nil then
		return nil
	end
	local models = ReplicatedStorage:FindFirstChild("WeaponModels")
	local hasModel = models ~= nil and models:FindFirstChild(itemId) ~= nil
	return { Kind = kind, CanFire = def ~= nil and hasModel and kind ~= "Special", HasModel = hasModel }
end

-- (2026-10-15, try-out) The views a try-out room offers for an item (V cycles through these only): all three for a gun
-- it can fire; Front and Item Only for a model it can't fire; Front alone without a model.
function Showroom.viewsFor(info: TryOutInfo?): { View }
	if info == nil or (info.CanFire and info.HasModel) then
		return table.clone(VIEWS)
	elseif info.HasModel then
		return { "Front", "Item" }
	end
	return { "Front" }
end

-- (2026-10-15, try-out) The request the Weapons screen's PREVIEW hands LobbyController's openRoom: a pseudo-bundle the
-- HUD and the room read like a bundle (Id, Items) plus what the room can do with the item. nil when it can't show it.
function Showroom.tryOutBundle(itemId: string, skinId: string?, displayName: string?): TryOutBundle?
	if type(itemId) ~= "string" or itemId == "" then
		return nil
	end
	local info = Showroom.tryOutInfo(itemId)
	if info == nil then
		return nil
	end
	local skin = if type(skinId) == "string" and skinId ~= "" then skinId else LoadoutRules.DefaultSkin
	return {
		Id = Showroom.TryOutId,
		TryOut = true,
		DisplayName = if type(displayName) == "string" and displayName ~= "" then displayName else itemId,
		Items = { { ItemId = itemId, SkinId = skin } },
		Kind = info.Kind,
		CanFire = info.CanFire,
		HasModel = info.HasModel,
	}
end

local function safe(callback: (() -> ())?, label: string)
	if callback == nil then
		return
	end
	local ok, problem = pcall(callback)
	if not ok then
		warn(string.format("[Showroom] %s failed: %s", label, tostring(problem)))
	end
end

local function playerGui(): Instance?
	local player = Players.LocalPlayer
	return if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
end

-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the same read in the same pcall, made once instead of as a new
-- closure on every call (the room's step reads two settings a frame)
local function readSetting(name: string): any
	return SettingsController:GetValue(name)
end

local function settingNumber(name: string, fallback: number): number
	local ok, value = pcall(readSetting, name)
	return if ok and type(value) == "number" and value == value then value else fallback
end

local function deadzone(value: number): number
	local magnitude = math.abs(value)
	if magnitude <= Showroom.StickDeadzone then
		return 0
	end
	local scaled = (math.min(magnitude, 1) - Showroom.StickDeadzone) / (1 - Showroom.StickDeadzone)
	return if value < 0 then -scaled else scaled
end

-- The rarity colour of a skin (ItemCatalog SKINS `Rarity`, Shared.Config.Rarity); Common's when unknown.
local function rarityColor(skinId: string?): Color3
	local ok, color = pcall(function(): Color3
		local Rarity = require(ReplicatedStorage.Shared.Config.Rarity) :: any
		local skins = (ItemCatalog :: any).Skins
		local skin = if skinId ~= nil and type(skins) == "table" then skins[skinId] else nil
		local tier = if type(skin) == "table" then skin.Rarity else nil
		return Rarity.get(tier).Color
	end)
	return if ok and typeof(color) == "Color3" then color else Color3.fromRGB(232, 96, 104)
end

function Showroom.new(deps: Deps): Showroom
	local state: State = { Open = false, BundleId = nil, TryOut = false, Index = 1, Item = nil, View = Showroom.OpenView }
	local items: { Item } = {}
	local views: { View } = table.clone(VIEWS) -- (try-out) the views V cycles through (a try-out item's own)
	local changed = Signal.new() :: any
	local exitRequested = Signal.new() :: any
	local phase: Phase = "Closed"
	local ink = Showroom.DefaultInk
	local reduced = false
	local openArgs: OpenArgs? = nil
	local pendingClose: CloseArgs? = nil
	local closeCallbacks: { CloseArgs } = {}
	local transition: Transition.Player? = nil
	local stepBound = false
	local cameraTaken = false
	local cameraModeBefore: string? = nil
	local viewWasActive = false
	local preloaded = false
	local frames: Scene.Frames? = nil
	local scene = Scene.new()
	local rig = Camera.newRig()
	local character = Character.new(deps.CharacterVisualController)
	local splats: Splats.Layer? = nil
	local turntable: Turntable.Turntable? = nil
	local destroyed = false
	local stepFailed = false
	local range: any = nil -- (2026-11-04, Test Range) the range session, created on the first try-out there
	-- input state
	local triggers = { Mouse = false, Pad = false, Api = false }
	local cursor: { Point: Vector2, Screen: boolean }? = nil -- Screen = GUI coordinates (touch), else viewport
	local pressAt: Vector2? = nil
	local pressTime = 0
	local moveAt = 0 -- the held pointer's last move (Item view drags use the real time between moves)
	local pressView: View = "Shoulder"
	local pressMoved = 0
	local pressTouch = false
	local aimPoint: Vector3? = nil

	local self = {} :: any
	self.Changed = changed
	self.ExitRequested = exitRequested

	local function snapshot(): State
		return table.clone(state)
	end

	local function fireChanged()
		if not destroyed then
			changed:Fire(snapshot())
		end
	end

	local fire = TestFire.new({
		GetInk = function(): Color3
			return ink
		end,
		GetMuzzle = function(): (Vector3?, Vector3?)
			return character:GetMuzzle()
		end,
		GetChest = function(): Vector3
			return character:GetChest()
		end,
		GetWall = function(): BasePart?
			local current = frames
			return if current ~= nil then current.BackWall else nil
		end,
		GetRoom = function(): Instance?
			local current = frames
			return if current ~= nil then current.Room else nil
		end,
		GetSplats = function(): Splats.Layer?
			return splats
		end,
		OnShot = function(charge: number?)
			character:Fire()
			if character:IsPlaying("Inspect") then
				character:Cancel()
			end
			local item = state.Item
			local def = if item ~= nil then WeaponConfig.Weapons[item.ItemId] else nil
			if def ~= nil then
				local recoil = def.Recoil or 0
				local charger = def.Charger
				if charge ~= nil and charger ~= nil and type(charger.RecoilPerCharge) == "number" then
					recoil += charger.RecoilPerCharge * charge
				end
				rig:Kick(recoil)
			end
		end,
		OnBlast = function(position: Vector3)
			local camera = Workspace.CurrentCamera
			local distance = if camera ~= nil then (camera.CFrame.Position - position).Magnitude else nil
			rig:Shake(TestFire.RocketShake, distance)
		end,
		Now = function(): number
			return os.clock()
		end,
	})

	local function currentItem(): Item?
		return items[state.Index]
	end

	local function triggerDown(): boolean
		return (triggers.Mouse or triggers.Pad or triggers.Api) and state.View == "Shoulder" and frames ~= nil
	end

	local function syncTrigger()
		local down = triggerDown()
		fire:SetTrigger(down)
		character:SetTrigger(down)
	end

	local function releaseTriggers()
		triggers.Mouse, triggers.Pad, triggers.Api = false, false, false
		fire:Cancel()
		character:SetTrigger(false)
	end

	------------------------------------------------------------------------------------------------
	-- Camera ownership
	------------------------------------------------------------------------------------------------

	local function takeCamera()
		if cameraTaken then
			return
		end
		cameraTaken = true
		local view = deps.View
		viewWasActive = false
		if view ~= nil then
			pcall(function()
				viewWasActive = view:IsActive() == true
				view:Suspend()
			end)
		end
		local controller = deps.CameraController
		cameraModeBefore = nil
		if controller ~= nil then
			pcall(function()
				local mode = controller:GetMode()
				if mode ~= "Scripted" then
					cameraModeBefore = mode
					controller:SetMode("Scripted")
				end
			end)
		end
	end

	local function giveCameraBack()
		if not cameraTaken then
			return
		end
		cameraTaken = false
		local controller = deps.CameraController
		local before = cameraModeBefore
		cameraModeBefore = nil
		if controller ~= nil and before ~= nil then
			pcall(function()
				controller:SetMode(before)
			end)
		end
		local view = deps.View
		if view ~= nil then
			pcall(function()
				view:Resume()
			end)
		end
	end

	------------------------------------------------------------------------------------------------
	-- The room
	------------------------------------------------------------------------------------------------

	local function destroyTurntable()
		local current = turntable
		turntable = nil
		if current ~= nil then
			current:Destroy()
		end
	end

	local function makeTurntable()
		local current = frames
		if current == nil or turntable ~= nil then
			return
		end
		local table_ = Turntable.new(current.Room, current.Item)
		local item = currentItem()
		table_:SetItem(if item ~= nil then item.ItemId else nil, if item ~= nil then item.SkinId else nil)
		turntable = table_
	end

	local function playCue(cue: string)
		pcall(function()
			local AudioController = require(Controllers.AudioController) :: any
			AudioController:Play(cue, nil, nil)
		end)
	end

	-- the current item drawn into the character's hands (its model swapped if an item changed in the Item view)
	local function draw()
		local item = currentItem()
		if item == nil then
			return
		end
		fire:SetWeapon(item.ItemId) -- a fresh gun: full magazine, Slots.SwitchTime before it may fire
		character:SetItem(item) -- SetWeapon (a no-op for the same model and skin) + Draw
		playCue("WeaponSwitch")
		syncTrigger()
	end

	local function preload(room: Instance)
		preloaded = false
		task.spawn(function()
			local list: { Instance } = { room }
			local model = character:GetModel()
			if model ~= nil then
				table.insert(list, model)
			end
			local source = ReplicatedStorage:FindFirstChild("Showroom")
			local templates = if source ~= nil then source:FindFirstChild("Splats") else nil
			if templates ~= nil then
				table.insert(list, templates)
			end
			pcall(function()
				ContentProvider:PreloadAsync(list)
			end)
			preloaded = true
		end)
	end

	-- under the TV-on cover: the room, the camera, the character, the input
	local function buildRoom()
		takeCamera()
		local built = scene:Open()
		frames = built
		if built == nil then
			return
		end
		rig:Reset()
		rig:SetView(state.View, true)
		local wall = built.BackWall
		local source = ReplicatedStorage:FindFirstChild("Showroom")
		splats = if wall ~= nil then Splats.new(wall, if source ~= nil then source:FindFirstChild("Splats") else nil) else nil
		local item = currentItem()
		if item ~= nil then
			character:Spawn(built.Character, item, ink)
			fire:SetWeapon(item.ItemId)
			playCue("WeaponSwitch")
		end
		character:SetHidden(state.View == "Item")
		if state.View == "Item" then
			makeTurntable()
		end
		aimPoint = built.AimLook
		preload(built.Room)
	end

	-- under the TV-off cover (or at once on Destroy / an emergency): everything back as it was
	local function teardownRoom()
		releaseTriggers()
		character:Destroy()
		destroyTurntable()
		local layer = splats
		splats = nil
		if layer ~= nil then
			pcall(function()
				layer:Destroy()
			end)
		end
		fire:SetWeapon(nil)
		local ok, problem = pcall(function()
			scene:Close()
		end)
		if not ok then
			warn("[Showroom] scene close failed: " .. tostring(problem))
		end
		frames = nil
		giveCameraBack()
	end

	------------------------------------------------------------------------------------------------
	-- Views and items
	------------------------------------------------------------------------------------------------

	local function applyView(previous: View, view: View)
		if frames == nil then
			return -- not built yet: buildRoom applies the view
		end
		-- glides between views; leaving Item Only cuts back (the reference's camera cut) and draws the gun again
		rig:SetView(view, reduced or previous == "Item")
		if view ~= "Shoulder" then
			releaseTriggers()
		end
		if view == "Item" then
			character:Cancel()
			character:SetHidden(true)
			makeTurntable()
		elseif previous == "Item" then
			destroyTurntable()
			character:SetHidden(false)
			draw()
		elseif view == "Shoulder" then
			draw() -- back from the Front view
		end
		syncTrigger()
	end

	------------------------------------------------------------------------------------------------
	-- Input
	------------------------------------------------------------------------------------------------

	local function isOpenForInput(): boolean
		return (phase == "Open" or phase == "Opening") and frames ~= nil
	end

	local input = Input.new({
		Action = function(action: Input.Action, began: boolean)
			-- (2026-11-12, audit client_ui_lobby#27) Exit also without a room (a scene that failed to open): Esc / B could
			-- not leave a dead showroom screen
			if not isOpenForInput() and not (action == "Exit" and (phase == "Open" or phase == "Opening")) then
				return
			end
			if action == "Fire" then
				triggers.Pad = began
				if began and state.View ~= "Shoulder" then
					self:SetView("Shoulder")
				end
				syncTrigger()
			elseif not began then
				return
			elseif action == "Reload" then
				self:Reload()
			elseif action == "Inspect" then
				self:Inspect()
			elseif action == "View" then
				self:CycleView()
			elseif action == "Prev" or action == "Next" then
				local count = #items
				if count > 1 then
					local step = if action == "Next" then 1 else -1
					self:SetItem((state.Index - 1 + step) % count + 1)
				end
			elseif action == "Exit" then
				exitRequested:Fire()
			end
		end,
		PointerDown = function(inputObject: InputObject)
			if not isOpenForInput() then
				return
			end
			pressTouch = inputObject.UserInputType == Enum.UserInputType.Touch
			pressAt = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
			pressTime = os.clock()
			moveAt = pressTime
			pressMoved = 0
			pressView = state.View
			if state.View == "Shoulder" then
				if pressTouch then
					cursor = { Point = pressAt :: Vector2, Screen = true }
				else
					triggers.Mouse = true
					syncTrigger()
				end
			elseif state.View == "Item" then
				local current = turntable
				if current ~= nil then
					current:Grab()
				end
			end
		end,
		PointerMove = function(inputObject: InputObject, delta: Vector2)
			if not isOpenForInput() then
				return
			end
			pressMoved += delta.Magnitude
			if state.View == "Front" then
				rig:Orbit(delta.X, delta.Y)
			elseif state.View == "Item" then
				local current = turntable
				if current ~= nil then
					local now = os.clock()
					current:Drag(delta.X, delta.Y, now - moveAt)
					moveAt = now
				end
			elseif state.View == "Shoulder" and inputObject.UserInputType == Enum.UserInputType.Touch then
				cursor = { Point = Vector2.new(inputObject.Position.X, inputObject.Position.Y), Screen = true }
			end
		end,
		PointerUp = function(_inputObject: InputObject)
			local wasView = pressView
			local click = pressAt ~= nil and pressMoved < Showroom.ClickPixels and os.clock() - pressTime <= Showroom.ClickTime
			pressAt = nil
			if triggers.Mouse then
				triggers.Mouse = false
				syncTrigger()
			end
			local current = turntable
			if current ~= nil and wasView == "Item" then
				current:Release() -- the release speed carries on; no play / pause (like the loadout's preview)
			end
			-- a click in the Front view (where the room opens) swings behind the shoulder, where clicks fire, like the
			-- trigger and the touch FIRE button; a drag there still orbits
			if click and wasView == "Front" and state.View == "Front" and isOpenForInput() then
				self:SetView("Shoulder")
			end
		end,
		Hover = function(position: Vector2)
			cursor = { Point = position, Screen = false }
		end,
		Wheel = function(notches: number)
			if not isOpenForInput() then
				return
			end
			if state.View == "Front" then
				rig:Zoom(notches)
			elseif state.View == "Item" then
				local current = turntable
				if current ~= nil then
					current:Zoom(notches)
				end
			end
		end,
		Pinch = function(delta: number)
			if not isOpenForInput() then
				return
			end
			if state.View == "Front" then
				rig:Zoom(delta)
			elseif state.View == "Item" then
				local current = turntable
				if current ~= nil then
					current:Zoom(delta)
				end
			end
		end,
	})

	local function readSticks(dt: number)
		if not UserInputService.GamepadEnabled then
			return
		end
		local left, right = Vector2.zero, Vector2.zero
		local ok = pcall(function()
			for _, state_ in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
				if state_.KeyCode == Enum.KeyCode.Thumbstick1 then
					left = Vector2.new(state_.Position.X, state_.Position.Y)
				elseif state_.KeyCode == Enum.KeyCode.Thumbstick2 then
					right = Vector2.new(state_.Position.X, state_.Position.Y)
				end
			end
		end)
		if not ok then
			return
		end
		local rx, ry = deadzone(right.X), deadzone(right.Y)
		local ly = deadzone(left.Y)
		local view = state.View
		if view == "Shoulder" then
			if rx ~= 0 or ry ~= 0 then
				local camera = Workspace.CurrentCamera
				local size = if camera ~= nil then camera.ViewportSize else Vector2.new(1920, 1080)
				local from = if cursor ~= nil and not (cursor :: any).Screen then (cursor :: any).Point else size / 2
				local speed = Showroom.CursorSpeed * size.Y * dt
				local point = Vector2.new(math.clamp(from.X + rx * speed, 0, size.X), math.clamp(from.Y - ry * speed, 0, size.Y))
				cursor = { Point = point, Screen = false }
			end
		elseif view == "Front" then
			if rx ~= 0 or ry ~= 0 then
				rig:OrbitStick(rx, ry, dt)
			end
			if ly ~= 0 then
				rig:Zoom(ly * Showroom.StickZoom * dt)
			end
		elseif view == "Item" then
			local current = turntable
			if current ~= nil then
				current:Stick(right.X, right.Y, dt)
				if ly ~= 0 then
					current:Zoom(ly * Showroom.StickZoom * dt)
				end
			end
		end
	end

	-- the HUD's free area for the Item Only gun (the caller's args.ItemArea); nil = the whole view
	local function itemArea(): Area?
		local args = openArgs
		local source = if args ~= nil then args.ItemArea else nil
		if source == nil then
			return nil
		end
		local ok, area = pcall(source)
		return if ok then area else nil
	end

	-- the aim: the cursor's (or the stick cursor's, or the last touch's) point on the back wall
	local function updateAim()
		local current = frames
		local camera = Workspace.CurrentCamera
		if current == nil or camera == nil then
			return
		end
		local wall = current.BackWall
		local point = cursor
		if wall == nil then
			aimPoint = current.AimLook
			return
		end
		if point == nil then
			aimPoint = aimPoint or current.AimLook
			return
		end
		local ray = if point.Screen
			then camera:ScreenPointToRay(point.Point.X, point.Point.Y)
			else camera:ViewportPointToRay(point.Point.X, point.Point.Y)
		aimPoint = Scene.wallPoint(ray.Origin, ray.Direction, wall.CFrame, wall.Size, Scene.AimMargin)
	end

	------------------------------------------------------------------------------------------------
	-- The render step: the transition, then (while the room is up) aim, test fire, character, camera
	------------------------------------------------------------------------------------------------

	local emergencyClose: () -> ()

	-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the lobby-view check made once (a new closure every frame
	-- before); the same call in the same pcall
	local function viewActive(): boolean
		return deps.View:IsActive() == true
	end

	local function stepRoom(dt: number)
		local current = frames
		if current == nil then
			return
		end
		if viewWasActive and deps.View ~= nil then
			local ok, active = pcall(viewActive)
			if ok and not active then
				emergencyClose()
				return
			end
		end
		readSticks(dt)
		if state.View ~= "Item" then
			updateAim()
		end
		character:SetAimTarget(aimPoint)
		-- test fire (the trigger only works in the Shoulder view; reloads finish in any view)
		local events = fire:Step(dt, aimPoint)
		for _, event in events do
			if event.Kind == "ReloadStart" then
				local gun = fire:GetGun()
				if state.View ~= "Item" then
					character:Play("Reload", if gun ~= nil then gun.ReloadTime else nil)
				end
			end
		end
		local pose = character:Step(dt)
		local table_ = turntable
		if table_ ~= nil then
			table_:Step(dt)
		end
		local layer = splats
		if layer ~= nil then
			layer:Step(os.clock())
		end
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local fov = Camera.matchFov(settingNumber("FieldOfView", 82))
		local viewport = camera.ViewportSize
		local itemDistance: number?, itemShift: Vector2? = nil, nil
		if table_ ~= nil then
			itemDistance, itemShift = table_:Framing(fov, viewport, itemArea())
		end
		local cframe, finalFov = rig:Step(dt, current :: any, {
			View = state.View,
			Fov = fov,
			FovKick = if state.View == "Shoulder" then fire:GetFovKick() else 0,
			Inspect = if character:IsPlaying("Inspect") then pose.Weight else 0,
			Focus = character:GetFocus(),
			ItemDistance = itemDistance,
			ItemShift = itemShift,
			ShakeScale = settingNumber("CameraShake", 1),
		})
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = cframe
		camera.Focus = CFrame.new(if state.View == "Item" then current.Item.Position else current.ShoulderLook)
		if math.abs(camera.FieldOfView - finalFov) > 0.01 then
			camera.FieldOfView = finalFov
		end
	end

	local function step(dt: number)
		local running = transition
		if running ~= nil then
			running:Step(dt)
		end
		if stepFailed then
			return
		end
		local ok, problem = pcall(stepRoom, dt)
		if not ok then
			stepFailed = true -- report once; the transition and the close path keep working
			warn("[Showroom] render step failed: " .. tostring(problem))
			-- (2026-11-12, audit client_ui_lobby#3) the room step is the only thing that moves the camera and notices the
			-- lobby view stopping: a room that cannot step closes at once and gives the camera back (it froze for good)
			if phase == "Open" or phase == "Opening" then
				emergencyClose()
			end
		end
	end

	local function bindStep()
		if stepBound then
			return
		end
		stepBound = true
		stepFailed = false
		RunService:BindToRenderStep(Camera.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap("Showroom", step))
	end

	local function unbindStep()
		if not stepBound then
			return
		end
		stepBound = false
		RunService:UnbindFromRenderStep(Camera.RenderName)
	end

	------------------------------------------------------------------------------------------------
	-- Open / Close
	------------------------------------------------------------------------------------------------

	local function finishClose()
		phase = "Closed"
		transition = nil
		unbindStep()
		local callbacks = closeCallbacks
		closeCallbacks = {}
		for _, args in callbacks do
			safe(args.OnClosed, "Close OnClosed")
		end
		fireChanged()
	end

	local function startClose()
		phase = "Closing"
		state.Open = false
		input:Unbind()
		releaseTriggers()
		local gui = playerGui()
		local function covered()
			teardownRoom()
			for _, args in closeCallbacks do
				safe(args.OnCovered, "Close OnCovered")
			end
		end
		if gui == nil then
			covered()
			finishClose()
			return
		end
		bindStep()
		transition = Transition.play(gui, "Out", {
			Reduced = reduced,
			OnCovered = covered,
			OnFinished = finishClose,
		})
	end

	emergencyClose = function()
		local running = transition
		transition = nil
		if running ~= nil then
			running:Destroy()
		end
		input:Unbind()
		teardownRoom()
		state.Open = false
		phase = "Closed"
		pendingClose = nil
		unbindStep()
		local callbacks = closeCallbacks
		closeCallbacks = {}
		for _, args in callbacks do
			safe(args.OnCovered, "Close OnCovered")
			safe(args.OnClosed, "Close OnClosed")
		end
		fireChanged()
		exitRequested:Fire()
	end

	-- (2026-11-04, Test Range) a try-out in the range: the session made on first use (a failure keeps the room)
	local function openRange(args: OpenArgs): boolean
		if range == nil then
			local ok, created = pcall(function(): any
				local Range = require(script.Range) :: any
				return Range.new({
					View = deps.View,
					CharacterVisualController = deps.CharacterVisualController,
					CameraController = deps.CameraController,
					OnExit = function()
						if not destroyed then
							exitRequested:Fire()
						end
					end,
					OnChanged = function()
						if range ~= nil then
							state.Open = range:IsOpen()
						end
						fireChanged()
					end,
				})
			end)
			if not ok or created == nil then
				warn("[Showroom] the Test Range is not available (" .. tostring(created) .. "): the try-out opens the room")
				return false
			end
			range = created
		end
		local list = args.Items or {}
		state.Open = true
		state.BundleId = nil
		state.TryOut = true
		state.Index = 1
		state.Item = list[1]
		state.View = "Shoulder"
		openArgs = args
		local ok, opened = pcall(function(): boolean
			return range:Open(args) == true
		end)
		if not ok or not opened then
			if not ok then
				warn("[Showroom] the Test Range failed to open: " .. tostring(opened))
			end
			state.Open = false
			return false
		end
		return true
	end

	function self.Open(_self: Showroom, args: OpenArgs)
		if destroyed or phase ~= "Closed" or (range ~= nil and range:GetPhase() ~= "Closed") then
			return
		end
		-- (2026-11-04, Test Range) a try-out opens the range unless TryOutScene says "Room" (or the range can't open)
		if args.TryOut == true and args.BundleId == nil and Showroom.tryOutScene() == "Range" and openRange(args) then
			return
		end
		items = table.clone(args.Items or {})
		state.Open = true
		state.BundleId = args.BundleId
		state.TryOut = args.TryOut == true
		state.Index = math.clamp(math.floor(args.Index or 1), 1, math.max(1, #items))
		state.Item = items[state.Index]
		-- (try-out) the item's own views (a special: Front alone); a bundle keeps all three
		local tryItem = state.Item
		views = if state.TryOut and tryItem ~= nil then Showroom.viewsFor(Showroom.tryOutInfo(tryItem.ItemId)) else table.clone(VIEWS)
		state.View = if table.find(views, Showroom.OpenView) ~= nil then Showroom.OpenView else views[1]
		ink = args.InkColor or Showroom.DefaultInk
		reduced = UiFx.IsReducedMotion()
		openArgs = args
		pendingClose = nil
		phase = "Opening"
		cursor = nil
		aimPoint = nil

		local function covered()
			safe(args.OnCovered, "Open OnCovered")
			local ok, problem = pcall(buildRoom)
			if not ok then
				warn("[Showroom] building the room failed: " .. tostring(problem))
			end
			input:Bind()
			fireChanged()
		end
		local function finished()
			transition = nil
			if phase ~= "Opening" then
				return
			end
			phase = "Open"
			safe(args.OnOpened, "Open OnOpened")
			local queued = pendingClose
			if queued ~= nil then
				pendingClose = nil
				self:Close(queued)
			end
		end

		local gui = playerGui()
		bindStep()
		if gui == nil then
			covered()
			finished()
			return
		end
		transition = Transition.play(gui, "In", {
			Reduced = reduced,
			OnCovered = covered,
			CanReveal = function(): boolean
				return preloaded
			end,
			MaxHold = Transition.MaxHold,
			OnFinished = finished,
		})
	end

	function self.Close(_self: Showroom, args: CloseArgs?)
		local request: CloseArgs = args or {}
		-- (2026-11-04, Test Range) a try-out in the range closes there (its wipe); the room's state follows
		if range ~= nil and range:GetPhase() ~= "Closed" then
			range:Close({
				OnCovered = request.OnCovered,
				OnClosed = function()
					state.Open = false
					safe(request.OnClosed, "Close OnClosed")
					fireChanged()
				end,
			})
			return
		end
		if phase == "Closed" then
			-- nothing open: the caller's swaps happen at once (the stub's behaviour)
			safe(request.OnCovered, "Close OnCovered")
			safe(request.OnClosed, "Close OnClosed")
			return
		end
		if phase == "Closing" then
			table.insert(closeCallbacks, request) -- one TV-off serves every caller
			return
		end
		if phase == "Opening" then
			-- (2026-11-12, audit client_ui_lobby#27) every caller is answered (a second Close used to replace the first)
			table.insert(closeCallbacks, request)
			pendingClose = pendingClose or {} -- the TV-on finishes first, then the TV-off plays
			state.Open = false
			return
		end
		table.insert(closeCallbacks, request)
		startClose()
	end

	function self.SetItem(_self: Showroom, index: number)
		if not state.Open or items[index] == nil or index == state.Index then
			return
		end
		state.Index = index
		state.Item = items[index]
		if frames ~= nil then
			local item = items[index]
			if state.View == "Item" then
				local current = turntable
				if current ~= nil then
					current:SetItem(item.ItemId, item.SkinId)
				end
				fire:SetWeapon(item.ItemId)
			else
				character:SetItem(item)
				fire:SetWeapon(item.ItemId)
				playCue("WeaponSwitch")
				syncTrigger()
			end
		end
		fireChanged()
	end

	function self.SetView(_self: Showroom, view: View)
		if not state.Open or state.View == view or table.find(VIEWS, view) == nil or table.find(views, view) == nil then
			return
		end
		local previous = state.View
		state.View = view
		applyView(previous, view)
		fireChanged()
	end

	function self.CycleView(this: Showroom): View
		local nextView = Camera.nextView(state.View)
		for _ = 1, #VIEWS do
			if table.find(views, nextView) ~= nil then
				break
			end
			nextView = Camera.nextView(nextView) -- (try-out) skip a view this item doesn't have
		end
		this:SetView(nextView)
		return state.View
	end

	function self.SetFiring(this: Showroom, on: boolean)
		if range ~= nil and range:GetPhase() ~= "Closed" then
			range:SetFiring(on) -- (2026-11-04, Test Range)
			return
		end
		if not state.Open then
			return
		end
		triggers.Api = on == true
		if on and state.View ~= "Shoulder" then
			this:SetView("Shoulder")
		end
		syncTrigger()
	end

	function self.Reload(this: Showroom)
		if not state.Open or frames == nil then
			return
		end
		if state.View == "Item" then
			this:SetView("Shoulder")
		end
		fire:Reload() -- its ReloadStart event (next frame) plays the reload stretched to Magazine.ReloadTime
	end

	function self.Inspect(_self: Showroom)
		if not state.Open or frames == nil then
			return
		end
		if state.View == "Item" then
			local current = turntable
			if current ~= nil then
				current:Flourish()
			end
			return
		end
		local gun = fire:GetGun()
		if gun ~= nil and gun.Reloading then
			return -- the reload has the hands
		end
		character:Play("Inspect")
	end

	function self.Celebrate(_self: Showroom)
		if range ~= nil and range:GetPhase() ~= "Closed" then
			range:Celebrate() -- (2026-11-04, Test Range)
			return
		end
		if not state.Open or frames == nil then
			return
		end
		local item = currentItem()
		local layer = splats
		if layer ~= nil then
			layer:Flash(rarityColor(if item ~= nil then item.SkinId else nil), os.clock())
		end
		if state.View == "Item" then
			local current = turntable
			if current ~= nil then
				current:Flourish()
			end
		else
			character:Play("Inspect")
		end
	end

	function self.IsOpen(_self: Showroom): boolean
		return state.Open
	end

	function self.GetState(_self: Showroom): State
		return snapshot()
	end

	function self.Destroy(_self: Showroom)
		if destroyed then
			return
		end
		if range ~= nil then
			pcall(function()
				range:Destroy() -- (2026-11-04, Test Range)
			end)
		end
		local running = transition
		transition = nil
		if running ~= nil then
			running:Destroy()
		end
		input:Unbind()
		if frames ~= nil or cameraTaken or scene:IsLit() then
			teardownRoom()
		end
		fire:Destroy()
		unbindStep()
		state.Open = false
		phase = "Closed"
		destroyed = true
		changed:Destroy()
		exitRequested:Destroy()
	end

	-- (optional extra, the lobby calls it when the bundle card opens; yields) the room's and the items' content
	self.Preload = function(_self: any, args: { BundleId: string?, Items: { Item }? }?)
		local list: { Instance } = {}
		local source = ReplicatedStorage:FindFirstChild("Showroom")
		if source ~= nil then
			table.insert(list, source)
		end
		local models = ReplicatedStorage:FindFirstChild("WeaponModels")
		local looks = ReplicatedStorage:FindFirstChild("WeaponSkins")
		local wanted = if args ~= nil and type(args.Items) == "table" then args.Items else items
		for _, item in wanted do
			local model = if models ~= nil then models:FindFirstChild(item.ItemId) else nil
			if model ~= nil then
				table.insert(list, model)
			end
			local look = if looks ~= nil then looks:FindFirstChild(item.SkinId) else nil
			if look ~= nil then
				table.insert(list, look)
			end
		end
		if #list > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(list)
			end)
		end
	end

	-- debug state (Showroom.describe): not part of the API
	self._describe = function(): { [string]: any }
		local current = frames
		return {
			Phase = phase,
			State = snapshot(),
			Reduced = reduced,
			CameraTaken = cameraTaken,
			StepBound = stepBound,
			StepFailed = stepFailed,
			Transition = if transition ~= nil then { Kind = (transition :: any).Kind, Time = (transition :: any).Time } else nil,
			Room = if current ~= nil then current.Room:GetFullName() else nil,
			Lit = scene:IsLit(),
			Preloaded = preloaded,
			Aim = if aimPoint ~= nil then tostring(aimPoint) else nil,
			Triggers = table.clone(triggers),
			Character = character:GetState(),
			Fire = fire:GetStats(),
			Camera = rig:GetState(),
			Turntable = if turntable ~= nil then (turntable :: Turntable.Turntable):GetState() else nil,
			Splats = if splats ~= nil then (splats :: Splats.Layer):Count() else 0,
			InputBound = input:IsBound(),
			OpenArgs = if openArgs ~= nil then (openArgs :: OpenArgs).BundleId or (if (openArgs :: OpenArgs).TryOut then Showroom.TryOutId else nil) else nil,
			TryOut = state.TryOut, -- (2026-10-15)
			Views = table.clone(views),
			TryOutScene = Showroom.tryOutScene(), -- (2026-11-04, Test Range)
			Range = if range ~= nil and range:GetPhase() ~= "Closed" then range:Describe() else nil,
		}
	end

	return self :: Showroom
end

-- Debug state of a showroom (DevBridge / playtests). Not part of the instance API.
function Showroom.describe(showroom: Showroom): { [string]: any }
	local describe = (showroom :: any)._describe
	return if type(describe) == "function" then describe() else {}
end

return Showroom

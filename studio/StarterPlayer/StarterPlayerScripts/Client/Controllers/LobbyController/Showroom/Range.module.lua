--!strict
--[[
	Showroom.Range — the Test Range (FinalWeapons PLAN §5f R1–R11, D17–D23, D27; wf-range 2026-11-04; API in
	reference/final_weapons/build/range/API.md). TEST on the Weapons screen (actions.Preview -> LobbyController openRoom ->
	Showroom:Open with TryOut = true) opens this instead of the grey try-out room while the Showroom ModuleScript's
	attribute TryOutScene is not "Room" (Showroom.tryOutScene). Client-only (D19): your own private hall, nothing reaches
	the server, range kills never count (D22).
	  * In: the SPAWN splat wipe in the item's rarity colour (D18, UiScreens.OpenWipe with Color); under it the lobby
	    swaps its screens (OnCovered: GunPreviewScreen up, whose Range frame this module shows) and the hall is built
	    (ReplicatedStorage.TestRange far above the maps, Range.Scene); as the hole opens you Super Jump in (R1: a 0.55 s
	    fall from 46 studs with the ink trail, the pad's marker, the landing splash; the camera blends from the wide shot
	    1.1 s InOut Cubic) and the HUD fades in at landing + 0.6 (R2).
	  * You: walk (Range.Body), aim (mouse locked to the centre, Alt frees it; the pad; touch), fire through
	    Showroom.TestFire with the gun's real WeaponConfig / BalanceConfig numbers and the match's visuals, zoom (RMB / LT,
	    R6; the sniper's scope view hides your avatar), G throws your grenade, X fires your ability (Range.Kit: the match's
	    sims), 1 / 2 / 3 switch to the rest of your loadout, T resets (R8). The CAMERA VIEW setting picks first or third
	    person (D27).
	  * The dummies (Range.Dummies, D23): 12 / 25 / 50 + one strafing at 35, 200 HP, the match's hit zones, red Ink hit
	    numbers with the 2 s running total, HP bars, the goo burst at 0 HP; the DPS meter (Range.Meter, R9).
	  * Out (R10): EXIT (button, B, Backspace, Esc, the red pad behind the spawn) -> deps.OnExit (Showroom.ExitRequested
	    -> LobbyController closeRoom) -> Close: EXIT's red splat, the wipe in the rarity colour, under it the hall goes and
	    the lobby puts the Weapons screen back as it was (OnCovered), OnClosed at the end.
	  * BUY (R11): a locked item with OpenArgs.TryOutHooks (the lobby's own purchase hook, the PREVIEW HUD's): one press
	    (D8); short of coins it shakes and says so; once the profile has it the status flips to YOURS.
	Without an InkSplatterScreen to wipe on (Edit mode, specs) Open and Close run synchronously.

	  Range.new(deps) -> Session      deps = { View?, CharacterVisualController, CameraController?, OnExit?, OnChanged? }
	  session:Open(args) -> boolean   session:Close(args?)   session:IsOpen()   session:GetPhase()   session:SetFiring(on)
	  session:Reset()   session:Exit()   session:Celebrate()   session:Describe()   session:Destroy()
	Pure: Range.tierOf(itemId), Range.slotOf(itemId), Range.slots(itemId, skinId, loadout?), Range.canOpen().
	Owner: wf-range (FinalWeapons build).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ItemRarity = require(ReplicatedStorage.Shared.Config.ItemRarity)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
-- (2026-11-06, bug fix: matches are first person only; reference/bugfix_2026-11-06/fp_only) the TEST range plays like a
-- match: first person while CameraConfig.FirstPerson.ForceInMatch, else the CameraView setting (as before)
local FORCE_FIRST_PERSON = (require(ReplicatedStorage.Shared.Config.CameraConfig) :: any).FirstPerson.ForceInMatch == true
-- (2026-11-10, reference/camera_view_setting) ... and like a match, the MatchView setting may pick third person
local MATCH_VIEW_CHOICE = FORCE_FIRST_PERSON
	and (require(ReplicatedStorage.Shared.Config.CameraConfig) :: any).FirstPerson.MatchViewChoice == true

local ShowroomFolder = script.Parent
local LobbyFolder = ShowroomFolder.Parent
local Controllers = LobbyFolder.Parent
local Character = require(ShowroomFolder.Character)
local TestFire = require(ShowroomFolder.TestFire)
local RoomCamera = require(ShowroomFolder.Camera)
local LoadoutRules = require(LobbyFolder.LoadoutRules)

local Scene = require(script.Scene)
local Dummies = require(script.Dummies)
local Meter = require(script.Meter)
local Body = require(script.Body)
local Kit = require(script.Kit)
local Hud = require(script.Hud)
local Input = require(script.Input)
local ViewGun = require(script.ViewGun)

export type Item = { ItemId: string, SkinId: string }
export type Deps = {
	View: any?,
	CharacterVisualController: any,
	CameraController: any?,
	OnExit: (() -> ())?,
	OnChanged: (() -> ())?,
}
export type OpenArgs = {
	TryOut: boolean?,
	Items: { Item },
	Index: number?,
	InkColor: Color3?,
	OnCovered: (() -> ())?,
	OnOpened: (() -> ())?,
	TryOutHooks: any?,
	Loadout: any?,
}
export type CloseArgs = { OnCovered: (() -> ())?, OnClosed: (() -> ())? }
export type Phase = "Closed" | "Opening" | "Open" | "Closing"
export type Session = {
	Open: (self: Session, args: OpenArgs) -> boolean,
	Close: (self: Session, args: CloseArgs?) -> (),
	IsOpen: (self: Session) -> boolean,
	GetPhase: (self: Session) -> Phase,
	SetFiring: (self: Session, on: boolean) -> (),
	Reset: (self: Session) -> (),
	Exit: (self: Session) -> (),
	Celebrate: (self: Session) -> (),
	Describe: (self: Session) -> { [string]: any },
	Destroy: (self: Session) -> (),
}

local Range = {}

Range.RenderName = "InkwaveTestRange"
Range.Reason = "TestRange" -- InputController reasons (free mouse left to us, the OS arrow hidden while aiming)
Range.LandAfter = 0.3 -- s after the hole starts opening: the landing (preview: reveal + 0.3)
Range.BlendAfter = 0.15 -- s after it: the camera starts its 1.1 s blend
Range.HudAfter = 0.9 -- s after it: the HUD fades in (the landing + 0.6, R2)
-- (2026-11-12, audit client_ui_lobby#27) s an open waits for its wipe's reveal before it finishes without it
Range.OpeningTimeout = 8
Range.AimDistance = 400
Range.PollEvery = 0.25 -- s between reads of the purchase state
Range.MarkerRadius = 3
Range.Splat = table.freeze({ Round = 1.3, Beam = 2.2, Rocket = 4.4, Grenade = 5.5, Land = 3 })
-- the FinalWeapons card colours per tier (PLAN §5e: plate / face); the chip and the wipe use the face (D18)
Range.Tiers = table.freeze({
	Common = table.freeze({ Plate = Color3.fromHex("4D4D4D"), Face = Color3.fromHex("E9E9E9"), Label = "COMMON" }),
	Uncommon = table.freeze({ Plate = Color3.fromHex("44BE5A"), Face = Color3.fromHex("01F511"), Label = "UNCOMMON" }),
	Rare = table.freeze({ Plate = Color3.fromHex("4467BE"), Face = Color3.fromHex("0192F5"), Label = "RARE" }),
	Epic = table.freeze({ Plate = Color3.fromHex("7844BE"), Face = Color3.fromHex("BC01F5"), Label = "EPIC" }),
	Legendary = table.freeze({ Plate = Color3.fromHex("C58C3C"), Face = Color3.fromHex("F58F01"), Label = "LEGENDARY" }),
} :: { [string]: { Plate: Color3, Face: Color3, Label: string } })

-- The item's tier (ItemRarity, the cards' colours) and its plate / face / label.
function Range.tierOf(itemId: string?): (string, { Plate: Color3, Face: Color3, Label: string })
	local tier = ItemRarity.of(itemId)
	return tier, Range.Tiers[tier] or Range.Tiers.Common
end

-- "Primary" | "Secondary" | "Utility" | "Special" (nil: not a loadout item)
function Range.slotOf(itemId: string?): string?
	if type(itemId) ~= "string" or itemId == "" then
		return nil
	end
	local item = (ItemCatalog.Items :: any)[itemId]
	if type(item) == "table" then
		if item.Kind == "Special" then
			return "Special"
		elseif item.Kind == "SubWeapon" then
			return "Utility"
		end
		local arsenal = item.Arsenal
		if type(arsenal) == "table" and type(arsenal.Slot) == "string" then
			return arsenal.Slot
		end
	end
	local def = (WeaponConfig.Weapons :: any)[itemId]
	if type(def) == "table" and type(def.Slot) == "string" then
		return def.Slot
	end
	if (SubWeaponConfig.Subs :: any)[itemId] ~= nil then
		return "Utility"
	end
	if (SpecialConfig.Specials :: any)[itemId] ~= nil then
		return "Special"
	end
	return nil
end

export type Slots = { Primary: Item?, Secondary: Item?, Utility: Item?, Special: Item?, Held: Item? }

-- The tested item in its own slot and the rest of the loadout on the others (PLAN §5f: 1 / 2 / G / X as in a match);
-- the hands hold the tested item when it is a gun (the RPG too), else the primary.
function Range.slots(itemId: string, skinId: string?, loadout: any?): Slots
	local L = if type(loadout) == "table" then loadout else LoadoutRules.Default
	local skins = if type(L.Skins) == "table" then L.Skins else {}
	local slot = Range.slotOf(itemId)
	local function entry(name: string, fallback: any): Item?
		local id = if slot == name then itemId else fallback
		if type(id) ~= "string" or id == "" then
			return nil
		end
		local skin = if id == itemId then skinId else skins[name]
		return { ItemId = id, SkinId = if type(skin) == "string" and skin ~= "" then skin else LoadoutRules.DefaultSkin }
	end
	local out: Slots = {
		Primary = entry("Primary", L.Primary),
		Secondary = entry("Secondary", L.Secondary),
		Utility = entry("Utility", L.Utility),
		Special = entry("Special", L.Special),
		Held = nil,
	}
	if (WeaponConfig.Weapons :: any)[itemId] ~= nil and slot ~= nil then
		out.Held = (out :: any)[slot]
	end
	if out.Held == nil then
		out.Held = out.Primary
	end
	return out
end

-- The hall can be built (the template is there).
function Range.canOpen(): boolean
	local template = ReplicatedStorage:FindFirstChild(Scene.TemplateName)
	return template ~= nil and template:IsA("Model")
end

local function safe(callback: (() -> ())?, label: string)
	if callback == nil then
		return
	end
	local ok, problem = pcall(callback)
	if not ok then
		warn(string.format("[TestRange] %s failed: %s", label, tostring(problem)))
	end
end

local function lazy(name: string, from: Instance?): any
	local ok, module = pcall(function(): any
		local source = (from or Controllers):FindFirstChild(name)
		return if source ~= nil then require(source :: ModuleScript) else nil
	end)
	return if ok then module else nil
end

-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the controllers a frame reads (the settings, the input
-- controller, the renderer while you jump in), kept once found: lazy() made a closure, a pcall, a FindFirstChild and
-- a require for each, up to four times a frame. A miss is not kept (the next call looks again, as lazy() did);
-- build() forgets them all, so every open looks them up afresh.
local kept: { [string]: any } = {}

local function keptLazy(name: string): any
	local module = kept[name]
	if module == nil then
		module = lazy(name)
		kept[name] = module
	end
	return module
end

local function renderer(): any
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) kept like keptLazy's
	local module = kept["Rendering.ProjectileRenderer"]
	if module == nil then
		module = lazy("ProjectileRenderer", Controllers.Parent:FindFirstChild("Rendering"))
		kept["Rendering.ProjectileRenderer"] = module
	end
	return module
end

local function ink(method: string, ...: any)
	local r = renderer()
	if r ~= nil and type(r[method]) == "function" then
		pcall(r[method], r, ...)
	end
end

local function playCue(cue: string)
	local audio = lazy("AudioController")
	if audio ~= nil then
		pcall(function()
			audio:Play(cue, nil, nil)
		end)
	end
end

-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the same calls in the same pcalls as before, made once instead
-- of as a new closure on every call (the step and the input read several settings a frame, and the step sets the
-- cursor icon)
local function readSetting(settings: any, name: string): any
	return settings:GetValue(name)
end

local function hideCursorIcon(inputController: any, hidden: boolean)
	inputController:SetCursorIconHidden(Range.Reason, hidden)
end

local function setting(name: string): any
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) kept once found
	local settings = keptLazy("SettingsController")
	if settings == nil then
		return nil
	end
	local ok, value = pcall(readSetting, settings, name)
	return if ok then value else nil
end

local function settingNumber(name: string, fallback: number): number
	local value = setting(name)
	return if type(value) == "number" and value == value then value else fallback
end

-- the wipe in `color` (UiScreens.OpenWipe); false = it can't play (no InkSplatterScreen here, or another owns it)
local function wipe(color: Color3, onCovered: () -> (), onRevealed: () -> ()): boolean
	local ok, started = pcall(function(): boolean
		local screens = Controllers:FindFirstChild("UiScreens")
		local openWipe = if screens ~= nil then screens:FindFirstChild("OpenWipe") else nil
		if screens == nil or openWipe == nil then
			return false
		end
		local UiScreens = require(screens :: ModuleScript) :: any
		local OpenWipe = require(openWipe :: ModuleScript) :: any
		local Keys = require(ReplicatedStorage.Shared.Types.Keys) :: any
		local screen = UiScreens:Get(Keys.UiScreens.InkSplatterScreen)
		if screen == nil then
			return false
		end
		return OpenWipe.Open(screen, onCovered, onRevealed, { Color = color }) == true
	end)
	return ok and started == true
end

function Range.new(deps: Deps): Session
	local phase: Phase = "Closed"
	local destroyed = false
	local openArgs: OpenArgs? = nil
	local closeCallbacks: { CloseArgs } = {}
	local pendingClose: CloseArgs? = nil
	local item: Item? = nil
	local slots: Slots = {}
	local held: Item? = nil
	local tier = "Common"
	local tierInfo = Range.Tiers.Common
	local inkColor = Color3.fromRGB(178, 240, 44)
	local hooks: any = nil
	local unsubscribe: (() -> ())? = nil
	local owned = false
	local price: number? = nil
	local pollAt = 0
	local scene = Scene.new()
	local frames: Scene.Frames? = nil
	local field: any = nil
	local meter = Meter.new()
	local body: any = nil
	local kit: any = nil
	local hud: any = nil
	local viewGun: any = nil -- first person: the FPS template arms holding the gun (D27)
	local character = Character.new(deps.CharacterVisualController)
	local stepBound = false
	local cameraTaken = false
	local cameraModeBefore: string? = nil
	local cameraBefore: { Type: Enum.CameraType, Fov: number }? = nil -- (audit client_ui_lobby#28)
	local viewWasActive = false
	local mouseTaken = false
	local triggers = { Fire = false, Zoom = false, Api = false }
	local revealAt: number? = nil
	local landed = false
	local hudShownAt: number? = nil
	local opened = false
	local exiting = false
	local exitAt = 0
	local celebratedAt = -math.huge
	local lastDirect: string? = nil
	local counts = { Shots = 0, Hits = 0, Splats = 0, Network = 0 }
	local view = "Third"
	local aimPoint: Vector3? = nil
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the aim's RaycastParams, kept with the hall model its
	-- filter holds (made again for another hall)
	local aimParams: RaycastParams? = nil
	local aimModel: Instance? = nil

	local self = {} :: Session
	local input: any = nil

	local function now(): number
		return os.clock()
	end

	local function changed()
		safe(deps.OnChanged, "OnChanged")
	end

	local function heldDef(): any
		local current = held
		return if current ~= nil then (WeaponConfig.Weapons :: any)[current.ItemId] else nil
	end

	------------------------------------------------------------------------------------------------
	-- Shots: TestFire's hits land on the dummies (or ink the hall)
	------------------------------------------------------------------------------------------------

	local function onResults(results: { any })
		local t = now()
		for _, result in results do
			if result ~= nil then
				counts.Hits += 1
				meter:Add(result.Damage, result.Head == true, t)
				if result.Splatted then
					counts.Splats += 1
					playCue("SplatEnemy")
				end
			end
		end
		if #results > 0 then
			playCue("HitMarker")
		end
	end

	local function directDamage(def: any, hit: any): number
		if def.Archetype == "Charger" then
			return ChargerRules.Damage(def, math.clamp(hit.Charge or 1, 0, 1))
		end
		return if type(def.Damage) == "number" then def.Damage else 0
	end

	local function onHit(hit: any)
		local currentField = field
		local def = hit.Definition
		if currentField == nil or type(def) ~= "table" then
			return
		end
		local combatant = hit.CombatantId
		if type(combatant) == "number" and combatant ~= 0 then
			local id = currentField:IdOf(combatant)
			if id == nil then
				return
			end
			local result: any = nil
			if hit.Kind == "Rocket" then
				-- a direct rocket: its own damage, no zones (the match: blasters ignore hit zones); the splash skips it
				lastDirect = id
				result = currentField:Damage(id, directDamage(def, hit))
			else
				local direction = hit.Direction
				if typeof(direction) ~= "Vector3" or direction.Magnitude < 1e-3 then
					local span = hit.Position - hit.From
					direction = if span.Magnitude > 1e-3 then span.Unit else Vector3.new(0, 0, -1)
				end
				local d = (direction :: Vector3).Unit
				result = currentField:Shot(def, id, directDamage(def, hit), hit.Position - d * 2, hit.Position + d * 2, (hit.Position - hit.From).Magnitude)
			end
			onResults({ result })
		elseif hit.Kind == "Blast" then
			local block = def.Blaster
			if type(block) == "table" then
				local results = {}
				for _, dummy in currentField:List() do
					if dummy.Alive and dummy.Id ~= lastDirect then
						local distance = (dummy.Feet + Vector3.new(0, 2.9, 0) - hit.Position).Magnitude
						local damage = Dummies.blastDamage(math.max(0, distance - Dummies.Radius), block.SplashRadius or 10, block.SplashDamageNear or 80, block.SplashDamageFar or 25, 0)
						if damage > 0 then
							table.insert(results, currentField:Damage(dummy.Id, damage))
						end
					end
				end
				onResults(results)
				if scene ~= nil then
					scene:Splat(hit.Position, Vector3.yAxis, Range.Splat.Rocket, inkColor)
				end
			end
			lastDirect = nil
		else
			-- the hall: an ink mark stays where it landed
			local normal = if typeof(hit.Normal) == "Vector3" then hit.Normal else Vector3.yAxis
			local size = if hit.Kind == "Beam" then Range.Splat.Beam else Range.Splat.Round
			scene:Splat(hit.Position, normal, size, inkColor)
		end
	end

	local function firstPersonMuzzle(): (Vector3?, Vector3?)
		local currentBody = body
		if currentBody == nil then
			return nil, nil
		end
		local cam = currentBody:GetCamera()
		return cam.Position + cam.RightVector * 0.9 - cam.UpVector * 0.9 + cam.LookVector * 2, cam.LookVector
	end

	local fire = TestFire.new({
		GetInk = function(): Color3
			return inkColor
		end,
		GetMuzzle = function(): (Vector3?, Vector3?)
			if view == "First" then
				local current = viewGun
				if current ~= nil then
					local at, direction = current:GetMuzzle()
					if at ~= nil then
						return at, direction
					end
				end
				return firstPersonMuzzle()
			end
			return character:GetMuzzle()
		end,
		GetChest = function(): Vector3
			local currentBody = body
			return if currentBody ~= nil then currentBody:GetFeet() + Vector3.new(0, Character.ChestHeight, 0) else character:GetChest()
		end,
		GetWall = function(): BasePart?
			return nil
		end,
		GetRoom = function(): Instance?
			local current = frames
			return if current ~= nil then current.Model else nil
		end,
		GetSplats = function(): any
			return nil
		end,
		OnShot = function(charge: number?)
			counts.Shots += 1
			character:Fire()
			if view == "First" and viewGun ~= nil then
				viewGun:OnShot()
			end
			if character:IsPlaying("Inspect") then
				character:Cancel()
			end
			local def = heldDef()
			local currentBody = body
			if def ~= nil and currentBody ~= nil then
				local recoil = def.Recoil or 0
				local charger = def.Charger
				if charge ~= nil and charger ~= nil and type(charger.RecoilPerCharge) == "number" then
					recoil += charger.RecoilPerCharge * charge
				end
				currentBody:Kick(recoil)
			end
		end,
		OnBlast = function(position: Vector3)
			local currentBody = body
			if currentBody ~= nil then
				currentBody:Shake(TestFire.RocketShake, (currentBody:GetCamera().Position - position).Magnitude)
			end
		end,
		Now = now,
		HitTargets = function(): { any }
			local current = field
			return if current ~= nil then current:Targets() else {}
		end,
		CastTargets = function(from: Vector3, to: Vector3): (Vector3?, number?)
			local current = field
			local def = heldDef()
			if current == nil then
				return nil, nil
			end
			local radius = if def ~= nil and def.Charger ~= nil then ChargerRules.HitRadius(def) else 0
			local id, fraction = current:HitSegment(from, to, radius)
			if id == nil or fraction == nil then
				return nil, nil
			end
			local index = 0
			for i, spot in Dummies.Spots do
				if spot.Id == id then
					index = i
				end
			end
			return from + (to - from) * fraction, -index
		end,
		OnHit = onHit,
	})

	------------------------------------------------------------------------------------------------
	-- Camera, mouse
	------------------------------------------------------------------------------------------------

	local function takeCamera()
		if cameraTaken then
			return
		end
		cameraTaken = true
		-- (2026-11-12, audit client_ui_lobby#28) the range writes CameraType and FieldOfView every frame: kept to give back
		local camera = Workspace.CurrentCamera
		cameraBefore = if camera ~= nil then { Type = camera.CameraType, Fov = camera.FieldOfView } else nil
		local lobbyView = deps.View
		viewWasActive = false
		if lobbyView ~= nil then
			pcall(function()
				viewWasActive = lobbyView:IsActive() == true
				lobbyView:Suspend()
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
		local inputController = lazy("InputController")
		if inputController ~= nil then
			mouseTaken = true
			pcall(function()
				inputController:SetRobloxMouse(Range.Reason, true)
				inputController:SetCursorIconHidden(Range.Reason, true)
			end)
		end
	end

	local function giveCameraBack()
		if mouseTaken then
			mouseTaken = false
			local inputController = lazy("InputController")
			if inputController ~= nil then
				pcall(function()
					inputController:SetCursorIconHidden(Range.Reason, false)
					inputController:SetRobloxMouse(Range.Reason, false)
				end)
			end
			pcall(function()
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
				UserInputService.MouseIconEnabled = true
			end)
		end
		if not cameraTaken then
			return
		end
		cameraTaken = false
		-- (2026-11-12, audit client_ui_lobby#28) the camera as it was, before its controller takes it again
		local camera = Workspace.CurrentCamera
		local was = cameraBefore
		cameraBefore = nil
		if camera ~= nil and was ~= nil then
			pcall(function()
				camera.CameraType = was.Type
				camera.FieldOfView = was.Fov
			end)
		end
		local controller = deps.CameraController
		local before = cameraModeBefore
		cameraModeBefore = nil
		if controller ~= nil and before ~= nil then
			pcall(function()
				controller:SetMode(before)
			end)
		end
		local lobbyView = deps.View
		if lobbyView ~= nil then
			pcall(function()
				lobbyView:Resume()
			end)
		end
	end

	------------------------------------------------------------------------------------------------
	-- Loadout slots, BUY
	------------------------------------------------------------------------------------------------

	local function hold(entry: Item?)
		if entry == nil or (WeaponConfig.Weapons :: any)[entry.ItemId] == nil then
			return
		end
		local current = held
		if current ~= nil and current.ItemId == entry.ItemId and current.SkinId == entry.SkinId then
			return
		end
		held = entry
		triggers.Fire = false
		fire:SetWeapon(entry.ItemId)
		character:SetItem(entry)
		playCue("WeaponSwitch")
	end

	local function readOwned(): (boolean, number?, any)
		local current = hooks
		if current == nil or type(current.State) ~= "function" then
			return true, nil, nil
		end
		local ok, state = pcall(current.State)
		if not ok or type(state) ~= "table" then
			return owned, price, nil
		end
		return state.Owned == true, if type(state.Price) == "number" then state.Price else nil, state
	end

	local function buy()
		local current = hooks
		local currentHud = hud
		if current == nil or currentHud == nil or owned then
			return
		end
		local isOwned, itemPrice, state = readOwned()
		if isOwned or state == nil then
			return
		end
		if state.Ready ~= true then
			currentHud:Notice("Loading your profile...")
			return
		end
		local coins = if type(state.Coins) == "number" then state.Coins else 0
		if itemPrice == nil or itemPrice <= 0 then
			return
		end
		if coins < itemPrice then
			playCue("UiError")
			currentHud:Deny("Not enough coins")
			return
		end
		currentHud:Press("Buy")
		playCue("UiConfirm")
		-- one press (D8): the lobby's buy(entry) arms on the first call and sends on the second
		pcall(current.Buy)
		local _, _, after = readOwned()
		if after ~= nil and after.Phase == "Confirm" then
			pcall(current.Buy)
		end
		-- (2026-11-13, audit client_ui_lobby#39) BUYING... only for a buy that went out: the lobby drops a press inside
		-- its purchase spacing (or a failed send) back to Idle, and then the range says so instead
		local _, _, sent = readOwned()
		if sent ~= nil and sent.Phase == "Idle" then
			playCue("UiError")
			currentHud:Deny("Please wait a moment")
			return
		end
		currentHud:Notice("BUYING...")
	end

	------------------------------------------------------------------------------------------------
	-- (2026-11-08, FiringRangeUI) FAVORITE and EDIT: the Weapons screen's two, for the item in your hands
	------------------------------------------------------------------------------------------------
	local favoriteOn = false
	local favoriteHold = 0 -- the profile is trusted again after this (a press waits for its save)

	local function itemKind(): string?
		local record = if item ~= nil then (ItemCatalog.Items :: any)[(item :: Item).ItemId] else nil
		return if type(record) == "table" and type(record.Kind) == "string" then record.Kind else nil
	end

	local function pressFavorite()
		local current = hooks
		local currentHud = hud
		if current == nil or currentHud == nil or not owned or type(current.Favorite) ~= "function" then
			return
		end
		local kind = itemKind()
		if kind ~= "Weapon" and kind ~= "SubWeapon" then
			return
		end
		favoriteOn = not favoriteOn
		favoriteHold = now() + 3
		currentHud:SetFavorite(favoriteOn)
		currentHud:Press("Favorite")
		playCue("UiClick")
		pcall(current.Favorite, favoriteOn)
	end

	------------------------------------------------------------------------------------------------
	-- Exit, reset
	------------------------------------------------------------------------------------------------

	function self.Exit(_self: Session)
		if phase ~= "Open" and phase ~= "Opening" then
			return
		end
		if exiting then
			return
		end
		exiting = true
		exitAt = now()
		local currentHud = hud
		if currentHud ~= nil then
			currentHud:Press("Exit")
		end
		playCue("UiBack")
		local onExit = deps.OnExit
		if onExit ~= nil then
			safe(onExit, "OnExit")
		else
			self:Close(nil)
		end
	end

	-- (2026-11-08, FiringRangeUI) EDIT: back to the Weapons screen on this gun's skins (the lobby's hook sets that up, then the normal exit)
	function self.Edit(_self: Session)
		local current = hooks
		if not owned or current == nil or type(current.Edit) ~= "function" then
			return
		end
		local kind = itemKind()
		if kind ~= "Weapon" and kind ~= "SubWeapon" then
			return
		end
		local currentHud = hud
		if currentHud ~= nil then
			currentHud:Press("Edit")
		end
		pcall(current.Edit)
		self:Exit()
	end

	function self.Reset(_self: Session)
		if frames == nil then
			return
		end
		if field ~= nil then
			field:Reset()
		end
		meter:Reset()
		scene:ClearInk(0.35)
		if kit ~= nil then
			kit:Reset()
		end
		playCue("UiClick")
	end

	------------------------------------------------------------------------------------------------
	-- Input
	------------------------------------------------------------------------------------------------

	local function aimDirection(): Vector3
		local currentBody = body
		if currentBody == nil then
			return Vector3.new(0, 0, -1)
		end
		local origin, direction = currentBody:GetAimRay()
		local target = aimPoint or (origin + direction * 60)
		local from = currentBody:GetFeet() + Vector3.new(0, Character.ChestHeight, 0)
		local span = target - from
		return if span.Magnitude > 1e-3 then span.Unit else direction
	end

	local function onAction(name: string, began: boolean)
		if phase ~= "Open" and phase ~= "Opening" then
			return
		end
		local currentBody = body
		local arriving = currentBody == nil or currentBody:IsArriving(now())
		if name == "Fire" then
			triggers.Fire = began
		elseif name == "Zoom" then
			triggers.Zoom = began
		elseif name == "Exit" then
			if began then
				self:Exit()
			end
		elseif not began then
			return
		elseif name == "Reset" then
			self:Reset()
		elseif name == "Buy" then
			buy()
		elseif name == "Favorite" then
			pressFavorite()
		elseif name == "Edit" then
			self:Edit()
		elseif arriving then
			return -- nothing else until you have landed
		elseif name == "Reload" then
			if fire:Reload() then
				local gun = fire:GetGun()
				character:Play("Reload", if gun ~= nil then gun.ReloadTime else nil)
			end
		elseif name == "Slot1" then
			hold(slots.Primary)
		elseif name == "Slot2" then
			hold(slots.Secondary)
		elseif name == "Slot3" then
			hold(slots.Utility)
		elseif name == "Grenade" then
			local utility = slots.Utility
			if utility ~= nil and (SubWeaponConfig.Subs :: any)[utility.ItemId] ~= nil and kit ~= nil and currentBody ~= nil then
				if kit:Throw(utility.ItemId, currentBody:GetFeet(), aimDirection(), currentBody:GetVelocity()) then
					playCue("BombThrow")
				end
			elseif utility ~= nil then
				hold(utility) -- the RPG sits in the utility slot: G takes it in hand
			end
		elseif name == "Ability" then
			local special = slots.Special
			if special ~= nil and kit ~= nil and currentBody ~= nil then
				if kit:Ability(special.ItemId, currentBody:GetFeet(), aimDirection(), currentBody:GetVelocity()) and special.ItemId == "TidalSlam" then
					playCue("SpecialSlam")
				end
			end
		end
	end

	input = Input.new({
		Action = onAction,
		Settings = setting,
	})

	------------------------------------------------------------------------------------------------
	-- The hall: build / tear down
	------------------------------------------------------------------------------------------------

	local function playerGui(): Instance?
		local player = Players.LocalPlayer
		return if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	end

	local function previewGui(): ScreenGui?
		local gui = playerGui()
		local screen = if gui ~= nil then gui:FindFirstChild("GunPreviewScreen") else nil
		return if screen ~= nil and screen:IsA("ScreenGui") then screen else nil
	end

	local emergencyClose: () -> ()
	local step: (dt: number) -> ()

	local function bindStep()
		-- only in a running game: in Edit (specs) a frame would write the Edit camera (tests drive _step themselves)
		if not stepBound and RunService:IsRunning() then
			stepBound = true
			RunService:BindToRenderStep(Range.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap("Showroom.Range", function(dt: number)
				step(dt)
			end))
		end
	end

	local function unbindStep()
		if stepBound then
			stepBound = false
			RunService:UnbindFromRenderStep(Range.RenderName)
		end
	end

	local function build()
		table.clear(kept) -- (2026-11-13, round 4 perf, audit client_ui_lobby#32) every open looks them up afresh
		takeCamera()
		local built = scene:Open()
		frames = built
		if built == nil then
			return
		end
		local folder = built.Model.Parent or built.Model
		field = Dummies.new({
			Parent = folder,
			Origin = built.Origin,
			Ink = inkColor,
			Effects = {
				Goo = function(position: Vector3, color: Color3)
					ink("PlayInkGoo", position, Vector3.yAxis, color, nil, "Death", 1, false)
				end,
				Spray = function(position: Vector3, normal: Vector3, color: Color3, count: number)
					ink("PlayInkGlobs", position, normal, color, count, 0.6, nil, nil, false)
				end,
			},
		})
		body = Body.new({ Frames = built, Character = character })
		viewGun = ViewGun.new({ PlayCue = playCue })
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) one RaycastParams for this hall's casts (a flying
		-- grenade made a new one on every cast): the same filter, this hall's model, which never changes for this kit
		local worldParams = RaycastParams.new()
		worldParams.FilterType = Enum.RaycastFilterType.Include
		worldParams.FilterDescendantsInstances = { built.Model }
		worldParams.RespectCanCollide = true
		kit = Kit.new({
			Folder = folder,
			World = {
				Raycast = function(origin: Vector3, displacement: Vector3): any
					local params = worldParams
					local hit = Workspace:Raycast(origin, displacement, params)
					if hit == nil then
						return nil
					end
					return { Position = hit.Position, Normal = hit.Normal, Instance = hit.Instance, Fraction = hit.Distance / math.max(displacement.Magnitude, 1e-6) }
				end,
			},
			Field = field,
			Ground = built.Floor,
			Bounds = built.Bounds,
			GetInk = function(): Color3
				return inkColor
			end,
			Now = now,
			OnResults = function(results: { any }, kind: string)
				onResults(results)
				if kind == "Grenade" then
					local last = results[1]
					local _ = last
				end
			end,
			OnShake = function(amount: number, position: Vector3)
				local currentBody = body
				if currentBody ~= nil then
					currentBody:Shake(amount, (currentBody:GetCamera().Position - position).Magnitude)
				end
				scene:Splat(Vector3.new(position.X, built.Floor, position.Z), Vector3.yAxis, Range.Splat.Grenade, inkColor)
			end,
			Act = function(action: string)
				character:Fire() -- the arm moves (the display puppet has no throw pose of its own here)
				local _ = action
			end,
		})
		local start = held or slots.Primary
		if start ~= nil then
			character:Spawn(built.Spawn, start, inkColor)
			fire:SetWeapon(if (WeaponConfig.Weapons :: any)[start.ItemId] ~= nil then start.ItemId else nil)
		end
		body:Place(built.Spawn)
		meter:Reset()
		local gui = previewGui()
		hud = Hud.new(gui)
		local currentItem = item :: Item
		hud:Show({
			ItemName = (function(): string
				local record = (ItemCatalog.Items :: any)[currentItem.ItemId]
				return if type(record) == "table" and type(record.DisplayName) == "string" then record.DisplayName else currentItem.ItemId
			end)(),
			TierLabel = tierInfo.Label,
			Color = tierInfo.Face,
			Owned = owned,
			Price = price,
			-- (2026-11-08, FiringRangeUI) the weapon's info, FAVORITE / EDIT
			Description = (function(): string?
				local catalog = lazy("Catalog", Controllers:FindFirstChild("UIController"))
				if type(catalog) ~= "table" or type(catalog.weapon) ~= "function" then
					return nil
				end
				local ok, value = pcall(catalog.weapon, currentItem.ItemId)
				return if ok and type(value) == "table" and type(value.Description) == "string" then value.Description else nil
			end)(),
			TypeLabel = (function(): string
				local kind = itemKind()
				return if kind == "SubWeapon" then "UTILITY" elseif kind == "Special" then "ABILITY" else "WEAPON"
			end)(),
			CanFavorite = itemKind() == "Weapon" or itemKind() == "SubWeapon",
			CanEdit = itemKind() == "Weapon" or itemKind() == "SubWeapon",
			Favorite = favoriteOn,
			Coins = (function(): number?
				local _, _, state = readOwned()
				return if state ~= nil then state.Coins else nil
			end)(),
			Gems = (function(): number?
				local _, _, state = readOwned()
				return if state ~= nil then state.Gems else nil
			end)(),
		})
		hud:Bind({
			Exit = function()
				self:Exit()
			end,
			Buy = buy,
			Favorite = pressFavorite,
			Edit = function()
				self:Edit()
			end,
			Plus = function(_key: string)
				local currentHud = hud
				if currentHud ~= nil then
					currentHud:Notice("Soon!")
				end
				playCue("UiError")
			end,
			Touch = function(name: string, down: boolean)
				if input ~= nil then
					input:SetVirtual(name, down)
				end
			end,
		})
		input:Bind()
		bindStep()
	end

	local function teardown()
		triggers.Fire, triggers.Zoom, triggers.Api = false, false, false
		if input ~= nil then
			input:Unbind()
		end
		unbindStep()
		fire:Cancel()
		fire:SetWeapon(nil)
		ink("DropInk", "range:jump")
		character:Destroy()
		if kit ~= nil then
			pcall(function()
				kit:Destroy()
			end)
			kit = nil
		end
		if field ~= nil then
			pcall(function()
				field:Destroy()
			end)
			field = nil
		end
		if hud ~= nil then
			pcall(function()
				hud:Destroy()
			end)
			hud = nil
		end
		if viewGun ~= nil then
			pcall(function()
				viewGun:Destroy()
			end)
			viewGun = nil
		end
		local off = unsubscribe
		unsubscribe = nil
		if off ~= nil then
			pcall(off)
		end
		body = nil
		local ok, problem = pcall(function()
			scene:Close()
		end)
		if not ok then
			warn("[TestRange] scene close failed: " .. tostring(problem))
		end
		frames = nil
		aimParams, aimModel = nil, nil -- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the hall is gone
		giveCameraBack()
	end

	------------------------------------------------------------------------------------------------
	-- The frame
	------------------------------------------------------------------------------------------------

	local function stepArrival(t: number, feet: Vector3)
		local reveal = revealAt
		local built = frames
		if reveal == nil or built == nil or landed then
			return
		end
		local landAt = reveal + Range.LandAfter
		local pad = built.Spawn.Position
		if t < landAt then
			ink("CarryInk", "range:jump", feet + Vector3.new(0, 1.2, 0), inkColor, "SuperJumpSelf")
			ink("FieldInk", "range:marker", pad, Range.MarkerRadius, inkColor, "JumpMarker")
			return
		end
		landed = true
		ink("DropInk", "range:jump")
		ink("PlayInkSplat", pad, Vector3.yAxis, inkColor, 6.5, false)
		ink("PlayInkRing", pad, Range.MarkerRadius, inkColor)
		ink("PlayInkSet", pad + Vector3.new(0, 0.1, 0), Vector3.yAxis, inkColor, "JumpRipple", 1.8, nil)
		scene:Splat(pad, Vector3.yAxis, Range.Splat.Land, inkColor)
		playCue("SuperJumpLand")
		local currentBody = body
		if currentBody ~= nil then
			currentBody:Shake(0.35, nil)
		end
	end

	local function pollOwned(t: number)
		if hooks == nil or t < pollAt then
			return
		end
		pollAt = t + Range.PollEvery
		local isOwned, itemPrice, polled = readOwned()
		-- (2026-11-08, FiringRangeUI) the coins and gems, and a favourite the server settled
		if polled ~= nil and hud ~= nil then
			local currentHud = hud
			currentHud:SetCurrency(polled.Coins, polled.Gems)
			if t >= favoriteHold and (polled.Favorite == true) ~= favoriteOn then
				favoriteOn = polled.Favorite == true
				currentHud:SetFavorite(favoriteOn)
			end
		end
		if isOwned ~= owned or itemPrice ~= price then
			local bought = isOwned and not owned
			owned, price = isOwned, itemPrice
			local currentHud = hud
			if currentHud ~= nil then
				currentHud:SetOwned(owned, price)
				if bought then
					currentHud:Notice("OWNED!")
					self:Celebrate()
				end
			end
		end
	end

	local function onExitPad(feet: Vector3): boolean
		local built = frames
		local padPart = if built ~= nil then built.ExitPad else nil
		if padPart == nil or built == nil then
			return false
		end
		local localPoint = padPart.CFrame:PointToObjectSpace(feet)
		return math.abs(localPoint.X) <= padPart.Size.X / 2 and math.abs(localPoint.Z) <= padPart.Size.Z / 2 and feet.Y <= built.Floor + 1
	end

	-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the frame's work as one function made once: step (below)
	-- made a new closure for its pcall every frame, and one more for the lobby-view check. The same code in the same
	-- pcall (the do block keeps the body's lines as they were).
	local function viewActive(): boolean
		return deps.View:IsActive() == true
	end

	local function stepFrame(dt: number, built: Scene.Frames, currentBody: any)
		do
			local t = now()
			-- the hall went away under us (removed by someone else): close at once
			if built.Model.Parent == nil then
				emergencyClose()
				return
			end
			-- the lobby view stopped (the player left the lobby): close at once
			if viewWasActive and deps.View ~= nil then
				-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) no closure a frame
				local okActive, active = pcall(viewActive)
				if okActive and not active then
					emergencyClose()
					return
				end
			end
			view = if FORCE_FIRST_PERSON
				then (if MATCH_VIEW_CHOICE and setting("MatchView") == "Third" then "Third" else "First")
				elseif setting("CameraView") == "First" then "First"
				else "Third"
			local frameInput = input:Read(dt)
			local def = heldDef()
			local gun = fire:GetGun()
			local zoomBlock = if def ~= nil then def.Zoom else nil
			local charger = def ~= nil and def.Archetype == "Charger"
			local arriving = currentBody:IsArriving(t)
			local speed = Body.RunSpeed
			if def ~= nil then
				if triggers.Fire and type(def.MoveSpeedFiring) == "number" then
					speed = math.min(speed, def.MoveSpeedFiring)
				end
				if triggers.Zoom and zoomBlock ~= nil and type(zoomBlock.MoveSpeed) == "number" then
					speed = math.min(speed, zoomBlock.MoveSpeed)
				end
				if charger and gun ~= nil and gun.Charging then
					speed = math.min(speed, ChargerRules.MoveSpeed(def, gun.Charge))
				end
			end
			local blockers = {}
			if field ~= nil then
				for _, dummy in field:List() do
					if dummy.Alive then
						table.insert(blockers, dummy.Feet)
					end
				end
			end
			local pose, fov = currentBody:Step(dt, t, {
				Move = frameInput.Move,
				Jump = frameInput.Jump,
				Look = frameInput.Look,
				Zoom = triggers.Zoom and def ~= nil and not arriving,
				Scope = charger,
				ZoomFov = if zoomBlock ~= nil and type(zoomBlock.FovKick) == "number" then -zoomBlock.FovKick * RoomCamera.KickToVertical else 10,
				ZoomBoom = if zoomBlock ~= nil and type(zoomBlock.Boom) == "number" then zoomBlock.Boom else -6,
				Speed = speed,
				View = view,
				Fov = RoomCamera.matchFov(settingNumber("FieldOfView", 82)),
				ShakeScale = settingNumber("CameraShake", 1),
				Blockers = blockers,
				Frozen = arriving,
				Driven = if kit ~= nil then kit:GetDriven() else nil,
			})
			local camera = Workspace.CurrentCamera
			if camera ~= nil then
				camera.CameraType = Enum.CameraType.Scriptable
				camera.CFrame = pose
				camera.Focus = CFrame.new(currentBody:GetFeet() + Vector3.new(0, Body.Pivot, 0))
				if math.abs(camera.FieldOfView - fov) > 0.01 then
					camera.FieldOfView = fov
				end
			end
			-- first person (D27): the FPS template arms with the held gun
			local currentView = viewGun
			if currentView ~= nil then
				local current = held
				if view == "First" and current ~= nil and not arriving then
					currentView:Step(pose, dt, {
						WeaponId = current.ItemId,
						SkinId = current.SkinId,
						Velocity = currentBody:GetVelocity(),
						Zoomed = triggers.Zoom and currentBody:GetZoom() > 0.5,
						Fov = fov,
						ReloadLeft = if gun ~= nil and gun.Reloading then gun.ReloadLeft else nil,
					})
				else
					currentView:Hide()
				end
			end
			-- the aim: the crosshair's point in the hall or on a dummy
			local origin, direction = currentBody:GetAimRay()
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) one RaycastParams per hall (a new one every frame
			-- before), made again whenever the hall's model is not the one its filter holds
			local params = aimParams
			if params == nil or aimModel ~= built.Model then
				local made = RaycastParams.new()
				made.FilterType = Enum.RaycastFilterType.Include
				made.FilterDescendantsInstances = { built.Model }
				made.RespectCanCollide = true
				aimParams, aimModel = made, built.Model
				params = made
			end
			local reach = direction * Range.AimDistance
			-- start level with the player, so nothing between the camera and you blocks the aim (the match's GetAimRay)
			local skip = math.max(0, (currentBody:GetFeet() - origin):Dot(direction))
			local start = origin + direction * skip
			local hit = Workspace:Raycast(start, reach, params)
			local target = if hit ~= nil then hit.Position else start + reach
			if field ~= nil then
				local _, fraction = field:HitSegment(start, target, 0)
				if fraction ~= nil then
					target = start + (target - start) * fraction
				end
			end
			aimPoint = target
			character:SetAimTarget(target)
			character:SetHidden(view == "First" or (charger and currentBody:GetZoom() > 0.55))
			-- fire
			local down = (triggers.Fire or triggers.Api) and not arriving and not input:IsCursorFree()
			fire:SetTrigger(down)
			character:SetTrigger(down)
			for _, event in fire:Step(dt, target) do
				if event.Kind == "ReloadStart" then
					local current = fire:GetGun()
					character:Play("Reload", if current ~= nil then current.ReloadTime else nil)
				end
			end
			character:Step(dt)
			if field ~= nil then
				field:Step(dt)
			end
			if kit ~= nil then
				kit:Step(dt, t)
			end
			stepArrival(t, currentBody:GetFeet())
			-- an exit the lobby didn't act on (its handler closed something else first) re-arms after a second
			if exiting and (phase == "Open" or phase == "Opening") and t - exitAt > 1 then -- (audit #27: Opening too)
				exiting = false
			end
			-- the red pad behind the spawn
			if landed and not arriving and onExitPad(currentBody:GetFeet()) then
				self:Exit()
			end
			pollOwned(t)
			-- the HUD
			local currentHud = hud
			if currentHud ~= nil then
				local stickOrigin, stickOffset = input:GetStick()
				currentHud:Step(dt, {
					Meter = meter:Read(t),
					Charge = if gun ~= nil and gun.Charging then gun.Charge else nil,
					Charger = charger,
					Zoom = currentBody:GetZoom(),
					Scope = charger,
					Device = input:GetDevice(),
					CursorFree = input:IsCursorFree(),
					Stick = if stickOrigin ~= nil and stickOffset ~= nil then { Origin = stickOrigin, Offset = stickOffset } else nil,
				})
			end
			-- the mouse: locked to the centre while aiming (Alt frees it, touch never locks)
			local free = input:IsCursorFree() or input:GetDevice() == "Touch"
			local behavior = if free then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
			if UserInputService.MouseBehavior ~= behavior then
				UserInputService.MouseBehavior = behavior
			end
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) kept once found; the same call in the same pcall
			local inputController = keptLazy("InputController")
			if inputController ~= nil then
				pcall(hideCursorIcon, inputController, not free)
			end
		end
	end

	step = function(dt: number)
		local built = frames
		local currentBody = body
		if built == nil or currentBody == nil then
			return
		end
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) stepFrame, made once
		local ok, problem = pcall(stepFrame, dt, built, currentBody)
		if not ok then
			warn("[TestRange] step failed: " .. tostring(problem))
			-- (2026-11-12, audit client_ui_lobby#3) a frame that throws closes the range and gives the camera back (it
			-- warned every frame with the camera, the mouse lock and the input still taken)
			if phase == "Open" or phase == "Opening" then
				emergencyClose()
			end
		end
	end

	------------------------------------------------------------------------------------------------
	-- Open / Close
	------------------------------------------------------------------------------------------------

	local function finishClose()
		phase = "Closed"
		exiting = false
		local callbacks = closeCallbacks
		closeCallbacks = {}
		for _, args in callbacks do
			safe(args.OnClosed, "Close OnClosed")
		end
		changed()
	end

	local function closeCovered()
		teardown()
		for _, args in closeCallbacks do
			safe(args.OnCovered, "Close OnCovered")
		end
	end

	local function startClose()
		phase = "Closing"
		opened = false
		triggers.Fire, triggers.Zoom, triggers.Api = false, false, false
		if input ~= nil then
			input:Unbind()
		end
		local coveredDone = false
		local function covered()
			if coveredDone then
				return
			end
			coveredDone = true
			closeCovered()
		end
		if not wipe(tierInfo.Face, covered, finishClose) then
			covered()
			finishClose()
		end
	end

	emergencyClose = function()
		input:Unbind()
		teardown()
		phase = "Closed"
		opened = false
		exiting = false
		pendingClose = nil
		local callbacks = closeCallbacks
		closeCallbacks = {}
		for _, args in callbacks do
			safe(args.OnCovered, "Close OnCovered")
			safe(args.OnClosed, "Close OnClosed")
		end
		changed()
		safe(deps.OnExit, "OnExit")
	end

	function self.Open(_self: Session, args: OpenArgs): boolean
		if destroyed or phase ~= "Closed" or not Range.canOpen() then
			return false
		end
		local first = if type(args.Items) == "table" then args.Items[math.clamp(math.floor(args.Index or 1), 1, math.max(1, #args.Items))] else nil
		if first == nil or type(first.ItemId) ~= "string" then
			return false
		end
		openArgs = args
		item = { ItemId = first.ItemId, SkinId = first.SkinId or LoadoutRules.DefaultSkin }
		tier, tierInfo = Range.tierOf(first.ItemId)
		inkColor = args.InkColor or inkColor
		slots = Range.slots(first.ItemId, first.SkinId, args.Loadout)
		held = slots.Held
		hooks = args.TryOutHooks
		owned, price = readOwned()
		favoriteOn = false
		do
			local _, _, opened = readOwned()
			favoriteOn = opened ~= nil and opened.Favorite == true
		end
		favoriteHold = 0
		pollAt = 0
		if hooks ~= nil and type(hooks.Results) == "function" then
			local okSub, off = pcall(hooks.Results, function(okBuy: boolean, text: string?, itemId: string?)
				local current = item
				local currentHud = hud
				if okBuy or currentHud == nil or current == nil or (itemId ~= nil and itemId ~= current.ItemId) then
					return
				end
				currentHud:Deny(text or "Can't buy that right now")
			end)
			unsubscribe = if okSub and type(off) == "function" then off else nil
		end
		phase = "Opening"
		pendingClose = nil
		revealAt = nil
		landed = false
		exiting = false
		lastDirect = nil
		triggers.Fire, triggers.Zoom, triggers.Api = false, false, false
		counts.Shots, counts.Hits, counts.Splats = 0, 0, 0
		local coveredDone = false
		local function covered()
			if coveredDone then
				return
			end
			coveredDone = true
			-- (2026-11-12, audit client_ui_lobby#4) the wipe waited: build nothing for a session destroyed or closed
			-- meanwhile (the hall, render step, input, camera and mouse lock were made after a Destroy)
			if destroyed or phase ~= "Opening" then
				return
			end
			safe(args.OnCovered, "Open OnCovered")
			local okBuild, problem = pcall(build)
			if not okBuild or frames == nil then
				-- (audit client_ui_lobby#3) no hall: the camera, the mouse and the lobby view go back at once
				warn("[TestRange] building the range failed: " .. tostring(if okBuild then "no hall" else problem))
				emergencyClose()
				return
			end
			changed()
		end
		local function revealed()
			covered()
			if phase ~= "Opening" then
				return
			end
			local t = now()
			revealAt = t
			local currentBody = body
			if currentBody ~= nil then
				currentBody:Arrive(t + Range.LandAfter, t + Range.BlendAfter)
			end
			playCue("SuperJump")
			local currentHud = hud
			if currentHud ~= nil then
				currentHud:FadeIn(Range.HudAfter)
			end
			phase = "Open"
			opened = true
			safe(args.OnOpened, "Open OnOpened")
			local queued = pendingClose
			if queued ~= nil then
				pendingClose = nil
				self:Close(queued)
			end
		end
		if not wipe(tierInfo.Face, covered, revealed) then
			covered()
			revealed()
		else
			-- (2026-11-12, audit client_ui_lobby#27) a wipe that never reveals can't keep the player in "Opening" (Exit
			-- only queued a close there): after OpeningTimeout s the open finishes without it
			task.delay(Range.OpeningTimeout, function()
				if not destroyed and phase == "Opening" and openArgs == args then
					covered()
					revealed()
				end
			end)
		end
		return true
	end

	function self.Close(_self: Session, args: CloseArgs?)
		local request: CloseArgs = args or {}
		if phase == "Closed" then
			safe(request.OnCovered, "Close OnCovered")
			safe(request.OnClosed, "Close OnClosed")
			return
		end
		if phase == "Closing" then
			table.insert(closeCallbacks, request)
			return
		end
		if phase == "Opening" then
			-- (2026-11-12, audit client_ui_lobby#27) every caller is answered (a second Close used to replace the first);
			-- the open finishes first, then the close plays
			table.insert(closeCallbacks, request)
			pendingClose = pendingClose or {}
			return
		end
		table.insert(closeCallbacks, request)
		startClose()
	end

	function self.IsOpen(_self: Session): boolean
		return phase == "Open" or phase == "Opening"
	end

	function self.GetPhase(_self: Session): Phase
		return phase
	end

	function self.SetFiring(_self: Session, on: boolean)
		triggers.Api = on == true
	end

	function self.Celebrate(_self: Session)
		-- once per purchase: the range sees the profile change and so does the hidden PREVIEW HUD (its Celebrate hook)
		local t = now()
		if t - celebratedAt < 1 then
			return
		end
		celebratedAt = t
		local currentHud = hud
		if currentHud ~= nil then
			currentHud:Celebrate(tierInfo.Face)
		end
		if frames ~= nil then
			character:Play("Inspect")
		end
	end

	function self.Describe(_self: Session): { [string]: any }
		local currentItem = item
		local reading = meter:Read(now())
		local dummies = {}
		if field ~= nil then
			for _, dummy in field:List() do
				table.insert(dummies, { Id = dummy.Id, Hp = dummy.Hp, Alive = dummy.Alive, Distance = dummy.Distance, Total = dummy.Total })
			end
		end
		local currentBody = body
		local bodyState = if currentBody ~= nil then currentBody:Describe() else nil
		local currentHud = hud
		return {
			Open = phase == "Open" or phase == "Opening",
			Phase = phase,
			ItemId = if currentItem ~= nil then currentItem.ItemId else nil,
			SkinId = if currentItem ~= nil then currentItem.SkinId else nil,
			Kind = if currentItem == nil then nil
				elseif (SpecialConfig.Specials :: any)[currentItem.ItemId] ~= nil then "Special"
				elseif (SubWeaponConfig.Subs :: any)[currentItem.ItemId] ~= nil then "Utility"
				else "Gun",
			Slot = if currentItem ~= nil then Range.slotOf(currentItem.ItemId) else nil,
			Tier = tier,
			Color = tierInfo.Face:ToHex(),
			Owned = owned,
			Price = price,
			Status = Hud.statusText(owned),
			View = view,
			Zoomed = currentBody ~= nil and currentBody:GetZoom() > 0.5,
			Scope = currentBody ~= nil and heldDef() ~= nil and heldDef().Archetype == "Charger" and currentBody:GetZoom() > 0.5,
			Feet = if currentBody ~= nil then currentBody:GetFeet() else nil,
			Held = if held ~= nil then (held :: Item).ItemId else nil,
			Slots = {
				Primary = if slots.Primary ~= nil then (slots.Primary :: Item).ItemId else nil,
				Secondary = if slots.Secondary ~= nil then (slots.Secondary :: Item).ItemId else nil,
				Utility = if slots.Utility ~= nil then (slots.Utility :: Item).ItemId else nil,
				Special = if slots.Special ~= nil then (slots.Special :: Item).ItemId else nil,
			},
			Dummies = dummies,
			Meter = { Dps = reading.Dps, Total = reading.Total, Heads = reading.Heads },
			Fire = fire:GetStats(),
			Kit = if kit ~= nil then kit:Describe() else nil,
			Hud = if currentHud ~= nil then currentHud:Inspect() else { Shown = false },
			Arrival = { Revealed = revealAt ~= nil, Landed = landed, Arriving = currentBody ~= nil and currentBody:IsArriving(now()) },
			Body = bodyState,
			Ink = if frames ~= nil then scene:InkCount() else 0,
			Counts = table.clone(counts),
			Network = counts.Network, -- always 0: the range calls no remote
			StepBound = stepBound,
			CameraTaken = cameraTaken,
			Lit = scene:IsLit(),
			InputBound = input ~= nil and input:IsBound(),
		}
	end

	-- (specs) one frame of the range, as the render step runs it (it writes Workspace.CurrentCamera: restore it after)
	;(self :: any)._step = function(dt: number)
		step(dt)
	end

	function self.Destroy(_self: Session)
		if destroyed then
			return
		end
		if phase ~= "Closed" or frames ~= nil or cameraTaken then
			teardown()
		end
		phase = "Closed"
		destroyed = true
		fire:Destroy()
	end

	return self
end

return table.freeze(Range)

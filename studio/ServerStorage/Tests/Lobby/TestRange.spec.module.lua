--!strict
-- Lobby/TestRange (FinalWeapons build, wf-specs, 2026-11-04; reference/final_weapons/build/specs/CHANGES.md): the Test
-- Range TEST opens (PLAN §5f, R1-R11, D17-D23, D27; wf-range's API reference/final_weapons/build/range/API.md):
-- LobbyController.Showroom.Range and its children. The switch (Showroom attribute TryOutScene: "Range" by default, "Room"
-- = today's grey try-out room; a bundle always opens the room), the dummies (12 / 25 / 50 + one strafing at 35, 200 HP,
-- the match's hit zones: head x1.75, limbs x0.8, splat at 0, the 2 s running total, T resets), the DPS meter (R9), a
-- range session through a real Showroom with its scenes, input, settings and sounds stubbed and Shared.Networking.Net
-- replaced by a counter (nothing goes into the Workspace or the Lighting; open and close run in the same frame): the item
-- in hand, its tier colour (D18), TRY BEFORE YOU BUY / YOURS, one-press BUY through the lobby's hook (R11), every key
-- pressed with no remote fired, EXIT asks the owner and the close hands back. Statically: no remote / Net anywhere under
-- Showroom.Range, the TestRange model, the Range frame inside GunPreviewScreen (no 26th screen, D20). Edit mode; skipped
-- until wf-range's modules exist.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local Room = Lobby.Showroom
local Config = ReplicatedStorage.Shared.Config

-- the face colours of PLAN §5e (the chip and the wipe, D18)
local FACE: { [string]: string } = { Common = "E9E9E9", Uncommon = "01F511", Rare = "0192F5", Epic = "BC01F5", Legendary = "F58F01" }

local function rangeScript(): ModuleScript?
	local r = Room:FindFirstChild("Range")
	return if r ~= nil and r:IsA("ModuleScript") then r else nil
end

local function child(name: string): ModuleScript?
	local r = rangeScript()
	local c = if r ~= nil then r:FindFirstChild(name) else nil
	return if c ~= nil and c:IsA("ModuleScript") then c else nil
end

local function hexOf(value: any): string
	if typeof(value) == "Color3" then
		return string.upper((value :: Color3):ToHex())
	end
	return string.upper((string.gsub(tostring(value), "#", "")))
end

------------------------------------------------------------------------------------------------------------------------
-- A real Showroom from a fresh loader with stubs: settings, sounds, both scenes, both inputs, the network
------------------------------------------------------------------------------------------------------------------------

type Probe = {
	Showroom: any,
	Room: any,
	Puppets: { string },
	RoomHandlers: any?,
	RangeHandlers: any?,
	RoomScenes: number,
	RangeOpened: number,
	RangeClosed: number,
	Suspended: number,
	Resumed: number,
	Net: { string },
	Notices: { string }, -- (2026-11-13, audit client_ui_lobby#39) the range HUD's Notice / Deny lines
	Model: Model,
	World: { [Instance]: boolean }, -- the Workspace's children before (what the probe adds gets swept, see finish)
}

local function freshLoader(): any?
	local load = (loadstring :: any)
	local devTools = ServerStorage:FindFirstChild("DevTools")
	local fresh = if devTools ~= nil then devTools:FindFirstChild("FreshRequire") else nil
	if type(load) ~= "function" or fresh == nil then
		return nil
	end
	local ok, module = pcall(function(): any
		return load((fresh :: ModuleScript).Source)()
	end)
	return if ok then module.new() else nil
end

-- every call through this table is logged (Fire / Invoke / anything): the range must make none
local function netStub(log: { string }): any
	local function side(name: string): any
		return setmetatable({}, {
			__index = function(_, key: string)
				return function(...)
					table.insert(log, name .. "." .. tostring(key))
					return nil
				end
			end,
		})
	end
	local client, server = side("Client"), side("Server")
	return setmetatable({ Client = client, Server = server }, {
		__index = function(_, key: string)
			return function(...)
				table.insert(log, tostring(key))
				return nil
			end
		end,
	})
end

local function permissive(): any
	return setmetatable({}, {
		__index = function()
			return function()
				return nil
			end
		end,
	})
end

local function rangeWith(): Probe?
	local loader = freshLoader()
	if loader == nil then
		return nil
	end
	local model = Instance.new("Model") -- never parented: the range's dummies and marks go in here
	model.Name = "TestRangeSpecModel"
	model.Archivable = false
	local probe: Probe = {
		Showroom = nil,
		Room = nil,
		Puppets = {},
		RoomHandlers = nil,
		RangeHandlers = nil,
		RoomScenes = 0,
		RangeOpened = 0,
		RangeClosed = 0,
		Suspended = 0,
		Resumed = 0,
		Net = {},
		Notices = {},
		Model = model,
		World = {},
	}
	for _, c in workspace:GetChildren() do
		probe.World[c] = true
	end
	loader._cache[Controllers.SettingsController] = { value = { GetValue = function(): any
		return nil
	end } }
	loader._cache[Controllers.AudioController] = { value = {
		Play = function() end,
		StartLoop = function(): any
			return nil
		end,
	} }
	loader._cache[ReplicatedStorage.Shared.Networking.Net] = { value = netStub(probe.Net) }
	-- the grey room's scene + input (counted: a try-out on "Range" must not open the room)
	local realScene = loader:Require(Room.Scene)
	local realInput = loader:Require(Room.Input)
	local roomModel = Instance.new("Model")
	roomModel.Archivable = false
	local origin = CFrame.new(0, 3000, 0)
	local roomFrames = {
		Room = roomModel, Origin = origin, Character = origin,
		Shoulder = origin * CFrame.new(1.6, 9.8, 9.9), ShoulderLook = Vector3.new(0, 3004, -8), AimLook = Vector3.new(0, 3004, -20),
		Front = origin * CFrame.new(0, 5, -10), FrontLook = Vector3.new(0, 3004, 0), Item = origin * CFrame.new(0, 4, -6), BackWall = nil,
	}
	local roomLit = false
	loader._cache[Room.Scene] = { value = setmetatable({
		new = function(): any
			return {
				Open = function(): any
					probe.RoomScenes += 1
					roomLit = true
					return roomFrames
				end,
				Close = function()
					roomLit = false
				end,
				GetRoom = function(): any
					return if roomLit then roomModel else nil
				end,
				GetFrames = function(): any
					return if roomLit then roomFrames else nil
				end,
				IsLit = function(): boolean
					return roomLit
				end,
			}
		end,
	}, { __index = realScene }) }
	loader._cache[Room.Input] = { value = setmetatable({
		new = function(handlers: any): any
			probe.RoomHandlers = handlers
			return { Bind = function() end, Unbind = function() end, IsBound = function(): boolean
				return false
			end }
		end,
	}, { __index = realInput }) }
	-- the range's scene + input (API.md "Stubbing for specs")
	local rangeOrigin = CFrame.new(0, 3000, 600)
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Size = Vector3.new(64, 1, 170)
	floor.CFrame = rangeOrigin * CFrame.new(0, -0.5, -75)
	floor.Parent = model
	local rangeFrames = {
		Model = model, Origin = rangeOrigin, Spawn = rangeOrigin, ExitPad = nil,
		Wide = rangeOrigin * CFrame.new(0, 24, 36), WideLook = rangeOrigin.Position + Vector3.new(0, 2, -40),
		Bounds = { Min = rangeOrigin.Position + Vector3.new(-32, 0, -160), Max = rangeOrigin.Position + Vector3.new(32, 30, 10) },
		Solids = { floor }, Floor = rangeOrigin.Position.Y,
	}
	local rangeLit = false
	local inkCount = 0
	local realRangeScene = loader:Require(child("Scene") :: ModuleScript)
	loader._cache[child("Scene") :: ModuleScript] = { value = setmetatable({
		new = function(): any
			-- the API's scene (Open / Close / GetModel / GetFrames / IsLit / Splat / ClearInk / InkCount); a method added
			-- later answers nil, so a new call doesn't break the spec
			return setmetatable({
				Open = function(): any
					probe.RangeOpened += 1
					rangeLit = true
					return rangeFrames
				end,
				Close = function()
					probe.RangeClosed += 1
					rangeLit = false
				end,
				GetModel = function(): any
					return if rangeLit then model else nil
				end,
				GetFrames = function(): any
					return if rangeLit then rangeFrames else nil
				end,
				IsLit = function(): boolean
					return rangeLit
				end,
				Splat = function()
					inkCount += 1
				end,
				ClearInk = function()
					inkCount = 0
				end,
				InkCount = function(): number
					return inkCount
				end,
			}, { __index = function()
				return function()
					return nil
				end
			end })
		end,
		Origin = rangeOrigin,
	}, { __index = realRangeScene }) }
	local realRangeInput = loader:Require(child("Input") :: ModuleScript)
	loader._cache[child("Input") :: ModuleScript] = { value = setmetatable({
		new = function(handlers: any): any
			probe.RangeHandlers = handlers
			return { Bind = function() end, Unbind = function() end, IsBound = function(): boolean
				return false
			end }
		end,
	}, { __index = realRangeInput }) }
	-- (2026-11-13, audit client_ui_lobby#39) the range HUD, recorded: its Notice / Deny lines go into probe.Notices and
	-- on to the real HUD (a no-op without a GunPreviewScreen)
	local realRangeHud = loader:Require(child("Hud") :: ModuleScript)
	loader._cache[child("Hud") :: ModuleScript] = { value = setmetatable({
		new = function(gui: any): any
			local inner = realRangeHud.new(gui)
			return setmetatable({
				Notice = function(_self: any, text: string?)
					table.insert(probe.Notices, text or "")
					inner:Notice(text)
				end,
				Deny = function(_self: any, text: string)
					table.insert(probe.Notices, "Deny " .. text)
					inner:Deny(text)
				end,
			}, { __index = inner })
		end,
	}, { __index = realRangeHud }) }
	local Showroom = loader:Require(Room)
	probe.Showroom = Showroom
	probe.Room = Showroom.new({
		View = {
			IsActive = function(): boolean
				return true
			end,
			Suspend = function()
				probe.Suspended += 1
			end,
			Resume = function()
				probe.Resumed += 1
			end,
		},
		CharacterVisualController = { CreateDisplayPuppet = function(_self: any, options: any): any
			table.insert(probe.Puppets, tostring(options.WeaponId))
			return permissive()
		end },
		CameraController = {
			GetMode = function(): string
				return "Scripted"
			end,
			SetMode = function() end,
		},
	})
	return probe
end

-- the lobby's side of BUY (LobbyController's buy(entry) as ShopModel presses it: Idle -> Confirm -> Pending)
local function fakeShop(price: number, coins: number, owned: boolean): any
	local shop: any = { Log = {}, State = { Ready = true, Owned = owned, SkinOwned = owned, Price = price, Coins = coins, Phase = "Idle" } }
	shop.Hooks = {
		State = function(): any
			return table.clone(shop.State)
		end,
		Buy = function()
			table.insert(shop.Log, "Buy")
			shop.State.Phase = if shop.State.Phase == "Confirm" then "Pending" else "Confirm"
		end,
		Celebrate = function()
			table.insert(shop.Log, "Celebrate")
		end,
		Results = function(_handler: any): () -> ()
			return function() end
		end,
	}
	return shop
end

local function snapshotLighting(): { any }
	return { #Lighting:GetChildren(), Lighting.ClockTime, Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient }
end

-- ends a probe: the room and the detached model go, and what it added to the Workspace is checked. In Edit mode the
-- match's ProjectileRenderer makes its "InkwaveProjectiles" folder (one ShotVfxAnchor) once per fresh loader: expected,
-- removed. Anything else the session left in the Workspace is returned as a leak (and left there to look at).
local function finish(probe: Probe): { string }
	pcall(function()
		probe.Room:Destroy()
	end)
	probe.Model:Destroy()
	local leaks = {}
	for _, c in workspace:GetChildren() do
		if not probe.World[c] then
			if c.Name == "InkwaveProjectiles" and #c:GetChildren() <= 1 then
				c:Destroy()
			else
				table.insert(leaks, c:GetFullName())
			end
		end
	end
	return leaks
end

return function(t: TestKit.Context)
	local rs = rangeScript()
	if rs == nil then
		t.skip("LobbyController.Showroom.Range is not built yet (wf-range)", function() end)
		return
	end

	local attributeBefore = Room:GetAttribute("TryOutScene")
	t.afterEach(function()
		Room:SetAttribute("TryOutScene", attributeBefore)
	end)

	t.describe("no remote anywhere in the range (D19, D22: nothing reaches the server)", function()
		t.it("no module under Showroom.Range fires, invokes or requires the network", function()
			local found = {}
			local modules: { Instance } = { rs }
			for _, d in rs:GetDescendants() do
				table.insert(modules, d)
			end
			for _, m in modules do
				if m:IsA("LuaSourceContainer") then
					-- the code only: comments may say "no FireServer"
					local source = (m :: any).Source :: string
					source = string.gsub(source, "%-%-%[(=*)%[.-%]%1%]", "")
					source = string.gsub(source, "%-%-[^\n]*", "")
					for _, word in { "FireServer", "InvokeServer", "Net.Client", "Networking.Net", "RemoteEvent", "RemoteFunction" } do
						if string.find(source, word, 1, true) ~= nil then
							table.insert(found, m.Name .. ": " .. word)
						end
					end
				end
			end
			t.expect(found).toEqual({})
		end)
		t.it("every part of the range the API lists is there", function()
			for _, name in { "Scene", "Dummies", "Meter", "Body", "Kit", "Hud", "Input" } do
				t.expect(child(name)).never.toBeNil()
			end
		end)
	end)

	t.describe("the switch: Showroom TryOutScene", function()
		t.it("Range by default; 'Room' rolls back to today's grey room; anything else is Range", function()
			local probe = rangeWith() :: Probe
			local Showroom = probe.Showroom
			t.expect(Showroom.TryOutScene).toBe("Range")
			Room:SetAttribute("TryOutScene", nil)
			t.expect(Showroom.tryOutScene()).toBe("Range")
			Room:SetAttribute("TryOutScene", "Room")
			t.expect(Showroom.tryOutScene()).toBe("Room")
			Room:SetAttribute("TryOutScene", "Banana")
			t.expect(Showroom.tryOutScene()).toBe("Range")
			t.expect(finish(probe)).toEqual({})
		end)
	end)

	t.describe("the dummies (R4, R5, R8, D23)", function()
		local Dummies = require(child("Dummies") :: ModuleScript) :: any
		local PlayerConfig = require(Config.PlayerConfig) :: any
		local WeaponConfig = require(Config.WeaponConfig) :: any

		t.it("four dummies: 12, 25 and 50 studs out, one strafing at 35 (±5 studs, 1.3 rad/s), 200 HP like a player", function()
			t.expect(Dummies.MaxHp).toBe(200)
			t.expect(Dummies.MaxHp).toBe(PlayerConfig.Health.Max)
			t.expect(Dummies.Height).toBe(PlayerConfig.Hurtbox.KidHeight)
			local distances = {}
			local movers = 0
			for _, spot in Dummies.Spots do
				table.insert(distances, spot.Distance)
				if spot.Strafe ~= nil then
					movers += 1
					t.expect(spot.Distance).toBe(35)
					t.expect(spot.Strafe).toBe(5)
				end
			end
			table.sort(distances)
			t.expect(distances).toEqual({ 12, 25, 35, 50 })
			t.expect(movers).toBe(1)
			t.expect(Dummies.StrafeSpeed).toBeCloseTo(1.3, 1e-6)
			local field = Dummies.new({})
			local list = field:List()
			t.expect(#list).toBe(4)
			for _, d in list do
				t.expect(d.Hp).toBe(200)
				t.expect(d.Alive).toBe(true)
			end
			field:Destroy()
		end)
		t.it("the strafe: x = lane + 5 sin(1.3 t)", function()
			t.expect(Dummies.strafeX(0, 13, 5, 1.3)).toBeCloseTo(13, 1e-6)
			t.expect(Dummies.strafeX(math.pi / 2 / 1.3, 13, 5, 1.3)).toBeCloseTo(18, 1e-4)
			t.expect(Dummies.strafeX(3 * math.pi / 2 / 1.3, 13, 5, 1.3)).toBeCloseTo(8, 1e-4)
		end)
		t.it("the match's hit zones: the Ink AK body 34 / head 60 / limb 27, the Ink Sniper 120 / 210", function()
			local ak = WeaponConfig.Weapons.InkAK
			local sniper = WeaponConfig.Weapons.InkSniper
			t.expect(Dummies.damageFor(ak, "Body", 34)).toBe(34)
			t.expect(Dummies.damageFor(ak, "Head", 34)).toBe(60)
			t.expect(Dummies.damageFor(ak, "Limb", 34)).toBe(27)
			t.expect(Dummies.damageFor(sniper, "Body", 120)).toBe(120)
			t.expect(Dummies.damageFor(sniper, "Head", 120)).toBe(210)
		end)
		t.it("a hit takes HP; 0 HP splats; a splatted dummy takes no more hits", function()
			local field = Dummies.new({})
			local first = field:Hit("Near", 60, "Head")
			t.expect(first).never.toBeNil()
			t.expect(first.Hp).toBe(140)
			t.expect(first.Head).toBe(true)
			t.expect(first.Splatted).toBe(false)
			local last = field:Hit("Near", 150, "Body")
			t.expect(last.Hp).toBe(0)
			t.expect(last.Splatted).toBe(true)
			t.expect(field:Get("Near").Alive).toBe(false)
			t.expect(field:Hit("Near", 10, "Body")).toBeNil()
			t.expect(field:Hit("Nobody", 10, "Body")).toBeNil()
			field:Destroy()
		end)
		t.it("the hit number's running total adds up hits within 2 s (the 10-28 rule)", function()
			local field = Dummies.new({})
			t.expect(Dummies.HoldTotal).toBe(2)
			t.expect(field:Hit("Mid", 34, "Body").Total).toBe(34)
			field:Step(0.5)
			t.expect(field:Hit("Mid", 34, "Body").Total).toBe(68)
			field:Destroy()
		end)
		t.it("blasts: full damage inside `full`, down to the minimum at the radius, none beyond", function()
			t.expect(Dummies.blastDamage(0, 10, 140, 40, 2)).toBe(140)
			t.expect(Dummies.blastDamage(2, 10, 140, 40, 2)).toBe(140)
			t.expect(Dummies.blastDamage(10, 10, 140, 40, 2)).toBeCloseTo(40, 0.51)
			t.expect(Dummies.blastDamage(10.5, 10, 140, 40, 2)).toBe(0)
			local mid = Dummies.blastDamage(6, 10, 140, 40, 2)
			t.expect(mid < 140 and mid > 40).toBe(true)
		end)
		t.it("T resets: every dummy back to 200, splatted ones rise", function()
			local field = Dummies.new({})
			field:Hit("Near", 200, "Body")
			field:Hit("Mid", 100, "Body")
			field:Reset()
			field:Step(1)
			for _, d in field:List() do
				t.expect(d.Hp).toBe(200)
				t.expect(d.Alive).toBe(true)
			end
			field:Destroy()
		end)
	end)

	t.describe("the DPS meter (R9)", function()
		local Meter = require(child("Meter") :: ModuleScript) :: any
		t.it("damage since your first hit ÷ the time (at least 1 s); total and headshots count; T zeroes it", function()
			local meter = Meter.new()
			t.expect(meter:Read(0)).toEqual({ Dps = 0, Total = 0, Heads = 0 })
			meter:Add(60, true, 10)
			meter:Add(34, false, 10.5)
			local r = meter:Read(11)
			t.expect(r.Total).toBe(94)
			t.expect(r.Heads).toBe(1)
			t.expect(r.Dps).toBeCloseTo(94, 1e-6)
			t.expect(meter:Read(12).Dps).toBeCloseTo(47, 1e-6)
			t.expect(meter:Read(10.6).Dps).toBeCloseTo(94, 1e-6) -- under a second: divided by 1
			meter:Reset()
			t.expect(meter:Read(20)).toEqual({ Dps = 0, Total = 0, Heads = 0 })
			t.expect(Meter.dps(100, nil, 5)).toBe(0)
			t.expect(Meter.dps(100, 4.5, 5)).toBeCloseTo(100, 1e-6)
		end)
	end)

	t.describe("the pieces in the place", function()
		t.it("ReplicatedStorage.TestRange: a script-free model long enough for the sniper (>= 140 studs)", function()
			local model = ReplicatedStorage:FindFirstChild("TestRange")
			t.expect(model).never.toBeNil()
			t.expect((model :: Instance):IsA("Model")).toBe(true)
			for _, d in (model :: Instance):GetDescendants() do
				t.expect(d:IsA("BaseScript")).toBe(false)
			end
			local size = (model :: Model):GetExtentsSize()
			t.expect(math.max(size.X, size.Z) >= 140).toBe(true)
		end)
		t.it("the Range HUD is a frame inside GunPreviewScreen (hidden at rest), not a 26th screen (D20)", function()
			local ui = StarterGui:FindFirstChild("UI")
			local gps = ui and ui:FindFirstChild("GunPreviewScreen")
			t.expect(gps).never.toBeNil()
			local frame = (gps :: Instance):FindFirstChild("Range")
			t.expect(frame).never.toBeNil()
			t.expect((frame :: GuiObject).Visible).toBe(false)
			t.expect((gps :: Instance):FindFirstChild("Screen")).never.toBeNil()
			local Keys = require(ReplicatedStorage.Shared.Types.Keys) :: any
			for name in Keys.UiScreens do
				t.expect(string.find(string.lower(tostring(name)), "range", 1, true)).toBeNil()
			end
		end)
	end)

	t.describe("a range session (real Showroom, stubbed scenes / input / network, nothing in the Workspace)", function()
		if ReplicatedStorage:FindFirstChild("TestRange") == nil then
			t.skip("ReplicatedStorage.TestRange is not built yet (build/range/range_build.lua)", function() end)
			return
		end

		-- opens a try-out of `itemId`, runs `body`, closes in the same frame (no PlayerGui in Edit: no wipe)
		local function inRange(itemId: string, shop: any?, body: (probe: Probe, room: any, closed: { string }) -> ())
			local probe = rangeWith() :: Probe
			local room = probe.Room
			local closed: { string } = {}
			local bundle = probe.Showroom.tryOutBundle(itemId, nil, itemId)
			local ok, problem = pcall(function()
				room:Open({
					TryOut = true,
					Items = bundle.Items,
					Index = 1,
					TryOutHooks = if shop ~= nil then shop.Hooks else nil,
					Loadout = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
				})
				body(probe, room, closed)
			end)
			pcall(function()
				room:Close({
					OnCovered = function()
						table.insert(closed, "Covered")
					end,
					OnClosed = function()
						table.insert(closed, "Closed")
					end,
				})
			end)
			local leaks = finish(probe)
			if not ok then
				t.fail(tostring(problem))
			end
			t.expect(leaks).toEqual({}) -- nothing of the session stays in the Workspace
		end

		t.it("TEST on a locked gun opens the range (not the room) with it in hand: its tier colour, TRY BEFORE YOU BUY", function()
			inRange("InkSniper", fakeShop(3000, 2600, false), function(probe, room)
				t.expect(probe.RangeOpened).toBe(1)
				t.expect(probe.RoomScenes).toBe(0)
				local d = probe.Showroom.describe(room).Range
				t.expect(d).never.toBeNil()
				t.expect(d.Open).toBe(true)
				t.expect(d.ItemId).toBe("InkSniper")
				t.expect(d.Kind).toBe("Gun")
				t.expect(d.Tier).toBe("Epic")
				t.expect(hexOf(d.Color)).toBe(FACE.Epic)
				t.expect(d.Status).toBe("TRY BEFORE YOU BUY")
				t.expect(#d.Dummies).toBe(4)
				for _, dummy in d.Dummies do
					t.expect(dummy.Hp).toBe(200)
				end
				t.expect(d.Meter.Total).toBe(0)
				t.expect(d.Network).toBe(0)
			end)
		end)
		t.it("an owned gun: YOURS · range kills don't count; the camera follows CAMERA VIEW (third person by default)", function()
			inRange("InkAK", fakeShop(0, 2600, true), function(probe, room)
				local d = probe.Showroom.describe(room).Range
				t.expect(d.Status).toBe("YOURS · range kills don't count")
				t.expect(d.Tier).toBe("Common")
				t.expect(hexOf(d.Color)).toBe(FACE.Common)
				t.expect(d.View).toBe("Third")
			end)
		end)
		t.it("the grenade and an ability can be tried too (D17)", function()
			for _, case in { { "InkGrenade", "Utility" }, { "TidalSlam", "Special" }, { "InkRPG", "Gun" } } do
				inRange(case[1], nil, function(probe, room)
					local d = probe.Showroom.describe(room).Range
					t.expect(d).never.toBeNil()
					t.expect(d.ItemId).toBe(case[1])
					t.expect(d.Kind).toBe(case[2])
				end)
			end
		end)
		t.it("every key, fire to reset, reaches no remote; T leaves 200 HP and an empty meter", function()
			local before = snapshotLighting()
			inRange("InkAK", fakeShop(0, 2600, true), function(probe, room)
				local h = probe.RangeHandlers
				t.expect(h).never.toBeNil()
				for _, name in { "Fire", "Zoom", "Reload", "Slot2", "Slot1", "Grenade", "Ability", "Jump" } do
					h.Action(name, true)
					h.Action(name, false)
				end
				h.Action("Reset", true)
				h.Action("Reset", false)
				local d = probe.Showroom.describe(room).Range
				for _, dummy in d.Dummies do
					t.expect(dummy.Hp).toBe(200)
				end
				t.expect(d.Meter.Total).toBe(0)
				t.expect(d.Network).toBe(0)
				t.expect(probe.Net).toEqual({})
			end)
			t.expect(snapshotLighting()).toEqual(before)
		end)
		t.it("BUY in the range is one press through the lobby's buy (R11); an owned item has no BUY", function()
			local shop = fakeShop(3000, 9000, false)
			inRange("InkSniper", shop, function(probe)
				probe.RangeHandlers.Action("Buy", true)
				probe.RangeHandlers.Action("Buy", false)
				t.expect(shop.State.Phase).toBe("Pending")
				t.expect(probe.Net).toEqual({})
			end)
			local owned = fakeShop(0, 9000, true)
			inRange("InkAK", owned, function(probe)
				probe.RangeHandlers.Action("Buy", true)
				probe.RangeHandlers.Action("Buy", false)
				t.expect(owned.Log).toEqual({})
			end)
		end)
		t.it("a BUY the lobby drops for its purchase spacing says so, not BUYING... (audit client_ui_lobby#39)", function()
			local dropped = fakeShop(3000, 9000, false)
			dropped.Hooks.Buy = function()
				-- LobbyController's buy(entry) inside PURCHASE_SPACING: the sending press goes back to Idle, nothing is sent
				table.insert(dropped.Log, "Buy")
				dropped.State.Phase = if dropped.State.Phase == "Confirm" then "Idle" else "Confirm"
			end
			inRange("InkSniper", dropped, function(probe)
				probe.RangeHandlers.Action("Buy", true)
				probe.RangeHandlers.Action("Buy", false)
				t.expect(dropped.Log).toEqual({ "Buy", "Buy" })
				t.expect(table.find(probe.Notices, "BUYING...")).toBeNil()
				t.expect(table.find(probe.Notices, "Deny Please wait a moment")).never.toBeNil()
			end)
			local sent = fakeShop(3000, 9000, false)
			inRange("InkSniper", sent, function(probe)
				probe.RangeHandlers.Action("Buy", true)
				probe.RangeHandlers.Action("Buy", false)
				t.expect(sent.State.Phase).toBe("Pending")
				t.expect(table.find(probe.Notices, "BUYING...")).never.toBeNil()
				t.expect(table.find(probe.Notices, "Deny Please wait a moment")).toBeNil()
			end)
		end)
		t.it("EXIT asks the owner to close; the close hands back: covered, closed, the lobby view resumes, no range left", function()
			local probe = rangeWith() :: Probe
			local room = probe.Room
			local exits = 0
			room.ExitRequested:Connect(function()
				exits += 1
			end)
			local bundle = probe.Showroom.tryOutBundle("InkAK", nil, "Ink AK")
			room:Open({ TryOut = true, Items = bundle.Items, Index = 1 })
			probe.RangeHandlers.Action("Exit", true)
			probe.RangeHandlers.Action("Exit", false)
			t.expect(exits).toBe(1)
			local closed: { string } = {}
			room:Close({
				OnCovered = function()
					table.insert(closed, "Covered")
				end,
				OnClosed = function()
					table.insert(closed, "Closed")
				end,
			})
			t.expect(closed).toEqual({ "Covered", "Closed" })
			t.expect(probe.RangeClosed).toBe(1)
			t.expect(probe.Resumed >= 1).toBe(true)
			t.expect(room:GetState().Open).toBe(false)
			t.expect(room:GetState().TryOut).toBe(true) -- LobbyController's closeRoom reads it: back to Weapons, no bundle card
			t.expect(probe.Showroom.describe(room).Range).toBeNil()
			t.expect(probe.Net).toEqual({})
			t.expect(finish(probe)).toEqual({})
		end)
		t.it("with TryOutScene = 'Room' the same try-out opens today's grey room", function()
			Room:SetAttribute("TryOutScene", "Room")
			inRange("InkAK", nil, function(probe, room)
				t.expect(probe.RoomScenes).toBe(1)
				t.expect(probe.RangeOpened).toBe(0)
				t.expect(probe.Showroom.describe(room).Range).toBeNil()
			end)
		end)
		t.it("a bundle always opens the room", function()
			local probe = rangeWith() :: Probe
			local room = probe.Room
			local Bundles = (require(Config.BundleCatalog) :: any).Bundles
			local id, b = next(Bundles)
			local bundleId = if type(b) == "table" and b.Id ~= nil then b.Id else id
			local items = if type(b) == "table" and type(b.Items) == "table" then b.Items else { { ItemId = "InkAK", SkinId = "Default" } }
			local ok, problem = pcall(function()
				room:Open({ BundleId = bundleId, Items = items, Index = 1 })
				t.expect(probe.RoomScenes).toBe(1)
				t.expect(probe.RangeOpened).toBe(0)
			end)
			pcall(function()
				room:Close({})
			end)
			local leaks = finish(probe)
			if not ok then
				t.fail(tostring(problem))
			end
			t.expect(leaks).toEqual({})
		end)
	end)

	t.describe("LobbyController's side", function()
		t.it("EXIT goes through the room's ExitRequested into closeRoom (back to Weapons as it was, no open wipe)", function()
			local source = Lobby.Source
			t.expect(string.find(source, "ExitRequested:Connect", 1, true)).never.toBeNil()
			t.expect(string.find(source, "closeRoom(true)", 1, true)).never.toBeNil()
		end)
	end)
end

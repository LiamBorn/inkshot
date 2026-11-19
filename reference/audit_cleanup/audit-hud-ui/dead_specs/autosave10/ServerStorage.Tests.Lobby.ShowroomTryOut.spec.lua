--!strict
-- Lobby/ShowroomTryOut (InkShot Loadout D13, 2026-10-15; reference/loadout_inkshot/build/tryout/CHANGES.md): the Weapons
-- screen's PREVIEW. The room's try-out request (Showroom.tryOutBundle / tryOutInfo / viewsFor), a real Showroom opened
-- without a BundleId (its scene, input, sounds and settings stubbed: nothing goes into the Workspace or the Lighting,
-- and every opening closes again in the same frame, before a render step could run), the HUD's try-out mode on a
-- detached clone of GunPreviewScreen (banner, note, key bar, the gold price button's two presses, OWNED after the
-- profile has the gun, refusals, back to bundle mode), and LobbyController's wiring (the Preview action, openRoom
-- without a bundle, the return path: Transition None = no open wipe, never back to a bundle card). Edit mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local Room = Lobby.Showroom
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local ScreenPolicy = require(Controllers.UiScreens.ScreenPolicy)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local Common = require(Lobby.Common)
local WeaponStats = require(Lobby.WeaponStats)
local GunPreviewScreen = require(Lobby.Screens.GunPreviewScreen)

local STATS: WeaponStats.Configs = { Weapons = WeaponConfig.Weapons :: any, Subs = SubWeaponConfig.Subs :: any, HeadMultiplier = nil, MaxInk = 100 }

------------------------------------------------------------------------------------------------------------------------
-- The room, loaded fresh with stubs (FreshRequire's cache): no settings, no sounds, no scene, no key binds
------------------------------------------------------------------------------------------------------------------------

type Probe = {
	Showroom: any, -- the module
	Room: any?, -- an instance (roomWith)
	Puppets: { string }, -- WeaponId of every display puppet
	Handlers: any?, -- the room's Input handlers (Action / PointerDown ...)
	SceneOpened: number,
	SceneClosed: number,
	Suspended: number,
	Resumed: number,
}

local function freshLoader(): any?
	local load = (loadstring :: any)
	local source = ServerStorage:FindFirstChild("DevTools")
	local fresh = if source ~= nil then source:FindFirstChild("FreshRequire") else nil
	if type(load) ~= "function" or fresh == nil then
		return nil
	end
	local ok, module = pcall(function(): any
		return load((fresh :: ModuleScript).Source)()
	end)
	return if ok then module.new() else nil
end

local function roomWith(): Probe?
	local loader = freshLoader()
	if loader == nil then
		return nil
	end
	local probe: Probe = {
		Showroom = nil,
		Room = nil,
		Puppets = {},
		Handlers = nil,
		SceneOpened = 0,
		SceneClosed = 0,
		Suspended = 0,
		Resumed = 0,
	}
	loader._cache[Controllers.SettingsController] = { value = { GetValue = function(): any
		return nil
	end } }
	loader._cache[Controllers.AudioController] = { value = {
		Play = function() end,
		StartLoop = function(): any
			return nil
		end,
	} }
	local realScene = loader:Require(Room.Scene)
	local realInput = loader:Require(Room.Input)
	local roomModel = Instance.new("Model") -- never parented: the turntable's gun goes in here
	roomModel.Name = "TryOutSpecRoom"
	roomModel.Archivable = false
	local origin = CFrame.new(0, 3000, 0)
	local frames = {
		Room = roomModel,
		Origin = origin,
		Character = origin,
		Shoulder = origin * CFrame.new(1.6, 9.8, 9.9),
		ShoulderLook = Vector3.new(0, 3004, -8),
		AimLook = Vector3.new(0, 3004, -20),
		Front = origin * CFrame.new(0, 5, -10),
		FrontLook = Vector3.new(0, 3004, 0),
		Item = origin * CFrame.new(0, 4, -6),
		BackWall = nil,
	}
	local lit = false
	loader._cache[Room.Scene] = { value = setmetatable({
		new = function(): any
			return {
				Open = function(): any
					probe.SceneOpened += 1
					lit = true
					return frames
				end,
				Close = function()
					probe.SceneClosed += 1
					lit = false
				end,
				GetRoom = function(): any
					return if lit then roomModel else nil
				end,
				GetFrames = function(): any
					return if lit then frames else nil
				end,
				IsLit = function(): boolean
					return lit
				end,
			}
		end,
	}, { __index = realScene }) }
	loader._cache[Room.Input] = { value = setmetatable({
		new = function(handlers: any): any
			probe.Handlers = handlers
			local bound = false
			return {
				Bind = function()
					bound = true
				end,
				Unbind = function()
					bound = false
				end,
				IsBound = function(): boolean
					return bound
				end,
			}
		end,
	}, { __index = realInput }) }
	local Showroom = loader:Require(Room)
	probe.Showroom = Showroom
	local function display(options: any): any
		table.insert(probe.Puppets, tostring(options.WeaponId))
		local handle = {}
		for _, method in { "PlayAction", "SetWeapon", "SetAim", "SetCFrame", "SetColor", "SetWeaponOffset", "Destroy" } do
			(handle :: any)[method] = function() end
		end
		return handle
	end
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
			return display(options)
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

-- the request the Weapons screen's PREVIEW makes (Showroom.tryOutBundle's shape), built by hand for the HUD's tests
local function request(itemId: string, kind: string, canFire: boolean, hasModel: boolean, skinId: string?): any
	return {
		Id = "TryOut",
		TryOut = true,
		DisplayName = itemId,
		Items = { { ItemId = itemId, SkinId = skinId or "Default" } },
		Kind = kind,
		CanFire = canFire,
		HasModel = hasModel,
	}
end

------------------------------------------------------------------------------------------------------------------------
-- The HUD on a detached clone, with a fake lobby behind the try-out hooks
------------------------------------------------------------------------------------------------------------------------

local function clone(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local template = if folder ~= nil then folder:FindFirstChild(Keys.UiScreens.GunPreviewScreen) else nil
	if template == nil or not template:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(template, nil, 44)
end

local function newHud(gui: ScreenGui, log: { string })
	local function record(name: string): () -> ()
		return function()
			table.insert(log, name)
		end
	end
	return GunPreviewScreen.new(gui, {
		Stats = STATS,
		Catalog = ItemCatalog.Items :: any,
		Skins = {},
		WeaponInfo = nil,
	}, {
		SetItem = function(index: number)
			table.insert(log, "SetItem " .. index)
		end,
		CycleView = record("CycleView"),
		Back = record("Back"),
		Fire = function(on: boolean)
			table.insert(log, "Fire " .. tostring(on))
		end,
		Reload = record("Reload"),
		Inspect = record("Inspect"),
		Buy = function(): boolean
			table.insert(log, "BundleBuy")
			return true
		end,
		Gift = record("Gift"),
	})
end

-- The lobby's side of a try-out: its State (polled), buy(entry) as ShopModel presses it (Idle -> Confirm -> Pending),
-- the room's celebration, and the PurchaseResult subscription.
type Shop = {
	State: GunPreviewScreen.TryOutState,
	Log: { string },
	Handler: ((ok: boolean, text: string?, itemId: string?) -> ())?,
	Unsubscribed: number,
	Hooks: GunPreviewScreen.TryOutHooks,
}

local function fakeShop(price: number, coins: number, owned: boolean?): Shop
	local shop = {
		State = { Ready = true, Owned = owned == true, SkinOwned = owned == true, Price = price, Coins = coins, Phase = "Idle" },
		Log = {},
		Handler = nil,
		Unsubscribed = 0,
	} :: any
	shop.Hooks = {
		State = function(): GunPreviewScreen.TryOutState
			return table.clone(shop.State)
		end,
		Buy = function()
			table.insert(shop.Log, "Buy")
			shop.State.Phase = if shop.State.Phase == "Confirm" then "Pending" else "Confirm"
		end,
		Celebrate = function()
			table.insert(shop.Log, "Celebrate")
		end,
		Results = function(handler: (ok: boolean, text: string?, itemId: string?) -> ()): () -> ()
			shop.Handler = handler
			return function()
				shop.Unsubscribed += 1
			end
		end,
	}
	return shop :: Shop
end

local function has(text: string?, part: string): boolean
	return text ~= nil and string.find(text, part, 1, true) ~= nil
end

local function press(gui: ScreenGui)
	UiFx.Activate(Common.find(gui, "Screen.Offer.TryBuyBtn") :: Instance)
end

return function(t: TestKit.Context)
	-- (2026-11-04, FinalWeapons Test Range) a try-out opens the Test Range by default now; the room tests set the
	-- Showroom's TryOutScene to "Room" (the grey room = the range's rollback) right before they open it: put it back
	local tryOutSceneBefore = Room:GetAttribute("TryOutScene")
	t.afterEach(function()
		Room:SetAttribute("TryOutScene", tryOutSceneBefore)
	end)
	----------------------------------------------------------------------------------------------------------------------
	t.describe("HUD helpers (pure)", function()
		t.it("banner: TRY IT BEFORE YOU BUY until you own it", function()
			t.expect(GunPreviewScreen.tryOutBanner(false)).toBe("PREVIEW · TRY IT BEFORE YOU BUY")
			t.expect(GunPreviewScreen.tryOutBanner(true)).toBe("PREVIEW · YOU OWN THIS")
		end)

		t.it("short of coins: how many more (nothing when the coins cover it or nothing is for sale)", function()
			t.expect(GunPreviewScreen.shortText(3000, 2600)).toBe("Not enough coins · you need 400 more")
			t.expect(GunPreviewScreen.shortText(1500, 0)).toBe("Not enough coins · you need 1,500 more")
			t.expect(GunPreviewScreen.shortText(3000, 3000)).toBeNil()
			t.expect(GunPreviewScreen.shortText(nil, 0)).toBeNil()
			t.expect(GunPreviewScreen.shortText(0, 0)).toBeNil()
		end)

		t.it("the price button: price + coin, SURE?, BUYING..., OWNED! for OwnedHold, gone when owned or not for sale", function()
			local state: GunPreviewScreen.TryOutState = { Ready = true, Owned = false, SkinOwned = false, Price = 3000, Coins = 9000, Phase = "Idle" }
			t.expect(GunPreviewScreen.tryOutButton(state, false, nil)).toEqual({ Visible = true, Text = "3,000", Coin = true, Face = "Gold", Enabled = true })
			state.Phase = "Confirm"
			t.expect(GunPreviewScreen.tryOutButton(state, false, nil)).toEqual({ Visible = true, Text = "SURE?", Coin = false, Face = "Gold", Enabled = true })
			state.Phase = "Pending"
			t.expect(GunPreviewScreen.tryOutButton(state, false, nil).Text).toBe("BUYING...")
			state.Phase = "Idle" -- the server said yes, the profile hasn't the gun yet: still buying
			t.expect(GunPreviewScreen.tryOutButton(state, true, nil)).toEqual({ Visible = true, Text = "BUYING...", Coin = false, Face = "Gold", Enabled = false })
			state.Owned = true
			t.expect(GunPreviewScreen.tryOutButton(state, false, 0.2)).toEqual({ Visible = true, Text = "OWNED!", Coin = false, Face = "Green", Enabled = false })
			t.expect(GunPreviewScreen.tryOutButton(state, false, GunPreviewScreen.OwnedHold + 0.01).Visible).toBe(false)
			t.expect(GunPreviewScreen.tryOutButton(state, false, nil).Visible).toBe(false) -- owned from the start
			state.Owned = false
			state.Price = nil
			t.expect(GunPreviewScreen.tryOutButton(state, false, nil).Visible).toBe(false)
		end)

		t.it("the key bar: the room's keys per device and item; none on touch", function()
			local function keysOf(list: { GunPreviewScreen.KeyHint }): string
				local parts: { string } = {}
				for _, hint in list do
					table.insert(parts, hint.Key .. "=" .. hint.Label)
				end
				return table.concat(parts, " ")
			end
			t.expect(keysOf(GunPreviewScreen.tryOutKeys("KeyboardMouse", true, true, true))).toBe("LMB=Test fire R=Reload F=Inspect V=View Backspace=Back")
			t.expect(keysOf(GunPreviewScreen.tryOutKeys("Gamepad", true, true, true))).toBe("A=Buy RT=Test fire X=Reload Y=Inspect D-pad Up=View B=Back")
			t.expect(keysOf(GunPreviewScreen.tryOutKeys("Gamepad", true, true, false))).toBe("RT=Test fire X=Reload Y=Inspect D-pad Up=View B=Back")
			t.expect(keysOf(GunPreviewScreen.tryOutKeys("KeyboardMouse", false, true, false))).toBe("F=Inspect V=View Backspace=Back")
			t.expect(keysOf(GunPreviewScreen.tryOutKeys("KeyboardMouse", false, false, false))).toBe("Backspace=Back")
			t.expect(#GunPreviewScreen.tryOutKeys("Touch", true, true, true)).toBe(0)
			local text = GunPreviewScreen.keysText({ { Key = "V", Label = "View" } })
			t.expect(text).toBe('<mark color="#FFFFFF" transparency="0"><font color="#151515"> V </font></mark> View')
		end)

		t.it("the note: specials can't be tried, the grenade can't be thrown; nothing for a gun", function()
			t.expect(has(GunPreviewScreen.tryOutNote("Special", false), "Specials can't be tried")).toBe(true)
			t.expect(has(GunPreviewScreen.tryOutNote("Utility", false), "Test throws come later")).toBe(true)
			t.expect(GunPreviewScreen.tryOutNote("Gun", true)).toBeNil()
			t.expect(GunPreviewScreen.tryOutNote("Utility", true)).toBeNil() -- the RPG fires
		end)
	end)

	----------------------------------------------------------------------------------------------------------------------
	local probeLoader = roomWith()
	if probeLoader == nil then
		t.skip("the room's try-out (needs loadstring and DevTools.FreshRequire: Edit mode)", function() end)
	else
		local Showroom = (probeLoader :: Probe).Showroom
		if probeLoader.Room ~= nil then
			probeLoader.Room:Destroy()
		end

		t.describe("Showroom: the try-out request", function()
			t.it("knows what the room can do with each kind of item", function()
				t.expect(Showroom.tryOutInfo("InkSniper")).toEqual({ Kind = "Gun", CanFire = true, HasModel = true })
				t.expect(Showroom.tryOutInfo("InkAK")).toEqual({ Kind = "Gun", CanFire = true, HasModel = true })
				t.expect(Showroom.tryOutInfo("InkPistol")).toEqual({ Kind = "Gun", CanFire = true, HasModel = true })
				t.expect(Showroom.tryOutInfo("InkRPG")).toEqual({ Kind = "Utility", CanFire = true, HasModel = true })
				t.expect(Showroom.tryOutInfo("InkGrenade")).toEqual({ Kind = "Utility", CanFire = false, HasModel = true })
				t.expect(Showroom.tryOutInfo("TidalSlam")).toEqual({ Kind = "Special", CanFire = false, HasModel = false })
				t.expect(Showroom.tryOutInfo("InkTempest")).toEqual({ Kind = "Special", CanFire = false, HasModel = false })
				t.expect(Showroom.tryOutInfo("InkTee")).toBeNil() -- a cosmetic
				t.expect(Showroom.tryOutInfo("NoSuchItem")).toBeNil()
			end)

			t.it("offers the views the item has: all three, Front + Item Only, or Front alone", function()
				t.expect(Showroom.viewsFor(Showroom.tryOutInfo("InkSniper"))).toEqual({ "Front", "Shoulder", "Item" })
				t.expect(Showroom.viewsFor(Showroom.tryOutInfo("InkGrenade"))).toEqual({ "Front", "Item" })
				t.expect(Showroom.viewsFor(Showroom.tryOutInfo("TidalSlam"))).toEqual({ "Front" })
				t.expect(Showroom.viewsFor(nil)).toEqual({ "Front", "Shoulder", "Item" })
			end)

			t.it("is a one-item pseudo-bundle without a real bundle id (the default skin unless one is asked)", function()
				local gun = Showroom.tryOutBundle("InkSniper", nil, "Ink Sniper")
				t.expect(gun).toEqual({
					Id = "TryOut",
					TryOut = true,
					DisplayName = "Ink Sniper",
					Items = { { ItemId = "InkSniper", SkinId = "Default" } },
					Kind = "Gun",
					CanFire = true,
					HasModel = true,
				})
				t.expect(Showroom.tryOutBundle("InkAK", "InkAK_Koi", nil).Items).toEqual({ { ItemId = "InkAK", SkinId = "InkAK_Koi" } })
				t.expect(Showroom.tryOutBundle("InkAK", "", nil).DisplayName).toBe("InkAK")
				t.expect(Showroom.tryOutBundle("InkTee", nil, nil)).toBeNil()
				t.expect(Showroom.tryOutBundle("", nil, nil)).toBeNil()
				t.expect(Showroom.TryOutId).toBe("TryOut")
			end)
		end)

		t.describe("Showroom: a try-out room (open args without a BundleId; stubbed scene, no Workspace)", function()
			-- Opens `items`, runs `body` and closes in the same frame (Edit mode has no PlayerGui: the TV transition is
			-- skipped and the room builds at once; closing before any yield means the bound render step never runs).
			local function inRoom(args: { [string]: any }, body: (probe: Probe, room: any, closed: { string }) -> ())
				local probe = roomWith() :: Probe
				local room = probe.Room :: any
				local closed: { string } = {}
				local ok, problem = pcall(function()
					Room:SetAttribute("TryOutScene", "Room") -- (2026-11-04) the grey room: the Test Range's rollback
					room:Open(args)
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
				room:Destroy()
				if not ok then
					t.fail(tostring(problem))
				end
			end

			t.it("opens one gun with TryOut and no BundleId: Front, all three views, the puppet holds it", function()
				local bundle = Showroom.tryOutBundle("InkSniper", nil, "Ink Sniper")
				inRoom({ TryOut = true, Items = bundle.Items, Index = 1 }, function(probe, room)
					local state = room:GetState()
					t.expect(state.Open).toBe(true)
					t.expect(state.TryOut).toBe(true)
					t.expect(state.BundleId).toBeNil()
					t.expect(state.View).toBe("Front")
					t.expect(state.Item).toEqual({ ItemId = "InkSniper", SkinId = "Default" })
					local described = Showroom.describe(room)
					t.expect(described.OpenArgs).toBe("TryOut")
					t.expect(described.Views).toEqual({ "Front", "Shoulder", "Item" })
					t.expect(described.Fire.Item).toBe("InkSniper")
					t.expect(probe.Puppets).toEqual({ "InkSniper" })
					t.expect(probe.SceneOpened).toBe(1)
					t.expect(probe.Suspended).toBe(1)
					t.expect(room:CycleView()).toBe("Shoulder")
					t.expect(room:CycleView()).toBe("Item")
					t.expect(room:CycleView()).toBe("Front")
					;(probe.Handlers :: any).Action("Fire", true) -- the trigger in Front swings to the shoulder
					t.expect(room:GetState().View).toBe("Shoulder")
					;(probe.Handlers :: any).Action("Fire", false)
				end)
			end)

			t.it("closes back: the callbacks run, the camera and lobby view come back, State.TryOut stays for the lobby", function()
				local probe = roomWith() :: Probe
				local room = probe.Room :: any
				local exits = 0
				room.ExitRequested:Connect(function()
					exits += 1
				end)
				local closed: { string } = {}
				Room:SetAttribute("TryOutScene", "Room") -- (2026-11-04) the grey room: the Test Range's rollback
				room:Open({ TryOut = true, Items = { { ItemId = "InkAK", SkinId = "Default" } } })
				;(probe.Handlers :: any).Action("Exit", true) -- Esc / Backspace / B: the owner closes
				t.expect(exits).toBe(1)
				room:Close({
					OnCovered = function()
						table.insert(closed, "Covered")
					end,
					OnClosed = function()
						table.insert(closed, "Closed")
					end,
				})
				t.expect(closed).toEqual({ "Covered", "Closed" })
				local state = room:GetState()
				t.expect(state.Open).toBe(false)
				t.expect(state.TryOut).toBe(true) -- LobbyController's closeRoom reads it (never back to a bundle card)
				t.expect(probe.SceneClosed).toBe(1)
				t.expect(probe.Resumed).toBe(1)
				t.expect(Showroom.describe(room).StepBound).toBe(false)
				room:Destroy()
			end)

			t.it("the grenade: held, Front and Item Only, no shoulder (no test throw)", function()
				inRoom({ TryOut = true, Items = { { ItemId = "InkGrenade", SkinId = "Default" } } }, function(probe, room)
					t.expect(probe.Puppets).toEqual({ "InkGrenade" })
					t.expect(Showroom.describe(room).Views).toEqual({ "Front", "Item" })
					t.expect(room:CycleView()).toBe("Item")
					t.expect(Showroom.describe(room).Turntable).never.toBeNil()
					t.expect(room:CycleView()).toBe("Front")
					room:SetView("Shoulder")
					t.expect(room:GetState().View).toBe("Front")
					room:SetFiring(true)
					t.expect(room:GetState().View).toBe("Front")
					room:SetFiring(false)
					t.expect(Showroom.describe(room).Fire.Kind).toBeNil() -- no gun to fire
				end)
			end)

			t.it("a special: Front alone, empty-handed (no model), no test fire", function()
				inRoom({ TryOut = true, Items = { { ItemId = "TidalSlam", SkinId = "Default" } } }, function(probe, room)
					t.expect(Showroom.describe(room).Views).toEqual({ "Front" })
					t.expect(room:CycleView()).toBe("Front")
					room:SetView("Item")
					t.expect(room:GetState().View).toBe("Front")
					;(probe.Handlers :: any).Action("Fire", true)
					t.expect(room:GetState().View).toBe("Front")
					;(probe.Handlers :: any).Action("Fire", false)
					t.expect(Showroom.describe(room).Fire.Kind).toBeNil()
				end)
			end)

			t.it("a bundle keeps its id and every view, whatever its items", function()
				inRoom({ BundleId = "SpecBundle", Items = { { ItemId = "InkGrenade", SkinId = "Default" }, { ItemId = "InkAK", SkinId = "Default" } } }, function(_probe, room)
					local state = room:GetState()
					t.expect(state.TryOut).toBe(false)
					t.expect(state.BundleId).toBe("SpecBundle")
					t.expect(Showroom.describe(room).Views).toEqual({ "Front", "Shoulder", "Item" })
					t.expect(Showroom.describe(room).OpenArgs).toBe("SpecBundle")
				end)
			end)
		end)
	end

	----------------------------------------------------------------------------------------------------------------------
	local probeGui = clone()
	if probeGui == nil then
		t.skip("the HUD's try-out mode (needs StarterGui.UI.GunPreviewScreen)", function() end)
	else
		(probeGui :: ScreenGui):Destroy()
		t.describe("GunPreviewScreen: try-out mode (detached clone)", function()
			t.it("an unowned gun: banner, gold price with the coin, no gift / bundle price / tiles, no kills, a key bar", function()
				local gui = clone() :: ScreenGui
				local hud = newHud(gui, {})
				local shop = fakeShop(3000, 9000)
				hud:Open({ Bundle = request("InkSniper", "Gun", true, true), Index = 1, View = "Front", Kills = { InkSniper = 12 }, TryOut = shop.Hooks })
				local info = hud:Inspect()
				t.expect(info.Mode).toBe("TryOut")
				t.expect(info.Missing).toEqual({})
				t.expect(info.Chip).toBeNil() -- not yours yet
				local try = info.TryOut :: any
				t.expect(try.Banner).toBe("PREVIEW · TRY IT BEFORE YOU BUY")
				t.expect(try.Title).toBe("INK SNIPER")
				t.expect(try.Note).toBeNil()
				t.expect(try.Button).toEqual({ Visible = true, Text = "3,000", Coin = true, Face = "Gold", Enabled = true })
				t.expect(try.GiftShown).toBe(false)
				t.expect(try.PriceShown).toBe(false)
				t.expect(try.ViewShown).toBe(true)
				t.expect(try.Subscribed).toBe(true)
				t.expect(has(try.Keys, "Test fire")).toBe(true)
				t.expect(has(try.Keys, "Backspace")).toBe(true)
				t.expect(has(try.Keys, "Buy")).toBe(false) -- A buys on a gamepad only
				local item1 = Common.find(gui, "Screen.Offer.Item1Btn") :: GuiObject
				t.expect(item1.Visible).toBe(false)
				local button = Common.find(gui, "Screen.Offer.TryBuyBtn") :: GuiButton
				t.expect(button.Selectable).toBe(false)
				t.expect(button.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				t.expect((Common.find(button, "Content.Robux.Icon") :: ImageLabel).Image).toBe(GunPreviewScreen.CoinImage)
				t.expect((Common.find(gui, "Screen.TryOut.Banner") :: GuiObject).AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				hud:Destroy()
				gui:Destroy()
			end)

			t.it("buys in two presses through the lobby's buy, BUYING... until the profile has it, then OWNED!", function()
				local gui = clone() :: ScreenGui
				local hud = newHud(gui, {})
				local shop = fakeShop(3000, 9000)
				hud:Open({ Bundle = request("InkSniper", "Gun", true, true), Index = 1, View = "Front", Kills = { InkSniper = 0 }, TryOut = shop.Hooks })
				press(gui)
				t.expect(shop.Log).toEqual({ "Buy" })
				t.expect(((hud:Inspect().TryOut :: any).Button).Text).toBe("SURE?")
				press(gui)
				t.expect(shop.Log).toEqual({ "Buy", "Buy" })
				local waiting = hud:Inspect().TryOut :: any
				t.expect(waiting.Awaiting).toBe(true)
				t.expect(waiting.Button.Text).toBe("BUYING...")
				press(gui) -- pending: nothing more is sent
				t.expect(#shop.Log).toBe(2)
				shop.State.Phase = "Idle" -- PurchaseResult ok: the purchase goes idle before the profile arrives
				;(shop.Handler :: any)(true, nil, "InkSniper")
				hud:Step(1 / 30)
				t.expect(((hud:Inspect().TryOut :: any).Button).Text).toBe("BUYING...")
				shop.State.Owned, shop.State.SkinOwned = true, true -- PlayerDataSync: the gun is yours
				hud:Step(1 / 30)
				local done = hud:Inspect()
				local try = done.TryOut :: any
				t.expect(try.Owned).toBe(true)
				t.expect(try.Awaiting).toBe(false)
				t.expect(try.Button).toEqual({ Visible = true, Text = "OWNED!", Coin = false, Face = "Green", Enabled = false })
				t.expect(try.Banner).toBe("PREVIEW · YOU OWN THIS")
				t.expect(shop.Log).toEqual({ "Buy", "Buy", "Celebrate" })
				t.expect(done.Notice).toBe("Ink Sniper unlocked!")
				t.expect(done.Chip).toBe("0 KILLS") -- yours now: the kills chip shows
				hud:Destroy()
				gui:Destroy()
			end)

			t.it("short of coins: no request, the shortfall; a refused buy shows the lobby's reason and is buyable again", function()
				local gui = clone() :: ScreenGui
				local hud = newHud(gui, {})
				local shop = fakeShop(3000, 2600)
				hud:Open({ Bundle = request("InkSniper", "Gun", true, true), Index = 1, View = "Front", Kills = nil, TryOut = shop.Hooks })
				press(gui)
				t.expect(shop.Log).toEqual({})
				t.expect(hud:Inspect().Notice).toBe("Not enough coins · you need 400 more")
				shop.State.Coins = 5000
				press(gui)
				press(gui)
				t.expect((hud:Inspect().TryOut :: any).Awaiting).toBe(true)
				shop.State.Phase = "Idle" -- refused: the lobby's purchase goes idle
				;(shop.Handler :: any)(false, "The price changed - try again", "InkSniper")
				local info = hud:Inspect()
				t.expect(info.Notice).toBe("The price changed - try again")
				t.expect((info.TryOut :: any).Awaiting).toBe(false)
				t.expect(((info.TryOut :: any).Button).Text).toBe("3,000")
				;(shop.Handler :: any)(false, "Not for sale", "InkAK") -- another item's answer: not ours
				t.expect(hud:Inspect().Notice).toBe("The price changed - try again")
				shop.State.Ready = false
				press(gui)
				t.expect(hud:Inspect().Notice).toBe("Your profile is still loading")
				hud:Destroy()
				gui:Destroy()
			end)

			t.it("an owned gun: YOU OWN THIS, no price button, the kills chip, no buy key", function()
				local gui = clone() :: ScreenGui
				local hud = newHud(gui, {})
				local shop = fakeShop(3000, 0, true)
				hud:Open({ Bundle = request("InkAK", "Gun", true, true), Index = 1, View = "Front", Kills = { InkAK = 12 }, TryOut = shop.Hooks })
				hud:SetDevice("Gamepad")
				local info = hud:Inspect()
				local try = info.TryOut :: any
				t.expect(try.Banner).toBe("PREVIEW · YOU OWN THIS")
				t.expect(try.Button.Visible).toBe(false)
				t.expect(info.Chip).toBe("12 KILLS")
				t.expect(has(try.Keys, "Buy")).toBe(false)
				t.expect(has(try.Keys, "RT")).toBe(true)
				press(gui)
				t.expect(shop.Log).toEqual({})
				hud:Destroy()
				gui:Destroy()
			end)

			t.it("a special: the note, no view tile, no touch buttons, Back only on the key bar", function()
				local gui = clone() :: ScreenGui
				local hud = newHud(gui, {})
				local shop = fakeShop(0, 0, true)
				hud:Open({ Bundle = request("TidalSlam", "Special", false, false), Index = 1, View = "Front", Kills = {}, TryOut = shop.Hooks })
				hud:SetDevice("Touch")
				local try = hud:Inspect().TryOut :: any
				t.expect(has(try.Note, "Specials can't be tried")).toBe(true)
				t.expect(try.Title).toBe("TIDAL SLAM")
				t.expect(try.ViewShown).toBe(false)
				t.expect(try.TouchShown).toEqual({})
				t.expect(try.Keys).toBeNil() -- touch: no key bar
				hud:SetDevice("KeyboardMouse")
				t.expect((hud:Inspect().TryOut :: any).Keys).toBe(GunPreviewScreen.keysText({ { Key = "Backspace", Label = "Back" } }))
				hud:Destroy()
				gui:Destroy()
			end)

			t.it("the grenade: its note, the view tile, INSPECT only on touch", function()
				local gui = clone() :: ScreenGui
				local hud = newHud(gui, {})
				local shop = fakeShop(0, 0, true)
				hud:Open({ Bundle = request("InkGrenade", "Utility", false, true), Index = 1, View = "Front", Kills = {}, TryOut = shop.Hooks })
				hud:SetDevice("Touch")
				local try = hud:Inspect().TryOut :: any
				t.expect(has(try.Note, "Test throws come later")).toBe(true)
				t.expect(try.ViewShown).toBe(true)
				t.expect(try.TouchShown).toEqual({ "InspectBtn" })
				hud:Destroy()
				gui:Destroy()
			end)

			t.it("leaving: the outro stops the answers; the next bundle opening is the bundle HUD again", function()
				local gui = clone() :: ScreenGui
				local hud = newHud(gui, {})
				local shop = fakeShop(3000, 9000)
				hud:Open({ Bundle = request("InkSniper", "Gun", true, true), Index = 1, View = "Front", Kills = {}, TryOut = shop.Hooks })
				hud:PlayIntro()
				for _ = 1, 30 do
					hud:Step(1 / 30)
				end
				hud:PlayOutro()
				t.expect(shop.Unsubscribed).toBe(1)
				t.expect((hud:Inspect().TryOut :: any).Closed).toBe(true)
				shop.State.Owned = true
				hud:Step(1 / 30) -- closed: no polling, no celebration
				t.expect(shop.Log).toEqual({})
				local bundle = request("InkAK", "Gun", true, true)
				bundle.Id = "SpecBundle"
				bundle.TryOut = nil
				bundle.Items = { { ItemId = "InkAK", SkinId = "Default" }, { ItemId = "InkPistol", SkinId = "Default" } }
				hud:Open({ Bundle = bundle, Index = 1, View = "Shoulder", Kills = {} })
				local info = hud:Inspect()
				t.expect(info.Mode).toBe("Bundle")
				t.expect(info.TryOut).toBeNil()
				t.expect(info.Tiles).toEqual({ "Item1Btn=InkAK/Default", "Item2Btn=InkPistol/Default" })
				t.expect((Common.find(gui, "Screen.Offer.GiftBtn") :: GuiObject).Visible).toBe(true)
				t.expect((Common.find(gui, "Screen.Offer.PriceBtn") :: GuiObject).Visible).toBe(true)
				t.expect((Common.find(gui, "Screen.Offer.TryBuyBtn") :: GuiObject).Visible).toBe(false)
				t.expect((Common.find(gui, "Screen.TryOut") :: GuiObject).Visible).toBe(false)
				hud:Destroy()
				t.expect(Common.find(gui, "Screen.TryOut")).toBeNil()
				t.expect(Common.find(gui, "Screen.Offer.TryBuyBtn")).toBeNil()
				gui:Destroy()
			end)
		end)
	end

	----------------------------------------------------------------------------------------------------------------------
	t.describe("LobbyController wiring (the one edit of this build)", function()
		local source = Lobby.Source
		local function block(from: string, to: string): string
			local a = string.find(source, from, 1, true)
			local b = if a ~= nil then string.find(source, to, a, true) else nil
			return if a ~= nil and b ~= nil then string.sub(source, a, b) else ""
		end

		t.it("the Weapons screen's actions have Preview: a try-out request into openRoom, refused while the card / room is up", function()
			local actions = block("weaponsUi.Binder = WeaponsScreen.new(weaponsGui, ctx, {", "SetInkColor(Common.LobbyInk)")
			t.expect(has(actions, "Preview = function(itemId: string, skinId: string?)")).toBe(true)
			t.expect(has(actions, "if cardOpen or roomOpen then")).toBe(true)
			t.expect(has(actions, "Showroom.tryOutBundle(itemId, skinId,")).toBe(true)
			t.expect(has(actions, "openRoom(request :: any, 1, nil)")).toBe(true)
		end)

		t.it("openRoom opens a try-out without a BundleId and gives the HUD its hooks (the lobby's buy(entry))", function()
			local open = block("local function openRoom(", "\nend\n")
			t.expect(has(open, "local tryOut = (bundle :: any).TryOut == true")).toBe(true)
			t.expect(has(open, "roomBundle = if tryOut then nil else bundle")).toBe(true)
			t.expect(has(open, "BundleId = if tryOut then nil else bundle.Id")).toBe(true)
			t.expect(has(open, "TryOut = tryOut,")).toBe(true)
			t.expect(has(open, "buy({ ItemId = first.ItemId, SkinId = LoadoutRules.DefaultSkin")).toBe(true)
			t.expect(has(open, "\"PurchaseResult\"")).toBe(true)
		end)

		t.it("the return path: back to the shown screen with Transition None (no open wipe), never to a bundle card", function()
			local close = block("local function closeRoom(", "\nend\n")
			t.expect(has(close, "local tryOut = room:GetState().TryOut == true")).toBe(true)
			t.expect(has(close, "if backToCard and not tryOut and cardBundle ~= nil and cardAllowed() then")).toBe(true)
			t.expect(has(close, "Transition = \"None\",")).toBe(true)
			t.expect(has(close, "Wipe = true")).toBe(false)
			-- UiScreens wipes only without an asked Transition: a Weapons screen shown with None comes back without ink
			t.expect(ScreenPolicy.rule(Keys.UiScreens.WeaponsScreen).OpenWipe).toBe(true)
			local uiScreens = Controllers.UiScreens.Source
			t.expect(has(uiScreens, "(opts.Transition == nil and rule.OpenWipe == true)")).toBe(true)
		end)

		t.it("stays under Luau's 200 top-level locals (this build added none: 194 before and after)", function()
			local count = 0
			for line in string.gmatch(source .. "\n", "(.-)\n") do
				if string.sub(line, 1, 6) == "local " then
					count += 1
				end
			end
			t.expect(count < 200).toBe(true)
		end)
	end)
end

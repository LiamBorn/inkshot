--!strict
-- Lobby/WeaponsScreenLoadout (Weapon Loadout build, 2026-11-17; reference/weapon_loadout_plan/build/CHANGES.md): the
-- WEAPONS binder (LobbyController.Screens.WeaponsScreenLoadout) through the dispatcher on a non-Archivable copy of the
-- Figma WEAPONS template (StarterGui.UI.WeaponsScreen when its Design is "Loadout", else
-- StarterGui.UI.Drafts.WeaponsScreen_LoadoutLive), parked in a non-Archivable ServerStorage folder, with the ctx
-- LobbyController builds and a stand-in controller (the Equip / SelectLoadout / WearSkin overlays refresh at once, Buy runs
-- ShopModel's real two-step press). Covers PLAN.md §4-§6 with every ★: the dispatcher's Loadout route, the template, the
-- first fill (PRIMARY, your gun selected + checked, padlocks), select (M6), EQUIP (M8), BUY + the deny (M9), the slots (M3),
-- SKINS + WEAR (M10), SOON (M14), FAVORITE (M15), the loadout tabs (M2), the close (M11), a fresh open (M1), the phone
-- layout, Destroy (the template as drawn), and WeaponLoadoutModel's rules. Edit mode: the binder's clock only moves with
-- Step, so nothing here needs Studio to draw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyController = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local Dispatcher = require(LobbyController.Screens.WeaponsScreen) :: any
local ShopModel = require(LobbyController.ShopModel) :: any
local Config = ReplicatedStorage.Shared.Config

local FOLDER = "WeaponsScreenLoadoutSpec"

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("WeaponsScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Loadout" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("WeaponsScreen_LoadoutLive") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function moduleOf(name: string): ModuleScript?
	local m = LobbyController:FindFirstChild(name, true)
	return if m ~= nil and m:IsA("ModuleScript") then m else nil
end

local function ctxOf(): any
	local weapons = (require(Config.WeaponConfig) :: any).Weapons
	return {
		Catalog = (require(Config.ItemCatalog) :: any).Items,
		Skins = (require(Config.ItemCatalog) :: any).Skins,
		Weapons = weapons,
		Stats = { Weapons = weapons, Subs = (require(Config.SubWeaponConfig) :: any).Subs, HeadMultiplier = 1.75, MaxInk = 100 },
		WeaponStats = require(LobbyController.WeaponStats),
		Passives = require(Config.PassiveConfig),
		Rarity = require(Config.Rarity),
		Crates = (require(Config.CrateConfig) :: any).ById,
		Bundles = (require(Config.BundleCatalog) :: any).Bundles,
		SpecialConfig = require(Config.SpecialConfig),
	}
end

local function advance(b: any, seconds: number)
	local n = math.max(1, math.ceil(seconds / 0.05 - 1e-6))
	for _ = 1, n do
		b:Step(seconds / n)
	end
end

type Rig = { B: any, Gui: ScreenGui, Calls: { { any } }, Sent: { any }, View: any, Data: any, Ctx: any }

-- the binder through the dispatcher on a profile: the Ink AK (+ Rice Paper), Ink Shotgun, Ink Pistol and Ink Grenade
-- owned, 2,600 coins (opts.Coins), 38 AK kills, loadout 1 = AK / Pistol / Grenade, loadout 2 = Shotgun / Pistol / Grenade
local function rig(opts: { [string]: any }?): Rig
	local o = opts or {}
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Enabled = false
	gui.Parent = folder
	local calls: { { any } } = {}
	local sent: { any } = {}
	local purchase = ShopModel.idle()
	local loadouts = {
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
		{ Primary = "InkShotgun", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
	}
	local data: any = {
		Coins = o.Coins or 2600,
		Owned = {
			InkAK = { Default = true, InkAK_RicePaper = true },
			InkShotgun = { Default = true },
			InkPistol = { Default = true },
			InkGrenade = { Default = true },
		},
		Loadouts = loadouts,
		Selected = 1,
		WeaponKills = { InkAK = 38, InkPistol = 163 },
		Passives = {},
		Seen = {},
		SkinByGun = {},
		Favorites = {},
	}
	local view: any = { Data = data, Loadout = loadouts[1], Purchase = { Phase = "Idle" } }
	local r: any = { Calls = calls, Sent = sent, View = view, Data = data }
	local Model = require(LobbyController.WeaponLoadoutModel) :: any
	local actions: { [string]: any } = {}
	for _, name in { "MarkSeen", "Bundle", "Soon", "Preview", "Back", "SetPassives" } do
		actions[name] = function(...)
			table.insert(calls, { name, ... })
		end
	end
	-- the controller's optimistic edits: the loadout / selection / worn skin show at once
	actions.Equip = function(itemId: string, skinId: string?)
		table.insert(calls, { "Equip", itemId, skinId })
		local slot = Model.slotOf(itemId, data, r.Ctx, view.Loadout)
		if slot ~= nil then
			view.Loadout[Model.Slots[slot]] = itemId
		end
		r.B:Refresh(view)
	end
	actions.SelectLoadout = function(index: number)
		table.insert(calls, { "SelectLoadout", index })
		if index ~= data.Selected then
			data.Selected = index
			view.Loadout = loadouts[index]
			r.B:Refresh(view)
		end
	end
	actions.WearSkin = function(itemId: string, skinId: string)
		table.insert(calls, { "WearSkin", itemId, skinId })
		data.SkinByGun[itemId] = if skinId == "Default" then nil else skinId
	end
	actions.Favorite = function(itemId: string, on: boolean)
		table.insert(calls, { "Favorite", itemId, on })
	end
	actions.Buy = function(entry: any)
		table.insert(calls, { "Buy", entry })
		local nextState, send = ShopModel.press(purchase, entry, os.clock())
		purchase = nextState
		if send then
			table.insert(sent, entry)
		end
	end
	local ctx = ctxOf()
	r.Ctx = ctx
	local b = Dispatcher.new(gui, ctx, actions)
	r.B, r.Gui = b, gui
	b:_mode("Desktop")
	b:Refresh(view)
	b:SetCurrency(data.Coins, 0)
	b:PlayIntro()
	advance(b, 2)
	return r :: Rig
end

local function callsOf(r: Rig, name: string): { { any } }
	local out = {}
	for _, c in r.Calls do
		if c[1] == name then
			table.insert(out, c)
		end
	end
	return out
end

local function rowIds(s: any): { string }
	local out = {}
	for i, row in s.Rows do
		out[i] = row.Id
	end
	return out
end

local function row(s: any, id: string): any?
	for _, x in s.Rows do
		if x.Id == id then
			return x
		end
	end
	return nil
end

local function selectedIds(s: any): { string }
	local out = {}
	for _, x in s.Rows do
		if x.Selected then
			table.insert(out, x.Id)
		end
	end
	return out
end

local function checkedIds(s: any): { string }
	local out = {}
	for _, x in s.Rows do
		if x.Check then
			table.insert(out, x.Id)
		end
	end
	return out
end

return function(t: TestKit.Context)
	if template() == nil or moduleOf("WeaponsScreenLoadout") == nil then
		t.skip("WEAPONS / Weapon Loadout (the template or the binder is not in this place)", function() end)
		return
	end
	local Binder = require(moduleOf("WeaponsScreenLoadout") :: ModuleScript) :: any
	local Model = require(LobbyController.WeaponLoadoutModel) :: any

	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			for _, gui in left:GetChildren() do
				if gui:IsA("ScreenGui") then
					gui.Enabled = false
				end
			end
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("the dispatcher's Loadout route", function()
		t.it("isLoadout: Design 'Loadout' and Screen.Board.Templates, nothing else", function()
			t.expect(Dispatcher.LoadoutDesign).toBe("Loadout")
			t.expect(Dispatcher.isLoadout(template() :: ScreenGui)).toBe(true)
			local plain = Instance.new("ScreenGui")
			plain:SetAttribute("Design", "Loadout")
			t.expect(Dispatcher.isLoadout(plain)).toBe(false)
			plain:SetAttribute("Design", "Final")
			t.expect(Dispatcher.isLoadout(plain)).toBe(false)
			plain:Destroy()
		end)
		t.it("binds the Weapon Loadout binder (Design Loadout)", function()
			local r = rig()
			t.expect(r.B.Design).toBe("Loadout")
			t.expect(r.B:Inspect().Design).toBe("Loadout")
			t.expect(Binder.RuntimeAttribute).toBe("WLRuntime")
		end)
	end)

	t.describe("the template", function()
		t.it("every GuiObject is anchored 0.5, 0.5 and refs finds every part", function()
			local gui = template() :: ScreenGui
			local off = {}
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(off, d:GetFullName())
				end
			end
			t.expect(off).toEqual({})
			local ok, why = pcall(Binder.refs, gui)
			t.expect(why == nil or ok).toBe(true)
			t.expect(gui:GetAttribute("Version")).toBe("WeaponLoadout")
		end)
		t.it("no ink anywhere, no coins pill (the user, 2026-11-17)", function()
			local gui = template() :: ScreenGui
			for _, d in gui:GetDescendants() do
				local name = string.lower(d.Name)
				t.expect(string.find(name, "splat", 1, true)).toBeNil()
				t.expect(string.find(name, "coin", 1, true)).toBeNil()
			end
		end)
	end)

	t.describe("first fill (M1)", function()
		t.it("PRIMARY, your gun selected and checked, owned first, padlocks on the rest", function()
			local r = rig()
			local s = r.B:Inspect()
			t.expect(s.Slot).toBe("Primary")
			t.expect(s.Header).toBe("PRIMARY")
			t.expect(s.View).toBe("Guns")
			t.expect(rowIds(s)).toEqual({ "InkAK", "InkShotgun", "InkBurstRifle", "InkSniper" })
			t.expect(selectedIds(s)).toEqual({ "InkAK" })
			t.expect(checkedIds(s)).toEqual({ "InkAK" })
			t.expect((row(s, "InkAK") :: any).Lock).toBe(false)
			t.expect((row(s, "InkBurstRifle") :: any).Lock).toBe(true)
			t.expect((row(s, "InkAK") :: any).Name).toBe("ASSAULT RIFLE")
			t.expect(s.Title).toBe("INK AK")
			t.expect(s.Action.State).toBe("Equipped")
			t.expect(s.Action.Text).toBe("EQUIPPED")
			t.expect(s.Mastery.Tier).toBe("1")
			t.expect(s.Mastery.Now).toBe("38")
			t.expect(s.Mastery.Goal).toBe("50")
			t.expect(s.Mastery.Arc).toBeCloseTo(38 / 50, 1e-6)
			t.expect(s.Stats[1].Label).toBe("DAMAGE")
			t.expect(s.Stats[2].Label).toBe("Ammo")
			t.expect(s.Stats[5].Label).toBe("Reload Time")
			t.expect(s.Stats[2].Value).toBe("30")
			t.expect(s.State).toBe("Shown")
			t.expect(s.Busy).toBe(false)
			t.expect(s.Slots[1].Id).toBe("InkAK")
			t.expect(s.Slots[3].Id).toBe("InkGrenade")
			t.expect(s.Tabs.Open).toBe(1)
			t.expect(s.Favorite.Shown).toBe(true)
			t.expect(s.Toast).toBe("")
			t.expect(s.Blur).toBe(12) -- the open's blur (Lighting.WeaponsBlur 0 -> 12) ...
			t.expect(s.BlurApplied).toBe(0) -- ... but a clone outside a PlayerGui never blurs Studio
			t.expect(game:GetService("Lighting"):FindFirstChild("WeaponsBlur")).toBeNil()
		end)
	end)

	t.describe("select, EQUIP, BUY (M6-M9)", function()
		t.it("a pick moves the selected look; EQUIP equips it and the check moves (M8)", function()
			local r = rig()
			t.expect(r.B:_pick("InkShotgun")).toBe(true)
			advance(r.B, 1)
			local s = r.B:Inspect()
			t.expect(selectedIds(s)).toEqual({ "InkShotgun" })
			t.expect(s.Title).toBe("INK SHOTGUN")
			t.expect(s.Action.State).toBe("Equip")
			t.expect(s.Action.Text).toBe("EQUIP")
			t.expect(r.B:_press("Action")).toBe(true)
			advance(r.B, 1)
			t.expect(#callsOf(r, "Equip")).toBe(1)
			t.expect(callsOf(r, "Equip")[1][2]).toBe("InkShotgun")
			s = r.B:Inspect()
			t.expect(checkedIds(s)).toEqual({ "InkShotgun" })
			t.expect(s.Action.State).toBe("Equipped")
			t.expect(s.Slots[1].Id).toBe("InkShotgun")
			-- EQUIPPED is inert
			r.B:_press("Action")
			advance(r.B, 0.5)
			t.expect(#callsOf(r, "Equip")).toBe(1)
		end)
		t.it("BUY: one press arms and sends one purchase; the unlock pops the lock and the toast says it's yours", function()
			local r = rig()
			r.B:_pick("InkBurstRifle")
			advance(r.B, 1)
			local s = r.B:Inspect()
			t.expect(s.Action.State).toBe("Buy")
			t.expect(s.Action.Text).toBe("BUY 1,500")
			t.expect(s.Favorite.Shown).toBe(false) -- locked: no FAVORITE
			r.B:_press("Action")
			t.expect(#callsOf(r, "Buy")).toBe(2)
			t.expect(#r.Sent).toBe(1)
			t.expect(r.Sent[1].ItemId).toBe("InkBurstRifle")
			-- the server's answer: the controller's Notice, then the profile owns it
			r.Data.Owned.InkBurstRifle = { Default = true }
			r.Data.Coins -= 1500
			r.B:Notice("Ink Burst Rifle unlocked! Get 10 kills with it for its first passive", "Good")
			r.B:Refresh(r.View)
			advance(r.B, 1)
			s = r.B:Inspect()
			t.expect((row(s, "InkBurstRifle") :: any).Locked).toBe(false)
			t.expect((row(s, "InkBurstRifle") :: any).Lock).toBe(false)
			t.expect(s.Toast).toBe("INK BURST RIFLE IS YOURS")
			t.expect(s.Action.State).toBe("Equip")
			-- rows stay in place while shown (no jumping)
			t.expect(rowIds(s)).toEqual({ "InkAK", "InkShotgun", "InkBurstRifle", "InkSniper" })
		end)
		t.it("BUY without the coins: a shake and 'Not enough coins', nothing spent", function()
			local r = rig({ Coins = 100 })
			r.B:_pick("InkSniper")
			advance(r.B, 1)
			r.B:_press("Action")
			advance(r.B, 0.3)
			t.expect(#callsOf(r, "Buy")).toBe(0)
			t.expect(r.B:Inspect().Toast).toBe("Not enough coins")
		end)
	end)

	t.describe("slots, SKINS, SOON, FAVORITE (M3, M10, M14, M15)", function()
		t.it("the UTILITY slot lists the grenade and the RPG; the grenade's stats relabel", function()
			local r = rig()
			r.B:_press("Slot3")
			advance(r.B, 1)
			local s = r.B:Inspect()
			t.expect(s.Slot).toBe("Utility")
			t.expect(s.Header).toBe("UTILITY")
			t.expect(rowIds(s)).toEqual({ "InkGrenade", "InkRPG" })
			t.expect(selectedIds(s)).toEqual({ "InkGrenade" })
			t.expect(s.Stats[2].Label).toBe("Per Tank")
			t.expect(s.Stats[2].Value).toBe("2")
			t.expect(s.Stats[3].Label).toBe("Throw")
			t.expect(s.Stats[3].Value).toBe("72")
			t.expect(s.Stats[4].Label).toBe("Cooldown")
			-- LB / RB step through the slots
			r.B:CycleTab(1)
			advance(r.B, 1)
			t.expect(r.B:Inspect().Slot).toBe("Primary")
			r.B:CycleTab(-1)
			advance(r.B, 1)
			t.expect(r.B:Inspect().Slot).toBe("Utility")
		end)
		t.it("SKINS shows the gun's looks; WEAR wears one; B goes back to the guns", function()
			local r = rig()
			r.B:_press("Skins")
			advance(r.B, 1)
			local s = r.B:Inspect()
			t.expect(s.View).toBe("Skins")
			t.expect(s.Header).toBe("SKINS")
			t.expect(s.Rows[1].Id).toBe("Default")
			t.expect(selectedIds(s)).toEqual({ "Default" })
			t.expect(checkedIds(s)).toEqual({ "Default" })
			t.expect(s.Action.State).toBe("Worn")
			t.expect(r.B:_pick("InkAK_RicePaper")).toBe(true)
			advance(r.B, 1)
			t.expect(r.B:Inspect().Action.State).toBe("Wear")
			r.B:_press("Action")
			advance(r.B, 1)
			t.expect(#callsOf(r, "WearSkin")).toBe(1)
			t.expect(callsOf(r, "WearSkin")[1][3]).toBe("InkAK_RicePaper")
			s = r.B:Inspect()
			t.expect(checkedIds(s)).toEqual({ "InkAK_RicePaper" })
			t.expect(s.Action.State).toBe("Worn")
			t.expect(r.B:GetSelection()).toBe("InkAK")
			t.expect(r.B:HandleBack()).toBe(true)
			advance(r.B, 1)
			s = r.B:Inspect()
			t.expect(s.View).toBe("Guns")
			t.expect(selectedIds(s)).toEqual({ "InkAK" })
			t.expect(s.State).toBe("Shown")
		end)
		t.it("CHARMS / WRAPS: a SOON! bubble that leaves on its own; nothing sent", function()
			local r = rig()
			r.B:_press("Charms")
			advance(r.B, 0.3)
			t.expect(r.B:Inspect().Soon.Charms).toBe(true)
			advance(r.B, 2)
			t.expect(r.B:Inspect().Soon.Charms).toBe(false)
			t.expect(#callsOf(r, "Soon")).toBe(0)
		end)
		t.it("FAVORITE: the star turns gold and the controller is told", function()
			local r = rig()
			r.B:_press("Favorite")
			advance(r.B, 0.3)
			t.expect(#callsOf(r, "Favorite")).toBe(1)
			t.expect(callsOf(r, "Favorite")[1][3]).toBe(true)
			t.expect(r.B:Inspect().Favorite.On).toBe(true)
		end)
		t.it("PREVIEW hands the gun and its worn skin to the Test Range", function()
			local r = rig()
			r.B:_press("Preview")
			advance(r.B, 0.5)
			t.expect(#callsOf(r, "Preview")).toBe(1)
			t.expect(callsOf(r, "Preview")[1][2]).toBe("InkAK")
		end)
	end)

	t.describe("loadouts, close, open (M2, M11, M1)", function()
		t.it("tab 2 selects loadout 2: the slots and the check follow", function()
			local r = rig()
			r.B:_press("Tab2")
			advance(r.B, 1)
			t.expect(callsOf(r, "SelectLoadout")[1][2]).toBe(2)
			local s = r.B:Inspect()
			t.expect(s.Loadout).toBe(2)
			t.expect(s.Tabs.Looks[2]).toBe(1)
			t.expect(s.Tabs.Looks[1]).toBe(0)
			t.expect(s.Slots[1].Id).toBe("InkShotgun")
			t.expect(checkedIds(s)).toEqual({ "InkShotgun" })
			t.expect(selectedIds(s)).toEqual({ "InkShotgun" })
		end)
		t.it("B closes: the rows fold, the screen fades, then one Back", function()
			local r = rig()
			t.expect(r.B:HandleBack()).toBe(true)
			t.expect(r.B:HandleBack()).toBe(true) -- closing: still handled, no second Back
			advance(r.B, 0.5) -- 4 rows fold (0.17 s), the screen fades and the blur goes (0.22 s), then Back
			t.expect(#callsOf(r, "Back")).toBe(1)
			t.expect(r.B:Inspect().State).toBe("Closed")
			t.expect(r.B:Inspect().ScreenAlpha).toBe(0)
			-- a Back that didn't take the screen away: the screen comes back as it was (0.6 s later)
			advance(r.B, 1)
			t.expect(r.B:Inspect().State).toBe("Shown")
			t.expect(#callsOf(r, "Back")).toBe(1)
			r.B:HandleBack()
			advance(r.B, 0.5)
			t.expect(r.B:Inspect().State).toBe("Closed")
			-- shown again: as it was, then a fresh open
			r.B:Refresh(r.View)
			t.expect(r.B:Inspect().State).toBe("Shown")
			r.B:PlayIntro()
			advance(r.B, 2)
			local s = r.B:Inspect()
			t.expect(s.ScreenAlpha).toBe(1)
			t.expect(s.Busy).toBe(false)
			t.expect(s.Slot).toBe("Primary")
		end)
		t.it("the close button closes too", function()
			local r = rig()
			r.B:_press("Close")
			advance(r.B, 1)
			t.expect(#callsOf(r, "Back")).toBe(1)
		end)
	end)

	t.describe("devices and Destroy", function()
		t.it("the phone re-flows the groups and hides the server line; desktop puts them back", function()
			local r = rig()
			local board = (r.Gui :: any).Screen.Board
			local infoPos = board.Info.Position
			r.B:_mode("Phone")
			t.expect(r.B:Inspect().Mode).toBe("Phone")
			t.expect(board.Status.Visible).toBe(false)
			t.expect(board.List.Header.Visible).toBe(false)
			t.expect(board.Info.Position == infoPos).toBe(false)
			r.B:_mode("Desktop")
			t.expect(board.Status.Visible).toBe(true)
			t.expect(board.List.Header.Visible).toBe(true)
			t.expect(board.Info.Position).toEqual(infoPos)
		end)
		t.it("Destroy leaves the template as drawn: no runtime parts, parts back in place", function()
			local r = rig()
			local board = (r.Gui :: any).Screen.Board
			r.B:_pick("InkSniper")
			advance(r.B, 1)
			r.B:Destroy()
			local left = {}
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute("WLRuntime") ~= nil then
					table.insert(left, d:GetFullName())
				end
			end
			t.expect(left).toEqual({})
			local src = (template() :: any).Screen.Board
			for _, path in { "Info", "List", "Tabs", "Slots", "Bar", "PreviewBtn", "CloseBtn", "Heading.Title" } do
				local a, b = src, board
				for part in string.gmatch(path, "[^%.]+") do
					a, b = a:FindFirstChild(part), b:FindFirstChild(part)
				end
				t.expect(b.Position).toEqual(a.Position)
				t.expect(b.Size).toEqual(a.Size)
			end
			t.expect(board.Info.ActionBtn.Label.Text).toBe(src.Info.ActionBtn.Label.Text)
			t.expect(board.Toast.Visible).toBe(false)
		end)
	end)

	-- (2026-11-18) the device rule moved here from WeaponsFinalLayout, removed with the old Weapons screen's code
	t.describe("devices: the mode per screen and input (PLAN §6)", function()
		local Layout = require(LobbyController.WeaponLoadoutLayout) :: any
		local MOUSE, PAD, TOUCH = "KeyboardMouse", "Gamepad", "Touch"
		t.it("a PC monitor is Desktop, also at 4K and up to 2:1; wider than 2:1 is Wide", function()
			t.expect(Layout.mode(Vector2.new(1920, 1080), MOUSE)).toBe("Desktop")
			t.expect(Layout.mode(Vector2.new(3840, 2160), MOUSE)).toBe("Desktop")
			t.expect(Layout.mode(Vector2.new(1280, 800), MOUSE)).toBe("Desktop")
			t.expect(Layout.mode(Vector2.new(2000, 1000), MOUSE)).toBe("Desktop") -- exactly 2:1 is not wider than 2:1
			t.expect(Layout.mode(Vector2.new(2560, 1080), MOUSE)).toBe("Wide")
			t.expect(Layout.mode(Vector2.new(3440, 1440), MOUSE)).toBe("Wide")
			t.expect(Layout.mode(Vector2.new(5120, 1440), MOUSE)).toBe("Wide")
		end)
		t.it("a gamepad or a TV is Console (720p / 1080p / 4K, Steam Deck), whatever it is called", function()
			for _, input in { PAD, "TenFoot", "Console", "Pad", "Controller" } do
				t.expect(Layout.mode(Vector2.new(1920, 1080), input)).toBe("Console")
			end
			t.expect(Layout.mode(Vector2.new(1280, 720), PAD)).toBe("Console")
			t.expect(Layout.mode(Vector2.new(3840, 2160), PAD)).toBe("Console")
			t.expect(Layout.mode(Vector2.new(1280, 800), PAD)).toBe("Console")
		end)
		t.it("touch under 500 pt tall is Phone, 500 pt and up is Tablet", function()
			t.expect(Layout.mode(Vector2.new(667, 375), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(734, 372), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(844, 390), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(932, 430), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(1000, 499), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(1000, 500), TOUCH)).toBe("Tablet")
			t.expect(Layout.mode(Vector2.new(1024, 768), TOUCH)).toBe("Tablet")
			t.expect(Layout.mode(Vector2.new(1067, 800), TOUCH)).toBe("Tablet")
			t.expect(Layout.mode(Vector2.new(1180, 820), TOUCH)).toBe("Tablet")
		end)
		t.it("Layout.input names the device in Layout.mode's words", function()
			local known = { TenFoot = true, Touch = true, Gamepad = true, KeyboardMouse = true }
			t.expect(known[Layout.input()]).toBe(true)
		end)
	end)

	t.describe("WeaponLoadoutModel", function()
		t.it("mastery: tiers at 10 / 50 / 150 kills", function()
			t.expect(Model.mastery(0)).toEqual({ Tier = 0, Now = 0, Goal = 10, Frac = 0 })
			t.expect(Model.mastery(10).Tier).toBe(1)
			t.expect(Model.mastery(10).Goal).toBe(50)
			t.expect(Model.mastery(49).Frac).toBeCloseTo(49 / 50, 1e-9)
			t.expect(Model.mastery(150)).toEqual({ Tier = 3, Now = 150, Frac = 1 })
			t.expect(Model.mastery(nil).Tier).toBe(0)
		end)
		t.it("the action button's states", function()
			t.expect(Model.action("Guns", { Locked = true, Price = 2000 }).Text).toBe("BUY 2,000")
			t.expect(Model.action("Guns", { Locked = false, InLoadout = true }).Inert).toBe(true)
			t.expect(Model.action("Guns", { Locked = false, InLoadout = false }).State).toBe("Equip")
			t.expect(Model.action("Skins", {}, { Worn = true }).Text).toBe("WORN")
			t.expect(Model.action("Skins", {}, { Owned = true }).Text).toBe("WEAR")
			t.expect(Model.action("Skins", {}, { Owned = false }).Text).toBe("IN CRATES")
			t.expect(Model.action("Guns", nil).State).toBe("None")
		end)
		t.it("names, slots and the RPG replacing the grenade (D4, D5, D22)", function()
			local ctx = ctxOf()
			t.expect(Model.rowName("InkRPG", ctx)).toBe("ROCKET LAUNCHER")
			t.expect(Model.slotIndex("utility")).toBe(3)
			t.expect(Model.slotItem({ Secondary = "InkPistol" }, 2)).toBe("InkPistol")
			t.expect(Model.slotItem({ Secondary = "" }, 2)).toBeNil()
			t.expect(Model.replaceText("InkRPG", "InkGrenade", ctx)).toBe("INK RPG REPLACES YOUR INK GRENADE")
			t.expect(Model.replaceText("InkRPG", nil, ctx)).toBeNil()
			t.expect(Model.slotOf("InkRPG", {}, ctx, nil)).toBe(3)
		end)
		t.it("descriptions say six hits for the Burst and the Pistol (D8)", function()
			t.expect(string.find(Model.description("InkBurstRifle"), "five hits", 1, true)).toBeNil()
			t.expect(string.find(Model.description("InkPistol"), "seven body", 1, true)).toBeNil()
		end)
	end)
end

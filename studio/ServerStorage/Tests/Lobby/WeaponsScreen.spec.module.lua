--!strict
-- Lobby/WeaponsScreen (2026-10-13, Weapons screen build; reference/weapons_redesign/PLAN.md): the WEAPONS screen's binder
-- (LobbyController.Screens.WeaponsScreen) on a detached, script-free clone of the designer's screen (StarterGui.UI in
-- Edit, ReplicatedStorage.UITemplates in a playtest; never edited), with the ctx LobbyController builds (the real
-- configs) and fake action recorders: the four category tabs and their rows, the card (title, five stats, kills chip,
-- mastery), the action button (EQUIPPED / EQUIP / EQUIP SKIN / bundle / crate / NEED / SOON, BUY -> CONFIRM), the three
-- passive orbs (10 / 50 / 150 kills), the skins strip, the loadout pips, BACK, Step and Destroy.
-- The fakes do what LobbyController does with each action: Buy runs ShopModel.press (the first press arms CONFIRM, the
-- second sends), SetPassives / MarkSeen show the edit at once and refresh the screen.
-- Owner: Weapons screen build (agent A). Notes: reference/weapons_redesign/build/agentA/CHANGES.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Config = ReplicatedStorage.Shared.Config
local BundleCatalog = require(Config.BundleCatalog)
local CrateConfig = require(Config.CrateConfig)
local ItemCatalog = require(Config.ItemCatalog)
local PassiveConfig = require(Config.PassiveConfig)
local PlayerConfig = require(Config.PlayerConfig)
local Rarity = require(Config.Rarity)
local SpecialConfig = require(Config.SpecialConfig)
local SubWeaponConfig = require(Config.SubWeaponConfig)
local WeaponConfig = require(Config.WeaponConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local Common = require(Lobby.Common)
local ProfileAdapter = require(Lobby.ProfileAdapter)
local ShopModel = require(Lobby.ShopModel)
local WeaponModels = require(Lobby.WeaponModels)
local WeaponStats = require(Lobby.WeaponStats)
local WeaponsModel = require(Lobby.WeaponsModel)
local WeaponsScreen = require(Lobby.Screens.WeaponsScreenV1) -- (2026-10-15, InkShot Loadout) the temp frame's binder, kept for the rollback

local CATALOG: { [string]: any } = ItemCatalog.Items :: any
local WEAPONS: { [string]: any } = WeaponConfig.Weapons :: any
local SKINS: { [string]: any } = (ItemCatalog :: any).Skins
local PASSIVES: any = PassiveConfig
local WHITE = Color3.new(1, 1, 1)

------------------------------------------------------------------------------------------------
-- The screen, the ctx, the profile
------------------------------------------------------------------------------------------------

local function templates(): Instance?
	return (ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui))
end

-- (2026-10-15, InkShot Loadout; reference/loadout_inkshot/build/CHANGES.md) this spec covers the temp frame (V1): the live
-- screen until the InkShot Loadout (Version "LoadoutV2") replaces it, then its parked copy Drafts.WeaponsScreen_Temp
local function template(): ScreenGui?
	local folder = templates()
	local found = if folder ~= nil then folder:FindFirstChild("WeaponsScreen") else nil
	-- (2026-11-17, Weapon Loadout build) nor the Weapon Loadout frame (Design "Loadout") that is live since
	if found ~= nil and found:IsA("ScreenGui") and found:GetAttribute("Version") ~= "LoadoutV2" and found:GetAttribute("Design") ~= "Loadout" then
		return found
	end
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("WeaponsScreen_Temp") else nil
	return if parked ~= nil and parked:IsA("ScreenGui") then parked else nil
end

local function clone(): ScreenGui
	return ScreenCloner.CloneScreen(template() :: ScreenGui, nil, 40)
end

-- LobbyController's head multiplier: WeaponConfig.Framework.HitZones, else PlayerConfig.HitZones.
local function headMultiplier(): number?
	local framework = (WeaponConfig :: any).Framework
	local candidates = {
		if type(framework) == "table" then framework.HitZones else nil,
		(PlayerConfig :: any).HitZones,
	}
	for _, zones in candidates do
		if type(zones) == "table" then
			local multipliers = zones.Multipliers
			local head = if type(multipliers) == "table" then multipliers.Head else zones.Head
			if type(head) == "number" then
				return head
			elseif type(head) == "table" and type(head.Multiplier) == "number" then
				return head.Multiplier
			end
		end
	end
	return nil
end

-- The ctx LobbyController hands the binder (binders[Keys.UiScreens.WeaponsScreen]); one per binder, since
-- WeaponsModel caches the stat bars' maxima in it.
local function newCtx(): { [string]: any }
	return {
		Catalog = CATALOG,
		Skins = SKINS,
		Weapons = WEAPONS,
		Stats = {
			Weapons = WEAPONS,
			Subs = SubWeaponConfig.Subs :: any,
			HeadMultiplier = headMultiplier(),
			MaxInk = if type((PlayerConfig :: any).Ink) == "table" then (PlayerConfig :: any).Ink.Max else nil,
		},
		WeaponStats = WeaponStats,
		Passives = PASSIVES,
		Rarity = Rarity,
		Crates = (CrateConfig :: any).ById,
		Bundles = (BundleCatalog :: any).Bundles,
		SpecialConfig = SpecialConfig,
	}
end

-- 2,000 coins: the Burst Rifle (1,500) and the Shotgun (2,000) are affordable, the RPG (3,500) is not. The AK has 60
-- kills (passives I and II unlocked, III at 150) with Quick Mag on and Steady Grip not seen yet; it owns Pixel Camo
-- (seen, worn in loadout 1) and Chalk (new). Loadout 1 is selected.
local function mockData(): any
	local data = ProfileAdapter.fromView({
		Level = 5,
		Currency = 2000,
		Loadouts = {
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Primary = "InkAK_PixelCamo" } },
			{ Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest" },
		} :: { any },
		SelectedLoadout = 1,
		Inventory = {
			Items = {
				{ ItemId = "InkAK", SkinId = "Ivory", Serial = 11 },
				{ ItemId = "InkAK", SkinId = "InkAK_PixelCamo", Serial = 40 },
				{ ItemId = "InkAK", SkinId = "InkAK_Chalk", Serial = 41 },
				{ ItemId = "InkPistol", SkinId = "Ivory", Serial = 12 },
				{ ItemId = "InkGrenade", SkinId = "Ivory", Serial = 13 },
				{ ItemId = "InkSniper", SkinId = "Ivory", Serial = 2 },
			},
		},
		WeaponKills = { InkAK = 60, InkSniper = 5 },
		Passives = { InkAK = { "QuickMag" } },
		Seen = { "Skin:InkAK_PixelCamo", "Passive:InkAK.QuickMag" },
	}, { Weapons = WEAPONS, Catalog = CATALOG }) :: any
	data.Coins = 2000 -- no quest coins held back here
	return data
end

type Harness = {
	Gui: ScreenGui,
	Ctx: { [string]: any },
	Binder: WeaponsScreen.Binder,
	State: { Data: any, Purchase: ShopModel.Purchase },
	Log: { [string]: any },
	View: () -> WeaponsScreen.View,
	Refresh: () -> (),
}

-- A binder on `gui` with fake actions that record each call and do what LobbyController does with it.
local function harness(gui: ScreenGui): Harness
	local h = {} :: any
	h.Gui = gui
	h.Ctx = newCtx()
	h.State = { Data = mockData(), Purchase = ShopModel.idle() }
	h.Log = { Equip = {}, Buy = {}, Sent = {}, SelectLoadout = {}, SetPassives = {}, MarkSeen = {}, Bundle = {}, Soon = {}, Back = 0 }
	function h.View(): WeaponsScreen.View
		local data = h.State.Data
		return { Data = data, Loadout = data.Loadouts[data.Selected], Purchase = h.State.Purchase }
	end
	function h.Refresh()
		h.Binder:Refresh(h.View())
	end
	h.Binder = WeaponsScreen.new(gui, h.Ctx, {
		Equip = function(itemId: string, skinId: string?)
			table.insert(h.Log.Equip, itemId .. "/" .. tostring(skinId))
		end,
		-- LobbyController.buy: ShopModel.press arms CONFIRM on the first press and sends on the second
		Buy = function(entry: ShopModel.Entry)
			table.insert(h.Log.Buy, entry)
			local nextState, send = ShopModel.press(h.State.Purchase, entry, os.clock())
			h.State.Purchase = nextState
			if send then
				table.insert(h.Log.Sent, entry.ItemId)
			end
			h.Refresh()
		end,
		SelectLoadout = function(index: number)
			table.insert(h.Log.SelectLoadout, index)
		end,
		SetPassives = function(itemId: string, list: { string })
			table.insert(h.Log.SetPassives, itemId .. ":" .. table.concat(list, ","))
			h.State.Data.Passives[itemId] = table.clone(list)
			h.Refresh()
		end,
		MarkSeen = function(keys: { string })
			local added = false
			for _, key in keys do
				table.insert(h.Log.MarkSeen, key)
				if not h.State.Data.Seen[key] then
					h.State.Data.Seen[key] = true
					added = true
				end
			end
			if added then
				h.Refresh()
			end
		end,
		Bundle = function(itemId: string)
			table.insert(h.Log.Bundle, itemId)
		end,
		Soon = function(_button: GuiObject, what: string)
			table.insert(h.Log.Soon, what)
		end,
		Back = function()
			h.Log.Back += 1
		end,
	})
	return h :: Harness
end

------------------------------------------------------------------------------------------------
-- Reading the clone
------------------------------------------------------------------------------------------------

local function find(root: Instance?, path: string): any
	return Common.find(root, path)
end

-- Tabs, pips, passive orbs and the action button sit in "<Name>Holder" frames the binder adds.
local function deep(root: Instance?, name: string): any
	return if root ~= nil then root:FindFirstChild(name, true) else nil
end

local function tabButton(gui: Instance, category: string): any
	return deep(find(gui, "Screen.Tabs"), WeaponsScreen.Tabs[category])
end

local function rowButton(gui: Instance, itemId: string): any
	for _, descendant in (find(gui, "Screen.Arsenal.Content.List") :: Instance):GetDescendants() do
		if descendant:IsA("GuiButton") and descendant:GetAttribute("ItemId") == itemId then
			return descendant
		end
	end
	return nil
end

local function skinTile(gui: Instance, skinId: string): any
	for _, descendant in (find(gui, "Screen.Skins.Strip") :: Instance):GetDescendants() do
		if descendant:IsA("GuiButton") and descendant:GetAttribute("SkinId") == skinId then
			return descendant
		end
	end
	return nil
end

local function equipButton(gui: Instance): any
	return deep(find(gui, "Screen.Card.Panel"), "EquipBtn")
end

local function press(button: Instance?): boolean
	return UiFx.Activate(button :: Instance)
end

local function noticeText(gui: Instance): string?
	local label = find(gui, "Screen.Stage.LobbyNotice")
	return if label ~= nil then label.Text else nil
end

local function steps(binder: WeaponsScreen.Binder, seconds: number)
	for _ = 1, math.round(seconds * 60) do
		binder:Step(1 / 60)
	end
end

local function rowIds(info: { [string]: any }): { string }
	local list = {}
	for _, row in info.Rows do
		table.insert(list, row.Id)
	end
	return list
end

local function rowChips(info: { [string]: any }): { string }
	local list = {}
	for _, row in info.Rows do
		table.insert(list, row.Chip)
	end
	return list
end

local function stars(rarity: string): string
	return string.rep("★", (Rarity :: any).get(rarity).Stars)
end

-- A skin tile's "Selected" frame ("Selected" is also a GuiObject property, so `tile.Selected` is a boolean).
local function selectedMark(tile: Instance): boolean
	return (tile:FindFirstChild("Selected") :: GuiObject).Visible
end

-- Edit-mode tweens only advance while Studio draws: probe before timing one.
local function tweensRun(): boolean
	local value = Instance.new("NumberValue")
	local tween = TweenService:Create(value, TweenInfo.new(0.05, Enum.EasingStyle.Linear), { Value = 1 })
	tween:Play()
	task.wait(0.15)
	local moved = value.Value > 0
	tween:Cancel()
	value:Destroy()
	return moved
end

local function isRuntime(instance: Instance): boolean
	return instance:GetAttribute(Common.RuntimeAttribute) ~= nil or instance.Name == WeaponModels.IconName or instance.Name == "WeaponsMotion"
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("the temp WEAPONS frame (Drafts.WeaponsScreen_Temp was deleted 2026-11-18)", function() end)
		return
	end

	t.describe("WeaponsScreen", function()
		t.it("Refresh fills the Primary list, the tabs' counts and badges, the card and the coins from the view", function()
			local gui = clone()
			local h = harness(gui)
			local data = h.State.Data
			h.Refresh()
			h.Binder:SetCurrency(data.Coins, nil)
			local info = h.Binder:Inspect()
			t.expect(info.Category).toBe("Primary")
			t.expect(info.Item).toBe("InkAK") -- loadout 1's primary
			t.expect(info.Skin).toBe("InkAK_PixelCamo") -- in loadout 1's skin
			t.expect(info.Selected).toBe(1)
			-- owned first, then the shop order; chips: equipped / kills / price
			t.expect(rowIds(info)).toEqual({ "InkAK", "InkSniper", "InkBurstRifle", "InkShotgun" })
			t.expect(rowChips(info)).toEqual({ "EQUIPPED", "5 KILLS", "1,500", "2,000" })
			t.expect(info.Rows[1].Name).toBe(CATALOG.InkAK.DisplayName)
			t.expect(Common.labelText(find(gui, "Screen.Arsenal.Content.Heading.Label"))).toBe("PRIMARY 2/4")
			-- each tab: owned / all, and the red "!" (an affordable gun, or a new skin / passive)
			local counts: { [string]: string? } = {}
			local badges: { [string]: boolean } = {}
			for category in WeaponsScreen.Tabs do
				local tab = tabButton(gui, category)
				counts[category] = Common.labelText(find(tab, "Count.Value"))
				badges[category] = tab.Badge.Visible
			end
			t.expect(counts).toEqual({ Primary = "2/4", Secondary = "1/1", Utility = "1/2", Abilities = "2/2" })
			t.expect(badges).toEqual({ Primary = true, Secondary = false, Utility = false, Abilities = false })
			-- the shown tab wears the selected look
			t.expect(tabButton(gui, "Primary").Face.SelSplatter.Visible).toBe(true)
			t.expect(tabButton(gui, "Secondary").Face.SelSplatter.Visible).toBe(false)
			-- the rows: check on the equipped one, badges, padlocks, the selected row's glow
			local ak, sniper, burst, shotgun = rowButton(gui, "InkAK"), rowButton(gui, "InkSniper"), rowButton(gui, "InkBurstRifle"), rowButton(gui, "InkShotgun")
			t.expect(ak.Check.Visible).toBe(true)
			t.expect(sniper.Check.Visible).toBe(false)
			t.expect(ak.Badge.Visible).toBe(true) -- Chalk and Steady Grip are new
			t.expect(sniper.Badge.Visible).toBe(false)
			t.expect(burst.Badge.Visible).toBe(true) -- affordable
			t.expect(shotgun.Badge.Visible).toBe(true) -- 2,000 of 2,000 coins
			t.expect(ak.Lock.Visible).toBe(false)
			t.expect(burst.Lock.Visible).toBe(true)
			t.expect(ak.Glow.Enabled).toBe(true)
			t.expect(sniper.Glow.Enabled).toBe(false)
			-- the card: the equipped AK
			t.expect(info.Title).toBe(string.upper(CATALOG.InkAK.DisplayName))
			t.expect(info.Kills).toBe("60 KILLS")
			t.expect(info.Mastery).toBe("60 / 150 kills")
			t.expect(find(gui, "Screen.Card.Panel.Mastery.Track.Fill").Size.X.Scale).toBeCloseTo(WeaponsModel.mastery(60, true, PASSIVES.Unlocks).Fraction, 1e-3)
			t.expect(find(gui, "Screen.Stage.Hint").Visible).toBe(true) -- "Drag to spin" under a gun
			t.expect(info.Button).toEqual({ Kind = "Equipped", Text = "EQUIPPED" })
			t.expect(info.Locked).toBe(false)
			t.expect(info.Ribbon).toBe("PIXEL CAMO  " .. stars("Uncommon")) -- owned: no PREVIEW
			t.expect(#info.Stats).toBe(5)
			-- the gun on the stage, in its skin
			t.expect(info.Preview.ItemId).toBe("InkAK")
			t.expect(info.Preview.SkinId).toBe("InkAK_PixelCamo")
			-- the coin counters: the profile's coins; gems 0
			t.expect(Common.labelText(find(gui, "Screen.Currency.Coins.Counter"))).toBe("2,000")
			t.expect(Common.labelText(find(gui, "Screen.Currency.Gems.Counter"))).toBe("0")
			h.Binder:Destroy()
			gui:Destroy()
		end)

		t.it("the four category tabs list their own rows; tab clicks, CycleTab, row clicks and a remembered pick per tab", function()
			local gui = clone()
			local h = harness(gui)
			local data = h.State.Data
			h.Refresh()
			local expected = {
				Primary = { Ids = { "InkAK", "InkSniper", "InkBurstRifle", "InkShotgun" }, Chips = { "EQUIPPED", "5 KILLS", "1,500", "2,000" }, Item = "InkAK", Heading = "PRIMARY 2/4" },
				Secondary = { Ids = { "InkPistol" }, Chips = { "EQUIPPED" }, Item = "InkPistol", Heading = "SECONDARY 1/1" },
				Utility = { Ids = { "InkGrenade", "InkRPG" }, Chips = { "EQUIPPED", "3,500" }, Item = "InkGrenade", Heading = "UTILITY 1/2" },
				Abilities = { Ids = { "InkTempest", "TidalSlam", "Soon1", "Soon2" }, Chips = { "0 KILLS", "EQUIPPED", "SOON", "SOON" }, Item = "TidalSlam", Heading = "ABILITIES 2/2" },
			}
			for _, category in WeaponsModel.Categories do
				h.Binder:SetCategory(category)
				local info = h.Binder:Inspect()
				local want = expected[category]
				t.expect(info.Category).toBe(category)
				t.expect(rowIds(info)).toEqual(want.Ids)
				t.expect(rowIds(info)).toEqual(WeaponsModel.items(category, data, h.Ctx))
				t.expect(rowChips(info)).toEqual(want.Chips)
				t.expect(info.Item).toBe(want.Item) -- the selected loadout's item in that slot
				t.expect(Common.labelText(find(gui, "Screen.Arsenal.Content.Heading.Label"))).toBe(want.Heading)
				for name in WeaponsScreen.Tabs do
					t.expect(tabButton(gui, name).Face.SelSplatter.Visible).toBe(name == category)
				end
			end
			-- the abilities: the specials in WeaponsModel.AbilityOrder, then the AbilityBar's two "soon" slots
			local info = h.Binder:Inspect()
			t.expect({ info.Rows[1].Name, info.Rows[2].Name, info.Rows[3].Name, info.Rows[4].Name }).toEqual({ CATALOG.InkTempest.DisplayName, CATALOG.TidalSlam.DisplayName, "???", "???" })
			t.expect(rowButton(gui, "Soon1").Lock.Visible).toBe(false) -- padlocks are for guns
			-- a tab click, then Q / E (CycleTab wraps around)
			t.expect(press(tabButton(gui, "Utility"))).toBe(true)
			t.expect(h.Binder:Inspect().Category).toBe("Utility")
			h.Binder:CycleTab(1)
			t.expect(h.Binder:Inspect().Category).toBe("Abilities")
			h.Binder:CycleTab(1)
			t.expect(h.Binder:Inspect().Category).toBe("Primary")
			h.Binder:CycleTab(-1)
			t.expect(h.Binder:Inspect().Category).toBe("Abilities")
			-- a row click selects; each tab keeps its pick
			h.Binder:SetCategory("Primary")
			t.expect(press(rowButton(gui, "InkShotgun"))).toBe(true)
			t.expect(h.Binder:Inspect().Item).toBe("InkShotgun")
			t.expect(rowButton(gui, "InkShotgun").Glow.Enabled).toBe(true)
			t.expect(rowButton(gui, "InkAK").Glow.Enabled).toBe(false)
			h.Binder:SetCategory("Utility")
			t.expect(h.Binder:Inspect().Item).toBe("InkGrenade")
			h.Binder:SetCategory("Primary")
			t.expect(h.Binder:Inspect().Item).toBe("InkShotgun")
			-- a "soon" row says so and still shows its card
			h.Binder:SetCategory("Abilities")
			press(rowButton(gui, "Soon2"))
			t.expect(h.Log.Soon).toEqual({ "New abilities" })
			t.expect(h.Binder:Inspect().Item).toBe("Soon2")
			-- nothing equipped or bought on the way
			t.expect(#h.Log.Equip + #h.Log.Buy + #h.Log.SelectLoadout).toBe(0)
			h.Binder:Destroy()
			gui:Destroy()
		end)

		t.it("Select(itemId) fills the card: title, the five stats, the kills chip, mastery; the gun dives in; abilities and soon slots", function()
			local gui = clone()
			local h = harness(gui)
			local data = h.State.Data
			h.Refresh()
			h.Binder:Select("InkSniper", nil)
			local info = h.Binder:Inspect()
			t.expect(info.Category).toBe("Primary")
			t.expect(info.Item).toBe("InkSniper")
			t.expect(info.Title).toBe(string.upper(CATALOG.InkSniper.DisplayName))
			t.expect(info.Mastery).toBe("5 / 10 kills")
			-- the five stats: the model's rows, in the card's order
			local stats = WeaponsModel.stats("InkSniper", h.Ctx, WeaponsModel.equippedPassives("InkSniper", data))
			local labels, values, want = {}, {}, {}
			for i, row in info.Stats do
				labels[i] = row.Label
				values[i] = row.Value
				want[i] = stats.Rows[i].Value
			end
			t.expect(labels).toEqual({ "Damage Per Second", "Damage", "Head Damage", "Fire Rate", "Fire Mode" })
			t.expect(values).toEqual(want)
			for i = 1, 4 do
				t.expect(tonumber(string.match(values[i], "^[%d%.]+") or "")).never.toBeNil()
			end
			local definition, isSub = WeaponStats.definition("InkSniper", h.Ctx.Stats :: any)
			t.expect(values[5]).toBe(string.upper(WeaponStats.fireMode(definition, isSub)))
			t.expect(info.Extra).toBe(stats.Extra)
			-- the kills chip counts up to the gun's kills; the new gun dives into the ink and surfaces
			steps(h.Binder, 1)
			info = h.Binder:Inspect()
			t.expect(info.Kills).toBe("5 KILLS")
			t.expect(info.Preview.ItemId).toBe("InkSniper")
			t.expect(info.Preview.SkinId).toBeNil()
			-- mastery: nothing lit at 5 kills; the AK (60) lights tiers I and II
			local mastery = find(gui, "Screen.Card.Panel.Mastery")
			t.expect(mastery.Node1.BackgroundColor3).toBe(mastery.Node3.BackgroundColor3)
			local drawing = tweensRun()
			h.Binder:Select("InkAK", nil)
			local fill = find(mastery, "Track.Fill")
			if not UiFx.IsReducedMotion() then
				t.expect(fill.Size.X.Scale).toBeCloseTo(0.001, 1e-6) -- the bar refills from empty
			end
			steps(h.Binder, 1)
			info = h.Binder:Inspect()
			t.expect(info.Kills).toBe("60 KILLS")
			t.expect(info.Mastery).toBe("60 / 150 kills")
			if drawing then -- its own tween (paintStats used to cancel it at 0.001)
				task.wait(0.8)
				t.expect(fill.Size.X.Scale).toBeCloseTo(WeaponsModel.mastery(60, true, PASSIVES.Unlocks).Fraction, 0.01)
			end
			t.expect(mastery.Node1.BackgroundColor3).toBe(mastery.Node2.BackgroundColor3)
			t.expect(mastery.Node2.BackgroundColor3 ~= mastery.Node3.BackgroundColor3).toBe(true)
			-- a skin passed to Select is previewed: ribbon, preview, GetSelection
			h.Binder:Select("InkAK", "InkAK_Wildstyle")
			steps(h.Binder, 1)
			info = h.Binder:Inspect()
			t.expect(info.Skin).toBe("InkAK_Wildstyle")
			t.expect(info.Ribbon).toBe("PREVIEW · WILDSTYLE  " .. stars(SKINS.InkAK_Wildstyle.Rarity))
			t.expect(info.Preview.SkinId).toBe("InkAK_Wildstyle")
			local id, skin = h.Binder:GetSelection()
			t.expect({ id, skin }).toEqual({ "InkAK", "InkAK_Wildstyle" })
			-- an ability: SpecialConfig rows, a description, no passives or mastery; the tab follows the item
			h.Binder:Select("InkTempest", nil)
			info = h.Binder:Inspect()
			t.expect(info.Category).toBe("Abilities")
			t.expect(info.Title).toBe(string.upper(CATALOG.InkTempest.DisplayName))
			local abilityRows, text = WeaponsModel.abilityRows("InkTempest", h.Ctx)
			local abilityWant = {}
			for i, row in abilityRows do
				abilityWant[i] = { Label = row.Label, Value = row.Value }
			end
			t.expect(info.Stats).toEqual(abilityWant)
			t.expect(info.Stats[5]).toEqual({ Label = "Fire Mode", Value = "THROW" })
			t.expect(info.Kills).toBe("0 KILLS")
			t.expect(info.Passives).toBeNil()
			t.expect(mastery.Visible).toBe(false)
			t.expect(find(gui, "Screen.Stage.Emblem").Visible).toBe(true)
			t.expect(find(gui, "Screen.Stage.Hint").Visible).toBe(false)
			local description = find(gui, "Screen.Card.Panel.Description")
			t.expect(description.Visible).toBe(true)
			t.expect(description.Text).toBe(text)
			t.expect(info.Button).toEqual({ Kind = "Equip", Text = "EQUIP" })
			-- a "soon" slot
			h.Binder:Select("Soon1", nil)
			info = h.Binder:Inspect()
			t.expect(info.Title).toBe("COMING SOON")
			t.expect(info.Stats).toEqual({ { Label = "Slot", Value = "Coming soon" } })
			t.expect(info.Button).toEqual({ Kind = "Soon", Text = "SOON" })
			t.expect(find(gui, "Screen.Card.Panel.KillsChip").Visible).toBe(false)
			h.Binder:Destroy()
			gui:Destroy()
		end)

		t.it("the action button: EQUIPPED / EQUIP / EQUIP SKIN / bundle / crate / NEED / SOON, and BUY -> CONFIRM sends on the second press", function()
			local gui = clone()
			local h = harness(gui)
			local data = h.State.Data
			h.Refresh()
			local button = equipButton(gui)
			local face = button.Face
			-- the equipped AK in its equipped skin: a press does nothing
			t.expect(h.Binder:Inspect().Button).toEqual({ Kind = "Equipped", Text = "EQUIPPED" })
			press(button)
			t.expect(h.Log.Equip).toEqual({})
			-- an owned gun not in the loadout: EQUIP (its default skin)
			h.Binder:Select("InkSniper", nil)
			t.expect(h.Binder:Inspect().Button).toEqual({ Kind = "Equip", Text = "EQUIP" })
			t.expect(face.Coin.Visible).toBe(false)
			press(button)
			t.expect(h.Log.Equip).toEqual({ "InkSniper/Default" })
			local stamp = find(gui, "Screen.WeaponsFx.Stamp")
			t.expect(stamp.Visible).toBe(true)
			t.expect(stamp.Text).toBe("EQUIPPED!")
			-- an ability: no skin
			h.Binder:Select("InkTempest", nil)
			press(button)
			t.expect(h.Log.Equip[2]).toBe("InkTempest/nil")
			-- the equipped gun in another owned skin: EQUIP SKIN
			h.Binder:Select("InkAK", "Default")
			t.expect(h.Binder:Inspect().Button).toEqual({ Kind = "Equip", Text = "EQUIP SKIN" })
			press(button)
			t.expect(h.Log.Equip[3]).toBe("InkAK/Default")
			-- a bundle skin: the button points at the bundle
			h.Binder:Select("InkAK", "InkAK_Koi")
			local bundle = WeaponsModel.skinSource("InkAK_Koi", h.Ctx)
			t.expect(bundle.Kind).toBe("Bundle")
			t.expect(h.Binder:Inspect().Button).toEqual({ Kind = "Bundle", Text = "GET IT IN THE " .. string.upper(bundle.Name) })
			press(button)
			t.expect(h.Log.Bundle).toEqual({ "InkAK" })
			-- a crate skin: FROM <crate>; a press explains and equips nothing
			h.Binder:Select("InkAK", "InkAK_Wildstyle")
			local crate = WeaponsModel.skinSource("InkAK_Wildstyle", h.Ctx)
			t.expect(h.Binder:Inspect().Button).toEqual({ Kind = "Source", Text = "FROM " .. string.upper(crate.Name) })
			press(button)
			t.expect(#h.Log.Equip).toBe(3)
			t.expect(noticeText(gui)).toBe(string.format("%s (%s) drops from the %s", SKINS.InkAK_Wildstyle.DisplayName, SKINS.InkAK_Wildstyle.Rarity, crate.Name))
			-- too few coins: NEED ...; the padlock and price tag on the stage; a press only explains
			h.Binder:Select("InkRPG", nil)
			local info = h.Binder:Inspect()
			t.expect(info.Button).toEqual({ Kind = "Need", Text = "NEED 1,500 MORE" })
			t.expect(info.Locked).toBe(true)
			t.expect(Common.labelText(find(gui, "Screen.Stage.Lock.Tag.Price"))).toBe("3,500")
			press(button)
			t.expect(#h.Log.Buy).toBe(0)
			t.expect(noticeText(gui)).toBe("Need 1,500 more coins: win matches and finish quests")
			-- BUY: the first press arms CONFIRM (nothing sent), the second press sends the purchase
			h.Binder:Select("InkBurstRifle", nil)
			info = h.Binder:Inspect()
			t.expect(info.Button).toEqual({ Kind = "Buy", Text = "BUY 1,500" })
			t.expect(face.Coin.Visible).toBe(true)
			t.expect(info.Locked).toBe(true)
			press(button)
			t.expect(#h.Log.Buy).toBe(1)
			t.expect(h.Log.Buy[1]).toEqual({ ItemId = "InkBurstRifle", SkinId = "Default", Group = "ForSale", Owned = false, Price = 1500 })
			t.expect(h.Log.Sent).toEqual({})
			t.expect(h.Binder:Inspect().Button).toEqual({ Kind = "Confirm", Text = "CONFIRM 1,500?" })
			t.expect(face.Timer.Visible).toBe(true)
			h.Binder:Step(1 / 60) -- the confirm window drains on the button
			local left = face.Timer.Fill.Size.X.Scale
			t.expect(left > 0.5 and left <= 1).toBe(true)
			press(button)
			t.expect(#h.Log.Buy).toBe(2)
			t.expect(h.Log.Sent).toEqual({ "InkBurstRifle" })
			t.expect(h.Binder:Inspect().Button).toEqual({ Kind = "Pending", Text = "BUYING..." })
			t.expect(face.Timer.Visible).toBe(false)
			press(button) -- pending: no third request
			t.expect(#h.Log.Buy).toBe(2)
			-- the profile shows the gun while the screen is up: the padlock goes, UNLOCKED!, EQUIP
			data.Owned.InkBurstRifle = { Default = true }
			h.State.Purchase = ShopModel.idle()
			gui.Enabled = true
			h.Refresh()
			info = h.Binder:Inspect()
			t.expect(info.Locked).toBe(false)
			t.expect(info.Button).toEqual({ Kind = "Equip", Text = "EQUIP" })
			t.expect(rowButton(gui, "InkBurstRifle").Lock.Visible).toBe(false)
			t.expect(rowChips(info)[table.find(rowIds(info), "InkBurstRifle") :: number]).toBe("0 KILLS")
			task.wait(0.75) -- the coins land, then the stamp
			t.expect(stamp.Visible).toBe(true)
			t.expect(stamp.Text).toBe("UNLOCKED!")
			gui.Enabled = false
			-- a "soon" ability slot
			h.Binder:Select("Soon1", nil)
			press(button)
			t.expect(h.Log.Soon).toEqual({ "New abilities" })
			h.Binder:Destroy()
			gui:Destroy()
		end)

		t.it("the three passive orbs: locked by kills (10 / 50 / 150), the equipped ones marked, clicks toggle through SetPassives", function()
			local gui = clone()
			local h = harness(gui)
			local data = h.State.Data
			h.Refresh()
			-- (review) only a shown screen marks a NEW passive seen (a hidden refresh never does); the clicks below are
			-- on the shown screen
			gui.Enabled = true
			t.expect(PASSIVES.Unlocks).toEqual({ 10, 50, 150 })
			t.expect(PASSIVES.Slots).toBe(2)
			local list = PASSIVES.get("InkAK")
			local suffix = if PASSIVES.EffectsEnabled then "" else "  (switches on soon)"
			local passives = find(gui, "Screen.Card.Panel.Passives")
			local orbs = {}
			for k = 1, 3 do
				orbs[k] = deep(passives, "Passive" .. k)
			end
			local function state(k: number): { [string]: any }
				local orb = orbs[k]
				return {
					Lock = orb.Lock.Visible,
					Shade = orb.Shade.Visible,
					Progress = if orb.Progress.Visible then Common.labelText(orb.Progress) else false,
					Ring = orb.Ring.Visible,
					Check = orb.Check.Visible,
					New = orb.New.Visible,
				}
			end
			-- 60 kills: I (on) and II (new) unlocked, III locked at 150
			t.expect(state(1)).toEqual({ Lock = false, Shade = false, Progress = false, Ring = true, Check = true, New = false })
			t.expect(state(2)).toEqual({ Lock = false, Shade = false, Progress = false, Ring = false, Check = false, New = true })
			t.expect(state(3)).toEqual({ Lock = true, Shade = true, Progress = "60/150", Ring = false, Check = false, New = false })
			for k = 1, 3 do
				t.expect(orbs[k].Icon.Image).toBe(gui.Art:GetAttribute(list[k].Icon))
			end
			-- the focused orb (the first equipped one) names its passive
			t.expect(h.Binder:Inspect().Passives).toEqual({ Name = string.upper(list[1].Name) .. " - " .. list[1].Text, Detail = list[1].Detail .. suffix, Slots = "1/2 equipped" })
			t.expect(orbs[1].Orb.UIStroke.Color).toBe(WHITE)
			t.expect(orbs[2].Orb.UIStroke.Color ~= WHITE).toBe(true)
			t.expect(h.Log.MarkSeen).toEqual({})
			-- tier II: the click marks it seen and puts it on (2 of 2 slots)
			press(orbs[2])
			t.expect(h.Log.MarkSeen).toEqual({ "Passive:InkAK." .. list[2].Id })
			t.expect(h.Log.SetPassives).toEqual({ "InkAK:" .. list[1].Id .. "," .. list[2].Id })
			t.expect(state(2)).toEqual({ Lock = false, Shade = false, Progress = false, Ring = true, Check = true, New = false })
			t.expect(h.Binder:Inspect().Passives).toEqual({ Name = string.upper(list[2].Name) .. " - " .. list[2].Text, Detail = list[2].Detail .. suffix, Slots = "2/2 equipped" })
			t.expect(noticeText(gui)).toBe(list[2].Name .. " on: " .. list[2].Detail)
			-- tier III: still locked; the click says how many kills are left
			press(orbs[3])
			t.expect(#h.Log.SetPassives).toBe(1)
			t.expect(noticeText(gui)).toBe(string.format("%d more kills with the %s unlock %s", 90, CATALOG.InkAK.DisplayName, list[3].Name))
			t.expect(h.Binder:Inspect().Passives.Detail).toBe("Unlocks at 150 kills - 90 to go")
			-- 200 kills: III unlocks (seen once focused), but both slots are taken
			data.WeaponKills.InkAK = 200
			h.Refresh()
			t.expect(state(3)).toEqual({ Lock = false, Shade = false, Progress = false, Ring = false, Check = false, New = false })
			t.expect(h.Log.MarkSeen[#h.Log.MarkSeen]).toBe("Passive:InkAK." .. list[3].Id)
			t.expect(h.Binder:Inspect().Mastery).toBe("MAXED")
			press(orbs[3])
			t.expect(#h.Log.SetPassives).toBe(1)
			t.expect(noticeText(gui)).toBe("Only 2 passives per gun: take one off first")
			-- a click on an equipped one takes it off
			press(orbs[1])
			t.expect(h.Log.SetPassives[2]).toBe("InkAK:" .. list[2].Id)
			t.expect(state(1).Ring).toBe(false)
			t.expect(h.Binder:Inspect().Passives.Slots).toBe("1/2 equipped")
			-- a gun not owned yet: every orb locked at 0 kills; a click says to buy it first
			h.Binder:Select("InkBurstRifle", nil)
			for k = 1, 3 do
				t.expect(state(k)).toEqual({ Lock = true, Shade = true, Progress = "0/" .. PASSIVES.Unlocks[k], Ring = false, Check = false, New = false })
			end
			t.expect(h.Binder:Inspect().Passives.Detail).toBe("Buy the gun, then get 10 kills with it")
			press(orbs[1])
			t.expect(#h.Log.SetPassives).toBe(2)
			t.expect(noticeText(gui)).toBe("Buy the gun to start unlocking its passives")
			-- abilities have none
			h.Binder:Select("TidalSlam", nil)
			t.expect(h.Binder:Inspect().Passives).toBeNil()
			t.expect(passives.Visible).toBe(false)
			h.Binder:Destroy()
			gui:Destroy()
		end)

		t.it("the skins strip: default, owned, locked; pages; a click previews (new ones are marked seen); EQUIP SKIN", function()
			local gui = clone()
			local h = harness(gui)
			local data = h.State.Data
			h.Refresh()
			local list = WeaponsModel.skins("InkAK", data, h.Ctx)
			local akSkins = 0
			for _, skin in SKINS do
				if skin.ItemId == "InkAK" then
					akSkins += 1
				end
			end
			t.expect(#list).toBe(akSkins + 1)
			-- the default, then the owned skins (rarer first), then the locked ones
			t.expect({ list[1].SkinId, list[2].SkinId, list[3].SkinId }).toEqual({ "Default", "InkAK_PixelCamo", "InkAK_Chalk" })
			local function idsOf(first: number, last: number): { string }
				local ids = {}
				for index = first, math.min(last, #list) do
					table.insert(ids, list[index].SkinId)
				end
				return ids
			end
			local info = h.Binder:Inspect()
			t.expect(WeaponsScreen.SkinsPerPage).toBe(6)
			t.expect(info.Skins).toEqual(idsOf(1, 6))
			t.expect(info.SkinPage).toBe(0)
			t.expect(Common.labelText(find(gui, "Screen.Skins.Count"))).toBe("3/" .. #list)
			t.expect(Common.labelText(find(gui, "Screen.Skins.Empty"))).toBe("")
			local prev, nextButton = find(gui, "Screen.Skins.PrevBtn"), find(gui, "Screen.Skins.NextBtn")
			t.expect(prev.Visible).toBe(false)
			t.expect(nextButton.Visible).toBe(true)
			-- tiles: the worn skin checked and shown, the new one badged, the locked ones padlocked
			local camo, chalk, locked = skinTile(gui, "InkAK_PixelCamo"), skinTile(gui, "InkAK_Chalk"), skinTile(gui, list[4].SkinId)
			t.expect({ camo.Check.Visible, selectedMark(camo), camo.Lock.Visible, camo.New.Visible }).toEqual({ true, true, false, false })
			t.expect({ chalk.Check.Visible, selectedMark(chalk), chalk.Lock.Visible, chalk.New.Visible }).toEqual({ false, false, false, true })
			t.expect({ locked.Check.Visible, locked.Lock.Visible }).toEqual({ false, true })
			t.expect(camo.SkinName.Text).toBe(SKINS.InkAK_PixelCamo.DisplayName)
			t.expect(camo.Stars.Text).toBe(stars(SKINS.InkAK_PixelCamo.Rarity))
			-- pages
			press(nextButton)
			t.expect(h.Binder:Inspect().SkinPage).toBe(1)
			t.expect(h.Binder:Inspect().Skins).toEqual(idsOf(7, 12))
			t.expect(prev.Visible).toBe(true)
			press(nextButton)
			t.expect(h.Binder:Inspect().Skins).toEqual(idsOf(13, 18))
			t.expect(nextButton.Visible).toBe(#list > 18)
			press(prev)
			press(prev)
			t.expect(h.Binder:Inspect().SkinPage).toBe(0)
			t.expect(h.Binder:Inspect().Skins).toEqual(idsOf(1, 6))
			-- a new owned skin: the click marks it seen and previews it; EQUIP SKIN equips it
			press(skinTile(gui, "InkAK_Chalk"))
			t.expect(table.find(h.Log.MarkSeen, "Skin:InkAK_Chalk") ~= nil).toBe(true)
			info = h.Binder:Inspect()
			t.expect(info.Skin).toBe("InkAK_Chalk")
			t.expect(info.Ribbon).toBe(string.upper(SKINS.InkAK_Chalk.DisplayName) .. "  " .. stars(SKINS.InkAK_Chalk.Rarity))
			t.expect(info.Button).toEqual({ Kind = "Equip", Text = "EQUIP SKIN" })
			t.expect(skinTile(gui, "InkAK_Chalk").New.Visible).toBe(false)
			t.expect(selectedMark(skinTile(gui, "InkAK_Chalk"))).toBe(true)
			t.expect(selectedMark(skinTile(gui, "InkAK_PixelCamo"))).toBe(false)
			press(equipButton(gui))
			t.expect(h.Log.Equip).toEqual({ "InkAK/InkAK_Chalk" })
			-- a locked skin previews with its source on the button
			local lockedSkin = list[4]
			press(skinTile(gui, lockedSkin.SkinId))
			info = h.Binder:Inspect()
			t.expect(info.Skin).toBe(lockedSkin.SkinId)
			t.expect(string.sub(info.Ribbon, 1, #"PREVIEW · ")).toBe("PREVIEW · ")
			t.expect(info.Button.Kind).toBe(if lockedSkin.Source.Kind == "Bundle" then "Bundle" else "Source")
			task.wait(0.2) -- the preview swaps after its splash
			t.expect(h.Binder:Inspect().Preview.SkinId).toBe(lockedSkin.SkinId)
			-- back to the default
			press(skinTile(gui, "Default"))
			info = h.Binder:Inspect()
			t.expect(info.Skin).toBe("Default")
			t.expect(info.Ribbon).toBeNil()
			t.expect(info.Button).toEqual({ Kind = "Equip", Text = "EQUIP SKIN" })
			task.wait(0.2)
			t.expect(h.Binder:Inspect().Preview.SkinId).toBeNil()
			-- a gun without skins, then an ability: no tiles, a line instead
			h.Binder:SetCategory("Utility")
			t.expect(h.Binder:Inspect().Item).toBe("InkGrenade")
			if #WeaponsModel.skins("InkGrenade", data, h.Ctx) <= 1 then
				t.expect(h.Binder:Inspect().Skins).toEqual({})
				t.expect(Common.labelText(find(gui, "Screen.Skins.Empty"))).toBe(string.format("No skins for the %s yet: they'll show up here.", CATALOG.InkGrenade.DisplayName))
				t.expect(nextButton.Visible).toBe(false)
			end
			h.Binder:SetCategory("Abilities")
			t.expect(h.Binder:Inspect().Skins).toEqual({})
			t.expect(Common.labelText(find(gui, "Screen.Skins.Count"))).toBe("")
			t.expect(Common.labelText(find(gui, "Screen.Skins.Empty"))).toBe("Abilities don't have skins. Kill effects and icons come later.")
			h.Binder:Destroy()
			gui:Destroy()
		end)

		t.it("the loadout pips 1-4 call SelectLoadout and show the selected one; BACK, the + buttons, gamepad links", function()
			local gui = clone()
			local h = harness(gui)
			local data = h.State.Data
			h.Refresh()
			local loadouts = find(gui, "Screen.Arsenal.Content.Loadouts")
			local pips = {}
			for i = 1, 4 do
				pips[i] = deep(loadouts, "Pip" .. i)
			end
			local function look(i: number): Color3
				return (pips[i]:FindFirstChildOfClass("UIGradient") :: UIGradient).Color.Keypoints[1].Value
			end
			-- the selected loadout's pip has its own look
			local selectedLook, normalLook = look(1), look(2)
			t.expect(selectedLook ~= normalLook).toBe(true)
			t.expect({ look(3), look(4) }).toEqual({ normalLook, normalLook })
			-- the selected pip does nothing; another one selects its loadout
			press(pips[1])
			t.expect(h.Log.SelectLoadout).toEqual({})
			press(pips[3])
			t.expect(h.Log.SelectLoadout).toEqual({ 3 })
			t.expect(noticeText(gui)).toBe("Loadout 3 selected")
			-- the controller selects it: the screen follows (loadout 3 = the default loadout, the AK without a skin)
			data.Selected = 3
			h.Refresh()
			local info = h.Binder:Inspect()
			t.expect(info.Selected).toBe(3)
			t.expect({ look(1), look(2), look(3), look(4) }).toEqual({ normalLook, normalLook, selectedLook, normalLook })
			t.expect(info.Item).toBe("InkAK")
			t.expect(info.Skin).toBe("Default")
			t.expect(info.Button).toEqual({ Kind = "Equipped", Text = "EQUIPPED" })
			t.expect(info.Ribbon).toBeNil()
			press(pips[3])
			press(pips[2])
			t.expect(h.Log.SelectLoadout).toEqual({ 3, 2 })
			-- BACK and the + buttons
			press(find(gui, "Screen.BackBtn"))
			t.expect(h.Log.Back).toBe(1)
			press(find(gui, "Screen.Currency.Gems.AddBtn"))
			press(find(gui, "Screen.Currency.Coins.AddBtn"))
			t.expect(h.Log.Soon).toEqual({ "Gems", "Buying coins" })
			-- gamepad: starts on the selected row; tabs and pips in rows
			t.expect(h.Binder:GetDefault()).toBe(rowButton(gui, "InkAK"))
			t.expect(tabButton(gui, "Primary").NextSelectionRight).toBe(tabButton(gui, "Secondary"))
			t.expect(tabButton(gui, "Abilities").NextSelectionLeft).toBe(tabButton(gui, "Utility"))
			t.expect(pips[1].NextSelectionRight).toBe(pips[2])
			t.expect(rowButton(gui, "InkAK").NextSelectionDown).toBe(rowButton(gui, "InkSniper"))
			h.Binder:Destroy()
			gui:Destroy()
		end)

		t.it("Step runs ~3 s of frames through the intro, tab changes, a dive, an equip and a coin count without errors", function()
			local gui = clone()
			gui.Enabled = true -- shown: the coins count, the intro plays
			local h = harness(gui)
			h.Refresh()
			h.Binder:SetCurrency(2000, nil)
			h.Binder:PlayIntro()
			steps(h.Binder, 1)
			h.Binder:SetCategory("Utility")
			h.Binder:Select("InkRPG", nil)
			steps(h.Binder, 0.5)
			h.Binder:SetCategory("Primary")
			h.Binder:Select("InkSniper", nil)
			press(equipButton(gui))
			h.Binder:SetCurrency(1250, nil)
			h.Binder:Notice("Hello", "Good")
			steps(h.Binder, 1.75)
			local info = h.Binder:Inspect()
			t.expect(info.Item).toBe("InkSniper")
			t.expect(info.Kills).toBe("5 KILLS")
			t.expect(info.Preview.ItemId).toBe("InkSniper") -- dived and surfaced
			t.expect((h.Binder.Preview :: any).Viewport.ImageTransparency).toBe(0)
			t.expect(find(gui, "Screen.WeaponsFx.Stamp").Visible).toBe(false) -- EQUIPPED! came and went
			t.expect(h.Log.Equip).toEqual({ "InkSniper/Default" })
			task.wait(0.45) -- the intro's delayed surfacing runs while the clone is alive
			steps(h.Binder, 0.25)
			gui.Enabled = false
			h.Binder:Destroy()
			gui:Destroy()
		end)

		t.it("Destroy disconnects every button and leaves nothing behind (preview, notice, droplets, the template)", function()
			local source = template() :: ScreenGui
			local before = #source:GetDescendants()
			local gui = clone()
			gui.Enabled = true
			local h = harness(gui)
			h.Refresh()
			h.Binder:SetCurrency(2000, nil)
			h.Binder:SetCurrency(1500, nil) -- a count on its NumberValue
			h.Binder:SetCategory("Utility") -- a splash of droplets
			h.Binder:Notice("Hello", "Good")
			steps(h.Binder, 0.2)
			local previewFrame = (h.Binder.Preview :: any).Frame
			local stage = find(gui, "Screen.Stage")
			local fx = find(gui, "Screen.WeaponsFx")
			t.expect(previewFrame.Parent).never.toBeNil()
			t.expect(stage:FindFirstChild("LobbyNotice")).never.toBeNil()
			h.Binder:Destroy()
			task.wait() -- Destroying handlers run deferred
			t.expect(previewFrame.Parent).toBeNil()
			t.expect(stage:FindFirstChild("LobbyNotice")).toBeNil()
			local droplets = 0
			for _, child in fx:GetChildren() do
				if child.Name == "Droplet" then
					droplets += 1
				end
			end
			t.expect(droplets).toBe(0)
			-- no button reaches the controller (or the binder) any more
			press(find(gui, "Screen.BackBtn"))
			press(equipButton(gui))
			press(deep(find(gui, "Screen.Arsenal.Content.Loadouts"), "Pip3"))
			press(rowButton(gui, "InkRPG"))
			press(tabButton(gui, "Primary"))
			press(find(gui, "Screen.Currency.Coins.AddBtn"))
			t.expect(h.Log.Back).toBe(0)
			t.expect(#h.Log.Equip + #h.Log.Buy + #h.Log.SelectLoadout + #h.Log.Soon).toBe(0)
			t.expect(h.Binder:Inspect().Category).toBe("Utility")
			t.expect(h.Binder:Inspect().Item).toBe("InkGrenade")
			gui:Destroy()
			task.wait()
			-- the designer's template never got anything
			t.expect(#source:GetDescendants()).toBe(before)
			for _, descendant in source:GetDescendants() do
				if isRuntime(descendant) then
					t.fail("runtime instance in the template: " .. descendant:GetFullName())
				end
			end
		end)
	end)
end

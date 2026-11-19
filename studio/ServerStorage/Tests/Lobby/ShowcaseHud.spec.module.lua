--!strict
-- Lobby/ShowcaseHud (weapon showroom, 2026-10-08; stream C): the showroom's HUD GunPreviewScreen on detached,
-- script-free clones of the live template: its part contract (PLAN §6 + S16 header, S17 view tile, touch
-- buttons, all anchors 0.5), the shared StatsCard (the shop's numbers; tweening between items), the rarity header
-- from the skins, the kills chip (S18), the item tiles for bundles of any size, the actions it sends the room, and
-- the pure helpers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local ScreenPolicy = require(Controllers.UiScreens.ScreenPolicy)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local Common = require(Lobby.Common)
local StatsCard = require(Lobby.StatsCard)
local WeaponStats = require(Lobby.WeaponStats)
local GunPreviewScreen = require(Lobby.Screens.GunPreviewScreen)

local STATS: WeaponStats.Configs = { Weapons = WeaponConfig.Weapons :: any, Subs = SubWeaponConfig.Subs :: any, HeadMultiplier = nil, MaxInk = 100 }

-- Two made-up skins (the bundle's real ones may not exist yet): a Legendary and an Epic one.
local SKINS: { [string]: any } = {
	SpecAK = { ItemId = "InkAK", DisplayName = "Ink AK Spectre", Rarity = "Legendary" },
	SpecPistol = { ItemId = "InkPistol", DisplayName = "Bubblegum", Rarity = "Epic" },
	SpecSniper = { ItemId = "InkSniper", DisplayName = "Ink Sniper Frost", Rarity = "Rare" },
}

local function testBundle(count: number): BundleCatalog.Bundle
	local items = {
		{ ItemId = "InkAK", SkinId = "SpecAK" },
		{ ItemId = "InkPistol", SkinId = "SpecPistol" },
		{ ItemId = "InkSniper", SkinId = "SpecSniper" },
	}
	local list = {}
	for index = 1, count do
		table.insert(list, items[index])
	end
	local base = BundleCatalog.get("TestBundle") :: BundleCatalog.Bundle
	local copy = table.clone(base) :: any
	copy.Id = "SpecBundle"
	copy.Items = list
	return copy :: BundleCatalog.Bundle
end

local function templates(): Instance?
	return (ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui))
end

local function clone(): ScreenGui?
	local folder = templates()
	local template = if folder ~= nil then folder:FindFirstChild(Keys.UiScreens.GunPreviewScreen) else nil
	if template == nil or not template:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(template, nil, 44)
end

local function newHud(gui: ScreenGui, log: { string }, descriptions: boolean?)
	return GunPreviewScreen.new(gui, {
		Stats = STATS,
		Catalog = ItemCatalog.Items :: any,
		Skins = SKINS,
		WeaponInfo = if descriptions
			then function(itemId: string): any
				return { Description = "Tip for " .. itemId }
			end
			else nil,
	}, {
		SetItem = function(index: number)
			table.insert(log, "SetItem " .. index)
		end,
		CycleView = function()
			table.insert(log, "CycleView")
		end,
		Back = function()
			table.insert(log, "Back")
		end,
		Fire = function(on: boolean)
			table.insert(log, "Fire " .. tostring(on))
		end,
		Reload = function()
			table.insert(log, "Reload")
		end,
		Inspect = function()
			table.insert(log, "Inspect")
		end,
		Buy = function(): boolean
			table.insert(log, "Buy")
			return true
		end,
		Gift = function()
			table.insert(log, "Gift")
		end,
	})
end

local function values(itemId: string): { string }
	local list: { string } = {}
	for _, row in WeaponStats.rows(itemId, STATS) do
		table.insert(list, row.Value)
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("pure helpers", function()
		t.it("names: the skin's own part above the weapon's name; no skin: the weapon alone", function()
			t.expect({ GunPreviewScreen.titles("Ink AK", "Ink AK Koi") }).toEqual({ "KOI", "INK AK" })
			t.expect({ GunPreviewScreen.titles("Ink AK", "Bubblegum") }).toEqual({ "BUBBLEGUM", "INK AK" })
			t.expect({ GunPreviewScreen.titles("Ink AK", nil) }).toEqual({ "INK AK", "" })
			t.expect({ GunPreviewScreen.titles("Ink AK", "Ink AK") }).toEqual({ "INK AK", "INK AK" })
		end)

		t.it("kills: 0 KILLS, 1 KILL, 1.2K KILLS; nothing without counts (S18)", function()
			t.expect(GunPreviewScreen.killsText(0)).toBe("0 KILLS")
			t.expect(GunPreviewScreen.killsText(1)).toBe("1 KILL")
			t.expect(GunPreviewScreen.killsText(1234)).toBe("1.2K KILLS")
			t.expect(GunPreviewScreen.killsText(nil)).toBe("")
		end)

		t.it("lays the item tiles out as a row centred on the design's two tiles", function()
			t.expect(GunPreviewScreen.tileX(1, 2, 0.5, 0.2)).toBeCloseTo(0.4)
			t.expect(GunPreviewScreen.tileX(2, 2, 0.5, 0.2)).toBeCloseTo(0.6)
			t.expect(GunPreviewScreen.tileX(1, 1, 0.5, 0.2)).toBeCloseTo(0.5)
			t.expect(GunPreviewScreen.tileX(1, 3, 0.5, 0.2) + GunPreviewScreen.tileX(3, 3, 0.5, 0.2)).toBeCloseTo(1)
		end)

		t.it("counts numbers between texts keeping their words and decimals (StatsCard.lerpText)", function()
			t.expect(StatsCard.lerpText(nil, "30 | 180", 0.5)).toBe("15 | 90")
			t.expect(StatsCard.lerpText("10", "13.4", 0.5)).toBe("11.7")
			t.expect(StatsCard.lerpText(nil, "18 x8", 0.5)).toBe("9 x8") -- the pellet count stays
			t.expect(StatsCard.lerpText("Semi", "Auto", 0.1)).toBe("Auto")
			t.expect(StatsCard.lerpText("1", "507", 1)).toBe("507")
		end)

		t.it("is a menu screen without a fade (the room's TV transition covers it)", function()
			local rule = ScreenPolicy.rule(Keys.UiScreens.GunPreviewScreen)
			t.expect(rule.Layer).toBe("Menu")
			t.expect(rule.Transition).toBe("None")
			t.expect(ScreenPolicy.displayOrder(Keys.UiScreens.GunPreviewScreen)).toBe(44)
		end)
	end)

	local folder = templates()
	if folder == nil or folder:FindFirstChild(Keys.UiScreens.GunPreviewScreen) == nil then
		t.skip("the HUD's template (needs StarterGui.UI.GunPreviewScreen)", function() end)
		return
	end

	t.describe("template", function()
		t.it("has the HUD's parts, anchored 0.5, disabled; the touch buttons hidden", function()
			local template = (templates() :: Instance):FindFirstChild(Keys.UiScreens.GunPreviewScreen) :: ScreenGui
			t.expect(template.Enabled).toBe(false)
			for _, path in GunPreviewScreen.Parts do
				if Common.find(template, path) == nil then
					t.fail("missing " .. path)
				end
			end
			for _, item in template:GetDescendants() do
				if item:IsA("GuiObject") and item.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail("not anchored 0.5, 0.5: " .. item:GetFullName())
				end
			end
			t.expect((Common.find(template, "Screen.Touch") :: GuiObject).Visible).toBe(false)
		end)
	end)

	t.describe("binder (detached clone)", function()
		t.it("fills the header, the shared stats card and one tile per bundle item", function()
			local gui = clone() :: ScreenGui
			local log: { string } = {}
			local hud = newHud(gui, log, true)
			hud:Open({ Bundle = testBundle(2), Index = 1, View = "Shoulder", Kills = { InkAK = 12 } })
			local info = hud:Inspect()
			t.expect(info.Missing).toEqual({})
			t.expect(info.Title).toBe("SPECTRE")
			t.expect(info.TitleColor).toBe(Rarity.Tiers.Legendary.Color:ToHex())
			t.expect(info.Weapon).toBe("INK AK")
			t.expect(info.Stars).toBe(5)
			t.expect(info.Tier).toBe("LEGENDARY")
			t.expect(info.Chip).toBe("12 KILLS")
			t.expect(info.Description).toBe("Tip for InkAK")
			t.expect(info.Stats).toEqual(values("InkAK"))
			t.expect(#info.Spread).toBe(WeaponStats.ChartShots)
			t.expect(info.Tiles).toEqual({ "Item1Btn=InkAK/SpecAK", "Item2Btn=InkPistol/SpecPistol" })
			t.expect(info.Selected).toBe("Item1Btn")
			t.expect(info.ViewLabel).toBe("SHOULDER")
			hud:Destroy()
			gui:Destroy()
		end)

		t.it("switches items with tweened numbers, the new tile's look and the new skin's rarity", function()
			local gui = clone() :: ScreenGui
			local hud = newHud(gui, {}, false)
			hud:Open({ Bundle = testBundle(2), Index = 1, View = "Shoulder", Kills = { InkAK = 3 } })
			hud:SetState({ Index = 2 })
			t.expect(hud:Inspect().Animating).toBe(true)
			for _ = 1, 40 do
				hud:Step(1 / 30)
			end
			local info = hud:Inspect()
			t.expect(info.Animating).toBe(false)
			t.expect(info.Stats).toEqual(values("InkPistol"))
			t.expect(info.Selected).toBe("Item2Btn")
			t.expect(info.Title).toBe("BUBBLEGUM")
			t.expect(info.Weapon).toBe("INK PISTOL")
			t.expect(info.Stars).toBe(Rarity.Tiers.Epic.Stars)
			t.expect(info.TitleColor).toBe(Rarity.Tiers.Epic.Color:ToHex())
			t.expect(info.Chip).toBe("0 KILLS")
			t.expect(info.Description).toBeNil() -- no tip without a description
			hud:SetState({ View = "Item" })
			t.expect(hud:Inspect().ViewLabel).toBe("ITEM ONLY")
			hud:Destroy()
			gui:Destroy()
		end)

		t.it("lays out bundles of any size (tiles past the second are copies) and hides the chip without counts", function()
			local gui = clone() :: ScreenGui
			local hud = newHud(gui, {}, false)
			hud:Open({ Bundle = testBundle(3), Index = 3, View = "Front", Kills = nil })
			local info = hud:Inspect()
			t.expect(#info.Tiles).toBe(3)
			t.expect(info.Selected).toBe("Item3Btn")
			t.expect(info.Chip).toBeNil()
			local first = Common.find(gui, "Screen.Offer.Item1Btn") :: GuiObject
			local third = Common.find(gui, "Screen.Offer.Item3Btn") :: GuiObject
			t.expect(third:GetAttribute(Common.RuntimeAttribute)).toBe(true)
			local design1 = (Common.find((templates() :: Instance):FindFirstChild(Keys.UiScreens.GunPreviewScreen), "Screen.Offer.Item1Btn") :: GuiObject).Position.X.Scale
			local design2 = (Common.find((templates() :: Instance):FindFirstChild(Keys.UiScreens.GunPreviewScreen), "Screen.Offer.Item2Btn") :: GuiObject).Position.X.Scale
			t.expect(first.Position.X.Scale + third.Position.X.Scale).toBeCloseTo(design1 + design2)
			-- one item: the tile sits in the middle, the others hide
			hud:Open({ Bundle = testBundle(1), Index = 1, View = "Shoulder", Kills = {} })
			info = hud:Inspect()
			t.expect(#info.Tiles).toBe(1)
			t.expect(first.Position.X.Scale).toBeCloseTo((design1 + design2) / 2)
			hud:Destroy()
			gui:Destroy()
		end)

		t.it("sends the room its actions: tiles, the view tile, BACK, buy / gift; touch buttons only on touch", function()
			local gui = clone() :: ScreenGui
			local log: { string } = {}
			local hud = newHud(gui, log, false)
			hud:Open({ Bundle = testBundle(2), Index = 1, View = "Shoulder", Kills = {} })
			hud.Buttons:Sync({ PriceRobux = 160, OnSale = true, Owned = false, Purchasable = true }, true)
			UiFx.Activate(Common.find(gui, "Screen.Offer.Item1Btn") :: Instance) -- already shown: nothing
			UiFx.Activate(Common.find(gui, "Screen.Offer.Item2Btn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Offer.ViewBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Offer.GiftBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Offer.PriceBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.BackBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Touch.ReloadBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Touch.InspectBtn") :: Instance)
			t.expect(log).toEqual({ "SetItem 2", "CycleView", "Gift", "Buy", "Back", "Reload", "Inspect" })
			-- gamepad: the room's keys drive it (D-pad up is its View key): no HUD button takes the selection
			t.expect(hud:GetDefault()).toBeNil()
			for _, path in { "Offer.GiftBtn", "Offer.PriceBtn", "Offer.ViewBtn", "Offer.Item1Btn", "Offer.Item2Btn", "BackBtn", "Touch.FireBtn" } do
				t.expect((Common.find(gui, "Screen." .. path) :: GuiObject).Selectable).toBe(false)
			end
			t.expect(hud:Inspect().Touch).toBe(false)
			hud:SetDevice("Touch")
			t.expect(hud:Inspect().Touch).toBe(true)
			hud:SetDevice("Gamepad")
			t.expect(hud:Inspect().Touch).toBe(false)
			hud:Destroy()
			gui:Destroy()
		end)

		t.it("plays the intro to its end: everything back at rest, rows and stars visible", function()
			local gui = clone() :: ScreenGui
			local hud = newHud(gui, {}, true)
			local stats = Common.find(gui, "Screen.StatsCard") :: GuiObject
			local rest = stats.Position
			hud:Open({ Bundle = testBundle(2), Index = 1, View = "Shoulder", Kills = {} })
			hud:PlayIntro()
			for _ = 1, 60 do
				hud:Step(1 / 30)
			end
			hud:PlayOutro()
			hud:Destroy() -- puts every slid part back
			t.expect(stats.Position).toBe(rest)
			local value = Common.find(gui, "Screen.StatsCard.Panel.Stat1.Counter.Text") :: TextLabel
			t.expect(value.TextTransparency).toBe(0)
			gui:Destroy()
		end)

		t.it("never leaves anything in the HUD's template", function()
			local template = (templates() :: Instance):FindFirstChild(Keys.UiScreens.GunPreviewScreen) :: Instance
			for _, descendant in template:GetDescendants() do
				if descendant:GetAttribute(Common.RuntimeAttribute) ~= nil or descendant.Name == "LobbyIcon" then
					t.fail("runtime instance in the template: " .. descendant:GetFullName())
				end
			end
		end)
	end)
end

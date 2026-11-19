--!strict
-- Equip/EquipViewV3 (LoadoutSelect build, ls-binder, 2026-10-17; reference/loadout_select/PLAN.md, build/binder/CHANGES.md):
-- the user's Figma LoadoutSelect. Controllers.EquipController.EquipViewV3 (required directly) bound to a script-free, disabled,
-- non-Archivable copy of the V3 template (StarterGui.UI.Drafts.EquipScreen_V3, else StarterGui.UI.EquipScreen while its
-- Version is "LoadoutSelect"), driven by a manual clock and an EquipModel DRAFT state the way EquipController's
-- V3 mode drives it (plus a v1 state, as today's controller would). Checks the template contract, the dispatcher, the
-- user's rules (weapons first, then abilities; no Random tile; items not owned locked with their price and rarity name;
-- single-choice slots pass, SOON slots pass; the All-set time the controller deploys from; hint / Back at join only, the
-- screen's own SPAWN only with OwnSpawn = true (2026-10-18: the lobby's SPAWN deploys)), the motion records (flights, the rarity splat, drips, the melting heading, pass tags), the respawn fit, phones,
-- the close and Destroy's clean-up, and EquipMotion's LoadoutSelect curves. Names, counts, visibility and Scale values
-- only: no pixel sizes (the Studio viewport can be any size).
-- (2026-10-27, LoadoutSelect v2 build, ls2-specs; reference/loadout_select_v2/build/specs/CHANGES.md) retargeted for the
-- rollback: the parked Drafts.EquipScreen_V3 first (where the swap to LoadoutSelectNew puts it), bound by EquipViewV3
-- itself, so it runs before and after the swap.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Equip = Controllers.EquipController
local EquipModel = require(Equip.EquipModel)
local EquipMotion = require(Equip.EquipMotion)
local EquipView = require(Equip.EquipView)
local EquipViewV3 = require(Equip.EquipViewV3)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)

local DT = 1 / 60
local PHASE = 2.5 -- seconds of 1/60 steps between phases (every entrance, flight, turn and pass is shorter)
local HOST = "EquipViewV3Spec"
local RUNTIME = "EquipV3Runtime"
local LS = EquipMotion.LS

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_V3") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	local live = ui:FindFirstChild("EquipScreen")
	return if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "LoadoutSelect" then live else nil
end

-- the Figma Equip frame v2 (live before the swap, parked as Drafts.EquipScreen_V2 after it)
local function templateV2(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("EquipScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "EquipV2" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_V2") else nil
	return if parked ~= nil and parked:IsA("ScreenGui") then parked else nil
end

local function find(root: Instance?, path: string): Instance?
	local current = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

local function visible(object: Instance?): boolean
	return object ~= nil and object:IsA("GuiObject") and object.Visible
end

local function textOf(object: Instance?): string?
	if object == nil then
		return nil
	end
	local inner = object:FindFirstChild("Text", true)
	if inner ~= nil and inner:IsA("TextLabel") then
		return inner.Text
	end
	if object:IsA("TextLabel") then
		return object.Text
	end
	local label = object:FindFirstChildWhichIsA("TextLabel", true)
	return if label ~= nil then label.Text else nil
end

-- every part EquipViewV3 reads (CHANGES.md "Template contract")
local function contract(): { string }
	local paths = {}
	for _, part in {
		"FxBack", "FxFront", "Header.Pill", "Header.Label", "Heading.Weapons", "Heading.Abilities", "Arrows.Prev.Key.Label",
		"Arrows.Prev.Glyph", "Arrows.Next.Key.Label", "Arrows.Next.Glyph", "Stroke", "List", "SpawnBtn.Face", "SpawnBtn.Label",
		"Hint", "BackBtn.Pill", "BackBtn.Key.Label", "BackBtn.Label", "Toast.Label", "PassTag.Label",
		"Templates.Tile.Base", "Templates.Tile.Render", "Templates.Tile.Badge.Key", "Templates.Tile.Edge", "Templates.Tile.Check",
		"Templates.Tile.Lock", "Templates.Tile.Price.Coin", "Templates.Tile.Price.Amount", "Templates.Splat.Gloss", "Templates.Drip",
	} do
		table.insert(paths, "Screen.Board.Content." .. part)
	end
	for _, tier in EquipViewV3.TierOrder do
		table.insert(paths, "Screen.Board.Content.Templates.Tile.Names." .. tier .. ".Bar")
		table.insert(paths, "Screen.Board.Content.Templates.Tile.Names." .. tier .. ".Text.Text")
	end
	for _, row in { "Weapons", "Abilities" } do
		for i = 1, 3 do
			for _, part in { "Base", "Render", "Badge.Key", "Names.Common.Text.Text", "Names.Legendary.Sparkles", "Names.Epic.Text.Shine", "Soon.Label" } do
				table.insert(paths, "Screen.Board.Content.Slots." .. row .. ".Slot" .. i .. "." .. part)
			end
		end
	end
	return paths
end

-- the parts UiFx.Button binds (they must be GuiButtons)
local function buttons(): { string }
	local paths = { "Arrows.Prev", "Arrows.Next", "SpawnBtn", "BackBtn", "Templates.Tile" }
	for _, row in { "Weapons", "Abilities" } do
		for i = 1, 3 do
			table.insert(paths, "Slots." .. row .. ".Slot" .. i)
		end
	end
	return paths
end

local OWNED = {
	Primary = { "InkAK", "InkBurstRifle", "InkShotgun" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade", "InkRPG" },
	Special = { "TidalSlam", "InkTempest" },
}
local ALL = {
	Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade", "InkRPG" },
	Special = { "TidalSlam", "InkTempest" },
}
local PRICES = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 }

local function loadouts(): { any }
	local list = {}
	for i = 1, 4 do
		list[i] = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	end
	return list
end

-- the controller's V3 draft state (state.NoRandom: ls-flow's flag; harmless where EquipModel does not know it yet)
local function draft(all: any?): any
	local state = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = all or ALL, Prices = PRICES })
	state.NoRandom = true
	return state
end

type World = { Host: Folder, Gui: ScreenGui, Content: Frame, View: any, State: any, T: number, Destroyed: boolean, Calls: { string } }

local function withWorld(state: any, body: (World) -> ())
	local host = Instance.new("Folder")
	host.Name = HOST
	host.Archivable = false
	local world: any = { Host = host, T = 0, Destroyed = false, Calls = {}, State = state }
	local ok, err = pcall(function()
		local source = template()
		assert(source ~= nil, "no LoadoutSelect EquipScreen template (StarterGui.UI.EquipScreen Version LoadoutSelect, or Drafts.EquipScreen_V3)")
		local gui = ScreenCloner.CloneScreen(source :: ScreenGui, nil, 53)
		gui.Archivable = false
		gui.Enabled = false
		gui.Parent = host
		host.Parent = StarterGui
		world.Gui = gui
		world.Content = (gui :: any).Screen.Board.Content
		local function note(name: string): (any) -> ()
			return function(value: any)
				table.insert(world.Calls, name .. (if value ~= nil then " " .. tostring(value) else ""))
			end
		end
		world.View = EquipViewV3.new(gui, {
			Ink = Color3.fromRGB(255, 138, 20),
			OnPick = note("Pick"),
			OnSlot = note("Slot"),
			OnQuick = note("Quick"),
			OnSave = note("Save"),
			OnSpawn = note("Spawn"),
			OnBack = note("Back"),
			OnCategory = note("Category"),
		})
		body(world :: World)
	end)
	if world.View ~= nil and not world.Destroyed then
		pcall(function()
			world.View:Destroy()
		end)
	end
	pcall(function()
		host:Destroy()
	end)
	if not ok then
		error(err, 0)
	end
end

local function run(world: World, seconds: number)
	for _ = 1, math.ceil(seconds / DT) do
		world.T += DT
		world.View:Step(world.T, DT)
	end
end

local function open(world: World, mode: string)
	world.View:Open(world.State, { Mode = mode, Header = "Map: Spec Arena" }, world.T)
	run(world, PHASE)
end

-- a pick the way EquipController.onPick makes it in draft mode: the model first, then the view's motion
local function pick(world: World, itemId: string): (any, number?, number)
	local state = world.State
	local step = state.Step
	local k = nil
	for i, tile in EquipModel.dChoices(state, step) do
		if tile.Item == itemId then
			k = i
		end
	end
	assert(k ~= nil, itemId .. " is not a tile of step " .. step)
	local result = EquipModel.dPick(state, step, itemId)
	local at = world.T
	local readyAt = world.View:Picked(state, step, k :: number, result, at)
	return result, readyAt, at
end

-- the live tiles (Tile_<itemId>), in their order
local function tiles(world: World): { GuiObject }
	local list = {}
	for _, child in (world.Content :: any).List:GetChildren() do
		if string.match(child.Name, "^Tile_") ~= nil and child:GetAttribute(RUNTIME) == true then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("Index") or 0) < (b:GetAttribute("Index") or 0)
	end)
	return list
end

local function tile(world: World, itemId: string): GuiObject?
	for _, t in tiles(world) do
		if t.Name == "Tile_" .. itemId then
			return t
		end
	end
	return nil
end

local function shownTier(names: Instance?): string?
	for _, tier in EquipViewV3.TierOrder do
		if visible(find(names, tier)) then
			return tier
		end
	end
	return nil
end

local function slot(world: World, row: string, i: number): GuiObject
	return find(world.Content, "Slots." .. row .. ".Slot" .. i) :: GuiObject
end

local function passTags(world: World): { string }
	local texts = {}
	for _, child in (world.Content :: any).FxFront:GetChildren() do
		if string.match(child.Name, "^PassTag_") ~= nil and visible(child) then
			table.insert(texts, textOf(child) or "")
		end
	end
	return texts
end

local function close(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) < (eps or 1e-4)
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("Equip/EquipViewV3 (no LoadoutSelect template in this place)", function() end)
		return
	end
	t.afterEach(function()
		local left = StarterGui:FindFirstChild(HOST)
		while left ~= nil do
			left:Destroy()
			left = StarterGui:FindFirstChild(HOST)
		end
	end)

	t.describe("LoadoutSelect template", function()
		t.it("has every part of the contract, GuiButtons where UiFx binds, and the LoadoutSelect version mark", function()
			local gui = template() :: ScreenGui
			local missing = {}
			for _, path in contract() do
				if find(gui, path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(table.concat(missing, ", ")).toBe("")
			local notButtons = {}
			for _, path in buttons() do
				local part = find(gui, "Screen.Board.Content." .. path)
				if part == nil or not part:IsA("GuiButton") then
					table.insert(notButtons, path)
				end
			end
			t.expect(table.concat(notButtons, ", ")).toBe("")
			t.expect(gui:GetAttribute("Version")).toBe("LoadoutSelect")
			t.expect(gui.ResetOnSpawn).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.Enabled).toBe(false)
			-- no Random tile anywhere, no Save button, no cards (D13, D11)
			t.expect(find(gui, "Screen.Board.Content.SaveBtn")).toBeNil()
			t.expect(find(gui, "Screen.Board.QuickLoadouts")).toBeNil()
		end)

		t.it("centres every GuiObject (AnchorPoint 0.5, 0.5) on the 1920x1080 design, with the rows on x 960", function()
			local gui = template() :: ScreenGui
			local off, count = {}, 0
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") then
					count += 1
					if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
						table.insert(off, d:GetFullName())
					end
				end
				if d:GetAttribute(RUNTIME) ~= nil then
					table.insert(off, "runtime: " .. d:GetFullName())
				end
			end
			t.expect(count).toBeGreaterThan(300)
			t.expect(table.concat(off, ", ")).toBe("")
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			for _, name in { "Slots", "List", "Heading", "SpawnBtn" } do
				local part = find(gui, "Screen.Board.Content." .. name) :: GuiObject
				t.expect(close(part.Position.X.Scale, 0.5)).toBe(true) -- C1
			end
		end)

		t.it("carries a phone layout on the parts that move and hides the hint on phones", function()
			local gui = template() :: ScreenGui
			local noPhone = {}
			for _, name in { "Header", "Heading", "Arrows", "Slots", "List", "SpawnBtn", "BackBtn" } do
				local part = find(gui, "Screen.Board.Content." .. name)
				if part == nil or typeof(part:GetAttribute("TouchPosition")) ~= "UDim2" or typeof(part:GetAttribute("TouchSize")) ~= "UDim2" then
					table.insert(noPhone, name)
				end
			end
			t.expect(table.concat(noPhone, ", ")).toBe("")
			t.expect((find(gui, "Screen.Board.Content.Hint") :: Instance):GetAttribute("TouchHidden")).toBe(true)
			-- bigger slots and tiles on a phone (D20)
			local slots = find(gui, "Screen.Board.Content.Slots") :: GuiObject
			t.expect((slots:GetAttribute("TouchSize") :: UDim2).Y.Scale).toBeGreaterThan(slots.Size.Y.Scale)
		end)
	end)

	t.describe("EquipView dispatcher", function()
		t.it("binds LoadoutSelect with EquipViewV3, the Equip frame v2 with EquipViewV2, anything else with EquipViewV1", function()
			local v3 = template() :: ScreenGui
			t.expect(EquipView.designOf(v3)).toBe("V3")
			t.expect(EquipView.moduleFor(v3).Name).toBe("EquipViewV3")
			local v2 = templateV2()
			if v2 ~= nil then
				t.expect(EquipView.designOf(v2)).toBe("V2")
				t.expect(EquipView.moduleFor(v2).Name).toBe("EquipViewV2")
			end
			local drafts = StarterGui.UI:FindFirstChild("Drafts")
			local temp = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_Temp") else nil
			if temp ~= nil then
				t.expect(EquipView.designOf(temp)).toBe("V1")
			end
			t.expect(EquipView.designOf(nil)).toBe("V1")
			t.expect(EquipView.VersionV3).toBe("LoadoutSelect")
			t.expect(EquipView.RuntimeAttributeV3).toBe(EquipViewV3.RuntimeAttribute)
			withWorld(draft(), function(world)
				t.expect(world.View.Design).toBe("V3")
				t.expect(world.View:Inspect().Design).toBe("V3")
			end)
		end)
	end)

	t.describe("EquipViewV3 flows", function()
		t.it("opens on Weapons: every primary as a tile (never Random), keys 1-4, the ones not owned locked with price and rarity name", function()
			withWorld(draft(), function(world)
				open(world, "Join")
				local info = world.View:Inspect()
				t.expect(textOf(find(world.Content, "Header.Label"))).toBe("Map: Spec Arena")
				t.expect(info.Category).toBe("Weapons")
				t.expect(info.Heading).toBe("Weapons")
				t.expect(table.concat(info.Tiles, ",")).toBe("InkAK,InkBurstRifle,InkShotgun,InkSniper")
				t.expect(tile(world, "Random")).toBeNil()
				t.expect(table.concat(info.Keys, ",")).toBe("1,2,3,4")
				t.expect(table.concat(info.Locked, ",")).toBe("InkSniper")
				local sniper = tile(world, "InkSniper")
				t.expect(visible(find(sniper, "Lock"))).toBe(true)
				t.expect(visible(find(sniper, "Price"))).toBe(true)
				t.expect(textOf(find(sniper, "Price.Amount"))).toBe("3,000")
				-- names: short, in their rarity look; a locked item keeps its rarity name (D12)
				t.expect(textOf(find(tile(world, "InkAK"), "Names." .. EquipViewV3.rarityOf("InkAK")))).toBe("AK")
				t.expect(shownTier(find(tile(world, "InkBurstRifle"), "Names"))).toBe(EquipViewV3.rarityOf("InkBurstRifle"))
				t.expect(shownTier(find(sniper, "Names"))).toBe(EquipViewV3.rarityOf("InkSniper"))
				-- the item in the slot wears the check (C3)
				t.expect(info.Current).toBe("InkAK")
				t.expect(visible(find(tile(world, "InkAK"), "Check"))).toBe(true)
				t.expect(visible(find(tile(world, "InkBurstRifle"), "Check"))).toBe(false)
				-- one centred row, 142 design px apart
				local list = tiles(world)
				local first, last = list[1].Position.X.Scale, list[4].Position.X.Scale
				t.expect(close((first + last) / 2, 0.5)).toBe(true)
				local listWidth = ((world.Content :: any).List :: GuiObject).Size.X.Scale * 1920
				t.expect(close(last - first, 3 * LS.TileStepX / listWidth)).toBe(true)
				-- the slots: weapons 1-3 up, abilities waiting (Ability 1 + two SOON)
				t.expect(table.concat(info.Slots.Weapons, ",")).toBe("AK,Pistol,Grenade")
				t.expect(table.concat(info.Slots.Abilities, ",")).toBe(EquipViewV3.shortName("TidalSlam") .. ",Rain Cloud,Splash")
				t.expect(table.concat(info.SoonTags, ",")).toBe("2,3")
				t.expect(visible(slot(world, "Weapons", 1))).toBe(true)
				t.expect(visible(slot(world, "Abilities", 1))).toBe(false)
				t.expect(textOf(find(slot(world, "Abilities", 1), "Badge.Key"))).toBe("X")
				t.expect(textOf(find(slot(world, "Abilities", 2), "Badge.Key"))).toBe("Z")
				-- the stroke on slot 1
				t.expect(info.StrokeStep).toBe(1)
				t.expect(info.Stroke).toBe(true)
				local stroke = (world.Content :: any).Stroke :: GuiObject
				local slotsFrame = (world.Content :: any).Slots :: GuiObject
				local slot1 = slot(world, "Weapons", 1)
				local slot1X = slotsFrame.Position.X.Scale + (slot1.Position.X.Scale - 0.5) * slotsFrame.Size.X.Scale
				t.expect(close(stroke.Position.X.Scale, slot1X, 1e-3)).toBe(true)
			end)
		end)

		t.it("a pick flies to its slot, lands with a splat + drips in its rarity colour, passes the single-choice slot, glides on", function()
			withWorld(draft(), function(world)
				open(world, "Join")
				local result, readyAt = pick(world, "InkBurstRifle")
				t.expect(result.Ok).toBe(true)
				t.expect(table.concat(result.Skipped, ",")).toBe("2")
				t.expect(result.Next).toBe(3)
				t.expect(readyAt).toBeNil()
				run(world, 0.2)
				t.expect(world.View:Inspect().Flyers).toBe(1)
				run(world, 0.25) -- landed at 0.34 s
				local info = world.View:Inspect()
				t.expect(info.Flyers).toBe(0)
				t.expect(info.Splats).toBe(1)
				t.expect(info.Rings).toBe(1)
				t.expect(info.Drips).toBe(2)
				t.expect(info.Slots.Weapons[1]).toBe("Burst Rifle")
				t.expect(info.SlotTiers.Weapons1).toBe(EquipViewV3.rarityOf("InkBurstRifle"))
				local splat = (world.Content :: any).FxBack:FindFirstChild("EquipSplat") :: ImageLabel
				local tier = EquipViewV3.rarityOf("InkBurstRifle")
				t.expect(splat.ImageColor3).toBe((EquipViewV3.TierInk :: any)[tier]) -- D8 A
				run(world, 0.1) -- the Pistol slot passes (M6)
				t.expect(table.concat(passTags(world), ",")).toBe("ONLY ONE OWNED")
				run(world, PHASE)
				info = world.View:Inspect()
				t.expect(info.StrokeStep).toBe(3)
				t.expect(info.ListStep).toBe(3)
				t.expect(table.concat(info.Tiles, ",")).toBe("InkGrenade,InkRPG")
				t.expect(info.Category).toBe("Weapons")
				t.expect(info.Timers).toBe(0)
				t.expect(info.Splats + info.Drips + info.Rings + info.Tags).toBe(0)
			end)
		end)

		t.it("the last weapon turns the category: the heading melts, Abilities splats in, the stroke drops on Ability 1", function()
			withWorld(draft(), function(world)
				open(world, "Join")
				pick(world, "InkBurstRifle")
				run(world, PHASE)
				local result = pick(world, "InkRPG")
				t.expect(result.Next).toBe(4)
				run(world, 0.95)
				local info = world.View:Inspect()
				t.expect(info.Melts).toBe(1)
				t.expect(info.Heading).toBe("Abilities")
				t.expect(info.Category).toBe("Abilities")
				t.expect(info.Splats).toBeGreaterThanOrEqual(1) -- the team-ink splash (and the RPG's landing)
				run(world, PHASE)
				info = world.View:Inspect()
				t.expect(info.StrokeStep).toBe(4)
				t.expect(table.concat(info.Tiles, ",")).toBe("TidalSlam,InkTempest")
				t.expect(info.Current).toBe("TidalSlam")
				t.expect(info.Melts).toBe(0)
				for i = 1, 3 do
					t.expect(visible(slot(world, "Weapons", i))).toBe(false)
					t.expect(visible(slot(world, "Abilities", i))).toBe(true)
				end
				t.expect(info.Slots.Weapons[3]).toBe("RPG")
			end)
		end)

		t.it("the last ability passes Abilities 2-3 as SOON and returns the All-set time; all set dims the list", function()
			withWorld(draft(), function(world)
				open(world, "Join")
				pick(world, "InkBurstRifle")
				run(world, PHASE)
				pick(world, "InkRPG")
				run(world, PHASE)
				local result, readyAt, at = pick(world, "InkTempest")
				t.expect(result.Next).toBeNil()
				t.expect(world.State.Phase).toBe("Ready")
				t.expect(readyAt).never.toBeNil()
				-- flight 0.34 + 0.14 + two SOON passes 0.32 + 0.05 (the mock-up's beat; the controller deploys 0.6 s later)
				t.expect((readyAt :: number) - at).toBeCloseTo(LS.FlyDelay + LS.Fly + LS.AdvanceAt + 2 * LS.PassStagger + LS.ReadyAfter, 1e-6)
				run(world, (readyAt :: number) - at - 0.05)
				t.expect(table.concat(passTags(world), ",")).toBe("SOON,SOON")
				t.expect(world.View:Inspect().Ready).toBe(false)
				run(world, 0.1)
				local info = world.View:Inspect()
				t.expect(info.Ready).toBe(true)
				run(world, PHASE)
				info = world.View:Inspect()
				t.expect(info.Stroke).toBe(false)
				t.expect(info.Slots.Abilities[1]).toBe(EquipViewV3.shortName("InkTempest"))
				local tempest = tile(world, "InkTempest")
				local slam = tile(world, "TidalSlam")
				t.expect(visible(find(tempest, "Check"))).toBe(true)
				t.expect(((find(slam, "Render") :: ImageLabel).ImageColor3.R)).toBeLessThan(0.7) -- dimmed (M10)
				t.expect(((find(tempest, "Render") :: ImageLabel).ImageColor3.R)).toBe(1)
				t.expect(info.Timers).toBe(0)
			end)
		end)

		t.it("a hand switch (Went) turns back to Weapons; Category shows a row with no stroke and no list", function()
			withWorld(draft(), function(world)
				open(world, "Respawn")
				EquipModel.go(world.State, 4)
				world.View:Went(world.State, 1, world.T)
				run(world, PHASE)
				t.expect(world.View:Inspect().Category).toBe("Abilities")
				t.expect(world.View:Inspect().StrokeStep).toBe(4)
				EquipModel.go(world.State, 2)
				world.View:Went(world.State, 4, world.T)
				run(world, PHASE)
				local info = world.View:Inspect()
				t.expect(info.Category).toBe("Weapons")
				t.expect(info.StrokeStep).toBe(2)
				t.expect(table.concat(info.Tiles, ",")).toBe("InkPistol") -- a one-item list still opens (PLAN §5.3)
				world.View:Category(world.State, 2, world.T)
				run(world, PHASE)
				info = world.View:Inspect()
				t.expect(info.Category).toBe("Abilities")
				t.expect(info.Stroke).toBe(false)
				t.expect(#info.Tiles).toBe(0)
				t.expect(table.concat(info.SoonTags, ",")).toBe("2,3")
			end)
		end)

		t.it("join shows the hint and Back, not its own SPAWN (the lobby's deploys); respawn hides them; the buttons call the controller", function()
			withWorld(draft(), function(world)
				open(world, "Join")
				local info = world.View:Inspect()
				t.expect(info.Spawn).toBe(false) -- (2026-10-18, user) the lobby's own SPAWN / F deploys
				t.expect(info.Back).toBe(true)
				t.expect(info.Hint).toBe(true)
				t.expect((find(world.Content, "Arrows.Prev") :: GuiObject).Visible).toBe(false) -- (2026-10-18) arrows hidden
				t.expect((find(world.Content, "Arrows.Next") :: GuiObject).Visible).toBe(false)
				UiFx.Activate(find(world.Content, "BackBtn") :: Instance)
				UiFx.Activate(slot(world, "Weapons", 3))
				-- a tile: the controller's own index; a locked one: the toast, no call
				local k = 0
				for i, entry in EquipModel.dChoices(world.State, 1) do
					if entry.Item == "InkShotgun" then
						k = i
					end
				end
				UiFx.Activate(tile(world, "InkShotgun") :: Instance)
				UiFx.Activate(tile(world, "InkSniper") :: Instance)
				run(world, 0.2)
				t.expect(table.concat(world.Calls, ",")).toBe("Back,Slot 3,Pick " .. k)
				t.expect(world.View:Inspect().Toast).toBe("Sniper is locked: buy it in the Weapons screen for 3,000 coins")
				-- a SOON slot shakes and tells why
				world.View:Category(world.State, 2, world.T)
				run(world, PHASE)
				UiFx.Activate(slot(world, "Abilities", 2))
				run(world, 0.1)
				t.expect(world.View:Inspect().Toast).toBe("Ability 2 is coming soon")
				t.expect(#world.Calls).toBe(3)
				world.View:Close(world.T)
				run(world, PHASE)
				open(world, "Respawn")
				info = world.View:Inspect()
				t.expect(info.Spawn).toBe(false)
				t.expect(info.Back).toBe(false)
				t.expect(info.Hint).toBe(false)
				t.expect(info.Mode).toBe("Respawn")
			end)
		end)

		t.it("a blank-start join (2026-10-23) draws empty slots and checks no tile; picks fill them; Incomplete says what to pick", function()
			local state = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = ALL, Prices = PRICES, NoRandom = true, Blank = true } :: any)
			withWorld(state, function(world)
				open(world, "Join")
				local info = world.View:Inspect()
				t.expect(table.concat(info.Slots.Weapons, ",")).toBe(",,")
				t.expect(table.concat(info.Slots.Abilities, ",")).toBe(",Rain Cloud,Splash")
				local checked = 0
				for _, one in tiles(world) do
					if visible(find(one, "Check")) then
						checked += 1
					end
				end
				t.expect(checked).toBe(0)
				t.expect((find(slot(world, "Weapons", 1), "Render") :: ImageLabel).Image).toBe("")
				world.View:Incomplete(world.State, 1, world.T)
				run(world, 0.1)
				t.expect(world.View:Inspect().Toast).toBe("Pick your primary first")
				pick(world, "InkBurstRifle")
				run(world, PHASE)
				info = world.View:Inspect()
				t.expect(table.concat(info.Slots.Weapons, ",")).toBe("Burst Rifle,Pistol,") -- the Pistol passed; Utility still empty
				t.expect(world.State.Step).toBe(3)
				pick(world, "InkRPG")
				run(world, PHASE)
				t.expect(world.View:Inspect().Slots.Abilities[1]).toBe("")
				local _, readyAt = pick(world, "TidalSlam")
				t.expect(readyAt).never.toBeNil()
				run(world, PHASE)
				t.expect(world.View:Inspect().Slots.Abilities[1]).toBe(EquipViewV3.shortName("TidalSlam"))
				t.expect(world.State.Phase).toBe("Ready")
			end)
		end)

		t.it("ShowArrows = true brings the Q / E arrows back; they switch category (the stand-by switch, 2026-10-18)", function()
			withWorld(draft(), function(world)
				world.Gui:SetAttribute("ShowArrows", true)
				open(world, "Join")
				t.expect((find(world.Content, "Arrows.Prev") :: GuiObject).Visible).toBe(true)
				t.expect((find(world.Content, "Arrows.Next") :: GuiObject).Visible).toBe(true)
				UiFx.Activate(find(world.Content, "Arrows.Next") :: Instance)
				UiFx.Activate(find(world.Content, "Arrows.Prev") :: Instance) -- already on Weapons: a shake, no call
				run(world, 0.2)
				t.expect(table.concat(world.Calls, ",")).toBe("Category 2")
			end)
		end)

		t.it("OwnSpawn = true on the gui brings the screen's own SPAWN back at join (the stand-by switch, 2026-10-18)", function()
			withWorld(draft(), function(world)
				world.Gui:SetAttribute("OwnSpawn", true)
				open(world, "Join")
				t.expect(world.View:Inspect().Spawn).toBe(true)
				UiFx.Activate(find(world.Content, "SpawnBtn") :: Instance)
				run(world, 0.2)
				t.expect(table.concat(world.Calls, ",")).toBe("Spawn")
				world.View:Close(world.T)
				run(world, PHASE)
				open(world, "Respawn")
				t.expect(world.View:Inspect().Spawn).toBe(false)
			end)
		end)

		t.it("a v1 state (today's controller) draws too: owned tiles only, no Random, OnPick gets the controller's index", function()
			local v1 = EquipModel.new({ Loadouts = loadouts(), Selected = 1, Choices = OWNED })
			withWorld(v1, function(world)
				open(world, "Respawn")
				local info = world.View:Inspect()
				t.expect(table.concat(info.Tiles, ",")).toBe("InkAK,InkBurstRifle,InkShotgun")
				t.expect(#info.Locked).toBe(0)
				local k = table.find(EquipModel.choices(v1, 1), "InkBurstRifle")
				UiFx.Activate(tile(world, "InkBurstRifle") :: Instance)
				t.expect(table.concat(world.Calls, ",")).toBe("Pick " .. tostring(k))
				local result = EquipModel.pick(v1, 1, "InkBurstRifle")
				t.expect(world.View:Picked(v1, 1, k :: number, result, world.T)).toBeNil()
				run(world, PHASE)
				t.expect(world.View:Inspect().Slots.Weapons[1]).toBe("Burst Rifle")
			end)
		end)

		t.it("respawn fit (D9): a list with a 2nd row scales the content x0.86 after a death; the join stays full size", function()
			local all = table.clone(ALL)
			all.Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "SpecFakeGunA", "SpecFakeGunB" }
			withWorld(draft(all), function(world)
				open(world, "Respawn")
				local info = world.View:Inspect()
				t.expect(#info.Tiles).toBe(6)
				t.expect(info.FitTarget).toBe(LS.Fit)
				t.expect(info.Fit).toBeCloseTo(LS.Fit, 0.01)
				local content = world.Content :: GuiObject
				t.expect(content.Size.X.Scale).toBeCloseTo(LS.Fit, 0.01)
				-- the 6th tile starts the 2nd row, centred alone
				local sixth = tiles(world)[6]
				t.expect(close(sixth.Position.X.Scale, 0.5)).toBe(true)
				t.expect(sixth.Position.Y.Scale).toBeGreaterThan(tiles(world)[1].Position.Y.Scale)
				world.View:Close(world.T)
				run(world, PHASE)
				open(world, "Join")
				t.expect(world.View:Inspect().FitTarget).toBe(1)
				t.expect(content.Size.X.Scale).toBeCloseTo(1, 0.01)
			end)
		end)

		t.it("phones: the parts take their Touch layout, the hint hides, the stroke follows the bigger slot; back on a big screen", function()
			withWorld(draft(), function(world)
				open(world, "Join")
				local slots = (world.Content :: any).Slots :: GuiObject
				local desktop = slots.Position
				world.View.ForcePhone = true
				world.View:_layout(true)
				run(world, 0.2)
				t.expect(world.View:Inspect().Phone).toBe(true)
				t.expect(slots.Position).toBe(slots:GetAttribute("TouchPosition"))
				t.expect(world.View:Inspect().Hint).toBe(false)
				local stroke = (world.Content :: any).Stroke :: GuiObject
				t.expect(stroke.Size.Y.Scale).toBeCloseTo(slots.Size.Y.Scale, 0.002)
				world.View.ForcePhone = false
				world.View:_layout(true)
				run(world, 0.2)
				t.expect(slots.Position).toBe(desktop)
				t.expect(world.View:Inspect().Hint).toBe(true)
			end)
		end)

		t.it("closes every part and leaves no runtime instance behind on Destroy", function()
			withWorld(draft(), function(world)
				open(world, "Join")
				pick(world, "InkBurstRifle")
				run(world, 0.4)
				world.View:Close(world.T)
				run(world, PHASE)
				local shown = {}
				for _, name in { "Header", "Heading", "Arrows.Prev", "Arrows.Next", "Stroke", "SpawnBtn", "BackBtn", "Hint" } do
					if visible(find(world.Content, name)) then
						table.insert(shown, name)
					end
				end
				for _, row in { "Weapons", "Abilities" } do
					for i = 1, 3 do
						if visible(slot(world, row, i)) then
							table.insert(shown, row .. i)
						end
					end
				end
				t.expect(table.concat(shown, ", ")).toBe("")
				t.expect(#tiles(world)).toBe(0)
				local info = world.View:Inspect()
				t.expect(info.Open).toBe(false)
				t.expect(info.Dying).toBe(0)
				t.expect(info.Timers).toBe(0)
				world.View:Destroy()
				world.Destroyed = true
				local left = {}
				for _, d in world.Gui:GetDescendants() do
					if d:GetAttribute(RUNTIME) == true or d.Name == "EquipInk" then
						table.insert(left, d:GetFullName())
					end
				end
				t.expect(table.concat(left, ", ")).toBe("")
				t.expect(table.concat(world.Calls, ",")).toBe("") -- nothing was clicked
			end)
		end)

		t.it("names wear ItemRarity's tier (today's tiers until it exists)", function()
			local config = ReplicatedStorage.Shared.Config
			local module = config:FindFirstChild("ItemRarity")
			local ItemRarity = if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkGrenade", "InkRPG", "TidalSlam", "InkTempest" } do
				local want = if ItemRarity ~= nil then ItemRarity.of(id) else (EquipViewV3.Tiers :: any)[id]
				t.expect(EquipViewV3.rarityOf(id)).toBe(want)
			end
			t.expect(EquipViewV3.rarityOf(nil)).toBe("Common")
			t.expect(EquipViewV3.shortName("InkBurstRifle")).toBe("Burst Rifle")
		end)
	end)

	t.describe("EquipMotion (LoadoutSelect)", function()
		t.it("the stroke's spring settles on its target with a small overshoot, stretching with its speed", function()
			local x, v, peak = 0, 0, 0
			for _ = 1, 60 do
				x, v = EquipMotion.spring(x, v, 146, 1 / 60)
				peak = math.max(peak, x)
			end
			t.expect(x).toBeCloseTo(146, 0.5)
			t.expect(peak).toBeGreaterThan(146) -- a small overshoot (k 420, c 30)
			t.expect(peak).toBeLessThan(146 * 1.15)
			local sx, sy = EquipMotion.stretch(0)
			t.expect(sx).toBe(1)
			t.expect(sy).toBe(1)
			sx, sy = EquipMotion.stretch(1e6)
			t.expect(sx).toBeCloseTo(1 + LS.StretchX, 1e-6)
			t.expect(sy).toBeCloseTo(1 - LS.StretchY, 1e-6)
		end)

		t.it("drips grow, pinch, fall; splats land, hold and dry; the melt and pass tags end on time", function()
			t.expect(EquipMotion.drip(-0.01, 30, 13)).toBeNil()
			t.expect((EquipMotion.drip(LS.DripGrow, 30, 13) :: any).Height).toBeCloseTo(30, 0.01)
			t.expect((EquipMotion.drip(LS.DripGrow + LS.DripPinch + 0.3, 30, 13) :: any).Y).toBeGreaterThan(30)
			t.expect(EquipMotion.drip(EquipMotion.dripEnd(), 30, 13)).toBeNil()
			t.expect((EquipMotion.splat(LS.SplatHold, LS.SplatHold) :: any).Alpha).toBeCloseTo(1, 0.01)
			t.expect(EquipMotion.splat(LS.SplatHold + LS.SplatDry, LS.SplatHold)).toBeNil()
			t.expect((EquipMotion.melt(LS.Melt / 2) :: any).ScaleY).toBeGreaterThan(1)
			t.expect(EquipMotion.melt(LS.Melt)).toBeNil()
			local alpha = EquipMotion.tag(LS.Tag / 2)
			t.expect(alpha).toBe(1)
			t.expect((EquipMotion.tag(LS.Tag))).toBe(0)
			t.expect(EquipMotion.shake(LS.Shake)).toBe(0)
		end)

		t.it("the list: 5 a row, each row centred; rarity looks: Rare breathes, Epic / Legendary shine, Legendary sparkles", function()
			local x1 = EquipMotion.cell(1, 3)
			local x3 = EquipMotion.cell(3, 3)
			t.expect(x1 + x3).toBeCloseTo(0, 1e-9)
			local x6, y6 = EquipMotion.cell(6, 6)
			t.expect(x6).toBe(0)
			t.expect(y6).toBe(LS.TileStepY)
			t.expect(EquipMotion.rows(5)).toBe(1)
			t.expect(EquipMotion.rows(6)).toBe(2)
			t.expect(EquipMotion.barAlpha(1, 1.234)).toBe(1)
			t.expect(EquipMotion.barAlpha(3, 1.234)).toBeLessThanOrEqual(1)
			t.expect(EquipMotion.barAlpha(3, 1.234)).toBeGreaterThanOrEqual(LS.BarLow)
			t.expect(EquipMotion.shine(3, 0.1)).toBeNil()
			t.expect(EquipMotion.shine(4, 0.1)).never.toBeNil()
			t.expect(EquipMotion.shine(4, LS.EpicEvery - 0.1)).toBeNil()
			t.expect(EquipMotion.shine(5, LS.LegendaryEvery + 0.1)).never.toBeNil()
			local v = EquipMotion.sparkle(0.3, 1)
			t.expect(v).toBeGreaterThan(0)
		end)
	end)
end

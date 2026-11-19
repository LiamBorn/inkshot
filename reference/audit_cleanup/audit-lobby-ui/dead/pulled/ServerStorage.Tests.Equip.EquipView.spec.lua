--!strict
-- Equip/EquipView (equip frame build, 2026-10-13; reference/equip_frame/PLAN.md §4 §6, build/CHANGES.md "Template
-- contract"): Controllers.EquipController.EquipViewV1 bound to a script-free, disabled, non-Archivable copy of the
-- EquipScreen template (since the v2 swap, 2026-10-14, the ROLLBACK design: StarterGui.UI.Drafts.EquipScreen_Temp, else
-- StarterGui.UI.EquipScreen while it is not the v2 one, else StarterGui.UI.Drafts.EquipScreen) inside a non-Archivable
-- folder in StarterGui, driven by a manual clock (Open / Step / Picked / Quick / Close). It checks the template
-- contract, the names on every tile, slot and quick-loadout card (the user's "all weapons have names next to them"),
-- the PRIMARY -> UTILITY -> ABILITY -> READY steps (SECONDARY with one owned is passed), a quick loadout's flip, the
-- close and Destroy's clean-up. Names, counts, visibility and phases only: no pixel sizes or positions (the layout
-- follows the screen size, and the Studio viewport can be phone-sized). Same loadouts / owned items as EquipCore.
-- (2026-10-27, LoadoutSelect v2, ls2-flow: reference/loadout_select_v2/build/CONTRACT.md) "EquipView dispatcher": the
-- dispatcher (Controllers.EquipController.EquipView) on bare stand-in screens (never parented) and on the real templates,
-- before and after the lead's swap: Version "LoadoutSelectNew" or Screen.Board.Content.Templates.Card.Sel -> EquipViewV4,
-- V3 / V2 / V1 as before, a Version attribute winning over the parts, and EquipView.new binding a V4 copy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Equip = Controllers.EquipController
local EquipModel = require(Equip.EquipModel)
local EquipView = require(Equip.EquipViewV1) -- (2026-10-14) the v1 binder; EquipView is the dispatcher now
local Dispatcher = require(Equip.EquipView) -- (2026-10-27) the dispatcher's own cases
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)

local DT = 1 / 60
local PHASE = 2 -- seconds of 1/60 steps between phases (every entrance, row, flight, flip and dry is far shorter)
local HOST = "EquipViewSpec"

-- the names the user asked for; the other items' names come from the catalog
local NAMES: { [string]: string } = {
	Random = "Random",
	InkAK = "Ink AK",
	InkBurstRifle = "Ink Burst Rifle",
	InkShotgun = "Ink Shotgun",
	InkSniper = "Ink Sniper",
}

local function nameOf(itemId: string): string
	local known = NAMES[itemId]
	if known ~= nil then
		return known
	end
	local item = (ItemCatalog.Items :: any)[itemId]
	return if type(item) == "table" and type(item.DisplayName) == "string" then item.DisplayName else "?" .. itemId
end

local function loadouts(): { any }
	return {
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Primary = "InkAK_Koi" } },
		{ Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = {} },
		{ Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkRPG", Special = "InkTempest", Skins = {} },
		{ Primary = "InkShotgun", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
	}
end

local CHOICES = {
	Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade", "InkRPG" },
	Special = { "TidalSlam", "InkTempest" },
}

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local drafts = ui:FindFirstChild("Drafts")
	-- (2026-10-14, Equip frame v2) the parked v1 template first; the live one only while it is not the v2 design
	local parked = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_Temp") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	local live = ui:FindFirstChild("EquipScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") ~= "EquipV2" then
		return live
	end
	local draft = if drafts ~= nil then drafts:FindFirstChild("EquipScreen") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	return nil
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

-- CHANGES.md "Template contract", one path per part EquipView reads
local function contract(): { string }
	local paths = {
		"Screen.Backdrop",
		"Screen.Board.Header.Label",
		"Screen.Board.Outline",
		"Screen.Board.Description",
		"Screen.Board.SpawnBtn",
		"Screen.Board.BackBtn",
		"Screen.Looks.CardSelected",
	}
	for _, part in { "Title", "PrevKey", "NextKey", "PrevArrow", "NextArrow" } do
		table.insert(paths, "Screen.Board.Category." .. part)
	end
	for _, part in { "Render", "Icon", "Check", "Glow", "Outline", "ItemName" } do
		table.insert(paths, "Screen.Board.Choices.Tile.Face." .. part)
	end
	for _, part in { "Title", "Keycap", "Hint" } do
		table.insert(paths, "Screen.Board.QuickLoadouts." .. part)
	end
	for i = 1, 4 do
		for _, part in { "Face.Render", "Face.Icon", "Face.Check", "Face.Glow", "Face.Outline", "Caption", "ItemName" } do
			table.insert(paths, "Screen.Board.Slot" .. i .. "." .. part)
		end
		for _, part in { "Number", "Primary", "Secondary", "Utility", "Ability", "ItemName", "Saved", "Check", "Glow", "Outline" } do
			table.insert(paths, "Screen.Board.QuickLoadouts.Loadout" .. i .. ".Face." .. part)
		end
	end
	return paths
end

-- the parts UiFx.Button binds (they must be GuiButtons)
local function buttons(): { string }
	local paths = { "Screen.Board.Choices.Tile.Face", "Screen.Board.SpawnBtn", "Screen.Board.BackBtn" }
	for i = 1, 4 do
		table.insert(paths, "Screen.Board.Slot" .. i .. ".Face")
		table.insert(paths, "Screen.Board.QuickLoadouts.Loadout" .. i .. ".Face")
	end
	return paths
end

-- a designer label: a Frame holding "Text" (+ "Shadow"), or a TextLabel
local function textOf(holder: Instance?): string?
	if holder == nil then
		return nil
	end
	if holder:IsA("TextLabel") then
		return holder.Text
	end
	local text = holder:FindFirstChild("Text")
	return if text ~= nil and text:IsA("TextLabel") then text.Text else nil
end

local function shadowOf(holder: Instance?): string?
	local shadow = if holder ~= nil then holder:FindFirstChild("Shadow") else nil
	return if shadow ~= nil and shadow:IsA("TextLabel") then shadow.Text else nil
end

local function visible(object: Instance?): boolean
	return object ~= nil and object:IsA("GuiObject") and object.Visible
end

type World = {
	Host: Folder,
	Gui: ScreenGui,
	Board: Frame,
	View: any,
	State: EquipModel.State,
	T: number,
	Destroyed: boolean,
}

-- builds the copy + view, runs `body`, and always takes everything away again (also when an expectation fails)
local function withWorld(selected: number?, body: (World) -> ())
	local host = Instance.new("Folder")
	host.Name = HOST
	host.Archivable = false
	local world: any = { Host = host, T = 0, Destroyed = false }
	local ok, err = pcall(function()
		local source = template()
		assert(source ~= nil, "no EquipScreen template in StarterGui.UI (or its Drafts)")
		local gui = ScreenCloner.CloneScreen(source :: ScreenGui, nil, 53)
		gui.Archivable = false
		gui.Enabled = false
		gui.Parent = host
		host.Parent = StarterGui
		world.Gui = gui
		world.Board = (gui :: any).Screen.Board
		world.State = EquipModel.new({ Loadouts = loadouts(), Selected = selected or 1, Choices = CHOICES })
		world.View = EquipView.new(gui, { Ink = Color3.fromRGB(255, 138, 20) })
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

-- `seconds` of 1/60 frames on the manual clock; `each(t)` after every frame
local function run(world: World, seconds: number, each: ((t: number) -> ())?)
	for _ = 1, math.ceil(seconds / DT) do
		world.T += DT
		world.View:Step(world.T, DT)
		if each ~= nil then
			each(world.T)
		end
	end
end

local function open(world: World, mode: string, header: string)
	world.View:Open(world.State, { Mode = mode, Header = header }, world.T)
	run(world, PHASE)
end

-- a pick the way EquipController.onPick makes it: the model first, then the view's motion
local function pick(world: World, itemId: string): EquipModel.PickResult
	local state = world.State
	local step = state.Step
	local k = table.find(EquipModel.choices(state, step), itemId)
	assert(k ~= nil, itemId .. " is not a choice of step " .. step)
	local result = EquipModel.pick(state, step, itemId)
	world.View:Picked(state, step, k :: number, result, world.T)
	return result
end

-- the live tile copies under Choices (Tile1..TileN), in order; the hidden prototype "Tile" is not one
local function tiles(world: World): { Instance }
	local list = {}
	for _, child in (world.Board :: any).Choices:GetChildren() do
		if string.match(child.Name, "^Tile%d+$") ~= nil then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return (tonumber(string.sub(a.Name, 5)) :: number) < (tonumber(string.sub(b.Name, 5)) :: number)
	end)
	return list
end

local function tileNames(world: World): { string }
	local names = {}
	for _, tile in tiles(world) do
		table.insert(names, textOf(find(tile, "Face.ItemName")) or "<none>")
	end
	return names
end

local function slotName(world: World, i: number): string?
	return textOf(find(world.Board, "Slot" .. i .. ".ItemName"))
end

local function title(world: World): string?
	return textOf(find(world.Board, "Category.Title"))
end

local function checkedCards(world: World): { number }
	local list = {}
	for i = 1, 4 do
		if visible(find(world.Board, "QuickLoadouts.Loadout" .. i .. ".Face.Check")) then
			table.insert(list, i)
		end
	end
	return list
end

local function hasTag(world: World, text: string): boolean
	local layer = world.Board:FindFirstChild("EquipInk")
	if layer == nil then
		return false
	end
	for _, d in layer:GetDescendants() do
		if d.Name == "EquipTag" and d:IsA("TextLabel") and d.Text == text then
			return true
		end
	end
	return false
end

-- (2026-10-27) a bare stand-in screen for the dispatcher (never parented): the Version attribute and empty Frames on
-- `paths` (e.g. "Screen.Board.Content.Templates.Card.Sel")
local function standIn(version: string?, paths: { string }): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "EquipScreen"
	gui.Archivable = false
	if version ~= nil then
		gui:SetAttribute("Version", version)
	end
	for _, path in paths do
		local parent: Instance = gui
		for part in string.gmatch(path, "[^%.]+") do
			local child = parent:FindFirstChild(part)
			if child == nil then
				local frame = Instance.new("Frame")
				frame.Name = part
				frame.Parent = parent
				child = frame
			end
			parent = child :: Instance
		end
	end
	return gui
end

-- (2026-10-27) the design each template Version stands for
local DESIGN_OF_VERSION: { [string]: string } = {
	GameLoadout = "V5", -- (2026-11-08)
	LoadoutSelectNew = "V4",
	LoadoutSelect = "V3",
	EquipV2 = "V2",
}

return function(t: TestKit.Context)
	t.describe("EquipScreen template", function()
		t.it("has every part of the template contract, with GuiButtons where UiFx binds", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			local missing = {}
			for _, path in contract() do
				if find(gui, path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(table.concat(missing, ", ")).toBe("")
			local notButtons = {}
			for _, path in buttons() do
				local part = find(gui, path)
				if part == nil or not part:IsA("GuiButton") then
					table.insert(notButtons, path)
				end
			end
			t.expect(table.concat(notButtons, ", ")).toBe("")
		end)

		t.it("centres every GuiObject (AnchorPoint 0.5, 0.5) and carries the 1920x1080 design size", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			local off = {}
			local count = 0
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") then
					count += 1
					if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
						table.insert(off, d:GetFullName())
					end
				end
			end
			t.expect(count).toBeGreaterThan(100)
			t.expect(table.concat(off, ", ")).toBe("")
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
		end)

		t.it("keeps the Choices.Tile prototype hidden (the view shows copies)", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			local proto = find(gui, "Screen.Board.Choices.Tile")
			t.expect(proto ~= nil and proto:IsA("GuiObject")).toBe(true)
			t.expect((proto :: GuiObject).Visible).toBe(false)
			withWorld(1, function(world)
				open(world, "Respawn", "CHOOSE YOUR LOADOUT")
				t.expect(visible(find(world.Board, "Choices.Tile"))).toBe(false)
				t.expect(#tiles(world)).toBe(5)
			end)
		end)
	end)

	t.describe("EquipView names", function()
		t.it("names every choice tile after its item (Random for the dice)", function()
			withWorld(1, function(world)
				open(world, "Respawn", "CHOOSE YOUR LOADOUT")
				t.expect(tileNames(world)).toEqual({ "Random", "Ink AK", "Ink Burst Rifle", "Ink Shotgun", "Ink Sniper" })
				for _, tile in tiles(world) do
					local holder = find(tile, "Face.ItemName")
					t.expect(visible(holder)).toBe(true)
					t.expect(shadowOf(holder)).toBe(textOf(holder)) -- the shadow copy says the same
				end
			end)
		end)

		t.it("names every slot after its pick and every quick-loadout card after its primary", function()
			withWorld(1, function(world)
				open(world, "Respawn", "CHOOSE YOUR LOADOUT")
				local loadout = loadouts()[1]
				local picks = { loadout.Primary, loadout.Secondary, loadout.Utility, loadout.Special }
				for i = 1, 4 do
					local holder = find(world.Board, "Slot" .. i .. ".ItemName")
					t.expect(textOf(holder)).toBe(nameOf(picks[i]))
					t.expect(shadowOf(holder)).toBe(nameOf(picks[i]))
					t.expect(visible(holder)).toBe(true)
					t.expect(textOf(find(world.Board, "Slot" .. i .. ".Caption"))).toBe(EquipModel.Labels[i])
				end
				t.expect(slotName(world, 1)).toBe("Ink AK")
				local primaries = { "Ink AK", "Ink Burst Rifle", "Ink Sniper", "Ink Shotgun" }
				for i = 1, 4 do
					local holder = find(world.Board, "QuickLoadouts.Loadout" .. i .. ".Face.ItemName")
					t.expect(textOf(holder)).toBe(primaries[i])
					t.expect(shadowOf(holder)).toBe(primaries[i])
					t.expect(visible(holder)).toBe(true)
				end
			end)
		end)
	end)

	t.describe("EquipView steps", function()
		t.it("opens on PRIMARY with 5 tiles (Random + 4), the current pick checked, no SPAWN / BACK on respawn", function()
			withWorld(1, function(world)
				open(world, "Respawn", "CHOOSE YOUR LOADOUT")
				t.expect(title(world)).toBe("PRIMARY")
				t.expect(textOf(find(world.Board, "Header.Label"))).toBe("CHOOSE YOUR LOADOUT")
				local inspect = world.View:Inspect()
				t.expect(inspect.Open).toBe(true)
				t.expect(inspect.Mode).toBe("Respawn")
				t.expect(inspect.Tiles).toEqual({ "Random", "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" })
				local list = tiles(world)
				t.expect(#list).toBe(5)
				local checked = {}
				for k, tile in list do
					t.expect(visible(tile)).toBe(true)
					if visible(find(tile, "Face.Check")) then
						table.insert(checked, k)
					end
				end
				t.expect(checked).toEqual({ 2 }) -- the Ink AK, loadout 1's primary
				t.expect(visible(world.Board:FindFirstChild("SpawnBtn"))).toBe(false)
				t.expect(visible(world.Board:FindFirstChild("BackBtn"))).toBe(false)
				t.expect(visible(find(world.Gui, "Screen.Backdrop"))).toBe(false)
				t.expect(visible(world.Board:FindFirstChild("Outline"))).toBe(true)
			end)
		end)

		t.it("moves a Sniper pick to UTILITY (3 tiles), passing SECONDARY (1 owned) with its tag", function()
			withWorld(1, function(world)
				open(world, "Respawn", "CHOOSE YOUR LOADOUT")
				local result = pick(world, "InkSniper")
				t.expect(result.Next).toBe(3)
				t.expect(result.Skipped).toEqual({ 2 })
				local titles: { [string]: boolean } = {}
				local tagged = false
				run(world, PHASE, function()
					titles[title(world) or "<none>"] = true
					tagged = tagged or hasTag(world, "ONLY ONE OWNED")
				end)
				t.expect(titles.SECONDARY).toBeNil() -- never shown
				t.expect(tagged).toBe(true)
				t.expect(title(world)).toBe("UTILITY")
				t.expect(world.View:Inspect().Tiles).toEqual({ "Random", "InkGrenade", "InkRPG" })
				t.expect(#tiles(world)).toBe(3)
				t.expect(tileNames(world)).toEqual({ "Random", nameOf("InkGrenade"), nameOf("InkRPG") })
				t.expect(slotName(world, 1)).toBe("Ink Sniper")
				t.expect(slotName(world, 2)).toBe(nameOf("InkPistol"))
				t.expect(textOf(find(world.Board, "QuickLoadouts.Loadout1.Face.ItemName"))).toBe("Ink Sniper")
				local inspect = world.View:Inspect()
				t.expect(inspect.Flyers).toBe(0)
				t.expect(inspect.Dying).toBe(0)
				t.expect(inspect.Timers).toBe(0)
			end)
		end)

		t.it("then ABILITY (3 tiles), then READY!: no tiles left after the dry time, every slot checked", function()
			withWorld(1, function(world)
				open(world, "Respawn", "CHOOSE YOUR LOADOUT")
				pick(world, "InkSniper")
				run(world, PHASE)
				t.expect(pick(world, "InkRPG").Next).toBe(4)
				run(world, PHASE)
				t.expect(title(world)).toBe("ABILITY")
				t.expect(world.View:Inspect().Tiles).toEqual({ "Random", "TidalSlam", "InkTempest" })
				t.expect(#tiles(world)).toBe(3)
				t.expect(tileNames(world)).toEqual({ "Random", nameOf("TidalSlam"), nameOf("InkTempest") })
				t.expect(slotName(world, 3)).toBe(nameOf("InkRPG"))
				local result = pick(world, "InkTempest")
				t.expect(result.Next).toBeNil()
				t.expect(world.State.Phase).toBe("Ready")
				run(world, PHASE)
				t.expect(title(world)).toBe("READY!")
				t.expect(shadowOf(find(world.Board, "Category.Title"))).toBe("READY!")
				local inspect = world.View:Inspect()
				t.expect(#inspect.Tiles).toBe(0)
				t.expect(inspect.Dying).toBe(0)
				t.expect(inspect.Timers).toBe(0)
				t.expect(#tiles(world)).toBe(0)
				t.expect(visible(world.Board:FindFirstChild("Outline"))).toBe(false)
				local picks = { "Ink Sniper", nameOf("InkPistol"), nameOf("InkRPG"), nameOf("InkTempest") }
				for i = 1, 4 do
					t.expect(slotName(world, i)).toBe(picks[i])
					t.expect(visible(find(world.Board, "Slot" .. i .. ".Face.Check"))).toBe(true)
				end
			end)
		end)
	end)

	t.describe("EquipView quick loadouts", function()
		t.it("flips all four slots to quick loadout 3 after the flip time and checks only card 3", function()
			withWorld(1, function(world)
				open(world, "Respawn", "CHOOSE YOUR LOADOUT")
				t.expect(checkedCards(world)).toEqual({ 1 })
				t.expect(EquipModel.quick(world.State, 3)).toBe(true)
				world.View:Quick(world.State, 3, world.T)
				t.expect(checkedCards(world)).toEqual({ 3 })
				t.expect(slotName(world, 1)).toBe("Ink AK") -- not flipped yet
				run(world, PHASE)
				local loadout = loadouts()[3]
				local picks = { loadout.Primary, loadout.Secondary, loadout.Utility, loadout.Special }
				for i = 1, 4 do
					t.expect(slotName(world, i)).toBe(nameOf(picks[i]))
					t.expect(shadowOf(find(world.Board, "Slot" .. i .. ".ItemName"))).toBe(nameOf(picks[i]))
				end
				t.expect(slotName(world, 1)).toBe("Ink Sniper")
				t.expect(checkedCards(world)).toEqual({ 3 })
				t.expect(title(world)).toBe("READY!")
				t.expect(#tiles(world)).toBe(0)
				t.expect(world.View:Inspect().Timers).toBe(0)
			end)
		end)
	end)

	t.describe("EquipView close", function()
		t.it("dries everything away on Close: the header hidden, Inspect().Open false", function()
			withWorld(1, function(world)
				open(world, "Join", "PICK YOUR LOADOUT")
				t.expect(visible(world.Board:FindFirstChild("Header"))).toBe(true)
				t.expect(visible(world.Board:FindFirstChild("SpawnBtn"))).toBe(true)
				t.expect(visible(world.Board:FindFirstChild("BackBtn"))).toBe(true)
				t.expect(visible(find(world.Gui, "Screen.Backdrop"))).toBe(true)
				t.expect(world.View:Inspect().Mode).toBe("Join")
				world.View:Close(world.T)
				t.expect(world.View:Inspect().Open).toBe(false)
				run(world, PHASE)
				t.expect(visible(world.Board:FindFirstChild("Header"))).toBe(false)
				t.expect(world.View:Inspect().Open).toBe(false)
				local shown = {}
				for _, name in { "Category", "Description", "QuickLoadouts", "Outline", "SpawnBtn", "BackBtn", "Slot1", "Slot2", "Slot3", "Slot4" } do
					if visible(world.Board:FindFirstChild(name)) then
						table.insert(shown, name)
					end
				end
				for i = 1, 4 do
					if visible(find(world.Board, "QuickLoadouts.Loadout" .. i)) then
						table.insert(shown, "Loadout" .. i)
					end
				end
				t.expect(table.concat(shown, ", ")).toBe("")
				t.expect(visible(find(world.Gui, "Screen.Backdrop"))).toBe(false)
				t.expect(#tiles(world)).toBe(0)
				t.expect(world.View:Inspect().Dying).toBe(0)
			end)
		end)

		t.it("leaves no EquipInk layer (droplets, rings, flyers, tags) and no tiles behind on Destroy", function()
			withWorld(1, function(world)
				open(world, "Respawn", "CHOOSE YOUR LOADOUT")
				t.expect(world.Board:FindFirstChild("EquipInk")).never.toBeNil()
				pick(world, "InkSniper")
				run(world, 0.25) -- mid-flight: the flyer and its droplets are out on the layer
				t.expect(world.View:Inspect().Flyers).toBe(1)
				world.View:Destroy()
				world.Destroyed = true
				t.expect(world.Board:FindFirstChild("EquipInk")).toBeNil()
				local left = {}
				for _, d in world.Gui:GetDescendants() do
					if d.Name == "EquipInk" or d.Name == "EquipFlyer" or d.Name == "EquipRing" or d.Name == "EquipTag" then
						table.insert(left, d:GetFullName())
					end
				end
				t.expect(table.concat(left, ", ")).toBe("")
				t.expect(#tiles(world)).toBe(0)
			end)
		end)
	end)

	-- (2026-10-27, LoadoutSelect v2) the dispatcher: Version first, then the parts each design has
	t.describe("EquipView dispatcher", function()
		t.it("binds LoadoutSelectNew with EquipViewV4: by its Version, or by Templates.Card.Sel without one", function()
			t.expect(Dispatcher.VersionV4).toBe("LoadoutSelectNew")
			t.expect(Dispatcher.DetectPathV4).toBe("Screen.Board.Content.Templates.Card.Sel")
			local byVersion = standIn("LoadoutSelectNew", {})
			local byParts = standIn(nil, { Dispatcher.DetectPathV4 })
			t.expect(Dispatcher.designOf(byVersion)).toBe("V4")
			t.expect(Dispatcher.moduleFor(byVersion).Name).toBe("EquipViewV4")
			t.expect(Dispatcher.designOf(byParts)).toBe("V4")
			t.expect(Dispatcher.moduleFor(byParts).Name).toBe("EquipViewV4")
			-- only part of the path is not enough
			t.expect(Dispatcher.designOf(standIn(nil, { "Screen.Board.Content.Templates.Card" }))).toBe("V1")
			local EquipViewV4 = require(Equip.EquipViewV4) :: any
			t.expect(Dispatcher.RuntimeAttributeV4).toBe(EquipViewV4.RuntimeAttribute)
			t.expect(EquipViewV4.Version).toBe(Dispatcher.VersionV4)
		end)

		t.it("keeps V3 / V2 / V1 as they were", function()
			t.expect(Dispatcher.designOf(standIn("LoadoutSelect", {}))).toBe("V3")
			t.expect(Dispatcher.designOf(standIn(nil, { Dispatcher.DetectPathV3 }))).toBe("V3")
			t.expect(Dispatcher.moduleFor(standIn("LoadoutSelect", {})).Name).toBe("EquipViewV3")
			t.expect(Dispatcher.designOf(standIn("EquipV2", {}))).toBe("V2")
			t.expect(Dispatcher.designOf(standIn(nil, { Dispatcher.DetectPath }))).toBe("V2")
			t.expect(Dispatcher.moduleFor(standIn("EquipV2", {})).Name).toBe("EquipViewV2")
			t.expect(Dispatcher.designOf(standIn(nil, {}))).toBe("V1")
			t.expect(Dispatcher.designOf(standIn("Something", { "Screen.Board.Choices.Tile" }))).toBe("V1")
			t.expect(Dispatcher.moduleFor(standIn(nil, {})).Name).toBe("EquipViewV1")
			t.expect(Dispatcher.designOf(nil)).toBe("V1")
		end)

		t.it("lets a Version attribute win over the parts; without one the newest design's parts win", function()
			t.expect(Dispatcher.designOf(standIn("LoadoutSelect", { Dispatcher.DetectPathV4 }))).toBe("V3")
			t.expect(Dispatcher.designOf(standIn("EquipV2", { Dispatcher.DetectPathV4 }))).toBe("V2")
			t.expect(Dispatcher.designOf(standIn("LoadoutSelectNew", { Dispatcher.DetectPathV3, Dispatcher.DetectPath }))).toBe("V4")
			t.expect(Dispatcher.designOf(standIn(nil, { Dispatcher.DetectPathV4, Dispatcher.DetectPathV3 }))).toBe("V4")
			t.expect(Dispatcher.designOf(standIn(nil, { Dispatcher.DetectPathV3, Dispatcher.DetectPath }))).toBe("V3")
		end)

		t.it("names the real templates' designs (before and after the swap) and binds the V4 one", function()
			local ui = StarterGui:FindFirstChild("UI")
			t.expect(ui).never.toBeNil()
			if ui == nil then
				return
			end
			local drafts = ui:FindFirstChild("Drafts")
			local templates: { Instance } = {}
			local live = ui:FindFirstChild("EquipScreen")
			if live ~= nil and live:IsA("ScreenGui") then
				table.insert(templates, live)
			end
			for _, name in { "EquipScreen_V5", "EquipScreen_V4", "EquipScreen_V3", "EquipScreen_V2" } do
				local parked = if drafts ~= nil then drafts:FindFirstChild(name) else nil
				if parked ~= nil and parked:IsA("ScreenGui") then
					table.insert(templates, parked)
				end
			end
			local wrong = {}
			local v4: ScreenGui? = nil
			for _, gui in templates do
				local version = gui:GetAttribute("Version")
				local expected = if type(version) == "string" then DESIGN_OF_VERSION[version] else nil
				if expected ~= nil and Dispatcher.designOf(gui) ~= expected then
					table.insert(wrong, gui:GetFullName() .. " -> " .. Dispatcher.designOf(gui))
				end
				if expected == "V4" and v4 == nil then
					v4 = gui :: ScreenGui
				end
			end
			t.expect(table.concat(wrong, ", ")).toBe("")
			local temp = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_Temp") else nil
			if temp ~= nil then
				t.expect(Dispatcher.designOf(temp)).toBe("V1")
			end
			if v4 == nil then
				return -- no LoadoutSelectNew template here (Equip/EquipViewV4 reports it)
			end
			-- EquipView.new binds a script-free, disabled, non-Archivable copy with EquipViewV4
			local host = Instance.new("Folder")
			host.Name = HOST .. "Dispatcher"
			host.Archivable = false
			local view: any = nil
			local ok, err = pcall(function()
				local gui = ScreenCloner.CloneScreen(v4 :: ScreenGui, nil, 53)
				gui.Archivable = false
				gui.Enabled = false
				gui.Parent = host
				host.Parent = StarterGui
				t.expect(Dispatcher.designOf(gui)).toBe("V4")
				view = Dispatcher.new(gui, { Ink = Color3.fromRGB(255, 138, 20) })
				t.expect(view.Design).toBe("V4")
				t.expect(view.AutoDeployDelay).toBe(0)
				t.expect(view:Inspect().Design).toBe("V4")
			end)
			if view ~= nil then
				pcall(function()
					view:Destroy()
				end)
			end
			pcall(function()
				host:Destroy()
			end)
			if not ok then
				error(err, 0)
			end
		end)
	end)
end

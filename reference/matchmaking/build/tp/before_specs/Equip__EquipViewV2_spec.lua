--!strict
-- Equip/EquipViewV2 (Equip frame v2 build, 2026-10-14; reference/equip_frame_v2/PLAN.md, build/CHANGES.md): the
-- Figma Equip frame. Controllers.EquipController.EquipView (the dispatcher) bound to a script-free, disabled,
-- non-Archivable copy of the v2 template (StarterGui.UI.EquipScreen when its Version is "EquipV2", else
-- StarterGui.UI.Drafts.EquipScreen_V2), driven by a manual clock and an EquipModel DRAFT state, the way
-- EquipController's draft mode drives it. Checks the template contract, the dispatcher, the user's rules (every gun
-- has its name, shortened "AK"; items not owned show locked with their price; a pick changes only the slots and
-- marks the card EDITED; Save Loadout writes the card; a card loads into the slots; Random shows as a dice), the
-- respawn / join layouts, the phone layout, the close and Destroy's clean-up. Names, counts, visibility and Scale
-- values only: no pixel sizes (the Studio viewport can be any size).

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Equip = Controllers.EquipController
local EquipModel = require(Equip.EquipModel)
local EquipView = require(Equip.EquipView)
local EquipViewV2 = require(Equip.EquipViewV2)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local DT = 1 / 60
local PHASE = 2 -- seconds of 1/60 steps between phases (every entrance, row, flight, flip and stamp is shorter)
local HOST = "EquipViewV2Spec"
local RUNTIME = "EquipV2Runtime"

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("EquipScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "EquipV2" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_V2") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	return nil
end

-- the previous design (parked after the swap, live before it)
local function templateV1(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_Temp") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	local live = if ui ~= nil then ui:FindFirstChild("EquipScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") ~= "EquipV2" then
		return live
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

local function visible(object: Instance?): boolean
	return object ~= nil and object:IsA("GuiObject") and object.Visible
end

local function textOf(object: Instance?): string?
	return if object ~= nil and object:IsA("TextLabel") then object.Text else nil
end

-- every part EquipViewV2 reads (CHANGES.md "Template contract")
local function contract(): { string }
	local paths = {
		"Screen.Board.Header.Label",
		"Screen.Board.Outline",
		"Screen.Board.Tab.Label",
		"Screen.Board.SaveBtn.Label",
		"Screen.Board.SaveBtn.Target.Number",
		"Screen.Board.SpawnBtn",
		"Screen.Board.BackBtn",
		"Screen.Board.SkipTag.Label",
		"Screen.Board.QuickLoadouts.CardRing",
	}
	for _, tier in { "Common", "Uncommon", "Rare", "Epic", "Legendary" } do
		table.insert(paths, "Screen.Board.Looks.Tier" .. tier)
	end
	for _, part in { "Face", "Render", "ItemName", "Dim", "Lock", "Price.Amount", "Price.Coin", "Ring", "Check" } do
		table.insert(paths, "Screen.Board.Choices.Tile2." .. part)
	end
	table.insert(paths, "Screen.Board.Choices.Tile1.Render")
	for i = 1, 4 do
		for _, part in { "Render", "ItemName" } do
			table.insert(paths, "Screen.Board.Slot" .. i .. "." .. part)
		end
		for _, part in { "Edited", "Saved", "Item1.Render", "Item1.ItemName", "Item4.Render", "Item4.ItemName" } do
			table.insert(paths, "Screen.Board.QuickLoadouts.Loadout" .. i .. "." .. part)
		end
	end
	return paths
end

-- the parts UiFx.Button binds (they must be GuiButtons)
local function buttons(): { string }
	local paths = { "Screen.Board.Choices.Tile2", "Screen.Board.SaveBtn", "Screen.Board.SpawnBtn", "Screen.Board.BackBtn" }
	for i = 1, 4 do
		table.insert(paths, "Screen.Board.Slot" .. i)
		table.insert(paths, "Screen.Board.QuickLoadouts.Loadout" .. i)
	end
	return paths
end

local function loadouts(): { any }
	return {
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
		{ Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = {} },
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {}, Random = { Primary = true } },
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = { Primary = "InkAK_Koi" } },
	}
end

local CHOICES = {
	Primary = { "InkAK", "InkBurstRifle" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade" },
	Special = { "TidalSlam", "InkTempest" },
}
local ALL = {
	Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade", "InkRPG" },
	Special = { "TidalSlam", "InkTempest" },
}
local PRICES = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 }

type World = {
	Host: Folder,
	Gui: ScreenGui,
	Board: Frame,
	View: any,
	State: any,
	T: number,
	Destroyed: boolean,
	Calls: { string },
}

local function withWorld(selected: number?, body: (World) -> ())
	local host = Instance.new("Folder")
	host.Name = HOST
	host.Archivable = false
	local world: any = { Host = host, T = 0, Destroyed = false, Calls = {} }
	local ok, err = pcall(function()
		local source = template()
		assert(source ~= nil, "no v2 EquipScreen template (StarterGui.UI.EquipScreen Version EquipV2, or Drafts.EquipScreen_V2)")
		local gui = ScreenCloner.CloneScreen(source :: ScreenGui, nil, 53)
		gui.Archivable = false
		gui.Enabled = false
		gui.Parent = host
		host.Parent = StarterGui
		world.Gui = gui
		world.Board = (gui :: any).Screen.Board
		world.State = EquipModel.draft({ Loadouts = loadouts(), Selected = selected or 1, Choices = CHOICES, All = ALL, Prices = PRICES })
		local function note(name: string): (any) -> ()
			return function(value: any)
				table.insert(world.Calls, name .. tostring(value or ""))
			end
		end
		world.View = EquipView.new(gui, {
			Ink = Color3.fromRGB(255, 138, 20),
			OnPick = note("Pick"),
			OnSlot = note("Slot"),
			OnQuick = note("Quick"),
			OnSave = note("Save"),
			OnSpawn = note("Spawn"),
			OnBack = note("Back"),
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
	world.View:Open(world.State, { Mode = mode, Header = "Map: Tidewater" }, world.T)
	run(world, PHASE)
end

-- a pick the way EquipController.onPick makes it in draft mode: the model first, then the view's motion
local function pick(world: World, itemId: string): any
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
	world.View:Picked(state, step, k :: number, result, world.T)
	return result
end

-- the live tiles (Tile_<itemId>, shown), in their order
local function tiles(world: World): { Instance }
	local list = {}
	for _, child in (world.Board :: any).Choices:GetChildren() do
		if string.match(child.Name, "^Tile_") ~= nil and child:GetAttribute(RUNTIME) == true then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("Index") or 0) < (b:GetAttribute("Index") or 0)
	end)
	return list
end

local function tileIds(world: World): { string }
	local ids = {}
	for _, tile in tiles(world) do
		table.insert(ids, (string.sub(tile.Name, 6)))
	end
	return ids
end

local function slotNames(world: World): { string }
	local names = {}
	for i = 1, 4 do
		table.insert(names, textOf(find(world.Board, "Slot" .. i .. ".ItemName")) or "<none>")
	end
	return names
end

local function cardNames(world: World, index: number): { string }
	local names = {}
	for k = 1, 4 do
		table.insert(names, textOf(find(world.Board, "QuickLoadouts.Loadout" .. index .. ".Item" .. k .. ".ItemName")) or "<none>")
	end
	return names
end

local function editedCards(world: World): { number }
	local list = {}
	for i = 1, 4 do
		if visible(find(world.Board, "QuickLoadouts.Loadout" .. i .. ".Edited")) then
			table.insert(list, i)
		end
	end
	return list
end

local function close(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

return function(t: TestKit.Context)
	t.describe("EquipScreen v2 template", function()
		t.it("has every part of the contract, GuiButtons where UiFx binds, and the EquipV2 version mark", function()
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
			t.expect(gui:GetAttribute("Version")).toBe("EquipV2")
			t.expect(gui.ResetOnSpawn).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
		end)

		t.it("centres every GuiObject (AnchorPoint 0.5, 0.5) on the 1920x1080 design", function()
			local gui = template()
			if gui == nil then
				t.expect(gui).never.toBeNil()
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
			t.expect(count).toBeGreaterThan(150)
			t.expect(table.concat(off, ", ")).toBe("")
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
		end)

		t.it("carries a picture on every tier face and a phone layout on the parts that move", function()
			local gui = template()
			if gui == nil then
				t.expect(gui).never.toBeNil()
				return
			end
			for _, tier in { "Common", "Uncommon", "Rare", "Epic", "Legendary" } do
				local face = find(gui, "Screen.Board.Looks.Tier" .. tier)
				t.expect(face ~= nil and face:IsA("ImageLabel") and face.Image ~= "").toBe(true)
			end
			local noPhone = {}
			for _, name in { "Header", "Slot1", "Slot2", "Slot3", "Slot4", "Outline", "Tab", "SkipTag", "Choices", "QuickLoadouts", "SaveBtn", "SpawnBtn", "BackBtn" } do
				local part = find(gui, "Screen.Board." .. name)
				if part == nil or typeof(part:GetAttribute("TouchPosition")) ~= "UDim2" or typeof(part:GetAttribute("TouchSize")) ~= "UDim2" then
					table.insert(noPhone, name)
				end
			end
			t.expect(table.concat(noPhone, ", ")).toBe("")
			t.expect(type(find(gui, "Screen.Board.Choices"):GetAttribute("TouchSpacing"))).toBe("number")
		end)
	end)

	t.describe("EquipView dispatcher", function()
		t.it("binds the Figma design with EquipViewV2 and the previous one with EquipViewV1", function()
			local v2 = template()
			t.expect(v2).never.toBeNil()
			if v2 ~= nil then
				t.expect(EquipView.designOf(v2)).toBe("V2")
				t.expect(EquipView.moduleFor(v2).Name).toBe("EquipViewV2")
			end
			local v1 = templateV1()
			if v1 ~= nil then
				t.expect(EquipView.designOf(v1)).toBe("V1")
				t.expect(EquipView.moduleFor(v1).Name).toBe("EquipViewV1")
			end
			t.expect(EquipView.designOf(nil)).toBe("V1")
			withWorld(1, function(world)
				t.expect(world.View.Design).toBe("V2")
				t.expect(world.View:Inspect().Design).toBe("V2")
			end)
		end)
	end)

	t.describe("EquipViewV2 flows", function()
		t.it("opens on PRIMARY: every primary as a tile, Random first, the ones not owned locked with their price", function()
			withWorld(1, function(world)
				open(world, "Respawn")
				t.expect(textOf(find(world.Board, "Header.Label"))).toBe("Map: Tidewater")
				t.expect(table.concat(tileIds(world), ",")).toBe("Random,InkAK,InkBurstRifle,InkShotgun,InkSniper")
				local list = tiles(world)
				t.expect(textOf(find(list[2], "ItemName"))).toBe("AK")
				t.expect(textOf(find(list[3], "ItemName"))).toBe("Burst Rifle")
				t.expect(visible(find(list[2], "ItemName"))).toBe(true)
				t.expect(visible(find(list[2], "Lock"))).toBe(false)
				for n, price in { [4] = "2,000", [5] = "3,000" } do
					t.expect(visible(find(list[n], "Lock"))).toBe(true)
					t.expect(visible(find(list[n], "Price"))).toBe(true)
					t.expect(textOf(find(list[n], "Price.Amount"))).toBe(price)
				end
				t.expect(table.concat(world.View:Inspect().Locked, ",")).toBe("InkShotgun,InkSniper")
				-- the current pick wears the check; the dice keeps its own picture box
				t.expect(visible(find(list[2], "Check"))).toBe(true)
				t.expect((find(list[1], "Render") :: GuiObject).Size).toBe((find(world.Board, "Choices.Tile1.Render") :: GuiObject).Size)
				-- tiles centred on the Choices box, the template's 142 px apart
				local first, last = (list[1] :: GuiObject).Position.X.Scale, (list[5] :: GuiObject).Position.X.Scale
				t.expect(close((first + last) / 2, 0.5)).toBe(true)
				t.expect(close(last - first, 4 * 142 / ((world.Board :: any).Choices.Size.X.Scale * 1920))).toBe(true)
				t.expect(table.concat(slotNames(world), ",")).toBe("AK,Pistol,Grenade,Tidal Slam")
				t.expect(textOf(find(world.Board, "Tab.Label"))).toBe("PRIMARY")
				t.expect(visible(world.Board:FindFirstChild("Outline"))).toBe(true)
				t.expect(table.concat(editedCards(world), ",")).toBe("")
				t.expect(textOf(find(world.Board, "SaveBtn.Target.Number"))).toBe("1")
			end)
		end)

		t.it("a pick changes only the slots: the card stays, EDITED shows on it, single-owned rows are passed", function()
			withWorld(1, function(world)
				open(world, "Respawn")
				local result = pick(world, "InkBurstRifle")
				t.expect(result.Ok).toBe(true)
				t.expect(table.concat(result.Skipped, ",")).toBe("2,3")
				run(world, 0.2)
				t.expect(world.View:Inspect().Flyers).toBe(1)
				run(world, 0.45)
				local tags = 0
				for _, child in world.Board:GetChildren() do
					if string.match(child.Name, "^SkipTag_") ~= nil and visible(child) then
						tags += 1
					end
				end
				t.expect(tags).toBeGreaterThan(0) -- ONLY ONE OWNED under a passed slot
				run(world, PHASE)
				t.expect(table.concat(slotNames(world), ",")).toBe("Burst Rifle,Pistol,Grenade,Tidal Slam")
				t.expect(table.concat(cardNames(world, 1), ",")).toBe("AK,Pistol,Grenade,Tidal Slam")
				t.expect(table.concat(editedCards(world), ",")).toBe("1")
				t.expect(world.View:Inspect().SaveBreathing).toBe(true)
				t.expect(world.View:Inspect().SaveBright).toBeGreaterThan(0.9) -- the face brightens while EDITED
				t.expect(textOf(find(world.Board, "Tab.Label"))).toBe("ABILITY")
				t.expect(table.concat(tileIds(world), ",")).toBe("Random,TidalSlam,InkTempest")
				pick(world, "InkTempest")
				run(world, PHASE)
				t.expect(world.State.Phase).toBe("Ready")
				t.expect(visible(world.Board:FindFirstChild("Outline"))).toBe(false)
				t.expect(visible(world.Board:FindFirstChild("Tab"))).toBe(false)
				t.expect(world.View:Inspect().Timers).toBe(0)
			end)
		end)

		t.it("Save Loadout writes the slots into the highlighted card (pictures fly in, SAVED! stamps, EDITED goes)", function()
			withWorld(1, function(world)
				open(world, "Respawn")
				pick(world, "InkBurstRifle")
				run(world, PHASE)
				local changed = world.State.Edited
				t.expect(changed).toBe(true)
				EquipModel.dSave(world.State)
				world.View:Save(world.State, 1, changed, world.T)
				run(world, 0.2)
				t.expect(world.View:Inspect().Flyers).toBe(4)
				run(world, 0.5)
				t.expect(visible(find(world.Board, "QuickLoadouts.Loadout1.Saved"))).toBe(true)
				run(world, PHASE)
				t.expect(visible(find(world.Board, "QuickLoadouts.Loadout1.Saved"))).toBe(false)
				t.expect(table.concat(cardNames(world, 1), ",")).toBe("Burst Rifle,Pistol,Grenade,Tidal Slam")
				t.expect(table.concat(editedCards(world), ",")).toBe("")
				t.expect(world.View:Inspect().SaveBreathing).toBe(false)
				t.expect(world.View:Inspect().SaveBright).toBe(0)
				-- a save with nothing changed only stamps
				world.View:Save(world.State, 1, false, world.T)
				run(world, 0.1)
				t.expect(world.View:Inspect().Flyers).toBe(0)
				t.expect(visible(find(world.Board, "QuickLoadouts.Loadout1.Saved"))).toBe(true)
			end)
		end)

		t.it("a card loads into the slots: the card ring slides over, each slot flips, Random shows as the dice", function()
			withWorld(1, function(world)
				open(world, "Respawn")
				t.expect(table.concat(cardNames(world, 3), ",")).toBe("Random,Pistol,Grenade,Tidal Slam")
				t.expect(EquipModel.dQuick(world.State, 3)).toBe(true)
				world.View:Quick(world.State, 3, world.T)
				run(world, 0.25)
				t.expect(world.View:Inspect().Flyers).toBeGreaterThan(0)
				run(world, PHASE)
				t.expect(table.concat(slotNames(world), ",")).toBe("Random,Pistol,Grenade,Tidal Slam")
				local ring = find(world.Board, "QuickLoadouts.CardRing") :: GuiObject
				local card = find(world.Board, "QuickLoadouts.Loadout3") :: GuiObject
				t.expect(close(ring.Position.Y.Scale, card.Position.Y.Scale)).toBe(true)
				t.expect(textOf(find(world.Board, "SaveBtn.Target.Number"))).toBe("3")
				t.expect((find(world.Board, "Slot1.Render") :: ImageLabel).Image).toBe(EquipViewV2.Images.Random)
				t.expect(table.concat(editedCards(world), ",")).toBe("")
				t.expect(world.State.Phase).toBe("Ready")
				-- a real AK over the card's Random marks it EDITED
				EquipModel.go(world.State, 1)
				world.View:Went(world.State, nil, world.T)
				run(world, PHASE)
				pick(world, "InkAK")
				run(world, PHASE)
				t.expect(table.concat(editedCards(world), ",")).toBe("3")
			end)
		end)

		t.it("pictures: uploaded renders for default skins, a 3D render for a skinned gun", function()
			withWorld(1, function(world)
				open(world, "Respawn")
				t.expect((find(world.Board, "Slot1.Render") :: ImageLabel).Image).toBe(EquipViewV2.Images.InkAK)
				t.expect((find(world.Board, "Slot4.Render") :: ImageLabel).Image).toBe(EquipViewV2.Images.TidalSlam)
				-- card-shaped gun pictures fill the bigger slot / tile boxes (Crop); the rest fit
				t.expect((find(world.Board, "Slot1.Render") :: ImageLabel).ScaleType).toBe(Enum.ScaleType.Crop)
				t.expect((find(world.Board, "Slot2.Render") :: ImageLabel).ScaleType).toBe(Enum.ScaleType.Fit)
				t.expect((find(world.Board, "QuickLoadouts.Loadout1.Item1.Render") :: ImageLabel).ScaleType).toBe(Enum.ScaleType.Fit)
				local koi = find(world.Board, "QuickLoadouts.Loadout4.Item1.Render") :: ImageLabel
				t.expect(koi.Image).toBe("")
				t.expect(koi:FindFirstChildWhichIsA("ViewportFrame")).never.toBeNil()
				t.expect(textOf(find(world.Board, "QuickLoadouts.Loadout4.Item1.ItemName"))).toBe("AK")
			end)
		end)

		t.it("respawn: Save Loadout alone and centred; join: Save + SPAWN side by side and BACK", function()
			withWorld(1, function(world)
				local save = world.Board:FindFirstChild("SaveBtn") :: GuiObject
				local joinPos, joinSize = save.Position, save.Size
				open(world, "Respawn")
				t.expect(visible(world.Board:FindFirstChild("SpawnBtn"))).toBe(false)
				t.expect(visible(world.Board:FindFirstChild("BackBtn"))).toBe(false)
				t.expect(visible(save)).toBe(true)
				t.expect(close(save.Position.X.Scale, 0.5)).toBe(true)
				t.expect(save.Size.X.Scale).toBeGreaterThan(joinSize.X.Scale)
				world.View:Close(world.T)
				run(world, PHASE)
				open(world, "Join")
				t.expect(visible(world.Board:FindFirstChild("SpawnBtn"))).toBe(true)
				t.expect(visible(world.Board:FindFirstChild("BackBtn"))).toBe(true)
				t.expect(close(save.Position.X.Scale, joinPos.X.Scale)).toBe(true)
				t.expect(close(save.Size.X.Scale, joinSize.X.Scale)).toBe(true)
				t.expect(world.View:Inspect().Mode).toBe("Join")
			end)
		end)

		t.it("phones: the parts take their Touch layout, the tiles their TouchSpacing; back again on a big screen", function()
			withWorld(1, function(world)
				open(world, "Respawn")
				local slot = world.Board:FindFirstChild("Slot1") :: GuiObject
				local desktop = slot.Position
				world.View.ForcePhone = true
				world.View:_layout(true)
				run(world, 0.1)
				t.expect(world.View:Inspect().Phone).toBe(true)
				t.expect(slot.Position).toBe(slot:GetAttribute("TouchPosition"))
				local list = tiles(world)
				local choices = (world.Board :: any).Choices :: GuiObject
				local spacing = choices:GetAttribute("TouchSpacing") :: number
				local step = (list[2] :: GuiObject).Position.X.Scale - (list[1] :: GuiObject).Position.X.Scale
				t.expect(close(step, spacing / (choices.Size.X.Scale * 1920))).toBe(true)
				local outline = world.Board:FindFirstChild("Outline") :: GuiObject
				t.expect(close(outline.Position.X.Scale, slot.Position.X.Scale)).toBe(true)
				world.View.ForcePhone = false
				world.View:_layout(true)
				run(world, 0.1)
				t.expect(slot.Position).toBe(desktop)
			end)
		end)

		t.it("closes every part and leaves no runtime instance behind on Destroy", function()
			withWorld(1, function(world)
				open(world, "Join")
				pick(world, "InkBurstRifle")
				run(world, 0.25)
				world.View:Close(world.T)
				run(world, PHASE)
				local shown = {}
				for _, name in { "Header", "Slot1", "Slot2", "Slot3", "Slot4", "Outline", "Tab", "SaveBtn", "SpawnBtn", "BackBtn" } do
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
				t.expect(#tiles(world)).toBe(0)
				t.expect(world.View:Inspect().Dying).toBe(0)
				t.expect(world.View:Inspect().Open).toBe(false)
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
	end)
end

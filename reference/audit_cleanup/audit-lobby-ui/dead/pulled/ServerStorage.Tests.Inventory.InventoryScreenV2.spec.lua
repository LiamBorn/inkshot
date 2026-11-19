--!strict
--[[
	Inventory/InventoryScreenV2 (2026-10-14, reference/inventory_v2/PLAN.md, build/CHANGES.md): the Figma Inventory's
	binder (InventoryController.InventoryScreenV2, picked by the InventoryScreen dispatcher) on a non-Archivable clone of
	the v2 template (StarterGui.UI.InventoryScreen when its Version is "InventoryV2", else
	Drafts.InventoryScreen_V2) parked in a non-Archivable ServerStorage folder (Edit mode: nothing is drawn, nothing
	stays). Covers the dispatcher, the slot grid (order, counts, NEW, boost timers, wells, the dry + slide), the pop-up
	card's Use buttons (x1 / x5 / x10 with your max under 10), Contents -> Your Odds and Details -> back, the crate
	throw, consumable USE + the stamp, refusals, the busy grey, the big ✖, Reset / Destroy, and that the template is
	never touched. The binder's clock only moves with Step(dt), so every check is deterministic.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Dispatcher = require(Controllers.InventoryController.InventoryScreen) :: any
local InventoryScreenV2 = require(Controllers.InventoryController.InventoryScreenV2) :: any
local InventoryModel = require(Controllers.InventoryController.InventoryModel) :: any
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) :: any

local NOW = 1_800_000_000
local FOLDER = "InventoryScreenV2Spec"

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("InventoryScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InventoryV2" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("InventoryScreen_V2") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function find(root: Instance, path: string): Instance?
	local current: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

local function state(overrides: { [string]: any }?): any
	local s = {
		Crates = { KoiCrate = 7, StreetPaint = 12, NeonArcade = 3, CosmicVault = 1 },
		Consumables = { XpBoost = 3, CoinBoost = 2, QuestReroll = 1 },
		Boosts = {},
		Now = NOW,
		Coins = 48250,
		Gems = 0,
		OwnedSkins = {},
		New = { KoiCrate = true },
		Busy = false,
	}
	for k, v in overrides or {} do
		(s :: any)[k] = v
	end
	return s
end

type Rig = { Binder: any, Gui: ScreenGui, Calls: { string }, Folder: Folder }

local function rig(shown: boolean?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Enabled = shown == true
	-- (2026-10-29, Lobby Minimal) the live screen also holds the Minimal frame, which the dispatcher would bind first:
	-- this spec covers the Figma V2, so its clone goes without it
	local minimal = gui:FindFirstChild("Minimal")
	if minimal ~= nil then
		minimal:Destroy()
	end
	-- (2026-11-04, FinalInventory) nor the Final look (Look = "Final" + the Final frame), which the dispatcher binds
	-- before both (reference/final_inventory/build/specs/CHANGES.md)
	gui:SetAttribute("Look", nil)
	local final = gui:FindFirstChild("Final")
	if final ~= nil then
		final:Destroy()
	end
	gui.Parent = folder
	task.wait()
	local calls: { string } = {}
	local binder = Dispatcher.bind(gui, {
		Back = function()
			table.insert(calls, "Back")
		end,
		Open = function(id: string, n: number)
			table.insert(calls, "Open " .. id .. " " .. n)
		end,
		Use = function(id: string, slot: number?)
			table.insert(calls, "Use " .. id .. " " .. tostring(slot))
		end,
		Seen = function(id: string)
			table.insert(calls, "Seen " .. id)
		end,
	})
	return { Binder = binder, Gui = gui, Calls = calls, Folder = folder }
end

local function done(r: Rig)
	r.Binder:Destroy()
	r.Folder:Destroy()
end

local function steps(binder: any, seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		binder:Step(1 / 60)
	end
end

local function view(r: Rig, path: string): Instance
	return find(r.Gui, "Screen.Board.Popup.Card.Clip." .. path) :: Instance
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("InventoryScreenV2 (the v2 template is not in this place)", function() end)
		return
	end
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("dispatcher", function()
		t.it("binds the Figma Inventory with V2 and the temp frame with V1", function()
			local v2 = (template() :: ScreenGui):Clone()
			local minimal = v2:FindFirstChild("Minimal")
			if minimal ~= nil then
				minimal:Destroy() -- (2026-10-29) without the Lobby Minimal frame, the Figma screen binds V2
			end
			v2:SetAttribute("Look", nil) -- (2026-11-04) and without Look = "Final" (FinalInventory binds first)
			t.expect(Dispatcher.designOf(v2)).toBe("V2")
			t.expect(Dispatcher.moduleFor(v2).Name).toBe("InventoryScreenV2")
			v2:Destroy()
			local drafts = StarterGui.UI:FindFirstChild("Drafts")
			local temp = if drafts ~= nil then drafts:FindFirstChild("InventoryScreen_Temp") else nil
			if temp ~= nil then
				t.expect(Dispatcher.designOf(temp)).toBe("V1")
				t.expect(Dispatcher.moduleFor(temp).Name).toBe("InventoryScreenV1")
			end
			t.expect(Dispatcher.designOf(nil)).toBe("V1")
			t.expect(Dispatcher.RuntimeAttribute).toBe(InventoryScreenV2.RuntimeAttribute)
			local r = rig()
			t.expect(r.Binder:Inspect().Design).toBe("V2")
			done(r)
		end)
	end)

	t.describe("grid", function()
		t.it("lays out slots NEW first, counts, wells to two rows, the boost timer; no party bar, no tabs", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state({ Boosts = { Xp = NOW + 600 } }))
			b:PlayEntrance()
			steps(b, 3)
			local i = b:Inspect()
			t.expect(i.Order).toEqual({ "KoiCrate", "CosmicVault", "NeonArcade", "StreetPaint", "XpBoost", "CoinBoost", "QuestReroll" })
			t.expect(i.Slots).toBe(7)
			t.expect(i.Wells).toBe(5)
			t.expect(i.Counts.StreetPaint).toBe("x12")
			t.expect(i.Counts.KoiCrate).toBe("x7")
			t.expect(i.New.KoiCrate).toBe(true)
			t.expect(i.New.StreetPaint).toBe(false)
			t.expect(i.Timers.XpBoost).toBe("9:57")
			t.expect(i.PartyShown).toBe(false)
			steps(b, 8)
			t.expect(b:Inspect().Entrance).toBe(false)
			b:SetTab("Crate")
			b:CycleTab(1)
			t.expect(b:Inspect().Slots).toBe(7)
			local grid = find(r.Gui, "Screen.Board.Backpack.Grid") :: ScrollingFrame
			t.expect(grid.ScrollBarThickness).toBe(0)
			t.expect(r.Gui:FindFirstChild("Slot_KoiCrate", true)).never.toBeNil()
			done(r)
		end)

		t.it("keeps NEW until the card is seen", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			steps(b, 0.2)
			t.expect(b:Inspect().New.KoiCrate).toBe(true)
			b:OpenCard("KoiCrate")
			t.expect(has(r.Calls, "Seen KoiCrate")).toBe(true)
			steps(b, 0.6)
			t.expect(b:Inspect().New.KoiCrate).toBe(false)
			done(r)
		end)

		t.it("a used-up item dries out and the ones after it slide over", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			steps(b, 0.5)
			local before = (r.Gui:FindFirstChild("Slot_StreetPaint", true) :: GuiObject).Position
			b:SetState(state({ Crates = { KoiCrate = 7, StreetPaint = 12, CosmicVault = 1 } }))
			local i = b:Inspect()
			t.expect(i.Dying).toBe(1)
			t.expect(i.Slots).toBe(6)
			t.expect(i.Order[3]).toBe("StreetPaint")
			local slot = r.Gui:FindFirstChild("Slot_StreetPaint", true) :: GuiObject
			steps(b, 0.1)
			t.expect(slot.Position).toEqual(before) -- waits for the dry
			steps(b, 1)
			t.expect(b:Inspect().Dying).toBe(0)
			t.expect(r.Gui:FindFirstChild("Slot_NeonArcade", true)).toBeNil()
			t.expect(slot.Position.X.Scale < before.X.Scale).toBe(true)
			done(r)
		end)
	end)

	t.describe("card", function()
		t.it("shows x1 / x5 / x10 with your max under ten, re-centred (the user's rule)", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			local names = {}
			for _, item in InventoryModel.items(state()) do
				names[item.Id] = item.Name
			end
			local expected = {
				StreetPaint = { "x1", "x5", "x10" },
				KoiCrate = { "x1", "x5", "x7" },
				NeonArcade = { "x1", "x3" },
				CosmicVault = { "x1" },
				XpBoost = { "x1" },
			}
			for id, buttons in expected do
				t.expect(b:OpenCard(id)).toBe(true)
				steps(b, 0.6)
				local c = b:Inspect().Card
				t.expect(c.Item).toBe(id)
				t.expect(c.Title).toBe(names[id])
				t.expect(c.Buttons).toEqual(buttons)
				-- the row is centred: Contents and the last Use button mirror around the card's middle
				local contents = view(r, "CardView.ContentsBtn") :: GuiObject
				local last = view(r, "CardView." .. InventoryScreenV2.UseButtons[#buttons]) :: GuiObject
				t.expect(contents.Position.X.Scale + last.Position.X.Scale).toBeCloseTo(1, 1e-4)
				b:Reset()
			end
			done(r)
		end)

		t.it("Contents swaps in Your Odds, ✖ goes back to the card, ✖ again closes", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:OpenCard("StreetPaint")
			steps(b, 0.6)
			UiFx.Activate(view(r, "CardView.ContentsBtn"))
			steps(b, 0.8)
			local c = b:Inspect().Card
			t.expect(c.View).toBe("Odds")
			t.expect(c.Rows).toBe(#InventoryModel.oddsList("StreetPaint", {}))
			t.expect((view(r, "OddsView") :: GuiObject).Visible).toBe(true)
			t.expect((view(r, "CardView") :: GuiObject).Visible).toBe(false)
			t.expect((view(r, "OddsView.List.Fineprint") :: TextLabel).Text).toBe(InventoryModel.finePrint("StreetPaint"))
			UiFx.Activate(view(r, "OddsView.CloseBtn"))
			steps(b, 0.8)
			t.expect(b:Inspect().Card.View).toBe("Card")
			t.expect(b:IsCardOpen()).toBe(true)
			UiFx.Activate(view(r, "CardView.CloseBtn"))
			t.expect(b:IsCardOpen()).toBe(false)
			steps(b, 1)
			t.expect(b:Inspect().Card).toBeNil()
			t.expect((find(r.Gui, "Screen.Board.Popup") :: GuiObject).Visible).toBe(false)
			t.expect((find(r.Gui, "Screen.Board.PopupDim") :: GuiObject).Visible).toBe(false)
			done(r)
		end)

		t.it("a consumable shows What it does with its boost bar", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state({ Boosts = { Xp = NOW + 600 } }))
			b:OpenCard("XpBoost")
			steps(b, 0.5)
			t.expect((view(r, "CardView.ContentsBtn.Face.Caption") :: TextLabel).Text).toBe("Details")
			UiFx.Activate(view(r, "CardView.ContentsBtn"))
			steps(b, 0.8)
			local c = b:Inspect().Card
			t.expect(c.View).toBe("Details")
			t.expect(string.find(c.Status, "ACTIVE", 1, true)).toBe(1)
			t.expect((view(r, "DetailsView.Body") :: TextLabel).Text).never.toBe("")
			b:CloseCard() -- Esc / B: back to the card first
			steps(b, 0.6)
			t.expect(b:Inspect().Card.View).toBe("Card")
			done(r)
		end)

		t.it("the big ✖ closes an open card first, then goes Back", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:OpenCard("KoiCrate")
			steps(b, 0.5)
			local close = find(r.Gui, "Screen.Board.Backpack.CloseBtn") :: Instance
			UiFx.Activate(close)
			t.expect(b:IsCardOpen()).toBe(false)
			t.expect(has(r.Calls, "Back")).toBe(false)
			steps(b, 1)
			UiFx.Activate(close)
			t.expect(has(r.Calls, "Back")).toBe(true)
			done(r)
		end)
	end)

	t.describe("using", function()
		t.it("Use x10 asks to open 10, greys every Use until the throw, then the card leaves", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:OpenCard("StreetPaint")
			steps(b, 0.6)
			UiFx.Activate(view(r, "CardView.Use10Btn"))
			t.expect(has(r.Calls, "Open StreetPaint 10")).toBe(true)
			local i = b:Inspect()
			t.expect(i.Sending).toBe("Open")
			t.expect(i.Grey).toBe(true)
			-- a second press while greyed sends nothing
			UiFx.Activate(view(r, "CardView.Use1Btn"))
			t.expect(has(r.Calls, "Open StreetPaint 1")).toBe(false)
			local seconds = b:Throw("StreetPaint")
			t.expect(seconds > 0).toBe(true)
			t.expect(b:Inspect().Card.Throwing).toBe(true)
			steps(b, seconds + 0.05)
			t.expect(b:Inspect().Card).toBeNil()
			t.expect(b:Inspect().Grey).toBe(false)
			done(r)
		end)

		t.it("Use x7 opens your max; Busy greys the buttons", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:OpenCard("KoiCrate")
			steps(b, 0.6)
			UiFx.Activate(view(r, "CardView.Use10Btn")) -- the third button is the max (7)
			t.expect(has(r.Calls, "Open KoiCrate 7")).toBe(true)
			b:Feedback("OpenRefused", "KoiCrate", "Wait for the crate show to end.")
			t.expect(b:Inspect().Card.Notice).toBe("Wait for the crate show to end.")
			t.expect(b:Inspect().Sending).toBeNil()
			b:SetState(state({ Busy = true }))
			t.expect(b:Inspect().Grey).toBe(true)
			UiFx.Activate(view(r, "CardView.Use1Btn"))
			t.expect(has(r.Calls, "Open KoiCrate 1")).toBe(false)
			b:SetState(state())
			t.expect(b:Inspect().Grey).toBe(false)
			done(r)
		end)

		t.it("a consumable's Use x1 stamps ACTIVE! / REROLLED! and closes the card", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			for id, stamp in { XpBoost = "ACTIVE!", QuestReroll = "REROLLED!" } do
				b:OpenCard(id)
				steps(b, 0.6)
				UiFx.Activate(view(r, "CardView.Use1Btn"))
				t.expect(has(r.Calls, "Use " .. id .. " nil")).toBe(true)
				b:Feedback("Used", id)
				steps(b, 0.3)
				t.expect((view(r, "CardView.Stamp") :: GuiObject).Visible).toBe(true)
				t.expect((view(r, "CardView.Stamp.Text") :: TextLabel).Text).toBe(stamp)
				t.expect(b:Inspect().Card.Used).toBe(true)
				steps(b, 3)
				t.expect(b:Inspect().Card).toBeNil()
			end
			done(r)
		end)

		t.it("an unanswered press unlocks again after SendTimeout", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:OpenCard("NeonArcade")
			steps(b, 0.6)
			UiFx.Activate(view(r, "CardView.Use1Btn"))
			t.expect(b:Inspect().Sending).toBe("Open")
			steps(b, InventoryScreenV2.SendTimeout + 0.1)
			t.expect(b:Inspect().Sending).toBeNil()
			t.expect(b:Inspect().Grey).toBe(false)
			done(r)
		end)
	end)

	t.describe("lifecycle", function()
		t.it("Reset closes the card at once; Destroy leaves no runtime instance", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:OpenCard("StreetPaint")
			steps(b, 0.5)
			UiFx.Activate(view(r, "CardView.ContentsBtn"))
			steps(b, 0.5)
			b:Reset()
			t.expect(b:Inspect().Card).toBeNil()
			t.expect((find(r.Gui, "Screen.Board.PopupDim") :: GuiObject).Visible).toBe(false)
			t.expect(b:Inspect().Phone).toBe(false) -- nothing is drawn in ServerStorage: never phone mode
			b:Destroy()
			for _, descendant in r.Gui:GetDescendants() do
				if descendant:GetAttribute(InventoryScreenV2.RuntimeAttribute) == true and not descendant:IsA("UIScale") then
					t.fail("runtime instance left: " .. descendant:GetFullName())
				end
			end
			r.Folder:Destroy()
		end)

		t.it("never leaves anything in the template, which keeps every anchor at 0.5, 0.5", function()
			local source = template() :: ScreenGui
			for _, descendant in source:GetDescendants() do
				if descendant:GetAttribute(InventoryScreenV2.RuntimeAttribute) ~= nil then
					t.fail("runtime instance in the template: " .. descendant:GetFullName())
				end
				if descendant:IsA("GuiObject") and descendant.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail("anchor not 0.5, 0.5: " .. descendant:GetFullName())
				end
			end
			t.expect(find(source, "Screen.Board.Backpack.Phone")).never.toBeNil()
			t.expect(find(source, "Screen.Board.Popup.Phone")).never.toBeNil()
			t.expect(ServerStorage:FindFirstChild(FOLDER)).toBeNil()
		end)
	end)
end

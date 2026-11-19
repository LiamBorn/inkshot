--!strict
--[[
	Inventory/InventoryScreen (InkShot Inventory build, helper C1, 2026-10-13; build/CONTRACT.md "C1"): the temp frame's
	Inventory binder (InventoryController.InventoryScreenV1 since 2026-10-14: the rollback; the Figma Inventory has
	InventoryScreenV2.spec) on a non-Archivable clone of the temp template (StarterGui.UI.Drafts.InventoryScreen_Temp,
	else a live / draft InventoryScreen whose Design attribute is "InventoryTemp")
	parked in a non-Archivable ServerStorage folder for the run (Edit mode: nothing is drawn, nothing stays): the grid it
	builds, in-place updates vs rebuilds, tab switches, the crate card (locks, OPEN, refusals, the throw), the contents
	list, the consumable card (USE, the stamp, the boost bar), the entrance, Reset / Destroy, and that the template is
	never touched. The binder's clock only moves with Step(dt), so every check is deterministic.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InventoryScreen = require(Controllers.InventoryController.InventoryScreenV1) :: any
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) :: any

local NOW = 1_800_000_000

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("InventoryScreen_Temp") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	for _, candidate in { ui:FindFirstChild("InventoryScreen"), if drafts ~= nil then drafts:FindFirstChild("InventoryScreen") else nil } do
		if candidate ~= nil and candidate:IsA("ScreenGui") and candidate:GetAttribute("Design") == "InventoryTemp" then
			return candidate
		end
	end
	return nil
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
		Crates = { KoiCrate = 7, StreetPaint = 12, NeonArcade = 6, CosmicVault = 1 },
		Consumables = { XpBoost = 3, CoinBoost = 2, QuestReroll = 1 },
		Boosts = {},
		Now = NOW,
		Coins = 48250,
		Gems = 0,
		OwnedSkins = {},
		New = { KoiCrate = true, XpBoost = true },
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
	folder.Name = "InventoryScreenSpec"
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Enabled = shown == true
	gui.Parent = folder
	task.wait() -- the layout settles (AbsoluteSize) before the binder measures the grid
	local calls: { string } = {}
	local binder = InventoryScreen.bind(gui, {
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
	local n = math.ceil(seconds * 60)
	for _ = 1, n do
		binder:Step(1 / 60)
	end
end

local function tile(r: Rig, id: string): GuiButton?
	local found = r.Gui:FindFirstChild("Tile_" .. id, true)
	return if found ~= nil and found:IsA("GuiButton") then found else nil
end

local function card(r: Rig, path: string): Instance
	local root = find(r.Gui, "Screen.PopupStage.Popup.Card") or find(r.Gui, "Screen.Stage.Popup.Card")
	return find(root :: Instance, path) :: Instance
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("InventoryScreen (the template is not in this place)", function() end)
		return
	end
	t.afterEach(function()
		-- a failed check must not leave its clone behind
		local left = ServerStorage:FindFirstChild("InventoryScreenSpec")
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild("InventoryScreenSpec")
		end
	end)

	t.describe("grid", function()
		t.it("starts empty, then lays out tiles, wells, sections, counts, coins and the boost timer", function()
			local r = rig()
			local b = r.Binder
			t.expect(b:Inspect().Empty).toBe(true)
			t.expect(b:Inspect().Tiles).toBe(0)
			b:SetState(state({ Boosts = { Xp = NOW + 1799 } }))
			local info = b:Inspect()
			t.expect(info.Empty).toBe(false)
			t.expect(info.Tiles).toBe(7)
			t.expect(info.Wells).toBe(7)
			t.expect(info.Order).toEqual({ "KoiCrate", "CosmicVault", "NeonArcade", "StreetPaint", "XpBoost", "CoinBoost", "QuestReroll" })
			t.expect(info.Counts.KoiCrate).toBe("\u{00D7}7")
			t.expect(info.Counts.StreetPaint).toBe("\u{00D7}12")
			t.expect(info.Sections[1].Label).toBe("CRATES")
			t.expect(info.Sections[1].Count).toBe("26")
			t.expect(info.Sections[2].Count).toBe("6")
			t.expect(info.Coins).toBe("48,250")
			t.expect(info.Gems).toBe("0")
			t.expect(info.New.KoiCrate).toBe(true)
			t.expect(info.New.CosmicVault).toBe(false)
			steps(b, 0.1)
			t.expect(b:Inspect().Timers.XpBoost).toBe("29:58")
			-- tiles sit in the grid's page, sized from the design (206 x 232 of 1644 x 652)
			local koi = tile(r, "KoiCrate") :: GuiButton
			t.expect(koi).never.toBeNil()
			t.expect(koi.Size.X.Scale).toBeCloseTo(206 / 1644, 1e-6)
			t.expect(koi.Position.Y.Scale).toBeCloseTo(64 / 652, 1e-6)
			local grid = find(r.Gui, "Screen.Stage.Panel.Grid") :: ScrollingFrame
			local k = grid.AbsoluteSize.Y / 652
			t.expect(math.abs(grid.CanvasSize.Y.Offset - 652 * k)).toBeLessThanOrEqual(1)
			t.expect(koi:GetAttribute(InventoryScreen.RuntimeAttribute)).toBe(true)
			-- the crate tile shows the real crate model; the consumable its picture
			t.expect(koi:FindFirstChild("CrateIcon", true)).never.toBeNil()
			local xp = tile(r, "XpBoost") :: GuiButton
			local icon = xp:FindFirstChild("ItemIcon", true) :: ImageLabel
			t.expect(icon).never.toBeNil()
			t.expect(string.sub(icon.Image, 1, 13)).toBe("rbxassetid://")
			t.expect(b:GetDefault()).toBe(koi)
			done(r)
		end)

		t.it("updates counts and NEW in place; rebuilds (drying the old page) only when the item set changes", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			local koi = tile(r, "KoiCrate")
			b:SetState(state({ Crates = { KoiCrate = 2, StreetPaint = 12, NeonArcade = 6, CosmicVault = 1 }, New = {}, Coins = 50000 }))
			t.expect(tile(r, "KoiCrate")).toBe(koi) -- same instance: no rebuild
			t.expect(b:Inspect().Counts.KoiCrate).toBe("\u{00D7}2")
			t.expect(b:Inspect().Order[1]).toBe("KoiCrate") -- steady order while shown
			t.expect(b:Inspect().Sections[1].Count).toBe("21")
			steps(b, 0.3)
			t.expect(b:Inspect().New.KoiCrate).toBe(false) -- NEW shrank away
			t.expect(b:Inspect().Coins).never.toBe("50,000") -- still ticking up
			steps(b, 0.4)
			t.expect(b:Inspect().Coins).toBe("50,000")
			b:SetState(state({ Crates = { StreetPaint = 12, NeonArcade = 6, CosmicVault = 1 }, New = {} }))
			local info = b:Inspect()
			t.expect(info.Tiles).toBe(6)
			t.expect(info.Pages).toBe(2) -- the old page dries while the new one lands
			steps(b, 0.4)
			t.expect(b:Inspect().Pages).toBe(1)
			t.expect(tile(r, "KoiCrate")).toBeNil()
			done(r)
		end)

		t.it("switches tabs from the buttons and Q / E style cycling", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			UiFx.Activate(find(r.Gui, "Screen.Stage.Tabs.CratesBtn") :: Instance)
			local info = b:Inspect()
			t.expect(info.Tab).toBe("Crate")
			t.expect(info.Tiles).toBe(4)
			t.expect(info.Wells).toBe(10)
			t.expect(#info.Sections).toBe(1)
			b:CycleTab(1)
			t.expect(b:Inspect().Tab).toBe("Consumable")
			t.expect(b:Inspect().Tiles).toBe(3)
			b:CycleTab(1)
			t.expect(b:Inspect().Tab).toBe("All")
			b:CycleTab(-1)
			t.expect(b:Inspect().Tab).toBe("Consumable")
			-- a tab with nothing shows the empty notice
			b:SetState(state({ Consumables = {} }))
			t.expect(b:Inspect().Empty).toBe(true)
			t.expect(b:Inspect().Tiles).toBe(0)
			done(r)
		end)

		t.it("plays the entrance: hidden at the reveal, everything at rest after it", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			b:Step(0)
			local koi = tile(r, "KoiCrate") :: GuiButton
			local body = koi:FindFirstChild("Body") :: GuiObject
			t.expect(body.Visible).toBe(false)
			t.expect((find(r.Gui, "Screen.Stage.Heading") :: GuiObject).Visible).toBe(false)
			t.expect(b:Inspect().Entrance).toBe(true)
			steps(b, 0.3)
			t.expect(body.Visible).toBe(true) -- the first tile lands at 0.14 s
			steps(b, 3)
			t.expect(b:Inspect().Entrance).toBe(false)
			t.expect((find(r.Gui, "Screen.Stage.Heading") :: GuiObject).Visible).toBe(true)
			t.expect(((find(r.Gui, "Screen.Stage.Panel") :: Instance):FindFirstChild("Pose") :: UIScale).Scale).toBeCloseTo(1, 1e-3)
			t.expect(((body :: Instance):FindFirstChild("Pose") :: UIScale).Scale).toBeCloseTo(1, 1e-3)
			done(r)
		end)
	end)

	t.describe("crate card", function()
		t.it("opens from a tile: Seen, odds, locks, OPEN xN and the throw", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			UiFx.Activate(tile(r, "KoiCrate") :: Instance)
			t.expect(has(r.Calls, "Seen KoiCrate")).toBe(true)
			t.expect(b:IsCardOpen()).toBe(true)
			t.expect(b:CardItem()).toBe("KoiCrate")
			t.expect(b:Inspect().Bursts).toBe(1) -- ink behind the pressed tile
			steps(b, 1)
			local info = b:Inspect()
			t.expect(info.Card.Title).toBe("KOI CRATE")
			t.expect(info.Card.Own).toBe("YOU OWN \u{00D7}7")
			t.expect(info.Card.Model).toBe(true)
			t.expect(info.Locks.Open10Btn.Locked).toBe(true)
			t.expect(info.Locks.Open10Btn.Text).toBe("NEED 3 MORE")
			t.expect(info.Locks.Open5Btn.Locked).toBe(false)
			local odds = card(r, "CrateView.Odds.Row1.Pct.Text") :: TextLabel
			t.expect(odds.Text).toBe("35%")
			local fill = card(r, "CrateView.Odds.Row5.Track.Fill") :: GuiObject
			t.expect(fill.Size.X.Scale).toBeCloseTo(6 / 35, 1e-3)
			t.expect((card(r, "CrateView.Buttons.Open10Btn.Lock") :: GuiObject).Visible).toBe(true)
			-- a locked OPEN shakes and sends nothing
			UiFx.Activate(card(r, "CrateView.Buttons.Open10Btn"))
			t.expect(has(r.Calls, "Open KoiCrate 10")).toBe(false)
			-- OPEN x5 goes out; every OPEN locks until the answer
			UiFx.Activate(card(r, "CrateView.Buttons.Open5Btn"))
			t.expect(has(r.Calls, "Open KoiCrate 5")).toBe(true)
			t.expect(b:Inspect().Sending).toBe("Open")
			t.expect(b:Inspect().Locks.Open1Btn.Locked).toBe(true)
			UiFx.Activate(card(r, "CrateView.Buttons.Open1Btn"))
			t.expect(has(r.Calls, "Open KoiCrate 1")).toBe(false)
			local seconds = b:Throw("KoiCrate")
			t.expect(seconds).toBeGreaterThan(0.5)
			t.expect(b:IsCardOpen()).toBe(false)
			t.expect(b:Inspect().Card.Throwing).toBe(true)
			t.expect(b:Inspect().Sending).toBeNil()
			steps(b, seconds + 0.05)
			t.expect(b:Inspect().Card).toBeNil()
			t.expect((card(r, "CrateView.Showcase") :: GuiObject).ClipsDescendants).toBe(true) -- restored
			t.expect(b:Throw("KoiCrate")).toBe(0)
			done(r)
		end)

		t.it("locks every OPEN while busy, shows a refusal's text, closes from the dim / Back / CloseCard", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state({ Busy = true }))
			t.expect(b:OpenCard("StreetPaint")).toBe(true)
			steps(b, 0.5)
			local info = b:Inspect()
			t.expect(info.Locks.Open10Btn.Text).toBe("OPENING")
			t.expect(info.Locks.Open1Btn.Locked).toBe(true)
			b:SetState(state({ Busy = false }))
			t.expect(b:Inspect().Locks.Open10Btn.Locked).toBe(false)
			UiFx.Activate(card(r, "CrateView.Buttons.Open10Btn"))
			b:Feedback("OpenRefused", "StreetPaint", "Your crates are still opening")
			t.expect(b:Inspect().Notice).toBe("Your crates are still opening")
			t.expect((card(r, "CrateView.Hint.Text") :: TextLabel).Text).toBe("Your crates are still opening")
			t.expect(b:Inspect().Locks.Open10Btn.Locked).toBe(false)
			steps(b, 3.2)
			t.expect(b:Inspect().Notice).toBeNil()
			-- BACK closes the card first, the screen next
			UiFx.Activate(find(r.Gui, "Screen.Stage.BackBtn") :: Instance)
			t.expect(b:IsCardOpen()).toBe(false)
			t.expect(has(r.Calls, "Back")).toBe(false)
			steps(b, 0.5)
			t.expect(b:Inspect().Card).toBeNil()
			UiFx.Activate(find(r.Gui, "Screen.Stage.BackBtn") :: Instance)
			t.expect(has(r.Calls, "Back")).toBe(true)
			done(r)
		end)

		t.it("CONTENTS lists every skin best first with its %, OWNED rows, and goes back", function()
			local r = rig(true)
			local b = r.Binder
			local owned = { InkAK_RicePaper = true }
			b:SetState(state({ OwnedSkins = owned }))
			b:OpenCard("KoiCrate")
			steps(b, 0.5)
			UiFx.Activate(card(r, "CrateView.Buttons.ContentsBtn"))
			steps(b, 1)
			local info = b:Inspect()
			t.expect(info.Card.View).toBe("Contents")
			t.expect(info.Card.Rows).toBe(17)
			local list = card(r, "ContentsView.List") :: ScrollingFrame
			local first = list:FindFirstChild("Tier_Legendary") :: Instance
			t.expect(first).never.toBeNil()
			t.expect((find(first, "Info.Text") :: TextLabel).Text).toBe("6%  \u{00B7}  2 skins")
			local rice = list:FindFirstChild("Skin_InkAK_RicePaper") :: Instance
			t.expect((find(rice, "Pct.Text") :: TextLabel).Text).toBe("8.75%")
			t.expect((find(rice, "Owned") :: GuiObject).Visible).toBe(true)
			local koi = list:FindFirstChild("Skin_InkAK_KoiPond") :: Instance
			t.expect((find(koi, "Owned") :: GuiObject).Visible).toBe(false)
			t.expect(list.CanvasSize.Y.Offset).toBeGreaterThan(list.AbsoluteSize.Y)
			t.expect((card(r, "ContentsView.Sub.Text") :: TextLabel).Text).toBe("Koi Crate  \u{00B7}  12 skins  \u{00B7}  odds per crate")
			UiFx.Activate(card(r, "ContentsView.BackPill"))
			t.expect(b:Inspect().Card.View).toBe("Crate")
			t.expect((card(r, "CrateView") :: GuiObject).Visible).toBe(true)
			b:CloseCard()
			steps(b, 0.5)
			t.expect(list:FindFirstChild("Skin_InkAK_RicePaper")).toBeNil() -- rows go with the card
			done(r)
		end)
	end)

	t.describe("consumable card", function()
		t.it("shows the boost bar, sends USE, stamps ACTIVE! and closes itself", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state({ Boosts = { Xp = NOW + 24 * 60 + 13 } }))
			b:OpenCard("XpBoost")
			steps(b, 0.5)
			local info = b:Inspect()
			t.expect(info.Card.View).toBe("Consumable")
			t.expect(info.Card.Title).toBe("2\u{00D7} XP BOOST")
			t.expect(string.sub(info.Card.Status, 1, 6)).toBe("ACTIVE")
			t.expect((card(r, "ConsumableView.What.Desc.Text") :: TextLabel).Text).toBe(
				"Double XP from every match you play for 30 minutes. Using another adds 30 more minutes."
			)
			UiFx.Activate(card(r, "ConsumableView.UseBtn"))
			t.expect(has(r.Calls, "Use XpBoost nil")).toBe(true)
			t.expect(b:Inspect().Locks.UseBtn.Locked).toBe(true)
			b:Feedback("Used", "XpBoost")
			steps(b, 0.3)
			t.expect(b:Inspect().Card.Used).toBe(true)
			t.expect((card(r, "ConsumableView.Stamp") :: GuiObject).Visible).toBe(true)
			t.expect((card(r, "ConsumableView.Stamp.Title.Text") :: TextLabel).Text).toBe("ACTIVE!")
			steps(b, 1.7)
			t.expect(b:Inspect().Card).toBeNil()
			done(r)
		end)

		t.it("Quest Reroll: no bar, a refusal's text in its place, REROLLED! on use", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:OpenCard("QuestReroll")
			steps(b, 0.5)
			t.expect(b:Inspect().Card.Status).toBeNil()
			UiFx.Activate(card(r, "ConsumableView.UseBtn"))
			b:Feedback("UseRefused", "QuestReroll", "Every quest is already done")
			t.expect(b:Inspect().Card.Status).toBe("Every quest is already done")
			steps(b, 3.2)
			t.expect(b:Inspect().Card.Status).toBeNil()
			UiFx.Activate(card(r, "ConsumableView.UseBtn"))
			b:Feedback("Used", "QuestReroll")
			t.expect((card(r, "ConsumableView.Stamp.Title.Text") :: TextLabel).Text).toBe("REROLLED!")
			done(r)
		end)
	end)

	t.describe("lifecycle", function()
		t.it("PunchCount only punches; Reset closes the card at once; Destroy leaves no runtime instance", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PunchCount("KoiCrate")
			steps(b, 0.1)
			t.expect(b:Inspect().Counts.KoiCrate).toBe("\u{00D7}7")
			b:OpenCard("NeonArcade")
			steps(b, 0.2)
			b:Reset()
			t.expect(b:Inspect().Card).toBeNil()
			t.expect(b:IsCardOpen()).toBe(false)
			t.expect((find(r.Gui, "Screen.PopupDim") :: GuiObject).Visible).toBe(false)
			b:Destroy()
			for _, descendant in r.Gui:GetDescendants() do
				if descendant:GetAttribute(InventoryScreen.RuntimeAttribute) == true and not descendant:IsA("UIScale") then
					t.fail("runtime instance left: " .. descendant:GetFullName())
				end
			end
			r.Folder:Destroy()
		end)

		t.it("never leaves anything in the designer template", function()
			local source = template() :: ScreenGui
			for _, descendant in source:GetDescendants() do
				if descendant:GetAttribute(InventoryScreen.RuntimeAttribute) ~= nil then
					t.fail("runtime instance in the template: " .. descendant:GetFullName())
				end
			end
			t.expect(ServerStorage:FindFirstChild("InventoryScreenSpec")).toBeNil()
		end)
	end)
end

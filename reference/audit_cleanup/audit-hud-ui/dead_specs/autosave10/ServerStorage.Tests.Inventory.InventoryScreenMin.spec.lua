--!strict
--[[
	Inventory/InventoryScreenMin (2026-10-29, Lobby Minimal; plan reference/lobby_minimal/screens/inventory/NOTES.md,
	record reference/lobby_minimal/build/inventory/CHANGES.md): the minimal Inventory's binder
	(InventoryController.InventoryScreenMin, picked by the InventoryScreen dispatcher when the ScreenGui has a
	"Minimal" frame and MinimalStyle.isMinimal()) on a non-Archivable ScreenGui in ServerStorage holding a clone of the
	Minimal frame (StarterGui.UI.InventoryScreen.Minimal once swapped in, else Drafts.LobbyMinimal.InventoryScreen) plus
	a stand-in "Screen". Covers the dispatcher (and its rollback switch), tabs + totals + NEW, the panel per item, the
	user's x1 / x5 / x10-or-max rule on real buttons, odds by rarity, every skin, sending / busy / refused / timeout,
	boosts (Use -> Add 30 min -> Maxed, the live timer), the quest picker (Use with the picked slot), NEW cleared on
	leave, count ticks, used-up items, empty tabs, Back (K2 then Back), phone layout, Reset / Destroy, and that the
	template is never touched. The binder's clock only moves with Step(dt), so every check is deterministic.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local NOW = 1_800_000_000
local FOLDER = "InventoryScreenMinSpec"
local TIMES = "\u{00D7}"

local function template(): Frame?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("InventoryScreen")
	local liveMin = if live ~= nil then live:FindFirstChild("Minimal") else nil
	if liveMin ~= nil and liveMin:IsA("Frame") then
		return liveMin
	end
	local drafts = ui:FindFirstChild("Drafts")
	local lm = if drafts ~= nil then drafts:FindFirstChild("LobbyMinimal") else nil
	local holder = if lm ~= nil then lm:FindFirstChild("InventoryScreen") else nil
	local draft = if holder ~= nil then holder:FindFirstChild("Minimal") else nil
	return if draft ~= nil and draft:IsA("Frame") then draft else nil
end

local function styleModule(): ModuleScript?
	local config = ReplicatedStorage:FindFirstChild("Shared") and ReplicatedStorage.Shared:FindFirstChild("Config")
	local m = if config ~= nil then config:FindFirstChild("MinimalStyle") else nil
	return if m ~= nil and m:IsA("ModuleScript") then m else nil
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

local QUESTS = {
	Enabled = true,
	Week = 1,
	ResetsAt = NOW + 100000,
	Slots = {
		{ Tier = "Easy", Text = "Splat 25 opponents", Target = 25, Progress = 25, Reward = { Kind = "Coins", Amount = 250 }, Done = true },
		{ Tier = "Medium", Text = "Win 3 TDM matches", Target = 3, Progress = 1, Reward = { Kind = "Coins", Amount = 300 }, Done = false },
		{ Tier = "Hard", Text = "Ink 5,000 points of turf", Target = 5000, Progress = 2140, Reward = { Kind = "Coins", Amount = 500 }, Done = false },
	},
}

local function state(overrides: { [string]: any }?): any
	local s = {
		Crates = { KoiCrate = 7, StreetPaint = 12, NeonArcade = 3, CosmicVault = 1 },
		Consumables = { XpBoost = 3, CoinBoost = 2, QuestReroll = 1 },
		Boosts = {},
		Now = NOW,
		Coins = 133711,
		Gems = 0,
		OwnedSkins = {},
		New = { KoiCrate = true },
		Busy = false,
		Quests = QUESTS,
	}
	for k, v in overrides or {} do
		(s :: any)[k] = v
	end
	return s
end

type Rig = { Binder: any, Gui: ScreenGui, Calls: { string }, Folder: Folder }

local Dispatcher: any, InventoryModel: any, UiFx: any, Kit: any = nil, nil, nil, nil

local function rig(shown: boolean?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = Instance.new("ScreenGui")
	gui.Name = "InventoryScreen"
	gui.Archivable = false
	gui.Enabled = shown == true
	local old = Instance.new("Frame")
	old.Name = "Screen"
	old.Parent = gui
	local min = (template() :: Frame):Clone()
	min.Archivable = false
	min.Parent = gui
	gui.Parent = folder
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

local PANEL = "Minimal.Canvas.Shell.Content.Panel.Body."
local function press(r: Rig, path: string)
	local button = find(r.Gui, path)
	assert(button ~= nil, "no " .. path)
	UiFx.Activate(button)
end
local function use(r: Rig, i: number)
	press(r, PANEL .. "Foot.Use_" .. i)
end
local function labels(b: any): { string }
	local out = {}
	for _, btn in b:Inspect().Panel.Buttons do
		table.insert(out, btn.Text)
	end
	return out
end
local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

return function(t: TestKit.Context)
	if template() == nil or styleModule() == nil or Controllers.InventoryController:FindFirstChild("InventoryScreenMin") == nil then
		t.skip("InventoryScreenMin (the Minimal template, MinimalStyle or the binder is not in this place)", function() end)
		return
	end
	Dispatcher = require(Controllers.InventoryController.InventoryScreen)
	InventoryModel = require(Controllers.InventoryController.InventoryModel)
	UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
	Kit = require(StarterPlayer.StarterPlayerScripts.Client.UI.MinimalKit)

	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("dispatcher", function()
		t.it("binds the Minimal frame with Min (hiding Screen) and steps back to V2 / V1 with LobbyStyle = Current", function()
			local r = rig()
			t.expect(Dispatcher.designOf(r.Gui)).toBe("Min")
			t.expect(Dispatcher.moduleFor(r.Gui).Name).toBe("InventoryScreenMin")
			local i = r.Binder:Inspect()
			t.expect(i.Design).toBe("Min")
			t.expect(i.ScreenHidden).toBe(true)
			local style = styleModule() :: ModuleScript
			local before = style:GetAttribute("LobbyStyle")
			style:SetAttribute("LobbyStyle", "Current")
			local ok, design = pcall(Dispatcher.designOf, r.Gui)
			style:SetAttribute("LobbyStyle", before)
			t.expect(ok).toBe(true)
			t.expect(design).never.toBe("Min")
			local old = r.Gui:FindFirstChild("Screen") :: GuiObject
			r.Binder:Destroy()
			t.expect(old.Visible).toBe(true)
			r.Folder:Destroy()
		end)
	end)

	t.describe("tabs and panel", function()
		t.it("opens on Crates (NEW first, then by value) with the first crate in the panel", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			local i = b:Inspect()
			t.expect(i.Tab).toBe("Crate")
			t.expect(i.Order.Crate).toEqual({ "KoiCrate", "CosmicVault", "NeonArcade", "StreetPaint" })
			t.expect(i.Order.Consumable).toEqual({ "XpBoost", "CoinBoost", "QuestReroll" })
			t.expect(string.find(i.TabText[1], "Crates", 1, true)).toBe(1)
			t.expect(string.find(i.TabText[1], ">23<", 1, true) ~= nil).toBe(true)
			t.expect(string.find(i.TabText[1], "\u{2022}", 1, true) ~= nil).toBe(true)
			t.expect(string.find(i.TabText[2], ">6<", 1, true) ~= nil).toBe(true)
			t.expect(i.Selected).toBe("KoiCrate")
			t.expect(i.Panel.Title).toBe("Koi Crate")
			t.expect(i.Panel.Count).toBe(TIMES .. "7")
			t.expect(i.Panel.Label).toBe("YOUR ODDS")
			t.expect(labels(b)).toEqual({ "Open " .. TIMES .. "1", "Open " .. TIMES .. "5", "Open " .. TIMES .. "7" })
			t.expect(i.Panel.Rows).toEqual({ "Legendary 6%", "Epic 11%", "Rare 18%", "Uncommon 30%", "Common 35%" })
			t.expect(i.Counts.StreetPaint).toBe(TIMES .. "12")
			t.expect(i.New.KoiCrate).toBe(true)
			t.expect(i.Coins).toBe("133,711")
			t.expect(i.Cards).toBe(7)
			t.expect(i.PanelShown).toBe(true)
			done(r)
		end)

		t.it("follows the user's x1 / x5 / x10 rule (your max under 10) on the real buttons", function()
			local cases = {
				[12] = { 1, 5, 10 },
				[10] = { 1, 5, 10 },
				[7] = { 1, 5, 7 },
				[6] = { 1, 5, 6 },
				[5] = { 1, 5 },
				[3] = { 1, 3 },
				[2] = { 1, 2 },
				[1] = { 1 },
			}
			local r = rig(true)
			local b = r.Binder
			for n, want in cases do
				b:SetState(state({ Crates = { KoiCrate = n } }))
				local expected = {}
				for _, k in want do
					table.insert(expected, "Open " .. TIMES .. k)
				end
				t.expect(labels(b)).toEqual(expected)
				for _, btn in b:Inspect().Panel.Buttons do
					t.expect(btn.Kind).toBe("Primary")
					t.expect(btn.H >= 44).toBe(true)
				end
			end
			done(r)
		end)

		t.it("lists every skin with its own chance and OWNED, and CloseCard steps back", function()
			local r = rig(true)
			local b = r.Binder
			local skins = InventoryModel.minSkins("KoiCrate", {})
			local owned = {}
			for _, s in skins do
				if s.Name == "Bamboo" then
					owned[s.SkinId] = true
				end
			end
			b:SetState(state({ OwnedSkins = owned }))
			b:PlayEntrance()
			steps(b, 0.5)
			t.expect(b:IsCardOpen()).toBe(false)
			press(r, PANEL .. "Main.AllSkins")
			steps(b, 0.3)
			local i = b:Inspect()
			t.expect(i.Panel.View).toBe("List")
			t.expect(b:IsCardOpen()).toBe(true)
			t.expect(#i.Panel.Skins).toBe(12)
			t.expect(i.Panel.Skins[1].Pct).toBe("3%")
			local bamboo = nil
			for _, s in i.Panel.Skins do
				if s.Name == "Bamboo" then
					bamboo = s
				end
			end
			t.expect(bamboo).never.toBeNil()
			t.expect(bamboo.Owned).toBe(true)
			t.expect(bamboo.Pct).toBe("8.75%")
			t.expect(#labels(b)).toBe(3) -- the buttons stay under the list
			b:CloseCard()
			steps(b, 0.3)
			t.expect(b:Inspect().Panel.View).toBe("Main")
			t.expect(b:IsCardOpen()).toBe(false)
			done(r)
		end)
	end)

	t.describe("opening crates", function()
		t.it("sends Open with the count, spins the pressed button and greys the others; Throw frees them", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			use(r, 2)
			t.expect(has(r.Calls, "Open KoiCrate 5")).toBe(true)
			local i = b:Inspect()
			t.expect(i.Sending).toBe("Open")
			t.expect(i.Panel.Buttons[2].Sending).toBe(true)
			t.expect(i.Panel.Buttons[1].Kind).toBe("Disabled")
			use(r, 3)
			t.expect(has(r.Calls, "Open KoiCrate 7")).toBe(false)
			t.expect(b:Throw("KoiCrate")).toBe(0)
			t.expect(b:Inspect().Sending).toBeNil()
			done(r)
		end)

		t.it("says why while busy, on a refusal and after the send timeout", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state({ Busy = true }))
			b:PlayEntrance()
			steps(b, 0.5)
			local i = b:Inspect()
			for _, btn in i.Panel.Buttons do
				t.expect(btn.Kind).toBe("Disabled")
			end
			t.expect(string.find(i.Panel.Where, "opening on the plate", 1, true) ~= nil).toBe(true)
			use(r, 1)
			t.expect(#r.Calls).toBe(0)
			t.expect(b:Inspect().Panel.Notice).toBe("Wait for your crates to finish.")
			steps(b, 3.2)
			t.expect(b:Inspect().Panel.Notice).toBeNil()
			b:SetState(state())
			use(r, 1)
			t.expect(has(r.Calls, "Open KoiCrate 1")).toBe(true)
			b:Feedback("OpenRefused", "KoiCrate", "No answer from the server. Try again")
			i = b:Inspect()
			t.expect(i.Sending).toBeNil()
			t.expect(i.Panel.Where).toBe("No answer from the server. Try again")
			steps(b, 3.2)
			use(r, 1)
			t.expect(b:Inspect().Sending).toBe("Open")
			steps(b, 4.2)
			t.expect(b:Inspect().Sending).toBeNil()
			done(r)
		end)

		t.it("ticks a count down (K8) when it changes on screen, and drops a used-up crate", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			b:SetState(state({ Crates = { KoiCrate = 2, StreetPaint = 12, NeonArcade = 3, CosmicVault = 1 }, Coins = 136211 }))
			steps(b, 0.1)
			t.expect(b:Inspect().Counts.KoiCrate).never.toBe(TIMES .. "2")
			steps(b, 0.5)
			local i = b:Inspect()
			t.expect(i.Counts.KoiCrate).toBe(TIMES .. "2")
			t.expect(i.Panel.Count).toBe(TIMES .. "2")
			t.expect(labels(b)).toEqual({ "Open " .. TIMES .. "1", "Open " .. TIMES .. "2" })
			t.expect(i.Coins).toBe("136,211")
			b:SetState(state({ Crates = { StreetPaint = 12, NeonArcade = 3, CosmicVault = 1 } }))
			i = b:Inspect()
			t.expect(i.Order.Crate).toEqual({ "CosmicVault", "NeonArcade", "StreetPaint" })
			t.expect(i.Selected).toBe("CosmicVault")
			t.expect(i.Cards).toBe(6)
			done(r)
		end)
	end)

	t.describe("after the crate frame", function()
		t.it("ticks the count and the coins down when the Inventory comes back (counts held while hidden)", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			b:Reset() -- Hidden: the crate frame is up
			b:SetState(state({ Crates = { KoiCrate = 2, StreetPaint = 12, NeonArcade = 3, CosmicVault = 1 }, Coins = 136211 }))
			steps(b, 0.5)
			local i = b:Inspect()
			t.expect(i.Counts.KoiCrate).toBe(TIMES .. "7")
			t.expect(i.Coins).toBe("133,711")
			b:PlayEntrance() -- Done: shown again
			b:PunchCount("KoiCrate")
			steps(b, 0.15)
			t.expect(b:Inspect().Counts.KoiCrate).never.toBe(TIMES .. "2")
			steps(b, 0.6)
			i = b:Inspect()
			t.expect(i.Counts.KoiCrate).toBe(TIMES .. "2")
			t.expect(i.Panel.Count).toBe(TIMES .. "2")
			t.expect(i.Coins).toBe("136,211")
			t.expect(i.Selected).toBe("KoiCrate")
			done(r)
		end)
	end)

	t.describe("consumables", function()
		t.it("uses a boost, shows its live timer, then offers +30 min and stops at the cap", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			b:CycleTab(1)
			steps(b, 0.4)
			local i = b:Inspect()
			t.expect(i.Tab).toBe("Consumable")
			t.expect(i.Selected).toBe("XpBoost")
			t.expect(i.Panel.Label).toBe("WHAT IT DOES")
			t.expect(labels(b)).toEqual({ "Use" })
			t.expect(i.Panel.Status).toBe("NOT ACTIVE 30:00")
			use(r, 1)
			t.expect(has(r.Calls, "Use XpBoost nil")).toBe(true)
			b:Feedback("Used", "XpBoost")
			steps(b, 0.3)
			t.expect(string.find(b:Inspect().Toast or "", "XP Boost on", 1, true) ~= nil).toBe(true)
			b:SetState(state({ Consumables = { XpBoost = 2, CoinBoost = 2, QuestReroll = 1 }, Boosts = { Xp = NOW + 1800 } }))
			i = b:Inspect()
			t.expect(labels(b)).toEqual({ "Add 30 min" })
			t.expect(i.Panel.Status).toBe("ACTIVE 30:00")
			steps(b, 1.0)
			i = b:Inspect()
			t.expect(i.Panel.Status).toBe("ACTIVE 29:59")
			t.expect(i.Meta.XpBoost).toBe("Active \u{00B7} 29:59")
			t.expect(i.Counts.XpBoost).toBe(TIMES .. "2")
			b:SetState(state({ Boosts = { Xp = NOW + 36000 } }))
			i = b:Inspect()
			t.expect(labels(b)).toEqual({ "Maxed (10 h)" })
			t.expect(i.Panel.Buttons[1].Kind).toBe("Disabled")
			local before = #r.Calls
			use(r, 1)
			t.expect(#r.Calls).toBe(before)
			done(r)
		end)

		t.it("rerolls the quest the player picks (finished quests can't be picked)", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			t.expect(b:OpenCard("QuestReroll")).toBe(true)
			steps(b, 0.3)
			t.expect(b:Inspect().Tab).toBe("Consumable")
			t.expect(labels(b)).toEqual({ "Choose a quest" })
			use(r, 1)
			steps(b, 0.3)
			local i = b:Inspect()
			t.expect(i.Panel.View).toBe("Picker")
			t.expect(b:IsCardOpen()).toBe(true)
			t.expect(#i.Panel.Quests).toBe(3)
			t.expect(labels(b)).toEqual({ "Reroll" })
			t.expect(i.Panel.Buttons[1].Kind).toBe("Disabled")
			press(r, PANEL .. "Picker.Quests.Quest_1.Hit")
			t.expect(b:Inspect().Panel.Notice).toBe("That quest is already done.")
			local before = #r.Calls
			use(r, 1)
			t.expect(#r.Calls).toBe(before)
			press(r, PANEL .. "Picker.Quests.Quest_2.Hit")
			t.expect(b:Inspect().Panel.Buttons[1].Kind).toBe("Primary")
			use(r, 1)
			t.expect(has(r.Calls, "Use QuestReroll 2")).toBe(true)
			b:Feedback("Used", "QuestReroll")
			steps(b, 0.3)
			t.expect(b:Inspect().Panel.View).toBe("Main")
			done(r)
		end)
	end)

	t.describe("NEW, empty tabs, Back", function()
		t.it("clears NEW when the player leaves an item they saw", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			t.expect(b:Inspect().New.KoiCrate).toBe(true)
			press(r, "Minimal.Canvas.Shell.Content.Grid.Card_StreetPaint.Hit")
			steps(b, 0.3)
			t.expect(has(r.Calls, "Seen KoiCrate")).toBe(true)
			local i = b:Inspect()
			t.expect(i.Selected).toBe("StreetPaint")
			t.expect(i.New.KoiCrate).toBe(false)
			t.expect(labels(b)).toEqual({ "Open " .. TIMES .. "1", "Open " .. TIMES .. "5", "Open " .. TIMES .. "10" })
			done(r)
		end)

		t.it("shows one line and one action on an empty tab", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state({ Crates = {}, New = {} }))
			b:PlayEntrance()
			steps(b, 0.5)
			t.expect(b:Inspect().Tab).toBe("Consumable") -- an empty Crates tab hands over on open
			b:SetTab("Crate")
			steps(b, 0.4)
			local i = b:Inspect()
			t.expect(i.Tab).toBe("Crate")
			t.expect(i.PanelShown).toBe(false)
			t.expect(string.find(i.Empty.Line, "No crates yet", 1, true)).toBe(1)
			t.expect(i.Empty.Action).toBe("See consumables (6)")
			press(r, "Minimal.Canvas.Shell.Content.Empty.Action")
			steps(b, 0.4)
			t.expect(b:Inspect().Tab).toBe("Consumable")
			b:SetState(state({ Crates = {}, Consumables = {}, New = {} }))
			steps(b, 0.4)
			i = b:Inspect()
			t.expect(i.Empty.Action).toBe("Back to lobby")
			press(r, "Minimal.Canvas.Shell.Content.Empty.Action")
			steps(b, 0.4)
			t.expect(has(r.Calls, "Back")).toBe(true)
			done(r)
		end)

		t.it("Back plays K2, then goes Back", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			press(r, "Minimal.Canvas.Shell.Top.Back")
			t.expect(has(r.Calls, "Back")).toBe(false)
			steps(b, 0.3)
			t.expect(has(r.Calls, "Back")).toBe(true)
			done(r)
		end)
	end)

	t.describe("devices and lifecycle", function()
		t.it("lays out for phones (2 columns, no big picture, 44 px taps) and back", function()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			b:SetMode("Phone")
			local i = b:Inspect()
			t.expect(i.Mode).toBe("Phone")
			t.expect(i.Panel.PictureShown).toBe(false)
			local card = find(r.Gui, "Minimal.Canvas.Shell.Content.Grid.Card_StreetPaint") :: GuiObject
			local w, h = Kit.size(card)
			t.expect(w).toBe(256)
			t.expect(h).toBe(196)
			t.expect(card:GetAttribute("DesignX")).toBe(268)
			t.expect(card:GetAttribute("DesignY")).toBe(208)
			for _, btn in i.Panel.Buttons do
				t.expect(btn.H >= 44).toBe(true)
			end
			local _, linkH = Kit.size(find(r.Gui, PANEL .. "Main.AllSkins"))
			t.expect(linkH >= 44).toBe(true)
			local _, backH = Kit.size(find(r.Gui, "Minimal.Canvas.Shell.Top.Back"))
			t.expect(backH >= 44).toBe(true)
			b:SetMode("Desktop")
			t.expect(b:Inspect().Panel.PictureShown).toBe(true)
			done(r)
		end)

		t.it("Reset closes the sub-views; Destroy leaves no runtime parts and never touches the template", function()
			local tpl = template() :: Frame
			local count = #tpl:GetDescendants()
			local r = rig(true)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(b, 0.5)
			press(r, PANEL .. "Main.AllSkins")
			steps(b, 0.3)
			use(r, 1)
			b:Reset()
			local i = b:Inspect()
			t.expect(i.Panel.View).toBe("Main")
			t.expect(i.Sending).toBeNil()
			t.expect(i.Entered).toBe(false)
			local min = r.Gui:FindFirstChild("Minimal") :: Frame
			done(r)
			for _, d in min:GetDescendants() do
				t.expect(d:GetAttribute("InventoryRuntime")).toBeNil()
			end
			t.expect(#tpl:GetDescendants()).toBe(count)
			for _, d in tpl:GetDescendants() do
				if d:IsA("GuiObject") and d.Parent ~= nil and d.Parent:FindFirstChildOfClass("UIListLayout") == nil then
					t.expect(d.AnchorPoint == Vector2.new(0.5, 0.5)).toBe(true)
				end
				t.expect(d:GetAttribute("InventoryRuntime")).toBeNil()
				t.expect(d:GetAttribute("InventoryGroup")).toBeNil()
			end
		end)
	end)
end

--!strict
--[[
	Equip/EquipViewV5 (2026-11-08, GameLoadout; reference/game_loadout/build/CHANGES.md): the user's Figma GameLoadout
	1848:98. EquipController.EquipViewV5, required directly, bound to a script-free, disabled, non-Archivable copy of the V5
	template (StarterGui.UI.EquipScreen when its Version is "GameLoadout", else StarterGui.UI.Drafts.EquipScreen_V5) in a
	non-Archivable ServerStorage folder, driven by an EquipModel draft state the way EquipController drives it. The binder's
	clock only moves with view:Step(now, dt); buttons are pressed with UiFx.Activate and hovered with UiFx's own events.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Controller = Controllers.EquipController
local Dispatcher = require(Controller.EquipView) :: any
local EquipController = require(Controller) :: any
local EquipViewV4 = require(Controller.EquipViewV4) :: any
local EquipViewV5 = require(Controller.EquipViewV5) :: any
local EquipModel = require(Controller.EquipModel) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) :: any

local FOLDER = "EquipViewV5Spec"
local RUNTIME = "EquipV5Runtime"
local VERSION = "GameLoadout"
local JOIN, RESPAWN = 0.5, 0.25
local GONE = 0.3
local T0 = 100
local DT = 1 / 60
local HEADER = "Map: Spec Arena"
local LIST_W, LIST_H = 1400, 640
local CARD, STEP = 175, 203
local TIERS = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("EquipScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == VERSION then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_V5") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- the design before this one (parked after the swap, live before it)
local function templateV4(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_V4") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	local live = ui:FindFirstChild("EquipScreen")
	return if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "LoadoutSelectNew" then live else nil
end

local function find(root: Instance?, path: string): Instance?
	local current: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

local function contract(): { string }
	local paths = {
		"Title.MapName.Text", "Title.MapName.Shadow", "Title.Subtitle.Text", "Title.Phone", "Slots.Phone", "Slots.Glow",
		"Slots.SlotLabel.SlotType", "Slots.SlotLabel.Status", "List", "Random.Phone", "Random.Group.Pose", "Random.Group.Panel",
		"Random.Group.SplatLeft", "Random.Group.SplatRight", "Random.Group.Label", "Random.Group.Hit", "Toast.Bar", "Toast.Label",
		"Toast.Phone", "Countdown.Phone", "Countdown.Ring", "Countdown.Number.Text", "Countdown.Number.Shadow", "Countdown.Caption", "Templates.Card.Render", "Templates.Card.Title.Text", "Templates.Card.Title.Shadow",
		"Templates.Card.Normal.Shade", "Templates.Card.Normal.Texture", "Templates.Card.Highlight.Shade",
		"Templates.Card.Normal.Texture.Accent", "Templates.Card.Highlight.Texture.Accent",
		"Templates.Card.Highlight.Texture", "Templates.Card.Lock.Shade", "Templates.Card.Lock.Padlock",
		"Templates.Card.Lock.Price.Coin", "Templates.Card.Lock.Price.Amount",
		"Templates.Card.LegendaryShine", "Templates.Card.LegendaryShine.Band", "Templates.Card.LegendaryShineHover", "Templates.Card.LegendaryShineHover.Band",
	}
	for i = 1, 4 do
		for _, part in { "Base", "Base.HoverOutline", "Border", "Panel", "Render", "Key" } do
			table.insert(paths, "Slots.Slot" .. i .. "." .. part)
		end
	end
	for _, look in { "Normal", "Highlight" } do
		for _, tier in TIERS do
			table.insert(paths, "Templates.Card." .. look .. ".RaritiesBackground." .. tier)
			table.insert(paths, "Templates.Card." .. look .. ".RaritiesMain." .. tier)
		end
	end
	return paths
end

local KIND = { InkAK = "Gun", InkBurstRifle = "Gun", InkShotgun = "Gun", InkSniper = "Gun", InkPistol = "Gun", InkRPG = "Gun", InkGrenade = "Tall", TidalSlam = "Icon", InkTempest = "Icon" }
local OWNED = { Primary = { "InkAK", "InkBurstRifle", "InkShotgun" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade", "InkRPG" }, Special = { "TidalSlam", "InkTempest" } }
local ALL = { Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade", "InkRPG" }, Special = { "TidalSlam", "InkTempest" } }
local PRICES = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 }

local function loadouts(): { any }
	local list = {}
	for i = 1, 4 do
		list[i] = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	end
	return list
end

local function state(extra: { [string]: any }?): any
	local input: { [string]: any } = { Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = ALL, Prices = PRICES, NoRandom = true }
	for k, v in extra or {} do
		input[k] = v
	end
	return EquipModel.draft(input :: any)
end

local function blank(extra: { [string]: any }?): any
	local input: { [string]: any } = { Blank = true }
	for k, v in extra or {} do
		input[k] = v
	end
	return state(input)
end

local function withHost(body: (Folder) -> ())
	local host = Instance.new("Folder")
	host.Name = FOLDER
	host.Archivable = false
	host.Parent = ServerStorage
	local ok, err = pcall(body, host)
	pcall(function()
		host:Destroy()
	end)
	if not ok then
		error(err, 0)
	end
end

local function copyOf(source: ScreenGui, host: Instance): ScreenGui
	local gui = ScreenCloner.CloneScreen(source, host)
	gui.Archivable = false
	return gui
end

type World = { Gui: ScreenGui, Content: Frame, View: any, State: any, T: number, Calls: { string }, Roll: number?, Destroyed: boolean }

local function withWorld(s: any, body: (World) -> (), attributes: { [string]: any }?)
	withHost(function(host)
		local source = template()
		assert(source ~= nil, "no GameLoadout template")
		local gui = copyOf(source :: ScreenGui, host)
		for name, value in attributes or {} do
			gui:SetAttribute(name, value)
		end
		local world: any = { Gui = gui, Content = (gui :: any).Screen.Board.Content, State = s, T = T0, Calls = {}, Destroyed = false }
		local options: { [string]: any } = { Ink = Color3.fromRGB(255, 138, 20) }
		for _, name in { "OnPick", "OnSlot" } do
			local call = string.sub(name, 3)
			options[name] = function(value: any)
				table.insert(world.Calls, call .. " " .. tostring(value))
			end
		end
		options.Rng = { NextInteger = function(_self: any, a: number, b: number): number
			return math.clamp(world.Roll or a, a, b)
		end }
		world.View = EquipViewV5.new(gui, options)
		local ok, err = pcall(body, world :: World)
		if not world.Destroyed then
			pcall(function()
				world.View:Destroy()
			end)
		end
		if not ok then
			error(err, 0)
		end
	end)
end

local function stepTo(world: World, at: number)
	while world.T < at do
		local nextT = math.min(world.T + DT, at)
		world.View:Step(nextT, nextT - world.T)
		world.T = nextT
	end
end

local function run(world: World, seconds: number)
	stepTo(world, world.T + seconds)
end

local function open(world: World, mode: string): number
	local at = world.T
	world.View:Open(world.State, { Mode = mode, Header = HEADER }, at)
	return at
end

-- opened and settled, ready for input
local function live(world: World, mode: string?)
	open(world, mode or "Respawn")
	run(world, 0.8)
end

local function indexOf(s: any, step: number, itemId: string): number?
	for k, tile in EquipModel.dChoices(s, step) do
		if tile.Item == itemId then
			return k
		end
	end
	return nil
end

local function pick(world: World, itemId: string): (any, number?, number)
	local s = world.State
	local step = s.Step
	local k = indexOf(s, step, itemId)
	assert(k ~= nil, itemId .. " is not a card of step " .. tostring(step))
	local result = EquipModel.dPick(s, step, itemId)
	assert(result.Ok, "the model refused " .. itemId)
	EquipModel.dSave(s)
	local at = world.T
	return result, world.View:Picked(s, step, k :: number, result, at), at
end

local function card(world: World, itemId: string): GuiButton?
	return ((world.Content :: any).List :: Instance):FindFirstChild("Card_" .. itemId) :: GuiButton?
end

local function joined(list: { any }): string
	local out = {}
	for i = 1, #list do
		out[i] = tostring(list[i])
	end
	return table.concat(out, ",")
end

local function slot(world: World, step: number): GuiButton
	return find(world.Content, "Slots.Slot" .. step) :: GuiButton
end

local function restSize(itemId: string, where: string): Vector2
	local kind = KIND[itemId]
	local box = (EquipViewV5.Boxes :: any)[where][kind]
	local size: Vector2 = (EquipViewV4.PictureSize :: any)[itemId] or (EquipViewV4.KindSize :: any)[kind]
	return size * box.Scale
end

local function feed(button: Instance?, event: string)
	(UiFx.Get(button :: Instance) :: any):Feed(event)
end

local function hit(world: World): GuiButton
	return find(world.Content, "Random.Group.Hit") :: GuiButton
end

local function hexOf(tier: string): string
	return string.lower(((EquipViewV5.GlowColors :: any)[tier] :: Color3):ToHex())
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("Equip/EquipViewV5 (no GameLoadout template in this place)", function() end)
		return
	end
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("GameLoadout template", function()
		t.it("has every part EquipViewV5 reads, GuiButtons where UiFx binds, and starts at rest", function()
			local gui = template() :: ScreenGui
			local missing = {}
			for _, path in contract() do
				if find(gui, "Screen.Board.Content." .. path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(table.concat(missing, ", ")).toBe("")
			for _, path in { "Slots.Slot1", "Slots.Slot2", "Slots.Slot3", "Slots.Slot4", "Random.Group.Hit", "Templates.Card" } do
				local part = find(gui, "Screen.Board.Content." .. path)
				t.expect(part ~= nil and part:IsA("GuiButton")).toBe(true)
			end
			t.expect(gui:GetAttribute("Version")).toBe(VERSION)
			t.expect(gui:GetAttribute("ShowLocked")).toBe(false)
			t.expect(gui:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(1080)
			t.expect(gui.ResetOnSpawn).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(#(find(gui, "Screen.Board.Content.List") :: Instance):GetChildren()).toBe(0)
			for _, path in { "Templates", "Toast", "Templates.Card.Highlight", "Templates.Card.Lock", "Slots.Slot1.Render", "Random.Group.SplatLeft", "Random.Group.SplatRight" } do
				t.expect((find(gui, "Screen.Board.Content." .. path) :: GuiObject).Visible).toBe(false)
			end
			-- the Glow is a white picture the binder colours
			local glow = find(gui, "Screen.Board.Content.Slots.Glow") :: ImageLabel
			t.expect(glow:IsA("ImageLabel")).toBe(true)
			t.expect(string.lower(glow.ImageColor3:ToHex())).toBe("bea0fa")
		end)

		t.it("centres every GuiObject in scale units only, with no runtime instance", function()
			local gui = template() :: ScreenGui
			local off, offsets, count = {}, {}, 0
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") then
					count += 1
					if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
						table.insert(off, d:GetFullName())
					end
					local p, s = d.Position, d.Size
					if p.X.Offset ~= 0 or p.Y.Offset ~= 0 or s.X.Offset ~= 0 or s.Y.Offset ~= 0 then
						table.insert(offsets, d:GetFullName())
					end
				end
				if d:GetAttribute(RUNTIME) ~= nil then
					table.insert(off, "runtime: " .. d:GetFullName())
				end
			end
			t.expect(count).toBeGreaterThan(60)
			t.expect(table.concat(off, ", ")).toBe("")
			t.expect(table.concat(offsets, ", ")).toBe("")
		end)
	end)

	t.describe("EquipView dispatcher", function()
		t.it("binds GameLoadout with EquipViewV5 (by its Version, else its parts); V4 keeps its binder", function()
			local gui = template() :: ScreenGui
			t.expect(Dispatcher.VersionV5).toBe(VERSION)
			t.expect(EquipViewV5.Version).toBe(VERSION)
			t.expect(Dispatcher.RuntimeAttributeV5).toBe(RUNTIME)
			t.expect(EquipViewV5.RuntimeAttribute).toBe(RUNTIME)
			t.expect(find(gui, Dispatcher.DetectPathV5)).never.toBeNil()
			t.expect(Dispatcher.designOf(gui)).toBe("V5")
			t.expect(Dispatcher.moduleFor(gui).Name).toBe("EquipViewV5")
			local v4 = templateV4()
			if v4 ~= nil then
				t.expect(Dispatcher.designOf(v4)).toBe("V4")
				t.expect(Dispatcher.moduleFor(v4).Name).toBe("EquipViewV4")
			end
			withHost(function(host)
				local unmarked = copyOf(gui, host)
				unmarked:SetAttribute("Version", nil)
				t.expect(Dispatcher.designOf(unmarked)).toBe("V5")
				local view = Dispatcher.new(copyOf(gui, host), {})
				t.expect(view.Design).toBe("V5")
				t.expect(view:Inspect().Design).toBe("V5")
				t.expect(view.AutoDeployDelay).toBe(0)
				view:Destroy()
			end)
		end)
	end)

	t.describe("number keys (user 2026-11-08: \"Keys pick slots\")", function()
		t.it("with GameLoadout the keys 1-4 open the slot wearing that digit and 5-0 do nothing; older designs still pick card n", function()
			for n = 1, 4 do
				t.expect(EquipController.numberKey("V5", n)).toBe("Slot")
			end
			for n = 5, 10 do
				t.expect(EquipController.numberKey("V5", n)).toBeNil()
			end
			for _, design in { "V4", "V3" } do
				t.expect(EquipController.numberKey(design, 1)).toBe("Pick")
				t.expect(EquipController.numberKey(design, 7)).toBe("Pick")
			end
		end)

		t.it("the digits drawn on the slots are 1-4, in slot order", function()
			local gui = template() :: ScreenGui
			for n = 1, 4 do
				local key = find(gui, "Screen.Board.Content.Slots.Slot" .. n .. ".Key") :: TextLabel
				t.expect(key.Text).toBe(tostring(n))
			end
		end)
	end)

	t.describe("the world behind the screen (user 2026-11-08: darker like the Figma frame)", function()
		t.it("goes as dark as Figma's black at 80 %, by the screen's BackdropDim attribute; 0 turns it off; earlier designs stay as they were", function()
			t.expect(EquipController.backdropDim("V5", nil)).toBe(0.8)
			t.expect(EquipController.backdropDim("V5", 0.5)).toBe(0.5)
			t.expect(EquipController.backdropDim("V5", 0)).toBe(0)
			t.expect(EquipController.backdropDim("V5", 3)).toBe(1)
			t.expect(EquipController.backdropDim("V5", -1)).toBe(0)
			t.expect(EquipController.backdropDim("V5", "dark")).toBe(0.8)
			for _, design in { "V4", "V3", "V2" } do
				t.expect(EquipController.backdropDim(design, 0.8)).toBe(0)
				t.expect(EquipController.backdropDim(design, nil)).toBe(0)
			end
			t.expect(EquipController.backdropDim(nil, 0.8)).toBe(0)
		end)

		t.it("the live screen carries Figma's value, so it can be changed by hand", function()
			t.expect((template() :: ScreenGui):GetAttribute("BackdropDim")).toBe(0.8)
		end)
	end)

	t.describe("the round's countdown (user 2026-11-08)", function()
		t.it("the controller's rule: Waiting, Running with the seconds until the pick locks (never below 0), nothing otherwise", function()
			local mode, left = EquipController.roundCountdown("Running", 110.5, 100)
			t.expect(mode).toBe("Running")
			t.expect(left).toBeCloseTo(10, 1e-6)
			t.expect((EquipController.roundCountdown("Waiting", 130.5, 100))).toBe("Waiting")
			t.expect(select(2, EquipController.roundCountdown("Waiting", 130.5, 100))).toBeNil()
			t.expect(select(2, EquipController.roundCountdown("Running", 100, 105))).toBe(0)
			t.expect((EquipController.roundCountdown(nil, 110.5, 100))).toBeNil()
			t.expect((EquipController.roundCountdown("Running", nil, 100))).toBeNil()
		end)

		t.it("shows nothing until the controller sends one; Waiting has its words and no number", function()
			withWorld(state(), function(world)
				live(world)
				local frame = find(world.Content, "Countdown") :: GuiObject
				t.expect(frame.Visible).toBe(false)
				t.expect(world.View:Inspect().Countdown).toBe(false)
				world.View:Countdown("Waiting", nil)
				run(world, DT)
				local info = world.View:Inspect()
				t.expect(frame.Visible).toBe(true)
				t.expect(info.CountdownCaption).toBe("WAITING FOR PLAYERS")
				t.expect((find(frame, "Number") :: GuiObject).Visible).toBe(false)
				world.View:Countdown(nil, nil)
				run(world, DT)
				t.expect(frame.Visible).toBe(false)
			end)
		end)

		t.it("Running shows the seconds left, rounded up, pops on every second and goes red for the last three", function()
			withWorld(state(), function(world)
				live(world)
				local frame = find(world.Content, "Countdown") :: GuiObject
				local number = find(frame, "Number") :: GuiObject
				local text = find(number, "Text") :: TextLabel
				local rest = (find(template(), "Screen.Board.Content.Countdown.Number") :: GuiObject).Size
				world.View:Countdown("Running", 10)
				run(world, DT)
				t.expect(text.Text).toBe("10")
				t.expect((find(number, "Shadow") :: TextLabel).Text).toBe("10")
				t.expect(world.View:Inspect().CountdownCaption).toBe("ROUND STARTS IN")
				t.expect(world.View:Inspect().CountdownNumber).toBe(10)
				t.expect(number.Size.X.Scale / rest.X.Scale).toBeGreaterThan(1.05)
				run(world, 0.3)
				t.expect(number.Size.X.Scale).toBeCloseTo(rest.X.Scale, 1e-6)
				world.View:Countdown("Running", 9.01)
				run(world, DT)
				t.expect(text.Text).toBe("10")
				world.View:Countdown("Running", 8.99)
				run(world, DT)
				t.expect(text.Text).toBe("9")
				t.expect(number.Size.X.Scale / rest.X.Scale).toBeGreaterThan(1.05)
				t.expect(text.TextColor3).toBe(Color3.new(1, 1, 1))
				world.View:Countdown("Running", 3)
				run(world, DT)
				t.expect(text.Text).toBe("3")
				t.expect(text.TextColor3).toBe(EquipViewV5.CountdownLastColor)
				t.expect((find(frame, "Ring") :: ImageLabel).ImageColor3).toBe(EquipViewV5.CountdownLastColor)
				world.View:Countdown("Running", 0)
				run(world, DT)
				t.expect(text.Text).toBe("1") -- the pick locks at 0: never a 0 on screen
			end)
		end)

		t.it("Close and the next open clear it; phones move it under the cards; the template keeps it hidden", function()
			withWorld(state(), function(world)
				live(world)
				local content = world.Content :: any
				local frame = content.Countdown :: GuiObject
				local rest = frame.Position
				world.View:Countdown("Running", 5)
				run(world, DT)
				world.View:Close(world.T)
				t.expect(frame.Visible).toBe(false)
				t.expect(world.View:Inspect().CountdownMode).toBeNil()
				open(world, "Respawn")
				run(world, 0.8)
				t.expect(frame.Visible).toBe(false)
				world.View.ForcePhone = true
				run(world, DT)
				t.expect(frame.Position.X.Scale * 1920).toBeCloseTo(EquipViewV5.PhoneLayout.CountdownX, 1e-3)
				t.expect(frame.Position.Y.Scale * 1080).toBeCloseTo(EquipViewV5.PhoneLayout.CountdownY, 1e-3)
				world.View.ForcePhone = false
				run(world, DT)
				t.expect(frame.Position).toBe(rest)
			end)
			t.expect((find(template(), "Screen.Board.Content.Countdown") :: GuiObject).Visible).toBe(false)
		end)
	end)

	t.describe("EquipViewV5 flows", function()
		t.it("a join stays hidden for the blur (0.5 s), then appears: the selected slot's border pops 0.05 s on, the pictures 0.02 s apart", function()
			withWorld(blank(), function(world)
				local at = open(world, "Join")
				local info = world.View:Inspect()
				t.expect(info.Open).toBe(true)
				t.expect(info.AppearDelay).toBe(JOIN)
				t.expect(info.Shown).toBe(false)
				t.expect(info.Header).toBe(HEADER)
				stepTo(world, at + JOIN - 0.01)
				t.expect(world.View:Inspect().Shown).toBe(false)
				local appear = at + JOIN
				stepTo(world, appear)
				t.expect(world.View:Inspect().Shown).toBe(true)
				t.expect(world.View:Inspect().Stroke).toBe(false)
				local row = { card(world, "InkAK"), card(world, "InkBurstRifle"), card(world, "InkShotgun") }
				local function pictures(): number
					local n = 0
					for _, one in row do
						if (find(one, "Render") :: GuiObject).Visible then
							n += 1
						end
					end
					return n
				end
				t.expect(pictures()).toBe(0)
				local border = find(slot(world, 1), "Border") :: GuiObject
				local rest = (find(template(), "Screen.Board.Content.Slots.Slot1.Border") :: GuiObject).Size
				stepTo(world, appear + 0.06)
				t.expect(world.View:Inspect().Stroke).toBe(true)
				local grown = border.Size.X.Scale / rest.X.Scale
				t.expect(grown).toBeGreaterThan(1)
				t.expect(grown).toBeLessThanOrEqual(1.15 + 1e-6)
				t.expect(pictures()).toBe(0)
				stepTo(world, appear + 0.105)
				t.expect(pictures()).toBe(1)
				local first = find(row[1], "Render") :: GuiObject
				local size = restSize("InkAK", "Card")
				local popped = first.Size.X.Scale / size.X
				t.expect(popped).toBeGreaterThanOrEqual(0.85 - 1e-6)
				t.expect(popped).toBeLessThan(1)
				stepTo(world, appear + 0.125)
				t.expect(pictures()).toBe(2)
				stepTo(world, appear + 0.145)
				t.expect(pictures()).toBe(3)
				stepTo(world, appear + 0.4)
				t.expect(border.Size).toBe(rest)
				t.expect(first.Size.X.Scale).toBeCloseTo(size.X, 1e-6)
			end)
		end)

		t.it("a respawn shows after 0.25 s with the loadout in its slots and the slot's item wearing the hover look", function()
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				t.expect(world.View:Inspect().AppearDelay).toBe(RESPAWN)
				stepTo(world, at + RESPAWN - 0.01)
				t.expect(world.View:Inspect().Shown).toBe(false)
				stepTo(world, at + 1)
				local info = world.View:Inspect()
				t.expect(info.Shown).toBe(true)
				t.expect(joined(info.Slots)).toBe("InkAK,InkPistol,InkGrenade,TidalSlam")
				t.expect(joined(info.SlotPictures)).toBe("true,true,true,true")
				t.expect(info.Selected).toBe("InkAK")
				local gun = find(slot(world, 1), "Render") :: ImageLabel
				t.expect(gun.Image).toBe(EquipViewV4.Images.InkAK)
				t.expect(gun.Rotation).toBe(-25)
				local onCard = find(card(world, "InkAK"), "Render") :: ImageLabel
				t.expect(onCard.Rotation).toBe(0)
			end)
		end)

		t.it("a blank join opens with four empty slots, no card selected, the design's purple glow, and says what it is picking", function()
			withWorld(blank(), function(world)
				live(world, "Join")
				local info = world.View:Inspect()
				t.expect(joined(info.Slots)).toBe(",,,")
				t.expect(joined(info.SlotPictures)).toBe("false,false,false,false")
				t.expect(info.Selected).toBeNil()
				t.expect(info.Focus).toBe(1)
				t.expect(info.SlotType).toBe("Primary")
				t.expect(info.Status).toBe("Selecting...")
				t.expect(info.Glow).toBe("bea0fa")
				t.expect(info.GlowShown).toBe(true)
			end)
		end)

		t.it("lists only what the player owns, in order, titled in capitals (user 2026-11-08)", function()
			withWorld(state(), function(world)
				live(world)
				local info = world.View:Inspect()
				t.expect(joined(info.Cards)).toBe("InkAK,InkBurstRifle,InkShotgun")
				t.expect(joined(info.Titles)).toBe("AK,BURST RIFLE,SHOTGUN")
				t.expect(#info.Locked).toBe(0)
				t.expect(card(world, "InkSniper")).toBeNil()
			end)
		end)

		t.it("with ShowLocked on, keeps the shop's locked items: padlock and price; a press shakes and toasts, never picks", function()
			withWorld(state(), function(world)
				live(world)
				local info = world.View:Inspect()
				t.expect(joined(info.Cards)).toBe("InkAK,InkBurstRifle,InkShotgun,InkSniper")
				t.expect(joined(info.Locked)).toBe("InkSniper")
				t.expect(info.Prices.InkSniper).toBe("3,000")
				local sniper = card(world, "InkSniper") :: GuiButton
				t.expect((find(sniper, "Lock") :: GuiObject).Visible).toBe(true)
				UiFx.Activate(sniper)
				run(world, 0.1)
				t.expect(#world.Calls).toBe(0)
				t.expect(string.find(world.View:Inspect().Toast or "", "3,000", 1, true)).never.toBeNil()
			end, { ShowLocked = true })
		end)

		t.it("lays cards 175 px apart by 203, 5 a row, each row centred; a long list shrinks to fit", function()
			local seven = table.clone(OWNED)
			seven.Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "GyreSplatling", "SwellRoller", "TidebucketSlosher" }
			withWorld(state({ Choices = seven, All = seven }), function(world)
				live(world)
				local function at(item: string): (number, number)
					local p = (card(world, item) :: GuiObject).Position
					return p.X.Scale * LIST_W, p.Y.Scale * LIST_H
				end
				local x1, y1 = at("InkAK")
				t.expect(x1).toBeCloseTo(700 - 2 * STEP, 1e-3)
				t.expect(y1).toBeCloseTo(CARD / 2, 1e-3)
				local x5 = at("GyreSplatling")
				t.expect(x5).toBeCloseTo(700 + 2 * STEP, 1e-3)
				local x6, y6 = at("SwellRoller")
				t.expect(x6).toBeCloseTo(700 - STEP / 2, 1e-3)
				t.expect(y6).toBeCloseTo(CARD / 2 + STEP, 1e-3)
				local size = (card(world, "InkAK") :: GuiObject).Size
				t.expect(size.X.Scale * LIST_W).toBeCloseTo(CARD, 1e-3)
				t.expect(world.View:Inspect().CardScale).toBe(1)
			end)
			local many = table.clone(OWNED)
			many.Primary = {}
			for i = 1, 20 do
				many.Primary[i] = "InkAK" .. i
			end
			withWorld(state({ Choices = many, All = many }), function(world)
				live(world)
				local scale = world.View:Inspect().CardScale
				t.expect(scale).toBeLessThan(1)
				t.expect((4 * CARD + 3 * 28) * scale).toBeLessThanOrEqual(LIST_H + 1e-3)
			end)
		end)

		t.it("RANDOM and the toast sit right under the last row, clear of the lobby's PLAY; RandomAtDesign keeps Figma's spot", function()
			local function panelY(world: World): number
				return (find(world.Content, "Random") :: GuiObject).Position.Y.Scale * 1080 - 7.5
			end
			withWorld(state(), function(world)
				live(world)
				t.expect(panelY(world)).toBeCloseTo(229 + CARD + 36 + 36, 1e-2)
				world.View:Incomplete(world.State, 1, world.T)
				run(world, DT)
				t.expect((find(world.Content, "Toast") :: GuiObject).Position.Y.Scale * 1080).toBeCloseTo(229 + CARD + 72 + 36 + 12 + 23, 1e-2)
			end)
			local seven = table.clone(OWNED)
			seven.Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "GyreSplatling", "SwellRoller", "TidebucketSlosher" }
			withWorld(state({ Choices = seven, All = seven }), function(world)
				live(world)
				t.expect(panelY(world)).toBeCloseTo(229 + 2 * CARD + 28 + 36 + 36, 1e-2)
				t.expect(panelY(world) + 36).toBeLessThan(796)
			end)
			local many = table.clone(OWNED)
			many.Primary = {}
			for i = 1, 20 do
				many.Primary[i] = "InkAK" .. i
			end
			withWorld(state({ Choices = many, All = many }), function(world)
				live(world)
				t.expect(panelY(world) + 36).toBeLessThan(796)
			end)
			withWorld(state(), function(world)
				live(world)
				t.expect((find(world.Content, "Random") :: GuiObject).Position).toBe((find(template(), "Screen.Board.Content.Random") :: GuiObject).Position)
			end, { RandomAtDesign = true })
		end)

		t.it("shows each card only in its own rarity's layers, in both looks", function()
			withWorld(state(), function(world)
				live(world)
				for _, item in { "InkAK", "InkBurstRifle", "InkShotgun" } do
					local tier = EquipViewV4.rarityOf(item)
					for _, look in { "Normal", "Highlight" } do
						for _, group in { "RaritiesBackground", "RaritiesMain" } do
							for _, other in TIERS do
								local layer = find(card(world, item), look .. "." .. group .. "." .. other) :: GuiObject
								t.expect(layer.Visible).toBe(other == tier)
							end
						end
					end
				end
			end)
		end)

		-- Legendary shine (2026-11-08): InkRPG is the Legendary gun; InkAK, the slot's item, is Common
		local function withRpg(): any
			local list = { Primary = { "InkAK", "InkRPG" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade" }, Special = { "TidalSlam", "InkTempest" } }
			return state({ Choices = list, All = list })
		end

		t.it("Legendary shine template: two hidden white bands behind the gun and name, on PLAY's timing", function()
			local root = find(template(), "Screen.Board.Content.Templates.Card") :: GuiObject
			local lobby = require(Controllers.LobbyController.Screens.LobbyScreen.HudPolished.Motion) :: any
			t.expect(EquipViewV5.LegendaryShine.Period).toBe(lobby.Spawn.ShinePeriod)
			t.expect(EquipViewV5.LegendaryShine.Pass).toBe(lobby.Spawn.ShinePass)
			for _, name in { "LegendaryShine", "LegendaryShineHover" } do
				local picture = find(root, name) :: ImageLabel
				t.expect(picture.Visible).toBe(false)
				t.expect(picture.ImageColor3).toBe(Color3.new(1, 1, 1))
				t.expect(string.match(picture.Image, "^rbxassetid://%d+$") ~= nil).toBe(true)
				t.expect(picture.ZIndex).toBeGreaterThan((find(root, "Normal") :: GuiObject).ZIndex)
				t.expect(picture.ZIndex).toBeLessThan((find(root, "Render") :: GuiObject).ZIndex)
				t.expect((find(picture, "Band") :: UIGradient).Rotation).toBe(20)
			end
		end)

		t.it("a Legendary card sweeps a band across in 0.8 s every 2 s; the other tiers never do", function()
			withWorld(withRpg(), function(world)
				live(world)
				t.expect(joined(world.View:Inspect().Shining)).toBe("InkRPG")
				local rpg = card(world, "InkRPG") :: GuiButton
				local picture = find(rpg, "LegendaryShine") :: ImageLabel
				local hover = find(rpg, "LegendaryShineHover") :: ImageLabel
				local plain = find(card(world, "InkAK"), "LegendaryShine") :: ImageLabel
				local band = find(picture, "Band") :: UIGradient
				local shown, low, high, hoverSeen, plainSeen = 0, math.huge, -math.huge, false, false
				for _ = 1, 120 do
					run(world, DT)
					if picture.Visible then
						shown += DT
						low = math.min(low, band.Offset.X)
						high = math.max(high, band.Offset.X)
					end
					hoverSeen = hoverSeen or hover.Visible
					plainSeen = plainSeen or plain.Visible
				end
				t.expect(shown).toBeGreaterThan(0.75)
				t.expect(shown).toBeLessThan(0.85)
				t.expect(low).toBeLessThan(-0.9)
				t.expect(high).toBeGreaterThan(0.9)
				t.expect(hoverSeen).toBe(false)
				t.expect(plainSeen).toBe(false)
			end)
		end)

		t.it("the band takes the hover look's shape while you are on the card, in step with the same pass", function()
			withWorld(withRpg(), function(world)
				live(world)
				local rpg = card(world, "InkRPG") :: GuiButton
				local picture = find(rpg, "LegendaryShine") :: ImageLabel
				local hover = find(rpg, "LegendaryShineHover") :: ImageLabel
				feed(rpg, "PointerEnter")
				run(world, 0.1)
				local normalSeen, hoverSeen = false, false
				for _ = 1, 120 do
					run(world, DT)
					normalSeen = normalSeen or picture.Visible
					hoverSeen = hoverSeen or hover.Visible
				end
				t.expect(hoverSeen).toBe(true)
				t.expect(normalSeen).toBe(false)
			end)
		end)

		t.it("no shine with reduced motion", function()
			UiFx.Configure({ ReducedMotion = true })
			local ok, err = pcall(function()
				withWorld(withRpg(), function(world)
					live(world)
					t.expect(#world.View:Inspect().Shining).toBe(0)
					run(world, 2)
					t.expect((find(card(world, "InkRPG"), "LegendaryShine") :: GuiObject).Visible).toBe(false)
				end)
			end)
			UiFx.ResetConfiguration()
			if not ok then
				error(err, 0)
			end
		end)

		-- (2026-11-14) the new rarity card design (Figma Weapon Selectors · Rarities 1898:162, as on the Weapons screen)
		t.it("wears the new rarity card texture; each look's corner stripe takes its tier's accent colour, as on Weapons", function()
			local WeaponsFinalModel = require(Controllers.LobbyController.WeaponsFinalModel) :: any
			local tpl = find(template(), "Screen.Board.Content.Templates.Card") :: Instance
			t.expect((find(tpl, "Normal.Texture") :: ImageLabel).Image).never.toBe((find(tpl, "Highlight.Texture") :: ImageLabel).Image)
			withWorld(state(), function(world)
				live(world)
				for _, item in { "InkAK", "InkBurstRifle", "InkShotgun" } do
					local tier = EquipViewV4.rarityOf(item)
					for _, look in { "Normal", "Highlight" } do
						local accent = find(card(world, item), look .. ".Texture.Accent") :: ImageLabel
						t.expect(accent.ImageColor3:ToHex()).toBe(WeaponsFinalModel.accent(tier):ToHex())
					end
				end
			end)
		end)

		t.it("the card you are on wears the white-outlined look, grows x1.1, presses x0.9; else the slot's item (item 5)", function()
			withWorld(state(), function(world)
				live(world)
				local shotgun = card(world, "InkShotgun") :: GuiButton
				local rest = shotgun.Size
				feed(shotgun, "PointerEnter")
				run(world, 0.4)
				local info = world.View:Inspect()
				t.expect(info.Selected).toBe("InkShotgun")
				t.expect((find(shotgun, "Highlight") :: GuiObject).Visible).toBe(true)
				t.expect((find(shotgun, "Normal") :: GuiObject).Visible).toBe(false)
				local ak = card(world, "InkAK") :: GuiButton
				t.expect((find(ak, "Highlight") :: GuiObject).Visible).toBe(false)
				t.expect(shotgun.Size.X.Scale / rest.X.Scale).toBeCloseTo(1.1, 0.01)
				t.expect(shotgun.ZIndex).toBe(3)
				feed(shotgun, "PressDown")
				run(world, 0.4)
				t.expect(shotgun.Size.X.Scale / rest.X.Scale).toBeCloseTo(0.9, 0.01)
				feed(shotgun, "PressUp")
				feed(shotgun, "PointerLeave")
				run(world, 0.4)
				t.expect(world.View:Inspect().Selected).toBe("InkAK")
				t.expect(shotgun.Size.X.Scale / rest.X.Scale).toBeCloseTo(1, 0.01)
				-- pad: the keyboard / gamepad hover
				world.View:HoverTile(2)
				run(world, 0.1)
				t.expect(world.View:Inspect().Selected).toBe("InkBurstRifle")
				world.View:HoverTile(0)
				run(world, 0.1)
				t.expect(world.View:Inspect().Selected).toBe("InkAK")
			end)
		end)

		t.it("the Glow takes the hovered gun's rarity colour, else the slot's item, else the purple (item 4)", function()
			withWorld(state(), function(world)
				live(world)
				t.expect(world.View:Inspect().Glow).toBe(hexOf(EquipViewV4.rarityOf("InkAK")))
				for _, item in { "InkBurstRifle", "InkShotgun" } do
					local one = card(world, item) :: GuiButton
					feed(one, "PointerEnter")
					run(world, 0.5)
					t.expect(world.View:Inspect().Glow).toBe(hexOf(EquipViewV4.rarityOf(item)))
					feed(one, "PointerLeave")
					run(world, 0.5)
					t.expect(world.View:Inspect().Glow).toBe(hexOf(EquipViewV4.rarityOf("InkAK")))
				end
				-- a filled slot under the pointer counts too
				feed(slot(world, 4), "PointerEnter")
				run(world, 0.5)
				t.expect(world.View:Inspect().Glow).toBe(hexOf(EquipViewV4.rarityOf("TidalSlam")))
				feed(slot(world, 4), "PointerLeave")
			end)
			for _, tier in TIERS do
				t.expect(typeof((EquipViewV5.GlowColors :: any)[tier])).toBe("Color3")
			end
		end)

		t.it("the column follows Figma: the selected slot 125.5, the others 92 / 81 / 72 by distance, easing in 0.12 s", function()
			local first = EquipViewV5.column(1)
			t.expect(first[1].Size.X).toBe(125.5)
			t.expect(first[1].Y).toBeCloseTo(62.25, 0.1)
			t.expect(first[2].Size.X).toBe(92)
			t.expect(first[2].Y).toBeCloseTo(169.5, 0.1)
			t.expect(first[3].Size.X).toBe(81)
			t.expect(first[4].Size.X).toBe(72)
			t.expect(first[4].Y).toBeCloseTo(359.5, 0.1)
			local third = EquipViewV5.column(3)
			t.expect(third[1].Size.X).toBe(81)
			t.expect(third[2].Size.X).toBe(92)
			t.expect(third[3].Size.X).toBe(125.5)
			t.expect(third[4].Size.X).toBe(92)
			for focus = 1, 4 do
				local layout = EquipViewV5.column(focus)
				for i = 1, 3 do
					t.expect(layout[i + 1].Y - layout[i + 1].Size.Y / 2).toBeGreaterThanOrEqual(layout[i].Y + layout[i].Size.Y / 2 - 0.5 - 1e-6)
				end
			end
			withWorld(state(), function(world)
				live(world)
				local s = world.State
				EquipModel.go(s, 3)
				world.View:Went(s, 1, world.T)
				local start = world.T
				run(world, 0.05)
				local mid = world.View:Inspect().SlotHeights
				t.expect(mid[3]).toBeGreaterThan(80)
				t.expect(mid[3]).toBeLessThan(124.5)
				stepTo(world, start + 0.13)
				t.expect(joined(world.View:Inspect().SlotHeights)).toBe("80,91,124.5,91")
			end)
		end)

		t.it("the selected slot wears the border and panel, the others their plain base; hovering one outlines it in white (item 5)", function()
			withWorld(state(), function(world)
				live(world)
				t.expect((find(slot(world, 1), "Border") :: GuiObject).Visible).toBe(true)
				t.expect((find(slot(world, 1), "Panel") :: GuiObject).Visible).toBe(true)
				t.expect((find(slot(world, 1), "Base") :: GuiObject).Visible).toBe(false)
				t.expect((find(slot(world, 2), "Border") :: GuiObject).Visible).toBe(false)
				t.expect((find(slot(world, 2), "Base") :: GuiObject).Visible).toBe(true)
				local outline = find(slot(world, 2), "Base.HoverOutline") :: UIStroke
				t.expect(outline.Enabled).toBe(false)
				feed(slot(world, 2), "PointerEnter")
				run(world, 0.05)
				t.expect(outline.Enabled).toBe(true)
				feed(slot(world, 2), "PointerLeave")
				run(world, 0.05)
				t.expect(outline.Enabled).toBe(false)
			end)
		end)

		t.it("a pick fills its slot and the one-item slot it passes, moves on, swaps the list; nil until the last, then now + 0.3", function()
			withWorld(blank(), function(world)
				live(world, "Join")
				local _, gone = pick(world, "InkShotgun")
				t.expect(gone).toBeNil()
				run(world, 0.3)
				local info = world.View:Inspect()
				t.expect(joined(info.Slots)).toBe("InkShotgun,InkPistol,,")
				t.expect(info.Focus).toBe(3)
				t.expect(info.SlotType).toBe("Utility")
				t.expect(joined(info.Cards)).toBe("InkGrenade,InkRPG")
				t.expect(info.Random).toBe(true)
				local _, gone2 = pick(world, "InkRPG")
				t.expect(gone2).toBeNil()
				run(world, 0.3)
				t.expect(world.View:Inspect().Focus).toBe(4)
				t.expect(world.View:Inspect().SlotType).toBe("Ability")
				local _, gone3, at = pick(world, "InkTempest")
				t.expect(gone3).toBeCloseTo(at + GONE, 1e-6)
				run(world, 0.05)
				info = world.View:Inspect()
				t.expect(info.Ready).toBe(true)
				t.expect(info.Status).toBe("Ready!")
				t.expect(info.Random).toBe(false)
				t.expect(joined(info.Slots)).toBe("InkShotgun,InkPistol,InkRPG,InkTempest")
			end)
		end)

		t.it("RANDOM: the two splats pop out while hovered and go when you leave (item 6); the panel grows x1.1", function()
			withWorld(state(), function(world)
				live(world)
				local group = find(world.Content, "Random.Group") :: GuiObject
				local left = find(group, "SplatLeft") :: GuiObject
				local right = find(group, "SplatRight") :: GuiObject
				local rest = (find(template(), "Screen.Board.Content.Random.Group.SplatLeft") :: GuiObject).Size
				t.expect(world.View:Inspect().Random).toBe(true)
				t.expect(left.Visible).toBe(false)
				t.expect(right.Visible).toBe(false)
				feed(hit(world), "PointerEnter")
				run(world, 0.05)
				t.expect(left.Visible).toBe(true)
				t.expect(right.Visible).toBe(true)
				t.expect(left.Size.X.Scale).toBeLessThan(rest.X.Scale * 1.2)
				run(world, 0.5)
				t.expect(left.Size.X.Scale).toBeCloseTo(rest.X.Scale, 1e-3)
				t.expect((find(group, "Pose") :: UIScale).Scale).toBeCloseTo(1.1, 0.01)
				feed(hit(world), "PointerLeave")
				run(world, 0.05)
				t.expect(left.Size.X.Scale).toBeLessThan(rest.X.Scale)
				run(world, 0.1)
				t.expect(left.Visible).toBe(false)
				t.expect(right.Visible).toBe(false)
				t.expect(world.View:Inspect().Splats).toBe(false)
				-- a pad's selection counts as hovering
				feed(hit(world), "SelectionGained")
				run(world, 0.3)
				t.expect(world.View:Inspect().Splats).toBe(true)
				feed(hit(world), "SelectionLost")
			end)
		end)

		t.it("RANDOM picks through OnPick: an owned item other than the slot's, never a locked one; nothing before the screen shows", function()
			withWorld(state(), function(world)
				open(world, "Respawn")
				UiFx.Activate(hit(world))
				t.expect(#world.Calls).toBe(0)
				run(world, 0.8)
				world.Roll = 1
				UiFx.Activate(hit(world))
				t.expect(world.Calls[1]).toBe("Pick " .. tostring(indexOf(world.State, 1, "InkBurstRifle")))
				world.Roll = 2
				UiFx.Activate(hit(world))
				t.expect(world.Calls[2]).toBe("Pick " .. tostring(indexOf(world.State, 1, "InkShotgun")))
				t.expect(#world.Calls).toBe(2)
			end, { ShowLocked = true })
			local single = table.clone(OWNED)
			single.Primary = { "InkAK" }
			single.Secondary = { "InkPistol", "InkShotgun" }
			withWorld(state({ Choices = single, All = single }), function(world)
				live(world)
				local s = world.State
				t.expect(s.Step).toBe(2)
				EquipModel.go(s, 1)
				world.View:Went(s, 2, world.T)
				run(world, 0.3)
				UiFx.Activate(hit(world))
				t.expect(world.Calls[1]).toBe("Pick 1")
			end)
		end)

		t.it("presses: a card calls OnPick with the controller's index, a slot OnSlot(step); nothing before the screen shows", function()
			withWorld(state(), function(world)
				open(world, "Respawn")
				UiFx.Activate(card(world, "InkShotgun") :: GuiButton)
				UiFx.Activate(slot(world, 3))
				t.expect(#world.Calls).toBe(0)
				run(world, 0.8)
				UiFx.Activate(card(world, "InkShotgun") :: GuiButton)
				UiFx.Activate(slot(world, 3))
				t.expect(joined(world.Calls)).toBe("Pick 3,Slot 3")
			end)
		end)

		t.it("a slot opened by hand (Went) becomes the selected one with its list; ignored once closed", function()
			withWorld(state(), function(world)
				live(world)
				local s = world.State
				EquipModel.go(s, 4)
				world.View:Went(s, 1, world.T)
				run(world, 0.3)
				local info = world.View:Inspect()
				t.expect(info.Focus).toBe(4)
				t.expect(info.SlotType).toBe("Ability")
				t.expect(joined(info.Cards)).toBe("TidalSlam,InkTempest")
				world.View:Close(world.T)
				EquipModel.go(s, 1)
				world.View:Went(s, 4, world.T)
				t.expect(world.View:Inspect().Focus).toBe(4)
			end)
		end)

		t.it("SPAWN too early (Incomplete): the empty slot shakes up to 7 px and the toast says what to pick", function()
			withWorld(blank(), function(world)
				live(world, "Join")
				world.View:Incomplete(world.State, 1, world.T)
				run(world, DT)
				t.expect(world.View:Inspect().Toast).toBe("Pick your primary first")
				local x = slot(world, 1).Position.X.Scale * 209.8
				t.expect(math.abs(x - 147.05)).toBeLessThanOrEqual(7 + 1e-3)
				run(world, 0.1)
				local away = math.abs(slot(world, 1).Position.X.Scale * 209.8 - 147.05)
				t.expect(away).toBeGreaterThan(0)
				run(world, 0.5)
				t.expect(slot(world, 1).Position.X.Scale * 209.8).toBeCloseTo(147.05, 1e-3)
			end)
		end)

		t.it("Close hides the screen at once, clears hover and splats, takes no more presses; the next open starts over", function()
			withWorld(state(), function(world)
				live(world)
				feed(hit(world), "PointerEnter")
				run(world, 0.3)
				world.View:Close(world.T)
				local info = world.View:Inspect()
				t.expect(info.Open).toBe(false)
				t.expect(info.Shown).toBe(false)
				t.expect(info.Splats).toBe(false)
				UiFx.Activate(card(world, "InkAK") :: GuiButton)
				UiFx.Activate(hit(world))
				t.expect(#world.Calls).toBe(0)
				local at = open(world, "Join")
				stepTo(world, at + JOIN)
				t.expect(world.View:Inspect().Shown).toBe(true)
				t.expect(world.View:Inspect().Splats).toBe(false)
			end)
		end)

		t.it("phones: the slots x1.4 with no slot under 92 px, cards x1.25, the rest shifted right; back on a big screen", function()
			withWorld(state(), function(world)
				live(world)
				local content = world.Content :: any
				local rest = { List = content.List.Position, Title = content.Title.Position, Random = content.Random.Position, Slots = content.Slots.Position }
				world.View.ForcePhone = true
				run(world, DT)
				local info = world.View:Inspect()
				local L = EquipViewV5.PhoneLayout
				t.expect(info.Phone).toBe(true)
				t.expect(info.CardScale).toBe(L.CardScale)
				t.expect(content.Slots.Phone.Scale).toBeCloseTo(L.SlotsScale, 1e-3)
				t.expect(content.Title.Phone.Scale).toBeCloseTo(L.TitleScale, 1e-3)
				t.expect(content.Random.Phone.Scale).toBeCloseTo(L.RandomScale, 1e-3)
				t.expect(content.List.Position.X.Scale * 1920).toBeCloseTo(L.ListX, 1e-3)
				t.expect(content.Title.Position.X.Scale * 1920).toBeCloseTo(L.TitleX, 1e-3)
				t.expect(joined(info.SlotHeights)).toBe("124.5,91,91,91")
				world.View.ForcePhone = false
				run(world, DT)
				info = world.View:Inspect()
				t.expect(info.Phone).toBe(false)
				t.expect(content.List.Position).toBe(rest.List)
				t.expect(content.Title.Position).toBe(rest.Title)
				t.expect(content.Random.Position).toBe(rest.Random)
				t.expect(content.Slots.Position).toBe(rest.Slots)
				t.expect(joined(info.SlotHeights)).toBe("124.5,91,80,71")
			end)
		end)

		t.it("a refused save punches the slots x0.94 and back in 0.2 s; Category, Quick, Save and Saved change nothing", function()
			withWorld(state(), function(world)
				live(world)
				local root = slot(world, 2)
				local rest = root.Size.X.Scale
				world.View:Refused(world.T)
				run(world, DT)
				t.expect(root.Size.X.Scale).toBeLessThan(rest)
				run(world, 0.3)
				t.expect(root.Size.X.Scale).toBeCloseTo(rest, 1e-6)
				world.View:Category(world.State, 2, world.T)
				world.View:Quick(world.State, 2, world.T)
				world.View:Save(world.State, 1, true, world.T)
				world.View:Saved(1, world.T)
				t.expect(#world.Calls).toBe(0)
			end)
		end)

		t.it("Refresh keeps the cards while the list is the same, rebuilds it when an item is bought, redraws a changed slot", function()
			withWorld(state(), function(world)
				live(world)
				local s = world.State
				local before = card(world, "InkAK")
				world.View:Refresh(s, world.T)
				t.expect(card(world, "InkAK")).toBe(before)
				table.insert(s.Choices.Primary, "InkSniper")
				world.View:Refresh(s, world.T)
				run(world, 0.3)
				t.expect(joined(world.View:Inspect().Cards)).toBe("InkAK,InkBurstRifle,InkShotgun,InkSniper")
				s.Slots.Secondary = "InkShotgun"
				world.View:Refresh(s, world.T)
				t.expect(world.View:Inspect().Slots[2]).toBe("InkShotgun")
			end)
		end)

		t.it("Destroy leaves no runtime instance and puts the slots back", function()
			withWorld(state(), function(world)
				live(world)
				local rest = (find(template(), "Screen.Board.Content.Slots.Slot2") :: GuiObject).Size
				world.View:Destroy()
				world.Destroyed = true
				local left = 0
				for _, d in world.Gui:GetDescendants() do
					if d:GetAttribute(RUNTIME) == true then
						left += 1
					end
				end
				t.expect(left).toBe(0)
				t.expect(slot(world, 2).Size).toBe(rest)
			end)
		end)

		t.it("EquipViewV5.new refuses the V4 template and a screen missing a part, naming it", function()
			local v4 = templateV4()
			withHost(function(host)
				if v4 ~= nil then
					local copy = copyOf(v4, host)
					local ok, err = pcall(EquipViewV5.new, copy, {})
					t.expect(ok).toBe(false)
					t.expect(string.find(tostring(err), "missing", 1, true)).never.toBeNil()
				end
				local gui = copyOf(template() :: ScreenGui, host);
				(find(gui, "Screen.Board.Content.Random.Group.Hit") :: Instance):Destroy()
				local ok, err = pcall(EquipViewV5.new, gui, {})
				t.expect(ok).toBe(false)
				t.expect(string.find(tostring(err), "Random.Group.Hit", 1, true)).never.toBeNil()
			end)
		end)

		t.it("never touches the template", function()
			withWorld(state(), function(world)
				live(world)
				feed(hit(world), "PointerEnter")
				run(world, 0.3)
				pick(world, "InkShotgun")
				run(world, 0.3)
			end)
			local gui = template() :: ScreenGui
			t.expect(#(find(gui, "Screen.Board.Content.List") :: Instance):GetChildren()).toBe(0)
			t.expect((find(gui, "Screen.Board.Content.Slots.Slot1.Render") :: GuiObject).Visible).toBe(false)
			t.expect((find(gui, "Screen.Board.Content.Random.Group.SplatLeft") :: GuiObject).Visible).toBe(false)
			t.expect((find(gui, "Screen.Board.Content.Templates.Card.LegendaryShine") :: GuiObject).Visible).toBe(false)
		end)
	end)
end

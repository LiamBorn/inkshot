--!strict
--[[
	Equip/EquipViewV4 (2026-10-27, LoadoutSelect v2 build, ls2-specs; reference/loadout_select_v2/PLAN.md,
	build/CONTRACT.md "Specs", build/specs/CHANGES.md): the user's Figma LoadoutSelectNew. EquipController.EquipViewV4,
	required directly (so it runs before and after the dispatcher routes V4), bound to a script-free, disabled,
	non-Archivable copy of the V4 template (StarterGui.UI.EquipScreen when its Version is "LoadoutSelectNew", after the
	lead's swap, else StarterGui.UI.Drafts.EquipScreen_V4) parked in a non-Archivable ServerStorage folder (Edit mode:
	nothing is drawn, nothing stays), driven by an EquipModel draft state the way EquipController's V4 mode drives it
	(NoRandom; Blank = the join / prematch frame; a pick is dPick, the auto-save, then view:Picked).
	The binder's clock only moves with view:Step(now, dt) on this spec's own clock (Edit-mode tweens never move), buttons
	are pressed with UiFx.Activate and hovered with UiFx's own pointer events, so every check is deterministic.
	Generated from roblox-ui-go-live/scripts/spec_template.lua (the template, dispatcher, binding and lifecycle checks),
	then the contract's cases: open timing, the blank join, the stroke, cards and titles, rarity colours, locked cards,
	presses, Picked, Went, Incomplete, the Selected rule, Close, phones, Refused, Refresh, Destroy, anchors, and refusing
	the V3 template. Names, counts, visibility and Scale values only: no pixel sizes (the viewport can be any size).
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Controller = Controllers.EquipController
local Dispatcher = require(Controller.EquipView) :: any
local EquipViewV4 = require(Controller.EquipViewV4) :: any
local EquipModel = require(Controller.EquipModel) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) :: any

local FOLDER = "EquipViewV4Spec"
local RUNTIME = "EquipV4Runtime"
local ACTIONS = { "OnPick", "OnSlot", "OnSpawn", "OnBack", "OnQuick", "OnSave", "OnCategory" }
local W, H = 1920, 1080
local CARD, GAP = 125, 10 -- design px: the user's cards, 10 px apart (PLAN §5)
local JOIN, RESPAWN = 0.5, 0.25 -- s until the screen shows: the join's blur, the lighter one after a death
local GONE = 0.3 -- D7: the screen is gone 0.3 s after the last pick
local T0 = 100 -- the spec's clock
local DT = 1 / 60
local HEADER = "Map: Spec Arena"

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("EquipScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "LoadoutSelectNew" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_V4") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- the LoadoutSelect (V3) template: parked as Drafts.EquipScreen_V3 after the swap, the live screen before it
local function templateV3(): ScreenGui?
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

-- every part EquipViewV4 reads or paints (build/template_v4.lua's tree), under Screen.Board.Content
local function contract(): { string }
	local paths = {
		"Phone", "Header.Bar", "Header.Label", "Stroke", "Stroke.UIStroke", "List", "Toast.Bar", "Toast.Label",
		"Templates.Card.Body", "Templates.Card.Body.Bottom", "Templates.Card.Body.Pattern", "Templates.Card.Body.Lightning",
		"Templates.Card.Sel", "Templates.Card.Sel.WhiteFrame", "Templates.Card.Sel.Fill", "Templates.Card.Sel.Bottom",
		"Templates.Card.Sel.Pattern", "Templates.Card.Sel.Lightning", "Templates.Card.Render", "Templates.Card.Title.Shadow",
		"Templates.Card.Title.Text", "Templates.Card.Lock.Shade", "Templates.Card.Lock.Padlock",
		"Templates.Card.Lock.Price.Coin", "Templates.Card.Lock.Price.Amount",
	}
	for i = 1, 4 do
		table.insert(paths, "Slots.Slot" .. i .. ".Base")
		table.insert(paths, "Slots.Slot" .. i .. ".Render")
	end
	return paths
end

-- the card parts the binder recolours through their UIGradient (a missing one would leave that card grey)
local GRADED = { "Body", "Body.Bottom", "Body.Pattern", "Sel.Fill", "Sel.Bottom", "Sel.Pattern" }

-- each item's picture box (EquipViewV4.Boxes): guns turned up-right, the grenade tall, abilities as icons
local KIND = {
	InkAK = "Gun", InkBurstRifle = "Gun", InkShotgun = "Gun", InkSniper = "Gun", InkPistol = "Gun", InkRPG = "Gun",
	InkGrenade = "Tall", TidalSlam = "Icon", InkTempest = "Icon",
}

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

local function loadouts(primarySkin: string?): { any }
	local list = {}
	for i = 1, 4 do
		list[i] = {
			Primary = "InkAK",
			Secondary = "InkPistol",
			Utility = "InkGrenade",
			Special = "TidalSlam",
			Skins = if primarySkin ~= nil then { Primary = primarySkin } else {},
		}
	end
	return list
end

-- the controller's V4 draft state (NoRandom: no Random card, D11 auto-save); `extra` overrides the model's input
local function state(extra: { [string]: any }?): any
	local input: { [string]: any } = { Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = ALL, Prices = PRICES, NoRandom = true }
	for k, v in extra or {} do
		input[k] = v
	end
	return EquipModel.draft(input :: any)
end

-- the join / prematch frame (2026-10-23): every slot opens empty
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

-- a script-free, disabled copy of `source` (the way UiScreens clones screens) in the spec's folder
local function copyOf(source: ScreenGui, host: Instance): ScreenGui
	local gui = ScreenCloner.CloneScreen(source, host)
	gui.Archivable = false
	return gui
end

type World = { Gui: ScreenGui, Content: Frame, View: any, State: any, T: number, Calls: { string }, Destroyed: boolean }

local function withWorld(s: any, body: (World) -> ())
	withHost(function(host)
		local source = template()
		assert(source ~= nil, "no LoadoutSelectNew template (UI.EquipScreen Version LoadoutSelectNew, or Drafts.EquipScreen_V4)")
		local gui = copyOf(source :: ScreenGui, host)
		local world: any = { Gui = gui, Content = (gui :: any).Screen.Board.Content, State = s, T = T0, Calls = {}, Destroyed = false }
		local options: { [string]: any } = { Ink = Color3.fromRGB(255, 138, 20) }
		for _, name in ACTIONS do
			local call = string.sub(name, 3) -- "OnPick" -> "Pick"
			options[name] = function(value: any)
				table.insert(world.Calls, call .. (if value ~= nil then " " .. tostring(value) else ""))
			end
		end
		world.View = EquipViewV4.new(gui, options)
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

-- the controller's clock: Step in frames of at most 1/60 s up to `at`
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

-- the controller's index of an item (EquipModel.dChoices, Random included when the model lists it)
local function indexOf(s: any, step: number, itemId: string): number?
	for k, tile in EquipModel.dChoices(s, step) do
		if tile.Item == itemId then
			return k
		end
	end
	return nil
end

-- a pick the way EquipController.onPick makes it with V4: the model, the auto-save (D11), then the view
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

-- the runtime cards (Card_<itemId>) in the List, left to right
local function cards(world: World): { GuiButton }
	local list = {}
	for _, child in ((world.Content :: any).List :: Instance):GetChildren() do
		if string.match(child.Name, "^Card_") ~= nil and child:GetAttribute(RUNTIME) == true then
			table.insert(list, child :: GuiButton)
		end
	end
	table.sort(list, function(a, b)
		return a.Position.X.Scale < b.Position.X.Scale
	end)
	return list
end

local function card(world: World, itemId: string): GuiButton?
	return ((world.Content :: any).List :: Instance):FindFirstChild("Card_" .. itemId) :: GuiButton?
end

local function names(list: { Instance }): string
	local out = {}
	for _, one in list do
		table.insert(out, (string.gsub(one.Name, "^Card_", "")))
	end
	return table.concat(out, ",")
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

-- slot `step`'s centre in Content scale, from the template's own scale chain
local function slotCentre(world: World, step: number): (number, number)
	local frame = (world.Content :: any).Slots :: GuiObject
	local base = (find(template(), "Screen.Board.Content.Slots.Slot" .. step) :: GuiObject).Position
	return frame.Position.X.Scale + (base.X.Scale - 0.5) * frame.Size.X.Scale,
		frame.Position.Y.Scale + (base.Y.Scale - 0.5) * frame.Size.Y.Scale
end

-- an item's picture size at rest (holder scale) in a card or a slot
local function restSize(itemId: string, where: string): Vector2
	local kind = KIND[itemId]
	local box = (EquipViewV4.Boxes :: any)[where][kind]
	local size: Vector2 = (EquipViewV4.PictureSize :: any)[itemId] or (EquipViewV4.KindSize :: any)[kind]
	return size * box.Scale
end

local function gradientOf(part: Instance?): UIGradient?
	return if part ~= nil then part:FindFirstChildOfClass("UIGradient") else nil
end

local function keyAt(g: UIGradient?, at: number): Color3?
	if g == nil then
		return nil
	end
	for _, key in g.Color.Keypoints do
		if math.abs(key.Time - at) < 1e-4 then
			return key.Value
		end
	end
	return nil
end

-- what differs between card `root` and `tier`'s look in EquipViewV4.Looks ("" = nothing): the normal card and its
-- Selected look (Fill = Body), the lightning band and the title's outline
local function lookProblems(root: Instance, tier: string): string
	local look = (EquipViewV4.Looks :: any)[tier]
	local bad = {}
	local function same(what: string, actual: Color3?, hex: string)
		local want = string.lower((string.gsub(hex, "#", "")))
		if actual == nil or string.lower(actual:ToHex()) ~= want then
			table.insert(bad, string.format("%s %s (want %s)", what, if actual ~= nil then actual:ToHex() else "missing", want))
		end
	end
	for _, holder in { "Body", "Sel" } do
		local base = find(root, holder)
		local fill = if holder == "Body" then base else find(base, "Fill")
		same(holder .. " fill top", keyAt(gradientOf(fill), 0), look.Body[1])
		same(holder .. " fill 60%", keyAt(gradientOf(fill), 0.6), look.Body[2])
		local bottom = gradientOf(find(base, "Bottom"))
		same(holder .. " bottom top", keyAt(bottom, 0), look.Bottom[1])
		same(holder .. " bottom mid", keyAt(bottom, look.Bottom[4]), look.Bottom[2])
		same(holder .. " bottom end", keyAt(bottom, 1), look.Bottom[3])
		local pattern = gradientOf(find(base, "Pattern"))
		same(holder .. " pattern top", keyAt(pattern, 0), look.Pattern[1])
		same(holder .. " pattern 60%", keyAt(pattern, 0.6), look.Pattern[2])
		if pattern == nil or math.abs((1 - pattern.Transparency.Keypoints[1].Value) - look.Pattern[3]) > 1e-3 then
			table.insert(bad, holder .. " pattern alpha")
		end
		local lightning = find(base, "Lightning") :: ImageLabel?
		same(holder .. " lightning", if lightning ~= nil then lightning.ImageColor3 else nil, look.Lightning)
	end
	for _, name in { "Shadow", "Text" } do
		local label = find(root, "Title." .. name) :: TextLabel?
		local outline = if label ~= nil then label:FindFirstChildOfClass("UIStroke") else nil
		same("title " .. name .. " outline", if outline ~= nil then outline.Color else nil, look.Outline)
	end
	local shadow = find(root, "Title.Shadow") :: TextLabel?
	same("title shadow", if shadow ~= nil then shadow.TextColor3 else nil, look.Outline)
	return table.concat(bad, "; ")
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("Equip/EquipViewV4 (no LoadoutSelectNew template in this place)", function() end)
		return
	end
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("LoadoutSelectNew template", function()
		t.it("has every part EquipViewV4 reads, GuiButtons where UiFx binds, the gradients it paints and the LoadoutSelectNew mark", function()
			local gui = template() :: ScreenGui
			local missing = {}
			for _, path in contract() do
				if find(gui, "Screen.Board.Content." .. path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(table.concat(missing, ", ")).toBe("")
			local notButtons = {}
			for _, path in { "Slots.Slot1", "Slots.Slot2", "Slots.Slot3", "Slots.Slot4", "Templates.Card" } do
				local part = find(gui, "Screen.Board.Content." .. path)
				if part == nil or not part:IsA("GuiButton") then
					table.insert(notButtons, path)
				end
			end
			t.expect(table.concat(notButtons, ", ")).toBe("")
			local unpainted = {}
			for _, path in GRADED do
				if gradientOf(find(gui, "Screen.Board.Content.Templates.Card." .. path)) == nil then
					table.insert(unpainted, path)
				end
			end
			for _, name in { "Shadow", "Text" } do
				local label = find(gui, "Screen.Board.Content.Templates.Card.Title." .. name)
				if label == nil or not label:IsA("TextLabel") or label:FindFirstChildOfClass("UIStroke") == nil then
					table.insert(unpainted, "Title." .. name)
				end
			end
			t.expect(table.concat(unpainted, ", ")).toBe("")
			local phone = find(gui, "Screen.Board.Content.Phone") :: Instance
			t.expect(phone:IsA("UIScale")).toBe(true)
			t.expect((phone :: UIScale).Scale).toBe(1)
			t.expect(gui:GetAttribute("Version")).toBe("LoadoutSelectNew")
			t.expect(gui:GetAttribute("DesignWidth")).toBe(W)
			t.expect(gui:GetAttribute("DesignHeight")).toBe(H)
			t.expect(gui.ResetOnSpawn).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.Enabled).toBe(false)
			-- the list is laid out at runtime; the card template and the parts that wait start hidden
			t.expect(#(find(gui, "Screen.Board.Content.List") :: Instance):GetChildren()).toBe(0)
			for _, path in { "Templates", "Toast", "Templates.Card.Sel", "Templates.Card.Lock", "Slots.Slot1.Render" } do
				t.expect((find(gui, "Screen.Board.Content." .. path) :: GuiObject).Visible).toBe(false)
			end
			-- one row of four slots and nothing else: no key badges (D5), no hint or Back (D6), no own SPAWN, no
			-- categories, quick loadouts or Save button
			for _, gone in { "Slots.Slot5", "Slots.Slot1.Badge", "Hint", "BackBtn", "SpawnBtn", "Heading", "Arrows", "SaveBtn" } do
				t.expect(find(gui, "Screen.Board.Content." .. gone)).toBeNil()
			end
			t.expect(find(gui, "Screen.Board.QuickLoadouts")).toBeNil()
		end)

		t.it("centres every GuiObject (AnchorPoint 0.5, 0.5) in scale units only, with no runtime instance, the rows on x 960", function()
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
						table.insert(offsets, d:GetFullName()) -- px would not scale with the screen (phone, console, PC)
					end
				end
				if d:GetAttribute(RUNTIME) ~= nil then
					table.insert(off, "runtime: " .. d:GetFullName())
				end
			end
			t.expect(count).toBeGreaterThan(40)
			t.expect(table.concat(off, ", ")).toBe("")
			t.expect(table.concat(offsets, ", ")).toBe("")
			for _, name in { "Header", "Slots", "List", "Toast" } do
				local part = find(gui, "Screen.Board.Content." .. name) :: GuiObject
				t.expect(math.abs(part.Position.X.Scale - 0.5)).toBeLessThan(1e-3)
			end
		end)
	end)

	t.describe("EquipView dispatcher", function()
		t.it("binds LoadoutSelectNew with EquipViewV4 (by its Version, else its parts) and LoadoutSelect with EquipViewV3", function()
			local v4 = template() :: ScreenGui
			t.expect(Dispatcher.VersionV4).toBe("LoadoutSelectNew")
			t.expect(EquipViewV4.Version).toBe(Dispatcher.VersionV4)
			t.expect(Dispatcher.RuntimeAttributeV4).toBe(EquipViewV4.RuntimeAttribute)
			t.expect(EquipViewV4.RuntimeAttribute).toBe(RUNTIME)
			t.expect(find(v4, Dispatcher.DetectPathV4)).never.toBeNil()
			t.expect(Dispatcher.designOf(v4)).toBe("V4")
			t.expect(Dispatcher.moduleFor(v4).Name).toBe("EquipViewV4")
			local v3 = templateV3()
			if v3 ~= nil then
				t.expect(Dispatcher.designOf(v3)).toBe("V3")
				t.expect(Dispatcher.moduleFor(v3).Name).toBe("EquipViewV3")
				t.expect(find(v3, Dispatcher.DetectPathV4)).toBeNil()
			end
			withHost(function(host)
				local unmarked = copyOf(v4, host)
				unmarked:SetAttribute("Version", nil)
				t.expect(Dispatcher.designOf(unmarked)).toBe("V4")
				local view = Dispatcher.new(copyOf(v4, host), {})
				t.expect(view.Design).toBe("V4")
				t.expect(view:Inspect().Design).toBe("V4")
				view:Destroy()
			end)
		end)
	end)

	t.describe("binding", function()
		t.it("binds a copy, opens, steps, refreshes and closes without errors; V4 with no deploy wait of its own (D7)", function()
			withWorld(state(), function(world)
				local view = world.View
				t.expect(view.Design).toBe("V4")
				t.expect(EquipViewV4.Design).toBe("V4")
				t.expect(view.AutoDeployDelay).toBe(0)
				local info = view:Inspect()
				t.expect(info.Design).toBe("V4")
				t.expect(info.Open).toBe(false)
				t.expect(world.Content.Visible).toBe(false) -- nothing shows until Open lands it
				t.expect(#cards(world)).toBe(0)
				open(world, "Join")
				run(world, 3)
				view:Refresh(world.State, world.T)
				run(world, 1)
				view:Close(world.T)
				run(world, 1)
				t.expect(view:Inspect().Design).toBe("V4")
				t.expect(#world.Calls).toBe(0)
			end)
		end)
	end)

	t.describe("EquipViewV4 flows", function()
		t.it("a join stays hidden for the blur (0.5 s), then appears at once: the stroke pops 0.05 s on, the pictures 0.02 s apart", function()
			withWorld(blank(), function(world)
				local at = open(world, "Join")
				local info = world.View:Inspect()
				t.expect(info.Open).toBe(true)
				t.expect(info.Mode).toBe("Join")
				t.expect(info.AppearDelay).toBe(JOIN)
				t.expect(info.Shown).toBe(false)
				t.expect(info.Header).toBe(HEADER)
				t.expect(world.Content.Visible).toBe(false)
				stepTo(world, at + JOIN - 0.01)
				t.expect(world.View:Inspect().Shown).toBe(false)
				local appear = at + JOIN
				stepTo(world, appear)
				info = world.View:Inspect()
				t.expect(info.Shown).toBe(true)
				t.expect(world.Content.Visible).toBe(true)
				t.expect(info.Stroke).toBe(false)
				local row = cards(world)
				t.expect(#row).toBe(4)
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
				-- the stroke: x1.15 -> 1 in 0.12 s from 0.05 s on
				local stroke = (world.Content :: any).Stroke :: GuiObject
				local strokeBase = (find(template(), "Screen.Board.Content.Stroke") :: GuiObject).Size
				stepTo(world, appear + 0.06)
				t.expect(world.View:Inspect().Stroke).toBe(true)
				local grown = stroke.Size.X.Scale / strokeBase.X.Scale
				t.expect(grown).toBeGreaterThan(1)
				t.expect(grown).toBeLessThanOrEqual(1.15 + 1e-6)
				t.expect(pictures()).toBe(0)
				-- the pictures: card k from 0.1 + (k - 1) * 0.02 s, each x0.85 -> 1 in 0.1 s
				stepTo(world, appear + 0.105)
				t.expect(pictures()).toBe(1)
				local first = find(row[1], "Render") :: GuiObject
				local rest = restSize("InkAK", "Card")
				local popped = first.Size.X.Scale / rest.X
				t.expect(popped).toBeGreaterThanOrEqual(0.85 - 1e-6)
				t.expect(popped).toBeLessThan(1)
				stepTo(world, appear + 0.125)
				t.expect(pictures()).toBe(2)
				stepTo(world, appear + 0.145)
				t.expect(pictures()).toBe(3)
				stepTo(world, appear + 0.165)
				t.expect(pictures()).toBe(4)
				stepTo(world, appear + 0.4)
				t.expect(stroke.Size).toBe(strokeBase)
				t.expect(first.Size.X.Scale).toBeCloseTo(rest.X, 1e-6)
				t.expect(first.Size.Y.Scale).toBeCloseTo(rest.Y, 1e-6)
			end)
		end)

		t.it("a respawn shows after 0.25 s with the loadout in its slots, guns turned up-right (D2), the slot's item selected", function()
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				local info = world.View:Inspect()
				t.expect(info.Mode).toBe("Respawn")
				t.expect(info.AppearDelay).toBe(RESPAWN)
				stepTo(world, at + RESPAWN - 0.01)
				t.expect(world.View:Inspect().Shown).toBe(false)
				stepTo(world, at + RESPAWN)
				info = world.View:Inspect()
				t.expect(info.Shown).toBe(true)
				t.expect(table.concat(info.Slots, ",")).toBe("InkAK,InkPistol,InkGrenade,TidalSlam")
				t.expect(joined(info.SlotPictures)).toBe("false,false,false,false") -- they pop in with the cards
				stepTo(world, at + RESPAWN + 0.5)
				info = world.View:Inspect()
				t.expect(joined(info.SlotPictures)).toBe("true,true,true,true")
				for i, item in { "InkAK", "InkPistol", "InkGrenade", "TidalSlam" } do
					local render = find(slot(world, i), "Render") :: ImageLabel
					t.expect(render.Image).toBe((EquipViewV4.Images :: any)[item])
					t.expect(render.Rotation).toBe((EquipViewV4.Boxes :: any).Slot[KIND[item]].Rotation)
					local rest = restSize(item, "Slot")
					t.expect(render.Size.X.Scale).toBeCloseTo(rest.X, 1e-6)
					t.expect(render.Size.Y.Scale).toBeCloseTo(rest.Y, 1e-6)
				end
				-- D2: the guns' barrels up-right, 25 degrees, in the slots and on the cards
				t.expect((find(slot(world, 1), "Render") :: ImageLabel).Rotation).toBe(-25)
				t.expect((find(card(world, "InkShotgun"), "Render") :: ImageLabel).Rotation).toBe(-25)
				t.expect((find(card(world, "InkShotgun"), "Render") :: ImageLabel).Image).toBe((EquipViewV4.Images :: any).InkShotgun)
				t.expect(info.StrokeStep).toBe(1)
				t.expect(info.ListStep).toBe(1)
				t.expect(info.Current).toBe("InkAK")
				t.expect(info.Selected).toBe("InkAK")
				t.expect(info.Ready).toBe(false)
				t.expect(info.Toast).toBeNil()
			end)
		end)

		t.it("a blank join (2026-10-23) opens with all four slots empty, no card selected, the stroke on the primary", function()
			withWorld(blank(), function(world)
				local at = open(world, "Join")
				stepTo(world, at + 1)
				local info = world.View:Inspect()
				t.expect(table.concat(info.Slots, ",")).toBe(",,,")
				t.expect(joined(info.SlotPictures)).toBe("false,false,false,false")
				for i = 1, 4 do
					t.expect((find(slot(world, i), "Render") :: ImageLabel).Image).toBe("")
				end
				t.expect(info.Current).toBeNil()
				t.expect(info.Selected).toBeNil()
				for _, one in cards(world) do
					t.expect((find(one, "Sel") :: GuiObject).Visible).toBe(false)
					t.expect((find(one, "Body") :: GuiObject).Visible).toBe(true)
				end
				t.expect(info.StrokeStep).toBe(1)
				t.expect(info.Stroke).toBe(true)
				t.expect(info.ListStep).toBe(1)
				t.expect(info.Ready).toBe(false)
				local stroke = (world.Content :: any).Stroke :: GuiObject
				local x, y = slotCentre(world, 1)
				t.expect(stroke.Position.X.Scale).toBeCloseTo(x, 1e-6)
				t.expect(stroke.Position.Y.Scale).toBeCloseTo(y, 1e-6)
			end)
			-- the prematch frame: blank too, after the lighter blur
			withWorld(blank(), function(world)
				local at = open(world, "Respawn")
				t.expect(world.View:Inspect().AppearDelay).toBe(RESPAWN)
				stepTo(world, at + RESPAWN)
				t.expect(world.View:Inspect().Shown).toBe(true)
				t.expect(table.concat(world.View:Inspect().Slots, ",")).toBe(",,,")
			end)
		end)

		t.it("lists the step's dChoices without Random, in order, titled in capitals: 125 px cards 10 px apart around the centre", function()
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				local info = world.View:Inspect()
				t.expect(table.concat(info.Cards, ",")).toBe("InkAK,InkBurstRifle,InkShotgun,InkSniper")
				t.expect(names(cards(world))).toBe("InkAK,InkBurstRifle,InkShotgun,InkSniper")
				t.expect(table.concat(info.Titles, ",")).toBe("AK,BURST RIFLE,SHOTGUN,SNIPER")
				local list = (world.Content :: any).List :: GuiObject
				local listW, listH = list.Size.X.Scale * W, list.Size.Y.Scale * H
				local row = cards(world)
				for k, one in row do
					-- the title's shadow carries the same words
					t.expect((find(one, "Title.Shadow") :: TextLabel).Text).toBe((find(one, "Title.Text") :: TextLabel).Text)
					t.expect(one.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
					t.expect(one.Size.X.Scale).toBeCloseTo(CARD / listW, 1e-6)
					t.expect(one.Size.Y.Scale).toBeCloseTo(CARD / listH, 1e-6)
					t.expect(one.Position.Y.Scale).toBeCloseTo(0.5, 1e-6)
					if k > 1 then
						t.expect(one.Position.X.Scale - row[k - 1].Position.X.Scale).toBeCloseTo((CARD + GAP) / listW, 1e-6)
					end
				end
				t.expect((row[1].Position.X.Scale + row[#row].Position.X.Scale) / 2).toBeCloseTo(0.5, 1e-6)
				-- abilities keep their whole name; the guns and the grenade drop the "Ink " they share
				EquipModel.go(world.State, 4)
				world.View:Went(world.State, 1, world.T)
				t.expect(table.concat(world.View:Inspect().Titles, ",")).toBe("TIDAL SLAM,INK TEMPEST")
				EquipModel.go(world.State, 3)
				world.View:Went(world.State, 4, world.T)
				t.expect(table.concat(world.View:Inspect().Titles, ",")).toBe("GRENADE,RPG")
				-- one card, centred
				EquipModel.go(world.State, 2)
				world.View:Went(world.State, 3, world.T)
				t.expect(names(cards(world))).toBe("InkPistol")
				t.expect(cards(world)[1].Position.X.Scale).toBeCloseTo(0.5, 1e-6)
			end)
			-- the model listing Random (2+ owned, no NoRandom flag) still gives no Random card
			withWorld(state({ NoRandom = false }), function(world)
				t.expect(EquipModel.dChoices(world.State, 1)[1].Item).toBe("Random")
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				t.expect(table.concat(world.View:Inspect().Cards, ",")).toBe("InkAK,InkBurstRifle,InkShotgun,InkSniper")
				t.expect(card(world, "Random")).toBeNil()
			end)
		end)

		t.it("paints every card in its rarity (D3): gradients, lightning and the title outline from EquipViewV4.Looks, the Selected look too", function()
			local seen = {}
			for _, tier in EquipViewV4.TierOrder do
				local look = (EquipViewV4.Looks :: any)[tier]
				t.expect(look).never.toBeNil()
				t.expect(seen[look.Body[1]]).toBeNil() -- five different cards
				seen[look.Body[1]] = true
			end
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				local tiers, painted = {}, 0
				for _, step in { 1, 3, 4 } do
					if step ~= 1 then
						EquipModel.go(world.State, step)
						world.View:Went(world.State, nil, world.T)
						run(world, 0.2)
					end
					local info = world.View:Inspect()
					for _, item in info.Cards do
						local tier = EquipViewV4.rarityOf(item)
						t.expect(info.Tiers[item]).toBe(tier)
						t.expect(lookProblems(card(world, item) :: GuiButton, tier)).toBe("")
						if tiers[tier] == nil then
							tiers[tier] = true
							painted += 1
						end
					end
				end
				-- the catalogue gives these cards more than one tier, so the colours above tell them apart
				t.expect(painted).toBeGreaterThanOrEqual(2)
			end)
		end)

		t.it("takes each item's tier from ItemRarity (today's tiers while it is missing)", function()
			local module = ReplicatedStorage.Shared.Config:FindFirstChild("ItemRarity")
			local ItemRarity = if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkGrenade", "InkRPG", "TidalSlam", "InkTempest" } do
				local want = if ItemRarity ~= nil then ItemRarity.of(id) else (EquipViewV4.Tiers :: any)[id]
				t.expect(EquipViewV4.rarityOf(id)).toBe(want)
			end
			t.expect(EquipViewV4.rarityOf(nil)).toBe("Common")
			t.expect(EquipViewV4.rarityOf("")).toBe("Common")
			t.expect(EquipViewV4.shortName("InkBurstRifle")).toBe("Burst Rifle")
			t.expect(EquipViewV4.shortName("InkTempest")).toBe("Ink Tempest")
			withWorld(state(), function(world)
				t.expect(world.View:Inspect().Rarity).toBe(if ItemRarity ~= nil then "ItemRarity" else "fallback")
			end)
		end)

		t.it("keeps the items not owned in the list (D9): shaded, a padlock and the price; a press shakes it and toasts the price, never picks", function()
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				local info = world.View:Inspect()
				t.expect(table.concat(info.Locked, ",")).toBe("InkSniper")
				t.expect(info.Prices.InkSniper).toBe("3,000")
				local sniper = card(world, "InkSniper") :: GuiButton
				t.expect((find(sniper, "Lock") :: GuiObject).Visible).toBe(true)
				t.expect((find(sniper, "Lock.Price") :: GuiObject).Visible).toBe(true)
				t.expect((find(sniper, "Lock.Price.Amount") :: TextLabel).Text).toBe("3,000")
				t.expect((find(sniper, "Render") :: GuiObject).Visible).toBe(true) -- its picture still shows under the shade
				for _, item in { "InkAK", "InkBurstRifle", "InkShotgun" } do
					t.expect((find(card(world, item), "Lock") :: GuiObject).Visible).toBe(false)
				end
				-- the press: no pick, a shake of up to 7 px for 0.32 s, the toast (wider than its 460 px for these words)
				local base = sniper.Position
				t.expect(UiFx.Activate(sniper)).toBe(true)
				local pressedAt = world.T
				local listW = ((world.Content :: any).List :: GuiObject).Size.X.Scale * W
				local moved = 0
				for _ = 1, 18 do
					run(world, DT)
					moved = math.max(moved, math.abs(sniper.Position.X.Scale - base.X.Scale) * listW)
				end
				t.expect(#world.Calls).toBe(0)
				t.expect(moved).toBeGreaterThan(2)
				t.expect(moved).toBeLessThanOrEqual(7 + 1e-3)
				t.expect(world.View:Inspect().Toast).toBe("Sniper is locked: buy it in the Weapons screen for 3,000 coins")
				local toast = (world.Content :: any).Toast :: GuiObject
				t.expect(toast.Visible).toBe(true)
				t.expect(toast.Size.X.Scale * W).toBeGreaterThan(460)
				stepTo(world, pressedAt + 0.33)
				t.expect(sniper.Position).toBe(base)
				-- the toast fades after its hold (in 0.15 s, held to 1.6 s, out by 1.9 s)
				stepTo(world, pressedAt + 2)
				t.expect(world.View:Inspect().Toast).toBeNil()
				t.expect(toast.Visible).toBe(false)
			end)
			-- the RPG for 3,500 coins when only the grenade is owned
			local owned = table.clone(OWNED)
			owned.Utility = { "InkGrenade" }
			withWorld(state({ Choices = owned }), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				EquipModel.go(world.State, 3)
				world.View:Went(world.State, 1, world.T)
				run(world, 0.2)
				local info = world.View:Inspect()
				t.expect(table.concat(info.Cards, ",")).toBe("InkGrenade,InkRPG")
				t.expect(table.concat(info.Locked, ",")).toBe("InkRPG")
				t.expect(info.Prices.InkRPG).toBe("3,500")
				t.expect(UiFx.Activate(card(world, "InkRPG") :: Instance)).toBe(true)
				run(world, 0.1)
				t.expect(world.View:Inspect().Toast).toBe("RPG is locked: buy it in the Weapons screen for 3,500 coins")
				t.expect(#world.Calls).toBe(0)
			end)
		end)

		t.it("writes prices with thousands commas (500, 12,500, 1,000,000); a locked card with no price shows the padlock only", function()
			local owned = { Primary = { "InkShotgun", "InkSniper" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade" }, Special = { "TidalSlam" } }
			local prices = { InkAK = 500, InkBurstRifle = 12500, InkRPG = 1000000 }
			withWorld(blank({ Choices = owned, Prices = prices }), function(world)
				local at = open(world, "Join")
				stepTo(world, at + 1)
				local info = world.View:Inspect()
				t.expect(table.concat(info.Locked, ",")).toBe("InkAK,InkBurstRifle")
				t.expect(info.Prices.InkAK).toBe("500")
				t.expect(info.Prices.InkBurstRifle).toBe("12,500")
				-- a pad starts on the first card it can take
				t.expect(world.View:FirstSelectable()).toBe(card(world, "InkShotgun"))
				EquipModel.go(world.State, 3)
				world.View:Went(world.State, 1, world.T)
				t.expect(world.View:Inspect().Prices.InkRPG).toBe("1,000,000")
				EquipModel.go(world.State, 4)
				world.View:Went(world.State, 3, world.T)
				run(world, 0.2)
				local tempest = card(world, "InkTempest") :: GuiButton
				t.expect((find(tempest, "Lock") :: GuiObject).Visible).toBe(true)
				t.expect((find(tempest, "Lock.Padlock") :: GuiObject).Visible).toBe(true)
				t.expect((find(tempest, "Lock.Price") :: GuiObject).Visible).toBe(false)
				t.expect(world.View:Inspect().Prices.InkTempest).toBe("")
				t.expect(UiFx.Activate(tempest)).toBe(true)
				run(world, 0.1)
				t.expect(world.View:Inspect().Toast).toBe("Ink Tempest is locked")
				t.expect(#world.Calls).toBe(0)
			end)
		end)

		t.it("a card press calls OnPick with the controller's index, a slot press OnSlot(step); nothing before the screen shows", function()
			withWorld(state(), function(world)
				local at = open(world, "Join")
				t.expect(UiFx.Activate(card(world, "InkShotgun") :: Instance)).toBe(true)
				t.expect(UiFx.Activate(slot(world, 3))).toBe(true)
				t.expect(#world.Calls).toBe(0) -- still behind the blur
				stepTo(world, at + JOIN + 0.1)
				UiFx.Activate(card(world, "InkShotgun") :: Instance)
				UiFx.Activate(slot(world, 3))
				UiFx.Activate(slot(world, 4))
				local k = indexOf(world.State, 1, "InkShotgun")
				t.expect(table.concat(world.Calls, ",")).toBe("Pick " .. tostring(k) .. ",Slot 3,Slot 4")
				t.expect(world.View:FirstSelectable()).toBe(card(world, "InkAK"))
			end)
			-- the index is the model's (Random first when it lists one), not the card's place in the row
			withWorld(state({ NoRandom = false }), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + RESPAWN + 0.1)
				UiFx.Activate(card(world, "InkBurstRifle") :: Instance)
				t.expect(table.concat(world.Calls, ",")).toBe("Pick " .. tostring(indexOf(world.State, 1, "InkBurstRifle")))
				t.expect(indexOf(world.State, 1, "InkBurstRifle")).toBe(3) -- Random 1, AK 2, Burst Rifle 3
			end)
		end)

		t.it("a pick fills its slot at once and the one-item slot it passes (D8), moves the stroke, swaps the list; nil until the last, then now + 0.3 (D7)", function()
			withWorld(blank(), function(world)
				local at = open(world, "Join")
				stepTo(world, at + 1)
				local oldAK = card(world, "InkAK") :: GuiButton
				local result, goneAt, pickedAt = pick(world, "InkBurstRifle")
				t.expect(table.concat(result.Skipped, ",")).toBe("2")
				t.expect(result.Next).toBe(3)
				t.expect(goneAt).toBeNil()
				-- at once, before a frame
				local info = world.View:Inspect()
				t.expect(table.concat(info.Slots, ",")).toBe("InkBurstRifle,InkPistol,,")
				t.expect(info.StrokeStep).toBe(3)
				t.expect(info.ListStep).toBe(3)
				t.expect(table.concat(info.Cards, ",")).toBe("InkGrenade,InkRPG")
				t.expect(info.Ready).toBe(false)
				t.expect(oldAK.Parent).toBeNil() -- the old list is gone
				t.expect(card(world, "InkAK")).toBeNil()
				-- the slot's picture pops x1.15 -> 1 in 0.12 s, the passed slot's 0.04 s later; the stroke pops on slot 3
				stepTo(world, pickedAt + 0.01)
				info = world.View:Inspect()
				t.expect(joined(info.SlotPictures)).toBe("true,false,false,false")
				local render1 = find(slot(world, 1), "Render") :: GuiObject
				local rest1 = restSize("InkBurstRifle", "Slot")
				t.expect(render1.Size.X.Scale / rest1.X).toBeGreaterThan(1)
				t.expect(render1.Size.X.Scale / rest1.X).toBeLessThanOrEqual(1.15 + 1e-6)
				local stroke = (world.Content :: any).Stroke :: GuiObject
				local strokeBase = (find(template(), "Screen.Board.Content.Stroke") :: GuiObject).Size
				t.expect(info.Stroke).toBe(true)
				t.expect(stroke.Position.X.Scale).toBeCloseTo((slotCentre(world, 3)), 1e-6)
				t.expect(stroke.Size.X.Scale / strokeBase.X.Scale).toBeGreaterThan(1)
				stepTo(world, pickedAt + 0.05)
				t.expect(joined(world.View:Inspect().SlotPictures)).toBe("true,true,false,false")
				t.expect((find(slot(world, 2), "Render") :: ImageLabel).Image).toBe((EquipViewV4.Images :: any).InkPistol)
				stepTo(world, pickedAt + 0.3)
				t.expect(render1.Size.X.Scale).toBeCloseTo(rest1.X, 1e-6)
				t.expect(stroke.Size).toBe(strokeBase)
				-- the utility, then the ability: the last one leaves the state Ready and says when the screen is gone
				local second, goneAt2 = pick(world, "InkRPG")
				t.expect(second.Next).toBe(4)
				t.expect(goneAt2).toBeNil()
				t.expect(world.View:Inspect().StrokeStep).toBe(4)
				t.expect(table.concat(world.View:Inspect().Cards, ",")).toBe("TidalSlam,InkTempest")
				run(world, 0.3)
				local last, goneAt3, lastAt = pick(world, "InkTempest")
				t.expect(last.Next).toBeNil()
				t.expect(world.State.Phase).toBe("Ready")
				t.expect(goneAt3).never.toBeNil()
				t.expect(goneAt3 :: number).toBeCloseTo(lastAt + GONE, 1e-9)
				info = world.View:Inspect()
				t.expect(info.Ready).toBe(true)
				t.expect(table.concat(info.Slots, ",")).toBe("InkBurstRifle,InkPistol,InkRPG,InkTempest")
				t.expect(table.concat(info.Cards, ",")).toBe("TidalSlam,InkTempest") -- the list stays until the screen goes
				t.expect(info.Current).toBe("InkTempest")
				run(world, 0.2)
				t.expect(world.View:Inspect().Selected).toBe("InkTempest")
				t.expect(world.View:Inspect().SlotPictures[4]).toBe(true)
				-- the list takes no more presses; a pad lands on the slot
				UiFx.Activate(card(world, "TidalSlam") :: Instance)
				t.expect(#world.Calls).toBe(0)
				t.expect(world.View:FirstSelectable()).toBe(slot(world, 4))
			end)
		end)

		t.it("a slot opened by hand (Went) takes the stroke and its list at once; ignored with nothing to pick or once closed", function()
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				EquipModel.go(world.State, 4)
				world.View:Went(world.State, 1, world.T)
				local info = world.View:Inspect()
				t.expect(info.StrokeStep).toBe(4)
				t.expect(info.ListStep).toBe(4)
				t.expect(table.concat(info.Cards, ",")).toBe("TidalSlam,InkTempest")
				t.expect(info.Current).toBe("TidalSlam")
				t.expect(info.Ready).toBe(false)
				run(world, 0.2)
				info = world.View:Inspect()
				t.expect(info.Selected).toBe("TidalSlam")
				local stroke = (world.Content :: any).Stroke :: GuiObject
				t.expect(stroke.Position.X.Scale).toBeCloseTo((slotCentre(world, 4)), 1e-6)
				-- a one-item slot still opens its list
				EquipModel.go(world.State, 2)
				world.View:Went(world.State, 4, world.T)
				t.expect(table.concat(world.View:Inspect().Cards, ",")).toBe("InkPistol")
				-- idle (nothing being picked): nothing moves
				EquipModel.idle(world.State)
				world.View:Went(world.State, 2, world.T)
				t.expect(world.View:Inspect().StrokeStep).toBe(2)
				t.expect(table.concat(world.View:Inspect().Cards, ",")).toBe("InkPistol")
				-- closed: nothing either
				world.View:Close(world.T)
				EquipModel.go(world.State, 1)
				world.View:Went(world.State, nil, world.T)
				t.expect(world.View:Inspect().StrokeStep).toBe(2)
				t.expect(table.concat(world.View:Inspect().Cards, ",")).toBe("InkPistol")
			end)
		end)

		t.it("SPAWN too early (Incomplete): the empty slot and its stroke shake up to 7 px, the toast says what to pick, then fades", function()
			withWorld(blank(), function(world)
				local at = open(world, "Join")
				stepTo(world, at + 1)
				local root = slot(world, 1)
				local base = root.Position
				local stroke = (world.Content :: any).Stroke :: GuiObject
				local x = slotCentre(world, 1)
				local slotsW = ((world.Content :: any).Slots :: GuiObject).Size.X.Scale * W
				world.View:Incomplete(world.State, 1, world.T)
				local from = world.T
				local moved, strokeMoved = 0, 0
				for _ = 1, 18 do
					run(world, DT)
					moved = math.max(moved, math.abs(root.Position.X.Scale - base.X.Scale) * slotsW)
					strokeMoved = math.max(strokeMoved, math.abs(stroke.Position.X.Scale - x) * W)
				end
				t.expect(moved).toBeGreaterThan(2)
				t.expect(moved).toBeLessThanOrEqual(7 + 1e-3)
				t.expect(strokeMoved).toBeGreaterThan(2)
				t.expect(world.View:Inspect().Toast).toBe("Pick your primary first")
				local toast = (world.Content :: any).Toast :: GuiObject
				t.expect(toast.Size.X.Scale * W).toBeCloseTo(460, 1e-3) -- the picking frame's 460 px for these words
				stepTo(world, from + 0.33)
				t.expect(root.Position).toBe(base)
				t.expect(stroke.Position.X.Scale).toBeCloseTo(x, 1e-6)
				stepTo(world, from + 2)
				t.expect(world.View:Inspect().Toast).toBeNil()
				for step, words in { "Pick your primary first", "Pick your secondary first", "Pick your utility first", "Pick your ability first" } do
					world.View:Incomplete(world.State, step, world.T)
					run(world, 0.2)
					t.expect(world.View:Inspect().Toast).toBe(words)
				end
				t.expect(#world.Calls).toBe(0)
			end)
		end)

		t.it("the card you are on wears the white Selected frame (D10, D15): pad, mouse or pad selection, else the slot's item; one at a time", function()
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				local function selected(): string
					local out = {}
					for _, one in cards(world) do
						local sel = (find(one, "Sel") :: GuiObject).Visible
						t.expect((find(one, "Body") :: GuiObject).Visible).toBe(not sel)
						if sel then
							table.insert(out, (string.gsub(one.Name, "^Card_", "")))
						end
					end
					return table.concat(out, ",")
				end
				local ak = card(world, "InkAK") :: GuiButton
				local titleY = (find(template(), "Screen.Board.Content.Templates.Card.Title") :: GuiObject).Position.Y.Scale
				local selY = (find(ak, "Sel") :: Instance):GetAttribute("TitleY") :: number
				t.expect(world.View:Inspect().Selected).toBe("InkAK")
				t.expect(selected()).toBe("InkAK")
				t.expect((find(ak, "Title") :: GuiObject).Position.Y.Scale).toBeCloseTo(selY, 1e-6) -- the Selected title sits higher
				-- the pad (HoverTile) on card 3: that card, over its neighbours, x1.1
				world.View:HoverTile(3)
				run(world, 0.3)
				local shotgun = card(world, "InkShotgun") :: GuiButton
				t.expect(world.View:Inspect().Selected).toBe("InkShotgun")
				t.expect(selected()).toBe("InkShotgun")
				t.expect(shotgun.ZIndex).toBe(3)
				t.expect(ak.ZIndex).toBe(1)
				t.expect(shotgun.Size.X.Scale / ak.Size.X.Scale).toBeCloseTo(1.1, 0.01)
				t.expect((find(ak, "Title") :: GuiObject).Position.Y.Scale).toBeCloseTo(titleY, 1e-6)
				-- off the cards: the slot's item again
				world.View:HoverTile(0)
				run(world, 0.3)
				t.expect(world.View:Inspect().Selected).toBe("InkAK")
				t.expect(selected()).toBe("InkAK")
				t.expect(shotgun.Size.X.Scale).toBeCloseTo(ak.Size.X.Scale, 1e-4)
				-- the mouse (UiFx's pointer events): hover, press x0.9, leave
				local burst = card(world, "InkBurstRifle") :: GuiButton
				local handle = UiFx.Get(burst)
				t.expect(handle).never.toBeNil()
				handle:Feed("PointerEnter")
				run(world, 0.3)
				t.expect(world.View:Inspect().Selected).toBe("InkBurstRifle")
				t.expect(selected()).toBe("InkBurstRifle")
				t.expect(burst.Size.X.Scale / ak.Size.X.Scale).toBeCloseTo(1.1, 0.01)
				handle:Feed("PressDown")
				run(world, 0.3)
				t.expect(burst.Size.X.Scale / ak.Size.X.Scale).toBeCloseTo(0.9, 0.01)
				handle:Feed("PressUp")
				handle:Feed("PointerLeave")
				run(world, 0.3)
				t.expect(world.View:Inspect().Selected).toBe("InkAK")
				t.expect(burst.Size.X.Scale).toBeCloseTo(ak.Size.X.Scale, 1e-4)
				-- a pad's GuiService selection
				local sniper = UiFx.Get(card(world, "InkSniper") :: Instance)
				sniper:Feed("SelectionGained")
				run(world, 0.1)
				t.expect(world.View:Inspect().Selected).toBe("InkSniper")
				sniper:Feed("SelectionLost")
				run(world, 0.1)
				t.expect(world.View:Inspect().Selected).toBe("InkAK")
			end)
			-- a blank join: nothing in the slot, so nothing is selected until you are on a card
			withWorld(blank(), function(world)
				local at = open(world, "Join")
				stepTo(world, at + 1)
				t.expect(world.View:Inspect().Selected).toBeNil()
				world.View:HoverTile(2)
				run(world, 0.1)
				t.expect(world.View:Inspect().Selected).toBe("InkBurstRifle")
			end)
		end)

		t.it("Close hides the whole screen at once and takes no more presses; the next open starts over", function()
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				world.View:Incomplete(world.State, 3, world.T)
				run(world, 0.2)
				t.expect(world.View:Inspect().Toast).toBe("Pick your utility first")
				local ak = card(world, "InkAK") :: GuiButton
				world.View:Close(world.T)
				local info = world.View:Inspect() -- before a frame
				t.expect(info.Shown).toBe(false)
				t.expect(info.Open).toBe(false)
				t.expect(info.Toast).toBeNil()
				t.expect(world.Content.Visible).toBe(false)
				t.expect(((world.Content :: any).Toast :: GuiObject).Visible).toBe(false)
				run(world, 1)
				t.expect(world.View:Inspect().Shown).toBe(false)
				UiFx.Activate(ak)
				UiFx.Activate(slot(world, 2))
				t.expect(#world.Calls).toBe(0)
				local result = EquipModel.dPick(world.State, 1, "InkShotgun")
				t.expect(world.View:Picked(world.State, 1, 3, result, world.T)).toBeNil()
				-- the next death opens it again from the start
				local again = open(world, "Respawn")
				t.expect(world.View:Inspect().Shown).toBe(false)
				stepTo(world, again + RESPAWN)
				info = world.View:Inspect()
				t.expect(info.Shown).toBe(true)
				t.expect(info.Open).toBe(true)
				t.expect(info.StrokeStep).toBe(world.State.Step)
				t.expect(table.concat(info.Cards, ",")).toBe("InkGrenade,InkRPG")
				t.expect(info.Slots[1]).toBe("InkShotgun")
				t.expect(info.Toast).toBeNil()
			end)
		end)

		t.it("phones (D12): ForcePhone scales the whole screen x1.25 at once and back; unforced it follows the screen's height", function()
			withWorld(state(), function(world)
				t.expect(EquipViewV4.PhoneScale).toBe(1.25)
				t.expect(EquipViewV4.PhoneHeight).toBe(500)
				local phone = (world.Content :: any).Phone :: UIScale
				local at = open(world, "Respawn")
				stepTo(world, at + 0.5)
				world.View.ForcePhone = true
				run(world, DT)
				local info = world.View:Inspect()
				t.expect(info.Phone).toBe(true)
				t.expect(info.PhoneScale).toBe(1.25)
				t.expect(phone.Scale).toBe(1.25)
				t.expect(table.concat(info.Cards, ",")).toBe("InkAK,InkBurstRifle,InkShotgun,InkSniper")
				world.View.ForcePhone = false
				run(world, DT)
				t.expect(world.View:Inspect().Phone).toBe(false)
				t.expect(world.View:Inspect().PhoneScale).toBe(1)
				t.expect(phone.Scale).toBe(1)
				world.View.ForcePhone = nil
				run(world, DT)
				local height = world.Gui.AbsoluteSize.Y
				local small = height > 1 and height < EquipViewV4.PhoneHeight
				t.expect(world.View:Inspect().Phone).toBe(small)
				t.expect(phone.Scale).toBe(if small then 1.25 else 1)
			end)
		end)

		t.it("a refused save punches the slots x0.94 and back in 0.2 s; Category, Quick, Save and Saved change nothing", function()
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				local root = slot(world, 1)
				local base = root.Size
				world.View:Refused(world.T)
				local from = world.T
				run(world, 0.05)
				t.expect(root.Size.X.Scale).toBeLessThan(base.X.Scale)
				t.expect(root.Size.X.Scale).toBeGreaterThanOrEqual(base.X.Scale * 0.94 - 1e-9)
				stepTo(world, from + 0.21)
				t.expect(root.Size).toBe(base)
				local before = world.View:Inspect()
				world.View:Category(world.State, 2, world.T)
				world.View:Save(world.State, 1, true, world.T)
				world.View:Saved(1, world.T)
				world.View:Quick(world.State, 1, world.T)
				run(world, 0.1)
				local after = world.View:Inspect()
				t.expect(after.StrokeStep).toBe(before.StrokeStep)
				t.expect(table.concat(after.Cards, ",")).toBe(table.concat(before.Cards, ","))
				t.expect(table.concat(after.Slots, ",")).toBe(table.concat(before.Slots, ","))
				t.expect(after.Shown).toBe(true)
				t.expect(#world.Calls).toBe(0)
			end)
		end)

		t.it("Refresh keeps the cards while the list is the same, rebuilds it when an item unlocks, redraws a changed slot", function()
			withWorld(state(), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				local ak = card(world, "InkAK")
				world.View:Refresh(world.State, world.T)
				t.expect(card(world, "InkAK")).toBe(ak)
				-- the Sniper bought: the list is built again with it unlocked
				table.insert(world.State.Choices.Primary, "InkSniper")
				world.View:Refresh(world.State, world.T)
				t.expect(card(world, "InkAK") ~= ak).toBe(true)
				t.expect(#world.View:Inspect().Locked).toBe(0)
				t.expect((find(card(world, "InkSniper"), "Lock") :: GuiObject).Visible).toBe(false)
				-- the server's loadout moved the primary: that slot and the selected card follow
				world.State.Slots.Primary = "InkShotgun"
				world.View:Refresh(world.State, world.T)
				run(world, 0.2)
				local info = world.View:Inspect()
				t.expect(info.Slots[1]).toBe("InkShotgun")
				t.expect((find(slot(world, 1), "Render") :: ImageLabel).Image).toBe((EquipViewV4.Images :: any).InkShotgun)
				t.expect(info.Current).toBe("InkShotgun")
				t.expect(info.Selected).toBe("InkShotgun")
			end)
		end)

		t.it("Destroy leaves no EquipV4Runtime instance (the cards, a skinned gun's 3D render) and puts the slots back", function()
			withWorld(state({ Loadouts = loadouts("SpecSkin") }), function(world)
				local at = open(world, "Respawn")
				stepTo(world, at + 1)
				-- a gun on another skin is a WeaponModels 3D render (D2), marked as the binder's; its card wears it too
				local render1 = find(slot(world, 1), "Render") :: ImageLabel
				t.expect(render1.Image).toBe("")
				local icon = render1:FindFirstChildWhichIsA("ViewportFrame")
				t.expect(icon).never.toBeNil()
				t.expect((icon :: Instance):GetAttribute(RUNTIME)).toBe(true)
				t.expect((find(card(world, "InkAK"), "Render") :: Instance):FindFirstChildWhichIsA("ViewportFrame")).never.toBeNil()
				world.View:Incomplete(world.State, 3, world.T)
				world.View:HoverTile(2)
				run(world, 0.2)
				world.View:Destroy()
				world.Destroyed = true
				local left = {}
				for _, d in world.Gui:GetDescendants() do
					if d:GetAttribute(RUNTIME) == true or d:IsA("ViewportFrame") then
						table.insert(left, d:GetFullName())
					end
				end
				t.expect(table.concat(left, ", ")).toBe("")
				t.expect(#cards(world)).toBe(0)
				for i = 1, 4 do
					local root = slot(world, i)
					local authored = find(template(), "Screen.Board.Content.Slots.Slot" .. i) :: GuiObject
					t.expect(root.Size).toBe(authored.Size)
					t.expect(root.Position).toBe(authored.Position)
					local render = find(root, "Render") :: ImageLabel
					t.expect(render.Visible).toBe(false)
					t.expect(render.Image).toBe("")
				end
				t.expect(world.View:Inspect().Open).toBe(false)
				t.expect(#world.Calls).toBe(0)
			end)
		end)

		t.it("EquipViewV4.new refuses the V3 template and a screen missing a part, naming it", function()
			withHost(function(host)
				local v3 = templateV3()
				if v3 ~= nil then
					local copy = copyOf(v3 :: ScreenGui, host)
					t.expect(function()
						EquipViewV4.new(copy, {})
					end).toThrow("EquipScreen (V4): missing")
				end
				local empty = Instance.new("ScreenGui")
				empty.Parent = host
				t.expect(function()
					EquipViewV4.new(empty, {})
				end).toThrow("EquipScreen (V4): missing Screen")
				for _, path in { "Slots.Slot3.Render", "Templates.Card.Lock.Price.Amount", "Templates.Card.Sel.Fill", "Toast.Bar", "Stroke" } do
					local copy = copyOf(template() :: ScreenGui, host)
					local part = find(copy, "Screen.Board.Content." .. path) :: Instance
					part:Destroy()
					t.expect(function()
						EquipViewV4.new(copy, {})
					end).toThrow("EquipScreen (V4): missing " .. path)
				end
			end)
		end)
	end)

	t.describe("lifecycle", function()
		t.it("never touches the template, which keeps every anchor at 0.5, 0.5", function()
			withWorld(blank(), function(world)
				local at = open(world, "Join")
				stepTo(world, at + 1)
				pick(world, "InkShotgun")
				run(world, 0.5)
				world.View:Close(world.T)
				world.View:Destroy()
				world.Destroyed = true
			end)
			local source = template() :: ScreenGui
			for _, d in source:GetDescendants() do
				if d:GetAttribute(RUNTIME) ~= nil then
					t.fail("runtime instance in the template: " .. d:GetFullName())
				end
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail("anchor not 0.5, 0.5: " .. d:GetFullName())
				end
				if d.Name == "UiFxScale" or d.Name == "UiFxHitArea" then
					t.fail("UiFx bound the template: " .. d:GetFullName())
				end
			end
			t.expect(source.Enabled).toBe(false)
			t.expect((find(source, "Screen.Board.Content") :: GuiObject).Visible).toBe(true)
			t.expect(#(find(source, "Screen.Board.Content.List") :: Instance):GetChildren()).toBe(0)
			t.expect(ServerStorage:FindFirstChild(FOLDER)).toBeNil()
		end)
	end)
end

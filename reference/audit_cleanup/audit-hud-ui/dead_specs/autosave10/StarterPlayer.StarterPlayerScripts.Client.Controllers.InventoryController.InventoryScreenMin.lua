--!strict
--[[
	InventoryController.InventoryScreenMin — the Lobby Minimal Inventory (2026-10-29; plan
	reference/lobby_minimal/screens/inventory/NOTES.md, decisions I1-I13 all on their recommendation; build contract
	reference/lobby_minimal/build/BUILD_CONTRACT.md; record reference/lobby_minimal/build/inventory/CHANGES.md).

	Two panes inside the shared minimal shell (MinimalKit): the tab's OWNED items on the left (Crates / Consumables
	tabs with totals and a NEW dot), the selected item's panel on the right, always visible:
	  crates       odds by rarity (best first), "See all 12 skins" (every skin with its own %, OWNED, fine print),
	               Open x1 / x5 / x10, or your max under 10 (the user's 10-14 rule, InventoryModel.useCounts)
	  boosts       what it does, a live status box (ACTIVE · 29:55 + bar), Use -> "Add 30 min" -> "Maxed (10 h)"
	  Quest Reroll "Choose a quest" -> pick one of the week's quests (finished ones can't be picked) -> Reroll
	                 (RequestUseItem { ItemId, Slot }, the slot the player picked; needs State.Quests)
	The party bar is not in this template (on stand-by in the parked V2). Motion: the kit's K1-K10 only, driven by
	Step(dt) (deterministic for specs). Picked by InventoryController.InventoryScreen when MinimalStyle.isMinimal()
	and the ScreenGui has a "Minimal" frame; the binder hides gui.Screen while bound.

	API (same as V1 / V2; InventoryController is unchanged)
	  InventoryScreenMin.bind(gui, { Back, Open(id, n), Use(id, slot?), Seen(id) }) -> binder
	  binder:SetState(state) / :PlayEntrance() / :Step(dt) / :Reset() / :Destroy() / :GetDefault() / :Inspect()
	  binder:OpenCard(id) -> true (select it; switches tab)   :CloseCard() (the skin list / quest picker, else nothing)
	  binder:IsCardOpen() (true while the skin list or the quest picker is open)   :CardItem() (the selected id)
	  binder:SetTab(kind | index) / :CycleTab(+1 / -1)   :Throw(id) -> 0   :Feedback(kind, id, text?)   :PunchCount(id)
	Template (Edit, once): InventoryScreenMin.buildTemplate(holder) -> the "Minimal" frame (MinimalKit);
	InventoryScreenMin.layout(refs, mode) places it for "Desktop" (1920 x 1080) or "Phone" (1097 x 507); the binder
	calls it again when Kit.fit changes mode. Rollback: MinimalStyle LobbyStyle = "Current" (V2 binds; no code change).
	Runtime instances carry the attribute InventoryRuntime and live only in the PlayerGui clone.
]]

local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Parent.Parent

local Kit = require(Client.UI.MinimalKit) :: any
local WeaponModels = require(Client.Controllers.LobbyController.WeaponModels) :: any
local InventoryModel = require(script.Parent.InventoryModel) :: any

local Style = Kit.Style
local C = Style.Color
local KM = Style.Motion

local InventoryScreenMin = {}

InventoryScreenMin.RuntimeAttribute = "InventoryRuntime"
InventoryScreenMin.Version = "InventoryMinimal"
InventoryScreenMin.SendTimeout = 4 -- s: a press with no answer frees the buttons again
InventoryScreenMin.NoticeFor = 3 -- s: a refusal line stays this long
InventoryScreenMin.TabNames = table.freeze({ "Crate", "Consumable" })
InventoryScreenMin.Hints = table.freeze({
	Keyboard = {
		{ Keys = { "Backspace" }, Label = "Back" },
		{ Keys = { "Q", "E" }, Label = "Tabs" },
		{ Keys = { "Enter" }, Label = "Select" },
	},
	Gamepad = {
		{ Keys = { "B" }, Label = "Back" },
		{ Keys = { "LB", "RB" }, Label = "Tabs" },
		{ Keys = { "X" }, Label = "All skins" },
		{ Keys = { "A" }, Label = "Select" },
	},
})

local RUNTIME = InventoryScreenMin.RuntimeAttribute
local GROUP = "InventoryGroup"
local TIMES = "\u{00D7}"

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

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
local function need(root: Instance?, path: string): any
	local found = find(root, path)
	if found == nil then
		error("InventoryScreenMin: the template has no " .. path, 3)
	end
	return found
end
local function mark(inst: Instance): Instance
	inst:SetAttribute(RUNTIME, true)
	return inst
end
local function setText(label: any, text: string)
	if label ~= nil and label.Text ~= text then
		label.Text = text
	end
end
local function setVisible(obj: any, on: boolean)
	if obj ~= nil and obj.Visible ~= on then
		obj.Visible = on
	end
end
local function safeCall(fn: any, ...: any)
	if type(fn) ~= "function" then
		return
	end
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[InventoryScreenMin] action failed: " .. tostring(err))
	end
end
local function placeBox(obj: any, b: { number }?)
	if obj ~= nil and b ~= nil then
		Kit.place(obj, b[1], b[2], b[3], b[4])
	end
end
-- a Kit.button at a new box: the button, its Row, Ring and Spinner follow
local function sizeButton(btn: any, x: number, y: number, w: number, h: number)
	Kit.place(btn, x, y, w, h)
	local row = btn:FindFirstChild("Row")
	if row then
		Kit.place(row, 0, 0, w, h)
	end
	local ring = btn:FindFirstChild("Ring")
	if ring then
		Kit.place(ring, -5, -5, w + 10, h + 10)
	end
	local spin = btn:FindFirstChild("Spinner")
	if spin then
		Kit.place(spin, (w - 22) / 2, (h - 22) / 2, 22, 22)
	end
end
local function iconOf(item: any): string
	if item == nil then
		return ""
	end
	if item.Kind == "Crate" then
		local id = (InventoryModel.CrateIcons :: any)[item.Id]
		return if type(id) == "string" then id else ""
	end
	return if type(item.Icon) == "string" then item.Icon else ""
end

------------------------------------------------------------------------------------------------
-- Alpha groups: a fade + offset for a frame and its descendants, nested (child alpha = own x parent's). Kit.reveal
-- owns one subtree each; the panel's views fade inside the panel, so they need nesting. Ring frames belong to the
-- kit's fx (K6) and are left alone.
------------------------------------------------------------------------------------------------

local FADE: { [string]: { string } } = {
	Frame = { "BackgroundTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	ScrollingFrame = { "BackgroundTransparency", "ScrollBarImageTransparency" },
	ViewportFrame = { "BackgroundTransparency", "ImageTransparency" },
	UIStroke = { "Transparency" },
}

local function newGroup(m: any, obj: GuiObject, parent: any?): any
	local g: any = {
		Obj = obj,
		Parent = parent,
		A = m:val(1),
		X = m:val(0),
		Y = m:val(0),
		Base = obj.Position,
		Eff = 1,
		Shown = true,
		Hidden = false, -- forced off (an empty tab's panel)
		_base = {},
		_last = -1,
	}
	obj:SetAttribute(GROUP, true)
	function g.Capture(_: any)
		for inst in g._base do
			if inst.Parent == nil then
				g._base[inst] = nil
			end
		end
		local function visit(inst: Instance)
			if inst ~= obj and inst:GetAttribute(GROUP) == true then
				return
			end
			if inst.Name == "Ring" then
				return
			end
			local props = FADE[inst.ClassName]
			if props and g._base[inst] == nil then
				local b = {}
				for _, p in props do
					b[p] = (inst :: any)[p]
				end
				g._base[inst] = b
			end
			for _, c in inst:GetChildren() do
				visit(c)
			end
		end
		visit(obj)
		g._last = -1
	end
	function g.Apply(_: any)
		local eff = if g.Hidden then 0 else g.A.V * (if g.Parent then g.Parent.Eff else 1)
		g.Eff = eff
		setVisible(obj, eff > 0.001)
		if eff > 0.001 and math.abs(eff - g._last) > 1e-4 then
			g._last = eff
			for inst, b in g._base do
				for p, base in b do
					(inst :: any)[p] = 1 - (1 - base) * eff
				end
			end
		end
		local pos = g.Base + UDim2.fromOffset(g.X.V, g.Y.V)
		if obj.Position ~= pos then
			obj.Position = pos
		end
	end
	function g.Rebase(_: any)
		g.Base = obj.Position - UDim2.fromOffset(g.X.V, g.Y.V)
	end
	-- K1 / K2 (Kit.open / Kit.close call these with stagger delays)
	function g.Show(_: any, delay: number?)
		g.Shown = true
		g.A:to(1, KM.K1.Content, "outCubic", delay or 0)
		g.Y:to(0, KM.K1.Content, "outCubic", delay or 0)
	end
	function g.Hide(_: any, delay: number?)
		g.Shown = false
		g.A:to(0, KM.K2.Content, "inCubic", delay or 0)
		g.Y:to(KM.K2.Drop, KM.K2.Content, "inCubic", delay or 0)
	end
	function g.Set(_: any, on: boolean, rise: number?)
		g.Shown = on
		g.A:set(if on then 1 else 0)
		g.Y:set(if on then 0 else (rise or KM.K1.Rise))
		g.X:set(0)
	end
	-- K3: fade to a (and shift in from dx) over the content time
	function g.Fade(_: any, a: number, seconds: number?, dx: number?)
		if dx ~= nil then
			g.X:set(dx)
			g.X:to(0, seconds or KM.K3.Content, "outCubic")
		end
		g.A:to(a, seconds or KM.K3.Content, if a > g.A.V then "outCubic" else "inQuad")
	end
	g:Capture()
	return g
end

------------------------------------------------------------------------------------------------
-- Template (Edit, once): the "Minimal" frame inside `holder` (a Folder in Drafts, or the live ScreenGui)
------------------------------------------------------------------------------------------------

local function rows(parent: Instance)
	local frame = Kit.make("Frame", { Name = "Rows" }, parent)
	Kit.place(frame, 24, 392, 600, 220)
	for i = 1, 5 do
		local row = Kit.make("Frame", { Name = "Row_" .. i }, frame)
		Kit.place(row, 0, (i - 1) * 44, 600, 44)
		local dot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = Style.rarity("Common") }, row)
		Kit.place(dot, 4, 18, 8, 8)
		Kit.corner(dot, 999)
		Kit.text(row, { Name = "Tier", Text = "Common", Role = "Body", X = 24, Y = 0, W = 170, H = 44 })
		Kit.text(row, { Name = "Skins", Text = "4 skins", Role = "Small", Color = "T2", X = 190, Y = 0, W = 140, H = 44 })
		Kit.text(row, { Name = "Pct", Text = "35%", Role = "Number", AlignX = "Right", X = 400, Y = 0, W = 200, H = 44 })
	end
end

function InventoryScreenMin.buildTemplate(holder: Instance): Frame
	local s = Kit.screen(holder, { Name = "Minimal" })
	local root, canvas = s.Root, s.Canvas
	root:SetAttribute("Version", InventoryScreenMin.Version)
	root:SetAttribute("Note", "Lobby Minimal Inventory (2026-10-29): built by reference/lobby_minimal/build/inventory/build_template.lua; bound by InventoryController.InventoryScreenMin")
	local shell = Kit.shell(canvas, {
		Title = "Inventory",
		Tabs = { "Crates 999 \u{2022}", "Consumables 999 \u{2022}" },
		Hints = InventoryScreenMin.Hints.Keyboard,
	})
	for _, tab in (shell.Tabs :: any):GetChildren() do
		local label = tab:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.RichText = true
		end
	end
	local content = shell.Content

	-- grid of owned items (cards are cloned here at runtime)
	local grid = Kit.make("ScrollingFrame", {
		Name = "Grid",
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.S3,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		CanvasSize = UDim2.new(),
		Selectable = false,
		ClipsDescendants = true,
	}, content)
	Kit.place(grid, 0, 0, 1112, 832)

	-- empty tab: one line + one action
	local empty = Kit.make("Frame", { Name = "Empty" }, content)
	Kit.place(empty, 0, 300, 1792, 160)
	Kit.text(empty, { Name = "Line", Text = "No crates yet.", Role = "Body", Color = "T2", AlignX = "Center", X = 0, Y = 0, W = 1792, H = 30 })
	Kit.button(empty, { Name = "Action", Kind = "Secondary", Text = "Back to lobby", IconRight = "arrow", X = 766, Y = 54, W = 260, H = 48 })
	empty.Visible = false

	-- the detail panel: Plate (the card look) + Body > Main / List / Picker / Foot
	local panel = Kit.make("Frame", { Name = "Panel" }, content)
	Kit.place(panel, 1144, 0, 648, 832)
	local plate = Kit.panel(panel, { Name = "Plate", X = 0, Y = 0, W = 648, H = 832 })
	plate.ZIndex = 1
	local body = Kit.make("Frame", { Name = "Body", ZIndex = 2 }, panel)
	Kit.place(body, 0, 0, 648, 832)

	local main = Kit.make("Frame", { Name = "Main", ZIndex = 2 }, body)
	Kit.place(main, 0, 0, 648, 832)
	Kit.image(main, { Name = "Picture", X = 24, Y = 24, W = 600, H = 220 })
	Kit.text(main, { Name = "ItemName", Text = "Koi Crate", Role = "H2", X = 24, Y = 260, W = 460, H = 34 })
	Kit.text(main, { Name = "Count", Text = TIMES .. "7", Role = "Number", Size = 28, AlignX = "Right", X = 484, Y = 258, W = 140, H = 36 })
	Kit.text(main, { Name = "Meta", Text = "12 skins", Role = "Small", Color = "T2", X = 24, Y = 300, W = 600, H = 22 })
	local divider = Kit.make("Frame", { Name = "Divider", BackgroundColor3 = C.Line, BackgroundTransparency = Style.LineTransparency }, main)
	Kit.place(divider, 24, 336, 600, 1)
	Kit.text(main, { Name = "Label", Text = "Your odds", Caps = true, Role = "Label", Color = "T2", X = 24, Y = 356, W = 300, H = 18 })
	Kit.button(main, { Name = "AllSkins", Kind = "Ghost", Small = true, Text = "See all 12 skins", IconRight = "arrow", X = 430, Y = 346, W = 206, H = 40 })
	rows(main)
	Kit.text(main, { Name = "Fine", Text = InventoryModel.minFine(), Role = "Small", Color = "T3", Wrap = true, AlignY = "Top", X = 24, Y = 628, W = 600, H = 40 })
	Kit.text(main, { Name = "Desc", Text = "", Role = "Body", Color = "T2", Wrap = true, AlignY = "Top", X = 24, Y = 388, W = 600, H = 80 })
	local status = Kit.make("Frame", { Name = "Status", BackgroundColor3 = C.S2 }, main)
	Kit.place(status, 24, 476, 600, 84)
	Kit.corner(status, 10)
	status.ClipsDescendants = true
	Kit.text(status, { Name = "State", Text = "NOT ACTIVE", Role = "Label", Color = "T3", X = 20, Y = 14, W = 300, H = 20 })
	Kit.text(status, { Name = "Line", Text = "Lasts 30:00 once you use it", Role = "Small", Color = "T2", X = 20, Y = 42, W = 360, H = 24 })
	Kit.text(status, { Name = "Time", Text = "30:00", Role = "Number", Size = 30, AlignX = "Right", X = 380, Y = 20, W = 200, H = 44 })
	local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Accent }, status)
	Kit.place(bar, 0, 80, 0, 4)
	Kit.text(main, { Name = "Stack", Text = "Using another adds 30 min, up to 10 h.", Role = "Small", Color = "T3", X = 24, Y = 576, W = 600, H = 20 })

	local list = Kit.make("Frame", { Name = "List", ZIndex = 2 }, body)
	Kit.place(list, 0, 0, 648, 832)
	Kit.button(list, { Name = "Back", Kind = "Ghost", Small = true, Text = "Odds", Icon = "back", X = 12, Y = 20, W = 112, H = 40 })
	Kit.text(list, { Name = "Title", Text = "Koi Crate \u{00B7} every skin", Role = "H3", X = 24, Y = 72, W = 600, H = 30 })
	Kit.text(list, { Name = "Sub", Text = "The chance of each skin, per crate", Role = "Small", Color = "T2", X = 24, Y = 104, W = 600, H = 20 })
	local scroll = Kit.make("ScrollingFrame", {
		Name = "Scroll",
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.S3,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		CanvasSize = UDim2.new(),
		Selectable = false,
		ClipsDescendants = true,
	}, list)
	Kit.place(scroll, 24, 144, 600, 556)
	list.Visible = false

	local picker = Kit.make("Frame", { Name = "Picker", ZIndex = 2 }, body)
	Kit.place(picker, 0, 0, 648, 832)
	Kit.button(picker, { Name = "Back", Kind = "Ghost", Small = true, Text = "Cancel", Icon = "back", X = 12, Y = 20, W = 124, H = 40 })
	Kit.text(picker, { Name = "Title", Text = "Reroll which quest?", Role = "H3", X = 24, Y = 72, W = 600, H = 30 })
	Kit.text(picker, { Name = "Sub", Text = "Pick one. It's swapped for a new quest and its progress resets.", Role = "Small", Color = "T2", X = 24, Y = 104, W = 600, H = 20 })
	local quests = Kit.make("Frame", { Name = "Quests" }, picker)
	Kit.place(quests, 24, 152, 600, 240)
	for i = 1, 3 do
		local q = Kit.card(quests, { Name = "Quest_" .. i, X = 0, Y = (i - 1) * 84, W = 600, H = 72 })
		Kit.icon(q, { Name = "Icon", Icon = "target", Size = 22, Color = "T2", X = 20, Y = 25 })
		Kit.text(q, { Name = "Text", Text = "Quest " .. i, Role = "Body", X = 56, Y = 0, W = 380, H = 72 })
		Kit.text(q, { Name = "Progress", Text = "0 / 0", Role = "Number", Size = 16, Color = "T2", AlignX = "Right", X = 440, Y = 0, W = 140, H = 72 })
		local hit = Kit.make("TextButton", { Name = "Hit", Text = "", Selectable = true, ZIndex = 5 }, q)
		Kit.place(hit, 0, 0, 600, 72)
	end
	picker.Visible = false

	local foot = Kit.make("Frame", { Name = "Foot", ZIndex = 2 }, body)
	Kit.place(foot, 0, 0, 648, 832)
	local where = Kit.make("Frame", { Name = "Where" }, foot)
	Kit.place(where, 24, 716, 600, 24)
	Kit.icon(where, { Name = "Icon", Icon = "crate", Size = 18, Color = "T2", X = 0, Y = 3 })
	local ws = Kit.spinner(where, { Name = "Spinner", Size = 18, X = 0, Y = 3 })
	ws.Visible = false
	Kit.text(where, { Name = "Text", Text = "Opens on the lobby plate", Role = "Small", Color = "T2", X = 28, Y = 0, W = 572, H = 24 })
	for i = 1, 3 do
		local b = Kit.button(foot, { Name = "Use_" .. i, Kind = "Primary", Text = "Open " .. TIMES .. "1", X = 24 + (i - 1) * 204, Y = 752, W = 192, H = 56 })
		local sp = Kit.spinner(b, { Name = "Spinner", X = 85, Y = 17, Size = 22, Color = "OnAccent" })
		sp.ZIndex = b.ZIndex + 3
		sp.Visible = false
	end

	Kit.toast(canvas, { Bottom = 112 })

	-- runtime templates (hidden; cloned by the binder)
	local templates = Kit.make("Frame", { Name = "Templates", Visible = false }, root)
	Kit.place(templates, 0, 0, 1920, 1080)
	local card = Kit.card(templates, { Name = "Card", X = 0, Y = 0, W = 360, H = 328 })
	Kit.image(card, { Name = "Picture", X = 24, Y = 24, W = 312, H = 200 })
	Kit.text(card, { Name = "ItemName", Text = "Koi Crate", Role = "H3", X = 24, Y = 244, W = 236, H = 28 })
	Kit.text(card, { Name = "Count", Text = TIMES .. "7", Role = "Number", Size = 22, AlignX = "Right", X = 260, Y = 242, W = 76, H = 32 })
	Kit.text(card, { Name = "Meta", Text = "12 skins", Role = "Small", Color = "T2", X = 24, Y = 280, W = 312, H = 22 })
	local new = Kit.chip(card, { Name = "New", Text = "New", Fill = "Accent", Color = "OnAccent", X = 16, Y = 16, W = 54 })
	new.ZIndex = card.ZIndex + 2
	new.Visible = false
	local hit = Kit.make("TextButton", { Name = "Hit", Text = "", Selectable = true, ZIndex = 5 }, card)
	Kit.place(hit, 0, 0, 360, 328)

	local skin = Kit.make("Frame", { Name = "SkinRow" }, templates)
	Kit.place(skin, 0, 0, 600, 56)
	local line = Kit.make("Frame", { Name = "Line", BackgroundColor3 = C.Line, BackgroundTransparency = Style.LineTransparency }, skin)
	Kit.place(line, 0, 0, 600, 1)
	local edge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = Style.rarity("Common") }, skin)
	Kit.place(edge, 0, 10, 3, 36)
	Kit.corner(edge, 2)
	local thumb = Kit.make("Frame", { Name = "Thumb" }, skin)
	Kit.place(thumb, 14, 6, 80, 44)
	Kit.text(skin, { Name = "SkinName", Text = "Koi Pond", Role = "Body", X = 108, Y = 6, W = 310, H = 24 })
	local sub = Kit.text(skin, { Name = "Sub", Text = "Ink AK", Role = "Small", Color = "T2", X = 108, Y = 30, W = 310, H = 20 })
	sub.RichText = true
	Kit.chip(skin, { Name = "Owned", Text = "Owned", X = 424, Y = 15, W = 70 })
	Kit.text(skin, { Name = "Pct", Text = "3%", Role = "Number", AlignX = "Right", X = 500, Y = 0, W = 96, H = 56 })

	InventoryScreenMin.layout(InventoryScreenMin.refs(root), "Desktop")
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			assert(d.AnchorPoint == Vector2.new(0.5, 0.5) or d.Parent:FindFirstChildOfClass("UIListLayout") ~= nil,
				"InventoryScreenMin: " .. d:GetFullName() .. " is not anchored 0.5, 0.5")
		end
	end
	return root
end

------------------------------------------------------------------------------------------------
-- Refs + layout (the builder and the binder share them)
------------------------------------------------------------------------------------------------

function InventoryScreenMin.refs(root: Instance): any
	local canvas = need(root, "Canvas")
	local shellRoot = need(canvas, "Shell")
	local top = need(shellRoot, "Top")
	local P: any = { Root = root, Canvas = canvas, Scrim = find(root, "Scrim") }
	P.Shell = {
		Root = shellRoot,
		Top = top,
		Back = need(top, "Back"),
		Title = need(top, "Title"),
		Tabs = need(top, "Tabs"),
		Currency = need(top, "Currency"),
		Coins = need(top, "Currency.Coins.Amount"),
		Gems = need(top, "Currency.Gems.Amount"),
		Divider = need(shellRoot, "Divider"),
		Content = need(shellRoot, "Content"),
		Foot = need(shellRoot, "Foot"),
		Mode = "Desktop",
	}
	local content = P.Shell.Content
	P.Grid = need(content, "Grid")
	P.Empty = need(content, "Empty")
	P.EmptyLine = need(content, "Empty.Line")
	P.EmptyAction = need(content, "Empty.Action")
	P.Panel = need(content, "Panel")
	P.Plate = need(content, "Panel.Plate")
	P.Body = need(content, "Panel.Body")
	P.Main = need(P.Body, "Main")
	P.Picture = need(P.Main, "Picture")
	P.ItemName = need(P.Main, "ItemName")
	P.Count = need(P.Main, "Count")
	P.Meta = need(P.Main, "Meta")
	P.Divider = need(P.Main, "Divider")
	P.Label = need(P.Main, "Label")
	P.AllSkins = need(P.Main, "AllSkins")
	P.Rows = need(P.Main, "Rows")
	P.Row = {}
	for i = 1, 5 do
		P.Row[i] = need(P.Rows, "Row_" .. i)
	end
	P.Fine = need(P.Main, "Fine")
	P.Desc = need(P.Main, "Desc")
	P.Status = need(P.Main, "Status")
	P.Stack = need(P.Main, "Stack")
	P.List = need(P.Body, "List")
	P.ListBack = need(P.List, "Back")
	P.ListTitle = need(P.List, "Title")
	P.ListSub = need(P.List, "Sub")
	P.Scroll = need(P.List, "Scroll")
	P.Picker = need(P.Body, "Picker")
	P.PickerBack = need(P.Picker, "Back")
	P.PickerTitle = need(P.Picker, "Title")
	P.PickerSub = need(P.Picker, "Sub")
	P.Quests = need(P.Picker, "Quests")
	P.Quest = {}
	for i = 1, 3 do
		P.Quest[i] = need(P.Quests, "Quest_" .. i)
	end
	P.Foot = need(P.Body, "Foot")
	P.Where = need(P.Foot, "Where")
	P.WhereIcon = need(P.Where, "Icon")
	P.WhereSpinner = need(P.Where, "Spinner")
	P.WhereText = need(P.Where, "Text")
	P.Use = {}
	for i = 1, 3 do
		P.Use[i] = need(P.Foot, "Use_" .. i)
	end
	P.Toast = need(canvas, "Toast")
	P.Templates = need(root, "Templates")
	P.CardTemplate = need(P.Templates, "Card")
	P.SkinTemplate = need(P.Templates, "SkinRow")
	return P
end

local function layoutRow(row: any, w: number, h: number, skins: boolean)
	Kit.place(need(row, "Dot"), 4, (h - 8) / 2, 8, 8)
	Kit.place(need(row, "Tier"), 24, 0, 170, h)
	local s = need(row, "Skins")
	Kit.place(s, 190, 0, 140, h)
	s.Visible = skins
	Kit.place(need(row, "Pct"), w - 200, 0, 200, h)
end

-- One card's inner boxes for a mode (the card itself is placed by the binder's grid layout).
function InventoryScreenMin.layoutCard(card: any, mode: string)
	local L = (InventoryModel.MinLayout :: any)[mode] or InventoryModel.MinLayout.Desktop
	local w, h = L.CardW, L.CardH
	local c = L.Card
	Kit.design(card, w, h) -- children are placed in the card's design px
	placeBox(card:FindFirstChild("Picture"), c.Picture)
	placeBox(card:FindFirstChild("New"), c.New)
	local name = card:FindFirstChild("ItemName")
	placeBox(name, c.Name)
	if name then
		name.TextSize = c.NameSize
	end
	placeBox(card:FindFirstChild("Count"), c.Count)
	local meta = card:FindFirstChild("Meta")
	placeBox(meta, c.Meta)
	if meta then
		meta.TextSize = c.MetaSize
	end
	local hit = card:FindFirstChild("Hit")
	if hit then
		Kit.place(hit, 0, 0, w, h)
	end
	local ring = card:FindFirstChild("Ring")
	if ring then
		Kit.place(ring, -5, -5, w + 10, h + 10)
	end
	local edge = card:FindFirstChild("Edge")
	if edge then
		Kit.place(edge, 10, 0, w - 20, 3)
	end
	local new = card:FindFirstChild("New")
	if new then
		local label = new:FindFirstChild("Label")
		if label then
			Kit.place(label, 10, 0, c.New[3] - 18, c.New[4])
			label.TextSize = c.NewSize
		end
	end
end

function InventoryScreenMin.layout(P: any, mode: string)
	local L = (InventoryModel.MinLayout :: any)[mode] or InventoryModel.MinLayout.Desktop
	Kit.layoutShell(P.Shell, mode)
	-- tabs: a 56 px tap target on phones (the Tabs frame and its bar keep their 48 px row)
	for _, tab in P.Shell.Tabs:GetChildren() do
		local x, w = tab:GetAttribute("DesignX"), tab:GetAttribute("DesignW")
		if tab:GetAttribute("TabIndex") ~= nil and type(x) == "number" and type(w) == "number" then
			local h = L.TabH
			Kit.place(tab, x, (48 - h) / 2, w, h)
			local label = tab:FindFirstChild("Label")
			if label then
				Kit.place(label, 0, (h - 48) / 2, w, 44)
			end
			local ring = tab:FindFirstChild("Ring")
			if ring then
				Kit.place(ring, -5, -5, w + 10, h + 10)
			end
		end
	end
	placeBox(P.Grid, L.Grid)
	placeBox(P.Empty, L.Empty)
	local ew = L.Empty[3]
	Kit.place(P.EmptyLine, 0, 0, ew, 30)
	local aw = (Kit.size(P.EmptyAction))
	sizeButton(P.EmptyAction, (ew - aw) / 2, 54, aw, if mode == "Phone" then 56 else 48)
	placeBox(P.Panel, L.Panel)
	local pw, ph, pad = L.Panel[3], L.Panel[4], L.Pad
	for _, f in { P.Plate, P.Body, P.Main, P.List, P.Picker, P.Foot } do
		Kit.place(f, 0, 0, pw, ph)
	end
	local M = L.Main
	placeBox(P.Picture, M.Picture)
	placeBox(P.ItemName, M.Name)
	placeBox(P.Count, M.Count)
	placeBox(P.Meta, M.Meta)
	P.Meta.TextSize = M.MetaSize
	placeBox(P.Divider, M.Divider)
	placeBox(P.Label, M.Label)
	P.Label.TextSize = M.LabelSize
	local link = M.Link
	sizeButton(P.AllSkins, link[1], link[2], link[3], link[4])
	local linkLabel = find(P.AllSkins, "Row.Label")
	if linkLabel then
		linkLabel.TextSize = M.LinkSize
	end
	local rb = M.Rows
	Kit.place(P.Rows, rb[1], rb[2], rb[3], rb[4] * 5)
	for i, row in P.Row do
		Kit.place(row, 0, (i - 1) * rb[4], rb[3], rb[4])
		layoutRow(row, rb[3], rb[4], M.Skins)
	end
	placeBox(P.Fine, M.Fine)
	placeBox(P.Desc, M.Desc)
	P.Desc.TextSize = M.DescSize
	local sb = M.Status
	placeBox(P.Status, sb)
	local sw, sh = sb[3], sb[4]
	local inset = if mode == "Phone" then 16 else 20
	local stateLabel, lineLabel = need(P.Status, "State"), need(P.Status, "Line")
	Kit.place(stateLabel, inset, if mode == "Phone" then 10 else 14, sw - 220, 22)
	Kit.place(lineLabel, inset, if mode == "Phone" then 40 else 42, sw - 200, 24)
	stateLabel.TextSize = M.StatusSize
	lineLabel.TextSize = M.LineSize
	Kit.place(need(P.Status, "Time"), sw - 200 - inset, (sh - 4 - 44) / 2, 200, 44)
	placeBox(P.Stack, M.Stack)

	local LL = L.List
	sizeButton(P.ListBack, LL.Back[1], LL.Back[2], LL.Back[3], LL.Back[4])
	for _, b in { P.ListBack, P.PickerBack } do
		local label = find(b, "Row.Label")
		if label then
			label.TextSize = L.BackSize
		end
	end
	placeBox(P.ListTitle, LL.Title)
	placeBox(P.ListSub, LL.Sub)
	P.ListTitle.Visible = LL.Title ~= nil
	P.ListSub.Visible = LL.Sub ~= nil
	placeBox(P.Scroll, LL.Scroll)

	local PK = L.Picker
	sizeButton(P.PickerBack, PK.Back[1], PK.Back[2], PK.Back[3], PK.Back[4])
	placeBox(P.PickerTitle, PK.Title)
	placeBox(P.PickerSub, PK.Sub)
	P.PickerSub.Visible = PK.Sub ~= nil
	local qb = PK.Quests
	Kit.place(P.Quests, qb[1], qb[2], qb[3], 3 * PK.RowH + 2 * PK.RowGap)
	for i, q in P.Quest do
		local w, h = qb[3], PK.RowH
		Kit.place(q, 0, (i - 1) * (PK.RowH + PK.RowGap), w, h)
		Kit.place(need(q, "Icon"), 18, (h - 22) / 2, 22, 22)
		Kit.place(need(q, "Text"), 52, 0, w - 200, h)
		local progress = need(q, "Progress")
		Kit.place(progress, w - 156, 0, 140, h)
		progress.TextSize = PK.ProgressSize
		Kit.place(need(q, "Hit"), 0, 0, w, h)
		local ring = q:FindFirstChild("Ring")
		if ring then
			Kit.place(ring, -5, -5, w + 10, h + 10)
		end
		local edge = q:FindFirstChild("Edge")
		if edge then
			Kit.place(edge, 10, 0, w - 20, 3)
		end
	end

	local wb = L.Foot.Where
	if wb ~= nil then
		placeBox(P.Where, wb)
		Kit.place(P.WhereIcon, 0, (wb[4] - 18) / 2, 18, 18)
		Kit.place(P.WhereSpinner, 0, (wb[4] - 18) / 2, 18, 18)
		Kit.place(P.WhereText, 28, 0, wb[3] - 28, wb[4])
	end
	-- the Use buttons are placed by the binder per item (1-3 of them); the builder lays the desktop three
	local fb = L.Foot.Buttons
	for i, b in InventoryModel.minButtonRow(3, fb[3], L.Foot.Gap) do
		sizeButton(P.Use[i], fb[1] + b[1], fb[2], b[2], fb[4])
	end
	local cw, ch = Kit.size(P.Canvas)
	Kit.place(P.Toast, (cw - 520) / 2, ch - L.Toast.Bottom - 56, 520, 56)
	P.Shell.Mode = mode
end

------------------------------------------------------------------------------------------------
-- Bind
------------------------------------------------------------------------------------------------

local Binder = {}
Binder.__index = Binder

function InventoryScreenMin.bind(gui: ScreenGui, actions: any): any
	local root = need(gui, "Minimal")
	local P = InventoryScreenMin.refs(root)
	local self: any = setmetatable({}, Binder)
	self.Gui = gui
	self._root = root
	self._p = P
	self._actions = actions or {}
	self._m = Kit.motion()
	self._t = 0
	self._state = {}
	self._items = {}
	self._byId = {}
	self._cards = {} -- [id] = { Card, Hit, Fx, Item, Hover, Wire }
	self._num = {} -- [id] = Val (the shown count; K8)
	self._tab = 1
	self._sel = { Crate = nil, Consumable = nil }
	self._seen = {} -- NEW items already left (Seen sent)
	self._shownIds = {} -- items shown in the panel since the last open (for Seen on leave)
	self._defs = {}
	self._sending = nil
	self._notice = nil
	self._busy = false
	self._view = "Main" -- "Main" | "List" | "Picker"
	self._listFor = nil
	self._skinRows = {}
	self._picked = nil
	self._quests = {}
	self._panelFocus = false
	self._mode = "Desktop"
	self._entered = false
	self._nowBase = os.time()
	self._nowAt = 0
	self._wires = {}
	self._connections = {}
	self._groups = {}
	self._destroyed = false
	self._screenWasVisible = nil

	local m = self._m
	-- the old design stays in the gui, hidden while this binder is bound
	local old = gui:FindFirstChild("Screen")
	if old and old:IsA("GuiObject") then
		self._screenWasVisible = old.Visible
		old.Visible = false
	end
	root.Visible = true

	-- motion: shell reveals (K1 per group) + nested alpha groups for the content
	local shell = P.Shell
	self._reveals = {
		Top = Kit.reveal(m, shell.Top),
		Divider = Kit.reveal(m, shell.Divider, { Rise = 0 }),
		Foot = Kit.reveal(m, shell.Foot, { Rise = 8 }),
	}
	local function group(obj: GuiObject, parent: any?): any
		local g = newGroup(m, obj, parent)
		table.insert(self._groups, g)
		return g
	end
	self._g = {}
	self._g.Grid = group(P.Grid)
	self._g.Empty = group(P.Empty)
	self._g.Panel = group(P.Panel)
	self._g.Body = group(P.Body, self._g.Panel)
	self._g.Main = group(P.Main, self._g.Body)
	self._g.List = group(P.List, self._g.Body)
	self._g.Picker = group(P.Picker, self._g.Body)
	self._g.Foot = group(P.Foot, self._g.Body)
	self._g.List:Set(false, 0)
	self._g.Picker:Set(false, 0)
	self._g.Empty.Hidden = true
	self._blur = Kit.blur(m)
	self._toast = Kit.fxToast(m, P.Toast)
	self._coins = Kit.fxCount(m, shell.Coins, 0)
	self._gems = Kit.fxCount(m, shell.Gems, 0)
	Kit.fxSpinner(m, P.WhereSpinner)
	self._tabs = Kit.fxTabs(m, shell.Tabs, function(i: number, dir: number)
		self:_switchTab(i, dir, true)
	end)
	self._tabLabels = {}
	for i = 1, 2 do
		local tab = (self._tabs.Items :: any)[i]
		self._tabLabels[i] = tab and tab:FindFirstChild("Label")
		if self._tabLabels[i] then
			self._tabLabels[i].RichText = true
		end
	end

	-- buttons
	local function fxWire(button: any, onActivate: () -> (), sound: any?): any
		local fx = Kit.fxButton(m, button)
		local w = Kit.wire(button, function()
			if self._destroyed then
				return
			end
			onActivate()
		end, {
			Sound = sound,
			OnHover = function(on: boolean)
				fx:Hover(on)
			end,
			OnFocus = function(on: boolean)
				fx:Focus(on)
				if on and button:IsDescendantOf(P.Panel) then
					self._panelFocus = true
					self:_cardLooks()
				end
			end,
		})
		table.insert(self._wires, w)
		return fx
	end
	self._fx = {}
	self._fx.Back = fxWire(shell.Back, function()
		self._fx.Back:Press()
		self:_closeAndBack()
	end, "UiBack")
	self._fx.AllSkins = fxWire(P.AllSkins, function()
		self._fx.AllSkins:Press()
		self:_showList(true)
	end)
	self._fx.ListBack = fxWire(P.ListBack, function()
		self._fx.ListBack:Press()
		self:_showList(false)
	end, "UiBack")
	self._fx.PickerBack = fxWire(P.PickerBack, function()
		self._fx.PickerBack:Press()
		self:_showPicker(false)
	end, "UiBack")
	self._fx.EmptyAction = fxWire(P.EmptyAction, function()
		self._fx.EmptyAction:Press()
		self:_emptyAction()
	end)
	self._useFx = {}
	for i = 1, 3 do
		self._useFx[i] = fxWire(P.Use[i], function()
			self:_press(i)
		end, "UiConfirm")
	end
	for i = 1, 2 do
		local tab = (self._tabs.Items :: any)[i]
		if tab then
			table.insert(self._wires, Kit.wire(tab, function()
				self._tabs:Set(i)
			end))
		end
	end
	self._questFx = {}
	for i, q in P.Quest do
		local fx = Kit.fxCard(m, q)
		self._questFx[i] = fx
		local hit = q:FindFirstChild("Hit")
		table.insert(self._wires, Kit.wire(hit, function()
			fx:Press()
			self:_pickQuest(i)
		end, {
			OnHover = function(on: boolean)
				fx:Hover(on)
			end,
			OnFocus = function(on: boolean)
				if on then
					self._panelFocus = true
					self:_cardLooks()
				end
			end,
		}))
	end

	-- gamepad X: the skin list; input kind: the footer hints
	table.insert(self._connections, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if self._destroyed or not self:_shown() then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonX then
			local item = self:_item()
			if item ~= nil and item.Kind == "Crate" and self._view ~= "Picker" then
				self:_showList(self._view ~= "List")
			end
		end
	end))
	table.insert(self._connections, Kit.onInputKind(function(kind: string)
		self:_hints(kind)
	end))
	self:_hints(Kit.inputKind())

	-- one scaling rule (PC / console / tablet: 1920 x 1080 fit; phone < 500 pt tall: 1097 x 507)
	self._fit = Kit.fit(root, P.Canvas, function(mode: string)
		self:_layout(mode)
	end)

	self:SetState({})
	self:_setAll(true)
	self:_applyGroups()
	return self
end

------------------------------------------------------------------------------------------------
-- Clock, mode, groups
------------------------------------------------------------------------------------------------

function Binder._shown(self: any): boolean
	return self.Gui.Enabled and self.Gui.Parent ~= nil
end
function Binder._now(self: any): number
	return self._nowBase + (self._t - self._nowAt)
end
function Binder._applyGroups(self: any)
	for _, g in self._groups do
		g:Apply()
	end
end
function Binder._setAll(self: any, on: boolean)
	for _, r in self._reveals do
		r:Set(on)
	end
	self._g.Grid:Set(on)
	self._g.Panel:Set(on)
	self._g.Empty:Set(on)
end
function Binder._hints(self: any, kind: string)
	local list = if kind == "Gamepad" then InventoryScreenMin.Hints.Gamepad else InventoryScreenMin.Hints.Keyboard
	pcall(Kit.setHints, self._p.Shell, list, kind)
	self._inputKind = kind
end
function Binder._layout(self: any, mode: string)
	self._mode = mode
	InventoryScreenMin.layout(self._p, mode)
	for _, r in self._reveals do
		if r.Rebase then
			r:Rebase()
		end
	end
	for _, fx in self._fx do
		fx:Rebase()
	end
	for _, rec in self._cards do
		InventoryScreenMin.layoutCard(rec.Card, mode)
	end
	self._buttonsKey = nil
	self:_layoutCards()
	self:_fill(false)
	local item = self:_item()
	if self._view == "List" and item ~= nil then
		self._listFor = nil
		self:_buildList(item.Id)
	end
	for _, g in self._groups do
		g:Rebase()
	end
	self:_hints(self._inputKind or "Keyboard")
end
-- test hook / device check: lay out for a mode without a real screen size
function Binder.SetMode(self: any, mode: string)
	self:_layout(mode)
	self:_applyGroups()
end
-- device check (build/tools/dump_layout.lua): AbsoluteSize signals don't fire in Edit, so refit by hand
function Binder.Refit(self: any)
	if self._fit then
		self._fit:Refresh()
	end
	self:_applyGroups()
end

------------------------------------------------------------------------------------------------
-- State
------------------------------------------------------------------------------------------------

function Binder._kind(self: any): string
	return InventoryScreenMin.TabNames[self._tab]
end
function Binder._item(self: any): any
	local id = self._sel[self:_kind()]
	return if id ~= nil then self._byId[id] else nil
end
function Binder._tabItems(self: any, kind: string?): { any }
	return InventoryModel.minTab(self._items, kind or self:_kind())
end

function Binder.SetState(self: any, state: any)
	if self._destroyed then
		return
	end
	local s = if type(state) == "table" then state else {}
	self._state = s
	self._nowBase = if type(s.Now) == "number" then s.Now else os.time()
	self._nowAt = self._t
	self._busy = s.Busy == true
	local items = InventoryModel.items(s)
	local byId = {}
	for _, item in items do
		byId[item.Id] = item
	end
	self._items = items
	self._byId = byId
	local animate = self:_shown() and self._entered
	-- cards: new ones cloned, gone ones removed
	local changed = false
	for id, rec in self._cards do
		if byId[id] == nil then
			self:_dropCard(rec)
			self._cards[id] = nil
			changed = true
		end
	end
	for _, item in items do
		local rec = self._cards[item.Id]
		if rec == nil then
			rec = self:_makeCard(item)
			self._cards[item.Id] = rec
			changed = true
		end
		rec.Item = item
		-- the shown count ticks (K8) on screen; while hidden after an open it waits for the next entrance (the crate
		-- frame's Done brings the Inventory back: 7 -> 2 ticks then)
		local v = self._num[item.Id]
		if v == nil then
			v = self._m:val(item.Count)
			self._num[item.Id] = v
		elseif v:rest() ~= item.Count then
			if animate then
				v:to(item.Count, KM.K8.Count, "outCubic")
			elseif not self._everShown then
				v:set(item.Count)
			end
		end
	end
	-- currency (same rule)
	local coins = if type(s.Coins) == "number" then s.Coins else 0
	local gems = if type(s.Gems) == "number" then s.Gems else 0
	self._coinTarget, self._gemTarget = coins, gems
	if animate then
		if self._coins:Value() ~= coins then
			self._coins:To(coins)
		end
		if self._gems:Value() ~= gems then
			self._gems:To(gems)
		end
	elseif not self._everShown then
		self._coins:Set(coins)
		self._gems:Set(gems)
	end
	-- tabs: totals + NEW dot; an empty tab hands over to the other one when not on screen
	for i, kind in InventoryScreenMin.TabNames do
		local label = self._tabLabels[i]
		if label then
			setText(label, InventoryModel.minTabText(kind, InventoryModel.minTotal(items, kind), self:_tabHasNew(kind)))
		end
	end
	if not animate and #self:_tabItems() == 0 then
		local other = 3 - self._tab
		if #self:_tabItems(InventoryScreenMin.TabNames[other]) > 0 then
			self._tab = other
			self._tabs:Set(other, true)
			changed = true
		end
	end
	-- selection: keep it, else the first item of each tab
	for _, kind in InventoryScreenMin.TabNames do
		local id = self._sel[kind]
		if id == nil or byId[id] == nil then
			local first = InventoryModel.minTab(items, kind)[1]
			self._sel[kind] = if first then first.Id else nil
		end
	end
	if changed then
		self:_layoutCards()
	end
	self:_fill(false)
	self:_cardLooks()
	self:_tick()
end

function Binder._tabHasNew(self: any, kind: string): boolean
	for _, item in self._items do
		if item.Kind == kind and item.New and not self._seen[item.Id] then
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------------------------
-- Cards
------------------------------------------------------------------------------------------------

function Binder._makeCard(self: any, item: any): any
	local P = self._p
	local card = P.CardTemplate:Clone()
	card.Name = "Card_" .. item.Id
	mark(card)
	card.Visible = false
	card.Parent = P.Grid
	InventoryScreenMin.layoutCard(card, self._mode)
	local picture = card:FindFirstChild("Picture")
	if picture then
		picture.Image = iconOf(item)
	end
	setText(card:FindFirstChild("ItemName"), if item.Kind == "Crate" then item.Label else item.Name)
	local hit = card:FindFirstChild("Hit")
	local fx = Kit.fxCard(self._m, card)
	local rec: any = { Card = card, Hit = hit, Fx = fx, Item = item, Hover = false, Id = item.Id }
	rec.Wire = Kit.wire(hit, function()
		if self._destroyed then
			return
		end
		fx:Press()
		self:_select(rec.Id, true)
	end, {
		OnHover = function(on: boolean)
			rec.Hover = on
			self:_cardLooks()
		end,
		OnFocus = function(on: boolean)
			if on then
				self._panelFocus = false
				self:_select(rec.Id, true)
			end
		end,
	})
	return rec
end

function Binder._dropCard(self: any, rec: any)
	if rec.Wire then
		rec.Wire.Disconnect()
	end
	rec.Card:Destroy()
	self._num[rec.Id] = nil
end

-- the current tab's cards in their cells (the other tab's hidden), the scroll canvas, the gamepad links
function Binder._layoutCards(self: any)
	local P = self._p
	local L = (InventoryModel.MinLayout :: any)[self._mode]
	local kind = self:_kind()
	local list = self:_tabItems()
	local cells, contentH = InventoryModel.minCells(#list, self._mode)
	local gw = L.Grid[3]
	Kit.design(P.Grid, gw, contentH)
	local _, parentH = Kit.size(P.Grid.Parent)
	P.Grid.CanvasSize = UDim2.fromScale(0, if parentH > 0 then contentH / parentH else 1)
	local scrolls = contentH > L.Grid[4] + 0.5
	P.Grid.ScrollingEnabled = scrolls
	P.Grid.ScrollBarThickness = if scrolls then 4 else 0
	local shown = {}
	for i, item in list do
		local rec = self._cards[item.Id]
		if rec then
			Kit.place(rec.Card, cells[i][1], cells[i][2], L.CardW, L.CardH)
			rec.Card.Visible = true
			shown[item.Id] = i
		end
	end
	for id, rec in self._cards do
		if shown[id] == nil then
			rec.Card.Visible = false
		end
	end
	self._g.Grid:Capture()
	-- empty tab
	local empty = #list == 0
	self._g.Empty.Hidden = not empty
	self._g.Panel.Hidden = empty
	if empty then
		local otherKind = InventoryScreenMin.TabNames[3 - self._tab]
		local other = InventoryModel.minTotal(self._items, otherKind)
		setText(P.EmptyLine, if kind == "Crate"
			then "No crates yet. They'll be sold in the Shop when it opens."
			else "No consumables yet. Weekly quests pay one each.")
		local text = if other > 0
			then "See " .. string.lower((InventoryModel.MinTabTitle :: any)[otherKind]) .. " (" .. other .. ")"
			else "Back to lobby"
		local label = find(P.EmptyAction, "Row.Label")
		setText(label, text)
		local arrow = find(P.EmptyAction, "Row.IconRight")
		setVisible(arrow, other > 0)
		local ew = L.Empty[3]
		local aw = math.floor(#text * 9.6 + (if other > 0 then 76 else 48))
		sizeButton(P.EmptyAction, (ew - aw) / 2, 54, aw, if self._mode == "Phone" then 56 else 48)
		self._fx.EmptyAction:Rebase()
		self._g.Empty:Capture()
	end
	self:_links()
end

function Binder._cardLooks(self: any)
	local sel = self._sel[self:_kind()]
	for id, rec in self._cards do
		local selected = id == sel
		rec.Fx:Select(selected and not self._panelFocus)
		rec.Fx:Hover(rec.Hover or (selected and self._panelFocus))
		local new = rec.Card:FindFirstChild("New")
		setVisible(new, rec.Item.New == true and not self._seen[id])
	end
end

------------------------------------------------------------------------------------------------
-- Selection, tabs
------------------------------------------------------------------------------------------------

-- NEW clears when the player leaves an item after it was shown (I11)
function Binder._leave(self: any, id: string?)
	if id == nil or not self._shownIds[id] then
		return
	end
	local item = self._byId[id]
	if item ~= nil and item.New and not self._seen[id] then
		self._seen[id] = true
		safeCall(self._actions.Seen, id)
	end
end

function Binder._select(self: any, id: string, animate: boolean)
	local item = self._byId[id]
	if item == nil then
		return
	end
	local kind = item.Kind
	if kind ~= self:_kind() then
		self._tabs:Set(if kind == "Crate" then 1 else 2, true)
		self:_switchTab(if kind == "Crate" then 1 else 2, 0, false)
	end
	local prev = self._sel[kind]
	if prev == id and self._panelId == id then
		return
	end
	if prev ~= id then
		self:_leave(prev)
	end
	self._sel[kind] = id
	self:_cardLooks()
	if animate and self._panelId ~= nil and self:_shown() then
		local body = self._g.Body
		body:Fade(0, 0.06)
		self._swapping = id
		self._m:after(0.06, function()
			if self._swapping ~= id or self._destroyed then
				return
			end
			self._swapping = nil
			self:_fill(true)
			body:Fade(1, 0.09)
		end)
	else
		self:_fill(true)
	end
end

function Binder._switchTab(self: any, i: number, dir: number, animate: boolean)
	if i == self._tab and not animate then
		return
	end
	local leaving = self._sel[self:_kind()]
	self._tab = i
	self:_leave(leaving)
	self._panelFocus = false
	local grid = self._g.Grid
	if animate and self:_shown() then
		grid:Fade(0, 0.06)
		self._m:after(0.06, function()
			if self._destroyed or self._tab ~= i then
				return
			end
			self:_layoutCards()
			grid:Fade(1, KM.K3.Content, KM.K3.Shift * (if dir ~= 0 then dir else 1))
		end)
		local body = self._g.Body
		body:Fade(0, 0.06)
		self._m:after(0.06, function()
			if self._destroyed or self._tab ~= i then
				return
			end
			self:_fill(true)
			body:Fade(1, 0.09)
		end)
	else
		self:_layoutCards()
		self:_fill(true)
	end
	self:_cardLooks()
	local item = self:_item()
	if item ~= nil and self._inputKind == "Gamepad" then
		local rec = self._cards[item.Id]
		if rec then
			Kit.select(rec.Hit)
		end
	end
end

------------------------------------------------------------------------------------------------
-- The panel
------------------------------------------------------------------------------------------------

-- fill the panel for the selected item (fresh = a new item: back to the main view, list rebuilt on demand)
function Binder._fill(self: any, fresh: boolean)
	local P = self._p
	local item = self:_item()
	local L = (InventoryModel.MinLayout :: any)[self._mode]
	local phone = self._mode == "Phone"
	if item == nil then
		self._panelId = nil
		self:_applyButtons()
		return
	end
	if fresh or self._panelId ~= item.Id then
		if self._panelId ~= item.Id then
			self._picked = nil
			self._listFor = nil
		end
		self._panelId = item.Id
		if self._entered then
			self._shownIds[item.Id] = true
		end
		self:_showList(false, true)
		self:_showPicker(false, true)
	end
	local isCrate = item.Kind == "Crate"
	local isBoost = item.Boost ~= nil
	P.Picture.Image = iconOf(item)
	setVisible(P.Picture, L.Main.Picture ~= nil)
	setText(P.ItemName, item.Name)
	setText(P.Meta, InventoryModel.minPanelMeta(item, phone))
	setText(P.Label, string.upper(if isCrate then "Your odds" else "What it does"))
	setVisible(P.AllSkins, isCrate)
	setVisible(P.Rows, isCrate)
	setVisible(P.Fine, isCrate and L.Main.Fine ~= nil)
	setVisible(P.Desc, not isCrate)
	setVisible(P.Status, isBoost)
	setVisible(P.Stack, isBoost and L.Main.Stack ~= nil)
	if isCrate then
		setText(find(P.AllSkins, "Row.Label"), InventoryModel.minSkinsLabel(item.Id, phone))
		local tiers = InventoryModel.minTiers(item.Id)
		for i, row in P.Row do
			local t = tiers[i]
			setVisible(row, t ~= nil)
			if t then
				(row :: any).Dot.BackgroundColor3 = Style.rarity(t.Tier)
				setText((row :: any).Tier, t.Tier)
				setText((row :: any).Skins, t.Skins .. (if t.Skins == 1 then " skin" else " skins"))
				setText((row :: any).Pct, t.Text)
			end
		end
	else
		setText(P.Desc, item.Desc or "")
	end
	setVisible(P.Where, L.Foot.Where ~= nil)
	self:_tick()
	self:_applyButtons()
	self:_applyWhere()
	self:_links()
end

-- the timer texts (boost cards + the status box)
function Binder._tick(self: any)
	local now = self:_now()
	local boosts = self._state.Boosts
	for _, rec in self._cards do
		local meta = rec.Card:FindFirstChild("Meta")
		if meta then
			local text, accent = InventoryModel.minMeta(rec.Item, boosts, now)
			setText(meta, text)
			local col = if accent then C.Accent else C.T2
			if meta.TextColor3 ~= col then
				meta.TextColor3 = col
			end
		end
	end
	local item = self:_item()
	if item ~= nil and item.Boost ~= nil then
		local st = InventoryModel.minStatus(item, boosts, now)
		if st then
			local P = self._p
			local state = P.Status:FindFirstChild("State")
			setText(state, st.Label)
			if state then
				state.TextColor3 = if st.Active then C.Accent else C.T3
			end
			setText(P.Status:FindFirstChild("Line"), st.Line)
			local time = P.Status:FindFirstChild("Time")
			setText(time, st.Time)
			if time then
				time.TextColor3 = if st.Active then C.T1 else C.T3
			end
			local bar = P.Status:FindFirstChild("Bar")
			if bar then
				local sw, sh = Kit.size(P.Status)
				Kit.place(bar, 0, sh - 4, sw * st.Fill, 4)
				setVisible(bar, st.Active)
			end
			local key = if st.Active then "on" else "off"
			if self._boostKey ~= key then
				self._boostKey = key
				self:_applyButtons()
			end
		end
	end
end

-- the bottom buttons (1-3, placed per item; I4 / I5 / I7 and the quest picker's Reroll)
function Binder._applyButtons(self: any)
	local P = self._p
	local item = self:_item()
	local defs
	if item ~= nil and self._view == "Picker" then
		defs = { { Count = 1, Text = "Reroll", Kind = if self._picked ~= nil then "Primary" else "Disabled", Action = "Reroll" } }
	elseif item ~= nil then
		defs = InventoryModel.minButtons(item, item.Count, self._state.Boosts, self:_now(), self._busy)
	else
		defs = {}
	end
	local sending = self._sending
	self._defs = defs
	local L = (InventoryModel.MinLayout :: any)[self._mode]
	local fb, gap = L.Foot.Buttons, L.Foot.Gap
	local key = #defs .. ":" .. self._mode
	local boxes = InventoryModel.minButtonRow(#defs, fb[3], gap)
	for i = 1, 3 do
		local btn = P.Use[i]
		local def = defs[i]
		setVisible(btn, def ~= nil)
		if def ~= nil then
			if self._buttonsKey ~= key then
				sizeButton(btn, fb[1] + boxes[i][1], fb[2], boxes[i][2], fb[4])
				self._useFx[i]:Rebase()
			end
			local busyHere = sending ~= nil and sending.Index == i
			local kind = if sending ~= nil and not busyHere then "Disabled" else def.Kind
			if self._useFx[i].Kind ~= kind then
				self._useFx[i]:SetKind(kind)
			end
			local label = find(btn, "Row.Label")
			setText(label, def.Text)
			setVisible(label, not busyHere)
			setVisible(btn:FindFirstChild("Spinner"), busyHere)
			if busyHere then
				local sp = btn:FindFirstChild("Spinner")
				if sp and not self._spinFx then
					self._spinFx = {}
				end
				if sp and not self._spinFx[i] then
					self._spinFx[i] = true
					Kit.fxSpinner(self._m, sp)
				end
			end
		end
	end
	self._buttonsKey = key
	self:_links()
end

function Binder._applyWhere(self: any)
	local P = self._p
	local item = self:_item()
	local n = self._notice
	if n ~= nil then
		setText(P.WhereText, n.Text)
		P.WhereText.TextColor3 = C.Danger
		P.WhereIcon.Image = (Kit.Icons :: any).info or ""
		P.WhereIcon.ImageColor3 = C.Danger
		setVisible(P.WhereIcon, true)
		setVisible(P.WhereSpinner, false)
		return
	end
	local busy = item ~= nil and item.Kind == "Crate" and self._busy
	setText(P.WhereText, InventoryModel.minWhere(item, busy))
	P.WhereText.TextColor3 = C.T2
	local icon = if item == nil then "crate"
		elseif item.Kind == "Crate" then "crate"
		elseif item.Boost ~= nil then "clock"
		else "refresh"
	P.WhereIcon.Image = (Kit.Icons :: any)[icon] or ""
	P.WhereIcon.ImageColor3 = C.T2
	setVisible(P.WhereIcon, not busy)
	setVisible(P.WhereSpinner, busy)
end

function Binder._say(self: any, text: string)
	self._notice = { Text = text, Until = self._t + InventoryScreenMin.NoticeFor }
	self:_applyWhere()
	if self._mode == "Phone" then
		self._toast:Show(text, "Error")
	end
end

-- a press on one of the bottom buttons
function Binder._press(self: any, i: number)
	local def = self._defs[i]
	local item = self:_item()
	local fx = self._useFx[i]
	if def == nil or item == nil or self._sending ~= nil then
		return
	end
	fx:Press()
	if def.Kind == "Disabled" then
		fx:Deny()
		if def.Action == "Open" and self._busy then
			self:_say("Wait for your crates to finish.")
		elseif def.Action == "Use" then
			self:_say("That boost is already at its " .. InventoryModel.minBoostCap() // 3600 .. " hour limit.")
		elseif def.Action == "Reroll" then
			self:_say("Pick one of your quests.")
		end
		return
	end
	if def.Action == "Pick" then
		self:_showPicker(true)
		return
	end
	self._notice = nil
	self._sending = { Kind = if def.Action == "Open" then "Open" else "Use", At = self._t, Index = i, Id = item.Id }
	self:_applyButtons()
	self:_applyWhere()
	if def.Action == "Open" then
		safeCall(self._actions.Open, item.Id, def.Count)
	elseif def.Action == "Use" then
		safeCall(self._actions.Use, item.Id, nil)
	elseif def.Action == "Reroll" then
		safeCall(self._actions.Use, item.Id, self._picked)
	end
end

-- "See all 12 skins" (I3): every skin, its own %, OWNED; the buttons stay
function Binder._showList(self: any, on: boolean, instant: boolean?)
	local item = self:_item()
	if on and (item == nil or item.Kind ~= "Crate") then
		return
	end
	if on and self._view == "Picker" then
		return
	end
	local was = self._view == "List"
	if was == on and not instant then
		return
	end
	self._view = if on then "List" else (if self._view == "List" then "Main" else self._view)
	local main, list = self._g.Main, self._g.List
	if on then
		self:_buildList(item.Id)
	end
	if instant then
		main:Set(not on, 0)
		list:Set(on, 0)
		if not on and self._view ~= "Picker" then
			main:Set(true, 0)
		end
	else
		main:Fade(if on then 0 else 1, KM.K3.Content, if on then nil else -KM.K3.Shift)
		list:Fade(if on then 1 else 0, KM.K3.Content, if on then KM.K3.Shift else nil)
	end
	self:_links()
	if on and self._inputKind == "Gamepad" then
		Kit.select(self._p.ListBack)
	end
end

function Binder._buildList(self: any, crateId: string)
	if self._listFor == crateId then
		return
	end
	local P = self._p
	for _, r in self._skinRows do
		r:Destroy()
	end
	table.clear(self._skinRows)
	local L = (InventoryModel.MinLayout :: any)[self._mode]
	local sb = L.List.Scroll
	local w, rh = sb[3], L.List.RowH
	local skins = InventoryModel.minSkins(crateId, self._state.OwnedSkins)
	local fineH = 64
	local contentH = math.max(sb[4], #skins * rh + fineH)
	Kit.design(P.Scroll, w, contentH)
	local _, parentH = Kit.size(P.List)
	P.Scroll.CanvasSize = UDim2.fromScale(0, if parentH > 0 then contentH / parentH else 1)
	P.Scroll.CanvasPosition = Vector2.zero
	for i, s in skins do
		local row = P.SkinTemplate:Clone()
		row.Name = "Skin_" .. s.SkinId
		mark(row)
		row.Visible = true
		row.Parent = P.Scroll
		Kit.place(row, 0, (i - 1) * rh, w - 8, rh)
		local rw = w - 8
		Kit.place(row.Line, 0, 0, rw, 1)
		row.Line.Visible = i > 1
		Kit.place(row.Edge, 0, (rh - 36) / 2, 3, 36)
		row.Edge.BackgroundColor3 = Style.rarity(s.Tier)
		Kit.place(row.Thumb, 14, (rh - 44) / 2, 80, 44)
		local phone = self._mode == "Phone"
		local chipW = L.List.ChipW
		local textW = if phone then rw - 108 - 104 else rw - 108 - 114 - chipW
		Kit.place(row.SkinName, 108, 6, textW, 24)
		Kit.place(row.Sub, 108, 30, textW, 20)
		Kit.place(row.Owned, rw - 106 - chipW, (rh - 26) / 2, chipW, 26)
		local chipLabel = row.Owned:FindFirstChild("Label")
		if chipLabel then
			Kit.place(chipLabel, 10, 0, chipW - 18, 26)
			chipLabel.TextSize = L.List.ChipSize
		end
		row.Sub.TextSize = L.List.SmallSize
		Kit.place(row.Pct, rw - 100, 0, 96, rh)
		setText(row.SkinName, s.Name)
		local hex = Style.rarity(s.Tier):ToHex()
		-- phones fold OWNED into the second line (no room for the chip)
		setText(row.Sub, s.Gun .. " \u{00B7} " .. '<font color="#' .. hex .. '">' .. s.Tier .. "</font>"
			.. (if phone and s.Owned then ' \u{00B7} <font color="#F2F3F5">Owned</font>' else ""))
		row.Owned.Visible = s.Owned and not phone
		row:SetAttribute("Owned", s.Owned)
		setText(row.Pct, s.Pct)
		pcall(WeaponModels.icon, row.Thumb, s.ItemId, s.SkinId)
		local made = row.Thumb:FindFirstChild(WeaponModels.IconName or "LobbyIcon")
		if made then
			mark(made)
		end
		table.insert(self._skinRows, row)
	end
	local fine = Kit.text(P.Scroll, {
		Name = "Fine",
		Text = InventoryModel.minListFine(crateId),
		Role = "Small",
		Color = "T3",
		Wrap = true,
		AlignY = "Top",
		X = 0,
		Y = #skins * rh + 12,
		W = w - 24,
		H = fineH - 16,
	})
	fine.TextSize = L.List.SmallSize
	mark(fine)
	table.insert(self._skinRows, fine)
	setText(P.ListTitle, (self._byId[crateId] and self._byId[crateId].Name or crateId) .. " \u{00B7} every skin")
	self._listFor = crateId
	self._g.List:Capture()
end

-- Quest Reroll (I6): pick the quest, then Reroll
function Binder._showPicker(self: any, on: boolean, instant: boolean?)
	local item = self:_item()
	if on and (item == nil or item.Kind == "Crate" or item.Boost ~= nil) then
		return
	end
	local was = self._view == "Picker"
	if was == on and not instant then
		return
	end
	self._view = if on then "Picker" else (if self._view == "Picker" then "Main" else self._view)
	self._picked = nil
	if on then
		self:_fillQuests()
	end
	local main, picker = self._g.Main, self._g.Picker
	if instant then
		picker:Set(on, 0)
		if on then
			main:Set(false, 0)
		elseif self._view ~= "List" then
			main:Set(true, 0)
		end
	else
		main:Fade(if on then 0 else 1, KM.K3.Content, if on then nil else -KM.K3.Shift)
		picker:Fade(if on then 1 else 0, KM.K3.Content, if on then KM.K3.Shift else nil)
	end
	self:_applyButtons()
	if on and self._inputKind == "Gamepad" then
		for i, q in self._quests do
			if not q.Done then
				Kit.select(self._p.Quest[i]:FindFirstChild("Hit"))
				break
			end
		end
	end
end

function Binder._fillQuests(self: any)
	local P = self._p
	local quests = InventoryModel.minQuests(self._state.Quests)
	self._quests = quests
	for i, card in P.Quest do
		local q = quests[i]
		setVisible(card, q ~= nil)
		self._questFx[i]:Select(false)
		if q then
			setText(card:FindFirstChild("Text"), q.Text)
			setText(card:FindFirstChild("Progress"), q.Progress)
			local icon = card:FindFirstChild("Icon")
			if icon then
				icon.Image = (Kit.Icons :: any)[if q.Done then "check" else "target"] or ""
				icon.ImageColor3 = if q.Done then C.T3 else C.T2
			end
			local text = card:FindFirstChild("Text")
			if text then
				text.TextColor3 = if q.Done then C.T3 else C.T1
			end
		end
	end
	setText(P.PickerSub, if #quests == 0 then "No quests this week." else "Pick one. It's swapped for a new quest and its progress resets.")
	setVisible(P.PickerSub, true)
	if self._mode == "Phone" then
		setVisible(P.PickerSub, #quests == 0)
	end
	self._g.Picker:Capture()
end

function Binder._pickQuest(self: any, i: number)
	local q = self._quests[i]
	if q == nil then
		return
	end
	if q.Done then
		self:_say("That quest is already done.")
		return
	end
	self._picked = q.Slot
	for k, fx in self._questFx do
		fx:Select(k == i)
	end
	self:_applyButtons()
end

function Binder._emptyAction(self: any)
	local otherKind = InventoryScreenMin.TabNames[3 - self._tab]
	if InventoryModel.minTotal(self._items, otherKind) > 0 then
		self._tabs:Set(3 - self._tab)
	else
		self:_closeAndBack()
	end
end

function Binder._closeAndBack(self: any)
	if self._closing then
		return
	end
	self._closing = true
	local groups = { self._reveals.Top, self._reveals.Divider, self._g.Grid, self._g.Panel, self._reveals.Foot, self._g.Empty }
	local seconds = if self:_shown() then Kit.close(self._m, groups, self._blur) else 0
	self._m:after(seconds, function()
		self._closing = false
		if not self._destroyed then
			safeCall(self._actions.Back)
		end
	end)
end

-- gamepad: NextSelection links for the cards and the panel buttons
function Binder._links(self: any)
	local P = self._p
	local L = (InventoryModel.MinLayout :: any)[self._mode]
	local cols = L.Cols
	local list = self:_tabItems()
	local hits = {}
	for i, item in list do
		local rec = self._cards[item.Id]
		hits[i] = if rec then rec.Hit else nil
	end
	local firstButton = nil
	for i = 1, 3 do
		if P.Use[i].Visible then
			firstButton = P.Use[i]
			break
		end
	end
	local item = self:_item()
	local selHit = if item ~= nil and self._cards[item.Id] then self._cards[item.Id].Hit else nil
	local lastRow = (#hits - 1) // cols
	for i, hit in hits do
		local col, row = (i - 1) % cols, (i - 1) // cols
		hit.NextSelectionLeft = if col > 0 then hits[i - 1] else nil
		hit.NextSelectionRight = if col < cols - 1 and hits[i + 1] then hits[i + 1] else firstButton
		hit.NextSelectionUp = hits[i - cols]
		hit.NextSelectionDown = hits[i + cols] or (if row < lastRow then hits[#hits] else nil)
	end
	local up = if self._view == "List" then P.ListBack elseif self._view == "Picker" then P.PickerBack elseif P.AllSkins.Visible then P.AllSkins else nil
	local shown = {}
	for i = 1, 3 do
		if P.Use[i].Visible then
			table.insert(shown, P.Use[i])
		end
	end
	for i, b in shown do
		b.NextSelectionLeft = shown[i - 1] or selHit
		b.NextSelectionRight = shown[i + 1]
		b.NextSelectionUp = up
	end
	P.AllSkins.NextSelectionDown = firstButton
	P.AllSkins.NextSelectionLeft = selHit
	P.ListBack.NextSelectionDown = firstButton
	P.ListBack.NextSelectionLeft = selHit
	P.PickerBack.NextSelectionLeft = selHit
	local qhits = {}
	for i, q in P.Quest do
		if q.Visible then
			table.insert(qhits, q:FindFirstChild("Hit"))
		end
	end
	P.PickerBack.NextSelectionDown = qhits[1] or firstButton
	for i, h in qhits do
		h.NextSelectionUp = qhits[i - 1] or P.PickerBack
		h.NextSelectionDown = qhits[i + 1] or firstButton
		h.NextSelectionLeft = selHit
	end
	if #qhits > 0 and self._view == "Picker" then
		for _, b in shown do
			b.NextSelectionUp = qhits[#qhits]
		end
	end
end

------------------------------------------------------------------------------------------------
-- Controller feedback
------------------------------------------------------------------------------------------------

function Binder.Throw(self: any, itemId: string): number
	-- a crate open was accepted: the crate frame (or today's wipe) takes over; nothing to animate here
	self._sending = nil
	self._notice = nil
	self:_applyButtons()
	self:_applyWhere()
	return 0
end

function Binder.Feedback(self: any, kind: string, itemId: string, text: string?)
	if kind == "OpenRefused" or kind == "UseRefused" then
		local sending = self._sending
		self._sending = nil
		local fx = self._useFx[if sending ~= nil then sending.Index else 1]
		self:_applyButtons()
		if fx then
			fx:Deny()
		end
		self:_say(text or (if kind == "OpenRefused" then "Couldn't open it. Try again." else "Couldn't use it. Try again."))
	elseif kind == "Used" then
		self._sending = nil
		local item = self._byId[itemId]
		local def = (InventoryModel.consumables().Items :: any)[itemId]
		local name = if item then item.Name elseif def then def.Name else itemId
		local isReroll = (item ~= nil and item.Boost == nil) or (def ~= nil and def.Kind == "QuestReroll")
		if isReroll then
			self._toast:Show("Quest swapped for a new one", nil, "refresh")
			self:_showPicker(false)
		else
			self._toast:Show(name .. " on" .. InventoryModel.MinSep .. "+" .. ((item and item.Minutes) or 30) .. " min", nil, "bolt")
		end
		self:_applyButtons()
		self:_applyWhere()
	end
end

function Binder.PunchCount(self: any, itemId: string)
	local item = self._byId[itemId]
	local v = self._num[itemId]
	if item ~= nil and v ~= nil and v:rest() ~= item.Count then
		v:to(item.Count, KM.K8.Count, "outCubic")
	end
end

------------------------------------------------------------------------------------------------
-- The controller's API
------------------------------------------------------------------------------------------------

function Binder.PlayEntrance(self: any)
	if self._destroyed then
		return
	end
	self._entered = true
	self._everShown = true
	self._closing = false
	-- counts / coins that changed while hidden tick now (K8)
	for id, v in self._num do
		local it = self._byId[id]
		if it ~= nil and v:rest() ~= it.Count then
			v:to(it.Count, KM.K8.Count, "outCubic", 0.1)
		end
	end
	if self._coinTarget ~= nil and self._coins:Value() ~= self._coinTarget then
		self._coins:To(self._coinTarget)
	end
	if self._gemTarget ~= nil and self._gems:Value() ~= self._gemTarget then
		self._gems:To(self._gemTarget)
	end
	local current = self:_item()
	if current ~= nil then
		self._shownIds[current.Id] = true
	end
	self:_setAll(false)
	self._g.Grid.Hidden = false
	self:_layoutCards()
	self._g.Grid:Capture()
	self._g.Panel:Capture()
	Kit.open(self._m, { self._reveals.Top, self._reveals.Divider, self._g.Grid, self._g.Panel, self._reveals.Foot, self._g.Empty }, self._blur)
	self._p.Grid.CanvasPosition = Vector2.zero
	if self._inputKind == "Gamepad" then
		local d = self:GetDefault()
		if d then
			Kit.select(d)
		end
	end
end

function Binder.OpenCard(self: any, itemId: string): boolean
	if self._byId[itemId] == nil then
		return false
	end
	self:_select(itemId, false)
	return true
end

function Binder.CloseCard(self: any)
	if self._view == "List" then
		self:_showList(false)
	elseif self._view == "Picker" then
		self:_showPicker(false)
	end
end

function Binder.IsCardOpen(self: any): boolean
	return self._view ~= "Main"
end

function Binder.CardItem(self: any): string?
	return self._sel[self:_kind()]
end

function Binder.SetTab(self: any, tab: any)
	local i = if tab == "Consumable" or tab == 2 then 2 elseif tab == "Crate" or tab == 1 then 1 else nil
	if i ~= nil and i ~= self._tab then
		self._tabs:Set(i)
	end
end

function Binder.CycleTab(self: any, direction: number)
	local i = if (direction or 1) < 0 then 1 else 2
	if i ~= self._tab then
		self._tabs:Set(i)
	end
end

function Binder.Step(self: any, dt: number)
	if self._destroyed then
		return
	end
	local d = if type(dt) == "number" and dt == dt then math.clamp(dt, 0, 0.25) else 0
	self._t += d
	self._m:Step(d)
	local t = self._t
	local sending = self._sending
	if sending ~= nil and t - sending.At > InventoryScreenMin.SendTimeout then
		self._sending = nil
		self:_applyButtons()
	end
	local n = self._notice
	if n ~= nil and t >= n.Until then
		self._notice = nil
		self:_applyWhere()
	end
	local P = self._p
	for id, rec in self._cards do
		local v = self._num[id]
		if v ~= nil and rec.Card.Visible then
			setText(rec.Card:FindFirstChild("Count"), TIMES .. tostring(math.floor(v.V + 0.5)))
		end
	end
	local item = self:_item()
	if item ~= nil and self._num[item.Id] ~= nil then
		setText(P.Count, TIMES .. tostring(math.floor(self._num[item.Id].V + 0.5)))
	end
	self:_tick()
	self:_applyGroups()
end

function Binder.Reset(self: any)
	if self._destroyed then
		return
	end
	for _, kind in InventoryScreenMin.TabNames do
		self:_leave(self._sel[kind])
	end
	table.clear(self._shownIds)
	self._sending = nil
	self._notice = nil
	self._closing = false
	self._panelFocus = false
	self._swapping = nil
	self:_showList(false, true)
	self:_showPicker(false, true)
	self._g.Body.A:set(1)
	self._g.Grid.A:set(1)
	self:_setAll(false)
	self._blur:Set(false)
	for _, rec in self._cards do
		rec.Hover = false
	end
	self._entered = false
	self._m:Step(0)
	self:_applyButtons()
	self:_applyWhere()
	self:_cardLooks()
	self:_applyGroups()
end

function Binder.GetDefault(self: any): GuiObject?
	local item = self:_item()
	if item ~= nil and self._cards[item.Id] then
		return self._cards[item.Id].Hit
	end
	if self._p.Empty.Visible then
		return self._p.EmptyAction
	end
	return self._p.Shell.Back
end

function Binder.Inspect(self: any): { [string]: any }
	local P = self._p
	local order = {}
	for _, kind in InventoryScreenMin.TabNames do
		local ids = {}
		for _, item in InventoryModel.minTab(self._items, kind) do
			table.insert(ids, item.Id)
		end
		order[kind] = ids
	end
	local counts, news, metas = {}, {}, {}
	for id, rec in self._cards do
		local c = rec.Card:FindFirstChild("Count")
		counts[id] = if c then c.Text else nil
		local nw = rec.Card:FindFirstChild("New")
		news[id] = nw ~= nil and nw.Visible
		local mt = rec.Card:FindFirstChild("Meta")
		metas[id] = if mt then mt.Text else nil
	end
	local buttons = {}
	for i = 1, 3 do
		local b = P.Use[i]
		if b.Visible then
			local label = find(b, "Row.Label")
			table.insert(buttons, {
				Text = if label then label.Text else "",
				Kind = self._useFx[i].Kind,
				Count = if self._defs[i] then self._defs[i].Count else nil,
				Action = if self._defs[i] then self._defs[i].Action else nil,
				Sending = b:FindFirstChild("Spinner") ~= nil and b.Spinner.Visible,
				W = (Kit.size(b)),
				H = select(2, Kit.size(b)),
			})
		end
	end
	local rows = {}
	if P.Rows.Visible then
		for _, row in P.Row do
			if row.Visible then
				table.insert(rows, (row :: any).Tier.Text .. " " .. (row :: any).Pct.Text)
			end
		end
	end
	local skins = {}
	for _, r in self._skinRows do
		if r.Name ~= "Fine" then
			table.insert(skins, { Name = r.SkinName.Text, Pct = r.Pct.Text, Owned = r:GetAttribute("Owned") == true })
		end
	end
	local quests = {}
	for i, q in self._quests do
		table.insert(quests, { Slot = q.Slot, Text = q.Text, Done = q.Done, Picked = self._picked == q.Slot })
	end
	local item = self:_item()
	local status = nil
	if P.Status.Visible then
		status = (P.Status :: any).State.Text .. " " .. (P.Status :: any).Time.Text
	end
	return {
		Design = "Min",
		Version = InventoryScreenMin.Version,
		Mode = self._mode,
		Tab = self:_kind(),
		TabText = { self._tabLabels[1] and self._tabLabels[1].Text, self._tabLabels[2] and self._tabLabels[2].Text },
		Order = order,
		Counts = counts,
		New = news,
		Meta = metas,
		Selected = if item then item.Id else nil,
		Panel = if item then {
			Id = item.Id,
			Title = P.ItemName.Text,
			Count = P.Count.Text,
			Meta = P.Meta.Text,
			Label = P.Label.Text,
			View = self._view,
			Buttons = buttons,
			Rows = rows,
			Status = status,
			Where = P.WhereText.Text,
			Notice = if self._notice then self._notice.Text else nil,
			Skins = skins,
			Quests = quests,
			PictureShown = P.Picture.Visible,
		} else nil,
		Empty = if P.Empty.Visible then { Line = P.EmptyLine.Text, Action = find(P.EmptyAction, "Row.Label").Text } else nil,
		PanelShown = P.Panel.Visible,
		Busy = self._busy,
		Sending = if self._sending then self._sending.Kind else nil,
		Coins = P.Shell.Coins.Text,
		Gems = P.Shell.Gems.Text,
		Toast = if P.Toast.Visible then self._toast.Text else nil,
		ScreenHidden = self.Gui:FindFirstChild("Screen") == nil or not (self.Gui :: any).Screen.Visible,
		Entered = self._entered,
		Cards = (function()
			local n = 0
			for _ in self._cards do
				n += 1
			end
			return n
		end)(),
		Clock = self._t,
	}
end

function Binder.Destroy(self: any)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, c in self._connections do
		c:Disconnect()
	end
	table.clear(self._connections)
	for _, w in self._wires do
		w.Disconnect()
	end
	table.clear(self._wires)
	for _, rec in self._cards do
		if rec.Wire then
			rec.Wire.Disconnect()
		end
		rec.Card:Destroy()
	end
	table.clear(self._cards)
	for _, r in self._skinRows do
		r:Destroy()
	end
	table.clear(self._skinRows)
	if self._fit then
		self._fit:Destroy()
	end
	self._blur:Destroy()
	self._m:Clear()
	for _, d in self._root:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true then
			d:Destroy()
		end
	end
	for _, d in self._root:GetDescendants() do
		if d:GetAttribute(GROUP) ~= nil then
			d:SetAttribute(GROUP, nil)
		end
	end
	if self._root.Parent ~= nil then
		self._root.Visible = false
	end
	local old = self.Gui:FindFirstChild("Screen")
	if old and old:IsA("GuiObject") and self._screenWasVisible ~= nil then
		old.Visible = self._screenWasVisible
	end
end

return table.freeze(InventoryScreenMin)

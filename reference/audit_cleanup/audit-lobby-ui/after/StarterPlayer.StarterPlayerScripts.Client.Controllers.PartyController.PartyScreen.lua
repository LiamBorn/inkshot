--!strict
--[[
	PartyController.PartyScreen — the binder of the party screen (2026-11-08, reference/party_ui/PLAN.md §3, §5; template
	StarterGui.UI.PartyScreen from build/code/template_party.lua = Figma PartyUI 1761:1812). It draws what the controller
	hands it and reports clicks back; it decides nothing about the party (the server does).

	  PartyScreen.bind(gui, actions) -> Binder
	      actions = { Invite(userId), GameInvite(userId), Kick(userId), Promote(userId), Leave(), Back(),
	                  Device() -> "PC" | "Touch" | "Pad", Now() -> number, Name(userId) -> string? }
	  binder:SetView(state, entries, sentFor(userId) -> Sent?)   the members + this tab's cards (PartyModel shapes)
	  binder:SetTab(name) / :GetTab()       "Friends" | "All" (M2)       binder:GetQuery() -> string
	  binder:PlayIntro()   M1 (call as the screen comes into view)       binder:Rest()   everything at rest at once
	  binder:Step(now)     timers, the scrollbar, layout refits (call every frame while shown)
	  binder:CycleTab(dir) / :FocusSearch() / :HandleBack() -> boolean (closes the options / the search first)
	  binder:Inspect() -> table   binder:Destroy()
	Motion (PLAN §5, ≤ 0.3 s): M1 entrance (fade + 24 px slide per group, cards row by row 30 ms apart), M2 tabs (0.1 s
	tints, list swap), M3 search (cards glide 0.18 s to their new slots), M5 invite (I1 green splat at the tag's LEFT end,
	tag turns green INVITE SENT, 60 s line), M7 / M8 members (slide in / out, count stamp), M9 options, M11 LEAVE PARTY pop,
	M12 scroll (the thumb follows), I2 the red splat at BACK's left end. Hover / press / pad ring: UiFx (every button).
	No transparency is written while a group is at rest except through fadeTree, so UiScreens' fades stay in charge.
	(2026-11-08, PartyUI round 2, PLAN §6; build/r2/CONTRACT.md) Devices: the child PartyLayout says which layout a screen
	gets: "Board" (the Figma board), "TV" (x 0.92, inside title-safe), "Tablet" / "Phone" (touch: the template is re-laid out
	from PartyLayout.touch in points; on a phone no INVITE PLAYERS label, LEAVE beside BACK and the list fades at its top and
	bottom edges). On a pad: LB / RB / Y / B chips, the first card takes the focus (UiFx's ring), the D-pad moves between
	cards (UiFx.LinkGrid; to the tabs / search / your party by Roblox's own spatial selection). The Board / TV text and
	outlines follow the board's size (the template's FigmaSize / DesignThickness). Gui attributes for previews (session only,
	Studio): ForceDevice "PC" | "Touch" | "Pad", ForceTenFoot true / false, PreviewSize Vector2.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI = script.Parent.Parent.Parent.UI
local UiFx = require(UI.UiFx)
local InkSplat = require(UI.InkSplat)
local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local PartyModel = require(script.Parent.PartyModel)
local PartyLayout = require(script.Parent.PartyLayout)

local PartyScreen = {}

PartyScreen.Headshot = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"
PartyScreen.DW, PartyScreen.DH = 1920, 1080
PartyScreen.Grid = { W = 1230, H = 793.5, Cols = 3, CardW = 400.3, CardH = 111, PitchX = 414.65, PitchY = 136.5 }
PartyScreen.MemberPitch = 107.9 -- design px between member cards
PartyScreen.Tabs = { Selected = { Color = Color3.fromRGB(10, 10, 10), Transparency = 0.05, Text = Color3.fromRGB(255, 255, 255) },
	Idle = { Color = Color3.fromRGB(0, 0, 0), Transparency = 0.65, Text = Color3.fromRGB(91, 91, 91) } }

type Sent = PartyModel.Sent

local function tween(obj: Instance, seconds: number, style: Enum.EasingStyle, dir: Enum.EasingDirection, goal: { [string]: any }, delay: number?): Tween
	local t = TweenService:Create(obj, TweenInfo.new(seconds, style, dir, 0, false, delay or 0), goal)
	t:Play()
	return t
end
local OUT, IN = Enum.EasingDirection.Out, Enum.EasingDirection.In
local CUBIC, QUAD, BACK, LINEAR = Enum.EasingStyle.Cubic, Enum.EasingStyle.Quad, Enum.EasingStyle.Back, Enum.EasingStyle.Linear

-- fadeTree: each descendant's own transparency x a group alpha (no CanvasGroups, so text stays crisp)
local FADE_PROPS = { "BackgroundTransparency", "ImageTransparency", "TextTransparency" }
type Fade = { Items: { { Inst: Instance, Prop: string, Rest: number } }, Value: NumberValue }
local function fader(root: Instance): Fade
	local items = {}
	local function add(inst: Instance)
		if inst:IsA("GuiObject") then
			for _, prop in FADE_PROPS do
				local ok, v = pcall(function() return (inst :: any)[prop] end)
				if ok and type(v) == "number" then
					table.insert(items, { Inst = inst, Prop = prop, Rest = v })
				end
			end
		elseif inst:IsA("UIStroke") then
			table.insert(items, { Inst = inst, Prop = "Transparency", Rest = (inst :: UIStroke).Transparency })
		end
	end
	add(root)
	for _, d in root:GetDescendants() do
		add(d)
	end
	local value = Instance.new("NumberValue")
	value.Value = 1
	local fade = { Items = items, Value = value }
	value.Changed:Connect(function(a: number)
		for _, it in fade.Items do
			(it.Inst :: any)[it.Prop] = 1 - (1 - it.Rest) * a
		end
	end)
	return fade
end
local function setFade(f: Fade, a: number)
	f.Value.Value = a
end

function PartyScreen.bind(gui: ScreenGui, actions: any): any
	local self: any = { Gui = gui, Tab = "Friends", Query = "", Shown = false, Cards = {}, Order = {}, Connections = {}, Created = {} }
	local function find(path: string): any
		local node: Instance? = gui
		for part in string.gmatch(path, "[^%.]+") do
			node = if node ~= nil then node:FindFirstChild(part) else nil
		end
		return node
	end
	local board = find("Board")
	local partyCol, invCol = find("Board.PartyColumn"), find("Board.InviteColumn")
	local header, countLabel = find("Board.PartyColumn.Header"), find("Board.PartyColumn.Header.Count.Label")
	local countPill = find("Board.PartyColumn.Header.Count")
	local members = {}
	for i = 1, 4 do
		members[i] = find("Board.PartyColumn.Members.Member" .. i)
	end
	local leaveBtn, backBtn = find("Board.PartyColumn.LeaveBtn"), find("Board.PartyColumn.BackBtn")
	local label = find("Board.InviteColumn.Label")
	local tabs = { All = find("Board.InviteColumn.Tabs.AllTab"), Friends = find("Board.InviteColumn.Tabs.FriendsTab") }
	local search, box, clearBtn = find("Board.InviteColumn.Search"), find("Board.InviteColumn.Search.Box"), find("Board.InviteColumn.Search.ClearBtn")
	local grid, template = find("Board.InviteColumn.Grid"), find("Board.InviteColumn.Grid.CardTemplate")
	local thumb, empty = find("Board.InviteColumn.Scrollbar"), find("Board.InviteColumn.Empty")
	assert(board and grid and template and backBtn, "PartyScreen: the template is missing Board / Grid / CardTemplate / BackBtn")
	template.Visible = false
	self.Template = template

	local function connect(sig: RBXScriptSignal, fn: (...any) -> ())
		table.insert(self.Connections, sig:Connect(fn))
	end
	-- UiFx's Activated covers clicks, taps, pad A and the touch hit areas; a plain Activated without the kit
	-- (audit client_ui_lobby#1) `into`: where the connection is kept (a card keeps its own and lets it go with the card)
	local function onActivate(button: GuiButton, fn: () -> (), into: { any }?)
		local list = into or self.Connections
		local handle = (UiFx :: any).Button(button)
		if handle ~= nil and handle.Activated ~= nil then
			table.insert(list, handle.Activated:Connect(fn))
		else
			table.insert(list, button.Activated:Connect(fn))
		end
	end
	-- the layout space: the Figma board (design px) or, on touch, the screen in points (PartyLayout.touch)
	local space = { W = PartyScreen.DW, H = PartyScreen.DH }
	local geo: any = table.clone(PartyScreen.Grid)
	local touchGeo: any = nil
	local layoutKind = "Board"
	-- layout-space px -> the board's scale
	local function sx(px: number): number return px / space.W end
	local function sy(px: number): number return px / space.H end
	local function currentDevice(): string
		local forced = gui:GetAttribute("ForceDevice")
		return if type(forced) == "string" then forced else actions.Device()
	end

	-- I1 / I2 / I5: a left-end splat in the button's own colour (11-04 rule): ~10 % of its height in, 1.45 x its height
	local function splatLeft(button: GuiObject, color: Color3)
		if gui:GetAttribute("InkFx") == false then
			return
		end
		local ok = pcall(function()
			local parent = button.Parent :: GuiObject
			local abs, size = button.AbsolutePosition, button.AbsoluteSize
			local pabs = parent.AbsolutePosition
			local h = size.Y
			local s = Instance.new("ImageLabel")
			s.Name = "PartySplat"
			s.BackgroundTransparency = 1
			s.Image = InkSplat.Art.Splats[math.random(1, #InkSplat.Art.Splats)]
			s.ImageColor3 = color
			s.AnchorPoint = Vector2.new(0.5, 0.5)
			s.Size = UDim2.fromOffset(h * 1.45, h * 1.45)
			s.Position = UDim2.fromOffset(abs.X - pabs.X + 0.1 * h, abs.Y - pabs.Y + h / 2)
			s.Rotation = math.random(-25, 25)
			s.ZIndex = math.max(button.ZIndex - 1, 0)
			local scale = Instance.new("UIScale")
			scale.Scale = 0.35
			scale.Parent = s
			s.Parent = parent
			tween(scale, 0.12, BACK, OUT, { Scale = 1 })
			tween(s, 0.42, QUAD, IN, { ImageTransparency = 1 }, 0.47)
			tween(scale, 0.42, QUAD, IN, { Scale = 0.9 }, 0.47)
			task.delay(1, function() s:Destroy() end)
		end)
		return ok
	end
	local function pop(obj: GuiObject, from: number, seconds: number)
		local scale = obj:FindFirstChild("PartyPop") :: UIScale?
		if scale == nil then
			local made = Instance.new("UIScale")
			made.Name = "PartyPop"
			made.Parent = obj
			scale = made
		end
		local s = scale :: UIScale
		s.Scale = from
		tween(s, seconds, BACK, OUT, { Scale = 1 })
	end

	-- ------------------------------------------------------------------ tabs (M2)
	local function paintTabs(seconds: number)
		for name, tab in tabs do
			if tab ~= nil then
				local look = if name == self.Tab then PartyScreen.Tabs.Selected else PartyScreen.Tabs.Idle
				tween(tab, seconds, LINEAR, OUT, { ImageColor3 = look.Color, ImageTransparency = look.Transparency })
				local l = tab:FindFirstChild("Label")
				if l ~= nil then
					tween(l, seconds, LINEAR, OUT, { TextColor3 = look.Text })
				end
			end
		end
	end
	paintTabs(0)

	-- ------------------------------------------------------------------ cards
	local function headshot(userId: number): string
		return if userId > 0 then string.format(PartyScreen.Headshot, userId) else ""
	end
	local function newCard(entry: any): any
		local inst = template:Clone()
		inst.Name = "Card_" .. tostring(entry.UserId)
		inst.Visible = true
		inst.Parent = grid
		-- (audit client_ui_lobby#1) not in self.Created: the card keeps its own connections and releaseCard lets them
		-- go with the card (every old card and its click used to stay referenced until a re-bind)
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the tag's parts found once (the clone's own; nothing
		-- replaces them): paintTag looked them up three times per card every frame
		local tagPart = inst:FindFirstChild("Tag")
		local card = { Inst = inst, UserId = entry.UserId, Entry = entry, Slot = -1, Fade = nil :: any, Connections = {},
			Tag = tagPart, TagLabel = if tagPart ~= nil then tagPart:FindFirstChild("Label") else nil,
			TagTimer = if tagPart ~= nil then tagPart:FindFirstChild("Timer") else nil, Painted = nil :: any,
			TagShown = nil :: boolean?, TimerShown = nil :: boolean? }
		local function setName(n: string)
			local l, s = inst:FindFirstChild("PlayerName"), inst:FindFirstChild("PlayerNameShadow")
			if l then l.Text = n end
			if s then s.Text = n end
		end
		setName(entry.DisplayName)
		local un = inst:FindFirstChild("Username")
		if un then un.Text = "@" .. entry.Name end
		local av = inst:FindFirstChild("Avatar")
		if av then av.Image = headshot(entry.UserId) end
		onActivate(inst, function()
			local action = card.Action
			if action == "Invite" then
				local tag = inst:FindFirstChild("Tag")
				if tag ~= nil then splatLeft(tag, PartyModel.Colors.Green) end
				pop(inst, 0.97, 0.2)
				actions.Invite(card.UserId)
			elseif action == "GameInvite" then
				pop(inst, 0.97, 0.2)
				actions.GameInvite(card.UserId)
			end
		end, card.Connections)
		card.Fade = fader(inst)
		return card
	end
	-- (audit client_ui_lobby#1) a card's click, its fade value and the card itself go together
	local function releaseCard(card: any)
		for _, c in card.Connections do
			c:Disconnect()
		end
		table.clear(card.Connections)
		if card.Fade ~= nil then
			card.Fade.Value:Destroy()
		end
		card.Inst:Destroy()
	end
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the tag's parts from the card (newCard), the device from the
	-- caller (once a frame, not once a card). With no invite record PartyModel.tag depends on (Where, device, full,
	-- canInvite, ShowInMatch) only, so an unchanged card is neither rebuilt nor written again; this binder is the only
	-- writer of the tag's Visible, colours, text and timer
	local function paintTag(card: any, now: number, device: string?)
		local tag = card.Tag
		if tag == nil then return end
		local sent = actions.SentFor(card.UserId)
		local dev = device or currentDevice()
		local full = self.State ~= nil and self.State.Full
		local canInvite = self.State == nil or self.State.CanInvite ~= false
		local where = card.Entry.Where
		local painted = card.Painted
		if sent == nil and painted ~= nil and painted.Where == where and painted.Device == dev and painted.Full == full
			and painted.CanInvite == canInvite and painted.ShowInMatch == PartyModel.ShowInMatch then
			return
		end
		local t = PartyModel.tag(card.Entry, sent, now, dev, full, canInvite)
		card.Painted = if sent == nil then { Where = where, Device = dev, Full = full, CanInvite = canInvite, ShowInMatch = PartyModel.ShowInMatch } else nil
		card.Action = t.Action
		if card.TagShown ~= t.Visible then
			card.TagShown = t.Visible
			tag.Visible = t.Visible
		end
		if not t.Visible then return end
		if tag.ImageColor3 ~= t.Color then tag.ImageColor3 = t.Color end
		local l = card.TagLabel
		if l ~= nil then
			if l.Text ~= t.Text then l.Text = t.Text end
			if l.TextColor3 ~= t.TextColor then l.TextColor3 = t.TextColor end
		end
		local timer = card.TagTimer
		if timer ~= nil then
			local timed = t.Timer ~= nil
			if card.TimerShown ~= timed then
				card.TimerShown = timed
				timer.Visible = timed
			end
			if t.Timer ~= nil then
				timer.Size = UDim2.fromScale((184 / 197.23) * t.Timer, timer.Size.Y.Scale)
			end
		end
	end

	-- layout: the grid's own pixels (a ScrollingFrame's Scale children follow its canvas, so cards are placed in px)
	local function unit(): number
		local w = grid.AbsoluteSize.X
		return if w > 1 then w / geo.W else 0
	end
	local function slotPos(i: number, k: number): UDim2
		local G = geo
		local col, row = (i - 1) % G.Cols, math.floor((i - 1) / G.Cols)
		return UDim2.fromOffset((col * G.PitchX + G.CardW / 2) * k, (row * G.PitchY + G.CardH / 2) * k)
	end
	local function layout(animate: boolean)
		local k = unit()
		if k <= 0 then return end
		local G = geo
		for i, card in self.Order do
			local inst = card.Inst
			inst.Size = UDim2.fromOffset(G.CardW * k, G.CardH * k)
			local goal = slotPos(i, k)
			if animate and card.Slot > 0 and card.Slot ~= i then
				tween(inst, 0.18, CUBIC, OUT, { Position = goal }) -- M3: glide to the new slot
			else
				inst.Position = goal
			end
			card.Slot = i
		end
		local rows = math.ceil(#self.Order / G.Cols)
		local height = if rows > 0 then (rows * G.PitchY - (G.PitchY - G.CardH)) * k else 0
		grid.CanvasSize = UDim2.fromOffset(0, height)
		self.CanvasH = height
		self.LaidK = k
	end

	-- the members column (M7 / M8 / M9 / M11)
	local memberUsers: { number } = {}
	local optionsOpen: number? = nil
	local function showOptions(index: number?)
		for i, m in members do
			local opts = if m then m:FindFirstChild("Options") else nil
			if opts ~= nil then
				local open = index == i
				if open and not opts.Visible then
					opts.Visible = true
					for _, b in opts:GetChildren() do
						if b:IsA("GuiObject") then pop(b, 0.85, 0.16) end
					end
				elseif not open then
					opts.Visible = false
				end
			end
		end
		optionsOpen = index
	end
	for i, m in members do
		if m ~= nil then
			onActivate(m, function()
				local uid = memberUsers[i]
				local st = self.State
				if uid == nil or st == nil or not st.IsLeader or st.Searching or uid == Players.LocalPlayer.UserId then
					showOptions(nil)
					return
				end
				showOptions(if optionsOpen == i then nil else i)
			end)
			local opts = m:FindFirstChild("Options")
			local mk = if opts then opts:FindFirstChild("MakeLeaderBtn") else nil
			local rm = if opts then opts:FindFirstChild("RemoveBtn") else nil
			if mk then
				onActivate(mk, function()
					local uid = memberUsers[i]
					splatLeft(mk, Color3.new(1, 1, 1))
					showOptions(nil)
					if uid then actions.Promote(uid) end
				end)
			end
			if rm then
				onActivate(rm, function()
					local uid = memberUsers[i]
					splatLeft(rm, PartyModel.Colors.Red)
					showOptions(nil)
					if uid then actions.Kick(uid) end
				end)
			end
		end
	end
	if leaveBtn then
		onActivate(leaveBtn, function()
			splatLeft(leaveBtn, PartyModel.Colors.Red)
			actions.Leave()
		end)
	end
	onActivate(backBtn, function()
		splatLeft(backBtn, PartyModel.Colors.Red)
		actions.Back()
	end)
	for name, tab in tabs do
		if tab ~= nil then
			onActivate(tab, function()
				self:SetTab(name)
			end)
		end
	end
	if box ~= nil then
		connect(box:GetPropertyChangedSignal("Text"), function()
			self.Query = box.Text
			if clearBtn then
				local want = box.Text ~= ""
				if want and not clearBtn.Visible then
					clearBtn.Visible = true
					pop(clearBtn, 0, 0.16)
				elseif not want then
					clearBtn.Visible = false
				end
			end
			if actions.Changed then actions.Changed() end
		end)
	end
	if clearBtn ~= nil then
		onActivate(clearBtn, function()
			if box then box.Text = "" end
		end)
	end

	-- ------------------------------------------------------------------ devices (PLAN §6)
	local ar = board:FindFirstChildOfClass("UIAspectRatioConstraint")
	local home: { [Instance]: { Position: UDim2, Size: UDim2 } } = {} -- the template's own layout (Board / TV)
	local function remember(inst: any)
		if inst ~= nil and home[inst] == nil then
			home[inst] = { Position = inst.Position, Size = inst.Size }
		end
	end
	local titleLabel = find("Board.PartyColumn.Header.Title")
	local searchIcon = find("Board.InviteColumn.Search.Icon")
	for _, inst in { header, titleLabel, countPill, leaveBtn, backBtn, label, tabs.All, tabs.Friends, search, searchIcon, box, clearBtn, grid, thumb, empty } do
		remember(inst)
	end
	local function optionsOf(m: any): (any, any)
		local opts = m:FindFirstChild("Options")
		return if opts then opts:FindFirstChild("MakeLeaderBtn") else nil, if opts then opts:FindFirstChild("RemoveBtn") else nil
	end
	for _, m in members do
		if m ~= nil then
			remember(m)
			for _, n in { "Avatar", "Crown", "PlayerName", "PlayerNameShadow", "Username" } do
				remember(m:FindFirstChild(n))
			end
			local mk, rm = optionsOf(m)
			remember(mk)
			remember(rm)
		end
	end
	local CARD_PARTS = { "Avatar", "PlayerName", "PlayerNameShadow", "Username", "Tag" }
	local cardHome: { [string]: { Position: UDim2, Size: UDim2 } } = {}
	for _, n in CARD_PARTS do
		local part = template:FindFirstChild(n)
		if part ~= nil then
			cardHome[n] = { Position = part.Position, Size = part.Size }
		end
	end
	local function rectOn(inst: any, r: any, pw: number, ph: number)
		if inst == nil or r == nil then return end
		inst.Position = UDim2.fromScale((r.x + r.w / 2) / pw, (r.y + r.h / 2) / ph)
		inst.Size = UDim2.fromScale(r.w / pw, r.h / ph)
	end
	local function maxText(inst: any, size: number)
		local c = if inst ~= nil then inst:FindFirstChildOfClass("UITextSizeConstraint") else nil
		if c ~= nil then c.MaxTextSize = math.max(1, math.floor(size + 0.5)) end
	end
	local function strokeOf(inst: any, thickness: number)
		local s = if inst ~= nil then inst:FindFirstChildOfClass("UIStroke") else nil
		if s ~= nil then s.Thickness = thickness end
	end
	-- a card's inside: the template's (Board / TV) or the touch rects
	local function cardInner(inst: any)
		local g = if touchGeo ~= nil then touchGeo.Grid else nil
		for _, n in CARD_PARTS do
			local part = inst:FindFirstChild(n)
			local h = cardHome[n]
			if part ~= nil and h ~= nil and g == nil then
				part.Position, part.Size = h.Position, h.Size
			end
		end
		if g == nil then return end
		local w, h = g.CardW, g.CardH
		local name, shadow, user, tag = inst:FindFirstChild("PlayerName"), inst:FindFirstChild("PlayerNameShadow"), inst:FindFirstChild("Username"), inst:FindFirstChild("Tag")
		rectOn(inst:FindFirstChild("Avatar"), g.Avatar, w, h)
		strokeOf(inst:FindFirstChild("Avatar"), 2)
		rectOn(name, g.Name, w, h)
		rectOn(shadow, { x = g.Name.x, y = g.Name.y + 1.5, w = g.Name.w, h = g.Name.h }, w, h)
		rectOn(user, g.User, w, h)
		maxText(name, g.Name.font)
		maxText(shadow, g.Name.font)
		maxText(user, g.User.font)
		rectOn(tag, g.Tag, w, h)
		maxText(if tag ~= nil then tag:FindFirstChild("Label") else nil, g.Tag.font)
	end
	local function leadsSlot(i: number): boolean -- (SetView shows you as the leader of a party of one)
		local st = self.State
		local mem = if st ~= nil then st.Members[i] else nil
		return if mem ~= nil then mem.Leader == true else i == 1
	end
	-- the name sits after the crown for the leader, further left without one
	local function placeName(m: any, leader: boolean)
		local name, shadow = m:FindFirstChild("PlayerName"), m:FindFirstChild("PlayerNameShadow")
		if name == nil then return end
		local g = touchGeo
		if g ~= nil then
			local M = g.Member
			local x = if leader then M.Name.x else M.NameNC
			local w = M.w - x - 6
			rectOn(name, { x = x, y = M.Name.y, w = w, h = M.Name.h }, M.w, M.h)
			rectOn(shadow, { x = x, y = M.Name.y + 1.5, w = w, h = M.Name.h }, M.w, M.h)
		else
			local dx = UDim2.fromScale(if leader then 0 else -28.8 / 461.7, 0)
			name.Position = home[name].Position + dx
			if shadow ~= nil then shadow.Position = home[shadow].Position + dx end
		end
	end
	local function placeLeave(n: number)
		if leaveBtn == nil then return end
		local g = touchGeo
		if g == nil then
			leaveBtn.Position = home[leaveBtn].Position + UDim2.fromScale(0, sy((n - 1) * PartyScreen.MemberPitch))
		elseif g.Leave.x ~= nil then
			rectOn(leaveBtn, g.Leave, g.W, g.H)
		else
			rectOn(leaveBtn, { x = g.Member.x, y = g.Member.y + n * g.Member.pitch + 14, w = g.Leave.w, h = g.Leave.h }, g.W, g.H)
		end
	end
	-- a phone's list fades at its edges: black gradients over the grid (a ScrollingFrame can't take a mask)
	local function edgeFade(name: string, rotation: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.ZIndex = 3
		f.Visible = false
		local grad = Instance.new("UIGradient")
		grad.Rotation = rotation
		grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		grad.Parent = f
		f.Parent = invCol
		table.insert(self.Created, f)
		return f
	end
	local fadeTop, fadeBottom = edgeFade("FadeTop", 90), edgeFade("FadeBottom", 270)

	-- pad: a key cap on a corner of its control (the platform's button picture when it has one)
	local chips: { GuiObject } = {}
	local function chip(parent: any, code: Enum.KeyCode, x: number, y: number, w: number, h: number, color: Color3)
		if parent == nil then return end
		local holder = Instance.new("Frame")
		holder.Name = "PadChip"
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale((x + 15) / w, (y + 15) / h)
		holder.Size = UDim2.fromScale(30 / w, 30 / h)
		holder.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
		holder.BackgroundTransparency = 0.08
		holder.BorderSizePixel = 0
		holder.ZIndex = 8
		holder.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = holder
		local okImage, image = pcall(function() return UserInputService:GetImageForKeyCode(code) end)
		if okImage and type(image) == "string" and image ~= "" then
			local pic = Instance.new("ImageLabel")
			pic.AnchorPoint = Vector2.new(0.5, 0.5)
			pic.Position = UDim2.fromScale(0.5, 0.5)
			pic.Size = UDim2.fromScale(0.82, 0.82)
			pic.BackgroundTransparency = 1
			pic.Image = image
			pic.ZIndex = 9
			pic.Parent = holder
		else
			local style = Glyphs.DetectPadStyle(function(k: Enum.KeyCode): string return UserInputService:GetStringForKeyCode(k) end)
			local glyph = Glyphs.ForKeyCode(code, style)
			local t = Instance.new("TextLabel")
			t.AnchorPoint = Vector2.new(0.5, 0.5)
			t.Position = UDim2.fromScale(0.5, 0.5)
			t.Size = UDim2.fromScale(0.86, 0.7)
			t.BackgroundTransparency = 1
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.Text = if glyph ~= nil then glyph.Text else ""
			t.TextColor3 = color
			t.ZIndex = 9
			t.Parent = holder
		end
		holder.Parent = parent
		table.insert(chips, holder)
		table.insert(self.Created, holder)
	end
	-- the positions: PLAN §6 / the preview's glyph() calls (board px on each control)
	chip(tabs.All, Enum.KeyCode.ButtonL1, -14, -16, 115, 50, Color3.fromRGB(233, 235, 240))
	chip(tabs.Friends, Enum.KeyCode.ButtonR1, 115 - 16, -16, 115, 50, Color3.fromRGB(233, 235, 240))
	chip(search, Enum.KeyCode.ButtonY, 400 - 16, -12, 400, 50, Color3.fromRGB(255, 210, 31))
	chip(backBtn, Enum.KeyCode.ButtonB, 265.3 - 14, -10, 265.3, 83.5, Color3.fromRGB(255, 90, 95))
	local function linkPad()
		if currentDevice() ~= "Pad" then return end
		local rows: { { GuiObject } } = {}
		for i, card in self.Order do
			local r = math.floor((i - 1) / geo.Cols) + 1
			rows[r] = rows[r] or {}
			table.insert(rows[r], card.Inst)
		end
		if #rows > 0 then UiFx.LinkGrid(rows) end -- the edges (tabs, search, your party): Roblox's spatial selection
	end
	local function ensureFocus()
		if not self.Shown or currentDevice() ~= "Pad" then return end
		if self.WantFocus or GuiService.SelectedObject == nil then
			local first = self.Order[1]
			UiFx.Select(if first ~= nil then first.Inst elseif box ~= nil then box else backBtn)
			-- (2026-11-08, on-screen check) a screen still under the open wipe refuses the focus: Step retries until a card has it
			if first ~= nil and GuiService.SelectedObject == first.Inst then self.WantFocus = false end
		end
	end

	local lastCount = 0
	function self:SetView(state: any, entries: { any })
		self.State = state
		local now = actions.Now()
		-- members: leader first (PartyModel.state); empty slots hidden
		for i, m in members do
			if m ~= nil then
				local mem = state.Members[i]
				if i == 1 and mem == nil then
					mem = { UserId = Players.LocalPlayer.UserId, Name = Players.LocalPlayer.DisplayName, Leader = true, Me = true }
				end
				local wasVisible = m.Visible
				m.Visible = mem ~= nil
				memberUsers[i] = if mem then mem.UserId else nil
				if mem ~= nil then
					local n, ns, un = m:FindFirstChild("PlayerName"), m:FindFirstChild("PlayerNameShadow"), m:FindFirstChild("Username")
					if n then n.Text = mem.Name end
					if ns then ns.Text = mem.Name end
					if un then un.Text = "@" .. (actions.Name(mem.UserId) or mem.Name) end
					local av = m:FindFirstChild("Avatar")
					if av then av.Image = headshot(mem.UserId) end
					local crown = m:FindFirstChild("Crown")
					if crown then
						local was = crown.Visible
						crown.Visible = mem.Leader
						if mem.Leader and not was then pop(crown, 0, 0.25) end -- M10
					end
					placeName(m, mem.Leader == true)
					if not wasVisible and self.Shown then
						-- M7: the new member slides in from the right
						local rest = m.Position
						m.Position = rest + UDim2.fromScale(sx(60), 0)
						tween(m, 0.26, CUBIC, OUT, { Position = rest })
					end
				end
			end
		end
		if countLabel ~= nil then
			countLabel.Text = PartyModel.countText(state.Count)
			if state.Count ~= lastCount and lastCount > 0 and countPill then pop(countPill, 1.15, 0.22) end
			lastCount = state.Count
		end
		if optionsOpen and (memberUsers[optionsOpen] == nil or not state.IsLeader) then
			showOptions(nil)
		end
		-- M11 LEAVE PARTY: hidden until you are in a party of 2+; it sits under the last member (on a phone: beside BACK)
		if leaveBtn ~= nil then
			local want = state.InParty
			placeLeave(math.max(#state.Members, 1))
			if want and not leaveBtn.Visible then
				leaveBtn.Visible = true
				pop(leaveBtn, 0, 0.28)
			elseif not want then
				leaveBtn.Visible = false
			end
		end
		-- cards: reuse by user id; leavers go, new ones appear (M3 / M6)
		local keep: { [number]: boolean } = {}
		local order = {}
		for _, e in entries do
			keep[e.UserId] = true
			local card = self.Cards[e.UserId]
			if card == nil then
				card = newCard(e)
				self.Cards[e.UserId] = card
				if self.Shown then
					setFade(card.Fade, 0)
					tween(card.Fade.Value, 0.15, LINEAR, OUT, { Value = 1 })
				end
			end
			card.Entry = e
			table.insert(order, card)
		end
		for uid, card in self.Cards do
			if not keep[uid] then
				self.Cards[uid] = nil
				tween(card.Fade.Value, 0.1, QUAD, IN, { Value = 0 })
				task.delay(0.12, releaseCard, card)
			end
		end
		self.Order = order
		layout(self.Shown)
		for _, card in order do
			paintTag(card, now)
		end
		linkPad()
		ensureFocus()
		if empty ~= nil then
			local none = #order == 0
			empty.Visible = none
			if none then
				empty.Text = if self.Query ~= "" then string.format(PartyModel.Copy.NoMatch, self.Query)
					elseif self.Tab == "Friends" then PartyModel.Copy.EmptyFriends else PartyModel.Copy.EmptyAll
			end
		end
	end

	function self:SetTab(name: string)
		if name ~= "Friends" and name ~= "All" then return end
		if self.Tab == name then return end
		self.Tab = name
		paintTabs(0.1)
		local t = tabs[name]
		if t then pop(t, 0.94, 0.16) end
		-- M2: the old list goes at once (its cards are replaced by the controller's next SetView)
		for uid, card in self.Cards do
			self.Cards[uid] = nil
			tween(card.Fade.Value, 0.09, QUAD, IN, { Value = 0 })
			task.delay(0.1, releaseCard, card)
		end
		self.Order = {}
		grid.CanvasPosition = Vector2.zero
		self.Cascade = true
		if actions.Changed then actions.Changed() end
	end
	function self:GetTab(): string return self.Tab end
	function self:GetQuery(): string return self.Query end
	function self:CycleTab(dir: number)
		self:SetTab(if self.Tab == "Friends" then "All" else "Friends")
	end
	function self:FocusSearch()
		if box then box:CaptureFocus() end
	end
	function self:HandleBack(): boolean
		if optionsOpen ~= nil then
			showOptions(nil)
			return true
		end
		if box ~= nil and box:IsFocused() then
			box:ReleaseFocus()
			return true
		end
		return false
	end

	-- M1: the entrance once the screen is in view
	local groups = {}
	local function group(inst: GuiObject?, dx: number, dy: number, delay: number)
		if inst == nil then return end
		table.insert(groups, { Inst = inst, Fade = fader(inst), Rest = inst.Position, Dx = dx, Dy = dy, Delay = delay })
	end
	group(header, -24, 0, 0)
	for i, m in members do group(m, -24, 0, 0.04 + 0.04 * (i - 1)) end
	group(backBtn, 0, 16, 0.1)
	group(label, 0, -10, 0.04)
	group(tabs.All, 0, -10, 0.07)
	group(tabs.Friends, 0, -10, 0.1)
	group(search, 0, -10, 0.13)

	-- the device layout: the Figma board (Board / TV) or the touch rects; re-runs when the device or the screen size changes
	local fitK = 0
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the scrollbar thumb as Step wrote it last (applyLayout puts
	-- its home rect back and clears this)
	local thumbDrawn: { [string]: any } = {}
	local laidView, laidDevice, laidTen = Vector2.zero, "", false
	local function viewSize(): Vector2
		local p = gui:GetAttribute("PreviewSize")
		return if typeof(p) == "Vector2" then p else gui.AbsoluteSize
	end
	local function tenFoot(): boolean
		local forced = gui:GetAttribute("ForceTenFoot")
		if type(forced) == "boolean" then return forced end
		return GuiService:IsTenFootInterface()
	end
	local function placeTouch(g: any)
		local W, H = g.W, g.H
		rectOn(header, g.Header, W, H)
		local hw, hh = g.Header.w, g.Header.h
		rectOn(titleLabel, { x = g.Title.x - g.Header.x, y = g.Title.y - g.Header.y, w = g.Title.w, h = g.Title.h }, hw, hh)
		maxText(titleLabel, g.Title.font)
		rectOn(countPill, { x = g.Count.x - g.Header.x, y = g.Count.y - g.Header.y, w = g.Count.w, h = g.Count.h }, hw, hh)
		maxText(countLabel, g.Count.font)
		local M = g.Member
		for i, m in members do
			if m ~= nil then
				rectOn(m, { x = M.x, y = M.y + (i - 1) * M.pitch, w = M.w, h = M.h }, W, H)
				local av = m:FindFirstChild("Avatar")
				rectOn(av, M.Avatar, M.w, M.h)
				strokeOf(av, 1.6)
				rectOn(m:FindFirstChild("Crown"), M.Crown, M.w, M.h)
				maxText(m:FindFirstChild("PlayerName"), M.Name.font)
				maxText(m:FindFirstChild("PlayerNameShadow"), M.Name.font)
				local user = m:FindFirstChild("Username")
				rectOn(user, M.User, M.w, M.h)
				maxText(user, M.User.font)
				local mk, rm = optionsOf(m)
				rectOn(mk, { x = M.w - 6 - M.OptW2 - 6 - M.OptW1, y = (M.h - M.OptH) / 2, w = M.OptW1, h = M.OptH }, M.w, M.h)
				rectOn(rm, { x = M.w - 6 - M.OptW2, y = (M.h - M.OptH) / 2, w = M.OptW2, h = M.OptH }, M.w, M.h)
				maxText(if mk then mk:FindFirstChild("Label") else nil, M.OptFont)
				maxText(if rm then rm:FindFirstChild("Label") else nil, M.OptFont)
				placeName(m, leadsSlot(i))
			end
		end
		rectOn(backBtn, g.Back, W, H)
		maxText(backBtn:FindFirstChild("Label"), g.Back.font)
		if leaveBtn ~= nil then maxText(leaveBtn:FindFirstChild("Label"), g.Leave.font) end
		if label ~= nil then
			label.Visible = g.Label ~= nil
			if g.Label ~= nil then
				rectOn(label, g.Label, W, H)
				maxText(label:FindFirstChild("Text"), g.Label.font)
			end
		end
		for name, tab in tabs do
			if tab ~= nil then
				rectOn(tab, g.Tabs[name], W, H)
				maxText(tab:FindFirstChild("Label"), g.TabFont)
			end
		end
		local S = g.Search
		rectOn(search, S, W, H)
		rectOn(searchIcon, S.Icon, S.w, S.h)
		rectOn(box, S.Box, S.w, S.h)
		maxText(box, S.Box.font)
		rectOn(clearBtn, S.Clear, S.w, S.h)
		rectOn(grid, g.Grid, W, H)
		rectOn(empty, g.Empty, W, H)
		maxText(empty, g.Empty.font)
		local hasFade = g.FadeTop > 0
		fadeTop.Visible, fadeBottom.Visible = hasFade, hasFade
		if hasFade then
			rectOn(fadeTop, { x = g.Grid.x, y = g.Grid.y, w = g.Grid.w, h = g.FadeTop }, W, H)
			rectOn(fadeBottom, { x = g.Grid.x, y = g.Grid.y + g.Grid.h - g.FadeBottom, w = g.Grid.w, h = g.FadeBottom }, W, H)
		end
	end
	local function applyLayout()
		local view = viewSize()
		local device, ten = currentDevice(), tenFoot()
		if view.X < 2 or view.Y < 2 then return end
		laidView, laidDevice, laidTen = view, device, ten
		local kind = PartyLayout.kind(device, view.Y, ten)
		local preview = typeof(gui:GetAttribute("PreviewSize")) == "Vector2"
		layoutKind = kind
		if kind == "Phone" or kind == "Tablet" then
			if ar then ar.Parent = nil end
			board.Size = if preview then UDim2.fromOffset(view.X, view.Y) else UDim2.fromScale(1, 1)
			touchGeo = PartyLayout.touch(kind :: any, view.X, view.Y)
			space = { W = view.X, H = view.Y }
			local G = touchGeo.Grid
			geo = { W = G.w, H = G.h, Cols = G.Cols, CardW = G.CardW, CardH = G.CardH, PitchX = G.PitchX, PitchY = G.PitchY }
			placeTouch(touchGeo)
		else
			if ar then ar.Parent = board end
			board.Size = if kind == "TV" then UDim2.fromScale(PartyLayout.TvScale, PartyLayout.TvScale) else UDim2.fromScale(1, 1)
			touchGeo = nil
			space = { W = PartyScreen.DW, H = PartyScreen.DH }
			geo = table.clone(PartyScreen.Grid)
			for inst, h in home do
				inst.Position, inst.Size = h.Position, h.Size
			end
			if label ~= nil then label.Visible = true end
			fadeTop.Visible, fadeBottom.Visible = false, false
			for i, m in members do
				if m ~= nil then
					placeName(m, leadsSlot(i))
				end
			end
			fitK = 0 -- Step refits the text once the board has its new size
		end
		for _, g in groups do g.Rest = g.Inst.Position end
		cardInner(template)
		for _, card in self.Cards do cardInner(card.Inst) end
		for _, c in chips do c.Visible = device == "Pad" end
		if self.State ~= nil then placeLeave(math.max(#self.State.Members, 1)) end
		self.LaidK = 0 -- the cards re-place at the next layout
		table.clear(thumbDrawn) -- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the thumb is written again
		layout(false)
	end
	-- Board / TV: the text sizes and outlines follow the board (the constraints are real pixels)
	local function refit(k: number)
		fitK = k
		for _, d in gui:GetDescendants() do
			if d:IsA("UITextSizeConstraint") then
				local owner = d.Parent
				local figma = if owner ~= nil then owner:GetAttribute("FigmaSize") else nil
				if type(figma) == "number" then
					d.MaxTextSize = math.max(1, math.floor(figma * 1.155 * k + 0.5))
				end
			elseif d:IsA("UIStroke") then
				local t = d:GetAttribute("DesignThickness")
				if type(t) == "number" then d.Thickness = t * k end
			end
		end
		maxText(box, 18.2 * 1.155 * k)
	end

	function self:Rest()
		for _, g in groups do
			g.Inst.Position = g.Rest
			setFade(g.Fade, 1)
		end
		for _, card in self.Order do setFade(card.Fade, 1) end
	end
	function self:PlayIntro()
		for _, g in groups do
			-- (refresh the rest look: the controller may have recoloured things since bind)
			for _, it in g.Fade.Items do
				if it.Inst:IsA("GuiObject") or it.Inst:IsA("UIStroke") then
					it.Rest = (it.Inst :: any)[it.Prop]
				end
			end
			g.Inst.Position = g.Rest + UDim2.fromScale(sx(g.Dx), sy(g.Dy))
			setFade(g.Fade, 0)
			tween(g.Fade.Value, 0.16, LINEAR, OUT, { Value = 1 }, g.Delay)
			tween(g.Inst, 0.22, CUBIC, OUT, { Position = g.Rest }, g.Delay)
		end
		local k = unit()
		for i, card in self.Order do
			local G = geo
			local row, col = math.floor((i - 1) / G.Cols), (i - 1) % G.Cols
			local d = 0.15 + row * 0.03 + col * 0.015
			local rest = slotPos(i, k)
			card.Inst.Position = rest + UDim2.fromOffset(0, 14 * k)
			setFade(card.Fade, 0)
			tween(card.Fade.Value, 0.14, LINEAR, OUT, { Value = 1 }, d)
			tween(card.Inst, 0.2, CUBIC, OUT, { Position = rest }, d)
		end
	end

	-- every frame while shown: timers, the thumb (M12), refits
	function self:Step(now: number)
		if not self.Shown then return end
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the device read once a frame: the layout check and every
		-- card's tag (it was read again for each card)
		local device = currentDevice()
		if viewSize() ~= laidView or device ~= laidDevice or tenFoot() ~= laidTen then
			applyLayout()
		end
		if touchGeo == nil then
			local boardK = board.AbsoluteSize.X / PartyScreen.DW
			if boardK > 0 and math.abs(boardK - fitK) > 1e-3 then refit(boardK) end
		end
		local k = unit()
		if k > 0 and math.abs(k - (self.LaidK or 0)) > 1e-4 then
			layout(false)
		end
		for _, card in self.Order do
			paintTag(card, now, device) -- (2026-11-13, round 4 perf, audit client_ui_lobby#31)
		end
		if self.WantFocus then ensureFocus() end
		if self.Cascade then
			self.Cascade = false
			for i, card in self.Order do
				local G = geo
				local d = 0.06 + math.floor((i - 1) / G.Cols) * 0.025 + ((i - 1) % G.Cols) * 0.012
				setFade(card.Fade, 0)
				tween(card.Fade.Value, 0.13, LINEAR, OUT, { Value = 1 }, d)
			end
		end
		if thumb ~= nil then
			local view = grid.AbsoluteSize.Y
			local canvas = self.CanvasH or 0
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) each write only on change (Step is the thumb's only
			-- writer besides applyLayout, which clears thumbDrawn)
			if canvas <= view + 1 or view <= 0 then
				if thumbDrawn.Visible ~= false then
					thumbDrawn.Visible = false
					thumb.Visible = false
				end
			else
				if thumbDrawn.Visible ~= true then
					thumbDrawn.Visible = true
					thumb.Visible = true
				end
				local frac = view / canvas
				local g = touchGeo
				local trackY, trackH = if g ~= nil then g.Grid.y else 172.8, if g ~= nil then g.Grid.h else 793.5
				local barX, barW = if g ~= nil then g.Scroll.x else 1869.9, if g ~= nil then g.Scroll.w else 10.4
				local len = math.max(if g ~= nil then 24 else 40, trackH * frac)
				local t = math.clamp(grid.CanvasPosition.Y / math.max(canvas - view, 1), 0, 1)
				local w, h = sx(barW), sy(len)
				if w ~= thumbDrawn.W or h ~= thumbDrawn.H then
					thumbDrawn.W, thumbDrawn.H = w, h
					thumb.Size = UDim2.fromScale(w, h)
				end
				local x, y = sx(barX + barW / 2), sy(trackY + (trackH - len) * t + len / 2)
				if x ~= thumbDrawn.X or y ~= thumbDrawn.Y then
					thumbDrawn.X, thumbDrawn.Y = x, y
					thumb.Position = UDim2.fromScale(x, y)
				end
			end
		end
	end
	function self:SetShown(shown: boolean)
		self.Shown = shown
		if shown then
			applyLayout()
			self.WantFocus = true -- a pad's focus moves to the first card with the next SetView (the controller's Refresh)
		else
			showOptions(nil)
			if box and box:IsFocused() then box:ReleaseFocus() end
		end
	end
	function self:Inspect(): { [string]: any }
		local tags = {}
		for _, card in self.Order do
			local tag = card.Inst:FindFirstChild("Tag")
			local l = if tag then tag:FindFirstChild("Label") else nil
			table.insert(tags, { UserId = card.UserId, Tag = if tag and tag.Visible and l then l.Text else nil, Action = card.Action })
		end
		return { Tab = self.Tab, Query = self.Query, Shown = self.Shown, Cards = #self.Order, Tags = tags, Members = table.clone(memberUsers),
			Count = if countLabel then countLabel.Text else nil, Leave = leaveBtn ~= nil and leaveBtn.Visible, Options = optionsOpen,
			Layout = layoutKind, Cols = geo.Cols }
	end
	function self:Destroy()
		for _, c in self.Connections do c:Disconnect() end
		for _, card in self.Cards do releaseCard(card) end
		for _, inst in self.Created do inst:Destroy() end
		self.Connections, self.Created, self.Cards, self.Order = {}, {}, {}, {}
	end
	applyLayout() -- ready before the first open (a disabled ScreenGui with no size yet is caught by Step)
	return self
end

return PartyScreen

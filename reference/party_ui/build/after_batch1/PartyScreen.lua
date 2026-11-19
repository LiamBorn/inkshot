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
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UI = script.Parent.Parent.Parent.UI
local UiFx = require(UI.UiFx)
local InkSplat = require(UI.InkSplat)
local PartyModel = require(script.Parent.PartyModel)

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
	local function onActivate(button: GuiButton, fn: () -> ())
		local handle = (UiFx :: any).Button(button)
		if handle ~= nil and handle.Activated ~= nil then
			table.insert(self.Connections, handle.Activated:Connect(fn))
		else
			connect(button.Activated, fn)
		end
	end
	-- design px -> board scale
	local function sx(px: number): number return px / PartyScreen.DW end
	local function sy(px: number): number return px / PartyScreen.DH end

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
		table.insert(self.Created, inst)
		local card = { Inst = inst, UserId = entry.UserId, Entry = entry, Slot = -1, Fade = nil :: any }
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
		end)
		card.Fade = fader(inst)
		return card
	end
	local function paintTag(card: any, now: number)
		local inst = card.Inst
		local tag = inst:FindFirstChild("Tag")
		if tag == nil then return end
		local sent = actions.SentFor(card.UserId)
		local t = PartyModel.tag(card.Entry, sent, now, actions.Device(), self.State ~= nil and self.State.Full, self.State == nil or self.State.CanInvite ~= false)
		card.Action = t.Action
		tag.Visible = t.Visible
		if not t.Visible then return end
		if tag.ImageColor3 ~= t.Color then tag.ImageColor3 = t.Color end
		local l = tag:FindFirstChild("Label")
		if l ~= nil then
			if l.Text ~= t.Text then l.Text = t.Text end
			if l.TextColor3 ~= t.TextColor then l.TextColor3 = t.TextColor end
		end
		local timer = tag:FindFirstChild("Timer")
		if timer ~= nil then
			timer.Visible = t.Timer ~= nil
			if t.Timer ~= nil then
				timer.Size = UDim2.fromScale((184 / 197.23) * t.Timer, timer.Size.Y.Scale)
			end
		end
	end

	-- layout: the grid's own pixels (a ScrollingFrame's Scale children follow its canvas, so cards are placed in px)
	local function unit(): number
		local w = grid.AbsoluteSize.X
		return if w > 1 then w / PartyScreen.Grid.W else 0
	end
	local function slotPos(i: number, k: number): UDim2
		local G = PartyScreen.Grid
		local col, row = (i - 1) % G.Cols, math.floor((i - 1) / G.Cols)
		return UDim2.fromOffset((col * G.PitchX + G.CardW / 2) * k, (row * G.PitchY + G.CardH / 2) * k)
	end
	local function layout(animate: boolean)
		local k = unit()
		if k <= 0 then return end
		local G = PartyScreen.Grid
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
	local leaveRest: UDim2? = if leaveBtn then leaveBtn.Position else nil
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
		-- M11 LEAVE PARTY: hidden until you are in a party of 2+; it sits under the last member
		if leaveBtn ~= nil and leaveRest ~= nil then
			local want = state.InParty
			local n = math.max(#state.Members, 1)
			leaveBtn.Position = leaveRest + UDim2.fromScale(0, sy((n - 1) * PartyScreen.MemberPitch))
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
				local inst = card.Inst
				tween(card.Fade.Value, 0.1, QUAD, IN, { Value = 0 })
				task.delay(0.12, function() inst:Destroy() end)
			end
		end
		self.Order = order
		layout(self.Shown)
		for _, card in order do
			paintTag(card, now)
		end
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
			local inst = card.Inst
			tween(card.Fade.Value, 0.09, QUAD, IN, { Value = 0 })
			task.delay(0.1, function() inst:Destroy() end)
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
			local G = PartyScreen.Grid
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
		local k = unit()
		if k > 0 and math.abs(k - (self.LaidK or 0)) > 1e-4 then
			layout(false)
		end
		for _, card in self.Order do
			paintTag(card, now)
		end
		if self.Cascade then
			self.Cascade = false
			for i, card in self.Order do
				local G = PartyScreen.Grid
				local d = 0.06 + math.floor((i - 1) / G.Cols) * 0.025 + ((i - 1) % G.Cols) * 0.012
				setFade(card.Fade, 0)
				tween(card.Fade.Value, 0.13, LINEAR, OUT, { Value = 1 }, d)
			end
		end
		if thumb ~= nil then
			local view = grid.AbsoluteSize.Y
			local canvas = self.CanvasH or 0
			if canvas <= view + 1 or view <= 0 then
				thumb.Visible = false
			else
				thumb.Visible = true
				local frac = view / canvas
				local len = math.max(40, 793.5 * frac)
				local t = math.clamp(grid.CanvasPosition.Y / math.max(canvas - view, 1), 0, 1)
				thumb.Size = UDim2.fromScale(sx(10.4), sy(len))
				thumb.Position = UDim2.fromScale(sx(1869.9 + 5.2), sy(172.8 + (793.5 - len) * t + len / 2))
			end
		end
	end
	function self:SetShown(shown: boolean)
		self.Shown = shown
		if not shown then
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
			Count = if countLabel then countLabel.Text else nil, Leave = leaveBtn ~= nil and leaveBtn.Visible, Options = optionsOpen }
	end
	function self:Destroy()
		for _, c in self.Connections do c:Disconnect() end
		for _, inst in self.Created do inst:Destroy() end
		self.Connections, self.Created, self.Cards, self.Order = {}, {}, {}, {}
	end
	return self
end

return PartyScreen

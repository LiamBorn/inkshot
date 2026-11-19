--!strict
--[[
	PartyController.PartyToast — the party invite notification under the lobby's players list and the one-bar party news
	line (2026-11-08, reference/party_ui/PLAN.md §0 step 3, M15 / M15b / M16, D11 / D12). Built in code into its own
	ScreenGui "PartyToast" (DisplayOrder 61: above the menus, so no invite is missed; free in ScreenPolicy's map) from the
	leaderboard's own bar shapes: a dark PARTY INVITE header with the people icon and the countdown, the white "you" bar
	with the inviter's headshot and "<name> invited you!" (+ the 60 s line), then green ACCEPT and red DECLINE bars.
	It sits 16 design px under the list's last row (right-aligned like the list) and follows it; under the ▶ when the
	list is tucked (phones start tucked); top-right when the lobby is hidden.

	  PartyToast.new(env) -> Toast   env = { Lobby: () -> ScreenGui?, Device: () -> string, Now: () -> number,
	                                         OnAccept: (fromUserId) -> (), OnDecline: (fromUserId) -> () }
	  toast:Show(invite)   invite = { FromUserId, Name, ExpiresAt }   (one at a time; the controller queues)
	  toast:Press(which)   "Accept" | "Decline" (keys, pad, a tap: the same path)      toast:Expire()   toast:Clear()
	  toast:News(text)     M16, 3 s                 toast:Step(now)   toast:Current() -> invite?   toast:Destroy()
	(audit 2026-11-14, round 7, client_ui_lobby#42) the ModuleScript's attribute SafeTouch (unset = as before): ACCEPT /
	DECLINE get invisible 44 pt touch areas on touch screens (PartyToast.hitBoxes), and the no-lobby spot is measured
	in the toast's gui (the whole viewport overshot an inset gui's edge). The gui is notch-safe already: IgnoreGuiInset
	= true gives DeviceSafeInsets (SafeTouch sets it explicitly).
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UI = script.Parent.Parent.Parent.UI
local InkSplat = require(UI.InkSplat)
local UiFx = require(UI.UiFx)

local PartyToast = {}

PartyToast.Art = table.freeze({
	Head = "rbxassetid://104202018024046", -- lb_head_white (the leaderboard header shape, white)
	You = "rbxassetid://75230979245486", -- lb_you_white (the "you" row)
	Row = "rbxassetid://139162429570618", -- lb_row_white (a row)
	People = "rbxassetid://123217356514405",
})
PartyToast.DisplayOrder = 61
PartyToast.Gap = 16 -- design px under the list
PartyToast.Headshot = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"
PartyToast.Dark = Color3.fromRGB(18, 20, 24)
PartyToast.Ink = Color3.fromRGB(20, 20, 24)
PartyToast.Green = Color3.fromRGB(73, 243, 101)
PartyToast.Red = Color3.fromRGB(255, 61, 94)
PartyToast.TextSize = 18 -- design px (15 x PlayersTextSize 1.2)
PartyToast.NewsHold = 3

local OUT, IN = Enum.EasingDirection.Out, Enum.EasingDirection.In
local function tween(obj: Instance, seconds: number, style: Enum.EasingStyle, dir: Enum.EasingDirection, goal: { [string]: any }, delay: number?)
	local t = TweenService:Create(obj, TweenInfo.new(seconds, style, dir, 0, false, delay or 0), goal)
	t:Play()
	return t
end

-- design rect (x, y, w, h) inside the root -> a child with AnchorPoint 0.5 (Offset units; the root's UIScale scales it)
local function box(inst: GuiObject, x: number, y: number, w: number, h: number)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	inst.Size = UDim2.fromOffset(w, h)
end
local function img(parent: Instance, name: string, art: string, color: Color3, x: number, y: number, w: number, h: number, button: boolean?): any
	local i = Instance.new(if button then "ImageButton" else "ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.Image = art
	i.ImageColor3 = color
	box(i, x, y, w, h)
	i.Parent = parent
	return i
end
-- (2026-11-08, PartyUI round 2, D17; PLAN §6) the pad links while the invite shows over the lobby, pure: the settings gear
-- ▼ ACCEPT ▶ DECLINE and back the same way (either button's ▲ is the gear, DECLINE's ◀ is ACCEPT); ▼ from a button is what
-- the gear's ▼ was (PLAY). { object, NextSelection property, value }
function PartyToast.padLinks(gear: GuiObject, accept: GuiObject, decline: GuiObject, gearDown: GuiObject?): { { any } }
	return {
		{ gear, "NextSelectionDown", accept },
		{ accept, "NextSelectionUp", gear },
		{ accept, "NextSelectionRight", decline },
		{ accept, "NextSelectionDown", gearDown },
		{ decline, "NextSelectionUp", gear },
		{ decline, "NextSelectionLeft", accept },
		{ decline, "NextSelectionDown", gearDown },
	}
end

local function label(parent: Instance, name: string, text: string, x: number, y: number, w: number, h: number, color: Color3, align: Enum.TextXAlignment?, size: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.Text = text
	t.TextColor3 = color
	t.TextSize = size or PartyToast.TextSize
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.RichText = true
	t.TextTruncate = Enum.TextTruncate.AtEnd
	box(t, x, y, w, h)
	t.Parent = parent
	return t
end

-- (2026-11-12, audit client_ui_lobby#41) a display name inside RichText markup: & < > and quotes as entities
function PartyToast.escape(text: string): string
	return (string.gsub(text, "[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }))
end

-- (audit 2026-11-14, round 7, client_ui_lobby#42) the touch areas at the toast's scale k (design px in the
-- bars' frame: x, y, w, h): at least 44 screen px (44 / k design px) each way, from 4 px above the bars (the body ends
-- 8 px above them) down; ACCEPT grows left and DECLINE right, never across the middle of the gap between them (x 167)
function PartyToast.hitBoxes(k: number): { [string]: { number } }
	local need = math.ceil(44 / math.max(k, 0.05)) -- whole design px: GUI offsets are integers
	local h = math.max(38, need)
	local acceptW = math.max(134, need) -- 33 .. 167: the bar + half the gap
	local declineW = math.max(122, need) -- 167 .. 289
	return { Accept = { 167 - acceptW, 82, acceptW, h }, Decline = { 167, 82, declineW, h } }
end

function PartyToast.new(env: any): any
	local self: any = { Env = env, Current = nil, Gone = true, Connections = {} }
	local gui = Instance.new("ScreenGui")
	gui.Name = "PartyToast"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = PartyToast.DisplayOrder
	gui.IgnoreGuiInset = true
	local safeTouch = script:GetAttribute("SafeTouch") == true -- (audit 2026-11-14, round 7, client_ui_lobby#42)
	if safeTouch then
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("LobbyRuntime", true)
	-- (env.Parent: a spec's holder) (2026-11-12, audit client_ui_lobby#36) no yield inside the controller's Start: without a
	-- PlayerGui yet, the toast goes in once it exists
	local playerGui = if env.Parent ~= nil then env.Parent else Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui ~= nil then
		gui.Parent = playerGui
	else
		task.spawn(function()
			local later = Players.LocalPlayer:WaitForChild("PlayerGui")
			pcall(function()
				if gui.Parent == nil then
					gui.Parent = later
				end
			end)
		end)
	end
	self.Gui = gui

	-- ------------------------------------------------------------- the invite (334 x 120 design px, right = the you-row's)
	local root = Instance.new("Frame")
	root.Name = "Invite"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(1, 0)
	root.Size = UDim2.fromOffset(334, 120)
	root.Visible = false
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local punch = Instance.new("UIScale")
	punch.Name = "Punch"
	-- (one UIScale per object: the punch lives on an inner holder)
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	box(holder, 0, 0, 334, 120)
	holder.Parent = root
	punch.Parent = holder

	local bars = {}
	local function bar(name: string): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		box(f, 0, 0, 334, 120)
		f.Parent = holder
		table.insert(bars, f)
		return f
	end
	-- header: the leaderboard header shape, 256 wide, right edge 45 px left of the you-row's (as the list)
	local hb = bar("Header")
	img(hb, "Bar", PartyToast.Art.Head, PartyToast.Dark, 33, 0, 256, 34).ImageTransparency = 0.05
	label(hb, "Title", "PARTY INVITE", 47, 0, 160, 34, Color3.new(1, 1, 1))
	img(hb, "People", PartyToast.Art.People, Color3.new(1, 1, 1), 210, 8, 22, 18)
	local count = label(hb, "Count", "60", 236, 0, 40, 34, Color3.new(1, 1, 1), Enum.TextXAlignment.Right)
	-- body: the white "you" bar
	local bb = bar("Body")
	img(bb, "Bar", PartyToast.Art.You, Color3.new(1, 1, 1), 0, 42, 334, 36)
	local head = Instance.new("ImageLabel")
	head.Name = "Headshot"
	head.BackgroundColor3 = Color3.fromRGB(29, 31, 37)
	head.BackgroundTransparency = 0
	box(head, 16, 46, 28, 28)
	head.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = head
	local who = label(bb, "Text", "", 50, 42, 272, 36, PartyToast.Ink)
	local line = Instance.new("Frame")
	line.Name = "Timer"
	line.BackgroundColor3 = PartyToast.Ink
	line.BackgroundTransparency = 0.65
	line.BorderSizePixel = 0
	line.AnchorPoint = Vector2.new(0, 0.5)
	line.Position = UDim2.fromOffset(10, 74)
	line.Size = UDim2.fromOffset(316, 2.6)
	line.Parent = bb
	-- buttons: the row shape, green ACCEPT + red DECLINE, right-aligned with the header
	local btns = bar("Buttons")
	local accept = img(btns, "AcceptBtn", PartyToast.Art.Row, PartyToast.Green, 33, 86, 130, 34, true)
	local decline = img(btns, "DeclineBtn", PartyToast.Art.Row, PartyToast.Red, 171, 86, 118, 34, true)
	local acceptLabel = label(accept, "Label", "ACCEPT", 0, 0, 130, 34, PartyToast.Ink, Enum.TextXAlignment.Center)
	acceptLabel.Position = UDim2.fromScale(0.5, 0.5)
	acceptLabel.Size = UDim2.fromScale(0.8, 1)
	local declineLabel = label(decline, "Label", "DECLINE", 0, 0, 118, 34, Color3.new(1, 1, 1), Enum.TextXAlignment.Center)
	declineLabel.Position = UDim2.fromScale(0.5, 0.5)
	declineLabel.Size = UDim2.fromScale(0.8, 1)
	local function hint(button: GuiObject, key: string, pad: boolean): TextLabel
		local k = Instance.new("TextLabel")
		k.Name = "Key"
		k.BackgroundColor3 = if pad then Color3.fromRGB(242, 242, 242) else PartyToast.Ink
		k.BackgroundTransparency = 0.1
		k.Font = Enum.Font.FredokaOne
		k.Text = key
		k.TextSize = 13
		k.TextColor3 = if pad then Color3.fromRGB(43, 138, 62) else Color3.new(1, 1, 1)
		k.AnchorPoint = Vector2.new(0.5, 0.5)
		k.Position = UDim2.new(1, -16, 0.5, 0)
		k.Size = UDim2.fromOffset(20, 20)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(if pad then 0.5 else 0.2, 0)
		c.Parent = k
		k.Parent = button
		return k
	end
	local keyAccept, keyDecline = hint(accept, "J", false), hint(decline, "N", false)
	self.Root, self.Bars, self.Accept, self.Decline = root, bars, accept, decline
	-- (D17) the pad: the game's focus ring; the buttons join the selection graph only while the card links them (stepPad)
	accept.Selectable = false
	decline.Selectable = false
	local focusRing = UiFx.SelectionRingFor(gui)
	accept.SelectionImageObject = focusRing
	decline.SelectionImageObject = focusRing

	-- the 44 pt touch areas (D13): invisible buttons around the small bars on touch screens
	accept.Activated:Connect(function() self:Press("Accept") end)
	decline.Activated:Connect(function() self:Press("Decline") end)
	-- (audit 2026-11-14, round 7, client_ui_lobby#42) with SafeTouch: those areas, two invisible buttons over the
	-- bars (PartyToast.hitBoxes at the toast's scale), shown on touch screens only; a tap there is the bar's own press
	local hits: { [string]: any } = { K = -1 }
	if safeTouch then
		for _, which in { "Accept", "Decline" } do
			local hit = Instance.new("TextButton")
			hit.Name = which .. "Hit"
			hit.Text = ""
			hit.BackgroundTransparency = 1
			hit.AutoButtonColor = false
			hit.Selectable = false
			hit.ZIndex = 5
			hit.Visible = false
			hit.Parent = btns
			hit.Activated:Connect(function()
				self:Press(which)
			end)
			hits[which] = hit
		end
	end
	local function fitHits(k: number)
		if hits.Accept == nil or k == hits.K then
			return
		end
		hits.K = k
		local boxes = PartyToast.hitBoxes(k)
		for _, which in { "Accept", "Decline" } do
			local b = boxes[which]
			box(hits[which], b[1], b[2], b[3], b[4])
		end
	end

	-- ------------------------------------------------------------- the news line (one dark row, 3 s)
	local news = Instance.new("Frame")
	news.Name = "News"
	news.BackgroundTransparency = 1
	news.AnchorPoint = Vector2.new(1, 0)
	news.Size = UDim2.fromOffset(334, 34)
	news.Visible = false
	news.Parent = gui
	local newsScale = Instance.new("UIScale")
	newsScale.Parent = news
	local newsHolder = Instance.new("Frame")
	newsHolder.Name = "Holder"
	newsHolder.BackgroundTransparency = 1
	box(newsHolder, 0, 0, 334, 34)
	newsHolder.Parent = news
	img(newsHolder, "Bar", PartyToast.Art.Row, PartyToast.Dark, 0, 0, 289, 34).ImageTransparency = 0.05
	local newsText = label(newsHolder, "Text", "", 16, 0, 266, 34, Color3.new(1, 1, 1))
	self.NewsFrame = news

	-- ------------------------------------------------------------- where: under the lobby's players list
	local lastAnchor = { Right = 0, Top = 0, K = 1 }
	local playersFrame: Instance? = nil -- (2026-11-12, audit client_ui_lobby#31) the lobby's Players list, found once
	local headerFrame: Instance? = nil -- (2026-11-13, round 4 perf, audit client_ui_lobby#31) its Header bar, found once
	local function anchor(): (number, number, number)
		local lobby = env.Lobby()
		-- (audit client_ui_lobby#31) a recursive search of the lobby ran every frame while an invite showed
		local players = playersFrame
		if lobby == nil then
			players = nil
		elseif players == nil or not players:IsDescendantOf(lobby) then
			players = lobby:FindFirstChild("Players", true)
			playersFrame = players
		end
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the Header bar kept while it stays in that list; its size
		-- and position read once a frame
		local headerBar = headerFrame
		if players == nil then
			headerBar = nil
		elseif headerBar == nil or headerBar.Parent ~= players then
			headerBar = players:FindFirstChild("Header")
			headerFrame = headerBar
		end
		local headerSize = if lobby and lobby.Enabled and players and headerBar and headerBar:IsA("GuiObject") then headerBar.AbsoluteSize else nil
		if headerSize ~= nil and headerSize.X > 1 then
			local k = headerSize.X / 256
			-- (2026-11-08, on-screen check) AbsolutePosition leaves the top-bar inset out: everything is measured from this
			-- ScreenGui's origin. The list's rows are Row_<id> (live) or Slot1-5 (the template), plus the you-bar
			local origin = gui.AbsolutePosition
			local headerAt = (headerBar :: any).AbsolutePosition
			local listRight = headerAt.X + headerSize.X - origin.X
			local bottom = headerAt.Y + headerSize.Y - origin.Y
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the name first (read once): only the rows are asked
			-- for their class and visibility
			for _, child in (players :: Instance):GetChildren() do
				local name = child.Name
				local rowName = string.sub(name, 1, 4)
				if (rowName == "Slot" or rowName == "Row_" or name == "YouBar") and child:IsA("GuiObject") and child.Visible then
					bottom = math.max(bottom, child.AbsolutePosition.Y + child.AbsoluteSize.Y - origin.Y)
				end
			end
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the gui's size read once; the anchor's table refilled,
			-- not made again every frame (nothing else holds it)
			local guiSize = gui.AbsoluteSize
			if listRight > guiSize.X + 4 then
				-- tucked (▶): under the arrow, at the screen's right edge
				local arrow = (players :: Instance):FindFirstChild("Arrow")
				local top = if arrow and arrow:IsA("GuiObject") then arrow.AbsolutePosition.Y + arrow.AbsoluteSize.Y - origin.Y else bottom
				lastAnchor.Right, lastAnchor.Top, lastAnchor.K = guiSize.X - 16 * k, top + PartyToast.Gap * k, k
			else
				lastAnchor.Right, lastAnchor.Top, lastAnchor.K = listRight + 45 * k, bottom + PartyToast.Gap * k, k
			end
		elseif lastAnchor.Right == 0 then
			local cam = workspace.CurrentCamera -- (2026-11-13, round 4 perf, audit client_ui_lobby#31) read only where it is used
			local view = if cam then cam.ViewportSize else Vector2.new(1920, 1080)
			if safeTouch and gui.AbsoluteSize.X > 1 then
				view = gui.AbsoluteSize -- (audit 2026-11-14, round 7, client_ui_lobby#42) the inset gui's own size
			end
			local k = view.Y / 1080 * 1.3
			lastAnchor.Right, lastAnchor.Top, lastAnchor.K = view.X - 40 * k, 140 * k, k
		end
		return lastAnchor.Right, lastAnchor.Top, lastAnchor.K
	end

	local function setHints()
		if env.KeyHints == nil or not env.KeyHints() then
			keyAccept.Visible = false
			keyDecline.Visible = false
			return
		end
		local device = env.Device()
		keyAccept.Visible = device ~= "Touch"
		keyDecline.Visible = device == "PC"
		if device == "Pad" then
			keyAccept.Text = "Y"
			keyAccept.BackgroundColor3 = Color3.fromRGB(242, 242, 242)
			keyAccept.TextColor3 = Color3.fromRGB(210, 160, 20)
			local c = keyAccept:FindFirstChildOfClass("UICorner")
			if c then c.CornerRadius = UDim.new(0.5, 0) end
		else
			keyAccept.Text = "J"
			keyAccept.BackgroundColor3 = PartyToast.Ink
			keyAccept.TextColor3 = Color3.new(1, 1, 1)
		end
	end

	-- ------------------------------------------------------------- the pad (2026-11-08, PartyUI round 2, D17)
	-- While a live card shows over the lobby's main screen (env.Gear gives the settings gear then), ACCEPT and DECLINE are
	-- Selectable and linked through NextSelection (PartyToast.padLinks). Everything is put back when the card goes, is
	-- answered, or the lobby isn't in front any more, and focus on the card returns to the gear. Y still accepts and B
	-- never declines: PartyController's keys.
	local link: { Gear: GuiObject, Down: GuiObject? }? = nil
	local function unlinkPad()
		local current = link
		if current == nil then
			return
		end
		link = nil
		for _, entry in PartyToast.padLinks(current.Gear, accept, decline, current.Down) do
			local object = entry[1] :: any
			if object ~= current.Gear then
				object[entry[2]] = nil
			elseif object[entry[2]] == accept then
				object[entry[2]] = current.Down -- (only if the lobby hasn't re-linked it meanwhile)
			end
		end
		accept.Selectable = false
		decline.Selectable = false
		local selected = GuiService.SelectedObject
		if selected == accept or selected == decline then
			GuiService.SelectedObject = if current.Gear.Parent ~= nil and current.Gear.Visible then current.Gear else nil
		end
	end
	local function stepPad()
		local gear: GuiObject? = nil
		if root.Visible and self.Current ~= nil and not self.Done and env.Gear ~= nil then
			gear = env.Gear()
		end
		if gear == nil then
			unlinkPad()
			return
		end
		if link ~= nil and link.Gear ~= gear then
			unlinkPad()
		end
		local down = (gear :: any).NextSelectionDown
		if link == nil then
			link = { Gear = gear, Down = if down == accept then nil else down }
			accept.Selectable = true
			decline.Selectable = true
		elseif down ~= accept then
			-- the lobby re-linked its own graph under the card (a refit, a vote): that is what comes back later
			link.Down = down
		end
		for _, entry in PartyToast.padLinks(gear, accept, decline, (link :: any).Down) do
			local object = entry[1] :: any
			if object[entry[2]] ~= entry[3] then
				object[entry[2]] = entry[3]
			end
		end
	end

	-- M15: in from the right edge, bars 40 ms apart, then a small punch
	function self:Show(invite: any)
		self.Current = invite
		self.Gone = false
		self.Done = false
		setHints()
		head.Image = if invite.FromUserId > 0 then string.format(PartyToast.Headshot, invite.FromUserId) else ""
		who.Text = string.format('%s <font transparency="0.4">invited you!</font>', PartyToast.escape(invite.Name))
		line.Size = UDim2.fromOffset(316, 2.6)
		-- the seconds it has left from the first frame (an invite held under a menu comes back with less than 60)
		local secs = math.max(0, math.ceil(invite.ExpiresAt - env.Now()))
		count.Text = tostring(secs)
		count.TextColor3 = if secs <= 5 then PartyToast.Red else Color3.new(1, 1, 1)
		root.Visible = true
		local right, top, k = anchor()
		root.Position = UDim2.fromOffset(right, top)
		scale.Scale = k
		if hits.Accept ~= nil then -- (audit 2026-11-14, round 7, client_ui_lobby#42) touch screens only
			fitHits(k)
			local touch = env.Device() == "Touch"
			hits.Accept.Visible = touch
			hits.Decline.Visible = touch
		end
		punch.Scale = 1
		for i, f in bars do
			f.Position = UDim2.fromOffset(167 + 440, 60)
			tween(f, 0.26, Enum.EasingStyle.Cubic, OUT, { Position = UDim2.fromOffset(167, 60) }, 0.04 * (i - 1))
		end
		tween(punch, 0.09, Enum.EasingStyle.Quad, OUT, { Scale = 1.04 }, 0.3)
		tween(punch, 0.12, Enum.EasingStyle.Quad, OUT, { Scale = 1 }, 0.39)
		local left = math.max(invite.ExpiresAt - env.Now(), 0)
		tween(line, left, Enum.EasingStyle.Linear, OUT, { Size = UDim2.fromOffset(0, 2.6) })
	end
	local function leave(fade: boolean)
		local current = self.Current
		self.Done = true
		if fade then
			for _, f in bars do
				tween(f, 0.25, Enum.EasingStyle.Cubic, IN, { Position = UDim2.fromOffset(167 + 60, 60) })
			end
		else
			for i, f in bars do
				tween(f, 0.2, Enum.EasingStyle.Cubic, IN, { Position = UDim2.fromOffset(167 + 440, 60) }, 0.03 * (#bars - i))
			end
		end
		task.delay(0.3, function()
			if self.Current == current then
				root.Visible = false
				self.Current = nil
				self.Gone = true
			end
		end)
	end
	local function splat(button: GuiObject, color: Color3)
		pcall(function()
			local s = Instance.new("ImageLabel")
			s.Name = "PartySplat"
			s.BackgroundTransparency = 1
			s.Image = InkSplat.Art.Splats[math.random(1, #InkSplat.Art.Splats)]
			s.ImageColor3 = color
			s.AnchorPoint = Vector2.new(0.5, 0.5)
			local h = 34
			s.Size = UDim2.fromOffset(h * 1.45, h * 1.45)
			s.Position = UDim2.fromOffset(button.Position.X.Offset - button.Size.X.Offset / 2 + 0.1 * h, button.Position.Y.Offset)
			s.Rotation = math.random(-25, 25)
			s.ZIndex = 0
			local sc = Instance.new("UIScale")
			sc.Scale = 0.35
			sc.Parent = s
			s.Parent = button.Parent
			tween(sc, 0.12, Enum.EasingStyle.Back, OUT, { Scale = 1 })
			tween(s, 0.42, Enum.EasingStyle.Quad, IN, { ImageTransparency = 1 }, 0.47)
			task.delay(1, function() s:Destroy() end)
		end)
	end
	-- a press (click, tap, J / N, pad Y): the splat at the bar's LEFT end in its own colour, a stamp, then it leaves
	function self:Press(which: string): boolean
		local current = self.Current
		if current == nil or self.Done then
			return false
		end
		local button = if which == "Accept" then accept else decline
		splat(button, if which == "Accept" then PartyToast.Green else PartyToast.Red)
		local s = button:FindFirstChild("PartyPop") :: UIScale?
		if s == nil then
			local made = Instance.new("UIScale")
			made.Name = "PartyPop"
			made.Parent = button
			s = made
		end
		local ps = s :: UIScale
		ps.Scale = 0.93
		tween(ps, 0.1, Enum.EasingStyle.Quad, OUT, { Scale = 1.06 })
		tween(ps, 0.1, Enum.EasingStyle.Quad, OUT, { Scale = 1 }, 0.1)
		self.Done = true
		if which == "Accept" then
			env.OnAccept(current.FromUserId)
		else
			env.OnDecline(current.FromUserId)
		end
		task.delay(0.38, function() leave(false) end)
		return true
	end
	function self:Expire()
		if self.Current ~= nil and not self.Done then
			leave(true)
		end
	end
	function self:Clear()
		if self.Current ~= nil then
			leave(false)
		end
	end
	function self:News(text: string)
		newsText.Text = text
		local right, top, k = anchor()
		if self.Current ~= nil then
			top += 128 * k
		end
		news.Position = UDim2.fromOffset(right - 45 * k, top)
		newsScale.Scale = k
		news.Visible = true
		newsHolder.Position = UDim2.fromOffset(167 + 440, 17)
		tween(newsHolder, 0.22, Enum.EasingStyle.Cubic, OUT, { Position = UDim2.fromOffset(167, 17) })
		local token = {}
		self.NewsToken = token
		task.delay(0.22 + PartyToast.NewsHold, function()
			if self.NewsToken ~= token then return end
			tween(newsHolder, 0.2, Enum.EasingStyle.Cubic, IN, { Position = UDim2.fromOffset(167 + 440, 17) })
			task.delay(0.22, function()
				if self.NewsToken == token then news.Visible = false end
			end)
		end)
	end
	-- every frame: follow the list (M15b, 0.2 s glide feel by lerp), the countdown (last 5 s red)
	function self:Step(now: number)
		stepPad() -- (D17)
		if root.Visible then
			local right, top, k = anchor()
			local p = root.Position
			local nx = p.X.Offset + (right - p.X.Offset) * 0.25
			local ny = p.Y.Offset + (top - p.Y.Offset) * 0.25
			root.Position = UDim2.fromOffset(nx, ny)
			scale.Scale = k
			fitHits(k) -- (audit 2026-11-14, round 7, client_ui_lobby#42) (nothing without SafeTouch)
			local current = self.Current
			if current ~= nil and not self.Done then
				local left = math.max(0, math.ceil(current.ExpiresAt - now))
				local text = tostring(left)
				if count.Text ~= text then
					count.Text = text
					if left <= 5 then
						count.TextColor3 = PartyToast.Red
					end
				end
				if now >= current.ExpiresAt then
					self:Expire()
				end
			end
		end
	end
	function self:Current_(): any
		return self.Current
	end
	function self:Inspect(): { [string]: any }
		return { Visible = root.Visible, From = if self.Current then self.Current.FromUserId else nil, Done = self.Done == true,
			Count = count.Text, News = if news.Visible then newsText.Text else nil, Position = root.Position, Scale = scale.Scale,
			PadLinked = link ~= nil, PadGear = if link ~= nil then link.Gear.Name else nil, AcceptSelectable = accept.Selectable, DeclineSelectable = decline.Selectable }
	end
	function self:Destroy()
		unlinkPad()
		gui:Destroy()
	end
	return self
end

return PartyToast

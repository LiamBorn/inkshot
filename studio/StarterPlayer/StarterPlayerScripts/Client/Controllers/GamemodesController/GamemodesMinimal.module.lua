--!strict
--[[
	GamemodesMinimal — the "InkShot Minimal (temp)" Gamemodes frame (Lobby Minimal, 2026-10-29: plan
	reference/lobby_minimal/screens/gamemodes/NOTES.md, every ★ pick G1-G18; build contract
	reference/lobby_minimal/build/BUILD_CONTRACT.md; record reference/lobby_minimal/build/gamemodes/CHANGES.md).
	GamemodesController binds it instead of GamemodesScreen when MinimalStyle.isMinimal() and the live ScreenGui has a
	`Minimal` frame (beside today's `Screen`, which this binder hides while bound). Texts and rules: GamemodesModel's
	Minimal section. Look and motion: Client.UI.MinimalKit (K1-K10 only, driven by this binder's Step).

	  GamemodesMinimal.build(parent) -> Frame     builds the `Minimal` frame (Kit.screen) into parent, Desktop layout
	  GamemodesMinimal.layout(refs, mode)         places every part for "Desktop" (1920 x 1080) or "Phone" (1097 x 507)
	  GamemodesMinimal.refs(root) -> Refs         the parts by name (errors with the path when one is missing)
	  GamemodesMinimal.bind(gui, actions) -> Binder
	      actions = { Queue(row, queueId) -> boolean?, Cancel() -> boolean?, Back() }   (GamemodesController's)
	  binder:SetMatchmaking(state, serverNow, flags)   MatchmakingController:GetState() + { Off, Refused } (the feed)
	  binder:SetProfile(coins, gems, level)       the currency chips and the Ranked lock line (G11)
	  binder:SetPreferred(card?)                  the last mode queued this session (G7's second choice)
	  binder:Prepare() / :PlayEntrance() / :Reset()   K1 open (stagger + blur), at rest when hidden
	  binder:Step(dt, serverNow?)                 the one clock (motion, the search clock)
	  binder:Key(name) -> boolean                 Play | Cancel | Prev | Next | Up | Down (the controller's key binds)
	  binder:GetDefault() -> GuiObject            the selected row (gamepad default, G7)
	  binder:Press(name) -> boolean               (specs, DevBridge) Row_<Card> | Play | Cancel | Back | Tab_<i>
	  binder:Select(card) / :SetMode(mode)        (specs, previews) select a row / force Desktop or Phone
	  binder:Refit()                              (device check) re-fit to the root's size now
	  binder:SetSearching / :SetRotation / :SetVersion / :SetHeadshot   no-ops (today's binder API; G9 / G10 dropped them)
	  binder:Inspect() / :Destroy()
	  binder.StayOpen = true                      GamemodesController keeps the screen up after a Play (G4)
	The user's rules here: one list Arcade / Duels / Ranked (G1-G3), focus = selection on a gamepad and A = Play (G16), a
	double-click = Play (G17), Play becomes "Switch to <mode>" while another mode searches, the search block (clock from
	the server's StartedAt + Cancel) in place, "Match found" without Cancel, Ranked locked in words with your level, a
	refusal's reason in red (K9 on Play), phone = section tabs + 3 facts (G15).
	Owner: Lobby Minimal, lm-gamemodes, 2026-10-29.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.UI.MinimalKit) :: any
local Style = require(ReplicatedStorage.Shared.Config.MinimalStyle) :: any
local Model = require(script.Parent.GamemodesModel) :: any

local GamemodesMinimal = {}
GamemodesMinimal.Design = "Minimal"
GamemodesMinimal.RootName = "Minimal"
GamemodesMinimal.ShowsSearchAttribute = "ShowsSearch" -- gui attribute while bound (MatchmakingController HideUnder, G6)

local M = Model.Minimal
local C = Style.Color
local K = Style.Motion

-- ================================================================== layout (design px; one table per mode)

local SEC_Y = { 0, 300, 684 }
local ROW_Y = {
	CaptureTheFlagCard = 32, TeamDeathmatchCard = 116, FreeForAllCard = 200,
	Duel1v1Card = 332, Duo2v2Card = 416, Trio3v3Card = 500, Squad4v4Card = 584, RankedCard = 716,
}

local L = {
	Desktop = {
		ListW = 760, RowH = 76, PanelX = 792, PanelW = 1000, Pad = 48, StatusW = 110, RowSide = 20,
	},
	Phone = {
		ListW = 400, RowH = 60, PanelX = 416, PanelW = 567, Pad = 24, StatusW = 64, RowSide = 16,
	},
}

-- phones draw the small texts (chips, the panel's section, fact keys, the note, the row clock) at 17 px: >= 10 pt on
-- the narrowest phone (667 x 375: Fit 0.61), and every tap >= 56 px there (>= 34 pt)
local PHONE_SMALL = 17
local function chipWidth(text: string, phone: boolean?): number
	return math.max(48, #string.upper(text) * (if phone then 11.2 else 8.6) + 22)
end

local function tabWidths(): { number }
	local out = {}
	for i, s in M.Sections do
		out[i] = math.floor(#s.Name * 9.6 + 32 + 0.5)
	end
	return out
end

local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

local function need(root: Instance, path: string): any
	local node = find(root, path)
	if node == nil then
		error("GamemodesMinimal: the frame has no " .. root:GetFullName() .. "." .. path, 2)
	end
	return node
end

export type Refs = { [string]: any }

-- every part the layout and the binder touch (rows by card name)
function GamemodesMinimal.refs(root: Instance): Refs
	local canvas = need(root, "Canvas")
	local shellRoot = need(canvas, "Shell")
	local r: Refs = {
		Root = root,
		Scrim = need(root, "Scrim"),
		Canvas = canvas,
		Shell = {
			Root = shellRoot,
			Top = need(shellRoot, "Top"),
			Back = need(shellRoot, "Top.Back"),
			Title = need(shellRoot, "Top.Title"),
			Tabs = nil,
			Currency = need(shellRoot, "Top.Currency"),
			Coins = need(shellRoot, "Top.Currency.Coins.Amount"),
			Gems = need(shellRoot, "Top.Currency.Gems.Amount"),
			Divider = need(shellRoot, "Divider"),
			Content = need(shellRoot, "Content"),
			Foot = need(shellRoot, "Foot"),
			Mode = "Desktop",
		},
		List = need(shellRoot, "Content.List"),
		Tabs = need(shellRoot, "Content.List.Tabs"),
		Rows = need(shellRoot, "Content.List.Rows"),
		Panel = need(shellRoot, "Content.Panel"),
		Body = need(shellRoot, "Content.Body"),
		Act = need(shellRoot, "Content.Act"),
		Toast = need(shellRoot, "Toast"),
		Sections = {},
		Row = {},
		Facts = {},
		Steps = {},
	}
	for i, s in M.Sections do
		r.Sections[i] = need(r.List, "Sec_" .. s.Name)
	end
	for _, m in M.Modes do
		r.Row[m.Card] = need(r.Rows, "Row_" .. m.Card)
	end
	local body = r.Body
	r.BodySection, r.BodyTitle, r.BodyRule = need(body, "Section"), need(body, "Title"), need(body, "Rule")
	r.FactsBox = need(body, "Facts")
	for i = 1, 4 do
		r.Facts[i] = need(r.FactsBox, "F" .. i)
	end
	r.FactsEnd = need(r.FactsBox, "End")
	r.StepsBox = need(body, "Steps")
	r.StepsLabel = need(r.StepsBox, "Label")
	for i = 1, 3 do
		r.Steps[i] = need(r.StepsBox, "S" .. i)
	end
	r.Lock = need(body, "Lock")
	local act = r.Act
	r.Note, r.Play, r.Block, r.Cancel, r.Found = need(act, "Note"), need(act, "Play"), need(act, "Block"), need(act, "Block.Cancel"), need(act, "Found")
	return r
end

-- a Kit.button re-placed: the button, its Row, its icons and its Ring (their design parents change size)
local function placeButton(btn: Instance, x: number, y: number, w: number, h: number)
	Kit.place(btn, x, y, w, h)
	local row = btn:FindFirstChild("Row")
	if row then
		Kit.place(row, 0, 0, w, h)
		for _, name in { "Icon", "IconRight" } do
			local icon = row:FindFirstChild(name)
			if icon then
				Kit.place(icon, 0, 0, 22, 22)
			end
		end
	end
	local ring = btn:FindFirstChild("Ring")
	if ring then
		Kit.place(ring, -5, -5, w + 10, h + 10)
	end
end

-- G15: the same parts placed for the mode (the builder: "Desktop"; the binder again from Kit.fit's onMode)
function GamemodesMinimal.layout(r: Refs, mode: string)
	local phone = mode == "Phone"
	local d = if phone then L.Phone else L.Desktop
	Kit.layoutShell(r.Shell, mode)
	local cw, ch = Kit.size(r.Shell.Content)
	local root = r.Shell.Root
	local rw, rh = Kit.size(root)
	Kit.place(r.Toast, (rw - 520) / 2, rh - (if phone then 12 else 44) - 56, 520, 56)
	-- list
	Kit.place(r.List, 0, 0, d.ListW, ch)
	Kit.place(r.Rows, 0, 0, d.ListW, ch)
	for i, sec in r.Sections do
		sec.Visible = not phone
		Kit.place(sec, 0, SEC_Y[i], d.ListW, 24)
		local lw = #M.Sections[i].Label * 8.6 + 4
		Kit.place(need(sec, "Label"), 0, 0, lw, 24)
		Kit.place(need(sec, "Sub"), lw + 12, 0, d.ListW - lw - 12, 24)
	end
	local widths = tabWidths()
	local tx, tabH = 0, if phone then 56 else 48
	for i, w in widths do
		local tab = need(r.Tabs, "Tab_" .. i)
		Kit.place(tab, tx, 0, w, tabH)
		tx += w + 8
	end
	Kit.place(r.Tabs, 0, 0, tx, tabH)
	for i, w in widths do
		local tab = need(r.Tabs, "Tab_" .. i)
		Kit.place(need(tab, "Label"), 0, 0, w, 44)
		Kit.place(need(tab, "Ring"), -5, -5, w + 10, tabH + 10)
	end
	Kit.place(need(r.Tabs, "Bar"), 16, 45, widths[1] - 32, 3)
	r.Tabs.Visible = phone
	local index = { 0, 0, 0 }
	for _, m in M.Modes do
		local row = r.Row[m.Card]
		local y = if phone then 68 + index[m.Section] * 68 else ROW_Y[m.Card]
		index[m.Section] += 1
		local w, h = d.ListW, d.RowH
		Kit.place(row, 0, y, w, h)
		Kit.place(need(row, "Ring"), -5, -5, w + 10, h + 10)
		Kit.place(need(row, "Icon"), if phone then 16 else 24, (h - 24) / 2, 24, 24)
		local chip = row:FindFirstChild("Chip")
		local chipW = if chip then chipWidth(m.Chip, phone) else 0
		local right = w - d.RowSide - (if chip then chipW + (if phone then 8 else 12) else 0)
		if chip then
			Kit.place(chip, w - d.RowSide - chipW, (h - 26) / 2, chipW, 26)
			local label = need(chip, "Label")
			label.TextSize = if phone then PHONE_SMALL else 13
			Kit.place(label, 10, 0, chipW - 18, 26)
		end
		local level = row:FindFirstChild("Level")
		if level then
			Kit.place(level, w - d.RowSide - 100, 0, 100, h)
			right = w - d.RowSide - 112
			level.Visible = not phone
		end
		local status = need(row, "Status")
		Kit.place(status, right - d.StatusW, (h - 40) / 2, d.StatusW, 40)
		Kit.place(need(status, "Dot"), 0, 0, 9, 9)
		Kit.place(need(status, "Check"), 0, 0, 18, 18)
		need(status, "Clock").TextSize = if phone then PHONE_SMALL else 16
		local titleX = if phone then 52 else 64
		local titleW = math.max(80, right - d.StatusW - titleX - 8)
		local title = need(row, "Title")
		Kit.place(title, titleX, if phone then 0 else 10, titleW, if phone then h else 30)
		local rule = need(row, "Rule")
		Kit.place(rule, titleX, 42, titleW, 22)
		rule.Visible = not phone
	end
	-- the panel, its body and its action area share one box
	local px, pw, pad = d.PanelX, d.PanelW, d.Pad
	local iw = pw - pad * 2
	for _, box in { r.Panel, r.Body, r.Act } do
		Kit.place(box, px, 0, pw, ch)
	end
	r.BodySection.TextSize = if phone then PHONE_SMALL else 13
	Kit.place(r.BodySection, pad, if phone then 18 else 48, iw, if phone then 20 else 16)
	r.BodyTitle.TextSize = if phone then 28 else 40
	Kit.place(r.BodyTitle, pad, if phone then 40 else 72, iw, if phone then 36 else 52)
	Kit.place(r.BodyRule, pad, if phone then 80 else 132, if phone then iw else 820, if phone then 50 else 52)
	local fy, fh, kw = (if phone then 146 else 222), (if phone then 40 else 60), (if phone then 110 else 180)
	local shownFacts = if phone then 3 else 4
	Kit.place(r.FactsBox, pad, fy, iw, fh * shownFacts + 1)
	for i, f in r.Facts do
		Kit.place(f, 0, (i - 1) * fh, iw, fh)
		Kit.place(need(f, "Line"), 0, 0, iw, 1)
		local key = need(f, "Key")
		key.TextSize = if phone then PHONE_SMALL else 15
		Kit.place(key, 0, 0, kw, fh)
		Kit.place(need(f, "Value"), kw, 0, iw - kw, fh)
		f.Visible = i <= shownFacts
	end
	Kit.place(r.FactsEnd, 0, fh * shownFacts, iw, 1)
	Kit.place(r.StepsBox, pad, 512, iw, 84)
	Kit.place(r.StepsLabel, 0, 0, iw, 16)
	local sw = (iw - 32) / 3
	for i, s in r.Steps do
		Kit.place(s, (i - 1) * (sw + 16), 32, sw, 52)
		local n = need(s, "N")
		Kit.place(n, 0, 2, 28, 28)
		Kit.place(need(n, "Text"), 0, 0, 28, 28)
		Kit.place(need(s, "A"), 40, 0, sw - 40, 24)
		Kit.place(need(s, "B"), 40, 26, sw - 40, 20)
	end
	r.StepsBox:SetAttribute("Phone", phone) -- (the binder shows it only on desktop)
	local lockH = if phone then 64 else 72
	local badge = if phone then 56 else 72
	Kit.place(r.Lock, pad, fy, iw, lockH)
	Kit.place(need(r.Lock, "Badge"), 0, 0, badge, badge)
	Kit.place(need(r.Lock, "Badge.Icon"), (badge - 32) / 2, (badge - 32) / 2, 32, 32)
	local lx = badge + (if phone then 16 else 24)
	Kit.place(need(r.Lock, "Title"), lx, if phone then 0 else 4, iw - lx, 28)
	local lockSub = need(r.Lock, "Sub")
	lockSub.TextSize = if phone then PHONE_SMALL else 15
	Kit.place(lockSub, lx, if phone then 28 else 36, iw - lx, if phone then 22 else 20)
	local barW = math.min(600, iw - lx)
	Kit.place(need(r.Lock, "Bar"), lx, if phone then 56 else 62, barW, 8)
	Kit.place(need(r.Lock, "Bar.Fill"), 0, 0, barW, 8) -- (the binder sets its width from the level)
	r.Lock:SetAttribute("BarW", barW)
	-- the action area: the note above, then Play / the search block / Match found in one slot (56 px; phones 60)
	local sh = if phone then 60 else 56
	local ay = ch - pad - sh
	Kit.place(r.Note, pad, ay - (if phone then 32 else 48), iw, 24)
	Kit.place(need(r.Note, "Dot"), 0, 8, 8, 8)
	Kit.place(need(r.Note, "Icon"), 0, 3, 18, 18)
	local noteText = need(r.Note, "Text")
	noteText.TextSize = if phone then PHONE_SMALL else 15
	Kit.place(noteText, 0, 0, iw, 24)
	placeButton(r.Play, pad, ay, iw, sh)
	Kit.place(r.Block, pad, ay, iw, sh)
	local cancelW, cancelH = (if phone then 120 else 140), (if phone then 56 else 48)
	Kit.place(need(r.Block, "Spinner"), if phone then 16 else 20, (sh - 22) / 2, 22, 22)
	Kit.place(need(r.Block, "Text"), if phone then 48 else 56, 0, iw - (if phone then 48 else 56) - cancelW - 16, sh)
	placeButton(r.Cancel, iw - (sh - cancelH) / 2 - cancelW, (sh - cancelH) / 2, cancelW, cancelH)
	Kit.place(r.Found, pad, ay, iw, sh)
	Kit.place(need(r.Found, "Check"), if phone then 16 else 20, (sh - 24) / 2, 24, 24)
	Kit.place(need(r.Found, "Text"), if phone then 48 else 56, 0, 180, sh)
	Kit.place(need(r.Found, "Map"), if phone then 228 else 236, 0, iw - (if phone then 236 else 244), sh)
	r.Shell.Mode = mode
end

-- ================================================================== build (Edit: the template; specs: a fresh copy)

local function textOf(parent: Instance, name: string, role: string, color: string?, extra: { [string]: any }?): TextLabel
	local o: { [string]: any } = { Name = name, Text = "", Role = role, Color = color }
	for k, v in extra or {} do
		o[k] = v
	end
	return Kit.text(parent, o)
end

function GamemodesMinimal.build(parent: Instance): Frame
	local s = Kit.screen(parent, { Name = GamemodesMinimal.RootName })
	local root = s.Root
	root.Visible = false
	root:SetAttribute("Version", "Minimal")
	root:SetAttribute("Screen", "GamemodesScreen")
	root:SetAttribute("Built", "2026-10-29 lm-gamemodes")
	local shell = Kit.shell(s.Canvas, { Title = "Gamemodes" })
	local content = shell.Content
	-- list: section labels, phone tabs, rows
	local list = Kit.make("Frame", { Name = "List" }, content)
	Kit.place(list, 0, 0, 760, 832)
	for _, sec in M.Sections do
		local f = Kit.make("Frame", { Name = "Sec_" .. sec.Name }, list)
		Kit.place(f, 0, 0, 760, 24)
		textOf(f, "Label", "Label", "T2", { Text = sec.Label })
		textOf(f, "Sub", "Small", "T3", { Text = sec.Sub })
	end
	local tabs = Kit.make("Frame", { Name = "Tabs" }, list)
	Kit.place(tabs, 0, 0, 400, 48)
	for i, sec in M.Sections do
		local tb = Kit.make("TextButton", { Name = "Tab_" .. i, Text = "", Selectable = false }, tabs)
		Kit.place(tb, 0, 0, 100, 48)
		tb:SetAttribute("TabIndex", i)
		textOf(tb, "Label", "Body", if i == 1 then "T1" else "T2", { Text = sec.Name, Weight = "Bold", AlignX = "Center" })
		Kit.ring(tb, 8)
	end
	local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Accent }, tabs)
	Kit.place(bar, 16, 45, 60, 3)
	Kit.corner(bar, 2)
	local rows = Kit.make("Frame", { Name = "Rows" }, list)
	Kit.place(rows, 0, 0, 760, 832)
	for _, m in M.Modes do
		local row = Kit.make("TextButton", {
			Name = "Row_" .. m.Card,
			Text = "",
			Selectable = true,
			BackgroundColor3 = C.S1,
			BackgroundTransparency = 0,
		}, rows) :: TextButton
		Kit.place(row, 0, 0, 760, 76)
		Kit.corner(row, Style.Radius.Card)
		Kit.stroke(row, "Line", Style.LineTransparency, 1)
		row:SetAttribute("Card", m.Card)
		row:SetAttribute("QueueId", Model.queueOf(m.Card) or "")
		Kit.icon(row, { Name = "Icon", Icon = m.Icon, Size = 24, Color = if m.Locked then "T3" else "T2" })
		textOf(row, "Title", "H3", if m.Locked then "T2" else "T1", { Text = m.Name })
		textOf(row, "Rule", "Small", if m.Locked then "T3" else "T2", { Text = m.Row })
		local status = Kit.make("Frame", { Name = "Status" }, row)
		Kit.place(status, 0, 0, 110, 40)
		Kit.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}, status)
		local dot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = C.Accent, LayoutOrder = 1 }, status)
		Kit.place(dot, 0, 0, 9, 9)
		Kit.corner(dot, 999)
		local check = Kit.icon(status, { Name = "Check", Icon = "check", Size = 18, Color = "Accent" })
		check.LayoutOrder = 2
		Kit.make("TextLabel", {
			Name = "Clock",
			Text = "",
			FontFace = Style.font("Bold"),
			TextSize = 16,
			TextColor3 = C.T1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			LayoutOrder = 3,
		}, status)
		status.Visible = false
		if m.Chip then
			Kit.chip(row, { Name = "Chip", Text = m.Chip })
		end
		if m.Locked then
			textOf(row, "Level", "Small", "T3", { Text = "Level " .. M.RankedLevel, AlignX = "Right" })
		end
		Kit.ring(row, Style.Radius.Card)
		Kit.make("UIScale", { Name = "Pose" }, row)
	end
	-- the panel (fill), its body (texts) and its action area: three siblings in one box (each fades on its own)
	Kit.panel(content, { Name = "Panel", X = 792, Y = 0, W = 1000, H = 832 })
	local body = Kit.make("Frame", { Name = "Body" }, content)
	Kit.place(body, 792, 0, 1000, 832)
	textOf(body, "Section", "Label", "T2")
	textOf(body, "Title", "Title", "T1")
	textOf(body, "Rule", "Body", "T2", { Wrap = true, AlignY = "Top" })
	local facts = Kit.make("Frame", { Name = "Facts" }, body)
	Kit.place(facts, 48, 222, 904, 241)
	for i = 1, 4 do
		local f = Kit.make("Frame", { Name = "F" .. i }, facts)
		Kit.place(f, 0, 0, 904, 60)
		local line = Kit.make("Frame", { Name = "Line", BackgroundColor3 = C.Line, BackgroundTransparency = Style.LineTransparency }, f)
		Kit.place(line, 0, 0, 904, 1)
		textOf(f, "Key", "Small", "T3")
		textOf(f, "Value", "Body", "T1")
	end
	local fend = Kit.make("Frame", { Name = "End", BackgroundColor3 = C.Line, BackgroundTransparency = Style.LineTransparency }, facts)
	Kit.place(fend, 0, 240, 904, 1)
	local steps = Kit.make("Frame", { Name = "Steps" }, body)
	Kit.place(steps, 48, 512, 904, 84)
	textOf(steps, "Label", "Label", "T2", { Text = "WHEN YOU PRESS PLAY" })
	for i = 1, 3 do
		local st = Kit.make("Frame", { Name = "S" .. i }, steps)
		Kit.place(st, 0, 0, 290, 52)
		local n = Kit.make("Frame", { Name = "N", BackgroundColor3 = C.S2 }, st)
		Kit.place(n, 0, 0, 28, 28)
		Kit.corner(n, 999)
		textOf(n, "Text", "Small", "T2", { Text = tostring(i), Weight = "Bold", AlignX = "Center" })
		textOf(st, "A", "Body", "T1", { Weight = "Bold" })
		textOf(st, "B", "Small", "T2")
	end
	local lock = Kit.make("Frame", { Name = "Lock" }, body)
	Kit.place(lock, 48, 222, 904, 72)
	local badge = Kit.panel(lock, { Name = "Badge", Fill = "S2", Radius = 16, Line = false, W = 72, H = 72 })
	Kit.icon(badge, { Name = "Icon", Icon = "lock", Size = 32, Color = "T2" })
	textOf(lock, "Title", "H3", "T1", { Text = "Reach level " .. M.RankedLevel .. " to unlock Ranked." })
	textOf(lock, "Sub", "Small", "T2")
	local lbar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.S3 }, lock)
	Kit.place(lbar, 0, 0, 600, 8)
	Kit.corner(lbar, 4)
	local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Accent }, lbar)
	Kit.place(fill, 0, 0, 600, 8)
	Kit.corner(fill, 4)
	lock.Visible = false
	local act = Kit.make("Frame", { Name = "Act" }, content)
	Kit.place(act, 792, 0, 1000, 832)
	local note = Kit.make("Frame", { Name = "Note" }, act)
	Kit.place(note, 48, 680, 904, 24)
	local ndot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = C.Accent }, note)
	Kit.place(ndot, 0, 8, 8, 8)
	Kit.corner(ndot, 999)
	ndot.Visible = false
	local nicon = Kit.icon(note, { Name = "Icon", Icon = "info", Size = 18, Color = "Danger" })
	nicon.Visible = false
	textOf(note, "Text", "Small", "T3")
	local play = Kit.button(act, { Name = "Play", Kind = "Primary", Text = "Play", Icon = "play", W = 904, H = 56 })
	play.Selectable = false
	local block = Kit.make("Frame", { Name = "Block" }, act)
	Kit.place(block, 48, 728, 904, 56)
	Kit.corner(block, Style.Radius.Button)
	Kit.stroke(block, "Line", Style.Line2Transparency, 1)
	Kit.spinner(block, { Name = "Spinner", Size = 22, Color = "T2" })
	textOf(block, "Text", "H3", "T1")
	local cancel = Kit.button(block, { Name = "Cancel", Kind = "Secondary", Text = "Cancel", Icon = "close", W = 140, H = 48 })
	cancel.Selectable = false
	block.Visible = false
	local found = Kit.make("Frame", { Name = "Found" }, act)
	Kit.place(found, 48, 728, 904, 56)
	Kit.corner(found, Style.Radius.Button)
	Kit.stroke(found, "Accent", 0, 1)
	Kit.icon(found, { Name = "Check", Icon = "check", Size = 24, Color = "Accent" })
	textOf(found, "Text", "H3", "Accent", { Text = "Match found" })
	textOf(found, "Map", "Small", "T2")
	found.Visible = false
	Kit.toast(shell.Root, { Bottom = 44 })
	local backBtn = shell.Back :: TextButton
	backBtn.Selectable = false -- B is Back on a gamepad; focus stays on the rows (G16)
	local r = GamemodesMinimal.refs(root)
	GamemodesMinimal.layout(r, "Desktop")
	return root
end

-- ================================================================== bind (runtime)

export type Actions = {
	Queue: (row: GuiButton, queueId: string) -> any,
	Cancel: (() -> any)?,
	Back: () -> (),
}

local RUN_MARK = "MinimalRuntime"

-- K1 / K2 for one group with its own fader captured once at bind (never re-captured mid-fade)
local function reveal(m: any, obj: GuiObject, rise: number): any
	local fader = Kit.fader(obj)
	local a, y = m:val(1), m:val(0)
	local self: any = { Base = obj.Position }
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) what the frame step wrote last (nil = write it again)
	local drawn: any = { Alpha = nil, Visible = nil, Y = nil, Hidden = obj:GetAttribute("LayoutHidden") == true }
	function self.Show(_: any, delay: number?)
		a:to(1, K.K1.Content, "outCubic", delay or 0)
		y:to(0, K.K1.Content, "outCubic", delay or 0)
	end
	function self.Hide(_: any)
		a:to(0, K.K2.Content, "inCubic")
		y:to(K.K2.Drop, K.K2.Content, "inCubic")
	end
	function self.Set(_: any, on: boolean)
		a:set(if on then 1 else 0)
		y:set(if on then 0 else rise)
	end
	-- K3's content part: fade in with a shift (dir = +1 from below, -1 from above)
	function self.Swap(_: any, dir: number, seconds: number?)
		a:set(0)
		y:set(K.K3.Shift * (if dir < 0 then -1 else 1))
		a:to(1, seconds or K.K3.Content, "outCubic")
		y:to(0, seconds or K.K3.Content, "outCubic")
	end
	function self.Rebase(_: any)
		self.Base = obj.Position
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) a layout placed the group (Kit.layoutShell also sets the
		-- Foot's Visible and LayoutHidden): the next frame writes Visible and Position again; LayoutHidden is read here
		drawn.Visible, drawn.Y, drawn.Hidden = nil, nil, obj:GetAttribute("LayoutHidden") == true
	end
	function self.Alpha(_: any): number
		return a.V
	end
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) each part written only when it changed: at rest the fader wrote
	-- every captured transparency again each frame. While the alpha holds nothing else writes those (the kit's fx write
	-- their ring strokes every frame after this; Play's paint writes the BackgroundTransparency 0 it was captured with;
	-- UiScreens shows this frame with the "None" transition); only a layout (Rebase) moves the group or hides the Foot
	m:each(function()
		local alpha = a.V
		local visible = alpha > 0.001 and not drawn.Hidden -- (the kit's rule: phones hide the Foot)
		if visible ~= drawn.Visible then
			drawn.Visible = visible
			obj.Visible = visible
		end
		if alpha ~= drawn.Alpha then
			drawn.Alpha = alpha
			fader:Apply(alpha)
		end
		local dy = y.V
		if dy ~= drawn.Y then
			drawn.Y = dy
			obj.Position = self.Base + UDim2.fromOffset(0, dy)
		end
	end)
	return self
end

-- (2026-11-13, round 4, Remove Ranked) a saved frame's parts that M no longer lists (the RANKED section's label, the
-- Ranked row and the third phone tab while RankedConfig.Enabled = false): nothing binds, places or wires them, so they
-- are hidden here (gone, not greyed). Ranked was the last section: the rows above keep their places and the phone
-- tab bar is laid out for the sections M lists.
function GamemodesMinimal.hideUnlisted(r: Refs)
	local listed: { [string]: boolean } = {}
	for _, s in M.Sections do
		listed["Sec_" .. s.Name] = true
	end
	for _, mode in M.Modes do
		listed["Row_" .. mode.Card] = true
	end
	for _, holder in { r.List, r.Rows } do
		for _, child in holder:GetChildren() do
			local kind = string.sub(child.Name, 1, 4)
			if (kind == "Sec_" or kind == "Row_") and not listed[child.Name] and child:IsA("GuiObject") then
				child.Visible = false
			end
		end
	end
	for _, child in r.Tabs:GetChildren() do
		local index = tonumber(string.match(child.Name, "^Tab_(%d+)$"))
		if index ~= nil and index > #M.Sections and child:IsA("GuiObject") then
			child.Visible = false
		end
	end
end

function GamemodesMinimal.bind(gui: ScreenGui, actions: Actions): any
	local root = need(gui, GamemodesMinimal.RootName) :: Frame
	local r = GamemodesMinimal.refs(root)
	GamemodesMinimal.hideUnlisted(r) -- (2026-11-13, round 4, Remove Ranked)
	local screen = gui:FindFirstChild("Screen") :: GuiObject?
	local screenWasVisible = if screen ~= nil then screen.Visible else nil
	if screen ~= nil then
		screen.Visible = false
	end
	root.Visible = true
	gui:SetAttribute(GamemodesMinimal.ShowsSearchAttribute, true)

	local m = Kit.motion()
	local self: any = {
		Design = GamemodesMinimal.Design,
		StayOpen = true,
		Selected = M.DefaultCard,
		PhoneSection = 1,
		Mode = "Desktop",
		State = nil,
		ServerNow = nil,
		Flags = {},
		Preferred = nil,
		Coins = 0,
		Gems = 0,
		Level = 1,
		Action = nil,
		ActionKey = "",
		Entrances = 0,
		Prepared = false,
		LastClick = { Card = "", At = -math.huge },
		LastRefused = nil,
		NoteToneShown = nil,
		Kind = "Keyboard",
		Toasts = {},
		Pressed = {},
	}
	local conns: { any } = {}
	local wires: { any } = {}

	-- the scrim (K1: with the content) and the blur
	local scrimA = m:val(1)
	local blur = Kit.blur(m)
	local scrimDrawn: number? = nil -- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the scrim's alpha written last
	m:each(function()
		if scrimA.V ~= scrimDrawn then
			scrimDrawn = scrimA.V
			r.Scrim.BackgroundTransparency = 1 - (1 - Style.ScrimTransparency) * scrimA.V
		end
	end)

	-- layout first (Kit.fit calls onMode), so every fx below starts from the mode's positions
	local fitter: any = nil
	local function applyMode(mode: string)
		self.Mode = mode
		GamemodesMinimal.layout(r, mode)
	end
	fitter = Kit.fit(root, r.Canvas, function(mode: string)
		if self._ready then
			self:SetMode(mode)
		else
			applyMode(mode)
		end
	end)

	-- groups (K1 stagger order) — reveals first, so the fx below write after them each frame
	local groups = {
		reveal(m, r.Shell.Top, -8),
		reveal(m, r.Shell.Divider, 0),
		reveal(m, r.List, 16),
		reveal(m, r.Panel, 16),
		reveal(m, r.Body, 16),
		reveal(m, r.Act, 16),
		reveal(m, r.Shell.Foot, 8),
	}
	local bodyReveal, actReveal = groups[5], groups[6]

	-- rows
	local cards: { [string]: any } = {}
	for _, mode in M.Modes do
		local row = r.Row[mode.Card]
		cards[mode.Card] = Kit.fxCard(m, row)
	end
	local playFx = Kit.fxButton(m, r.Play)
	local cancelFx = Kit.fxButton(m, r.Cancel)
	local backFx = Kit.fxButton(m, r.Shell.Back)
	local noteText = need(r.Note, "Text") :: TextLabel
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the parts the frame step touches, found once (layout above
	-- already needed each of them; Play's label and icon on first use, as before) instead of ~14 path look-ups a frame,
	-- and the values written last: this binder is the only writer of these Text / Visible / Image / TextColor3 (layout
	-- only places the parts, UiFx and the kit's fx never write them)
	local noteDot = need(r.Note, "Dot") :: GuiObject
	local noteIcon = need(r.Note, "Icon") :: GuiObject
	local blockLabel = need(r.Block, "Text") :: TextLabel
	local foundMap = need(r.Found, "Map") :: TextLabel
	local playLabel: TextLabel? = nil
	local playIcon: ImageLabel? = nil
	local playIconName: string? = nil
	local statusParts: { [string]: any } = {}
	for _, mode in M.Modes do
		local status = need(r.Row[mode.Card], "Status") :: GuiObject
		statusParts[mode.Card] = { Status = status, Dot = need(status, "Dot"), Check = need(status, "Check"), Clock = need(status, "Clock") }
	end
	local written: { [Instance]: { [string]: any } } = {}
	local function put(inst: Instance, prop: string, value: any)
		local last = written[inst]
		if last == nil then
			last = {}
			written[inst] = last
		end
		if last[prop] ~= value then
			last[prop] = value;
			(inst :: any)[prop] = value
		end
	end
	local tabsFx = Kit.fxTabs(m, r.Tabs, function(i: number)
		self:ShowSection(i)
	end)
	local toastFx = Kit.fxToast(m, r.Toast)
	Kit.fxSpinner(m, need(r.Block, "Spinner")) -- the one loop (while the search block shows)

	-- ---------------------------------------------------------------- body (the selected mode in words)

	local function fillBody(card: string)
		local mode = Model.minimalMode(card) or Model.minimalMode(M.DefaultCard)
		local sec = M.Sections[mode.Section]
		Kit.setText(r.BodySection, if mode.Section == 3 then sec.Label .. " \u{00B7} SEASON 1" else sec.Label)
		Kit.setText(r.BodyTitle, mode.Name)
		Kit.setText(r.BodyRule, mode.Rule)
		local locked = mode.Locked == true
		r.Lock.Visible = locked
		r.FactsBox.Visible = not locked
		r.StepsBox.Visible = not locked and self.Mode ~= "Phone" and sec.Steps ~= nil
		if not locked then
			local fill = nil
			pcall(function()
				local qc = require(ReplicatedStorage.Shared.Config.QueueConfig) :: any
				fill = qc.Matchmaking and qc.Matchmaking.CompetitiveFill
			end)
			local facts = Model.minimalFacts(card, fill)
			for i, f in r.Facts do
				local fact = facts[i]
				Kit.setText(need(f, "Key"), if fact then fact[1] else "")
				Kit.setText(need(f, "Value"), if fact then (if self.Mode == "Phone" then fact[3] else fact[2]) else "")
			end
			if sec.Steps then
				for i, s in r.Steps do
					Kit.setText(need(s, "A"), sec.Steps[i][1])
					Kit.setText(need(s, "B"), sec.Steps[i][2])
				end
			end
		else
			local line, frac = Model.levelLine(self.Level)
			Kit.setText(need(r.Lock, "Sub"), line)
			local barW = (r.Lock:GetAttribute("BarW") :: number?) or 600
			Kit.place(need(r.Lock, "Bar.Fill"), 0, 0, math.max(8, barW * math.clamp(frac, 0, 1)), 8)
		end
	end

	-- ---------------------------------------------------------------- the action area (Model.actionState)

	local function blockText(a: any): string
		if self.Mode == "Phone" and a.Clock ~= nil then
			return (if a.Key == "AddingBots" then "Adding bots" else "Searching") .. " \u{00B7} " .. a.Clock
		end
		return a.Block or ""
	end

	local function renderAction(fade: boolean)
		local a = Model.actionState(self.Selected, self.State, self.ServerNow, self.Flags)
		self.Action = a
		local key = a.Key .. "|" .. a.Card .. "|" .. tostring(a.SearchCard) .. "|" .. tostring(a.Primary) .. "|" .. tostring(a.PrimaryKind)
		local changed = key ~= self.ActionKey
		self.ActionKey = key
		-- note
		local tone = a.NoteTone
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the parts found at bind; each write only on change
		put(noteText, "Text", a.Note)
		put(r.Note, "Visible", self.Mode ~= "Phone" or tone ~= "Quiet") -- (phones: only a line that matters: a refusal, a switch, ...)
		put(noteDot, "Visible", a.NoteDot)
		put(noteIcon, "Visible", tone == "Danger")
		local nx = if a.NoteDot then 16 elseif tone == "Danger" then 26 else 0
		if changed then
			local iw = Kit.size(r.Note) -- (read only for the re-place)
			Kit.place(noteText, nx, 0, iw - nx, 24)
		end
		if tone ~= self.NoteToneShown then
			-- (only on a change: K9's red flash on the note belongs to the deny until it ends)
			self.NoteToneShown = tone
			noteText.TextColor3 = if tone == "Danger" then C.Danger elseif tone == "Plain" then C.T2 else C.T3
		end
		-- slot: Play / block / found
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) writes only on change; Play's label and icon found once
		put(r.Play, "Visible", a.Primary ~= nil)
		put(r.Block, "Visible", a.Block ~= nil and not a.Found)
		put(r.Found, "Visible", a.Found)
		if a.Primary ~= nil then
			local label = playLabel or (need(r.Play, "Row.Label") :: TextLabel)
			playLabel = label
			put(label, "Text", a.Primary)
			local icon = playIcon or (need(r.Play, "Row.Icon") :: ImageLabel)
			playIcon = icon
			local iconName = a.PrimaryIcon or "play"
			put(icon, "Image", (Kit.Icons :: any)[iconName] or "")
			if iconName ~= playIconName then
				playIconName = iconName
				icon:SetAttribute("Icon", iconName)
			end
			if playFx.Kind ~= a.PrimaryKind then
				playFx:SetKind(a.PrimaryKind)
				r.Play.BorderSizePixel = 0
				local stroke = r.Play:FindFirstChild("DisabledLine") :: UIStroke?
				if a.PrimaryKind == "Disabled" and stroke == nil then
					local s = Kit.stroke(r.Play, "Line", Style.Line2Transparency, 1)
					s.Name = "DisabledLine"
					Kit.mark(s)
				elseif a.PrimaryKind ~= "Disabled" and stroke ~= nil then
					stroke:Destroy()
				end
			end
		end
		if a.Block ~= nil then
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the parts found at bind; writes only on change
			put(blockLabel, "Text", blockText(a))
			put(r.Cancel, "Visible", a.Cancel)
		end
		if a.Found then
			put(foundMap, "Text", if self.Mode == "Phone" then "" else (a.Map or ""))
		end
		if changed and fade then
			actReveal:Swap(1, K.K6.Select)
		end
		-- a new refusal: K9 on Play (the line turns red with it)
		if a.Key == "Refused" and self.LastRefused ~= a.Note then
			self.LastRefused = a.Note
			playFx:Deny(nil)
		elseif a.Key ~= "Refused" then
			self.LastRefused = nil
		end
		if changed then
			self:RefreshHints()
		end
	end

	local function renderRows()
		local a = self.Action
		local searched = if a ~= nil then a.SearchCard else nil
		local found = a ~= nil and (a.Key == "Found" or a.Key == "Busy")
		local clock = nil
		if searched ~= nil and not found then
			local s = self.State
			local started = if type(s) == "table" then s.StartedAt else nil
			if type(started) == "number" and type(self.ServerNow) == "number" then
				clock = Model.elapsed(self.ServerNow - started)
			else
				clock = "0:00"
			end
			if type(s) == "table" and s.State == "Starting" then
				clock = "Starting"
			end
		end
		for _, mode in M.Modes do
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the row's status parts found at bind; writes only on change
			local parts = statusParts[mode.Card]
			local on = mode.Card == searched
			put(parts.Status, "Visible", on)
			if on then
				put(parts.Dot, "Visible", not found)
				put(parts.Check, "Visible", found)
				put(parts.Clock, "Text", if found then "Found" else (clock or "0:00"))
				put(parts.Clock, "TextColor3", if found then C.Accent else C.T1)
			end
		end
	end

	-- ---------------------------------------------------------------- selection

	local function rowsInGraph(): { string }
		local list = {}
		for _, card in Model.minimalOrder() do
			local mode = Model.minimalMode(card)
			if self.Mode ~= "Phone" or mode.Section == self.PhoneSection then
				table.insert(list, card)
			end
		end
		return list
	end

	local function linkRows()
		local list = rowsInGraph()
		for _, mode in M.Modes do
			local row = r.Row[mode.Card] :: any
			row.Visible = self.Mode ~= "Phone" or mode.Section == self.PhoneSection
			row.NextSelectionLeft = row
			row.NextSelectionRight = row
		end
		for i, card in list do
			local row = r.Row[card] :: any
			row.NextSelectionUp = r.Row[list[math.max(1, i - 1)]]
			row.NextSelectionDown = r.Row[list[math.min(#list, i + 1)]]
		end
	end

	function self.ShowSection(_: any, i: number)
		if self.PhoneSection == i then
			return
		end
		self.PhoneSection = i
		linkRows()
		if self.Mode == "Phone" then
			local mode = Model.minimalMode(self.Selected)
			if mode == nil or mode.Section ~= i then
				-- the first row of the section the player switched to
				for _, card in Model.minimalOrder() do
					if Model.minimalMode(card).Section == i then
						self:Select(card)
						break
					end
				end
			end
		end
	end

	function self.Select(_: any, card: string, opts: { [string]: any }?)
		local mode = Model.minimalMode(card)
		if mode == nil then
			return false
		end
		local prev = self.Selected
		local o = opts or {}
		if prev ~= card or o.Force then
			if cards[prev] then
				cards[prev]:Select(false)
			end
			cards[card]:Select(true)
			self.Selected = card
			fillBody(card)
			if o.Fade ~= false and prev ~= card then
				local order = Model.minimalOrder()
				local dir = (table.find(order, card) or 0) - (table.find(order, prev) or 0)
				bodyReveal:Swap(if dir < 0 then -1 else 1)
			end
			renderAction(o.Fade ~= false and prev ~= card)
		else
			cards[card]:Select(true)
		end
		if mode.Section ~= self.PhoneSection then
			self.PhoneSection = mode.Section
			tabsFx:Set(mode.Section, true)
			linkRows()
		end
		if o.Focus then
			Kit.select(r.Row[card])
		end
		return true
	end

	-- ---------------------------------------------------------------- actions

	local function play(): boolean
		local a = self.Action or Model.actionState(self.Selected, self.State, self.ServerNow, self.Flags)
		if a.Key == "Locked" or a.Key == "Off" or a.Key == "Busy" then
			playFx:Deny(noteText)
			return false
		end
		if a.Primary == nil then
			return false -- searching / found already
		end
		local queueId = Model.queueOf(self.Selected)
		if queueId == nil then
			playFx:Deny(noteText)
			return false
		end
		playFx:Press()
		table.insert(self.Pressed, "Play " .. queueId)
		local ok, result = pcall(actions.Queue, r.Row[self.Selected], queueId)
		return ok and result ~= false
	end
	self._play = play

	-- a search that can still be cancelled runs (its own row selected: the block's Cancel; another row: Switch)
	local function canCancel(a: any): boolean
		return a ~= nil and (a.Cancel == true or a.Key == "Switch")
	end

	local function cancel(): boolean
		local a = self.Action
		if not canCancel(a) then
			return false
		end
		cancelFx:Press()
		table.insert(self.Pressed, "Cancel")
		local fn = actions.Cancel
		if fn == nil then
			return false
		end
		local ok, result = pcall(fn)
		if ok and result ~= false then
			toastFx:Show(M.Cancelled, "Ok", "close")
			table.insert(self.Toasts, M.Cancelled)
			return true
		end
		return false
	end
	self._cancel = cancel

	local function rowActivated(card: string)
		if self.Kind == "Gamepad" or Kit.inputKind() == "Gamepad" then
			self:Select(card)
			play()
			return
		end
		local last = self.LastClick
		if last.Card == card and m.T - last.At <= M.DoubleClick then
			self.LastClick = { Card = "", At = -math.huge }
			self:Select(card)
			play()
			return
		end
		self.LastClick = { Card = card, At = m.T }
		self:Select(card)
	end
	self._rowActivated = rowActivated

	for _, mode in M.Modes do
		local card = mode.Card
		local row = r.Row[card]
		table.insert(wires, Kit.wire(row, function()
			rowActivated(card)
		end, {
			OnHover = function(on: boolean)
				cards[card]:Hover(on)
			end,
			OnFocus = function(on: boolean)
				if on and (self.Kind == "Gamepad" or Kit.inputKind() == "Gamepad") then
					self:Select(card)
				end
			end,
		}))
	end
	table.insert(wires, Kit.wire(r.Play, function()
		play()
	end, { OnHover = function(on: boolean) playFx:Hover(on) end }))
	table.insert(wires, Kit.wire(r.Cancel, function()
		cancel()
	end, { OnHover = function(on: boolean) cancelFx:Hover(on) end }))
	table.insert(wires, Kit.wire(r.Shell.Back, function()
		backFx:Press()
		actions.Back()
	end, { OnHover = function(on: boolean) backFx:Hover(on) end }))
	for i = 1, #M.Sections do
		local tab = need(r.Tabs, "Tab_" .. i)
		table.insert(wires, Kit.wire(tab, function()
			tabsFx:Set(i)
		end))
	end

	-- ---------------------------------------------------------------- hints (keyboard / gamepad; none on touch or phone)

	function self.RefreshHints(_: any)
		local kind = self.Kind
		if self.Mode == "Phone" or kind == "Touch" then
			Kit.setHints(r.Shell, {}, "Touch")
			return
		end
		local searching = canCancel(self.Action)
		-- (2026-10-30, live playtest) Enter / A says what the button does: "Switch" while it reads "Switch to ...", and
		-- no hint when Enter does nothing (your own search's block, a match found, Locked / Off / Busy)
		local a = self.Action
		local list = {}
		if a == nil or (a.Primary ~= nil and a.PrimaryKind ~= "Disabled") then
			table.insert(list, { Keys = { "Enter" }, Pad = { "A" }, Label = if a ~= nil and a.Key == "Switch" then "Switch" else "Play" })
		end
		if searching then
			table.insert(list, { Keys = { "C" }, Pad = { "X" }, Label = "Cancel search" })
		end
		table.insert(list, { Keys = { "Q", "E" }, Pad = { "LB", "RB" }, Label = "Section" })
		table.insert(list, { Keys = { "Backspace" }, Pad = { "B" }, Label = "Back" })
		Kit.setHints(r.Shell, list, kind)
		r.Shell.Foot:SetAttribute("Searching", searching)
	end

	self.Kind = Kit.inputKind()
	if RunService:IsRunning() then
		table.insert(conns, Kit.onInputKind(function(kind: string)
			self.Kind = kind
			self:RefreshHints()
		end))
	end

	-- ---------------------------------------------------------------- mode (Desktop / Phone)

	function self.SetMode(_: any, mode: string)
		applyMode(mode)
		for _, g in groups do
			g:Rebase()
		end
		playFx:Rebase()
		cancelFx:Rebase()
		backFx:Rebase()
		toastFx = Kit.fxToast(m, r.Toast) -- (its base position belongs to the layout of the mode)
		local sel = Model.minimalMode(self.Selected)
		self.PhoneSection = if sel then sel.Section else 1
		tabsFx:Set(self.PhoneSection, true)
		linkRows()
		fillBody(self.Selected)
		self.ActionKey = ""
		self.NoteToneShown = nil
		renderAction(false)
		self:RefreshHints()
	end

	-- ---------------------------------------------------------------- the controller's API

	function self.SetMatchmaking(_: any, state: any, serverNow: number?, flags: { [string]: any }?)
		self.State = if type(state) == "table" then table.clone(state) else nil
		if type(serverNow) == "number" then
			self.ServerNow = serverNow
		end
		self.Flags = if type(flags) == "table" then table.clone(flags) else {}
		renderAction(true)
		renderRows()
	end

	function self.SetProfile(_: any, coins: number?, gems: number?, level: number?)
		self.Coins = math.max(0, math.floor(tonumber(coins) or 0))
		self.Gems = math.max(0, math.floor(tonumber(gems) or 0))
		self.Level = math.max(1, math.floor(tonumber(level) or 1))
		Kit.setText(r.Shell.Coins, Kit.fmt(self.Coins))
		Kit.setText(r.Shell.Gems, Kit.fmt(self.Gems))
		if Model.minimalMode(self.Selected) and Model.minimalMode(self.Selected).Locked then
			fillBody(self.Selected)
		end
	end

	-- (device check, previews) the root's size changed: the fit scale and the mode now, without waiting for its signal
	function self.Refit(_: any)
		if fitter ~= nil then
			fitter:Refresh()
		end
	end

	function self.SetPreferred(_: any, card: string?)
		self.Preferred = if type(card) == "string" then card else nil
	end

	-- today's binder API, kept so the controller's calls stay quiet (G9 / G10 dropped the party row and version line)
	function self.SetSearching(_: any, _queueId: string?, _text: string?) end
	function self.SetRotation(_: any, _state: any, _now: number?) end
	function self.SetVersion(_: any, _text: string) end
	function self.SetHeadshot(_: any, _image: string) end

	-- the screen came up (still hidden): pick the default row, every group in its first pose
	function self.Prepare(_: any)
		self.Prepared = true
		local card = Model.minimalDefault(self.State, self.Preferred)
		self:Select(card, { Fade = false, Force = true })
		for _, g in groups do
			g:Set(false)
		end
		scrimA:set(0)
		blur:Set(false)
		self.Kind = Kit.inputKind()
		self:RefreshHints()
	end

	-- K1: the scrim + blur, then the groups 30 ms apart
	function self.PlayEntrance(_: any)
		self.Entrances += 1
		scrimA:to(1, K.K1.Scrim, "outCubic")
		Kit.open(m, groups, blur)
	end

	-- hidden: everything at rest (the next open starts from Prepare)
	function self.Reset(_: any)
		self.Prepared = false
		for _, g in groups do
			g:Set(true)
		end
		scrimA:set(1)
		blur:Set(false)
		self.LastClick = { Card = "", At = -math.huge }
		m:Step(0)
	end

	function self.Step(_: any, dt: number, serverNow: number?)
		if type(serverNow) == "number" then
			self.ServerNow = serverNow
		end
		m:Step(dt)
		renderAction(true)
		renderRows()
	end

	function self.Key(_: any, name: string): boolean
		if name == "Play" then
			return play()
		elseif name == "Cancel" then
			return cancel()
		elseif name == "Prev" or name == "Next" then
			local card = Model.sectionStep(self.Selected, if name == "Prev" then -1 else 1)
			self:Select(card, { Focus = self.Kind == "Gamepad" })
			return true
		elseif name == "Up" or name == "Down" then
			local card = Model.rowStep(self.Selected, if name == "Up" then -1 else 1, if self.Mode == "Phone" then self.PhoneSection else nil)
			self:Select(card, { Focus = self.Kind == "Gamepad" })
			return true
		end
		return false
	end

	function self.GetDefault(_: any): GuiObject
		return r.Row[self.Selected]
	end

	function self.Press(_: any, name: string): boolean
		local card = string.match(name, "^Row_(.+)$")
		if card ~= nil and r.Row[card] ~= nil then
			rowActivated(card)
			return true
		elseif name == "Play" then
			return play()
		elseif name == "Cancel" then
			return cancel()
		elseif name == "Back" or name == "BackBtn" then
			backFx:Press()
			actions.Back()
			return true
		end
		local tab = tonumber(string.match(name, "^Tab_(%d)$"))
		if tab ~= nil and tab <= #M.Sections then -- (2026-11-13, round 4, Remove Ranked) only the tabs M lists
			tabsFx:Set(tab)
			return true
		end
		return false
	end

	local function hintLabels(): { string }
		local out = {}
		for _, c in r.Shell.Foot:GetChildren() do
			if c:GetAttribute("Hint") and string.sub(c.Name, 1, 9) == "HintLabel" then
				table.insert(out, (c :: TextLabel).Text)
			end
		end
		table.sort(out)
		return out
	end

	function self.Inspect(_: any): { [string]: any }
		local a = self.Action or {}
		local rows = {}
		for _, mode in M.Modes do
			local row = r.Row[mode.Card] :: any
			local status = need(row, "Status") :: GuiObject
			rows[mode.Card] = {
				Visible = row.Visible,
				Selected = cards[mode.Card]:IsSelected(),
				Status = if status.Visible then (need(status, "Clock") :: TextLabel).Text else nil,
				Rule = (need(row, "Rule") :: GuiObject).Visible,
				QueueId = row:GetAttribute("QueueId"),
			}
		end
		local facts = {}
		for i, f in r.Facts do
			if f.Visible and r.FactsBox.Visible then
				facts[i] = { (need(f, "Key") :: TextLabel).Text, (need(f, "Value") :: TextLabel).Text }
			end
		end
		return {
			Design = "Minimal",
			Mode = self.Mode,
			Kind = self.Kind,
			Selected = self.Selected,
			PhoneSection = self.PhoneSection,
			Tabs = r.Tabs.Visible,
			Action = {
				Key = a.Key,
				Note = noteText.Text,
				NoteTone = a.NoteTone,
				Primary = if r.Play.Visible then (need(r.Play, "Row.Label") :: TextLabel).Text else nil,
				PrimaryKind = if r.Play.Visible then r.Play:GetAttribute("Kind") else nil,
				Block = if r.Block.Visible then (need(r.Block, "Text") :: TextLabel).Text else nil,
				Cancel = r.Block.Visible and r.Cancel.Visible,
				Found = r.Found.Visible,
			},
			Rows = rows,
			Body = {
				Section = r.BodySection.Text,
				Title = r.BodyTitle.Text,
				Rule = r.BodyRule.Text,
				Facts = facts,
				Steps = r.StepsBox.Visible,
				Lock = r.Lock.Visible,
				LockSub = (need(r.Lock, "Sub") :: TextLabel).Text,
			},
			Currency = { Coins = r.Shell.Coins.Text, Gems = r.Shell.Gems.Text },
			Hints = r.Shell.Foot:GetAttribute("HintKind"),
			HintLabels = hintLabels(),
			Prepared = self.Prepared,
			Entrances = self.Entrances,
			Alpha = { List = groups[3]:Alpha(), Panel = groups[4]:Alpha(), Act = groups[6]:Alpha() },
			Toasts = table.clone(self.Toasts),
			Pressed = table.clone(self.Pressed),
			ScreenHidden = screen ~= nil and not screen.Visible,
			Preferred = self.Preferred,
			Level = self.Level,
		}
	end

	function self.Destroy(_: any)
		for _, w in wires do
			pcall(function()
				w.Disconnect()
			end)
		end
		for _, c in conns do
			pcall(function()
				c:Disconnect()
			end)
		end
		for _, g in groups do
			g:Set(true)
		end
		scrimA:set(1)
		m:Step(0)
		m:Clear()
		pcall(function()
			blur:Destroy()
		end)
		pcall(function()
			fitter:Destroy()
		end)
		for _, d in root:GetDescendants() do
			if d:GetAttribute(RUN_MARK) then
				d:Destroy()
			end
		end
		root.Visible = false
		if screen ~= nil and screenWasVisible ~= nil then
			screen.Visible = screenWasVisible
		end
		gui:SetAttribute(GamemodesMinimal.ShowsSearchAttribute, nil)
	end

	-- first paint: the mode's layout is in place (fit), so select + render
	self._ready = true
	self:SetMode(self.Mode)
	self:Select(Model.minimalDefault(nil, nil), { Fade = false, Force = true })
	self:SetProfile(0, 0, 1)
	m:Step(0)
	return self
end

return table.freeze(GamemodesMinimal)

--!strict
--[[
	PassController.SoonMinimal — Shop and Pass "coming soon" (Lobby Minimal, 2026-10-29; reference/lobby_minimal/PLAN.md
	§3, decisions S1-S5 ★; build record reference/lobby_minimal/build/lead/CHANGES.md).

	One frame for both topics (S5): PassScreen.Minimal (a MinimalKit board inside the live PassScreen gui). The gui
	attribute "Topic" ("Shop" | "Pass", set by LobbyController when the hotbar opens either) picks the words:
	  Shop  "The Shop is on its way" + what's coming + "Open Loadout ->" (S4: where coins are spent today)
	  Pass  "The Pass is on its way" + what's coming + "Weekly quests are on the board during a match (Tab)." (S3)
	Phones (< 500 pt tall): the headline, one line and the action / tip; the rows drop. Gamepad: the action (Shop) or
	Back (Pass) is the default selection; B = Back. Motion: K1 on show (lobby blur + scrim come with it), K4-K6 on the
	buttons; nothing loops.

	API (PassController calls it; specs too)
	  SoonMinimal.build(gui, Kit?) -> Frame   builds gui.Minimal (the template; run once in Edit)
	  SoonMinimal.bind(gui, actions) -> Binder   actions = { Back: () -> (), Loadout: () -> (), Currency: () -> (number, number) }
	  Binder:Shown(topic?)  :Hidden()  :SetTopic(topic)  :Step(dt)  :GetDefault() -> GuiObject?  :Press(name) -> boolean
	  Binder:SetMode("Desktop" | "Phone")  :Refit()  :Inspect() -> table  :Destroy()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local SoonMinimal = {}

SoonMinimal.Topics = table.freeze({
	Shop = table.freeze({
		Title = "Shop",
		Icon = "cart",
		Headline = "The Shop is on its way",
		Line = "Weapon skins, bundles and crates will be sold here. You can already buy guns with coins in Loadout.",
		PhoneLine = "Skins, bundles and crates will be sold here.",
		Rows = { { "gun", "Weapon skins and bundles" }, { "crate", "Crates" }, { "sparkle", "Gems and coin packs" } },
	}),
	Pass = table.freeze({
		Title = "Pass",
		Icon = "ticket",
		Headline = "The Pass is on its way",
		Line = "Play matches to level up a season of rewards: skins, titles and crates.",
		PhoneLine = "Play matches to earn rewards each season.",
		Rows = { { "trophy", "Level up by playing matches" }, { "gift", "Free rewards every few levels" }, { "refresh", "A new season, new rewards" } },
	}),
})

local function kitModule(): any
	local client = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local here = script:FindFirstAncestor("Client")
	local root = here or (client and client:FindFirstChild("Client"))
	local ui = root and root:FindFirstChild("UI")
	return require((ui :: Instance):FindFirstChild("MinimalKit") :: ModuleScript)
end

local W, BLOCK_Y = 720, 70

-- the template (Edit, once): gui.Minimal > Scrim + Canvas > Shell + Content > Soon (+ Action, Tip)
function SoonMinimal.build(gui: Instance, kit: any?): Frame
	local Kit = kit or kitModule()
	assert(gui:FindFirstChild("Minimal") == nil, "SoonMinimal.build: the gui already has a Minimal frame")
	local s = Kit.screen(gui)
	s.Root:SetAttribute("Version", "SoonMinimal")
	local shell = Kit.shell(s.Canvas, {
		Title = "Shop",
		Hints = { { Keys = { "Backspace" }, Pad = { "B" }, Label = "Back" }, { Keys = { "Enter" }, Pad = { "A" }, Label = "Select" } },
	})
	local t = SoonMinimal.Topics.Shop
	local soon = Kit.comingSoon(shell.Content, { Name = "Soon", Icon = t.Icon, Title = t.Headline, Line = t.Line, Rows = t.Rows, X = (1792 - W) / 2, Y = BLOCK_Y, W = W })
	local bottom = soon:GetAttribute("ContentBottom") :: number
	Kit.button(soon, { Name = "Action", Kind = "Secondary", Text = "Open Loadout", IconRight = "arrow", X = (W - 196) / 2, Y = bottom + 32, W = 196, H = 48 })
	Kit.text(soon, { Name = "Tip", Text = "Weekly quests are on the board during a match (Tab).", Role = "Small", Color = "T2", AlignX = "Center", X = 0, Y = bottom + 28, W = W, H = 24 })
	for _, d in s.Root:GetDescendants() do
		if d:IsA("GuiObject") then
			assert(d.AnchorPoint == Vector2.new(0.5, 0.5), "anchor off: " .. d:GetFullName())
		end
	end
	return s.Root
end

-- ------------------------------------------------------------------ binder

export type Actions = { Back: () -> (), Loadout: () -> (), Currency: (() -> (number, number))? }

function SoonMinimal.bind(gui: ScreenGui, actions: Actions): any
	local Kit = kitModule()
	local root = gui:FindFirstChild("Minimal") :: Frame
	assert(root ~= nil, "SoonMinimal.bind: no Minimal frame in " .. gui.Name)
	local canvas = root:FindFirstChild("Canvas") :: Frame
	local shellRoot = canvas:FindFirstChild("Shell") :: Frame
	local top = shellRoot:FindFirstChild("Top") :: Frame
	local shell = {
		Root = shellRoot,
		Top = top,
		Back = top:FindFirstChild("Back") :: TextButton,
		Title = top:FindFirstChild("Title") :: TextLabel,
		Tabs = nil,
		Currency = top:FindFirstChild("Currency") :: Frame,
		Coins = ((top:FindFirstChild("Currency") :: Instance):FindFirstChild("Coins") :: Instance):FindFirstChild("Amount") :: TextLabel,
		Gems = ((top:FindFirstChild("Currency") :: Instance):FindFirstChild("Gems") :: Instance):FindFirstChild("Amount") :: TextLabel,
		Divider = shellRoot:FindFirstChild("Divider") :: Frame,
		Content = shellRoot:FindFirstChild("Content") :: Frame,
		Foot = shellRoot:FindFirstChild("Foot") :: Frame,
		Mode = "Desktop",
	}
	local soon = shell.Content:FindFirstChild("Soon") :: Frame
	local badge = soon:FindFirstChild("Badge") :: Frame
	local label = soon:FindFirstChild("Label") :: TextLabel
	local headline = soon:FindFirstChild("Headline") :: TextLabel
	local line = soon:FindFirstChild("Line") :: TextLabel
	local rows = soon:FindFirstChild("Rows") :: Frame
	local action = soon:FindFirstChild("Action") :: TextButton
	local tip = soon:FindFirstChild("Tip") :: TextLabel
	local legacy = gui:FindFirstChild("Screen")

	local m = Kit.motion()
	local blur = Kit.blur(m)
	local self: any = { Topic = "Shop", Mode = "Desktop", Presses = {}, Opened = 0 }
	local wires = {}
	local groups: { any } = {}
	local actionFx = Kit.fxButton(m, action)
	local backFx = Kit.fxButton(m, shell.Back)

	if legacy and legacy:IsA("GuiObject") then
		legacy.Visible = false
	end
	root.Visible = true

	local function press(name: string)
		table.insert(self.Presses, name)
		if name == "Back" then
			backFx:Press()
			actions.Back()
		elseif name == "Action" then
			actionFx:Press()
			actions.Loadout()
		end
	end
	table.insert(wires, Kit.wire(shell.Back, function() press("Back") end, {
		Sound = "UiBack",
		OnHover = function(on: boolean) backFx:Hover(on) end,
		OnFocus = function(on: boolean) backFx:Focus(on) end,
	}))
	table.insert(wires, Kit.wire(action, function() press("Action") end, {
		OnHover = function(on: boolean) actionFx:Hover(on) end,
		OnFocus = function(on: boolean) actionFx:Focus(on) end,
	}))

	local function hints(kind: string)
		local list = { { Keys = { "Backspace" }, Pad = { "B" }, Label = "Back" } }
		if self.Topic == "Shop" then
			table.insert(list, { Keys = { "Enter" }, Pad = { "A" }, Label = "Open Loadout" })
		end
		Kit.setHints(shell, list, kind)
	end

	-- desktop / phone layout of the block (the shell re-places itself)
	local function layout(mode: string)
		Kit.layoutShell(shell, mode)
		local phone = mode == "Phone"
		local cw = Kit.size(shell.Content)
		local w = if phone then 620 else W
		local t = (SoonMinimal.Topics :: any)[self.Topic]
		local lineText = if phone then t.PhoneLine else t.Line
		local lineH = if phone or #lineText <= 70 then 26 else 52
		local y = 0
		local parts = {}
		local function at(obj: Instance, x: number, yy: number, ww: number, hh: number)
			parts[obj] = { x, yy, ww, hh }
		end
		at(badge, (w - 96) / 2, y, 96, 96)
		y += 96 + (if phone then 18 else 28)
		at(label, 0, y, w, 18)
		y += 18 + 10
		at(headline, 0, y, w, 52)
		y += 52 + 12
		at(line, (w - 560) / 2, y, 560, lineH)
		y += lineH
		rows.Visible = not phone
		rows:SetAttribute("LayoutHidden", phone)
		label.TextSize = if phone then 15 else 13
		if not phone then
			y += 32
			at(rows, (w - 460) / 2, y, 460, 3 * 68 - 12)
			y += 3 * 68 - 12
		end
		at(action, (w - 220) / 2, y + (if phone then 20 else 32), 220, if phone then 56 else 48)
		at(tip, 0, y + (if phone then 18 else 28), w, 24)
		local h = y + 100
		Kit.place(soon, (cw - w) / 2, if phone then 8 else BLOCK_Y, w, h)
		for obj, b in parts do
			Kit.place(obj, b[1], b[2], b[3], b[4])
		end
		line.Text = lineText
		actionFx:Rebase()
		backFx:Rebase()
		for _, g in groups do
			g:Rebase()
		end
		self.Mode = mode
	end

	function self.SetTopic(_: any, topic: string?)
		local name = if topic == "Pass" then "Pass" else "Shop"
		self.Topic = name
		local t = (SoonMinimal.Topics :: any)[name]
		shell.Title.Text = t.Title
		headline.Text = t.Headline
		local icon = badge:FindFirstChild("Icon") :: ImageLabel
		icon.Image = (Kit.Icons :: any)[t.Icon] or ""
		for i, r in t.Rows do
			local row = rows:FindFirstChild("Row_" .. i)
			if row then
				((row :: Instance):FindFirstChild("Icon") :: ImageLabel).Image = (Kit.Icons :: any)[r[1]] or ""
				((row :: Instance):FindFirstChild("Text") :: TextLabel).Text = r[2]
			end
		end
		action.Visible = name == "Shop"
		tip.Visible = name == "Pass"
		action:SetAttribute("LayoutHidden", name ~= "Shop")
		tip:SetAttribute("LayoutHidden", name ~= "Pass")
		tip.Text = if Kit.inputKind() == "Keyboard" then "Weekly quests are on the board during a match (Tab)." else "Weekly quests are on the board during a match."
		layout(self.Mode)
		hints(Kit.inputKind())
	end

	local fitter = Kit.fit(root, canvas, function(mode: string)
		layout(mode)
	end)
	table.insert(wires, { Disconnect = function() fitter:Destroy() end })
	local inputConn = Kit.onInputKind(function(kind: string)
		hints(kind)
		self:SetTopic(self.Topic)
	end)
	table.insert(wires, { Disconnect = function() inputConn:Disconnect() end })

	table.insert(groups, Kit.reveal(m, root:FindFirstChild("Scrim") :: Frame, { Rise = 0 }))
	for _, g in { shell.Top, shell.Divider, shell.Foot, badge, label, headline, line, rows, action, tip } do
		table.insert(groups, Kit.reveal(m, g))
	end
	for _, g in groups do
		g:Set(false)
	end

	local function currency()
		local coins, gems = 0, 0
		if actions.Currency then
			local ok, c, g = pcall(actions.Currency)
			if ok then
				coins, gems = c or 0, g or 0
			end
		end
		Kit.setText(shell.Coins, Kit.fmt(coins))
		Kit.setText(shell.Gems, Kit.fmt(gems))
	end

	function self.Shown(_: any, topic: string?)
		self.Shown_ = true
		self.Opened += 1
		self:SetTopic(topic or gui:GetAttribute("Topic") or self.Topic)
		currency()
		for _, g in groups do
			g:Set(false)
		end
		-- the hidden part of the topic stays hidden through the reveal
		Kit.open(m, groups, blur)
	end
	function self.Hidden(_: any)
		self.Shown_ = false
		blur:Close()
		for _, g in groups do
			g:Set(false)
		end
	end
	function self.Step(_: any, dt: number)
		m:Step(dt)
	end
	function self.GetDefault(_: any): GuiObject?
		return if self.Topic == "Shop" and action.Visible then action else shell.Back
	end
	function self.Press(_: any, name: string): boolean
		if name == "Action" and self.Topic ~= "Shop" then
			return false
		end
		if name ~= "Back" and name ~= "Action" then
			return false
		end
		press(name)
		return true
	end
	function self.SetMode(_: any, mode: string)
		layout(mode)
	end
	-- re-measure the screen (the Fit UIScale + desktop / phone); AbsoluteSize signals don't fire in Edit
	function self.Refit(_: any)
		fitter:Refresh()
	end
	function self.Inspect(_: any): { [string]: any }
		return {
			Design = "SoonMinimal",
			Topic = self.Topic,
			Mode = self.Mode,
			Shown = self.Shown_ == true,
			Opened = self.Opened,
			Title = shell.Title.Text,
			Headline = headline.Text,
			Line = line.Text,
			Rows = rows.Visible,
			Action = action.Visible,
			Tip = if tip.Visible then tip.Text else nil,
			Coins = shell.Coins.Text,
			Blur = blur:Value(),
			Presses = table.clone(self.Presses),
			LegacyHidden = legacy == nil or (legacy :: any).Visible == false,
		}
	end
	function self.Destroy(_: any)
		for _, w in wires do
			pcall(function()
				w.Disconnect()
			end)
		end
		m:Clear()
		blur:Destroy()
		if legacy and legacy:IsA("GuiObject") then
			legacy.Visible = true
		end
	end

	self:SetTopic(gui:GetAttribute("Topic") :: string? or "Shop")
	return self
end

return table.freeze(SoonMinimal)

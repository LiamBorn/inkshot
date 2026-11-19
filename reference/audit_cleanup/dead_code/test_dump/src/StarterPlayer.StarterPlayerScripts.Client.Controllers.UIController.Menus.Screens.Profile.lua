--!strict
--[[
	Profile — level, XP bar, coins and lifetime stats from the ProfileView (PlayerDataSync), the
	last match's rewards with the XP breakdown from ProgressionService (RewardGranted: Win / Draw /
	Match, Turf, Splats) and the recent matches: ProfileView.RecentMatches (saved across sessions,
	Chat 27B) merged with this session's matches (ProfileModel.history).
]]

local Catalog = require(script.Parent.Parent.Parent.Catalog)
local Create = require(script.Parent.Parent.Parent.UI.Create)
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Parent.Kit)
local LoadoutModel = require(script.Parent.Parent.Model.LoadoutModel)
local MenuIcons = require(script.Parent.Parent.MenuIcons)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local MenuTypes = require(script.Parent.Parent.MenuTypes)
local ProfileModel = require(script.Parent.Parent.Model.ProfileModel)

type App = MenuTypes.App

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font

local RESULT_TEXT: { [string]: string } =
	{ Win = "VICTORY", Loss = "DEFEAT", Draw = "DRAW", Played = "PLAYED", NoContest = "NO CONTEST", Quit = "QUIT" }
local RESULT_COLOR: { [string]: Color3 } = {
	Win = MenuTheme.Color.Accent,
	Loss = MenuTheme.Color.Accent2,
	Draw = MenuTheme.Color.Gold,
	Played = MenuTheme.Color.Muted,
	NoContest = MenuTheme.Color.Muted,
	Quit = MenuTheme.Color.Danger,
}

export type Profile = MenuTypes.Screen & {
	_app: App,
	_header: Common.Header,
	_left: Frame,
	_right: Frame,
	_refs: { [string]: Instance },
	_statLabels: { [string]: TextLabel },
	_historyRows: { Frame },
	_focus: Kit.Button,
	_hints: Common.HintRow,
	_connections: { any },
}

local Profile = {}

local function label(refs: { [string]: Instance }, key: string): TextLabel
	return refs[key] :: TextLabel
end

-- "Turf War  ·  Tidewater Plaza  ·  5 min ago"
local function describe(row: ProfileModel.HistoryRow, now: number): string
	local text = string.format("%s  ·  %s", Catalog.modeName(row.ModeId), Catalog.mapName(row.MapId))
	local ago = ProfileModel.ago(row.EndedAt, now)
	return if ago ~= "" then text .. "  ·  " .. ago else text
end

local function refresh(self: Profile)
	local app = self._app
	local refs = self._refs
	local card = ProfileModel.card(app.Profile)
	label(refs, "Name").Text = app.DisplayName
	label(refs, "Level").Text = card.LevelText
	label(refs, "XpText").Text = card.XpText
	label(refs, "Coins").Text = card.Currency
	Kit.setBar(refs.XpFill :: Frame, card.XpFraction)
	for _, stat in card.Stats do
		local statLabel: TextLabel? = self._statLabels[stat.Id]
		if statLabel ~= nil then
			statLabel.Text = stat.Value
		end
	end
	local nextUnlock = if app.Profile ~= nil then LoadoutModel.nextUnlock(app.Profile :: any) else nil
	local nextText = ""
	if nextUnlock ~= nil then
		nextText = string.format("Next weapon: %s at level %d", nextUnlock.DisplayName, nextUnlock.UnlockLevel)
	elseif app.Profile ~= nil then
		nextText = "Every weapon unlocked!"
	end
	label(refs, "Next").Text = nextText

	-- Last match: the newest of the saved history (ProfileView.RecentMatches) and this session.
	local now = ProfileModel.now() -- (2026-10-12, live audit) the server clock, not the player's PC clock
	local rows = ProfileModel.history(app.Profile, app.History :: any, #self._historyRows + 1)
	local last = rows[1]
	-- The session's reward lines belong to the newest match only when it is from this session.
	local reward = if last == nil or last.Session then ProfileModel.reward(app.LastReward) else nil
	local title = label(refs, "LastTitle")
	local where = label(refs, "LastWhere")
	if last == nil and reward == nil then
		title.Text = "NO MATCH YET"
		title.TextColor3 = COLOR.Muted
		where.Text = "Play a match to see your rewards here."
	else
		local result = if last ~= nil then last.Result else "Played"
		title.Text = RESULT_TEXT[result] or "PLAYED"
		title.TextColor3 = RESULT_COLOR[result] or COLOR.White
		where.Text = if last ~= nil then describe(last, now) else ""
	end
	local lastXp = if reward ~= nil then reward.Xp elseif last ~= nil and last.Xp ~= nil then "+" .. ProfileModel.thousands(last.Xp) .. " XP" else ""
	label(refs, "LastXp").Text = lastXp
	label(refs, "LevelUp").Visible = reward ~= nil and reward.LeveledUp
	local lines = {}
	if reward ~= nil then
		for _, line in reward.Lines do
			table.insert(lines, string.format('<font color="#%s">%s</font> %s', COLOR.Muted:ToHex(), line.Label, line.Amount))
		end
		table.insert(lines, string.format('<font color="#%s">COINS</font> %s', COLOR.Muted:ToHex(), reward.Currency))
	elseif last ~= nil and last.Saved then
		local function stat(name: string, value: number?)
			if value ~= nil then
				table.insert(lines, string.format('<font color="#%s">%s</font> %s', COLOR.Muted:ToHex(), name, ProfileModel.thousands(value)))
			end
		end
		stat("TURF", last.Turf)
		stat("SPLATS", last.Kills)
		stat("SPLATTED", last.Deaths)
	end
	label(refs, "LastLines").Text = table.concat(lines, "    ")

	-- Recent matches (saved in the profile, plus this session's unsaved ones).
	for index, row in self._historyRows do
		local match = rows[index + 1]
		row.Visible = match ~= nil
		if match ~= nil then
			local result = row:FindFirstChild("Result") :: TextLabel
			result.Text = RESULT_TEXT[match.Result] or "PLAYED"
			result.TextColor3 = RESULT_COLOR[match.Result] or COLOR.White
			local rowWhere = row:FindFirstChild("Where") :: TextLabel
			rowWhere.Text = describe(match, now)
			local rowXp = row:FindFirstChild("Xp") :: TextLabel
			rowXp.Text = if match.Xp ~= nil then "+" .. ProfileModel.thousands(match.Xp) .. " XP" else ""
		end
	end
	label(refs, "SessionTitle").Visible = rows[2] ~= nil
end

function Profile.new(app: App, parent: Frame): Profile
	local root = Create.frame({ Name = "Profile", Size = UDim2.fromScale(1, 1), Visible = false, Parent = parent })
	local header = Common.header(app, root, "PROFILE")
	local refs: { [string]: Instance } = {}

	local left = Kit.panel({ Name = "PlayerCard", Size = UDim2.fromOffset(700, 560), Parent = root })
	local avatar = Create.circle(150, COLOR.Accent2, { Position = UDim2.fromOffset(110, 110), Parent = left })
	Create.stroke(5, COLOR.Outline, 0).Parent = avatar
	MenuIcons.create(avatar, "Squid", COLOR.White, COLOR.Accent2, { Size = UDim2.fromOffset(96, 96) })
	refs.Name = Kit.display({
		Name = "PlayerName",
		Position = UDim2.fromOffset(210, 50),
		Size = UDim2.fromOffset(470, 56),
		TextSize = 48,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = left,
	})
	local badge = Create.box(COLOR.White, { Position = UDim2.fromOffset(210, 116), Size = UDim2.fromOffset(150, 70), Parent = left })
	Create.corner(18).Parent = badge
	Create.stroke(4, COLOR.Outline, 0).Parent = badge
	Create.label({
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.fromOffset(44, 70),
		FontFace = FONT.BodyHeavy,
		TextSize = 24,
		TextColor3 = COLOR.Ink,
		Text = "LV",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = badge,
	})
	refs.Level = Create.label({
		Name = "Level",
		Position = UDim2.fromOffset(56, 0),
		Size = UDim2.fromOffset(84, 70),
		FontFace = FONT.Display,
		TextSize = 54,
		TextColor3 = COLOR.Ink,
		Parent = badge,
	})
	local coinBox = Create.frame({ Position = UDim2.fromOffset(384, 124), Size = UDim2.fromOffset(290, 56), Parent = left })
	MenuIcons.create(coinBox, "Coin", COLOR.Gold, COLOR.Ink, { AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(0, 6), Size = UDim2.fromOffset(44, 44) })
	refs.Coins = Kit.display({ Name = "Coins", Position = UDim2.fromOffset(56, 0), Size = UDim2.fromOffset(230, 56), TextSize = 42, TextXAlignment = Enum.TextXAlignment.Left, Parent = coinBox })
	local _track, fill = Kit.bar(left, { Name = "XpBar", Position = UDim2.fromOffset(40, 240), Size = UDim2.fromOffset(620, 32) }, COLOR.Accent)
	refs.XpFill = fill
	refs.XpText = Create.label({
		Name = "XpText",
		Position = UDim2.fromOffset(40, 280),
		Size = UDim2.fromOffset(620, 30),
		FontFace = FONT.BodyHeavy,
		TextSize = 22,
		TextColor3 = COLOR.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = left,
	})
	refs.Next = Kit.body({
		Name = "NextUnlock",
		Position = UDim2.fromOffset(40, 318),
		Size = UDim2.fromOffset(620, 30),
		TextSize = 22,
		TextColor3 = COLOR.Accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = left,
	})
	local statLabels: { [string]: TextLabel } = {}
	local statIds = { { "Matches", "MATCHES" }, { "Wins", "WINS" }, { "WinRate", "WIN RATE" }, { "Turf", "TURF INKED" }, { "Kills", "SPLATS" }, { "Deaths", "SPLATTED" }, { "Ratio", "SPLAT RATIO" } }
	local statGrid = Create.frame({ Position = UDim2.fromOffset(40, 370), Size = UDim2.fromOffset(620, 170), Parent = left })
	Create.new("UIGridLayout", { CellSize = UDim2.fromOffset(146, 80), CellPadding = UDim2.fromOffset(12, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = statGrid })
	for index, pair in statIds do
		local box = Create.box(COLOR.InkSoft, { LayoutOrder = index, Parent = statGrid })
		Create.corner(14).Parent = box
		statLabels[pair[1]] = Kit.display({ Name = pair[1], Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 40), TextSize = 32, Parent = box })
		Create.label({
			Position = UDim2.fromOffset(0, 48),
			Size = UDim2.new(1, 0, 0, 24),
			FontFace = FONT.BodyHeavy,
			TextSize = 15,
			TextColor3 = COLOR.Muted,
			Text = pair[2],
			Parent = box,
		})
	end

	local right = Kit.panel({ Name = "LastMatch", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(640, 560), Parent = root })
	Create.label({
		Position = UDim2.fromOffset(30, 24),
		Size = UDim2.fromOffset(580, 26),
		FontFace = FONT.BodyHeavy,
		TextSize = 19,
		TextColor3 = COLOR.Muted,
		Text = "LAST MATCH",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = right,
	})
	refs.LastTitle = Kit.display({ Name = "LastTitle", Position = UDim2.fromOffset(30, 54), Size = UDim2.fromOffset(420, 70), TextSize = 64, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
	refs.LevelUp = Common.chip(right, "LEVEL UP!", COLOR.Gold, COLOR.Ink, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, 70), Rotation = 4, Visible = false })
	refs.LastWhere = Kit.body({ Name = "Where", Position = UDim2.fromOffset(30, 128), Size = UDim2.fromOffset(580, 30), TextSize = 22, TextColor3 = COLOR.Muted, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
	refs.LastXp = Kit.display({ Name = "Xp", Position = UDim2.fromOffset(30, 168), Size = UDim2.fromOffset(580, 56), TextSize = 48, TextColor3 = COLOR.Accent, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
	refs.LastLines = Create.label({
		Name = "Lines",
		Position = UDim2.fromOffset(30, 228),
		Size = UDim2.fromOffset(580, 30),
		FontFace = FONT.BodyHeavy,
		TextSize = 20,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = right,
	})
	refs.SessionTitle = Create.label({
		Position = UDim2.fromOffset(30, 290),
		Size = UDim2.fromOffset(580, 26),
		FontFace = FONT.BodyHeavy,
		TextSize = 19,
		TextColor3 = COLOR.Muted,
		Text = "RECENT MATCHES",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = right,
	})
	local historyRows: { Frame } = {}
	for index = 1, 4 do
		local row = Create.box(COLOR.InkSoft, { Position = UDim2.fromOffset(30, 324 + (index - 1) * 56), Size = UDim2.fromOffset(580, 48), Visible = false, Parent = right })
		Create.corner(12).Parent = row
		Create.label({ Name = "Result", Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(130, 48), FontFace = FONT.Display, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		Create.label({ Name = "Where", Position = UDim2.fromOffset(150, 0), Size = UDim2.fromOffset(290, 48), FontFace = FONT.Body, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		Create.label({ Name = "Xp", Position = UDim2.fromOffset(440, 0), Size = UDim2.fromOffset(126, 48), FontFace = FONT.BodyHeavy, TextSize = 20, TextColor3 = COLOR.Accent, TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
		table.insert(historyRows, row)
	end

	-- A focusable action so gamepad selection has a home on this read-only screen.
	local focus = Kit.button({
		Name = "LockerShortcut",
		Text = "OPEN LOCKER",
		Icon = "Shooter",
		Variant = "Ghost",
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(330, 70),
		TextSize = 28,
		Parent = root,
		OnActivate = function()
			app.Cue("Select")
			app.Open("Locker")
		end,
	})
	focus.Root.NextSelectionUp = header.Back.Root
	header.Back.Root.NextSelectionDown = focus.Root

	local self: Profile = {
		Id = "Profile",
		Root = root,
		Show = Profile.Show,
		Hide = Profile.Hide,
		Layout = Profile.Layout,
		Step = function() end,
		DefaultFocus = function(self: Profile): GuiObject?
			return self._focus.Root
		end,
		HandleBack = nil,
		HandleAdjust = nil,
		HandleTab = nil,
		Destroy = Profile.Destroy,
		_app = app,
		_header = header,
		_left = left,
		_right = right,
		_refs = refs,
		_statLabels = statLabels,
		_historyRows = historyRows,
		_focus = focus,
		_hints = Common.hintRow(app, root, { { Action = "Back", Text = "Back" } }),
		_connections = {},
	}
	table.insert(self._connections, app.ProfileChanged:Connect(function()
		if root.Visible then
			refresh(self)
		end
	end))
	refresh(self)
	return self
end

function Profile.Layout(self: Profile, size: Vector2, compact: boolean)
	local margin = Common.margin(compact)
	self._header:Layout(size, compact)
	local top = if compact then margin * 0.6 + 76 else margin * 0.7 + 124
	local scale = math.min(1, (size.Y - top - margin - 60) / 560, (size.X - 2 * margin - 30) / 1340)
	for _, object in { self._left, self._right } do
		local found = object:FindFirstChildOfClass("UIScale")
		local uiScale: UIScale = if found ~= nil then found else Create.new("UIScale", { Parent = object })
		uiScale.Scale = scale
	end
	-- The two cards sit side by side, centred as a pair.
	local total = (700 + 40 + 640) * scale
	local startX = math.max(margin, math.floor((size.X - total) / 2))
	Common.place(self._left, UDim2.fromOffset(startX, top))
	Common.place(self._right, UDim2.fromOffset(startX + total, top))
	Common.place(self._focus.Root, UDim2.fromOffset(size.X - margin, size.Y - margin * 0.55 - (if compact then 40 else 56)))
	self._hints:Layout(size, compact)
	self._hints.Root.Visible = false
end

function Profile.Show(self: Profile)
	self.Root.Visible = true
	refresh(self)
	Common.enter(self._left, Vector2.new(-70, 0))
	Common.enter(self._right, Vector2.new(70, 0))
end

function Profile.Hide(self: Profile)
	self.Root.Visible = false
end

function Profile.Destroy(self: Profile)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	self._hints:Destroy()
	self.Root:Destroy()
end

return Profile

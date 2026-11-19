--!strict
--[[
	RankedPanel — a small self-contained ranked panel menus can mount anywhere: season, rank
	emblem + name, division progress bar, promotion protection, placement progress, the last
	ranked result, the queue lockout / block reason, one "Play" button per ranked playlist and the
	top of the season ladder. It only reads RankedController (no other UI code) and cleans up after
	itself.

		local panel = RankedController:CreatePanel({ Parent = someFrame })   -- a Frame, 360 x 470 px
		panel:Destroy()

	Owner: Chat 22 (menus that host it: Chat 27).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers)

type RankedStatus = NetTypes.RankedStatus
type RankedMatchResult = NetTypes.RankedMatchResult
type RankedLeaderboard = NetTypes.RankedLeaderboard

-- What the panel needs from RankedController (kept structural so specs can pass a fake).
export type Source = {
	GetStatus: (self: any) -> RankedStatus?,
	GetLastResult: (self: any) -> RankedMatchResult?,
	GetLeaderboard: (self: any) -> RankedLeaderboard?,
	GetPenaltyRemaining: (self: any) -> number,
	GetPlaylists: (self: any) -> { QueueConfig.Playlist },
	JoinQueue: (self: any, queueId: string) -> (boolean, string?),
	DescribeReason: (self: any, reason: string?) -> string,
	StatusChanged: any,
	ResultReceived: any,
	LeaderboardChanged: any,
}

export type Options = {
	Parent: Instance?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LeaderboardRows: number?, -- default 8 (0 hides the ladder)
}

export type RankedPanel = {
	Frame: Frame,
	Refresh: (self: RankedPanel) -> (),
	Destroy: (self: RankedPanel) -> (),
}

local RankedPanel = {}

local BACKGROUND = Color3.fromRGB(18, 20, 32)
local SURFACE = Color3.fromRGB(32, 36, 54)
local TEXT = Color3.fromRGB(240, 242, 250)
local MUTED = Color3.fromRGB(150, 156, 180)
local GOOD = Color3.fromRGB(96, 224, 140)
local BAD = Color3.fromRGB(255, 104, 104)
local BUTTON = Color3.fromRGB(64, 120, 255)
local BUTTON_OFF = Color3.fromRGB(70, 74, 92)
local JOIN_COOLDOWN = 1.5

local function corner(parent: Instance, radius: number)
	local ui = Instance.new("UICorner")
	ui.CornerRadius = UDim.new(0, radius)
	ui.Parent = parent
end

local function label(parent: Instance, name: string, text: string, size: number, color: Color3, bold: boolean?, order: number?): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.Size = UDim2.new(1, 0, 0, size + 6)
	item.FontFace = Font.fromEnum(if bold then Enum.Font.GothamBold else Enum.Font.Gotham) -- (audit 2026-11-14, cg#69)
	item.TextSize = size
	item.TextColor3 = color
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextTruncate = Enum.TextTruncate.AtEnd
	item.Text = text
	item.LayoutOrder = order or 0
	item.Parent = parent
	return item
end

local function formatDuration(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	if total >= 86400 then
		return string.format("%dd %dh", total // 86400, (total % 86400) // 3600)
	elseif total >= 3600 then
		return string.format("%dh %02dm", total // 3600, (total % 3600) // 60)
	end
	return string.format("%d:%02d", total // 60, total % 60)
end

local function rankText(rank: NetTypes.RankedRank): string
	return Tiers.displayName({ Tier = rank.Tier, Division = rank.Division, Points = rank.Points })
end

-- One line summarising a ranked result ("+24 RP · Win · Promoted to Current I").
function RankedPanel.describeResult(result: RankedMatchResult?): string
	if result == nil then
		return "No ranked match yet this session"
	end
	if not result.Rated then
		return "Last match not rated (" .. tostring(result.Reason or "unknown") .. ")"
	end
	local parts: { string } = {}
	if result.Abandoned then
		table.insert(parts, "Abandoned")
	else
		table.insert(parts, tostring(result.Outcome or ""))
	end
	if result.JustPlaced then
		table.insert(parts, "Placed in " .. rankText(result.After))
	elseif result.After.Tier == 0 then
		table.insert(parts, string.format("Placement %d/%d", result.PlacementPlayed, result.PlacementRequired))
	else
		table.insert(parts, string.format("%+d RP", result.PointsDelta))
		if result.Promoted then
			table.insert(parts, "Promoted to " .. rankText(result.After))
		elseif result.Demoted then
			table.insert(parts, "Demoted to " .. rankText(result.After))
		elseif result.Protected then
			table.insert(parts, "Demotion blocked")
		end
	end
	if result.LossForgiven then
		table.insert(parts, "loss reduced")
	end
	return table.concat(parts, "  ·  ")
end

function RankedPanel.new(source: Source, options: Options?): RankedPanel
	local opts: Options = options or {}
	local maid = Maid.new()
	local rows = opts.LeaderboardRows or 8

	local frame = Instance.new("Frame")
	frame.Name = "RankedPanel"
	frame.Size = opts.Size or UDim2.fromOffset(360, 470)
	frame.Position = opts.Position or UDim2.new()
	frame.AnchorPoint = opts.AnchorPoint or Vector2.zero
	frame.BackgroundColor3 = BACKGROUND
	frame.BackgroundTransparency = 0.08
	frame.BorderSizePixel = 0
	corner(frame, 12)
	local padding = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(padding :: any)[side] = UDim.new(0, 12)
	end
	padding.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = frame
	maid:Add(frame)

	local title = label(frame, "Title", "RANKED", 18, TEXT, true, 1)
	local season = label(frame, "Season", "", 13, MUTED, false, 2)

	-- Emblem + rank name + points
	local rankRow = Instance.new("Frame")
	rankRow.Name = "Rank"
	rankRow.BackgroundTransparency = 1
	rankRow.Size = UDim2.new(1, 0, 0, 64)
	rankRow.LayoutOrder = 3
	rankRow.Parent = frame
	local emblem = Instance.new("TextLabel")
	emblem.Name = "Emblem"
	emblem.Size = UDim2.fromOffset(60, 60)
	emblem.BackgroundColor3 = Tiers.tierColor(0)
	emblem.FontFace = Font.fromEnum(Enum.Font.GothamBlack)
	emblem.TextSize = 26
	emblem.TextColor3 = BACKGROUND
	emblem.Text = "?"
	emblem.Parent = rankRow
	corner(emblem, 30)
	local rankName = Instance.new("TextLabel")
	rankName.Name = "RankName"
	rankName.BackgroundTransparency = 1
	rankName.Position = UDim2.fromOffset(72, 2)
	rankName.Size = UDim2.new(1, -72, 0, 26)
	rankName.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	rankName.TextSize = 22
	rankName.TextColor3 = TEXT
	rankName.TextXAlignment = Enum.TextXAlignment.Left
	rankName.Text = "Unranked"
	rankName.Parent = rankRow
	local barBack = Instance.new("Frame")
	barBack.Name = "Progress"
	barBack.Position = UDim2.fromOffset(72, 34)
	barBack.Size = UDim2.new(1, -72, 0, 10)
	barBack.BackgroundColor3 = SURFACE
	barBack.BorderSizePixel = 0
	barBack.Parent = rankRow
	corner(barBack, 5)
	local barFill = Instance.new("Frame")
	barFill.Name = "Fill"
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = BUTTON
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	corner(barFill, 5)
	local points = Instance.new("TextLabel")
	points.Name = "Points"
	points.BackgroundTransparency = 1
	points.Position = UDim2.fromOffset(72, 46)
	points.Size = UDim2.new(1, -72, 0, 16)
	points.FontFace = Font.fromEnum(Enum.Font.Gotham)
	points.TextSize = 13
	points.TextColor3 = MUTED
	points.TextXAlignment = Enum.TextXAlignment.Left
	points.Text = ""
	points.Parent = rankRow

	local record = label(frame, "Record", "", 13, MUTED, false, 4)
	local lastResult = label(frame, "LastResult", "", 13, TEXT, false, 5)
	local notice = label(frame, "Notice", "", 13, BAD, true, 6)

	-- Queue buttons
	local buttons = Instance.new("Frame")
	buttons.Name = "Queue"
	buttons.BackgroundTransparency = 1
	buttons.Size = UDim2.new(1, 0, 0, 0)
	buttons.AutomaticSize = Enum.AutomaticSize.Y
	buttons.LayoutOrder = 7
	buttons.Parent = frame
	local buttonLayout = Instance.new("UIListLayout")
	buttonLayout.SortOrder = Enum.SortOrder.LayoutOrder
	buttonLayout.Padding = UDim.new(0, 4)
	buttonLayout.Parent = buttons
	local playButtons: { [string]: TextButton } = {}
	local lastJoin = -math.huge
	for index, playlist in source:GetPlaylists() do
		local button = Instance.new("TextButton")
		button.Name = playlist.Id
		button.LayoutOrder = index
		button.Size = UDim2.new(1, 0, 0, 34)
		button.BackgroundColor3 = BUTTON
		button.BorderSizePixel = 0
		button.AutoButtonColor = true
		button.FontFace = Font.fromEnum(Enum.Font.GothamBold)
		button.TextSize = 15
		button.TextColor3 = TEXT
		button.Text = "Play " .. playlist.DisplayName
		button.Parent = buttons
		corner(button, 8)
		playButtons[playlist.Id] = button
		maid:Add(button.Activated:Connect(function()
			if os.clock() - lastJoin < JOIN_COOLDOWN then
				return
			end
			lastJoin = os.clock()
			source:JoinQueue(playlist.Id)
		end))
	end

	-- Ladder
	local ladderTitle = label(frame, "LadderTitle", "SEASON LADDER", 13, MUTED, true, 8)
	local ladder = Instance.new("Frame")
	ladder.Name = "Ladder"
	ladder.BackgroundTransparency = 1
	ladder.Size = UDim2.new(1, 0, 0, 0)
	ladder.AutomaticSize = Enum.AutomaticSize.Y
	ladder.LayoutOrder = 9
	ladder.Parent = frame
	local ladderLayout = Instance.new("UIListLayout")
	ladderLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ladderLayout.Parent = ladder
	local ladderRows: { TextLabel } = {}
	for index = 1, rows do
		table.insert(ladderRows, label(ladder, "Row" .. index, "", 13, TEXT, false, index))
	end
	ladderTitle.Visible = rows > 0

	local self = {} :: any
	self.Frame = frame

	local function refreshNotice()
		local status = source:GetStatus()
		local remaining = source:GetPenaltyRemaining()
		if status == nil then
			notice.Text = "Loading ranked data..."
		elseif remaining > 0 then
			notice.Text = "Ranked locked for " .. formatDuration(remaining) .. " (left a ranked match)"
		elseif not status.CanQueue then
			notice.Text = source:DescribeReason(status.BlockReason)
		elseif status.InRankedMatch then
			notice.Text = "In a ranked match"
		else
			notice.Text = ""
		end
		local canQueue = status ~= nil and status.CanQueue and remaining <= 0
		for _, button in playButtons do
			button.Active = canQueue
			button.AutoButtonColor = canQueue
			button.BackgroundColor3 = if canQueue then BUTTON else BUTTON_OFF
		end
	end

	function self.Refresh(_self: any)
		local status = source:GetStatus()
		if status == nil then
			season.Text = ""
			rankName.Text = "Loading..."
			points.Text = ""
			record.Text = ""
		else
			local ends = if status.SeasonEndsIn then "  ·  ends in " .. formatDuration(status.SeasonEndsIn) else ""
			season.Text = status.SeasonName .. ends .. (if status.Sandbox then "  ·  SANDBOX" else "")
			local rank = status.Rank
			local color = Tiers.tierColor(rank.Tier)
			emblem.BackgroundColor3 = color
			emblem.Text = if rank.Tier > 0 then string.sub(Tiers.tierName(rank.Tier), 1, 1) else "?"
			barFill.BackgroundColor3 = color
			if status.Placed then
				rankName.Text = rankText(rank)
				local isTop = Tiers.isTop(rank.Tier)
				local fraction = if isTop then 1 else math.clamp(rank.Points / 100, 0, 1)
				barFill.Size = UDim2.fromScale(fraction, 1)
				points.Text = if isTop
					then string.format("%d RP", rank.Points)
					else string.format("%d / 100 RP", rank.Points)
						.. (if status.Protection > 0 then string.format("  ·  protected %d", status.Protection) else "")
			else
				rankName.Text = "Unranked"
				local fraction = if status.PlacementRequired > 0 then status.PlacementPlayed / status.PlacementRequired else 0
				barFill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
				points.Text = string.format("Placement matches %d / %d", status.PlacementPlayed, status.PlacementRequired)
			end
			record.Text = string.format(
				"Season: %d W  %d L  %d D%s",
				status.SeasonWins,
				status.SeasonLosses,
				status.SeasonDraws,
				if status.PeakRank then "  ·  peak " .. rankText(status.PeakRank :: NetTypes.RankedRank) else ""
			)
		end
		local result = source:GetLastResult()
		lastResult.Text = RankedPanel.describeResult(result)
		lastResult.TextColor3 = if result and result.Rated and result.PointsDelta >= 0 and not result.Abandoned then GOOD else TEXT
		refreshNotice()

		local board = source:GetLeaderboard()
		local entries = if board then board.Entries else {}
		for index, row in ladderRows do
			local entry = entries[index]
			if entry then
				row.Text = string.format(
					"#%d  %s  —  %s",
					entry.Rank,
					entry.DisplayName,
					rankText({ Tier = entry.Tier, Division = entry.Division, Points = entry.Points })
				)
				row.TextColor3 = if entry.Rank <= 3 then Tiers.tierColor(entry.Tier) else TEXT
			else
				row.Text = if index == 1 then "No ranked players yet" else ""
				row.TextColor3 = MUTED
			end
		end
	end

	function self.Destroy(_self: any)
		maid:Destroy()
	end

	maid:Add(source.StatusChanged:Connect(function()
		self:Refresh()
	end))
	maid:Add(source.ResultReceived:Connect(function()
		self:Refresh()
	end))
	maid:Add(source.LeaderboardChanged:Connect(function()
		self:Refresh()
	end))
	-- the lockout counts down locally
	maid:Add(task.spawn(function()
		while true do
			task.wait(1)
			refreshNotice()
		end
	end))

	title.Text = "RANKED"
	self:Refresh()
	frame.Parent = opts.Parent
	return self :: RankedPanel
end

return RankedPanel

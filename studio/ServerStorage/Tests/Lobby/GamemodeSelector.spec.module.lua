--!strict
--[[
	GamemodeSelector.spec (Gamemode Selector build, gs-specs, 2026-11-13; plan reference/gamemode_selector/PLAN.md §3 /
	§5 / §5a / §5b / §6 / §8, contract reference/gamemode_selector/build/CONTRACT.md §4 (the template) and §6 (the
	binder), record build/specs/CHANGES.md): the user's Figma GamemodeSelector in the game.
	  * The template: StarterGui.UI.GamemodesScreen once swapped (gui Version "GamemodeSelector"), else the import's
	    StarterGui.UI.Drafts.GamemodesScreen_Selector; the spec skips cleanly when neither is in the place. Gui
	    properties and switches (PLAN §7.4), every CONTRACT §4 name, the cards' ModeId / QueueId / InkColor / Order, the
	    board geometry (±2 design px: Figma's own values win by a pixel or two), the rest states (Selected hidden at
	    0.85, chips / ring / shine / X hidden), the names PartyController.PartyRow needs (one Party; Me / InviteBtn placed
	    by X Scale, PartyRow's pitch), anchors 0.5, 0.5 (the X 1, 0), no `Minimal` child, no scripts.
	  * The binder (GamemodesController.GamemodesSelector) bound straight onto a non-Archivable clone parked in
	    ServerStorage with fake actions and its env seam (gs-binder, 2026-11-13: Party / UserId / Soon / OpenParty, so
	    neither PartyController nor SoonBubble nor Players.LocalPlayer is touched): time moves only through its
	    Step(dt, serverNow), never real waits; the search is fed the way GamemodesController feeds it (SetMatchmaking,
	    then SetSearching). A press queues 0.12 s later (M4), the searched card cancels (M6c), another card switches, a
	    party member who is not the leader gets the leader-only bubble and no queue (M11), SEARCHING m:ss + the lime
	    ring (D13, E9), MATCH FOUND! (M6b; the close is the controller's FoundHold), the white-outline Selected look on
	    hover and pad focus (D23: alpha 1 after 0.25 s, Body faded, the card x1.04, Roblox Back's overshoot; leave = back),
	    no ink on hover or focus (the user's 11-04 rule), a press = one splat in ClickInk at the card's LEFT end in its
	    InkColor (D9), the pad default (G7), Enter / C keys (G16), devices (D14: phones hide the subtitles and show the X;
	    console never shows the X; switch CloseX), the X and a MOUSE click on the empty backdrop close, a touch tap on the
	    backdrop does nothing (D3), Matchmaking = false says Soon!, StayOpen / Design, the copy switch (D6), nothing moves
	    at rest, a clean Destroy.
	Owner: Gamemode Selector build, gs-specs, 2026-11-13.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local GamemodesFolder = Controllers:FindFirstChild("GamemodesController")
local SelectorModule = if GamemodesFolder ~= nil then GamemodesFolder:FindFirstChild("GamemodesSelector") else nil
local LayoutModule = if GamemodesFolder ~= nil then GamemodesFolder:FindFirstChild("GamemodesLayout") else nil

local FOLDER = "GamemodeSelectorSpec"
local LIME = Color3.fromRGB(178, 240, 44) -- #B2F02C
local ORDER = { "CaptureTheFlagCard", "TeamDeathmatchCard", "FreeForAllCard" }
-- CONTRACT §4 (board px of the Figma frame); Layout.CARDS must agree (GamemodeSelectorLayout.spec)
local CARDS: { [string]: any } = {
	CaptureTheFlagCard = { ModeId = "CaptureTheFlag", QueueId = "QuickCaptureTheFlag", Ink = Color3.fromRGB(174, 180, 194), Order = 1, X = 354, W = 393,
		Title = "Capture the Flag", TitleY = 71, TitleTextSize = 45.3, Fixed = "Steal the enemy flag to score!", Figma = "Race to the final weapon to win!",
		Art = { "Rays", "Clouds", "LongGun", "Pistol", "Pistol2", "Grain", "BottomShade", "Halftone", "Gloss" },
		Moving = { "Rays", "LongGun", "Pistol", "Pistol2" } },
	TeamDeathmatchCard = { ModeId = "TeamDeathmatch", QueueId = "QuickTeamDeathmatch", Ink = Color3.fromRGB(58, 58, 200), Order = 2, X = 763, W = 394,
		Title = "Team Deathmatch", TitleY = 78.5, TitleTextSize = 36.8, Fixed = "The team with the most points wins!", Figma = "The team with the most points wins!",
		Art = { "Rays", "Clouds", "SplatYellow", "SplatPurple", "Player1", "Player2", "Player3", "Player4", "Grain", "BottomShade", "Halftone", "Gloss" },
		Moving = { "Rays", "SplatYellow", "SplatPurple", "Player1", "Player2", "Player3", "Player4" } },
	FreeForAllCard = { ModeId = "FreeForAll", QueueId = "QuickFreeForAll", Ink = Color3.fromRGB(46, 106, 216), Order = 3, X = 1173, W = 393,
		Title = "Free For All", TitleY = 78.5, TitleTextSize = 36.8, Fixed = "The player with the most points wins!", Figma = "The player with the points wins",
		Art = { "Rays", "Clouds", "Splat1", "Splat2", "Splat3", "Splat4", "Player1", "Player2", "Player3", "Player4", "Grain", "BottomShade", "Halftone", "Gloss" },
		Moving = { "Rays", "Splat1", "Splat2", "Splat3", "Splat4", "Player1", "Player2", "Player3", "Player4" } },
}
local CARD_Y, CARD_H = 454, 210 -- (the Figma frame's own top, 22:1xZ; the screenshot said 456)
local SQUARE, SQUARE_TOP = 100, 854 -- party squares 100 px, 8 apart, y 854..954, centres 906 / 1014
local LEADER_TEXT = "Your party leader starts the match"
local SEARCH_STATES = { Searching = true, Requesting = true, AddingBots = true, Starting = true }

-- ------------------------------------------------------------------------------------------------ helpers

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 1.5 / 255 and math.abs(a.G - b.G) < 1.5 / 255 and math.abs(a.B - b.B) < 1.5 / 255
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function count(list: { string }, prefix: string): number
	local n = 0
	for _, v in list do
		if string.sub(v, 1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end

local function clockText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- the selector template: UI.GamemodesScreen once swapped, else the import in Drafts
local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("GamemodesScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "GamemodeSelector" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("GamemodesScreen_Selector") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	return nil
end

-- the X: under Screen (the safe area) or at the gui's root (CONTRACT §4 reads both ways)
local function closeX(gui: Instance): any
	return find(gui, "Screen.CloseX") or gui:FindFirstChild("CloseX")
end

type Rect = { X: number, Y: number, W: number, H: number }

-- a GuiObject's rect in its ancestor `stop`'s space (stop = base), from Size / Position / AnchorPoint (UIScales at rest)
local function rectIn(inst: Instance, stop: Instance, base: Rect): Rect
	local chain = {}
	local node: Instance? = inst
	while node ~= nil and node ~= stop do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	local r = base
	for _, g in chain do
		if g:IsA("GuiObject") then
			local w = g.Size.X.Scale * r.W + g.Size.X.Offset
			local h = g.Size.Y.Scale * r.H + g.Size.Y.Offset
			local px = r.X + g.Position.X.Scale * r.W + g.Position.X.Offset
			local py = r.Y + g.Position.Y.Scale * r.H + g.Position.Y.Offset
			r = { X = px - g.AnchorPoint.X * w, Y = py - g.AnchorPoint.Y * h, W = w, H = h }
		end
	end
	return r
end

-- board px (the Board is the 1920 x 1080 design)
local function boardRect(gui: Instance, inst: Instance): Rect
	return rectIn(inst, find(gui, "Screen.Board"), { X = 0, Y = 0, W = 1920, H = 1080 })
end

local function centre(r: Rect): Vector2
	return Vector2.new(r.X + r.W / 2, r.Y + r.H / 2)
end

-- ------------------------------------------------------------------------------------------------ the binder rig

type Rig = {
	Gui: ScreenGui,
	Folder: Folder,
	Binder: any,
	Calls: { string },
	Queued: { any },
	Party: { [string]: any },
	Server: number,
}

local Selector: any = nil
local Layout: any = nil

local function rig(prepare: ((gui: ScreenGui) -> ())?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = folder
	if prepare ~= nil then
		prepare(gui)
	end
	local calls: { string } = {}
	local queued: { any } = {}
	-- PartyController:GetState()'s shape (solo: you alone, the "+" beside you)
	local party: { [string]: any } = { InParty = false, IsLeader = false, LeaderUserId = nil, Members = { { UserId = 156, Name = "Me", Leader = false, Me = true } } }
	local actions = {
		Queue = function(card: GuiObject, queueId: string): boolean
			table.insert(calls, "Queue " .. card.Name .. " " .. tostring(queueId))
			table.insert(queued, card)
			return true
		end,
		Cancel = function(): boolean
			table.insert(calls, "Cancel")
			return true
		end,
		Join = function(card: GuiObject)
			table.insert(calls, "Join " .. card.Name)
		end,
		Soon = function(button: GuiObject)
			table.insert(calls, "Soon " .. button.Name)
		end,
		Back = function()
			table.insert(calls, "Back")
		end,
	}
	-- the binder's env seam (gs-binder): the party, you, the leader-only bubble and the Party screen, all faked
	local env = {
		Party = function(): any
			return party
		end,
		UserId = function(): number
			return 156
		end,
		Soon = function(): any
			return {
				show = function(button: GuiObject, opts: any)
					table.insert(calls, "Bubble " .. button.Name .. " " .. tostring(if type(opts) == "table" then opts.Text else nil))
				end,
			}
		end,
		OpenParty = function(): boolean
			table.insert(calls, "OpenParty")
			return true
		end,
	}
	local binder = Selector.bind(gui, actions, env)
	return { Gui = gui, Folder = folder, Binder = binder, Calls = calls, Queued = queued, Party = party, Server = 1000000 }
end

local function done(r: Rig)
	pcall(function()
		r.Binder:Destroy()
	end)
	r.Folder:Destroy()
end

local function steps(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.ceil(seconds * 60 - 1e-6)) do
		r.Server += 1 / 60
		r.Binder:Step(1 / 60, r.Server)
	end
end

-- the open, at rest (the controller's order on Shown: Reset, Prepare, then PlayEntrance at the reveal)
local function open(r: Rig)
	r.Binder:Reset()
	r.Binder:Prepare()
	r.Binder:PlayEntrance()
	steps(r, 1.2)
end

-- feed a MatchmakingController state the way GamemodesController does (SetMatchmaking, then SetSearching)
local function feed(r: Rig, state: any)
	r.Binder:SetMatchmaking(state, r.Server, { Off = false })
	local queueId = if type(state) == "table" and SEARCH_STATES[state.State] then state.QueueId else nil
	local text = if queueId ~= nil then "SEARCHING " .. clockText(r.Server - (state.StartedAt or r.Server)) else nil
	r.Binder:SetSearching(queueId, text)
end

local function view(r: Rig): any
	return r.Binder:Inspect()
end

local function cardView(r: Rig, name: string): any
	local cards = view(r).Cards or {}
	return cards[name] or {}
end

local function card(r: Rig, name: string): any
	return find(r.Gui, "Screen.Board.Content.Cards." .. name)
end

local function inkCount(r: Rig): number
	local ink = find(r.Gui, "Screen.Board.Content.ClickInk")
	return if ink ~= nil then #ink:GetChildren() else 0
end

local function scaleOf(inst: Instance?): number
	local s = if inst ~= nil then inst:FindFirstChild("Scale") else nil
	return if s ~= nil and s:IsA("UIScale") then s.Scale else 1
end

local function subtitleShown(c: Instance): boolean
	local sub = find(c, "Text.Subtitle")
	if sub == nil or not sub.Visible then
		return false
	end
	local text = sub:FindFirstChild("Text")
	return text ~= nil and text.Visible and text.TextTransparency < 0.99
end

return function(t: TestKit.Context)
	local source = template()
	if source == nil then
		t.skip("GamemodeSelector (no selector template yet: Drafts.GamemodesScreen_Selector or UI.GamemodesScreen with Version GamemodeSelector)", function() end)
		return
	end
	local gui0 = source :: ScreenGui
	if LayoutModule ~= nil then
		Layout = require(LayoutModule :: ModuleScript) :: any
	end

	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	-- Every mismatch of a test is collected and reported together (one line each, for the owner: gs-import / gs-binder),
	-- instead of stopping at the first: it(name, body) runs the body, then fails with the whole list.
	local problems: { string } = {}
	local function bad(message: string)
		table.insert(problems, message)
	end
	-- want(label, actual, expected, tol): one readable line when they differ
	local function want(label: string, actual: any, expected: any, tol: number?)
		local ok
		if type(expected) == "number" and type(actual) == "number" then
			ok = math.abs(actual - expected) <= (tol or 1e-6)
		elseif typeof(expected) == "Color3" and typeof(actual) == "Color3" then
			ok = near(actual, expected)
		else
			ok = actual == expected
		end
		if not ok then
			bad(string.format("%s = %s, expected %s%s", label, tostring(actual), tostring(expected), if tol ~= nil then " ±" .. tostring(tol) else ""))
		end
	end
	local function it(name: string, body: () -> ())
		t.it(name, function()
			table.clear(problems)
			local ok, err = xpcall(body, debug.traceback)
			local lines = table.clone(problems)
			table.clear(problems)
			if not ok then
				table.insert(lines, 1, "error: " .. tostring(err))
			end
			if #lines > 0 then
				local total = #lines
				if total > 30 then -- (a report stays readable: the first 30, then the count)
					lines = { table.unpack(lines, 1, 30) }
					table.insert(lines, string.format("... and %d more", total - 30))
				end
				error(string.format("failed: %d problem(s):\n    %s", total, table.concat(lines, "\n    ")), 0)
			end
		end)
	end

	-- ============================================================================================ the template (§4)

	t.describe("the template (CONTRACT §4)", function()
		it("is a ScreenGui with today's GamemodesScreen settings, edge-to-edge (ClipToDeviceSafeArea off), no Minimal child, no scripts", function()
			want("Enabled", gui0.Enabled, false)
			want("ResetOnSpawn", gui0.ResetOnSpawn, false)
			want("IgnoreGuiInset", gui0.IgnoreGuiInset, true)
			want("ScreenInsets", gui0.ScreenInsets, Enum.ScreenInsets.DeviceSafeInsets)
			want("ZIndexBehavior", gui0.ZIndexBehavior, Enum.ZIndexBehavior.Sibling)
			want("ClipToDeviceSafeArea (the 2 x 2 Backdrop must cover the insets, D2)", gui0.ClipToDeviceSafeArea, false)
			want("child Minimal (D21: UiScreens plays the SPAWN wipe only without it)", gui0:FindFirstChild("Minimal"), nil)
			for _, d in gui0:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					bad("a script in the template: " .. d:GetFullName())
				end
			end
		end)

		it("carries the switches of PLAN §7.4 as gui attributes, at their ★ values", function()
			local expected: { [string]: any } = {
				Version = "GamemodeSelector",
				Design = "GamemodeSelector",
				DesignWidth = 1920,
				DesignHeight = 1080,
				Matchmaking = true,
				ShowsSearch = true,
				UiScaleSelf = true,
				Backdrop = "Purple",
				HoverStyle = "Outline",
				OpenShine = true,
				ClickSplat = true,
				FlyIn = true,
				SearchChip = true,
				CloseX = "Touch",
				Copy = "Fixed",
			}
			for name, value in expected do
				want("attribute " .. name, gui0:GetAttribute(name), value)
			end
			local figma = gui0:GetAttribute("Figma")
			want("attribute Figma names the frame", type(figma) == "string" and string.find(figma, "GamemodeSelector", 1, true) ~= nil, true)
			local built = gui0:GetAttribute("Built")
			want("attribute Built", type(built) == "string" and #built > 0, true)
		end)

		it("has every CONTRACT §4 part with its class", function()
			local parts: { { string } } = {
				{ "Backdrop", "Frame" }, { "Backdrop.UIGradient", "UIGradient" }, { "Backdrop.Fill", "Frame" },
				{ "Backdrop.Fill.Glow", "ImageLabel" }, { "Backdrop.Fill.SplatBL", "ImageLabel" }, { "Backdrop.Fill.SplatBL.Scale", "UIScale" },
				{ "Backdrop.Fill.SplatBR", "ImageLabel" }, { "Backdrop.Fill.SplatBR.Scale", "UIScale" }, { "Backdrop.FigmaBackdrop", "Frame" },
				{ "Screen", "Frame" }, { "Screen.Board", "Frame" }, { "Screen.Board.Fit", "UIScale" },
				{ "Screen.Board.Content", "Frame" }, { "Screen.Board.Content.Scale", "UIScale" },
				{ "Screen.Board.Content.Header", "Frame" }, { "Screen.Board.Content.Header.LineLeft", "Frame" },
				{ "Screen.Board.Content.Header.StarLeft", "ImageLabel" }, { "Screen.Board.Content.Header.StarLeft.Scale", "UIScale" },
				{ "Screen.Board.Content.Header.Label", "GuiObject" }, { "Screen.Board.Content.Header.Label.Shadow", "TextLabel" },
				{ "Screen.Board.Content.Header.Label.Text", "TextLabel" }, { "Screen.Board.Content.Header.StarRight", "ImageLabel" },
				{ "Screen.Board.Content.Header.StarRight.Scale", "UIScale" }, { "Screen.Board.Content.Header.LineRight", "Frame" },
				{ "Screen.Board.Content.ClickInk", "Frame" }, { "Screen.Board.Content.Cards", "Frame" },
				{ "Screen.Board.Content.Party", "Frame" }, { "Screen.Board.Content.Party.Me", "Frame" },
				{ "Screen.Board.Content.Party.Me.Selected", "ImageLabel" }, { "Screen.Board.Content.Party.Me.Headshot", "ImageLabel" },
				{ "Screen.Board.Content.Party.Me.Scale", "UIScale" }, { "Screen.Board.Content.Party.InviteBtn", "ImageButton" },
				{ "Screen.Board.Content.Party.InviteBtn.Selected", "ImageLabel" }, { "Screen.Board.Content.Party.InviteBtn.Plus", "ImageLabel" },
				{ "Screen.Board.Content.Party.InviteBtn.Scale", "UIScale" },
			}
			for _, item in parts do
				local node = find(gui0, item[1])
				if node == nil then
					bad("missing " .. item[1])
				elseif not node:IsA(item[2]) then
					bad(item[1] .. " is a " .. node.ClassName .. ", expected " .. item[2])
				end
			end
			local x = closeX(gui0)
			if x == nil then
				bad("missing CloseX (Screen.CloseX or the gui's CloseX)")
			else
				want("CloseX class", x.ClassName, "ImageButton")
				local xs = x:FindFirstChild("Scale")
				want("CloseX.Scale is a UIScale", xs ~= nil and xs:IsA("UIScale"), true)
			end
		end)

		it("has the three cards with every part, their art layers and the UIScales that move", function()
			for _, name in ORDER do
				local c = find(gui0, "Screen.Board.Content.Cards." .. name)
				if c == nil then
					bad("missing card " .. name)
					continue
				end
				local partsOf: { { string } } = {
					{ "Scale", "UIScale" }, { "Shadow", "ImageLabel" }, { "Body", "CanvasGroup" }, { "Body.Face", "Frame" },
					{ "Body.Face.UIGradient", "UIGradient" }, { "Body.Art", "Frame" }, { "Body.Shine", "Frame" }, { "Body.Border", "Frame" },
					{ "Selected", "ImageLabel" }, { "Selected.Scale", "UIScale" }, { "Text", "Frame" }, { "Text.Title", "GuiObject" },
					{ "Text.Title.Text", "TextLabel" }, { "Text.Title.Shadow", "TextLabel" }, { "Text.Subtitle", "GuiObject" },
					{ "Text.Subtitle.Text", "TextLabel" }, { "Text.Subtitle.Shadow", "TextLabel" }, { "Text.ArcadeChip", "Frame" },
					{ "Text.ArcadeChip.Label", "TextLabel" }, { "Text.ArcadeChip.Scale", "UIScale" }, { "Text.SearchChip", "Frame" },
					{ "Text.SearchChip.Label", "TextLabel" }, { "Text.SearchChip.Clock", "TextLabel" }, { "Text.SearchChip.Scale", "UIScale" },
					{ "Text.FoundChip", "Frame" }, { "Text.FoundChip.Label", "TextLabel" }, { "Text.FoundChip.Scale", "UIScale" },
					{ "SearchGlow", "Frame" }, { "SearchGlow.Glow", "ImageLabel" },
				}
				for _, item in partsOf do
					local node = find(c, item[1])
					if node == nil then
						bad(name .. ": missing " .. item[1])
					elseif not node:IsA(item[2]) then
						bad(name .. "." .. item[1] .. " is a " .. node.ClassName .. ", expected " .. item[2])
					end
				end
				for _, layer in CARDS[name].Art do
					if find(c, "Body.Art." .. layer) == nil then
						bad(name .. ": missing art layer Body.Art." .. layer)
					end
				end
				for _, layer in CARDS[name].Moving do
					local scale = find(c, "Body.Art." .. layer .. ".Scale")
					if scale == nil or not scale:IsA("UIScale") then
						bad(name .. ": the moving layer Body.Art." .. layer .. " has no UIScale \"Scale\"")
					end
				end
			end
		end)

		it("names each card's mode and queue (ModeId / QueueId / InkColor / Order) as a selectable ImageButton with no picture", function()
			for _, name in ORDER do
				local c = find(gui0, "Screen.Board.Content.Cards." .. name)
				if c == nil then
					continue
				end
				local w = CARDS[name]
				want(name .. " class", c.ClassName, "ImageButton")
				want(name .. ".Image", c.Image, "")
				want(name .. ".BackgroundTransparency", c.BackgroundTransparency, 1)
				want(name .. ".AutoButtonColor", c.AutoButtonColor, false)
				want(name .. ".Selectable", c.Selectable, true)
				want(name .. " ModeId", c:GetAttribute("ModeId"), w.ModeId)
				want(name .. " QueueId", c:GetAttribute("QueueId"), w.QueueId)
				want(name .. " Order", c:GetAttribute("Order"), w.Order)
				local ink = c:GetAttribute("InkColor")
				want(name .. " InkColor is a Color3", typeof(ink), "Color3")
				if typeof(ink) == "Color3" then
					want(name .. " InkColor", ink, w.Ink)
				end
				if Layout ~= nil then
					local lc = Layout.CARDS[name]
					want(name .. " QueueId = Layout.CARDS", c:GetAttribute("QueueId"), lc.QueueId)
					if typeof(ink) == "Color3" then
						want(name .. " InkColor = Layout.CARDS.Ink", ink, lc.Ink)
					end
				end
			end
		end)

		it("lays the board out as the Figma frame: content 1212 x 536 at (960, 685.5), cards at y 454..664 (±2 design px)", function()
			local board = find(gui0, "Screen.Board")
			want("Board size", board.Size, UDim2.fromOffset(1920, 1080))
			local content = boardRect(gui0, find(gui0, "Screen.Board.Content"))
			want("Content centre x", centre(content).X, 960, 2)
			want("Content centre y", centre(content).Y, 685.5, 2)
			want("Content width", content.W, 1212, 2)
			want("Content height", content.H, 536, 2)
			for _, layer in { "ClickInk", "Cards" } do
				local r = boardRect(gui0, find(gui0, "Screen.Board.Content." .. layer))
				want(layer .. " covers Content (x)", r.X, content.X, 1)
				want(layer .. " covers Content (y)", r.Y, content.Y, 1)
				want(layer .. " covers Content (w)", r.W, content.W, 1)
				want(layer .. " covers Content (h)", r.H, content.H, 1)
			end
			for _, name in ORDER do
				local c = find(gui0, "Screen.Board.Content.Cards." .. name)
				if c == nil then
					continue
				end
				local r = boardRect(gui0, c)
				want(name .. " left", r.X, CARDS[name].X, 2)
				want(name .. " top", r.Y, CARD_Y, 2)
				want(name .. " width", r.W, CARDS[name].W, 2)
				want(name .. " height", r.H, CARD_H, 2)
			end
			-- the cards are drawn above the click ink (E6: splats sit BEHIND the cards)
			local ink = find(gui0, "Screen.Board.Content.ClickInk")
			local cards = find(gui0, "Screen.Board.Content.Cards")
			want("ClickInk under Cards (ZIndex)", ink.ZIndex < cards.ZIndex, true)
		end)

		it("places each card's look, ring, chips and texts (Selected 425 x 242, ring +6 a side, chips 12 px in from the top-right)", function()
			for _, name in ORDER do
				local c = find(gui0, "Screen.Board.Content.Cards." .. name)
				if c == nil then
					continue
				end
				local own = boardRect(gui0, c)
				local base: Rect = { X = 0, Y = 0, W = own.W, H = own.H }
				local mid = Vector2.new(base.W / 2, base.H / 2)
				local function local_(path: string): Rect?
					local node = find(c, path)
					return if node ~= nil then rectIn(node, c, base) else nil
				end
				local sel = local_("Selected")
				if sel ~= nil then
					want(name .. ".Selected width", sel.W, base.W + 32, 2)
					want(name .. ".Selected height", sel.H, base.H + 32, 2)
					want(name .. ".Selected centre", (centre(sel) - mid).Magnitude, 0, 1.5)
				end
				local glow = local_("SearchGlow")
				if glow ~= nil then
					want(name .. ".SearchGlow width", glow.W, base.W + 12, 1)
					want(name .. ".SearchGlow height", glow.H, base.H + 12, 1)
				end
				for chip, width in { ArcadeChip = 84, SearchChip = 140, FoundChip = 126 } do -- (FoundChip 126 since 23:2xZ: 6 px a side)
					local r = local_("Text." .. chip)
					if r ~= nil then
						want(name .. "." .. chip .. " width", r.W, width, 1.5)
						want(name .. "." .. chip .. " height", r.H, 22, 1)
						want(name .. "." .. chip .. " top", r.Y, 12, 1.5)
						want(name .. "." .. chip .. " right edge", r.X + r.W, base.W - 12, 1.5)
					end
				end
				local title = local_("Text.Title")
				if title ~= nil then
					want(name .. " title centre y", centre(title).Y, CARDS[name].TitleY, 2)
				end
				local sub = local_("Text.Subtitle")
				if sub ~= nil then
					want(name .. " subtitle centre y", centre(sub).Y, 107.5, 2)
				end
				-- the Figma type in Roblox's TextSize (1.21 x the em size): titles 45.3 / 36.8, subtitles 17.8, chips 16 (Roblox
				-- keeps TextSize whole: 36.8 is stored as 36, so ±1)
				for _, part in { "Text", "Shadow" } do
					local tl = find(c, "Text.Title." .. part)
					if tl ~= nil then
						want(name .. " Title." .. part .. ".TextSize", tl.TextSize, CARDS[name].TitleTextSize, 1)
					end
					local sl = find(c, "Text.Subtitle." .. part)
					if sl ~= nil then
						want(name .. " Subtitle." .. part .. ".TextSize", sl.TextSize, 17.8, 1)
					end
				end
				for _, path in { "Text.ArcadeChip.Label", "Text.SearchChip.Label", "Text.SearchChip.Clock", "Text.FoundChip.Label" } do
					local l = find(c, path)
					if l ~= nil then
						want(name .. " " .. path .. ".TextSize", l.TextSize, 16, 1)
					end
				end
			end
		end)

		it("draws the header: 2 px lines x 354..793 / 1128..1566 at y ~429, stars at (814.1, 430) / (1107, 430), \"CLASSIC GAMEMODES\" at (960.3, 429.8)", function()
			local function r(path: string): Rect
				return boardRect(gui0, find(gui0, "Screen.Board.Content.Header." .. path))
			end
			local ll, lr = r("LineLeft"), r("LineRight")
			want("LineLeft left", ll.X, 354, 2)
			want("LineLeft right", ll.X + ll.W, 793, 2)
			want("LineLeft centre y", centre(ll).Y, 429.5, 1.5)
			want("LineLeft height", ll.H, 2, 0.5)
			want("LineRight left", lr.X, 1128, 2)
			want("LineRight right", lr.X + lr.W, 1566, 2)
			want("LineRight centre y", centre(lr).Y, 429.5, 1.5)
			want("LineRight height", lr.H, 2, 0.5)
			want("StarLeft centre x", centre(r("StarLeft")).X, 814.1, 2)
			want("StarLeft size (the star with its shadow)", r("StarLeft").W, 22, 1)
			want("StarLeft height", r("StarLeft").H, 24, 1)
			want("StarRight centre x", centre(r("StarRight")).X, 1107, 2)
			want("StarLeft centre y", centre(r("StarLeft")).Y, 430, 2)
			want("StarRight centre y", centre(r("StarRight")).Y, 430, 2)
			-- the lines are brighter at their OUTER ends (opacity 0.85 -> 0.12 left, 0.12 -> 0.85 right: transparency 0.15 / 0.88)
			for side, ends in { LineLeft = { 0.15, 0.88 }, LineRight = { 0.88, 0.15 } } do
				local g = find(gui0, "Screen.Board.Content.Header." .. side):FindFirstChildOfClass("UIGradient")
				if g == nil then
					bad(side .. " has no UIGradient (its opacity runs along the line)")
				else
					local k = g.Transparency.Keypoints
					want(side .. " transparency at its left end", k[1].Value, ends[1], 0.06)
					want(side .. " transparency at its right end", k[#k].Value, ends[2], 0.06)
				end
			end
			want("Label centre x", centre(r("Label")).X, 960.3, 2)
			want("Label centre y", centre(r("Label")).Y, 429.8, 2)
			for _, part in { "Text", "Shadow" } do
				local label = find(gui0, "Screen.Board.Content.Header.Label." .. part)
				want("Header Label." .. part .. ".Text", label.Text, "CLASSIC GAMEMODES")
				want("Header Label." .. part .. ".TextSize", label.TextSize, 25.4, 1)
			end
		end)

		it("starts at rest: Selected hidden at 0.85, no chip but ARCADE, no ring, no shine, no X, flat cards showing", function()
			for _, name in ORDER do
				local c = find(gui0, "Screen.Board.Content.Cards." .. name)
				if c == nil then
					continue
				end
				want(name .. ".Selected.ImageTransparency", find(c, "Selected").ImageTransparency, 1)
				want(name .. ".Selected.Scale", scaleOf(find(c, "Selected")), 0.85, 1e-3)
				want(name .. ".SearchChip.Visible", find(c, "Text.SearchChip").Visible, false)
				want(name .. ".FoundChip.Visible", find(c, "Text.FoundChip").Visible, false)
				want(name .. ".SearchGlow.Visible", find(c, "SearchGlow").Visible, false)
				want(name .. ".Body.Shine.Visible", find(c, "Body.Shine").Visible, false)
				want(name .. ".Body.GroupTransparency", find(c, "Body").GroupTransparency, 0)
				want(name .. ".ArcadeChip.Label.Text", find(c, "Text.ArcadeChip.Label").Text, "ARCADE")
				want(name .. ".SearchChip.Label.Text", find(c, "Text.SearchChip.Label").Text, "SEARCHING")
				want(name .. ".SearchChip.Clock.Text", find(c, "Text.SearchChip.Clock").Text, "0:00")
				want(name .. ".FoundChip.Label.Text", find(c, "Text.FoundChip.Label").Text, "MATCH FOUND!")
				want(name .. " Title.Text", find(c, "Text.Title.Text").Text, CARDS[name].Title)
				want(name .. " Title.Shadow", find(c, "Text.Title.Shadow").Text, CARDS[name].Title)
				local stroke = find(c, "SearchGlow"):FindFirstChildOfClass("UIStroke")
				want(name .. ".SearchGlow has a UIStroke", stroke ~= nil, true)
				if stroke ~= nil then
					want(name .. ".SearchGlow stroke colour", stroke.Color, LIME)
					want(name .. ".SearchGlow stroke thickness", stroke.Thickness, 3, 0.05)
				end
				want(name .. ".SearchChip colour", find(c, "Text.SearchChip").BackgroundColor3, LIME)
			end
			local x = closeX(gui0)
			if x ~= nil then
				want("CloseX.Visible", x.Visible, false)
			end
			want("FigmaBackdrop.Visible", find(gui0, "Backdrop.FigmaBackdrop").Visible, false)
		end)

		it("paints the purple backdrop (D1): #251A4B under a #382970 -> #251A4B -> #140F2D gradient, #372F52 corner splats, never Active", function()
			local b = find(gui0, "Backdrop")
			want("Backdrop.Size", b.Size, UDim2.fromScale(2, 2))
			want("Backdrop.Position", b.Position, UDim2.fromScale(0.5, 0.5))
			want("Backdrop.Active", b.Active, false)
			want("Backdrop.Selectable", b.Selectable, false)
			want("Backdrop colour", b.BackgroundColor3, Color3.fromRGB(37, 26, 75))
			want("Backdrop.BorderSizePixel", b.BorderSizePixel, 0)
			local g = find(gui0, "Backdrop.UIGradient")
			want("Backdrop gradient rotation", g.Rotation, 90)
			local keys = g.Color.Keypoints
			want("gradient top", keys[1].Value, Color3.fromRGB(56, 41, 112))
			want("gradient bottom", keys[#keys].Value, Color3.fromRGB(20, 15, 45))
			local mid = false
			for _, k in keys do
				if math.abs(k.Time - 0.52) < 0.02 and near(k.Value, Color3.fromRGB(37, 26, 75)) then
					mid = true
				end
			end
			want("gradient #251A4B at 0.52", mid, true)
			want("Fill covers the gui (Size 0.5 of the 2 x 2 backdrop)", find(gui0, "Backdrop.Fill").Size, UDim2.fromScale(0.5, 0.5))
			want("SplatBL colour", find(gui0, "Backdrop.Fill.SplatBL").ImageColor3, Color3.fromRGB(55, 47, 82))
			want("SplatBR colour", find(gui0, "Backdrop.Fill.SplatBR").ImageColor3, Color3.fromRGB(55, 47, 82))
			want("SplatBL rotation", find(gui0, "Backdrop.Fill.SplatBL").Rotation, -18, 0.5)
			want("SplatBR rotation", find(gui0, "Backdrop.Fill.SplatBR").Rotation, 12, 0.5)
			want("Screen size", find(gui0, "Screen").Size, UDim2.fromScale(1, 1))
			want("Screen.BackgroundTransparency", find(gui0, "Screen").BackgroundTransparency, 1)
		end)

		it("gives PartyRow what it needs: one Party; Me (Headshot) and InviteBtn (Plus) by X Scale, 100 px, 108 apart, centred on 960", function()
			local parties = 0
			for _, d in gui0:GetDescendants() do
				if d.Name == "Party" then
					parties += 1
				end
			end
			want("descendants named Party (PartyRow takes the first)", parties, 1)
			local party = find(gui0, "Screen.Board.Content.Party")
			local me = find(party, "Me")
			local plus = find(party, "InviteBtn")
			if me == nil or plus == nil then
				bad("Party.Me / Party.InviteBtn missing")
				return
			end
			want("Me.Headshot SampleImage", type(find(me, "Headshot"):GetAttribute("SampleImage")), "string")
			-- PartyRow: pitch = InviteBtn.Position.X.Scale - Me.Position.X.Scale; heads at MeRest + fromScale(pitch * i, 0)
			local pitch = plus.Position.X.Scale - me.Position.X.Scale
			want("PartyRow pitch (X Scale) > 0", pitch > 0, true)
			local pr = boardRect(gui0, party)
			want("pitch x Party width (px)", pitch * pr.W, 108, 1.5)
			want("Me / InviteBtn X Offsets equal (heads land by Scale)", me.Position.X.Offset, plus.Position.X.Offset, 0.5)
			local mr, ir = boardRect(gui0, me), boardRect(gui0, plus)
			want("Me width", mr.W, SQUARE, 1)
			want("Me height", mr.H, SQUARE, 1)
			want("InviteBtn width", ir.W, SQUARE, 1)
			want("Me top", mr.Y, SQUARE_TOP, 2)
			want("InviteBtn top", ir.Y, SQUARE_TOP, 2)
			want("Me centre x", centre(mr).X, 906, 2)
			want("InviteBtn centre x", centre(ir).X, 1014, 2)
			want("the row is centred on x 960", (centre(mr).X + centre(ir).X) / 2, 960, 2)
			want("Me -> InviteBtn pitch", centre(ir).X - centre(mr).X, 108, 1.5)
			local box: Rect = { X = 0, Y = 0, W = SQUARE, H = SQUARE }
			for _, sq in { me, plus } do
				local sel = rectIn(find(sq, "Selected"), sq, box)
				want(sq.Name .. ".Selected size", sel.W, SQUARE + 20, 1.5)
				want(sq.Name .. ".Selected.ImageTransparency", find(sq, "Selected").ImageTransparency, 1)
			end
			local shot = rectIn(find(me, "Headshot"), me, box)
			want("Headshot width", shot.W, 92, 1.5)
			want("Headshot centre x", centre(shot).X, 50, 1.5)
			want("Headshot centre y", centre(shot).Y, 48, 1.5)
			local p = rectIn(find(plus, "Plus"), plus, box)
			want("Plus size", p.W, 27, 2)
		end)

		it("puts the touch X 64 x 64 at 24 px in from the safe area's top-right (AnchorPoint 1, 0)", function()
			local x = closeX(gui0)
			if x == nil then
				return
			end
			want("CloseX.AnchorPoint", x.AnchorPoint, Vector2.new(1, 0))
			want("CloseX.Size", x.Size, UDim2.fromOffset(64, 64))
			want("CloseX.Position", x.Position, UDim2.new(1, -24, 0, 24))
		end)

		it("anchors every GuiObject at 0.5, 0.5 (the X at 1, 0) and reads no text under 13 design px", function()
			local x = closeX(gui0)
			for _, d in gui0:GetDescendants() do
				if d:IsA("GuiObject") then
					local anchor = if d == x then Vector2.new(1, 0) else Vector2.new(0.5, 0.5)
					if d.AnchorPoint ~= anchor then
						bad("AnchorPoint " .. tostring(d.AnchorPoint) .. " on " .. d:GetFullName())
					end
				end
				if d:IsA("TextLabel") and d.TextSize < 13 then
					bad(string.format("TextSize %s on %s", tostring(d.TextSize), d:GetFullName()))
				end
			end
		end)
	end)

	-- ============================================================================================ the binder (§6)

	if SelectorModule == nil or not SelectorModule:IsA("ModuleScript") then
		t.skip("GamemodeSelector binder (GamemodesController.GamemodesSelector is not in this place yet)", function() end)
		return
	end
	Selector = require(SelectorModule :: ModuleScript) :: any

	t.describe("the binder (CONTRACT §6)", function()
		it("binds the clone: Design GamemodeSelector, StayOpen, every method GamemodesController calls", function()
			local r = rig()
			local b = r.Binder
			want("binder.Design", b.Design, "GamemodeSelector")
			want("binder.StayOpen (G4)", b.StayOpen, true)
			for _, method in { "SetHeadshot", "SetRotation", "SetVersion", "SetSearching", "SetMatchmaking", "SetProfile", "SetPreferred",
				"Reset", "Prepare", "PlayEntrance", "Step", "GetDefault", "Press", "Key", "Inspect", "Destroy", "SetDevice", "Hover", "Focus" } do
				if type(b[method]) ~= "function" then
					bad("binder has no :" .. method .. "()")
				end
			end
			local v = view(r)
			want("Inspect().Design", v.Design, "GamemodeSelector")
			for _, name in ORDER do
				want("Inspect().Cards." .. name, type((v.Cards or {})[name]), "table")
			end
			-- the controller's calls on a fresh bind never throw
			b:SetHeadshot("rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			b:SetRotation(nil, r.Server)
			b:SetVersion("v12544 (BETA)")
			b:SetProfile(1000, 0, 23)
			b:SetPreferred(nil)
			done(r)
		end)

		it("writes the fixed copy (D6) by default, and the frame's copy with Copy = \"Figma\"", function()
			local r = rig()
			for _, name in ORDER do
				want(name .. " subtitle (Fixed)", find(card(r, name), "Text.Subtitle.Text").Text, CARDS[name].Fixed)
				want(name .. " subtitle shadow (Fixed)", find(card(r, name), "Text.Subtitle.Shadow").Text, CARDS[name].Fixed)
			end
			done(r)
			local f = rig(function(gui)
				gui:SetAttribute("Copy", "Figma")
			end)
			for _, name in ORDER do
				want(name .. " subtitle (Figma)", find(card(f, name), "Text.Subtitle.Text").Text, CARDS[name].Figma)
			end
			done(f)
		end)

		it("puts your headshot in the Me square", function()
			local r = rig()
			local url = "rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150"
			r.Binder:SetHeadshot(url)
			want("Party.Me.Headshot.Image", find(r.Gui, "Screen.Board.Content.Party.Me.Headshot").Image, url)
			done(r)
		end)

		it("opens to rest and nothing moves at rest (only the SEARCHING clock ticks)", function()
			local r = rig()
			r.Binder:Reset()
			r.Binder:Prepare()
			r.Binder:PlayEntrance()
			steps(r, 0.1)
			want("Phase while opening", view(r).Phase, "Opening")
			steps(r, 1.1)
			want("Phase after the open", view(r).Phase, "Open")
			local function snapshot(): string
				local parts = {}
				for _, name in ORDER do
					local c = card(r, name)
					table.insert(parts, string.format("%s %.4f %.4f %.4f %.4f", name, scaleOf(c), find(c, "Selected").ImageTransparency,
						find(c, "Body").GroupTransparency, c.Position.Y.Offset + c.Position.Y.Scale))
				end
				return table.concat(parts, "|")
			end
			local a = snapshot()
			for _, name in ORDER do
				want(name .. " scale at rest", scaleOf(card(r, name)), 1, 1e-3)
			end
			steps(r, 1)
			want("nothing moved in 1 s at rest", snapshot(), a)
			done(r)
		end)

		it("a press queues that card's playlist 0.12 s later (M3 + M4) and the screen stays open (G4)", function()
			local r = rig()
			open(r)
			want("Press returns true", r.Binder:Press("TeamDeathmatchCard"), true)
			want("no Queue at the press", count(r.Calls, "Queue"), 0)
			steps(r, 0.06)
			want("no Queue 0.06 s after", count(r.Calls, "Queue"), 0)
			steps(r, 0.08)
			want("Queue 0.12 s after the press", count(r.Calls, "Queue TeamDeathmatchCard QuickTeamDeathmatch"), 1)
			want("Queue's card is the TDM card", r.Queued[1], card(r, "TeamDeathmatchCard"))
			steps(r, 1)
			want("no Back after a queue (G4: StayOpen)", has(r.Calls, "Back"), false)
			want("one Queue only", count(r.Calls, "Queue"), 1)
			done(r)
		end)

		it("the searched card cancels its search (M6c); another card switches it (the server re-queues)", function()
			local r = rig()
			open(r)
			feed(r, { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = r.Server - 3 })
			steps(r, 0.4)
			r.Binder:Press("TeamDeathmatchCard")
			steps(r, 0.15)
			want("Cancel on the searched card", count(r.Calls, "Cancel"), 1)
			want("no Queue on the searched card", count(r.Calls, "Queue"), 0)
			r.Binder:Press("FreeForAllCard")
			steps(r, 0.15)
			want("Queue the other card while searching", count(r.Calls, "Queue FreeForAllCard QuickFreeForAll"), 1)
			done(r)
		end)

		it("a party member who is not the leader: the press, then the leader-only bubble on that card, no Queue (M11)", function()
			local r = rig()
			r.Party.InParty = true
			r.Party.IsLeader = false
			r.Party.LeaderUserId = 777
			r.Party.Members = {
				{ UserId = 777, Name = "Lead", Leader = true, Me = false },
				{ UserId = 156, Name = "Me", Leader = false, Me = true },
			}
			open(r)
			want("the row shows both heads", (view(r).Party or {}).Heads, 2)
			want("the press is taken", r.Binder:Press("CaptureTheFlagCard"), true)
			steps(r, 0.5)
			want("no Queue for a member", count(r.Calls, "Queue"), 0)
			want("the leader-only bubble on the card", has(r.Calls, "Bubble CaptureTheFlagCard " .. LEADER_TEXT), true)
			want("Inspect().Bubbles logs it", table.find(view(r).Bubbles or {}, LEADER_TEXT) ~= nil, true)
			-- the leader queues as usual
			r.Party.IsLeader = true
			r.Party.LeaderUserId = 156
			r.Party.Members[1].Leader = false
			r.Party.Members[2].Leader = true
			r.Binder:Press("CaptureTheFlagCard")
			steps(r, 0.2)
			want("the leader queues", count(r.Calls, "Queue CaptureTheFlagCard QuickCaptureTheFlag"), 1)
			done(r)
		end)

		it("the squares mirror the party (D12): heads, the '+' until 4 / 4 (hidden, never greyed); '+' or a head opens Party", function()
			local r = rig()
			open(r)
			local v = view(r).Party or {}
			want("solo: one head (you)", v.Heads, 1)
			want("solo: the '+' shows", v.Plus, true)
			r.Binder:Press("InviteBtn")
			steps(r, 0.4)
			want("'+' opens the Party screen (D22 brings you back here)", count(r.Calls, "OpenParty"), 1)
			r.Binder:Press("Me")
			steps(r, 0.4)
			want("your square opens it too", count(r.Calls, "OpenParty"), 2)
			done(r)
			local full = rig()
			full.Party.InParty = true
			full.Party.IsLeader = true
			full.Party.LeaderUserId = 156
			full.Party.Members = {
				{ UserId = 156, Name = "Me", Leader = true, Me = true },
				{ UserId = 201, Name = "A", Leader = false, Me = false },
				{ UserId = 202, Name = "B", Leader = false, Me = false },
				{ UserId = 203, Name = "C", Leader = false, Me = false },
			}
			open(full)
			v = view(full).Party or {}
			want("4 / 4: four heads", v.Heads, 4)
			want("4 / 4: the '+' is hidden (hide until usable)", v.Plus, false)
			local plus = find(full.Gui, "Screen.Board.Content.Party.InviteBtn")
			want("4 / 4: InviteBtn.Visible", plus ~= nil and plus.Visible, false)
			done(full)
		end)

		it("shows the search ON the card: SEARCHING + m:ss from the search start + the lime ring (D13, E9)", function()
			local r = rig()
			open(r)
			feed(r, { State = "Searching", QueueId = "QuickCaptureTheFlag", StartedAt = r.Server - 12 })
			steps(r, 0.5)
			local c = cardView(r, "CaptureTheFlagCard")
			want("CTF Chip", c.Chip, "SEARCHING")
			want("CTF Clock", c.Clock, "0:12")
			want("CTF Ring", c.Ring, 1, 0.01)
			want("Inspect().Searching", view(r).Searching, "QuickCaptureTheFlag")
			local ctf = card(r, "CaptureTheFlagCard")
			want("SearchChip shown", find(ctf, "Text.SearchChip").Visible, true)
			want("SearchChip clock text", find(ctf, "Text.SearchChip.Clock").Text, "0:12")
			want("SearchGlow shown", find(ctf, "SearchGlow").Visible, true)
			for _, other in { "TeamDeathmatchCard", "FreeForAllCard" } do
				want(other .. " Chip", cardView(r, other).Chip, "ARCADE")
				want(other .. " Ring", cardView(r, other).Ring or 0, 0, 0.01)
			end
			r.Server += 61
			feed(r, { State = "Searching", QueueId = "QuickCaptureTheFlag", StartedAt = r.Server - 73.5 })
			steps(r, 0.3)
			want("CTF Clock after a minute", cardView(r, "CaptureTheFlagCard").Clock, "1:13")
			done(r)
		end)

		it("turns the chip to MATCH FOUND! on Found (M6b) and leaves the close to the controller's FoundHold (G5)", function()
			local r = rig()
			open(r)
			feed(r, { State = "Searching", QueueId = "QuickFreeForAll", StartedAt = r.Server - 4 })
			steps(r, 0.4)
			feed(r, { State = "Found", QueueId = "QuickFreeForAll", StartedAt = r.Server - 4.4 })
			steps(r, 0.5)
			want("FFA Chip", cardView(r, "FreeForAllCard").Chip, "FOUND")
			want("Inspect().Found", view(r).Found, true)
			local ffa = card(r, "FreeForAllCard")
			want("FoundChip shown", find(ffa, "Text.FoundChip").Visible, true)
			want("FoundChip text", find(ffa, "Text.FoundChip.Label").Text, "MATCH FOUND!")
			steps(r, 2)
			want("the binder never closes on Found itself", has(r.Calls, "Back"), false)
			done(r)
		end)

		it("a stopped search puts ARCADE back and the ring away", function()
			local r = rig()
			open(r)
			feed(r, { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = r.Server - 2 })
			steps(r, 0.5)
			feed(r, { State = "Idle", QueueId = "QuickTeamDeathmatch", Reason = "Left" })
			steps(r, 0.5)
			want("TDM Chip after a stop", cardView(r, "TeamDeathmatchCard").Chip, "ARCADE")
			want("TDM Ring after a stop", cardView(r, "TeamDeathmatchCard").Ring or 0, 0, 0.01)
			want("Inspect().Searching after a stop", view(r).Searching, nil)
			done(r)
		end)

		it("hover wears the white-outline Selected look (D23): alpha 1 after 0.25 s, Body faded, the card x1.04; leave = back", function()
			local r = rig()
			open(r)
			local inks = inkCount(r)
			local ctf = card(r, "CaptureTheFlagCard")
			local peak = 0
			r.Binder:Hover("CaptureTheFlagCard")
			for _ = 1, 15 do -- 0.25 s
				steps(r, 1 / 60)
				peak = math.max(peak, scaleOf(find(ctf, "Selected")))
			end
			local c = cardView(r, "CaptureTheFlagCard")
			want("Selected (Inspect)", c.Selected, 1, 0.01)
			want("Selected.ImageTransparency", find(ctf, "Selected").ImageTransparency, 0, 0.01)
			want("Selected UIScale", scaleOf(find(ctf, "Selected")), 1, 0.01)
			want("Selected pop overshoots past 1 (Roblox Back Out)", peak > 1.005, true)
			want("Body.GroupTransparency", find(ctf, "Body").GroupTransparency, 1, 0.01)
			want("Body (Inspect: 1 shown, 0 faded)", c.Body, 0, 0.01)
			want("card scale (Inspect)", c.Scale, 1.04, 0.005)
			want("card scale (UIScale)", scaleOf(ctf), 1.04, 0.005)
			want("Inspect().Hover", view(r).Hover, "CaptureTheFlagCard")
			want("no ink on hover (the user's 11-04 rule)", inkCount(r), inks)
			want("hover never recolours: the title stays white", find(ctf, "Text.Title.Text").TextColor3, Color3.new(1, 1, 1))
			r.Binder:Hover(nil)
			steps(r, 0.25)
			c = cardView(r, "CaptureTheFlagCard")
			want("Selected after leaving", c.Selected, 0, 0.01)
			want("Body back after leaving", find(ctf, "Body").GroupTransparency, 0, 0.01)
			want("card scale after leaving", scaleOf(ctf), 1, 0.005)
			want("still no ink", inkCount(r), inks)
			done(r)
		end)

		it("pad focus wears the same look (M9) and moves it card to card; the searched card's ring steps aside meanwhile", function()
			local r = rig()
			open(r)
			local inks = inkCount(r)
			feed(r, { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = r.Server })
			steps(r, 0.5)
			r.Binder:Focus("FreeForAllCard")
			steps(r, 0.3)
			want("FFA Selected on focus", cardView(r, "FreeForAllCard").Selected, 1, 0.01)
			want("Inspect().Focus", view(r).Focus, "FreeForAllCard")
			r.Binder:Focus("TeamDeathmatchCard")
			steps(r, 0.3)
			want("FFA Selected after the focus left", cardView(r, "FreeForAllCard").Selected, 0, 0.01)
			want("TDM Selected", cardView(r, "TeamDeathmatchCard").Selected, 1, 0.01)
			want("the searched card's ring steps aside under the look", cardView(r, "TeamDeathmatchCard").Ring or 0, 0, 0.05)
			want("no ink on focus", inkCount(r), inks)
			-- the Selected look IS the focus: no UiFx ring (a blank SelectionImageObject)
			for _, name in ORDER do
				local sio = card(r, name).SelectionImageObject
				want(name .. " SelectionImageObject is blank", sio ~= nil and sio:IsA("GuiObject") and sio.BackgroundTransparency >= 0.99, true)
			end
			done(r)
		end)

		it("a press leaves ONE splat in ClickInk at the card's LEFT end, in its InkColor, 1.45 x the card height (E6, D9)", function()
			local r = rig()
			open(r)
			local ink = find(r.Gui, "Screen.Board.Content.ClickInk")
			for _, name in ORDER do
				local before = {}
				for _, child in ink:GetChildren() do
					before[child] = true
				end
				r.Binder:Press(name)
				steps(r, 0.13) -- landed
				local added = {}
				for _, child in ink:GetChildren() do
					if not before[child] then
						table.insert(added, child)
					end
				end
				want(name .. ": new splats in ClickInk", #added, 1)
				local splat = added[1]
				if splat ~= nil and splat:IsA("GuiObject") then
					local color = if splat:IsA("ImageLabel") or splat:IsA("ImageButton") then (splat :: any).ImageColor3 else splat.BackgroundColor3
					want(name .. " splat colour = InkColor", color, CARDS[name].Ink)
					local inkRect = boardRect(r.Gui, ink)
					local s = rectIn(splat, ink, inkRect)
					want(name .. " splat centre x (10 % of the height in from the left edge)", centre(s).X, CARDS[name].X + 0.1 * CARD_H, 3)
					want(name .. " splat centre y (mid-height)", centre(s).Y, CARD_Y + CARD_H / 2, 3)
					want(name .. " splat size (1.45 x the height)", s.W, 1.45 * CARD_H, 4)
				end
				steps(r, 1.2) -- hold 0.35 + dry 0.42: gone
				local left = 0
				for _, child in ink:GetChildren() do
					if child:IsA("GuiObject") and child.Visible and ((child:IsA("ImageLabel") and child.ImageTransparency < 0.99) or (not child:IsA("ImageLabel") and child.BackgroundTransparency < 0.99)) then
						left += 1
					end
				end
				want(name .. ": the splat dried away", left, 0)
			end
			done(r)
		end)

		it("starts the pad on the searched card, else the last queued, else Team Deathmatch (G7)", function()
			local r = rig()
			want("default with nothing", r.Binder:GetDefault(), card(r, "TeamDeathmatchCard"))
			r.Binder:SetPreferred("FreeForAllCard")
			want("default = the last queued", r.Binder:GetDefault(), card(r, "FreeForAllCard"))
			feed(r, { State = "Searching", QueueId = "QuickCaptureTheFlag", StartedAt = r.Server })
			want("default = the searched card", r.Binder:GetDefault(), card(r, "CaptureTheFlagCard"))
			done(r)
		end)

		it("Enter / A picks the focused card, C / X stops the search (G16); C without a search is not used", function()
			local r = rig()
			open(r)
			r.Binder:Focus("FreeForAllCard")
			steps(r, 0.1)
			want("Key Play used", r.Binder:Key("Play"), true)
			steps(r, 0.15)
			want("Enter queued the focused card", count(r.Calls, "Queue FreeForAllCard QuickFreeForAll"), 1)
			want("Key Cancel without a search", r.Binder:Key("Cancel") == true, false)
			feed(r, { State = "Searching", QueueId = "QuickFreeForAll", StartedAt = r.Server })
			steps(r, 0.1)
			want("Key Cancel while searching", r.Binder:Key("Cancel"), true)
			want("C cancelled", count(r.Calls, "Cancel"), 1)
			done(r)
		end)

		it("devices: a phone hides the subtitles and shows the X (D14, D3); a console and a PC never show it; tablets do", function()
			local r = rig()
			open(r)
			local x = closeX(r.Gui)
			for device, expected in { Phone = { X = true, Sub = false }, Tablet = { X = true, Sub = true }, Console = { X = false, Sub = true }, PC = { X = false, Sub = true } } do
				r.Binder:SetDevice(device)
				steps(r, 0.6)
				local v = view(r)
				want(device .. ": Inspect().Device", v.Device, device)
				want(device .. ": Inspect().CloseX", v.CloseX == true, expected.X)
				if x ~= nil then
					want(device .. ": CloseX.Visible", x.Visible, expected.X)
				end
				for _, name in ORDER do
					want(device .. ": " .. name .. " subtitle shown", subtitleShown(card(r, name)), expected.Sub)
				end
			end
			done(r)
			local all = rig(function(gui)
				gui:SetAttribute("CloseX", "All")
			end)
			open(all)
			all.Binder:SetDevice("PC")
			steps(all, 0.6)
			want("CloseX = \"All\" shows it on a PC", view(all).CloseX == true, true)
			done(all)
			local none = rig(function(gui)
				gui:SetAttribute("CloseX", "None")
			end)
			open(none)
			none.Binder:SetDevice("Phone")
			steps(none, 0.6)
			want("CloseX = \"None\" hides it on a phone", view(none).CloseX == true, false)
			done(none)
		end)

		it("the X and a MOUSE click on the empty backdrop close (Back); a touch tap on the backdrop does nothing (D3)", function()
			local r = rig()
			open(r)
			r.Binder:SetDevice("Phone")
			steps(r, 0.6)
			want("a tap on the backdrop is not taken", r.Binder:Press("Backdrop", "Touch") == true, false)
			want("on a touch device a backdrop press is a tap", r.Binder:Press("Backdrop") == true, false)
			steps(r, 0.5)
			want("a tap on the backdrop: no Back", count(r.Calls, "Back"), 0)
			want("a tap on the backdrop: still open", view(r).Phase, "Open")
			r.Binder:Press("CloseX")
			steps(r, 0.5)
			want("the X: one Back", count(r.Calls, "Back"), 1)
			done(r)
			local pc = rig()
			open(pc)
			pc.Binder:SetDevice("PC")
			steps(pc, 0.3)
			pc.Binder:Press("Backdrop")
			steps(pc, 0.5)
			want("a mouse click on the backdrop: one Back", count(pc.Calls, "Back"), 1)
			done(pc)
		end)

		it("B / Backspace and Match found close through HandleBack: M7 plays, then ONE Back at the lobby moment", function()
			local r = rig()
			open(r)
			want("HandleBack takes it", r.Binder:HandleBack(), true)
			want("Phase while closing", view(r).Phase, "Closing")
			want("no Back at the key", count(r.Calls, "Back"), 0)
			r.Binder:HandleBack() -- a second B while the close plays
			steps(r, 0.5) -- M7 is 0.30 s, its lobby moment 0.18 s
			want("one Back after the close (a second B while closing adds none)", count(r.Calls, "Back"), 1)
			want("CloseVia", view(r).CloseVia, "key")
			want("after the close, HandleBack has nothing to close", r.Binder:HandleBack(), false)
			steps(r, 0.5)
			want("still one Back", count(r.Calls, "Back"), 1)
			done(r)
			-- with a search running: the fly-in close (E7, 0.42 s; the lobby comes back at 0.12 s)
			local s = rig()
			open(s)
			feed(s, { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = s.Server - 3 })
			steps(s, 0.4)
			want("HandleBack with a search", s.Binder:HandleBack(), true)
			steps(s, 0.6)
			want("one Back after the fly-in close", count(s.Calls, "Back"), 1)
			done(s)
		end)

		it("paints the backdrop per switch (D1): Purple = the gradient on a white base, Figma = the frame's picture, Dim = black 80 %", function()
			-- (gs-binder 2026-11-13: the UIGradient multiplies BackgroundColor3, so Purple draws on white; the template keeps
			-- #251A4B, checked above; transparency is written on the next Step)
			local modes: { [string]: any } = {
				Purple = { Color = Color3.new(1, 1, 1), Alpha = 0, Gradient = true, Fill = true, Figma = false },
				Figma = { Color = Color3.fromRGB(37, 26, 75), Alpha = 1, Gradient = false, Fill = false, Figma = true },
				Dim = { Color = Color3.new(0, 0, 0), Alpha = 0.2, Gradient = false, Fill = false, Figma = false },
			}
			for mode, look in modes do
				local r = rig(function(gui)
					gui:SetAttribute("Backdrop", mode)
				end)
				open(r)
				local b = find(r.Gui, "Backdrop")
				want(mode .. ": Backdrop colour", b.BackgroundColor3, look.Color)
				want(mode .. ": Backdrop transparency", b.BackgroundTransparency, look.Alpha, 0.01)
				want(mode .. ": the gradient", find(b, "UIGradient").Enabled, look.Gradient)
				want(mode .. ": Fill (glow + corner splats)", find(b, "Fill").Visible, look.Fill)
				want(mode .. ": FigmaBackdrop", find(b, "FigmaBackdrop").Visible, look.Figma)
				want(mode .. ": Inspect().Switches.Backdrop", (view(r).Switches or {}).Backdrop, mode)
				done(r)
			end
		end)

		it("Matchmaking = false (the switch): a card says Soon! and never queues", function()
			local r = rig(function(gui)
				gui:SetAttribute("Matchmaking", false)
			end)
			open(r)
			r.Binder:Press("CaptureTheFlagCard")
			steps(r, 0.3)
			want("Soon on the card", has(r.Calls, "Soon CaptureTheFlagCard"), true)
			want("no Queue", count(r.Calls, "Queue"), 0)
			done(r)
		end)

		it("Destroy leaves the template untouched and no splats behind", function()
			local r = rig()
			open(r)
			r.Binder:Press("TeamDeathmatchCard")
			steps(r, 0.13)
			r.Binder:Hover("FreeForAllCard")
			steps(r, 0.1)
			r.Binder:Destroy()
			task.wait() -- (Destroying handlers run deferred)
			for _, name in ORDER do
				local original = find(gui0, "Screen.Board.Content.Cards." .. name)
				want(name .. " template Selected untouched", find(original, "Selected").ImageTransparency, 1)
				want(name .. " template scale untouched", scaleOf(original), 1, 1e-6)
			end
			want("template ClickInk empty", #find(gui0, "Screen.Board.Content.ClickInk"):GetChildren(), 0)
			want("template still disabled", gui0.Enabled, false)
			want("no splat left in the clone", #find(r.Gui, "Screen.Board.Content.ClickInk"):GetChildren(), 0)
			want("the clone's Leaving attribute cleared", r.Gui:GetAttribute("Leaving") == true, false)
			r.Folder:Destroy()
		end)
	end)
end

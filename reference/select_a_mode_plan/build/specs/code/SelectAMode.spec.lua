--!strict
--[[
	SelectAMode.spec (Select A Mode build, 2026-11-17; plan reference/select_a_mode_plan/PLAN.md S3 / S5 / S5a / S5b / S6 /
	S8, record reference/select_a_mode_plan/build/README.md): the user's Figma SELECT A MODE frame (NewInkShot 2242:3129)
	as the live mode picker.
	  * The template: StarterGui.UI.GamemodesScreen once swapped (gui Version "SelectAMode"), else the import in
	    StarterGui.UI.Drafts.GamemodesScreen_SelectAMode; the spec skips cleanly when neither is in the place. Gui
	    properties and switches, every name the binder and PartyController.PartyRow read, the cards' ModeId / QueueId /
	    Order, the Figma geometry (+-1 board px), the rest states (Selected hidden at 0.85, pills / ring / shine hidden),
	    anchors 0.5, 0.5 everywhere, no `Minimal` child, no scripts, every picture set.
	  * The binder (GamemodesController.SelectAMode) bound onto a non-Archivable clone parked in ServerStorage with fake
	    actions and its env seam (Party / UserId / Soon / OpenParty): time moves only through Step(dt, serverNow). The
	    open (M1: the overlay sweeps, the pictures settle, the X pops), hover / pad focus = the Selected plate (M2), your X
	    grows on hover (M8), a press queues 0.12 s later (M3 / M4), the searched card cancels, another card switches, a
	    party member gets the leader-only bubble (M12), SEARCHING m:ss + the lime ring (M4 / E9), MATCH FOUND! (M5), no
	    ink anywhere (D8), the X / a mouse click on the empty backdrop close and a tap does not (D7), Matchmaking = false
	    says Soon!, the party column (D12: friends above you, "+" on top, your crown), every device (S6), nothing moves at
	    rest, a clean Destroy.
	  * SelectModeLayout's device maths and SelectModeMotion's numbers (PLAN S5 / S6).
	Owner: Select A Mode build, 2026-11-17.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Folder = Controllers:FindFirstChild("GamemodesController")
local BinderModule = if Folder ~= nil then Folder:FindFirstChild("SelectAMode") else nil
local LayoutModule = if Folder ~= nil then Folder:FindFirstChild("SelectModeLayout") else nil
local MotionModule = if Folder ~= nil then Folder:FindFirstChild("SelectModeMotion") else nil

local FOLDER = "SelectAModeSpec"
local ORDER = { "CaptureTheFlagCard", "TeamDeathmatchCard", "FreeForAllCard" }
local CARDS: { [string]: any } = { -- the Figma frame's boxes, board px
	CaptureTheFlagCard = { ModeId = "CaptureTheFlag", QueueId = "QuickCaptureTheFlag", Order = 1, X = 346.08, Title = "CAPTURE\nTHE FLAG" },
	TeamDeathmatchCard = { ModeId = "TeamDeathmatch", QueueId = "QuickTeamDeathmatch", Order = 2, X = 765.6, Title = "TEAM\nDEATHMATCH" },
	FreeForAllCard = { ModeId = "FreeForAll", QueueId = "QuickFreeForAll", Order = 3, X = 1186.08, Title = "FREE\nFOR ALL" },
}
local CARD_Y, CARD_W, CARD_H = 272.16, 393.6, 536.16
local LEADER_TEXT = "Your party leader starts the match"

local function find(root: Instance?, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("GamemodesScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "SelectAMode" then
		return live
	end
	local draft = find(ui, "Drafts.GamemodesScreen_SelectAMode")
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

type Rect = { X: number, Y: number, W: number, H: number }
-- a GuiObject's rect in board px (UIScales at rest = 1), from Size / Position / AnchorPoint
local function boardRect(gui: Instance, inst: Instance): Rect
	local stop = find(gui, "Screen.Board")
	local chain = {}
	local node: Instance? = inst
	while node ~= nil and node ~= stop do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	local r: Rect = { X = 0, Y = 0, W = 1920, H = 1080 }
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

type Rig = { Gui: ScreenGui, Folder: Folder, Binder: any, Calls: { string }, Party: { [string]: any }, Server: number }
local Binder: any = nil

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
	local party: { [string]: any } = { InParty = false, IsLeader = false, Members = { { UserId = 156, Leader = false, Me = true } } }
	local actions = {
		Queue = function(card: GuiObject, queueId: string): boolean
			table.insert(calls, "Queue " .. card.Name .. " " .. tostring(queueId))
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
	local env = {
		Party = function(): any
			return party
		end,
		UserId = function(): number
			return 156
		end,
		Soon = function(): any
			return { show = function(button: GuiObject, opts: any)
				table.insert(calls, "Bubble " .. button.Name .. " " .. tostring(if type(opts) == "table" then opts.Text else nil))
			end }
		end,
		OpenParty = function(): boolean
			table.insert(calls, "OpenParty")
			return true
		end,
	}
	return { Gui = gui, Folder = folder, Binder = Binder.bind(gui, actions, env), Calls = calls, Party = party, Server = 1000000 }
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

local function open(r: Rig)
	r.Binder:Reset()
	r.Binder:Prepare()
	r.Binder:PlayEntrance()
	steps(r, 1.2)
end

local function feed(r: Rig, state: any)
	r.Binder:SetMatchmaking(state, r.Server, { Off = false })
end

local function has(list: { string }, text: string): boolean
	for _, s in list do
		if s == text then
			return true
		end
	end
	return false
end

return function(t: TestKit.Context)
	local source = template()
	if source == nil then
		t.skip("SelectAMode (no template: Drafts.GamemodesScreen_SelectAMode or UI.GamemodesScreen with Version SelectAMode)", function() end)
		return
	end
	local gui0 = source :: ScreenGui

	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	local problems: { string } = {}
	local function bad(message: string)
		table.insert(problems, message)
	end
	local function want(label: string, actual: any, expected: any, tol: number?)
		local ok
		if type(expected) == "number" and type(actual) == "number" then
			ok = math.abs(actual - expected) <= (tol or 1e-6)
		else
			ok = actual == expected
		end
		if not ok then
			bad(string.format("%s = %s, expected %s%s", label, tostring(actual), tostring(expected), if tol ~= nil then " +-" .. tostring(tol) else ""))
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
				error(string.format("failed: %d problem(s):\n    %s", #lines, table.concat(lines, "\n    ")), 0)
			end
		end)
	end

	t.describe("the template (Figma 2242:3129)", function()
		it("the ScreenGui, its switches and no Minimal child", function()
			want("Enabled", gui0.Enabled, false)
			want("IgnoreGuiInset", gui0.IgnoreGuiInset, true)
			want("ScreenInsets", gui0.ScreenInsets, Enum.ScreenInsets.DeviceSafeInsets)
			want("ZIndexBehavior", gui0.ZIndexBehavior, Enum.ZIndexBehavior.Sibling)
			for k, v in { Version = "SelectAMode", Design = "SelectAMode", DesignWidth = 1920, DesignHeight = 1080, Matchmaking = true,
				ShowsSearch = true, UiScaleSelf = true, Backdrop = "Squares", HoverStyle = "Outline", OpenShine = true, ClickSplat = false,
				FlyIn = true, SearchChip = true, CloseX = "All", Copy = "Fixed" } do
				want("attribute " .. k, gui0:GetAttribute(k), v)
			end
			want("a Minimal child", gui0:FindFirstChild("Minimal"), nil)
			for _, d in gui0:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					bad("a script in the template: " .. d:GetFullName())
				end
			end
		end)

		it("every part the binder and PartyRow read", function()
			for _, path in { "Backdrop.Squares.Grid", "Screen.Board.Content.Header.Title.Text", "Screen.Board.Content.Header.Title.Shadow",
				"Screen.Board.Content.Header.Underline", "Screen.Board.Content.Cards", "Screen.Board.Content.CloseX", "Screen.Party.Me.Headshot",
				"Screen.Party.Me.Panel", "Screen.Party.InviteBtn.Plus", "Screen.Party.InviteBtn.Panel" } do
				if find(gui0, path) == nil then
					bad("missing " .. path)
				end
			end
			local parties = 0
			for _, d in gui0:GetDescendants() do
				if d.Name == "Party" then
					parties += 1
				end
			end
			want("parts named Party (PartyRow takes the first)", parties, 1)
			want("CloseX class", (find(gui0, "Screen.Board.Content.CloseX") or {}).ClassName, "ImageButton")
			want("InviteBtn class", (find(gui0, "Screen.Party.InviteBtn") or {}).ClassName, "ImageButton")
			want("the overlay's fade", (find(gui0, "Backdrop.Squares.Grid") :: any):FindFirstChildOfClass("UIGradient") ~= nil, true)
		end)

		it("the cards: names, ids, Figma boxes, rest states", function()
			for _, name in ORDER do
				local spec = CARDS[name]
				local c = find(gui0, "Screen.Board.Content.Cards." .. name)
				if c == nil or not c:IsA("ImageButton") then
					bad(name .. " is not an ImageButton")
					continue
				end
				want(name .. " ModeId", c:GetAttribute("ModeId"), spec.ModeId)
				want(name .. " QueueId", c:GetAttribute("QueueId"), spec.QueueId)
				want(name .. " Order", c:GetAttribute("Order"), spec.Order)
				local r = boardRect(gui0, c)
				want(name .. " x", r.X, spec.X, 1)
				want(name .. " y", r.Y, CARD_Y, 1)
				want(name .. " w", r.W, CARD_W, 1)
				want(name .. " h", r.H, CARD_H, 1)
				local body = c:FindFirstChild("Body")
				want(name .. " Body is a CanvasGroup", body ~= nil and body:IsA("CanvasGroup"), true)
				for _, part in { "Art.Picture", "Art.Shade", "Art.Checker", "Art.CheckerFlip", "Art.Shine", "Plate" } do
					if find(body, part) == nil then
						bad(name .. " Body." .. part .. " missing")
					end
				end
				local sel = c:FindFirstChild("Selected")
				want(name .. " Selected hidden at rest", sel ~= nil and sel:IsA("ImageLabel") and sel.ImageTransparency, 1)
				want(name .. " Selected UIScale at rest", sel ~= nil and (sel:FindFirstChild("Scale") :: any).Scale, 0.85)
				want(name .. " SearchGlow hidden", (c:FindFirstChild("SearchGlow") :: any).Visible, false)
				want(name .. " Shine hidden", (find(body, "Art.Shine") :: any).Visible, false)
				want(name .. " SEARCHING hidden", (find(c, "Text.SearchChip") :: any).Visible, false)
				want(name .. " MATCH FOUND! hidden", (find(c, "Text.FoundChip") :: any).Visible, false)
				want(name .. " name", (find(c, "Text.Title.Text") :: any).Text, spec.Title)
				want(name .. " name size", (find(c, "Text.Title.Text") :: any).TextSize, 56)
				want(name .. " ArcadeChip (none on this frame)", find(c, "Text.ArcadeChip"), nil)
			end
			local title = find(gui0, "Screen.Board.Content.Header.Title")
			local tr = boardRect(gui0, title)
			want("title centre x", tr.X + tr.W / 2, 960.5, 1)
			want("title centre y", tr.Y + tr.H / 2, 172, 1)
			want("title text", (title :: any).Text.Text, "SELECT A MODE")
			local xr = boardRect(gui0, find(gui0, "Screen.Board.Content.CloseX"))
			want("X x", xr.X, 1480.32, 1)
			want("X y", xr.Y, 163.78, 1)
			local ur = boardRect(gui0, find(gui0, "Screen.Board.Content.Header.Underline"))
			want("underline x", ur.X, 659, 1)
			want("underline y", ur.Y, 195.73, 1)
		end)

		it("anchors 0.5, 0.5 and every picture set", function()
			for _, d in gui0:GetDescendants() do
				if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
					bad("anchor " .. d:GetFullName())
				end
				if d:IsA("ImageLabel") and d.Name ~= "Headshot" and d.Image == "" then
					bad("no picture: " .. d:GetFullName())
				end
			end
		end)
	end)

	if BinderModule == nil or LayoutModule == nil or MotionModule == nil then
		t.skip("SelectAMode binder (GamemodesController.SelectAMode / SelectModeLayout / SelectModeMotion missing)", function() end)
		return
	end
	Binder = require(BinderModule :: ModuleScript) :: any
	local Layout = require(LayoutModule :: ModuleScript) :: any
	local Motion = require(MotionModule :: ModuleScript) :: any

	t.describe("SelectModeLayout and SelectModeMotion (PLAN S5 / S6)", function()
		it("PC, console, tablet and phone fits", function()
			local pc = Layout.fit(1920, 1080, "PC", 1)
			want("PC board", pc.Board, 1)
			want("PC content", pc.Content, 1)
			want("PC party scale", pc.Party, 1)
			want("PC party x", pc.PartyCenter.X, 94.69, 0.01)
			local wide = Layout.fit(2560, 1080, "PC", 1)
			want("21:9 board", wide.Board, 1)
			want("21:9 party at its board spot", wide.PartyCenter.X, 1280 + (94.69 - 960), 0.01)
			local tv = Layout.fit(1920, 1080, "Console", 1)
			want("TV board", tv.Board, 0.9, 1e-6)
			want("TV content", tv.Content, 1.12, 1e-6)
			local phone = Layout.fit(844, 390, "Phone", 1)
			want("phone: you 64 pt", 125 * phone.Party, 64.4, 0.5)
			want("phone: the party in the left safe area", phone.PartyCenter.X - 125 * phone.Party / 2, 12, 0.01)
			want("phone: names >= 28 pt", 56 * phone.Total, 28, 30)
			local tablet = Layout.fit(1024, 768, "Tablet", 1)
			want("tablet: content <= 90 % of the width", tablet.Total * 1234.08 <= 0.9 * 1024 + 0.01, true)
			-- (11-17 device check) the smallest phone keeps 44 pt targets, a 54 pt X and 14 pt pills; the iPad content clears your column
			local se = Layout.fit(667, 375, "Phone", 1)
			want("iPhone SE: + >= 44 pt", 85 * se.Party >= 44 - 1e-6, true)
			want("iPhone SE: X >= 54 pt", 91 * se.Total * se.CloseXScale >= 54 - 1e-6, true)
			want("iPhone SE: pills >= 14 pt", 27 * se.Total * se.PillScale >= 14 - 1e-6, true)
			want("iPad: the content clears your column", Layout.toScreen(tablet, 346.08, 473.16).X >= 24 + 125 * tablet.Party + 16 - 0.5, true)
			want("detect phone", Layout.detect({ Touch = true, Keyboard = false, Height = 390 }), "Phone")
			want("detect tablet", Layout.detect({ Touch = true, Keyboard = false, Height = 768 }), "Tablet")
			want("detect TV", Layout.detect({ TenFoot = true }), "Console")
			want("UI Scale 1.2 on PC", Layout.fit(1920, 1080, "PC", 1.2).Content, 1.2, 1e-6)
		end)
		it("the plan's numbers", function()
			local T = Motion.T
			want("picture settle from", T.Open.Picture.From, 1.08)
			want("picture settle time", T.Open.Picture.T, 0.40)
			want("title drop", T.Open.LabelDrop.From, -14)
			want("underline from", T.Open.Lines.From, 0.6)
			want("X pop from", T.Open.CloseXPop.From, 0.6)
			want("blur", T.Open.Blur.To, 12)
			want("overlay sweep", T.Open.Overlay.T, 0.36)
			want("card stagger", T.Open.CardStagger, 0.06)
			want("Selected pop", T.Hover.SelectedPop.S, "RobloxBack")
			want("X hover", T.CloseXHover.To, 1.08)
			want("close total", T.Close.Total, 0.32)
			want("fly total", T.Close.FlyTotal, 0.42)
			want("leader bubble hold", T.LeaderBubble.Hold, 1.35)
			want("the engine is GamemodesMotion's", type(Motion.clock), "function")
		end)
	end)

	t.describe("the binder", function()
		it("binds: Design SelectAMode, StayOpen, every method the controller calls", function()
			local r = rig()
			local b = r.Binder
			want("Design", b.Design, "SelectAMode")
			want("StayOpen", b.StayOpen, true)
			for _, m in { "SetHeadshot", "SetRotation", "SetVersion", "SetSearching", "SetMatchmaking", "SetProfile", "SetPreferred", "Reset",
				"Prepare", "PlayEntrance", "Step", "GetDefault", "Press", "Key", "HandleBack", "Inspect", "Destroy", "SetDevice", "Hover", "Focus", "SetParty" } do
				if type(b[m]) ~= "function" then
					bad("no :" .. m .. "()")
				end
			end
			b:SetHeadshot("rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			want("headshot", (find(r.Gui, "Screen.Party.Me.Headshot") :: any).Image, "rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150")
			b:SetRotation(nil, r.Server)
			b:SetVersion("v1")
			b:SetProfile(1, 0, 1)
			b:SetPreferred(nil)
			want("default (G7)", b:GetDefault().Name, "TeamDeathmatchCard")
			done(r)
		end)

		it("the open (M1): overlay sweep, pictures settle, X pops, then everything at rest", function()
			local r = rig()
			r.Binder:Reset()
			r.Binder:Prepare()
			local v0 = r.Binder:Inspect()
			want("overlay at Prepare", v0.Overlay, 0)
			want("picture at Prepare", v0.Cards.CaptureTheFlagCard.Picture, 1.08, 1e-3)
			want("X at Prepare", v0.CloseXScale, 0.6, 1e-3)
			want("cards hidden at Prepare", v0.Cards.FreeForAllCard.Alpha, 0)
			r.Binder:PlayEntrance()
			steps(r, 0.2)
			local v1 = r.Binder:Inspect()
			want("FFA starts later than CTF", v1.Cards.FreeForAllCard.Alpha < v1.Cards.CaptureTheFlagCard.Alpha, true)
			steps(r, 1.0)
			local v2 = r.Binder:Inspect()
			want("phase", v2.Phase, "Open")
			want("overlay", v2.Overlay, 1, 1e-3)
			want("X", v2.CloseX, true)
			want("X scale", v2.CloseXScale, 1, 1e-3)
			for _, name in ORDER do
				want(name .. " alpha", v2.Cards[name].Alpha, 1, 1e-3)
				want(name .. " picture", v2.Cards[name].Picture, 1, 1e-3)
				want(name .. " chip", v2.Cards[name].Chip, "NONE")
			end
			local fade = (find(r.Gui, "Backdrop.Squares.Grid") :: any):FindFirstChildOfClass("UIGradient")
			want("overlay gradient home x", fade.Offset.X, 0, 1e-3)
			want("overlay gradient home y", fade.Offset.Y, 0, 1e-3)
			-- nothing moves at rest
			local before = (find(r.Gui, "Screen.Board.Content.Cards.TeamDeathmatchCard") :: any).Position
			steps(r, 1)
			want("at rest", (find(r.Gui, "Screen.Board.Content.Cards.TeamDeathmatchCard") :: any).Position, before)
			done(r)
		end)

		it("hover and pad focus wear the Selected plate (M2); your X grows (M8); no ink (D8)", function()
			local r = rig()
			open(r)
			r.Binder:Hover("FreeForAllCard")
			steps(r, 0.3)
			local v = r.Binder:Inspect()
			want("FFA Selected", v.Cards.FreeForAllCard.Selected, 1, 1e-3)
			want("FFA Body faded", v.Cards.FreeForAllCard.Body, 0, 1e-3)
			want("FFA x1.04", v.Cards.FreeForAllCard.Scale, 1.04, 1e-3)
			r.Binder:Hover("CloseX")
			steps(r, 0.3)
			v = r.Binder:Inspect()
			want("X x1.08", v.CloseXScale, 1.08, 1e-3)
			want("FFA back", v.Cards.FreeForAllCard.Selected, 0, 1e-3)
			r.Binder:Hover(nil)
			r.Binder:Focus("CaptureTheFlagCard")
			steps(r, 0.3)
			want("pad focus = Selected", r.Binder:Inspect().Cards.CaptureTheFlagCard.Selected, 1, 1e-3)
			r.Binder:Press("CaptureTheFlagCard")
			steps(r, 0.5)
			want("no ink", r.Binder:Inspect().Inks, 0)
			done(r)
		end)

		it("press queues (M4), the searched card cancels, another switches, SEARCHING m:ss + ring, MATCH FOUND!", function()
			local r = rig()
			open(r)
			r.Binder:Press("TeamDeathmatchCard")
			steps(r, 0.06)
			want("not before 0.12 s", #r.Calls, 0)
			steps(r, 0.2)
			want("queued", has(r.Calls, "Queue TeamDeathmatchCard QuickTeamDeathmatch"), true)
			feed(r, { State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = r.Server - 65 })
			steps(r, 0.5)
			local v = r.Binder:Inspect()
			want("search card", v.SearchCard, "TeamDeathmatchCard")
			want("chip", v.Cards.TeamDeathmatchCard.Chip, "SEARCHING")
			want("clock", v.Cards.TeamDeathmatchCard.Clock, "1:05")
			want("ring", v.Cards.TeamDeathmatchCard.Ring, 1, 1e-3)
			want("pill shown", (find(r.Gui, "Screen.Board.Content.Cards.TeamDeathmatchCard.Text.SearchChip") :: any).Visible, true)
			r.Binder:Press("TeamDeathmatchCard")
			steps(r, 0.3)
			want("cancel", has(r.Calls, "Cancel"), true)
			r.Binder:Press("FreeForAllCard")
			steps(r, 0.7)
			want("switch", has(r.Calls, "Queue FreeForAllCard QuickFreeForAll"), true)
			feed(r, { State = "Found", QueueId = "QuickFreeForAll", StartedAt = r.Server - 3 })
			steps(r, 0.5)
			v = r.Binder:Inspect()
			want("found", v.Found, true)
			want("found chip", v.Cards.FreeForAllCard.Chip, "FOUND")
			done(r)
		end)

		it("a party member gets the leader-only bubble and no queue (M12)", function()
			local r = rig()
			r.Party.InParty, r.Party.IsLeader = true, false
			open(r)
			r.Binder:Press("CaptureTheFlagCard")
			steps(r, 0.3)
			want("bubble", has(r.Calls, "Bubble CaptureTheFlagCard " .. LEADER_TEXT), true)
			for _, c in r.Calls do
				if string.sub(c, 1, 5) == "Queue" then
					bad("queued as a member: " .. c)
				end
			end
			done(r)
		end)

		it("closes on the X and a mouse click on the empty backdrop; a tap there does nothing (D7)", function()
			local r = rig()
			open(r)
			want("tap ignored", r.Binder:Press("Backdrop", "Touch"), false)
			want("X closes", r.Binder:Press("CloseX"), true)
			steps(r, 0.5)
			want("Back", has(r.Calls, "Back"), true)
			done(r)
			local r2 = rig()
			open(r2)
			want("mouse closes", r2.Binder:Press("Backdrop", "Mouse"), true)
			steps(r2, 0.5)
			want("Back (backdrop)", has(r2.Calls, "Back"), true)
			done(r2)
		end)

		it("Matchmaking = false says Soon!", function()
			local r = rig(function(gui)
				gui:SetAttribute("Matchmaking", false)
			end)
			open(r)
			r.Binder:Press("CaptureTheFlagCard")
			steps(r, 0.3)
			want("Soon", has(r.Calls, "Soon CaptureTheFlagCard"), true)
			done(r)
		end)

		it("the party column (D12): friends above you, + on top, your crown; + hides at 4", function()
			local r = rig()
			open(r)
			r.Binder:SetParty({ { UserId = 156, Leader = true }, { UserId = 1 }, { UserId = 2 } }, 156)
			steps(r, 0.5)
			local party = find(r.Gui, "Screen.Party")
			local me, m2, m3, plus = party.Me, party:FindFirstChild("PartyMember2"), party:FindFirstChild("PartyMember3"), party.InviteBtn
			want("member 2", m2 ~= nil, true)
			want("member 3", m3 ~= nil, true)
			if m2 ~= nil and m3 ~= nil then
				want("member 2 size (the + square's)", m2.Size.X.Offset, 85)
				want("member 2 right above you", m2.Position.Y.Offset, plus.Position.Y.Offset + 2 * 94, 0.01)
				want("member 3 above member 2", m3.Position.Y.Offset, m2.Position.Y.Offset - 94, 0.01)
				want("+ on top", plus.Position.Y.Offset < m3.Position.Y.Offset, true)
				want("same column", m2.Position.X, plus.Position.X)
			end
			want("your crown", me:FindFirstChild("PartyCrown") ~= nil, true)
			local v = r.Binder:Inspect()
			want("heads", v.Party.Heads, 3)
			want("+", v.Party.Plus, true)
			r.Binder:SetParty({ { UserId = 156, Leader = true }, { UserId = 1 }, { UserId = 2 }, { UserId = 3 } }, 156)
			steps(r, 0.5)
			want("+ hidden at 4", r.Binder:Inspect().Party.Plus, false)
			done(r)
		end)

		it("every device: the X shows everywhere, the party column scales", function()
			local r = rig()
			open(r)
			for _, kind in { "PC", "Console", "Tablet", "Phone" } do
				want(kind, r.Binder:SetDevice(kind), kind)
				local v = r.Binder:Inspect()
				want(kind .. " X", v.CloseX, true)
				want(kind .. " party scale", type(v.PartyScale), "number")
			end
			r.Binder:SetDevice(nil)
			done(r)
		end)

		it("Destroy leaves the template clean", function()
			local r = rig()
			open(r)
			r.Binder:SetParty({ { UserId = 156, Leader = true }, { UserId = 1 } }, 156)
			steps(r, 0.2)
			r.Binder:Destroy()
			want("members gone", find(r.Gui, "Screen.Party.PartyMember2"), nil)
			r.Folder:Destroy()
		end)
	end)
end

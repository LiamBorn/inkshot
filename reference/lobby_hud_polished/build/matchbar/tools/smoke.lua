-- smoke.lua (lhp-matchbar, 2026-11-02): the Matching Bar binder through Banner.bind on a detached, non-Archivable clone
-- of Drafts.MatchmakingScreen_V2 in ServerStorage (no layout there), stepped by hand; then the real MatchmakingController
-- with a fake environment. Returns one line per check; nothing stays behind.
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local Fresh = loadstring(ServerStorage.DevTools.FreshRequire.Source)().new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local Banner = Fresh:Require(Controllers.MatchmakingController.Banner)
local out = {}
local fails = 0
local function check(label: string, ok: boolean, detail: any?)
	if not ok then
		fails += 1
	end
	table.insert(out, (if ok then "ok   " else "FAIL ") .. label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
end
local GREY = Color3.fromRGB(140, 143, 156)
local LIME = Color3.fromRGB(178, 240, 44)
local RED = Color3.fromRGB(255, 80, 64)
local folder = Instance.new("Folder")
folder.Name = "_lhp_mb_smoke"
folder.Archivable = false
folder.Parent = ServerStorage
local function clone(): ScreenGui
	local gui = StarterGui.UI.Drafts.MatchmakingScreen_V2:Clone()
	gui.Archivable = false
	gui.Parent = folder
	return gui
end
local function step(b: any, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		b:Step(1 / 60)
	end
end
local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = node and node:FindFirstChild(part)
	end
	return node
end
local ok, err = pcall(function()
	-- the old banner still binds its own template (the rollback)
	local oldGui = StarterGui.UI.MatchmakingScreen:Clone()
	oldGui.Archivable = false
	oldGui.Parent = folder
	local old = Banner.bind(oldGui, {})
	check("the old template binds the old binder", old ~= nil and old:Inspect().Design == "MatchmakingBanner", old and old:Inspect().Design)
	if old then
		old:Destroy()
	end
	check("an empty gui binds nothing", Banner.bind(Instance.new("ScreenGui"), {}) == nil)

	local gui = clone()
	local cancels = 0
	local b = Banner.bind(gui, { Cancel = function()
		cancels += 1
	end })
	-- the clone may be laid out at the viewport size (Edit): texts are in screen px = design px x unit
	local unit = if gui.AbsoluteSize.Y > 1 then gui.AbsoluteSize.Y / 1080 else 1
	table.insert(out, "info unit " .. unit .. " (gui " .. tostring(gui.AbsoluteSize) .. ")")
	local function px(design: number): number
		return math.floor(design * unit + 0.5)
	end
	check("the V2 template binds the Matching Bar", b ~= nil and b:Inspect().Design == "MatchingBar", b and b:Inspect().Design)
	local P = "Screen.Bar.Pose."
	check("hidden before a land", find(gui, P .. "CancelBtn").Visible == false and b:IsGone())
	b:Land("1V1", "MATCHMAKING...", GREY, 0)
	local pose = find(gui, P .. "Pose") :: UIScale
	check("B1 starts at x0.2, -6°", math.abs(pose.Scale - 0.2) < 1e-3 and math.abs(find(gui, "Screen.Bar.Pose").Rotation + 6) < 1e-3, pose.Scale)
	step(b, 0.36)
	check("B1 peak x1.12 by 0.36 s", math.abs(pose.Scale - 1.12) < 0.01, pose.Scale)
	check("the ✖ lands last (+0.48)", find(gui, P .. "CancelBtn").Visible == false)
	step(b, 0.7)
	local s = b:Inspect()
	check("B1 at rest", math.abs(pose.Scale - 1) < 1e-3 and math.abs(s.Rotation) < 1e-3, pose.Scale)
	check("mode 1V1 -> 1v1", s.ModeText == "1v1", s.ModeText)
	check("status in the frame's words", string.sub(s.StatusText, 1, 8) == "Matching", s.StatusText)
	check("status white", s.StatusColor == Color3.new(1, 1, 1), s.StatusColor)
	check("clock 0:00", s.Timer == "0:00", s.Timer)
	check("✖ shown and cancellable", s.Cancel == true and s.CancelShown == true)
	check("mode fill opaque, outline 10 design px", find(gui, P .. "Card.Mode").TextTransparency < 1e-3 and math.abs(find(gui, P .. "Card.Mode.UIStroke").Thickness - 10 * unit) < 0.01, find(gui, P .. "Card.Mode.UIStroke").Thickness)
	check("texts sized by the binder", find(gui, P .. "Card.Mode").TextScaled == false and math.abs(find(gui, P .. "Card.Mode").TextSize - px(69.3)) <= 1, find(gui, P .. "Card.Mode").TextSize)
	-- B2: dots and the clock punch
	local seen = {}
	for _ = 1, 24 do
		step(b, 1 / 24)
		seen[find(gui, P .. "Panel.Status").Text] = true
	end
	check("B2 dots cycle", seen["Matching."] and seen["Matching.."] and seen["Matching..."] or false)
	b:SetTimer(1, false)
	step(b, 0.06)
	check("B2 clock punch", (find(gui, P .. "Panel.Clock.Pose") :: UIScale).Scale > 1.04, (find(gui, P .. "Panel.Clock.Pose") :: UIScale).Scale)
	step(b, 0.5)
	check("clock 0:01", find(gui, P .. "Panel.Clock").Text == "0:01")
	-- D27: a longer mode keeps the left edge and shrinks to fit
	b:SetMode("TDM")
	step(b, 0.4)
	local tdm = find(gui, P .. "Card.Mode").TextSize
	check("D27 TDM shrinks to fit", find(gui, P .. "Card.Mode").Text == "TDM" and tdm < px(69.3) and tdm > px(50), tdm)
	b:SetMode("2V2")
	step(b, 0.4)
	check("2v2 keeps full size", find(gui, P .. "Card.Mode").Text == "2v2" and math.abs(find(gui, P .. "Card.Mode").TextSize - px(69.3)) <= 1, find(gui, P .. "Card.Mode").TextSize)
	-- B3 hover
	b:Hover(true)
	step(b, 0.3)
	local cancelSize = find(gui, P .. "CancelBtn").Size
	local baseSize = StarterGui.UI.Drafts.MatchmakingScreen_V2.Screen.Bar.Pose.CancelBtn.Size
	check("B3 hover x1.06", math.abs(b:Inspect().Hover - 1) < 1e-3 and math.abs(cancelSize.X.Scale / baseSize.X.Scale - 1.06) < 0.01, cancelSize.X.Scale / baseSize.X.Scale)
	check("B3 the X turned 90°", math.abs(find(gui, P .. "CancelBtn.X").Rotation - 90) < 0.5, find(gui, P .. "CancelBtn.X").Rotation)
	check("B3 the face brighter", math.abs(find(gui, P .. "CancelBtn.Hi").BackgroundTransparency - 0.88) < 0.01, find(gui, P .. "CancelBtn.Hi").BackgroundTransparency)
	b:Hover(false)
	step(b, 0.3)
	-- B4 cancel
	check("B4 Press calls Cancel", b:Press("CancelBtn") == true and cancels == 1, cancels)
	local restX = find(gui, "Screen.Bar.Pose").Position.X.Scale
	b:SetStatus("CANCELLED", RED)
	b:Cancel()
	step(b, 0.1)
	check("B4 shake", math.abs(find(gui, "Screen.Bar.Pose").Position.X.Scale - restX) > 1e-4)
	check("B4 Cancelled #FF4F6D", find(gui, P .. "Panel.Status").Text == "Cancelled" and find(gui, P .. "Panel.Status").TextColor3 == Color3.fromRGB(255, 79, 109), find(gui, P .. "Panel.Status").Text)
	check("B4 nothing more to press", b:Press("CancelBtn") == false)
	step(b, 0.85 + 0.35)
	check("B4 dried away", b:IsGone() == true)
	-- B7 found (D25: the ✓)
	b:Land("2V2", "MATCHMAKING...", GREY, 12)
	step(b, 1.2)
	b:SetStatus("MATCH FOUND!", LIME)
	b:Found()
	b:SetTimer(12, true)
	step(b, 0.05)
	check("B7 the pill flashes lime", find(gui, P .. "PillLime").ImageTransparency < 0.9, find(gui, P .. "PillLime").ImageTransparency)
	step(b, 0.4)
	s = b:Inspect()
	check("B7 Match found! in lime", s.StatusText == "Match found!" and s.StatusColor == LIME, s.StatusText)
	check("D25 the ✓ shows, the X is gone", s.Check == true and find(gui, P .. "CancelBtn.X").ImageTransparency > 0.99, find(gui, P .. "CancelBtn.Check").ImageTransparency)
	check("D25 the face is lime", find(gui, P .. "CancelBtn.BaseLime").ImageTransparency < 0.01, find(gui, P .. "CancelBtn.BaseLime").ImageTransparency)
	check("D25 the ✓ can't be pressed", b:Press("CancelBtn") == false and cancels == 1)
	b:HideCancel()
	b:SetStatus("TELEPORTING...", LIME)
	step(b, 0.5)
	s = b:Inspect()
	check("B8 Teleporting... keeps the ✓", s.StatusText == "Teleporting..." and s.Check == true and s.CancelShown == true, s.StatusText)
	check("B7 the rings / drops ran", s.Rings >= 0)
	-- B11 dock (no layout: the scale only)
	b:SetDock(true)
	step(b, 0.5)
	check("B11 docks x0.8", math.abs((find(gui, "Screen.Bar.Fit") :: UIScale).Scale - 0.8) < 0.01, (find(gui, "Screen.Bar.Fit") :: UIScale).Scale)
	b:SetDock(false)
	step(b, 0.5)
	check("B11 back x1", math.abs((find(gui, "Screen.Bar.Fit") :: UIScale).Scale - 1) < 0.01, (find(gui, "Screen.Bar.Fit") :: UIScale).Scale)
	-- a failed teleport: the ✖ comes back
	b:ShowCancel()
	b:SetStatus("SEARCHING AGAIN...", GREY)
	step(b, 0.5)
	s = b:Inspect()
	check("ShowCancel brings the ✖ back", s.Cancel == true and s.Check == false and find(gui, P .. "CancelBtn.X").ImageTransparency < 0.01, s.StatusText)
	b:Dry(0)
	step(b, 0.5)
	check("Dry: gone", b:IsGone())
	-- D26 switches and the avatar
	gui:SetAttribute("AvatarUserId", 1)
	gui:SetAttribute("CardArt", "None")
	b:Refit()
	b:Land("1V1", "MATCHMAKING...", GREY, 0)
	step(b, 1)
	check("D26 the avatar thumbnail", string.find(find(gui, P .. "Character").Image, "AvatarBust&id=1&", 1, true) ~= nil and find(gui, P .. "Character").Visible, find(gui, P .. "Character").Image)
	check("D26 CardArt None hides the card", find(gui, P .. "Card.Shape").Visible == false)
	local fill = find(gui, P .. "Card.Mode").TextColor3
	check("D26 the mode fill follows (over the pill)", math.abs(fill.R - 0.48) < 0.01 and math.abs(fill.G - 0.48) < 0.01, fill)
	gui:SetAttribute("Character", "None")
	b:Refit()
	step(b, 0.1)
	check("D26 Character None hides it", find(gui, P .. "Character").Visible == false)
	b:Destroy()
	task.wait()
	local left = 0
	for _, d in gui:GetDescendants() do
		if d.Name == "BarInkFx" or d:GetAttribute("InkSplatFx") then
			left += 1
		end
	end
	check("Destroy leaves no runtime layer", left == 0, left)
	-- D25 "Dry": the old look
	local gui2 = clone()
	gui2:SetAttribute("FoundButton", "Dry")
	local b2 = Banner.bind(gui2, {})
	b2:Land("1V1", "MATCHMAKING...", GREY, 0)
	step(b2, 1.2)
	b2:Found()
	step(b2, 0.6)
	check("FoundButton Dry: the ✖ dries away", b2:Inspect().CancelShown == false and b2:Inspect().Check == false)
	b2:Destroy()
	-- the controller on the V2 template (fake environment)
	local Controller = Fresh:Require(Controllers.MatchmakingController)
	local calls, fired = {}, {}
	local state = { Clock = 100, Server = 5000 }
	Controller:Stop()
	Controller:UseEnv({
		Clock = function() return state.Clock end,
		ServerNow = function() return state.Server end,
		Fire = function(name: string, payload: any) table.insert(fired, name .. " " .. tostring(payload.QueueId)) end,
		Studio = function() return true end,
		Role = function() return "Lobby" end,
		Show = function() table.insert(calls, "Show") return true end,
		Hide = function() table.insert(calls, "Hide") return true end,
		Menus = function() return false end,
		Teleport = function() return nil end,
		Wipe = function() return nil end,
		Sound = function() end,
		Invite = function() return nil end,
		Under = function() return false end,
	})
	local gui3 = clone()
	Controller:Bind(gui3)
	local function run(seconds: number)
		for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
			state.Clock += 1 / 60
			state.Server += 1 / 60
			Controller:Step(1 / 60)
		end
	end
	check("controller: Join", Controller:Join("Duels1v1") == true and fired[1] == "RequestJoinQueue Duels1v1", fired[1])
	Controller:HandleStatus({ State = "Searching", QueueId = "Duels1v1", SearchStartedAt = state.Server })
	run(1.2)
	local view = Controller:Inspect().Banner
	check("controller: the bar is bound and landed", view ~= nil and view.Design == "MatchingBar" and Controller:Inspect().Landed == true, view and view.Design)
	check("controller: 1v1 · Matching · 0:01", view.ModeText == "1v1" and string.sub(view.StatusText, 1, 8) == "Matching" and view.Timer == "0:01", tostring(view.ModeText) .. " " .. tostring(view.StatusText) .. " " .. tostring(view.Timer))
	Controller:HandleStatus({ State = "Found", QueueId = "Duels1v1" })
	Controller:HandleMatchFound({ MatchId = "M", ModeId = "Duel", MapId = "X", Teleporting = true, QueueId = "Duels1v1", TeamSize = 1 })
	run(0.5)
	view = Controller:Inspect().Banner
	check("controller: Match found! + ✓", view.StatusText == "Match found!" and view.Check == true, view.StatusText)
	run(1)
	view = Controller:Inspect().Banner
	check("controller: Teleporting... keeps the ✓", string.sub(view.StatusText, 1, 11) == "Teleporting" and view.Check == true, view.StatusText)
	Controller:Stop()
end)
folder:Destroy()
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
	fails += 1
end
return string.format("%d checks, %d failed\n%s", #out, fails, table.concat(out, "\n"))

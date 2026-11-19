-- Select A Mode device checks (2026-11-17): the live template's clone, bound by SelectAMode in an Edit preview
-- (StarterGui.SAM_Device, non-Archivable), drawn at each device's size (gui attribute PreviewSize + SetDevice). For every
-- size: the drawn parts against the device screen (on screen; inside the 90 % title-safe area on TV), your column vs the
-- content block (no overlap, also with a party of 4), touch targets (>= 44 pt on touch), text sizes in pt. Then the TV pad
-- graph (NextSelection links, the default focus, focus looks, A and B). State stays in _G.SAM_D for the captures.
local SG = game:GetService("StarterGui")
local old = SG:FindFirstChild("SAM_Device")
if old then
	old:Destroy()
end
local gui = SG.UI.GamemodesScreen:Clone()
gui.Name = "SAM_Device"
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 100
gui.Parent = SG
local GC = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.GamemodesController
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local Bind = F.new():Require(GC.SelectAMode)
local log = {}
local actions = {
	Queue = function(_, q) table.insert(log, "Queue " .. tostring(q)) end,
	Cancel = function() table.insert(log, "Cancel") end,
	Join = function() end,
	Soon = function() end,
	Back = function() table.insert(log, "Back") end,
}
local env = {
	Party = function() return { Members = { { UserId = 1, Leader = true } }, InParty = false, IsLeader = true } end,
	UserId = function() return 1 end,
	Soon = function() return { show = function() end } end,
	OpenParty = function() table.insert(log, "OpenParty") return true end,
}
local b = Bind.bind(gui, actions, env)
local function run(t)
	for _ = 1, math.ceil(t * 60) do
		b:Step(1 / 60, 1000)
	end
end
_G.SAM_D = { gui = gui, b = b, run = run, log = log }

local screen = gui.Screen
local content = screen.Board.Content
local cards = content.Cards
local party = screen.Party
local function rect(g: GuiObject)
	local o = screen.AbsolutePosition
	return { X = g.AbsolutePosition.X - o.X, Y = g.AbsolutePosition.Y - o.Y, W = g.AbsoluteSize.X, H = g.AbsoluteSize.Y }
end
local function overlap(a, c)
	return a.X < c.X + c.W - 0.5 and c.X < a.X + a.W - 0.5 and a.Y < c.Y + c.H - 0.5 and c.Y < a.Y + a.H - 0.5
end
local function open(kind: string, W: number, H: number)
	gui:SetAttribute("PreviewSize", Vector2.new(W, H))
	b:SetDevice(kind)
	b:SetParty({ { UserId = 1, Leader = true } }, 1)
	b:Reset()
	b:Prepare()
	b:PlayEntrance()
	run(1.2)
end
local DEVICES = {
	{ "Phone", 667, 375, "iPhone SE" }, { "Phone", 750, 369, "iPhone 14 safe area" }, { "Phone", 800, 360, "Android 20:9" },
	{ "Tablet", 1024, 768, "iPad" }, { "Console", 1138, 640, "TV 16:9" }, { "PC", 1138, 640, "PC 16:9" },
}
local out = {}
for _, d in DEVICES do
	local kind, W, H, label = d[1], d[2], d[3], d[4]
	open(kind, W, H)
	task.wait()
	local v = b:Inspect()
	local total = (v.Board or 0) * (v.Content or 0)
	local r = {
		Title = rect(content.Header.Title.Text), Underline = rect(content.Header.Underline), X = rect(content.CloseX),
		CTF = rect(cards.CaptureTheFlagCard), TDM = rect(cards.TeamDeathmatchCard), FFA = rect(cards.FreeForAllCard),
		Me = rect(party.Me), Plus = rect(party.InviteBtn),
	}
	local probs = {}
	local safe = if kind == "Console" then 0.05 else 0
	local function onScreen(name, q)
		if q.X < W * safe - 0.5 or q.Y < H * safe - 0.5 or q.X + q.W > W * (1 - safe) + 0.5 or q.Y + q.H > H * (1 - safe) + 0.5 then
			table.insert(probs, string.format("%s off %s (%.0f,%.0f %.0fx%.0f)", name, if safe > 0 then "title-safe" else "screen", q.X, q.Y, q.W, q.H))
		end
	end
	for name, q in r do
		onScreen(name, q)
	end
	for _, a in { "Me", "Plus" } do
		for _, c in { "Title", "Underline", "X", "CTF", "TDM", "FFA" } do
			if overlap(r[a], r[c]) then
				table.insert(probs, a .. " overlaps " .. c)
			end
		end
	end
	local touch = kind == "Phone" or kind == "Tablet"
	local xs = math.min(r.X.W, r.X.H)
	if touch then
		for name, size in { X = xs, Plus = r.Plus.W, You = r.Me.W, Card = r.CTF.W } do
			if size < 44 then
				table.insert(probs, string.format("%s %.0f pt < 44", name, size))
			end
		end
	end
	-- a party of 4 (you + 3): the column's top square stays on screen and clear of the content block
	b:SetParty({ { UserId = 1, Leader = true }, { UserId = 2 }, { UserId = 3 }, { UserId = 4 } }, 1)
	run(0.5)
	task.wait()
	local top = party:FindFirstChild("PartyMember4") or party:FindFirstChild("PartyMember3")
	local topR = if top ~= nil then rect(top) else nil
	if topR ~= nil then
		onScreen("4th head", topR)
		for _, c in { "Title", "X", "CTF" } do
			if overlap(topR, r[c]) then
				table.insert(probs, "4th head overlaps " .. c)
			end
		end
	else
		table.insert(probs, "no 4th head")
	end
	table.insert(out, string.format("%-7s %-20s %4dx%-4d board %.3f content %.3f | card %.0fx%.0f, X %.0f, + %.0f, you %.0f, party top y %s | names %.1f pt, pills %.1f pt, title %.1f pt | %s",
		kind, label, W, H, v.Board, v.Content, r.CTF.W, r.CTF.H, xs, r.Plus.W, r.Me.W, if topR then string.format("%.0f", topR.Y) else "-",
		56 * total, 27 * total, 68 * total, if #probs == 0 then "OK" else table.concat(probs, "; ")))
end

-- TV: the pad graph and the focus looks
open("Console", 1138, 640)
local function nm(o)
	return if o ~= nil then o.Name else "nil"
end
local links = {}
for _, n in { "CaptureTheFlagCard", "TeamDeathmatchCard", "FreeForAllCard" } do
	local c = cards[n]
	table.insert(links, string.format("%s <%s >%s ^%s v%s", n, nm(c.NextSelectionLeft), nm(c.NextSelectionRight), nm(c.NextSelectionUp), nm(c.NextSelectionDown)))
end
local x = content.CloseX
table.insert(links, string.format("CloseX <%s >%s ^%s v%s", nm(x.NextSelectionLeft), nm(x.NextSelectionRight), nm(x.NextSelectionUp), nm(x.NextSelectionDown)))
local p = party.InviteBtn
table.insert(links, string.format("InviteBtn <%s >%s ^%s v%s", nm(p.NextSelectionLeft), nm(p.NextSelectionRight), nm(p.NextSelectionUp), nm(p.NextSelectionDown)))
table.insert(out, "TV pad graph: " .. table.concat(links, " | ") .. " | default " .. b:GetDefault().Name .. " | selectable: X " .. tostring(x.Selectable) .. ", + " .. tostring(p.Selectable))
b:Focus("TeamDeathmatchCard")
run(0.3)
local f1 = b:Inspect().Cards.TeamDeathmatchCard.Selected
b:Focus("CloseX")
run(0.3)
local f2 = b:Inspect().CloseXScale
b:Focus("InviteBtn")
run(0.3)
local f3 = string.format("+ Selected %.2f, turned %.0f deg", 1 - (p:FindFirstChild("Selected") :: ImageLabel).ImageTransparency, p.Plus.Rotation)
b:Focus("TeamDeathmatchCard")
run(0.3)
table.clear(log)
b:Key("Play")
run(0.3)
local a1 = table.concat(log, ",")
b:HandleBack()
run(0.5)
table.insert(out, string.format("TV focus: TDM Selected %.2f | X x%.2f | %s | A on TDM -> %s | B -> %s (phase %s)", f1, f2, f3, a1, table.concat(log, ","), b:Inspect().Phase))
return table.concat(out, "\n")

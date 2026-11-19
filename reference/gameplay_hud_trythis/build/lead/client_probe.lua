-- client_probe.lua (lead, 2026-10-19): the live Trythis HUD in a playtest (Client datamodel), read-only.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui", 5)
local out = {}
local function add(...)
	local parts = {}
	for _, v in { ... } do
		table.insert(parts, tostring(v))
	end
	table.insert(out, table.concat(parts, " "))
end
local gui = pg and pg:FindFirstChild("GameplayHUDScreen")
add("phase", game:GetService("ReplicatedStorage"):GetAttribute("MatchPhase"), "deployed", player:GetAttribute("Deployed"), "combatant", player:GetAttribute("CombatantId"))
add("viewport", workspace.CurrentCamera and tostring(workspace.CurrentCamera.ViewportSize))
if gui == nil then
	add("no GameplayHUDScreen in PlayerGui")
	return table.concat(out, "\n")
end
add("hud enabled", gui.Enabled, "Layout", gui:GetAttribute("Layout"), "Design", gui:GetAttribute("Design"), "Version", gui:GetAttribute("Version"))
local screen = gui:FindFirstChild("Screen")
local function vis(path)
	local node = screen
	for name in string.gmatch(path, "[^%.]+") do
		node = node and node:FindFirstChild(name)
	end
	if node == nil then
		return "missing"
	end
	return if node:IsA("GuiObject") then tostring(node.Visible) else "n/a"
end
add("Top", vis("Top"), "TimerPill", vis("Top.TimerPill"), "Leading", vis("Leading"), "LeadingR", vis("LeadingR"), "Minimap", vis("Minimap"), "KeyBar", vis("KeyBar"), "KillFeed", vis("KillFeed"))
local time = screen and screen:FindFirstChild("Top") and screen.Top.TimerPill.Time.Text.Text
add("time label", time)
local shownCards = 0
for _, side in { "Ally", "Enemy" } do
	for i = 1, 10 do
		local c = screen.Top[side]:FindFirstChild(side .. i)
		if c and c.Visible then
			shownCards += 1
		end
	end
end
add("cards shown", shownCards)
local clip = screen.Minimap:FindFirstChild("MapScreen") and screen.Minimap.MapScreen:FindFirstChild("MapClip")
add("map clip children", clip and #clip:GetChildren(), "first", clip and clip:GetChildren()[1] and clip:GetChildren()[1].Name)
local feed = screen:FindFirstChild("KillFeed")
local rows = 0
if feed then
	for _, d in feed:GetDescendants() do
		if d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.X > 4 and d.Name:find("Row") then
			rows += 1
		end
	end
end
add("feed rows (named Row*, visible)", rows, "LeadInset", feed and feed:GetAttribute("LeadInset"))
local cross = screen:FindFirstChild("Crosshair")
local arc = 0
if cross then
	for _, d in cross:GetDescendants() do
		if d.Name:sub(1, 3) == "Arc" then
			arc += 1
		end
	end
end
add("arc parts", arc, "GaugeStyle", cross and cross:GetAttribute("GaugeStyle"))
local keys = {}
for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do
	local b = screen.KeyBar:FindFirstChild(name)
	table.insert(keys, name .. "=" .. (if b then (b.Visible and b.Keycap.Key.Text or "hidden") else "missing"))
end
add("keys", table.concat(keys, " "))
-- the binder's own view
local ok, info = pcall(function()
	return player.PlayerScripts.Client.Controllers.UIController.DevBridge:Invoke("Inspect")
end)
if ok and type(info) == "table" then
	local function find(t, depth)
		if depth > 4 or type(t) ~= "table" then
			return nil
		end
		if t.Trythis ~= nil then
			return t.Trythis
		end
		for _, v in t do
			local r = find(v, depth + 1)
			if r ~= nil then
				return r
			end
		end
		return nil
	end
	local tr = find(info, 0)
	if tr ~= nil then
		add("Trythis inspect: time", tr.Time, "colour", tr.ClockColor, "scores", tr.Scores and table.concat(tr.Scores, ":"), "share", tr.Share, "lead", tr.Leading, "inset", tr.LeadInset, "grenade", tr.Grenade and tostring(tr.Grenade.Cooling) .. "/" .. tostring(tr.Grenade.Progress))
	else
		add("Inspect has no Trythis table")
	end
else
	add("DevBridge Inspect failed", info)
end
return table.concat(out, "\n")

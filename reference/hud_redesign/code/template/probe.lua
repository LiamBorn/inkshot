--!nocheck
--[[
	probe.lua — multi-size geometry probe for the HUD redesign draft (and the live screen, for comparison).
	Edit mode, read only: copies of the template's Screen / Overlays (and CombatTextScreen's Screen, for the points
	feed) go into an offset-sized host frame placed off the viewport (x 6000) inside a non-Archivable ScreenGui in
	StarterGui; one frame later the engine's AbsolutePosition / AbsoluteSize / TextBounds are read, then
	everything is destroyed. With Out, the JSON is POSTed to the local bridge (bridge.py saves it as probe/<Out>;
	probe/analyse_probe.py turns probe_draft.json + probe_live.json into the tables in NOTES.md); without Out the
	JSON is returned.

	Usage:
		local probe = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8871/probe.lua"))()
		print(probe({ Source = "draft", Out = "probe_draft.json" }))
		print(probe({ Source = "live", Out = "probe_live.json" }))
]]

local HttpService = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")

local SIZES = {
	Vector2.new(1920, 1080),
	Vector2.new(1280, 720),
	Vector2.new(844, 390),
	Vector2.new(1024, 768),
	Vector2.new(2560, 1080),
}

local ROWS = { "LobbyKey", "SettingsKey", "InspectKey", "EmoteKey", "SlideKey" }

local function paths(): { string }
	local list = {
		"Screen",
		"Screen.Controls",
		"Screen.Top",
		"Screen.Top.TopBar",
		"Screen.Top.Roster",
		"Screen.Top.GoalLabel",
		"Screen.Top.GoalLabel.Goal",
		"Screen.Top.GoalLabel.Goal.Text",
		"Screen.Top.Roster.LimePlayer4",
		"Screen.Top.Roster.LimePlayer4.Well",
		"Screen.Top.Roster.LimePlayer4.YouRing",
		"Screen.Top.Roster.LimePlayer4.YouRingEdge",
		"Screen.Top.Roster.LimePlayer4.Rank",
		"Screen.Top.Roster.LimePlayer4.Score",
		"Screen.ModeLabel",
		"Screen.ModeLabel.Mode",
		"Screen.ModeLabel.Mode.Text",
		"Screen.KillFeed",
		"Screen.KillFeed.Kill1",
		"Screen.KillFeed.Kill2",
		"Screen.Crosshair",
		"Screen.Crosshair.Reticle",
		"Screen.Crosshair.InkTank",
		"Screen.Crosshair.AmmoSlot",
		"Screen.HealthBar",
		"Screen.Minimap",
		"Screen.KeyBar",
		"Screen.WeaponPanel",
		"Screen.WeaponPanel.Highlight",
		"Screen.WeaponPanel.Highlight.Plate",
		"Screen.WeaponPanel.Slot1",
		"Screen.WeaponPanel.Slot3",
		"Screen.Abilities",
		"Screen.Abilities.Ability1Btn",
		"Screen.Abilities.Ability1Btn.Plate",
		"Screen.Abilities.Ability1Btn.KeyHint",
		"Screen.Abilities.Ability3Btn.Plate",
		"Screen.Countdown",
		"Screen.Callout",
		"Screen.SpecialPrompt",
		"Screen.KillBanner",
		"Screen.IncomingShot",
		"Screen.ToastSlot",
		"Screen.Loadout",
		"Overlays",
		"Overlays.TopScrim",
		"Overlays.BottomScrim",
		"Overlays.LowHealthEdge",
		"Overlays.LowHealthEdge.Left",
		"Overlays.LowHealthEdge.Right",
		"Overlays.LowHealthEdge.Top",
		"Overlays.LowHealthEdge.Bottom",
	}
	for _, row in ROWS do
		for _, suffix in { "", ".Pill", ".Pill.Outline", ".Label", ".Label.Text", ".Keycap", ".Keycap.Key" } do
			table.insert(list, "Screen.Controls." .. row .. suffix)
		end
	end
	return list
end

local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

local function measure(host: Frame, list: { string }): { [string]: any }
	local origin = host.AbsolutePosition
	local rects = {}
	for _, path in list do
		local node = find(host, path)
		if node ~= nil and node:IsA("GuiObject") then
			local p = node.AbsolutePosition - origin
			local s = node.AbsoluteSize
			local rot = node.AbsoluteRotation
			if math.abs(math.abs(rot) - 90) < 1 then
				-- a quarter turn: the drawn box swaps width / height around its centre
				local c = p + s / 2
				s = Vector2.new(s.Y, s.X)
				p = c - s / 2
			end
			local entry = { x = p.X, y = p.Y, w = s.X, h = s.Y, vis = node.Visible, z = node.ZIndex }
			if node:IsA("TextLabel") then
				entry.tbx = node.TextBounds.X
				entry.tby = node.TextBounds.Y
				entry.text = node.Text
				entry.align = node.TextXAlignment.Name
			end
			rects[path] = entry
		end
	end
	return rects
end

return function(options: { Source: string?, Out: string?, Sizes: { Vector2 }? }?)
	local opts = options or {}
	local ui = StarterGui:FindFirstChild("UI")
	assert(ui ~= nil, "no StarterGui.UI")
	local source: ScreenGui
	if opts.Source == "live" then
		source = ui:FindFirstChild("GameplayHUDScreen")
	else
		source = (ui:FindFirstChild("Drafts") :: Instance):FindFirstChild("GameplayHUDScreen_Redesign")
	end
	assert(source ~= nil, "no source screen")
	local combat = ui:FindFirstChild("CombatTextScreen")

	local gui = Instance.new("ScreenGui")
	gui.Name = "HudRedesignProbe"
	gui.Archivable = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = source.ZIndexBehavior
	gui.DisplayOrder = -1000
	gui.Enabled = true
	gui.Parent = StarterGui

	local list = paths()
	local result = { Source = opts.Source or "draft", Sizes = {} }
	local ok, problem = pcall(function()
		for _, size in opts.Sizes or SIZES do
			local host = Instance.new("Frame")
			host.Name = "Host"
			host.BackgroundTransparency = 1
			host.AnchorPoint = Vector2.zero
			host.Position = UDim2.fromOffset(6000, 0)
			host.Size = UDim2.fromOffset(size.X, size.Y)
			for _, child in source:GetChildren() do
				if child:IsA("GuiObject") then
					child:Clone().Parent = host
				end
			end
			host.Parent = gui
			-- the points feed (CombatTextScreen, a separate screen of the same design size): its own host
			local feedHost = nil
			if combat ~= nil and combat:FindFirstChild("Screen") then
				feedHost = Instance.new("Frame")
				feedHost.Name = "FeedHost"
				feedHost.BackgroundTransparency = 1
				feedHost.AnchorPoint = Vector2.zero
				feedHost.Position = UDim2.fromOffset(6000, 2000)
				feedHost.Size = UDim2.fromOffset(size.X, size.Y)
				combat.Screen:Clone().Parent = feedHost
				feedHost.Parent = gui
			end
			task.wait()
			task.wait()
			local key = string.format("%dx%d", size.X, size.Y)
			local entry = { Rects = measure(host, list) }
			if feedHost ~= nil then
				local feedList = { "Screen.PointsFeed" }
				local feed = find(feedHost, "Screen.PointsFeed")
				if feed ~= nil then
					for _, row in feed:GetChildren() do
						if row:IsA("GuiObject") then
							table.insert(feedList, "Screen.PointsFeed." .. row.Name)
						end
					end
					entry.FeedMaxRight = feed:GetAttribute("MaxRight")
					entry.FeedRowMaxRight = {}
					for _, row in feed:GetChildren() do
						local m = row:GetAttribute("MaxRight")
						if m ~= nil then
							entry.FeedRowMaxRight[row.Name] = m
						end
					end
				end
				entry.Feed = measure(feedHost, feedList)
			end
			-- the Lobby row's other words (GameplayScreen:SetLobby), at this size
			local lobbyText = find(host, "Screen.Controls.LobbyKey.Label.Text")
			if lobbyText ~= nil and lobbyText:IsA("TextLabel") then
				entry.LobbyWords = {}
				for _, words in { "Lobby", "Leave?", "In combat" } do
					lobbyText.Text = words
					task.wait()
					table.insert(entry.LobbyWords, { text = words, tbx = lobbyText.TextBounds.X, tby = lobbyText.TextBounds.Y })
				end
			end
			result.Sizes[key] = entry
			host:Destroy()
			if feedHost ~= nil then
				feedHost:Destroy()
			end
		end
	end)
	gui:Destroy()
	if not ok then
		return "probe failed: " .. tostring(problem)
	end
	local json = HttpService:JSONEncode(result)
	if opts.Out ~= nil then
		local posted = HttpService:PostAsync(
			"http://127.0.0.1:8871/save?name=" .. HttpService:UrlEncode(opts.Out),
			json,
			Enum.HttpContentType.ApplicationJson
		)
		return string.format("%s: %d sizes, %d bytes -> %s", result.Source, #(opts.Sizes or SIZES), #json, posted)
	end
	return json
end

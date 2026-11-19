-- Match end build, helper D (2026-10-09): Edit-mode preview of MvpWinnerScreen / Top5PlayersScreen for a
-- screen_capture. Builds StarterGui.PreviewD (non-Archivable) holding one enabled copy of the draft (DisplayOrder
-- 1000, a sky backdrop behind it), binds the real binder (FreshRequire), applies UiScale (strokes, FitLine), renders
-- one fixed time. Remove it right after the capture: StarterGui.PreviewD:Destroy().
-- Usage: loadstring(source)()(kind, t, options?)  kind "mvp" | "top5"; options { Box = Vector2 (a device size
-- drawn at the centre of the viewport), Reduced, Xp, LocalId, Count }
return function(kind: string, t: number, options: any?)
	local ContentProvider = game:GetService("ContentProvider")
	local StarterGui = game:GetService("StarterGui")
	local opts = options or {}
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local loader = F.new()
	local Client = game.StarterPlayer.StarterPlayerScripts.Client
	local Screens = Client.Controllers.UIController.MatchHud.Screens
	local UiScale = loader:Require(Client.UI.UiScale)

	local old = StarterGui:FindFirstChild("PreviewD")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "PreviewD"
	folder.Archivable = false

	local UIF = game.StarterGui.UI
	local source = if kind == "mvp"
		then (UIF:FindFirstChild("MVPWinnerScreen") or UIF.Drafts.MVPWinnerScreen)
		else (UIF:FindFirstChild("Top5PlayersScreen") or UIF.Drafts.Top5PlayersScreen)
	local gui = source:Clone()
	gui.Name = "PreviewD_" .. kind
	gui.Archivable = false
	gui.DisplayOrder = 1000
	gui.Enabled = true
	local scaler = gui:FindFirstChild("Scaler")
	if scaler then
		scaler:Destroy() -- UiScale does its job (as UiScreens does)
	end
	local sky = Instance.new("Frame")
	sky.Name = "PreviewBackdrop"
	sky.Size = UDim2.fromScale(1, 1)
	sky.BorderSizePixel = 0
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	sky.ZIndex = 0
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 112, 210)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(168, 204, 232)),
		ColorSequenceKeypoint.new(0.505, Color3.fromRGB(128, 134, 148)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(64, 68, 80)),
	})
	gradient.Parent = sky
	sky.Parent = gui
	local screen = gui:FindFirstChild("Screen")
	local box: Vector2? = opts.Box
	if box ~= nil and screen then
		-- a device-sized screen at the centre (black around it)
		sky.BackgroundColor3 = Color3.new(1, 1, 1)
		sky.AnchorPoint = Vector2.new(0.5, 0.5)
		sky.Position = UDim2.fromScale(0.5, 0.5)
		sky.Size = UDim2.fromOffset(box.X, box.Y)
		local black = Instance.new("Frame")
		black.Name = "PreviewMat"
		black.Size = UDim2.fromScale(1, 1)
		black.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
		black.BorderSizePixel = 0
		black.ZIndex = -1
		black.Parent = gui
		screen.AnchorPoint = Vector2.new(0.5, 0.5)
		screen.Position = UDim2.fromScale(0.5, 0.5)
		screen.Size = UDim2.fromOffset(box.X, box.Y)
	end
	gui.Parent = folder
	folder.Parent = StarterGui

	local binder
	if kind == "mvp" then
		binder = loader:Require(Screens.MvpWinnerScreen).new(gui)
		binder:Prepare({ Name = opts.Name or "NightCode", Score = opts.Score or 26, Color = Color3.fromRGB(255, 140, 0) })
	else
		local reasons = {
			Mvp = { "MVP", "Top score!" },
			Mercenary = { "Mercenary", "Got %d kills!" },
			TeamPlayer = { "Team Player", "%d assists!" },
			Survivor = { "Survivor", "Only %d deaths!" },
			FlagRunner = { "Flag Runner", "Captured %d flags!" },
			Top5 = { "Top 5", "Top 5 finish!" },
		}
		local function describe(id: string, value: number): (string, string)
			local item = reasons[id]
			if item == nil then
				return "", ""
			end
			return item[1], string.format(item[2], value)
		end
		local function entry(id, team, score, kills, deaths, assists, awards, values)
			return { CombatantId = id, TeamId = team, Score = score, Kills = kills, Deaths = deaths, Assists = assists,
				Captures = 0, Returns = 0, Headshots = 0, Dominations = 0, BestStreak = 0, Awards = awards, AwardValues = values }
		end
		local entries = {
			entry(12, 1, 2350, 14, 6, 10, { "Mvp", "Mercenary", "TeamPlayer" }, { 2350, 14, 10 }),
			entry(4, 2, 1950, 20, 12, 5, { "Mercenary", "TeamPlayer" }, { 20, 5 }),
			entry(7, 1, 1800, 22, 20, 2, { "Mercenary" }, { 22 }),
			entry(2, 2, 900, 9, 3, 1, { "FlagRunner", "Survivor" }, { 3, 3 }),
			entry(9, 1, 300, 3, 0, 0, { "Top5" }, { 0 }),
		}
		local names = { [12] = "NightCode", [4] = "LiamBorn", [7] = "Milkyway_Long_Name20", [2] = "A1STEAKO", [9] = "diff" }
		binder = loader:Require(Screens.Top5PlayersScreen).new(gui, function() end)
		binder:Prepare({
			Entries = table.move(entries, 1, opts.Count or 5, 1, {}),
			NameOf = function(id)
				return names[id] or "?"
			end,
			LocalId = opts.LocalId,
			Colors = { [1] = Color3.fromHex("#a6f01a"), [2] = Color3.fromHex("#8a3cff") },
			Describe = describe,
		})
	end
	-- pixel values for this screen (strokes, shadows, FitLine labels), as UiScreens does
	local attachment = UiScale.Attach(gui)
	if box ~= nil and screen then
		local factor = UiScale.factor(box, 1920, 1080)
		UiScale.ApplyAll(gui, factor)
		for _, d in gui:GetDescendants() do
			if d:IsA("TextLabel") and d:GetAttribute("FitLine") then
				UiScale.FitLine(d, factor)
			end
		end
	end
	attachment:Destroy()
	if kind == "mvp" then
		binder:Render(t, opts.Reduced == true)
	else
		binder:Render(t, opts.Reduced == true, opts.Xp)
	end
	local images = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then
			table.insert(images, d)
		end
	end
	ContentProvider:PreloadAsync(images)
	local view = binder:Inspect()
	local summary = {}
	if kind == "top5" then
		local points = binder:GetCardPoints()
		for i, p in points do
			table.insert(summary, string.format("feet%d=(%.0f,%.0f)", i, p.X, p.Y))
		end
		for i, place in view.Places do
			table.insert(summary, string.format("P%d %s a=%.2f %q/%q", i, place.Name, place.Alpha, place.Award, place.Reason))
		end
		table.insert(summary, "xp=" .. tostring(view.Xp) .. " level=" .. tostring(view.LevelUp) .. " lobby=" .. tostring(view.Lobby))
	else
		table.insert(summary, string.format("%s | %s | splash %.2f title %.2f (x%.2f) score %.2f brush %.2f", view.Title, view.Score, view.SplashAlpha, view.TitleAlpha, view.TitleScale or 1, view.ScoreAlpha, view.Brush or 0))
	end
	return "preview " .. kind .. " at " .. t .. " (viewport " .. tostring(gui.AbsoluteSize) .. "): " .. table.concat(summary, " ")
end

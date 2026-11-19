-- preview_bar_live.lua (2026-11-18 lead): preview_bar.lua run against the live modules (FreshRequire), called at once.
-- (2026-11-18, FinalV5 piece C) Edit-mode preview of the ammo bar: a non-Archivable ScreenGui in StarterGui with one
-- CrosshairRig per panel (the drafts through code/draft_loader.lua when useDrafts, else the live modules), each stepped on
-- a synthetic clock to one moment of the plan's states (r3_bar_states.jpg) and left still (no connections). The
-- NewCrossHair's lines are off (Length 0) so the panels can sit side by side. Delete the ScreenGui afterwards.
return (function(useDrafts, panelPx)
	local StarterGui = game:GetService("StarterGui")
	local old = StarterGui:FindFirstChild("_C5_AmmoBarPreview")
	if old ~= nil then
		old:Destroy()
	end
	-- (lead, after the swap) the live modules through FreshRequire: the drafts are live now
	local loader = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
	local MatchHud = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
	local CrosshairRig = loader:Require(MatchHud.Screens.CrosshairRig)
	local P = panelPx or 200
	local gui = Instance.new("ScreenGui")
	gui.Name = "_C5_AmmoBarPreview"
	gui.Archivable = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 999
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	back.BorderSizePixel = 0
	back.Size = UDim2.fromOffset(4 * (P + 8) + 8, 3 * (P + 26) + 8)
	back.Parent = gui
	local DT = 1 / 120
	local function panel(index, title, video, weaponId, script)
		local col, row = (index - 1) % 4, (index - 1) // 4
		local frame = Instance.new("Frame")
		frame.Name = "Panel" .. index
		frame.Position = UDim2.fromOffset(8 + col * (P + 8), 8 + row * (P + 26) + 18)
		frame.Size = UDim2.fromOffset(P, P)
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		frame.ClipsDescendants = true
		local sky = Instance.new("UIGradient")
		sky.Rotation = 90
		sky.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(160, 208, 226)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(170, 200, 214)),
			ColorSequenceKeypoint.new(0.43, Color3.fromRGB(104, 118, 142)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(88, 100, 128)),
		})
		sky.Parent = frame
		frame.Parent = back
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.fromRGB(255, 222, 54)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 13
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = title
		label.Position = UDim2.fromOffset(8 + col * (P + 8), 8 + row * (P + 26))
		label.Size = UDim2.fromOffset(P, 16)
		label.Parent = back
		local crosshair = Instance.new("Frame")
		crosshair.Name = "Crosshair"
		crosshair.BackgroundTransparency = 1
		crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
		crosshair.Position = UDim2.fromScale(0.42, 0.36)
		crosshair.Size = UDim2.fromOffset(P, P)
		crosshair:SetAttribute("CrosshairStyle", "New")
		crosshair:SetAttribute("ArcLook", "Ticks")
		crosshair:SetAttribute("ArcAlways", true)
		crosshair:SetAttribute("AmmoBarLook", if video then "Video" else "Plan")
		crosshair.Parent = frame
		local rig = CrosshairRig.new(crosshair, { Settings = false })
		rig:ApplySettings({ CrosshairLength = 0 })
		rig:SetBoxSize(P)
		local magazine = (loader:Require(game.ReplicatedStorage.Shared.Config.WeaponConfig).Weapons :: any)[weaponId]
		local size = if magazine ~= nil and magazine.Magazine ~= nil then magazine.Magazine.Size else 0
		local state = {
			Now = 10,
			Server = 500,
			Share = 1,
			Low = false,
			Input = { WeaponId = weaponId, Spread = CrosshairRig.minSpread(weaponId), Reloading = false, Ammo = size, MagSize = size, Squid = false, Swim = 1, Lateral = 0, Reduced = false },
		}
		local function run(seconds, changes)
			for key, value in changes or {} do
				state.Input[key] = value
			end
			for _ = 1, math.max(1, math.ceil(seconds / DT - 1e-6)) do
				state.Now += DT
				state.Server += DT
				local input = table.clone(state.Input)
				input.ServerNow = state.Server
				rig:Step(state.Now, DT, input)
				rig:SetGauge(state.Share, state.Low, Color3.fromHex("#a6f01a"))
				rig:SetGaugeAlpha(0)
				rig:Render(state.Now, false)
			end
		end
		run(0.6) -- the land
		script(rig, run, state)
		return rig
	end
	local rigs = {}
	local shown = {
		{ "Full: 30 ticks", false, "InkAK", function(rig, run) run(0.1) end },
		{ "Firing: 25 left", false, "InkAK", function(rig, run) run(0.1, { Ammo = 25 }) end },
		{ "Empty: dim + pink flash", false, "InkAK", function(rig, run, s)
			run(0.1, { Ammo = 1 })
			rig:Shot(s.Now)
			run(0.06, { Ammo = 0 })
		end },
		{ "Reloading: solid fill (45 %)", false, "InkAK", function(rig, run, s)
			run(0.6, { Ammo = 0 })
			run(DT, { Reloading = true, ReloadEndsAt = s.Server + DT + 1.6 })
			run(0.72)
		end },
		{ "Pistol: 12 ticks, 9 left", false, "InkPistol", function(rig, run) run(0.1, { Ammo = 9 }) end },
		{ "Grenade: ink ring (60 %)", false, "InkGrenade", function(rig, run, s)
			s.Share = 0.6
			run(0.1, { MagSize = 0, Ammo = 0 })
		end },
		{ "Low: 6 of 30 (red pulse)", false, "InkAK", function(rig, run, s)
			run(0.1, { Ammo = 6 })
			-- to the pulse's reddest moment: sin(now * 9) = 1
			local phase = (s.Now * 9) % (2 * math.pi)
			run(((math.pi / 2 - phase) % (2 * math.pi)) / 9)
		end },
		{ "Landed: all lit, pop x1.06", false, "InkAK", function(rig, run, s)
			run(0.2, { Ammo = 0 })
			run(DT, { Reloading = true, ReloadEndsAt = s.Server + DT + 1.6 })
			run(1.6)
			run(DT, { Reloading = false, Ammo = 30 })
		end },
		{ "Video look: 25 left", true, "InkAK", function(rig, run) run(0.1, { Ammo = 25 }) end },
		{ "Video look: reloading", true, "InkAK", function(rig, run, s)
			run(0.6, { Ammo = 0 })
			run(DT, { Reloading = true, ReloadEndsAt = s.Server + DT + 1.6 })
			run(0.72)
		end },
		{ "Ink Form: tilted +20", false, "InkAK", function(rig, run) run(0.4, { Ammo = 20, Squid = true, Lateral = 1 }) end },
		{ "Rocket: one round (loaded)", false, "InkRPG", function(rig, run) run(0.1) end },
	}
	for index, spec in shown do
		table.insert(rigs, panel(index, spec[1], spec[2], spec[3], spec[4]))
	end
	gui.Parent = StarterGui
	local images = {}
	for _, item in gui:GetDescendants() do
		if item:IsA("ImageLabel") then
			table.insert(images, item)
		end
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(images)
	end)
	local views = {}
	for index, rig in rigs do
		local bar = rig:Inspect().AmmoBar
		table.insert(views, string.format("%d %s lit %s/%s drawn %s fill %.2f pop %.3f flash %.2f low %s", index, shown[index][1], tostring(bar.Lit), tostring(bar.Mag), tostring(bar.Drawn), bar.Fill, bar.Pop, bar.Flash, tostring(bar.Low)))
	end
	return table.concat(views, "\n")
end)(false, 200)

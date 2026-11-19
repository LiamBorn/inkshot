--!strict
-- (2026-10-08: 10 coins per splat, gold ground splats + CoinSplat drops on landing; bonus fountain via the
-- Coins / BonusCoins attributes: 13 / 8 = a Dominating head-hit splat)
-- Edit-mode preview of the splat coin drop (run with execute_luau, Edit): a floor at y = 600, a "victim"
-- whose coins burst out every 4.5 s, and a blue "killer" block that walks in at 1.6 s and pulls them in.
-- The CoinBurst / CoinPickup particles play through FXController.Particles like FXController does.
-- Studio must be drawing (Heartbeat). Stop: set Workspace.CoinDropPreview:SetAttribute("Stop", true) or
-- delete the folder (it is not Archivable, so it is never saved). Attribute "T" = the cycle time.
-- Attribute "HoldAt" = a cycle time: the next cycle freezes there (particles frozen, trails kept) until
-- "HoldAt" is cleared; "Held" = true while frozen.
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fresh = F.new()
local FX = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController
local CoinDrop = fresh:Require(FX.CoinDrop)
local Particles = fresh:Require(FX.Particles)
local FXConfig = fresh:Require(game.ReplicatedStorage.Shared.Config.FXConfig)
local CFG = FXConfig.CoinDrop

local old = workspace:FindFirstChild("CoinDropPreview")
if old then
	old:SetAttribute("Stop", true)
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "CoinDropPreview"
folder.Archivable = false
folder.Parent = workspace

local function block(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = folder
	return p
end
local Y = 600
local floor = block("Floor", Vector3.new(90, 1, 90), CFrame.new(0, Y - 0.5, 0), Color3.fromRGB(150, 156, 170), Enum.Material.Concrete)
block("Wall", Vector3.new(90, 20, 1), CFrame.new(0, Y + 10, -22), Color3.fromRGB(205, 196, 180), Enum.Material.Plaster)
local victim = block("Victim", Vector3.new(2, 4, 1.4), CFrame.new(0, Y + 2, 0), Color3.fromRGB(200, 60, 160))
local killer = block("Killer", Vector3.new(2, 4, 1.4), CFrame.new(0, Y + 2, 26), Color3.fromRGB(60, 120, 230))
local anchor = block("FxAnchor", Vector3.new(0.2, 0.2, 0.2), CFrame.identity, Color3.new(1, 1, 1))
anchor.Transparency = 1
anchor.CanCollide = false
local coinsFolder = Instance.new("Folder")
coinsFolder.Name = "Coins"
coinsFolder.Parent = folder

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { floor, folder:FindFirstChild("Wall") :: Instance }
local function ground(from: Vector3, to: Vector3): (Vector3?, Vector3?)
	local delta = to - from
	if delta.Magnitude < 1e-4 then
		return nil, nil
	end
	local r = workspace:Raycast(from, delta, params)
	if r then
		return r.Position, r.Normal
	end
	return nil, nil
end

local particles = Particles.new(anchor, 4)
local function recipe(name: string, position: Vector3)
	for _, line in FXConfig.Recipes[name].Lines do
		particles:Emit(line.Style, position, Vector3.yAxis, CFG.ParticleColor, line.Count, line.Speed, line.Spread)
	end
end

local collected = 0
local drop = CoinDrop.new({
	Parent = coinsFolder,
	Ground = ground,
	OnLand = function(position: Vector3, normal: Vector3)
		for _, line in FXConfig.Recipes.CoinSplat.Lines do
			particles:Emit(line.Style, position, normal, CFG.ParticleColor, line.Count, line.Speed, line.Spread)
		end
	end,
	OnCollect = function(position: Vector3, chain: number)
		collected += 1
		folder:SetAttribute("Collected", collected)
		folder:SetAttribute("LastChain", chain)
		recipe("CoinPickup", position)
	end,
})

pcall(ContentProvider.PreloadAsync, ContentProvider, { CFG.Image, CFG.GlowImage, CFG.Flare.Image })

local STREAM = workspace:GetAttribute("CoinPreviewStream") == true -- drops every 0.6 s next to a standing killer
local CYCLE = if STREAM then 0.6 else 4.5
local WALK_AT = if STREAM then math.huge else 1.6
local KILLER_FROM = Vector3.new(0, Y + 2, 26)
local KILLER_TO = Vector3.new(0, Y + 2, 5)
task.spawn(function()
	local started = os.clock()
	local cycleStart = -math.huge
	local held = false
	local savedLifetimes: { [Trail]: number } = {}
	while folder.Parent and not folder:GetAttribute("Stop") and os.clock() - started < 300 do
		local dt = RunService.Heartbeat:Wait()
		local now = os.clock()
		local holdAt = folder:GetAttribute("HoldAt")
		if held then
			if type(holdAt) ~= "number" then
				held = false
				folder:SetAttribute("Held", false)
				particles:SetTimeScale(1)
				for trail, lifetime in savedLifetimes do
					trail.Lifetime = lifetime
				end
				table.clear(savedLifetimes)
				cycleStart = -math.huge
			end
			continue
		end
		if type(holdAt) == "number" and cycleStart > -math.huge and now - cycleStart >= holdAt then
			held = true
			folder:SetAttribute("Held", true)
			particles:SetTimeScale(0)
			for _, d in coinsFolder:GetDescendants() do
				if d:IsA("Trail") then
					savedLifetimes[d] = d.Lifetime
					d.Lifetime = 20
				end
			end
			continue
		end
		if now - cycleStart >= CYCLE then
			cycleStart = now
			local origin = Vector3.new(0, Y + CFG.OriginLift, 0)
			if STREAM then
				killer.CFrame = CFrame.new(Vector3.new(0, Y + 2, 14))
				local a = math.random() * math.pi * 2
				origin = Vector3.new(math.cos(a) * 6, Y + CFG.OriginLift, -4 + math.sin(a) * 4)
			else
				drop:Clear()
				killer.CFrame = CFrame.new(KILLER_FROM)
			end
			-- (2026-10-08) attributes Coins (earned) and BonusCoins (the Headshot / Dominating part of them)
			local earned = folder:GetAttribute("Coins") or 5
			local bonusCoins = folder:GetAttribute("BonusCoins") or 0
			local count = CoinDrop.pieces(earned)
			local bonus = if bonusCoins > 0 then math.max(count - CoinDrop.pieces(earned - bonusCoins), 0) else 0
			drop:Spawn(origin, count, Y, bonus)
			if bonus > 0 then
				task.delay(CoinDrop.bonusDelay(count - bonus), function()
					recipe("CoinBurst", origin)
				end)
			end
			recipe("CoinBurst", origin)
			victim.Transparency = 1 -- burst into ink
		end
		local t = now - cycleStart
		if t >= CYCLE - 0.8 then
			victim.Transparency = 0
		end
		folder:SetAttribute("T", t)
		if not folder:GetAttribute("HoldKiller") and t >= WALK_AT then
			local k = math.clamp((t - WALK_AT) * 16 / (KILLER_FROM - KILLER_TO).Magnitude, 0, 1)
			killer.CFrame = CFrame.new(KILLER_FROM:Lerp(KILLER_TO, k))
		end
		drop:Step(dt, killer.Position + Vector3.new(0, 0.5, 0))
		local state = drop:GetState()
		folder:SetAttribute("Phases", string.format("W%d F%d R%d H%d X%d", state.Waiting, state.Flying, state.Resting, state.Homing, state.Fading))
	end
	drop:Destroy()
	particles:Destroy()
end)
return "preview running"

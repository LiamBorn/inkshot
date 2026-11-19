-- testingmap round 4 playtest probe (as run 13:34Z): the Source of a TEMPORARY, non-Archivable Script named
-- "TestingMapProbe" that execute_luau (Server datamodel) parents into ServerScriptService during Play, with attribute
-- Mode = "CaptureTheFlag". It pins the next rotation round to TestingMap, starts it, waits until ReplicatedStorage says
-- MapId TestingMap + MatchPhase Playing, then samples for 43 s: every bot's position (Workspace.BotCharacters), the
-- server paint grid's scoreable coverage (TurfGridService), and at the end each bot's nav counters
-- (BotService:GetBotInfo). The summary is JSON in the script's "Probe" attribute.
local SSS = game:GetService("ServerScriptService")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local out = { Steps = {}, Samples = {} }
local started = os.clock()
local function save() script:SetAttribute("Probe", HttpService:JSONEncode(out)) end
local function note(text) table.insert(out.Steps, string.format("%.1f %s", os.clock() - started, text)); save() end
local ok, err = pcall(function()
	local Rotation = require(SSS.Server.Services.RotationService)
	local Turf = require(SSS.Server.Services.TurfGridService)
	local BotService = require(SSS.Server.Services.BotService)
	local mode = script:GetAttribute("Mode") or "CaptureTheFlag"
	local s1, s2 = Rotation:SetNextRound("TestingMap", mode)
	note("SetNextRound " .. tostring(s1) .. " " .. tostring(s2))
	local r1, r2 = Rotation:StartNextRound()
	note("StartNextRound " .. tostring(r1) .. " " .. tostring(r2))
	local deadline = os.clock() + 150
	while os.clock() < deadline and not (RS:GetAttribute("MapId") == "TestingMap" and RS:GetAttribute("MatchPhase") == "Playing") do
		task.wait(0.5)
	end
	note("map " .. tostring(RS:GetAttribute("MapId")) .. " mode " .. tostring(RS:GetAttribute("ModeId")) .. " phase " .. tostring(RS:GetAttribute("MatchPhase")))
	local active = workspace:FindFirstChild("ActiveMap")
	local geo = active and active:FindFirstChild("Geometry")
	out.ActiveMap = if active then string.format("%s geometry parts %d, descendants %d", active.Name, geo and #geo:GetChildren() or -1, #active:GetDescendants()) else "none"
	local function sample()
		local bots = {}
		local folder = workspace:FindFirstChild("BotCharacters")
		if folder then
			for _, model in folder:GetChildren() do
				if model:IsA("Model") then
					local p = model:GetPivot().Position
					bots[model.Name] = { math.round(p.X * 10) / 10, math.round(p.Y * 10) / 10, math.round(p.Z * 10) / 10 }
				end
			end
		end
		local cov = Turf:GetCoverage()
		local painted, owners = 0, 0
		for owner, n in cov.ByOwner do
			if owner ~= 0 and n > 0 then painted += n; owners += 1 end
		end
		table.insert(out.Samples, { T = math.round((os.clock() - started) * 10) / 10, Phase = RS:GetAttribute("MatchPhase"), Map = RS:GetAttribute("MapId"), Bots = bots, Scoreable = cov.TotalScoreableCells, Painted = painted, Owners = owners })
		save()
	end
	for _ = 1, 9 do
		sample()
		task.wait(5)
	end
	local counters = {}
	local folder = workspace:FindFirstChild("BotCharacters")
	if folder then
		for _, model in folder:GetChildren() do
			local id = model:GetAttribute("CombatantId")
			if id ~= nil then
				local info = BotService:GetBotInfo(id)
				if info then
					counters[model.Name] = { Mode = info.Mode, Counters = info.Counters, Stuck = #(info.StuckSpots or {}), Shots = info.Shots, HasPath = info.HasPath }
				end
			end
		end
	end
	out.BotInfo = counters
	note("done")
end)
out.Ok = ok
out.Error = if ok then nil else tostring(err)
save()

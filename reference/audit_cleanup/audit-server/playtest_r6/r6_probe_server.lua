-- audit-server round 6 measurement playtest (ROUND6.md "audit-server" item 1): server_match #47 (bot work per server step),
-- #49 (per-splat overhead), server_meta #21 (the full-profile copy per update). A temp, non-Archivable server Script in
-- the Play server (so every require is the LIVE module); results as its attributes. Read-only apart from 200 no-op
-- profile updates on the Studio player's own profile (mock store) and a 20 s counter on DataService.Update (restored).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local me = script
local function note(k: string, v: any)
	me:SetAttribute(k, v)
end
local Services = SSS.Server.Services
local PerfProbe = require(RS.Shared.Diagnostics.PerfProbe)
local Match = require(Services.MatchService)
local Chars = require(Services.CharacterService)
local Data = require(Services.DataService)
local Paint = require(Services.PaintService)

local t0 = os.clock()
local function el(): string
	return string.format("%.1f", os.clock() - t0)
end
local function step(name: string, fn: () -> ())
	note("Step", name .. " @" .. el())
	local ok, err = pcall(fn)
	if not ok then
		note("Err_" .. name, string.sub(tostring(err), 1, 300))
	end
end
local function us(seconds: number): string
	return string.format("%.2f", seconds * 1e6)
end
local function ms(seconds: number): string
	return string.format("%.3f", seconds * 1e3)
end

local player: Player? = nil
step("Wait", function()
	local deadline = os.clock() + 90
	while os.clock() < deadline do
		player = Players:GetPlayers()[1]
		local ok, phase = pcall(Match.GetPhase, Match)
		if player ~= nil and ok and (phase == "Playing" or phase == "FinalPhase") then
			break
		end
		task.wait(0.5)
	end
	local ok, phase = pcall(Match.GetPhase, Match)
	note("Phase", if ok then tostring(phase) else "?")
end)

step("Roster", function()
	local bots, humans = 0, 0
	for _, list in Match:GetRoster() do
		for _, c in list do
			if c.Kind == "Bot" then
				bots += 1
			else
				humans += 1
			end
		end
	end
	note("Bots", bots)
	note("Humans", humans)
end)

-- #47 / #49 / #21: 20 s of the running round with every probe label on; frames, splats and profile updates counted
step("Frame", function()
	local frames, works = 0, {}
	local splats = 0
	local updates = 0
	local original = Data.Update
	local patched = pcall(function()
		(Data :: any).Update = function(selfArg: any, ...: any): (boolean, string?)
			updates += 1
			return original(selfArg, ...)
		end
	end)
	local painted = Paint.Painted:Connect(function()
		splats += 1
	end)
	PerfProbe.Reset()
	PerfProbe.SetEnabled(true)
	PerfProbe.TakeFrameWork()
	local beat = RunService.Heartbeat:Connect(function()
		frames += 1
		table.insert(works, PerfProbe.TakeFrameWork())
	end)
	local started = os.clock()
	task.wait(20)
	local seconds = os.clock() - started
	beat:Disconnect()
	painted:Disconnect()
	local snapshot = PerfProbe.Snapshot()
	PerfProbe.SetEnabled(false)
	if patched then
		(Data :: any).Update = original
	end
	table.sort(works)
	local function pct(p: number): number
		return if #works == 0 then 0 else works[math.clamp(math.ceil(#works * p), 1, #works)]
	end
	note("Frames", frames)
	note("Seconds", string.format("%.1f", seconds))
	note("FrameWorkMs", string.format("p50 %s, p95 %s, max %s", ms(pct(0.5)), ms(pct(0.95)), ms(pct(1))))
	note("SplatsPerSec", string.format("%.1f", splats / seconds))
	note("UpdatesPerSec", if patched then string.format("%.2f", updates / seconds) else "unpatched")
	local rows = {}
	for label, entry in snapshot do
		table.insert(rows, { Label = label, Total = entry.Total, Calls = entry.Calls, Max = entry.Max })
	end
	table.sort(rows, function(a, b)
		return a.Total > b.Total
	end)
	local lines = {}
	for i, row in rows do
		if i > 14 then
			break
		end
		table.insert(
			lines,
			string.format("%s %s ms/frame (calls %d, max %s ms)", row.Label, ms(row.Total / math.max(frames, 1)), row.Calls, ms(row.Max))
		)
	end
	note("Labels", table.concat(lines, " | "))
	for _, row in rows do
		if row.Label == "BotService" or row.Label == "PaintService" or row.Label == "ProjectileService" then
			note("Label_" .. row.Label, string.format("%s ms/frame, max %s ms", ms(row.Total / math.max(frames, 1)), ms(row.Max)))
		end
	end
end)

-- #49: the per-splat pcall + closure + lazy require (PaintService clipForFields) vs a cached module call
step("Splat", function()
	local BaseFields = require(RS.Shared.Maps.BaseFields)
	local BaseFieldConfig = require(RS.Shared.Config.BaseFieldConfig)
	local zones = BaseFields.Active().Zones
	note("BaseFields", string.format("Paint.Enabled %s, zones %d", tostring(BaseFieldConfig.Paint.Enabled), #zones))
	local combatant = if player ~= nil then Chars:GetCombatantByPlayer(player) else nil
	local id = if combatant ~= nil then combatant.Id else 1
	local module = Services.CharacterService
	local n = 20000
	local t = os.clock()
	for _ = 1, n do
		local _ok, _c = pcall(function(): any
			return (require(module) :: any):GetCombatant(id)
		end)
	end
	local lazy = (os.clock() - t) / n
	local cached = require(module) :: any
	t = os.clock()
	for _ = 1, n do
		local _c = cached:GetCombatant(id)
	end
	local direct = (os.clock() - t) / n
	note("SplatOverheadUs", string.format("pcall+closure+require %s us vs cached %s us (difference %s us)", us(lazy), us(direct), us(lazy - direct)))
end)

-- #21: DataService.Update (two deep copies + a full validate) and GetProfileData (a full copy) on the real profile
step("Profile", function()
	if player == nil then
		note("Profile", "no player")
		return
	end
	local copy = Data:GetProfileData(player)
	note("ProfileBytes", if copy ~= nil then #HttpService:JSONEncode(copy) else -1)
	local n, worst, sum = 200, 0, 0
	for _ = 1, n do
		local t = os.clock()
		local ok = Data:Update(player, function(_profile: any) end)
		local d = os.clock() - t
		if not ok then
			note("UpdateRefused", true)
			break
		end
		sum += d
		worst = math.max(worst, d)
	end
	note("UpdateUs", string.format("mean %s us, max %s us (%d no-op updates)", us(sum / n), us(worst), n))
	local m = 200
	local t = os.clock()
	for _ = 1, m do
		local _c = Data:GetProfileData(player)
	end
	note("GetProfileDataUs", string.format("mean %s us", us((os.clock() - t) / m)))
	if (Data :: any).GetView ~= nil then
		t = os.clock()
		for _ = 1, 50 do
			local _v = Data:GetView(player)
		end
		note("GetViewUs", string.format("mean %s us", us((os.clock() - t) / 50)))
	end
end)

note("Done", el())

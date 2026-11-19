-- audit-server round 4 check playtest (items 6 + 7): a temp, non-Archivable server Script; results as its attributes
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local LogService = game:GetService("LogService")
local me = script
local function note(k, v)
	me:SetAttribute(k, v)
end
local Services = SSS.Server.Services
local PerfProbe = require(RS.Shared.Diagnostics.PerfProbe)
local Keys = require(RS.Shared.Types.Keys)
local Rotation = require(Services.RotationService)
local Match = require(Services.MatchService)
local Objective = require(Services.ObjectiveService)
local Chars = require(Services.CharacterService)
local Bots = require(Services.BotService)
local Movement = require(Services.MovementValidationService)
local Special = require(Services.SpecialService)
local Damage = require(Services.DamageService)

local t0 = os.clock()
local function el(): string
	return string.format("%.1f", os.clock() - t0)
end
local function phase(): string
	local ok, p = pcall(Match.GetPhase, Match)
	return if ok then tostring(p) else "?"
end
local function step(name: string, fn: () -> ())
	note("Step", name .. " @" .. el())
	local ok, err = pcall(fn)
	if not ok then
		note("Err_" .. name, tostring(err))
	end
end

local player = Players:GetPlayers()[1]
local spawns = 0
if player ~= nil then
	player.CharacterAdded:Connect(function()
		spawns += 1
		note("Spawns", spawns)
	end)
end
local function myCombatant(): any
	return if player ~= nil then Chars:GetCombatantByPlayer(player) else nil
end
local function rosterTeams(): ({ [number]: { any } }, number?)
	local roster = Match:GetRoster()
	local pc = myCombatant()
	local mine: number? = nil
	for teamId, list in roster do
		for _, c in list do
			if pc ~= nil and c.Id == pc.Id then
				mine = teamId
			end
		end
	end
	return roster, mine
end
local function flagState(id: string): any
	return Objective:GetObjectiveState(id)
end
local function forceCtfRound(tag: string): boolean
	local okN, whyN = Rotation:SetNextRound(nil, "CaptureTheFlag")
	local okS, whyS = Rotation:StartNextRound()
	local line = string.format("SetNextRound %s %s; StartNextRound %s %s @%s", tostring(okN), tostring(whyN), tostring(okS), tostring(whyS), el())
	note(tag .. "Round", ((me:GetAttribute(tag .. "Round") :: string?) or "") .. line .. "; ")
	return okS == true
end

-- P6 first (no match may run while the environment changes): a match step that throws, then the recovery
step("recover", function()
	note("Phase0", phase() .. " match " .. tostring(Match:GetMatchId()))
	local calls = 0
	local okO, errO = pcall(Match.SetEnvironmentOverrides, Match, {
		GetTurfPoints = function(_id: number): number
			calls += 1
			error("audit-server: forced match step error (round 4 check)")
		end,
	})
	note("RecoverOverride", tostring(okO) .. " " .. tostring(errO))
	if not okO then
		return
	end
	forceCtfRound("Recover")
	local sawMatch: string? = nil
	local deadline = os.clock() + 70
	while os.clock() < deadline do
		local id = Match:GetMatchId()
		if id ~= nil then
			sawMatch = id
		end
		if calls > 0 and id == nil then
			break
		end
		task.wait(0.2)
	end
	local after = phase() .. " match " .. tostring(Match:GetMatchId())
	local cleared = false
	for _ = 1, 50 do
		local okR = pcall(Match.SetEnvironmentOverrides, Match, nil)
		if okR then
			cleared = true
			break
		end
		task.wait(0.2)
	end
	local pc = myCombatant()
	note("Recover", string.format("match %s ran; failing GetTurfPoints calls %d; after: %s; overrides cleared %s; player alive %s; spawns %d @%s",
		tostring(sawMatch), calls, after, tostring(cleared), tostring(pc ~= nil and Damage:IsAlive(pc.Id)), spawns, el()))
end)

-- P1: a CTF round with the player deployed
step("round", function()
	task.wait(2)
	local started = forceCtfRound("Ctf")
	local lastTry = os.clock()
	local deployLog: { string } = {}
	local deadline = os.clock() + 75
	local added = false
	local playingSince: number? = nil
	while os.clock() < deadline do
		local pc = myCombatant()
		local inMatch = pc ~= nil and Match:IsInMatch(pc.Id)
		local p = phase()
		if p == "Playing" then
			playingSince = playingSince or os.clock()
		end
		if p == "Playing" and inMatch and Objective:GetModeId() == "CaptureTheFlag" then
			break
		end
		-- the rotation was busy (the recovery), or started another mode: ask again every 5 s
		local wrongMode = p == "Playing" and Objective:GetModeId() ~= "CaptureTheFlag"
		if (not started or wrongMode) and os.clock() - lastTry > 5 then
			started = forceCtfRound("Ctf")
			lastTry = os.clock()
			playingSince = nil
		end
		if player ~= nil and not Rotation:IsDeployed(player) then
			local ok, why = Rotation:Deploy(player, 1)
			if #deployLog < 6 then
				table.insert(deployLog, p .. ":" .. tostring(ok) .. "/" .. tostring(why))
			end
		end
		-- fallback: still out of the match 15 s into Playing
		if playingSince ~= nil and os.clock() - playingSince > 15 and not added and pc ~= nil then
			added = true
			local okA, whyA = Match:AddParticipant(pc, 1)
			table.insert(deployLog, "AddParticipant " .. tostring(okA) .. "/" .. tostring(whyA))
			pcall(Match.RespawnNow, Match, pc.Id)
		end
		task.wait(1)
	end
	local pc = myCombatant()
	local _, mine = rosterTeams()
	note("Deploy", table.concat(deployLog, " "))
	note("Phase1", string.format("%s mode %s inMatch %s team %s flags %d @%s", phase(), tostring(Objective:GetModeId()),
		tostring(pc ~= nil and Match:IsInMatch(pc.Id)), tostring(mine), #Objective:GetObjectiveIds(), el()))
end)

local roster, myTeam = rosterTeams()
local carryTeam: number = myTeam or 1
local target: any = nil -- the flag carryTeam takes
local carrier: any = nil

-- P2 (#25): ObjectiveService's per-frame cost, no flag carried vs one carried
step("flagcost", function()
	for _, id in Objective:GetObjectiveIds() do
		local s = flagState(id)
		if s ~= nil and s.TeamId ~= carryTeam then
			target = s
			target.Id = id
		end
	end
	for _, c in roster[carryTeam] or {} do
		if carrier == nil and c.Kind == "Bot" and Damage:IsAlive(c.Id) then
			carrier = c
		end
	end
	assert(target ~= nil and carrier ~= nil, "no target flag or carrier bot")
	Bots:SetFrozen(true)
	task.wait(0.5)
	PerfProbe.Reset()
	PerfProbe.SetEnabled(true)
	task.wait(6)
	local a = PerfProbe.Snapshot().ObjectiveService
	local root = Chars:GetRootPart(carrier.Id)
	root.CFrame = CFrame.new((target.Position :: Vector3) + Vector3.new(0, 3, 0))
	local carried = false
	for _ = 1, 40 do
		local s = flagState(target.Id)
		if s ~= nil and s.Status == "Carried" and s.CarrierId == carrier.Id then
			carried = true
			break
		end
		task.wait(0.1)
	end
	PerfProbe.Reset()
	task.wait(6)
	local b = PerfProbe.Snapshot().ObjectiveService
	PerfProbe.SetEnabled(false)
	local function fmt(e: any): string
		if e == nil then
			return "none"
		end
		return string.format("%d calls, mean %.2f us, max %.1f us, total %.3f ms", e.Calls, e.Total / e.Calls * 1e6, e.Max * 1e6, e.Total * 1e3)
	end
	note("FlagCost", string.format("no carrier: %s | one carried (%s): %s", fmt(a), tostring(carried), fmt(b)))
end)

-- P3: the drop request cooldown (1.5 s after a pickup): the player takes the dropped flag, the client asks to drop it
-- at once and again 1.7 s later
step("dropcooldown", function()
	local pc = myCombatant()
	assert(pc ~= nil and Match:IsInMatch(pc.Id), "the player is not in the match")
	assert(target ~= nil and carrier ~= nil, "no carried flag")
	Damage:Kill(carrier.Id, "Weapon", nil) -- the carrier drops it where it stood
	task.wait(2.2)
	local s = flagState(target.Id)
	note("DropBefore", tostring(s and s.Status))
	Movement:GrantGrace(pc.Id, 20)
	local root = Chars:GetRootPart(pc.Id)
	root.CFrame = CFrame.new((s.Position :: Vector3) + Vector3.new(0, 3, 0))
	local taken = false
	for _ = 1, 40 do
		local now = flagState(target.Id)
		if now ~= nil and now.Status == "Carried" and now.CarrierId == pc.Id then
			taken = true
			break
		end
		task.wait(0.1)
	end
	note("DropTaken", tostring(taken))
	if not taken then
		return
	end
	local takenAt = os.clock()
	workspace:SetAttribute("AuditCarry", target.Id)
	local timeline: { string } = {}
	local last = ""
	for _ = 1, 40 do
		local now = flagState(target.Id)
		local status = tostring(now and now.Status)
		if status ~= last then
			table.insert(timeline, string.format("%.2f s %s", os.clock() - takenAt, status))
			last = status
		end
		task.wait(0.05)
	end
	note("DropTimeline", table.concat(timeline, " | "))
end)

-- P4: a special whose Start throws
step("special", function()
	local attr = Keys.CombatantAttributes.SpecialId
	local cand: any = nil
	for _, list in Match:GetRoster() do
		for _, c in list do
			if cand == nil and c.Kind == "Bot" and Damage:IsAlive(c.Id) and c.Record ~= nil and c.Record:GetAttribute(attr) ~= nil then
				cand = c
			end
		end
	end
	if cand == nil then
		local pc = myCombatant()
		if pc ~= nil and Damage:IsAlive(pc.Id) and pc.Record ~= nil and pc.Record:GetAttribute(attr) ~= nil then
			cand = pc -- no bot carries a special: the player's own
		end
	end
	assert(cand ~= nil, "no living combatant with a special")
	local sid = cand.Record:GetAttribute(attr)
	local TS = require(Services.SpecialService.TidalSlam) :: any
	local IT = require(Services.SpecialService.InkTempest) :: any
	local s1, s2 = TS.Start, IT.Start
	local thrower = function()
		error("audit-server: forced special Start error (round 4 check)")
	end
	TS.Start, IT.Start = thrower, thrower
	local ok, a, b = pcall(function()
		Special:ClearLock(cand.Id)
		Special:SetCharge(cand.Id, 1)
		return Special:SubmitUse(cand.Id, { Seq = Special:GetUseSequence(cand.Id) + 1, SpecialId = sid, ClientTime = workspace:GetServerTimeNow() })
	end)
	TS.Start, IT.Start = s1, s2
	task.wait(0.3)
	local root = Chars:GetRootPart(cand.Id)
	note("Special", string.format("%s on %s %d: SubmitUse %s %s %s; active %s; charge %.2f; state %s; anchored %s; Start restored %s",
		tostring(sid), tostring(cand.Kind), cand.Id, tostring(ok), tostring(a), tostring(b), tostring(Special:GetActive(cand.Id)), Special:GetCharge(cand.Id),
		tostring(Chars:GetState(cand.Id)), tostring(root and root.Anchored), tostring(TS.Start == s1 and IT.Start == s2)))
end)

-- P5: SplatPayout to the killer's own client (the client listens)
step("splat", function()
	local pc = myCombatant()
	assert(pc ~= nil and Match:IsInMatch(pc.Id), "the player is not in the match")
	local victim: any = nil
	for teamId, list in Match:GetRoster() do
		if teamId ~= carryTeam then
			for _, c in list do
				if victim == nil and c.Kind == "Bot" and Damage:IsAlive(c.Id) then
					victim = c
				end
			end
		end
	end
	assert(victim ~= nil, "no living enemy bot")
	Damage:Kill(victim.Id, "Weapon", pc.Id)
	note("SplatVictim", string.format("%d killed by the player (%d) @%s; streak attr %s", victim.Id, pc.Id, el(),
		tostring(pc.Record and pc.Record:GetAttribute("Streak"))))
	task.wait(1)
end)

-- P7: the server log lines that matter
step("logs", function()
	Bots:SetFrozen(false)
	local keys = { "LoadCharacter", "start failed", "match step failed", "recovery failed", "SplatPayout", "drop request", "flag rules tick failed", "audit-server", "Objective.Action" }
	local hits: { string } = {}
	for _, m in LogService:GetLogHistory() do
		for _, k in keys do
			if string.find(m.message, k, 1, true) then
				table.insert(hits, string.sub(m.message, 1, 240))
				break
			end
		end
	end
	note("Logs", table.concat(hits, "\n"))
end)
note("Done", el())

-- PT_PolishRunner: playtest-only (2026-10-27 polish, build/polish/playtest). Non-Archivable; S9 removes it. Required by
-- temporary Scripts so it runs in the game VM with the live services.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local Services = game:GetService("ServerScriptService").Server.Services
local DamageService = require(Services.DamageService)
local CharacterService = require(Services.CharacterService)
local BaseFields = require(RS.Shared.Maps.BaseFields)
local Combatants = RS:WaitForChild("Combatants")

local R = { Scenarios = {} }

local function now() return workspace:GetServerTimeNow() end
local function untilT(t) while now() < t do task.wait() end end
local function rec(id) return if type(id) == "number" then Combatants:FindFirstChild(tostring(id)) else nil end
local function A(id, key) local r = rec(id) return if r ~= nil then r:GetAttribute(key) else nil end
local function root(id)
	local ok, part = pcall(CharacterService.GetRootPart, CharacterService, id)
	return if ok then part else nil
end

function R.me()
	for _, p in Players:GetPlayers() do
		local id = p:GetAttribute("CombatantId")
		if type(id) == "number" then
			return p, id
		end
	end
	return nil, nil
end

-- why bot `id` can't take a scripted hit now (nil = it can): dead, spawn protection, or its own base field (the
-- victim rule of BaseFields.sheltered; these hits carry no SourcePosition, so the shooter rule never applies)
function R.why(id)
	local r = rec(id)
	if r == nil then return "gone" end
	if r:GetAttribute("Alive") ~= true then return "dead" end
	if r:GetAttribute("SpawnProtected") == true then return "protected" end
	local part = root(id)
	if part == nil then return "no root" end
	local team = r:GetAttribute("TeamId")
	if type(team) == "number" and team > 0 and BaseFields.ZoneTeamAt(part.Position) == team then return "in base" end
	return nil
end

-- the bot nearest the player: an enemy that can be hit now (enemy = true), or a living teammate (false)
function R.pick(enemy, skip)
	local _, my = R.me()
	local myTeam = A(my, "TeamId")
	local myRoot = root(my)
	local best, bestD = nil, math.huge
	for _, r in Combatants:GetChildren() do
		local id = r:GetAttribute("Id") or tonumber(r.Name)
		if type(id) == "number" and id ~= my and r:GetAttribute("Kind") == "Bot" and not (skip ~= nil and skip[id]) then
			local hostile = myTeam == 0 or r:GetAttribute("TeamId") ~= myTeam -- (2026-10-28) FFA (TeamId 0): everyone else
			local ok = if enemy then hostile and R.why(id) == nil else (not hostile and r:GetAttribute("Alive") == true)
			if ok then
				local part = root(id)
				local d = if part ~= nil and myRoot ~= nil then (part.Position - myRoot.Position).Magnitude else 1e6
				if d < bestD then
					best, bestD = id, d
				end
			end
		end
	end
	return best
end

-- one real hit through DamageService (Tags { zone }: CombatFeedback.Zone; a "Head" splat = EliminationEvent.Headshot)
function R.hit(victim, attacker, amount, zone)
	local out = { Victim = victim, Attacker = attacker, Amount = amount, Zone = zone, At = now() }
	local ok, res = pcall(function()
		return DamageService:ApplyDamage({
			VictimId = victim,
			AttackerId = attacker,
			Amount = amount,
			SourceKind = "Weapon",
			WeaponId = A(attacker, "WeaponId"),
			Tags = if zone ~= nil then { zone } else nil,
		})
	end)
	if ok and type(res) == "table" then
		out.Applied, out.Blocked, out.Killed, out.Hp = res.Applied, res.Blocked, res.Killed, res.VictimHealth
	else
		out.Error = tostring(res)
	end
	return out
end

local function publish(plan)
	plan.Made = now()
	RS:SetAttribute("PT_Plan", Http:JSONEncode(plan))
end
local function finish(result)
	result.Done = now()
	RS:SetAttribute("PT_Result", Http:JSONEncode(result))
end

local function onEnemy(skip, my, amount, zone, step)
	local e = R.pick(true, skip)
	if e == nil then
		return { Step = step, Error = "no enemy bot outside its base right now" }
	end
	skip[e] = true
	local r = R.hit(e, my, amount, zone)
	r.Step = step
	return r
end

-- H4 / H5 + XP1-XP4 / XP8: a body hit (30), a head hit (40), then a head-hit splat (999), 4 s apart
R.Scenarios.Hits = function(lead)
	local _, my = R.me()
	local t0 = now() + (lead or 2.5)
	local T = { Body = t0, Head = t0 + 4, Splat = t0 + 8 }
	publish({ Scenario = "Hits", T = T })
	local out = { Scenario = "Hits", Me = my, StreakBefore = A(my, "Streak"), Hits = {} }
	local e = R.pick(true)
	for _, step in { { "Body", 30, "Body" }, { "Head", 40, "Head" }, { "Splat", 999, "Head" } } do
		untilT(T[step[1]])
		if e == nil or R.why(e) ~= nil then
			e = R.pick(true)
		end
		if e == nil then
			table.insert(out.Hits, { Step = step[1], Error = "no enemy bot outside its base right now" })
		else
			local r = R.hit(e, my, step[2], step[3])
			r.Step = step[1]
			table.insert(out.Hits, r)
		end
	end
	task.wait(0.3)
	out.StreakAfter = A(my, "Streak")
	finish(out)
end

-- XP3-XP7: head-hit splats 1.2 s apart until the player's streak is exactly 3 (KillRewards: Dominating at 3 only)
R.Scenarios.Streak = function(lead)
	local _, my = R.me()
	local streak = A(my, "Streak") or 0
	local need = 3 - streak
	local out = { Scenario = "Streak", Me = my, StreakBefore = streak, Hits = {} }
	if need < 1 then
		out.Error = "the streak is already " .. tostring(streak) .. ": Dominating comes only at exactly 3 (S6 Respawn resets it)"
		publish({ Scenario = "Streak", T = {}, Need = 0 })
		finish(out)
		return
	end
	local t0 = now() + (lead or 2.5)
	local T = {}
	for k = 1, need do
		T[k] = t0 + (k - 1) * 1.2
	end
	publish({ Scenario = "Streak", T = T, Need = need })
	local skip = {}
	for k = 1, need do
		untilT(T[k])
		table.insert(out.Hits, onEnemy(skip, my, 999, "Head", k))
	end
	task.wait(0.3)
	out.StreakAfter = A(my, "Streak")
	finish(out)
end

-- XP4 Assist: the player's body hit (40), then a teammate bot's splat on that bot 0.8 s later (AssistWindow 4 s)
R.Scenarios.Assist = function(lead)
	local _, my = R.me()
	local t0 = now() + (lead or 2.5)
	publish({ Scenario = "Assist", T = { Hit = t0, Kill = t0 + 0.8 } })
	local out = { Scenario = "Assist", Me = my, Hits = {} }
	untilT(t0)
	local e, mate = R.pick(true), R.pick(false)
	if e == nil or mate == nil then
		out.Error = "need an enemy bot outside its base and a living teammate bot (enemy " .. tostring(e) .. ", mate " .. tostring(mate) .. ")"
		finish(out)
		return
	end
	table.insert(out.Hits, R.hit(e, my, 40, "Body"))
	untilT(t0 + 0.8)
	out.VictimBeforeKill = R.why(e) or "hittable"
	table.insert(out.Hits, R.hit(e, mate, 999, "Body"))
	finish(out)
end

-- XP9 / layouts: `n` splats on fresh enemy bots `gap` s apart, the first a head-hit splat when `headFirst`
R.Scenarios.Lines = function(lead, n, gap, headFirst)
	local _, my = R.me()
	local t0 = now() + (lead or 2.5)
	local T = {}
	for k = 1, n or 1 do
		T[k] = t0 + (k - 1) * (gap or 0.6)
	end
	publish({ Scenario = "Lines", T = T })
	local out = { Scenario = "Lines", Me = my, Hits = {} }
	local skip = {}
	for k, t in T do
		untilT(t)
		table.insert(out.Hits, onEnemy(skip, my, 999, if k == 1 and headFirst then "Head" else "Body", k))
	end
	finish(out)
end

-- H1 again after a respawn (optional, last): splat the player with no killer; resets the streak
R.Scenarios.Respawn = function(lead)
	local _, my = R.me()
	local t0 = now() + (lead or 1.5)
	publish({ Scenario = "Respawn", T = { Kill = t0 } })
	untilT(t0)
	local ok, err = pcall(DamageService.Kill, DamageService, my, "System", nil)
	task.wait(0.3)
	finish({ Scenario = "Respawn", Me = my, Ok = ok, Error = if ok then nil else tostring(err), RespawnAt = A(my, "RespawnAt"), RespawnReadyAt = A(my, "RespawnReadyAt") })
end

-- (HUD cleanup strip stage 2, 2026-10-28) the damage arrow: the nearest enemy bot hits the player twice (15 each, 1.5 s
-- apart) through DamageService. The player stands in its own base, where the base fields shelter it (the victim rule of
-- BaseFields.sheltered): the zones are switched off for the two hits only (the panels stay) and always switched back.
R.Scenarios.Hurt = function(lead)
	local _, my = R.me()
	local t0 = now() + (lead or 2)
	local T = { First = t0, Second = t0 + 1.5 }
	publish({ Scenario = "Hurt", T = T })
	local out = { Scenario = "Hurt", Me = my, HpBefore = A(my, "HP"), Hits = {} }
	local e = R.pick(true)
	if e == nil then
		out.Error = "no enemy bot to hit the player"
		finish(out)
		return
	end
	local live = BaseFields.Active()
	BaseFields.SetOverride({ Panels = live.Panels, Zones = {} })
	local ok, err = pcall(function()
		for _, step in { "First", "Second" } do
			untilT(T[step])
			if A(e, "Alive") ~= true then
				e = R.pick(true) or e
			end
			local r = R.hit(my, e, 15, "Body")
			r.Step = step
			local part = root(e)
			r.AttackerAt = if part ~= nil then { math.round(part.Position.X), math.round(part.Position.Y), math.round(part.Position.Z) } else nil
			table.insert(out.Hits, r)
		end
	end)
	BaseFields.SetOverride(nil)
	out.ZonesBack = #BaseFields.Active().Zones
	if not ok then
		out.Error = tostring(err)
	end
	finish(out)
end

R.Scenarios.Status = function()
	local _, my = R.me()
	local out = { Scenario = "Status", Me = my, Team = A(my, "TeamId"), Streak = A(my, "Streak"), Phase = RS:GetAttribute("MatchPhase"),
		Role = RS:GetAttribute("ServerRole"), Bots = {} }
	for _, r in Combatants:GetChildren() do
		if r:GetAttribute("Kind") == "Bot" then
			local id = r:GetAttribute("Id") or tonumber(r.Name)
			table.insert(out.Bots, { Id = id, Team = r:GetAttribute("TeamId"), Hp = r:GetAttribute("HP"), Now = R.why(id) or "hittable" })
		end
	end
	finish(out)
end

function R.Run(name, ...)
	local fn = R.Scenarios[name]
	if fn == nil then
		finish({ Scenario = name, Error = "unknown scenario" })
		return
	end
	local ok, err = pcall(fn, ...)
	if not ok then
		finish({ Scenario = name, Error = tostring(err) })
	end
end

return R

local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function ck(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end
local jobs = HttpService:JSONDecode([==[[{"name": "MatchmakingModel", "path": ["StarterPlayer", "StarterPlayerScripts", "Client", "Controllers", "MatchmakingController", "MatchmakingModel"], "before": 3233170495, "after": 3486586282, "edits": [{"old_string": "\t               CompetitiveFill = \"BotsAfter\" on a Duels playlist (CONTRACT: \"Bots\" starts at once, \"HumansOnly\" never)", "new_string": "\t               CompetitiveFill = \"BotsAfter\" on a Duels playlist (CONTRACT: \"Bots\" starts at once, \"HumansOnly\" never);\n\t               (2026-11-06) or past a playlist's RealPlayerWait (the Duels under \"RealFirst\", the arcade cards)"}, {"old_string": "-- that lets bots fill (MinHumansFraction 0).", "new_string": "-- that lets bots fill (MinHumansFraction 0). (real players first 2026-11-06) A playlist with RealPlayerWait (the Duels\n-- under \"RealFirst\", the arcade cards) reads it once that wait for a real opponent has run out."}, {"old_string": "\tlocal cfg = configOf(config)\n\tlocal matchmaking = cfg.Matchmaking", "new_string": "\tlocal cfg = configOf(config)\n\tlocal waiting = Model.playlist(queueId, cfg)\n\tif waiting ~= nil and waiting.Solo ~= true and waiting.BotFill ~= false then\n\t\tlocal wait = waiting.RealPlayerWait\n\t\tif type(wait) == \"number\" and wait > 0 and wait < math.huge then\n\t\t\treturn wait\n\t\tend\n\tend\n\tlocal matchmaking = cfg.Matchmaking"}]}, {"name": "GamemodesModel", "path": ["StarterPlayer", "StarterPlayerScripts", "Client", "Controllers", "GamemodesController", "GamemodesModel"], "before": 3302550330, "after": 576749217, "edits": [{"old_string": "\ttable.freeze({ \"Find a match\", \"starts at once\" }),", "new_string": "\ttable.freeze({ \"Find a match\", \"a few seconds\" }), -- (2026-11-06) was \"starts at once\": real players first now"}, {"old_string": "\t\ttable.freeze({ Name = \"Duels\", Label = \"DUELS\", Sub = \"Rounds \" .. DOT .. \" one life each \" .. DOT .. \" vs bots for now\", Steps = DUEL_STEPS }),", "new_string": "\t\t-- (2026-11-06, real players first) the Sub was \"... vs bots for now\"\n\t\ttable.freeze({ Name = \"Duels\", Label = \"DUELS\", Sub = \"Rounds \" .. DOT .. \" one life each \" .. DOT .. \" bots fill empty seats\", Steps = DUEL_STEPS }),"}, {"old_string": "-- (\"Bots\" today: Duels vs bots; \"HumansOnly\": real players only)", "new_string": "-- (\"RealFirst\" today (2026-11-06): a real opponent first, then bots; \"Bots\": Duels vs bots; \"HumansOnly\": real players\n-- only)"}, {"old_string": "\tlocal players = if humans then \"Real players only\" elseif n == 1 then \"You vs a bot, for now\" else \"Bots fill every other seat, for now\"\n\tlocal short = if humans then \"Real players only\" elseif n == 1 then \"You vs a bot (for now)\" else \"Bots fill the rest (for now)\"", "new_string": "\tlocal realFirst = fill == \"RealFirst\"\n\tlocal players = if humans\n\t\tthen \"Real players only\"\n\t\telseif realFirst and n == 1 then \"A real player first, else a bot\"\n\t\telseif realFirst then \"Real players first \" .. DOT .. \" bots fill the rest\"\n\t\telseif n == 1 then \"You vs a bot, for now\"\n\t\telse \"Bots fill every other seat, for now\"\n\tlocal short = if humans\n\t\tthen \"Real players only\"\n\t\telseif realFirst and n == 1 then \"Real player first, else a bot\"\n\t\telseif realFirst then \"Real players first + bots\"\n\t\telseif n == 1 then \"You vs a bot (for now)\"\n\t\telse \"Bots fill the rest (for now)\""}]}]]==])
local out = {}
-- check everything first: nothing is written unless every script matches and every hunk applies
local plans = {}
for _, job in ipairs(jobs) do
	local inst = game
	for _, part in ipairs(job.path) do
		inst = inst and inst:FindFirstChild(part)
	end
	assert(inst ~= nil, "missing " .. job.name)
	local src = inst.Source
	local c = ck(src)
	if c ~= job.after then
		assert(c == job.before, job.name .. ": live checksum " .. c .. " is neither before nor after")
		for i, e in ipairs(job.edits) do
			local s, f = string.find(src, e.old_string, 1, true)
			assert(s ~= nil, job.name .. ": hunk " .. i .. " not found")
			assert(string.find(src, e.old_string, f + 1, true) == nil, job.name .. ": hunk " .. i .. " not unique")
			src = string.sub(src, 1, s - 1) .. e.new_string .. string.sub(src, f + 1)
		end
		assert(ck(src) == job.after, job.name .. ": result checksum " .. ck(src) .. " ~= " .. job.after)
		table.insert(plans, { inst = inst, src = src, job = job })
	else
		table.insert(out, job.name .. ": already after")
	end
end
for _, p in ipairs(plans) do
	SES:UpdateSourceAsync(p.inst, function() return p.src end)
	local now = ck(p.inst.Source)
	table.insert(out, p.job.name .. ": " .. p.job.before .. " -> " .. now .. (now == p.job.after and " OK" or " MISMATCH") .. " (" .. #p.inst.Source .. " bytes)")
end
return table.concat(out, "\n")

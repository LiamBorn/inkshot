local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function ck(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end
local jobs = HttpService:JSONDecode([==[[{"name": "QueueConfig", "path": ["ReplicatedStorage", "Shared", "Config", "QueueConfig"], "before": 2452158546, "after": 106367575, "edits": [{"old_string": "\tfirst drops into the lowest-scoring open match that has one), else bots fill in after the wait (RealPlayerWait).\n\t(2026-11-07) The arcade cards no longer wait (ARCADE_REAL_PLAYER_FIRST = false): an ongoing match first, else a new\n\tmatch at once that the next searcher joins.\n]]", "new_string": "\tfirst drops into the lowest-scoring open match that has one), else bots fill in after the wait (RealPlayerWait).\n]]"}, {"old_string": "-- (real players first 2026-11-06) true: a search that finds no open match with a real player in it waits up to\n-- REAL_PLAYER_WAIT s for another searcher before a new bot-filled match starts.\n-- (2026-11-07, the user: \"it should prioritize them joining a current ongoing match for right now\") false: a search\n-- joins the lowest-scoring ongoing match with room at once (as every pass does first), else a new bot-filled match\n-- starts at once and the next searcher drops into it (a just-formed match is open too). Two searchers in the same\n-- pass still form one match together. The Duels keep their wait (COMPETITIVE_FILL). true = the 11-06 wait again.\nlocal ARCADE_REAL_PLAYER_FIRST = false", "new_string": "-- (real players first 2026-11-06) a search that finds no open match with a real player in it waits up to\n-- REAL_PLAYER_WAIT s for another searcher before a new bot-filled match starts (false = the rollback: at once)\nlocal ARCADE_REAL_PLAYER_FIRST = true"}]}, {"name": "spec_Social.MatchFormer", "path": ["ServerStorage", "Tests", "Social", "MatchFormer.spec"], "before": 64467348, "after": 1989312644, "edits": [{"old_string": "\t\tt.it(\"waits about 10-15 s on the Duels (and the arcade cards under ArcadeRealPlayerFirst) only\", function()", "new_string": "\t\tt.it(\"waits about 10-15 s on the Duels and the arcade cards only\", function()"}, {"old_string": "\t\t\tt.expect(WAIT >= 10 and WAIT <= 15).toBe(true)\n\t\t\t-- (2026-11-07) the arcade cards wait only under ArcadeRealPlayerFirst (off: an ongoing match, else at once)\n\t\t\tlocal arcade = QueueConfig.Matchmaking.ArcadeRealPlayerFirst == true\n\t\t\tlocal waiting = {", "new_string": "\t\t\tt.expect(WAIT >= 10 and WAIT <= 15).toBe(true)\n\t\t\tlocal waiting = {"}, {"old_string": "\t\t\t\tQuickTeamDeathmatch = arcade,\n\t\t\t\tQuickCaptureTheFlag = arcade,\n\t\t\t\tQuickFreeForAll = arcade,", "new_string": "\t\t\t\tQuickTeamDeathmatch = true,\n\t\t\t\tQuickCaptureTheFlag = true,\n\t\t\t\tQuickFreeForAll = true,"}, {"old_string": "\t\tt.it(\"an arcade search waits for another player (or, since 11-07, starts at once), two searchers start together\", function()\n\t\t\tlocal arcadeWait = QueueConfig.Matchmaking.ArcadeRealPlayerFirst == true", "new_string": "\t\tt.it(\"an arcade search waits for another player, two searchers start at once (free-for-all too)\", function()"}, {"old_string": "\t\t\t\tlocal startAt = NOW + 0.02 -- (2026-11-07) ArcadeRealPlayerFirst off: a lone search starts at once\n\t\t\t\tif arcadeWait then\n\t\t\t\t\tt.expect(MatchFormer.Form(playlist, solos(1, NOW), NOW + WAIT - 1)).toBeNil()\n\t\t\t\t\tstartAt = NOW + WAIT + 0.02\n\t\t\t\tend\n\t\t\t\tlocal alone = MatchFormer.Form(playlist, solos(1, NOW), startAt) :: MatchFormer.Plan", "new_string": "\t\t\t\tt.expect(MatchFormer.Form(playlist, solos(1, NOW), NOW + WAIT - 1)).toBeNil()\n\t\t\t\tlocal alone = MatchFormer.Form(playlist, solos(1, NOW), NOW + WAIT + 0.02) :: MatchFormer.Plan"}, {"old_string": "\t\tt.it(\"estimates the wait: a lone searcher waits for the real opponent, two start now\", function()\n\t\t\tlocal arcadeWait = QueueConfig.Matchmaking.ArcadeRealPlayerFirst == true\n\t\t\tfor _, id in { \"Duels1v1\", \"Duels4v4\", \"QuickTeamDeathmatch\", \"QuickFreeForAll\" } do", "new_string": "\t\tt.it(\"estimates the wait: a lone searcher waits for the real opponent, two start now\", function()\n\t\t\tfor _, id in { \"Duels1v1\", \"Duels4v4\", \"QuickTeamDeathmatch\", \"QuickFreeForAll\" } do"}, {"old_string": "\t\t\t\tif playlist.Kind == \"Duels\" or arcadeWait then\n\t\t\t\t\tt.expect(MatchFormer.SecondsUntilStart(playlist, 0, 1)).toBe(WAIT)\n\t\t\t\t\tt.expect(MatchFormer.SecondsUntilStart(playlist, 5, 1)).toBe(WAIT - 5)\n\t\t\t\t\tt.expect(MatchFormer.SecondsUntilStart(playlist, WAIT, 1)).toBe(0)\n\t\t\t\telse\n\t\t\t\t\tt.expect(MatchFormer.SecondsUntilStart(playlist, 0, 1)).toBe(0) -- (2026-11-07) arcade: at once\n\t\t\t\tend", "new_string": "\t\t\t\tt.expect(MatchFormer.SecondsUntilStart(playlist, 0, 1)).toBe(WAIT)\n\t\t\t\tt.expect(MatchFormer.SecondsUntilStart(playlist, 5, 1)).toBe(WAIT - 5)\n\t\t\t\tt.expect(MatchFormer.SecondsUntilStart(playlist, WAIT, 1)).toBe(0)"}]}]]==])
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

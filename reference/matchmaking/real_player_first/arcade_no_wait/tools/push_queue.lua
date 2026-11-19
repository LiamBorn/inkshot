local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function ck(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end
local jobs = HttpService:JSONDecode([==[[{"name": "QueueConfig", "path": ["ReplicatedStorage", "Shared", "Config", "QueueConfig"], "before": 106367575, "after": 2452158546, "edits": [{"old_string": "\tfirst drops into the lowest-scoring open match that has one), else bots fill in after the wait (RealPlayerWait).\n]]", "new_string": "\tfirst drops into the lowest-scoring open match that has one), else bots fill in after the wait (RealPlayerWait).\n\t(2026-11-07) The arcade cards no longer wait (ARCADE_REAL_PLAYER_FIRST = false): an ongoing match first, else a new\n\tmatch at once that the next searcher joins.\n]]"}, {"old_string": "-- (real players first 2026-11-06) a search that finds no open match with a real player in it waits up to\n-- REAL_PLAYER_WAIT s for another searcher before a new bot-filled match starts (false = the rollback: at once)\nlocal ARCADE_REAL_PLAYER_FIRST = true", "new_string": "-- (real players first 2026-11-06) true: a search that finds no open match with a real player in it waits up to\n-- REAL_PLAYER_WAIT s for another searcher before a new bot-filled match starts.\n-- (2026-11-07, the user: \"it should prioritize them joining a current ongoing match for right now\") false: a search\n-- joins the lowest-scoring ongoing match with room at once (as every pass does first), else a new bot-filled match\n-- starts at once and the next searcher drops into it (a just-formed match is open too). Two searchers in the same\n-- pass still form one match together. The Duels keep their wait (COMPETITIVE_FILL). true = the 11-06 wait again.\nlocal ARCADE_REAL_PLAYER_FIRST = false"}]}]]==])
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

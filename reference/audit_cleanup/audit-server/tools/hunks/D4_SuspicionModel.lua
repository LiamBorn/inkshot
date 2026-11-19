-- path: ServerScriptService.Server.Services.SecurityService.SuspicionModel
-- D4 (shared#2, server_meta#7): SecurityConfig is the server copy; Kick needs two kinds of evidence unless certain.
return {
	{ [==[⇥* levels: up to the highest level whose Enter (and MinHard) is met; down only after MinDuration,
⇥  to the highest level whose Exit is still met.]==], [==[⇥* levels: up to the highest level whose Enter (and MinHard) is met; down only after MinDuration,
⇥  to the highest level whose Exit is still met.
⇥* (audit 2026-11-12, D4 / server_meta#7) a level with MinHardCategories (Kick) also needs that many evidence categories
⇥  (Entry.HardBy: each category's decayed evidence, counted at HardCategoryMin) unless a CertainCategories one has that
⇥  much: one rule's reports alone never kick.]==] },
	{ [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==], [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==] },
	{ [==[⇥Counts: { [string]: number }, -- reports per category
⇥Incidents: { [string]: Incident },
}]==], [==[⇥Counts: { [string]: number }, -- reports per category
⇥Incidents: { [string]: Incident },
⇥HardBy: { [string]: number }, -- (audit 2026-11-12, D4) each evidence category's share of Hard, decayed with it
}]==] },
	{ [==[⇥⇥Counts = {},
⇥⇥Incidents = {},
⇥}
end]==], [==[⇥⇥Counts = {},
⇥⇥Incidents = {},
⇥⇥HardBy = {}, -- (audit 2026-11-12, D4)
⇥}
end]==] },
	{ [==[⇥table.clear(entry.Counts)
⇥table.clear(entry.Incidents)
end]==], [==[⇥table.clear(entry.Counts)
⇥table.clear(entry.Incidents)
⇥entry.HardBy = {} -- (audit 2026-11-12, D4)
end]==] },
	{ [==[⇥if entry.Hard < EPSILON then
⇥⇥entry.Hard = 0
⇥end
⇥entry.Updated = now
end]==], [==[⇥if entry.Hard < EPSILON then
⇥⇥entry.Hard = 0
⇥end
⇥-- (audit 2026-11-12, D4) each category's evidence decays with the total
⇥local byCategory = entry.HardBy
⇥if byCategory ~= nil then
⇥⇥for category, value in byCategory do
⇥⇥⇥local decayed = value * factor
⇥⇥⇥byCategory[category] = if decayed < EPSILON then nil else decayed
⇥⇥end
⇥end
⇥entry.Updated = now
end

-- (audit 2026-11-12, D4 / server_meta#7) Whether `entry` has the kinds of evidence `level` asks for: MinHardCategories
-- categories with at least HardCategoryMin of decayed evidence each, or one CertainCategories category with that much.
local function enoughKinds(policy: Policy, entry: Entry, level: any): boolean
⇥local needed = level.MinHardCategories
⇥if type(needed) ~= "number" or needed <= 1 then
⇥⇥return true
⇥end
⇥local floor = (policy :: any).HardCategoryMin or 10
⇥local certain: { string } = (policy :: any).CertainCategories or {}
⇥local kinds = 0
⇥for category, value in entry.HardBy or {} do
⇥⇥if value >= floor then
⇥⇥⇥if table.find(certain, category) ~= nil then
⇥⇥⇥⇥return true
⇥⇥⇥end
⇥⇥⇥kinds += 1
⇥⇥end
⇥end
⇥return kinds >= needed
end]==] },
	{ [==[⇥⇥if entry.Score >= level.Enter and entry.Hard >= (level.MinHard or 0) then]==], [==[⇥⇥if entry.Score >= level.Enter and entry.Hard >= (level.MinHard or 0) and enoughKinds(policy, entry, level) then]==] },
	{ [==[⇥if added > 0 then
⇥⇥entry.Score += added
⇥⇥if hard then
⇥⇥⇥entry.Hard += added
⇥⇥end]==], [==[⇥if added > 0 then
⇥⇥entry.Score += added
⇥⇥if hard then
⇥⇥⇥entry.Hard += added
⇥⇥⇥local byCategory = entry.HardBy -- (audit 2026-11-12, D4)
⇥⇥⇥if byCategory == nil then
⇥⇥⇥⇥byCategory = {}
⇥⇥⇥⇥entry.HardBy = byCategory
⇥⇥⇥end
⇥⇥⇥byCategory[category] = (byCategory[category] or 0) + added
⇥⇥end]==] },
}

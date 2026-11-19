# Writes tools/push_<batch>.lua: a checksum-guarded applier of the hunks for the given scripts.
import sys, json
def ck(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h
PATHS = {
    'FillPlan': ['ServerScriptService', 'Server', 'Bots', 'FillPlan'],
    'MatchFormer': ['ServerScriptService', 'Server', 'Services', 'MatchmakingService', 'MatchFormer'],
    'OpenMatches': ['ServerScriptService', 'Server', 'Services', 'MatchmakingService', 'OpenMatches'],
    'MatchPort': ['ServerScriptService', 'Server', 'Services', 'MatchmakingService', 'MatchPort'],
    'QueueConfig': ['ReplicatedStorage', 'Shared', 'Config', 'QueueConfig'],
    'MatchmakingService': ['ServerScriptService', 'Server', 'Services', 'MatchmakingService'],
    'BotService': ['ServerScriptService', 'Server', 'Services', 'BotService'],
    'MatchmakingModel': ['StarterPlayer', 'StarterPlayerScripts', 'Client', 'Controllers', 'MatchmakingController', 'MatchmakingModel'],
    'GamemodesModel': ['StarterPlayer', 'StarterPlayerScripts', 'Client', 'Controllers', 'GamemodesController', 'GamemodesModel'],
    'spec_Social.MatchFormer': ['ServerStorage', 'Tests', 'Social', 'MatchFormer.spec'],
    'spec_Social.Structure': ['ServerStorage', 'Tests', 'Social', 'Structure.spec'],
    'spec_Social.OpenMatches': ['ServerStorage', 'Tests', 'Social', 'OpenMatches.spec'],
    'spec_Social.MatchPort': ['ServerStorage', 'Tests', 'Social', 'MatchPort.spec'],
    'spec_Lobby.Matchmaking': ['ServerStorage', 'Tests', 'Lobby', 'Matchmaking.spec'],
    'spec_Lobby.GamemodesMinimal': ['ServerStorage', 'Tests', 'Lobby', 'GamemodesMinimal.spec'],
    'spec_Rotation.MatchServerBoot': ['ServerStorage', 'Tests', 'Rotation', 'MatchServerBoot.spec'],
}
batch, names = sys.argv[1], sys.argv[2:]
jobs = []
for n in names:
    jobs.append({
        'name': n, 'path': PATHS[n],
        'before': ck(open(f'before/{n}.lua', 'rb').read()),
        'after': ck(open(f'after/{n}.lua', 'rb').read()),
        'edits': json.load(open(f'tools/edits_{n}.json', encoding='utf-8')),
    })
payload = json.dumps(jobs, ensure_ascii=False)
assert ']==]' not in payload
lua = '''local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function ck(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end
local jobs = HttpService:JSONDecode([==[''' + payload + ''']==])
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
return table.concat(out, "\\n")
'''
open(f'tools/push_{batch}.lua', 'w', encoding='utf-8').write(lua)
print(batch, len(lua.encode('utf-8')), 'bytes')

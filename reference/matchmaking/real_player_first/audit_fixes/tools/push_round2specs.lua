local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function ck(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end
local jobs = HttpService:JSONDecode([==[[{"name": "spec_Social.OpenMatches", "path": ["ServerStorage", "Tests", "Social", "OpenMatches.spec"], "before": 3462454183, "after": 3340055443, "edits": [{"old_string": "\n\t\tt.it(\"parses the score and drops a bad one\", function()", "new_string": "\n\t\t-- (live audit 2026-11-06 #7) a server that stopped keeping its entry is probably gone (NoMatchRecord there)\n\t\tt.it(\"skips an entry its match server stopped keeping; a just-formed entry lives by its TTL\", function()\n\t\t\tlocal gone = match(\"gone\", { 1 }, { KeptAt = 80, Score = 0 }) -- the lowest score, but no Keep for 20 s\n\t\t\tlocal alive = match(\"alive\", { 2 }, { KeptAt = 95, Score = 5 })\n\t\t\tlocal fresh = match(\"fresh\", { 3 }, { Score = 9 }) -- published at formation, never kept yet\n\t\t\tt.expect((OpenMatches.pick({ gone, alive }, 1, 100, ADMIT_TTL, 10) :: OpenMatches.OpenMatch).PrivateServerId).toBe(\"ps-alive\")\n\t\t\tt.expect(OpenMatches.pick({ gone }, 1, 100, ADMIT_TTL, 10)).toBeNil()\n\t\t\tt.expect((OpenMatches.pick({ gone }, 1, 100, ADMIT_TTL) :: OpenMatches.OpenMatch).PrivateServerId).toBe(\"ps-gone\") -- no check\n\t\t\tt.expect((OpenMatches.pick({ fresh }, 1, 100, ADMIT_TTL, 10) :: OpenMatches.OpenMatch).PrivateServerId).toBe(\"ps-fresh\")\n\t\t\tt.expect((OpenMatches.parse(gone) :: OpenMatches.OpenMatch).KeptAt).toBe(80)\n\t\tend)\n\n\t\tt.it(\"parses the score and drops a bad one\", function()"}, {"old_string": "\t\t\tt.expect(kept.ScoreTotal).toBe(10)\n\t\t\tt.expect((reg:List(QUEUE)[1] :: OpenMatches.OpenMatch).Score).toBe(6)", "new_string": "\t\t\tt.expect(kept.ScoreTotal).toBe(10)\n\t\t\tt.expect(kept.KeptAt).toBe(clock.Now()) -- (live audit 2026-11-06 #7) the match server's heartbeat\n\t\t\tt.expect((reg:List(QUEUE)[1] :: OpenMatches.OpenMatch).Score).toBe(6)"}, {"old_string": "\t\t\tt.expect(reg:Claim(QUEUE, \"ps-1\", { 99 })).toBeNil() -- now full (2 in + 2 on their way)\n\t\tend)", "new_string": "\t\t\tt.expect(reg:Claim(QUEUE, \"ps-1\", { 99 })).toBeNil() -- now full (2 in + 2 on their way)\n\t\tend)\n\n\t\t-- (live audit 2026-11-06 #7)\n\t\tt.it(\"skips a match whose server stopped keeping its entry (StaleAfter)\", function()\n\t\t\tlocal clock = SocialFakes.clock(100)\n\t\t\tlocal store = MockMemoryStore.new(clock.Now)\n\t\t\tlocal reg = registry(store, clock)\n\t\t\tlocal lobbyA = pool(store, \"A\", clock)\n\t\t\treg:Publish(match(\"1\", { 1, 2 }))\n\t\t\treg:Keep(QUEUE, \"ps-1\", { Humans = { 1, 2 }, Open = true, EndsAt = 400 }) -- kept at 100\n\t\t\tclock.Advance(11) -- no Keep since: the server shut down (its entry is still listed until its TTL)\n\t\t\tlobbyA:Publish(searchEntry(\"S:50\", { 50 }, 105, \"A\"))\n\t\t\tlocal function place(staleAfter: number?)\n\t\t\t\treturn OpenMatches.placeLate({\n\t\t\t\t\tRegistry = reg,\n\t\t\t\t\tPool = lobbyA,\n\t\t\t\t\tQueueId = QUEUE,\n\t\t\t\t\tEntries = lobbyA:Snapshot(QUEUE, 64),\n\t\t\t\t\tNow = clock.Now(),\n\t\t\t\t\tAdmitTtl = ADMIT_TTL,\n\t\t\t\t\tNewToken = function(): string\n\t\t\t\t\t\treturn \"T\"\n\t\t\t\t\tend,\n\t\t\t\t\tStaleAfter = staleAfter,\n\t\t\t\t})\n\t\t\tend\n\t\t\tlocal remaining, placements = place(10)\n\t\t\tt.expect(#placements).toBe(0)\n\t\t\tt.expect(#remaining).toBe(1) -- the search waits for another player / a new match instead\n\t\t\tt.expect(reg:IsAdmitted(QUEUE, \"ps-1\", 50)).toBe(false)\n\t\t\treg:Keep(QUEUE, \"ps-1\", { Humans = { 1, 2 }, Open = true, EndsAt = 400 }) -- it was alive after all\n\t\t\tlocal _, again = place(10)\n\t\t\tt.expect(#again).toBe(1)\n\t\tend)"}]}, {"name": "spec_Rotation.MatchServerBoot", "path": ["ServerStorage", "Tests", "Rotation", "MatchServerBoot.spec"], "before": 3840602710, "after": 3566278108, "edits": [{"old_string": "\tend)\nend", "new_string": "\tend)\n\n\t-- (live audit 2026-11-06, reference/live_audit_2026-11-06/server_roles_matchmaking.md 1.4 / 1.5 / 2.3) checked in the\n\t-- sources, like the rotation's gate: a real match-server boot needs the whole service graph\n\tt.describe(\"live audit 2026-11-06\", function()\n\t\tt.it(\"BotService prebuilds no rotation nav graphs on a match server\", function()\n\t\t\tlocal source = sourceOf(Services.BotService)\n\t\t\tif source == nil then\n\t\t\t\treturn\n\t\t\tend\n\t\t\tt.expect(string.find(source, \"if not RotationConfig.Enabled or isMatchServer() then\", 1, true)).never.toBeNil()\n\t\t\tt.expect(string.find(source, \"return Deployment.IsMatchServer() == true\", 1, true)).never.toBeNil()\n\t\tend)\n\n\t\tt.it(\"a match server refuses custom-lobby actions and the lobby ready interceptor\", function()\n\t\t\tlocal source = sourceOf(Services.MatchmakingService)\n\t\t\tif source == nil then\n\t\t\t\treturn\n\t\t\tend\n\t\t\tlocal handler = string.find(source, \"net:On(\\\"RequestCustomLobbyAction\\\"\", 1, true)\n\t\t\tt.expect(handler).never.toBeNil()\n\t\t\tlocal gate = string.find(source, \"if Deployment.IsMatchServer() then\\n\\t\\t\\treport(player, \\\"Lobby.Rejected\\\", \\\"Info\\\", tostring(action) .. \\\": MatchServer\\\")\", handler, true)\n\t\t\tlocal rotation = string.find(source, \"if rotationRuns() and not\", handler, true)\n\t\t\tt.expect(gate).never.toBeNil()\n\t\t\tt.expect(gate ~= nil and rotation ~= nil and gate < rotation).toBe(true) -- refused before anything else\n\t\t\tt.expect(string.find(source, \"if Deployment.IsMatchServer() or not current:IsInLobby(player.UserId) then\", 1, true)).never.toBeNil()\n\t\tend)\n\n\t\tt.it(\"a match server closes its open-match entries when it shuts down (every arcade playlist)\", function()\n\t\t\tlocal source = sourceOf(Services.MatchmakingService)\n\t\t\tif source == nil then\n\t\t\t\treturn\n\t\t\tend\n\t\t\tlocal bind = string.find(source, \"game:BindToClose(function()\", 1, true)\n\t\t\tt.expect(bind).never.toBeNil()\n\t\t\tlocal close = string.find(source, \"registry:Close(queueId, privateServerId)\", bind, true)\n\t\t\tt.expect(close).never.toBeNil()\n\t\t\tt.expect(string.find(source, \"StaleAfter = 2 * QueueConfig.Matchmaking.OpenMatchRefresh,\", 1, true)).never.toBeNil()\n\t\tend)\n\tend)\nend"}]}]]==])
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

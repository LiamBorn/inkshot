local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Bootstrap", 1251568182, 1802670811, {
	{ [==[⇥-- (audit 2026-11-13, round 4: shared#32) the same Stops in the same order, with a floor for DataService's profile saves: a slow
⇥-- Stop before them is no longer waited for once ShutdownChain.Config.BeforeSave s of the shutdown have passed.
⇥-- Style "Sequential", or a chain that fails to load or run, = Loader.Stop (the old chain)
⇥local chained, chain = pcall(require, serverRoot:FindFirstChild("ShutdownChain") :: any)
⇥if chained and type(chain) == "table" and chain.Config.Style == "SaveFloor" then
⇥⇥local ran, problem = pcall(chain.run, report, { Logger = loaderLogger })
⇥⇥if not ran then
⇥⇥⇥loaderLog:Warn("ShutdownChain failed (%s): the old chain stops the rest", tostring(problem))
⇥⇥⇥Loader.Stop(report, loaderLogger)
⇥⇥end
⇥else
⇥⇥Loader.Stop(report, loaderLogger)
⇥end
end)
]==], [==[⇥Loader.Stop(report, loaderLogger)
end)
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "ShutdownChain.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("ShutdownChain.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")

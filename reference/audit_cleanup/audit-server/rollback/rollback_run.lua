-- audit-server rollback, last step (2026-11-12): run rollback_1..17.lua first (they only store the jobs).
-- WeaponService (back to 833221792) is restored only inside this all-or-none run, with the Shared SecurityConfig readers
-- (and the shared #3 Shared fields): never alone. Weapon-inspect's rollback runs only AFTER this one.
-- All or none: every live checksum must be this session's after-checksum, then every job dry-runs, then all apply.
local SS = game:GetService("ServerStorage")
local H = loadstring(SS.DevTools.AuditServerEditLib.Value)()
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
assert(holder ~= nil, "run rollback_1..17.lua first")
local jobs = {}
for k = 1, 17 do
	local part = holder:FindFirstChild("Part" .. k)
	assert(part ~= nil, "part " .. k .. " missing: run rollback_" .. k .. ".lua")
	for _, j in (loadstring(part.Value) :: any)() do
		table.insert(jobs, j)
	end
end
assert(#jobs == 180, "expected 180 jobs, got " .. #jobs)
-- batch D's readers go back to the Shared copy: it must exist again (the lead's backup), unchanged
local shared = H.resolve("ReplicatedStorage.Shared.Config.SecurityConfig") :: any
assert(shared ~= nil and H.sum(shared.Source) == 1549596653,
	"restore ReplicatedStorage.Shared.Config.SecurityConfig (1549596653) from the lead's backup first")
local out = {}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, "kept (no deletions; the lead removes them): ServerScriptService.Server.Services.SecurityService.SecurityConfig, ServerScriptService.Server.Services.SecurityService.ValidationConfig, ServerScriptService.Server.Services.RankedService.RankedStoreNames, ServerScriptService.Server.Services.AvatarService.RigAccess, ServerScriptService.Server.Services.AdminService.ShutdownNotice, ServerScriptService.Server.Services.AnalyticsService.RequestMeter, ServerScriptService.Server.Services.AnalyticsService.RobloxEvents, ServerScriptService.Server.Services.AdminService.Commands.budgets, ServerScriptService.Server.Services.AdminService.Roles, ServerScriptService.Server.Services.RankedService.RankedProfile, ServerScriptService.Server.Services.RankedService.RankedStop, ServerScriptService.Server.ShutdownChain, ServerStorage.Tests.Audit.Server (every Audit/Server spec: they fail once rolled back)")
holder:Destroy() -- the non-Archivable job store (never saved with the place)
return table.concat(out, "\n")

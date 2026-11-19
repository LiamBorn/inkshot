-- audit-server window 3 pre-check (read-only): every script in the place (client, Shared, ServerScriptService,
-- ServerStorage incl. Tests) that still names a shared #3 block or alias, OUTSIDE the files batch S3 changes and the
-- stored rollback copies. Each hit is "path:line: text" (comment lines marked "--"). Anything that READS a moved field
-- (not SpeedWindow / IntervalTolerance) needs the same one-line change before the push. Writes the ServerStorage.DevTools
-- attribute AuditServerGrep3 = "done <n> scripts\n<hits>".
local patterns = {
	"Movement.Validation", "Squid.Validation", "Framework.Validation", "FRAMEWORK.Validation", "MeleeConfig.Server",
	"MaxMuzzleOffset", "SubWeaponConfig.Framework.Validation",
}
local handled = {}
for _, path in {
	"ReplicatedStorage.Shared.Config.PlayerConfig", "ReplicatedStorage.Shared.Config.WeaponConfig",
	"ReplicatedStorage.Shared.Config.SubWeaponConfig", "ReplicatedStorage.Shared.Config.MeleeConfig",
	"ReplicatedStorage.Shared.Config.NetworkConfig",
	"ServerScriptService.Server.Services.MovementValidationService.MovementValidator",
	"ServerScriptService.Server.Services.MovementValidationService", "ServerScriptService.Server.Services.SpecialService.InkTempest",
	"ServerScriptService.Server.Services.WeaponService.FireValidator",
	"ServerScriptService.Server.Services.WeaponService.Archetypes.Common.ServerKit", "ServerScriptService.Server.Services.WeaponService",
	"ServerScriptService.Server.Services.WeaponService.Melee", "ServerScriptService.Server.Services.ProjectileService",
	"ServerScriptService.Server.Services.BombService",
	"ServerStorage.Tests.Bombs.GrenadeCooldown.spec", "ServerStorage.Tests.Movement.Integration.Validation.spec",
	"ServerStorage.Tests.Movement.LagStalls.spec", "ServerStorage.Tests.Movement.MovementValidator.spec",
	"ServerStorage.Tests.Movement.Slide.spec", "ServerStorage.Tests.QA.Probe.ThreeHitSplat.spec",
	"ServerStorage.Tests.Security.Integration.SpecialAndLobbyExploits.spec", "ServerStorage.Tests.Squid.Integration.SquidLive.spec",
	"ServerStorage.Tests.Squid.SquidValidation.spec", "ServerStorage.Tests.Weapons.Archetypes.ArchetypeConfig.spec",
	"ServerStorage.Tests.Weapons.FireValidator.spec", "ServerStorage.Tests.Weapons.Integration.WeaponLive.spec",
	"ServerStorage.Tests.Weapons.OriginLead.spec", "ServerStorage.Tests.Weapons.ShotGeometry.spec",
	"ServerStorage.Tests.Weapons.WeaponConfig.spec", "ServerStorage.Tests.Audit.Server.FutureClientTime.spec",
} do
	handled[path] = true
end
local flag = game:GetService("ServerStorage").DevTools
flag:SetAttribute("AuditServerGrep3", "running")
task.spawn(function()
	local hits, n = {}, 0
	for _, service in { "ReplicatedStorage", "ReplicatedFirst", "StarterPlayer", "StarterGui", "StarterPack", "Workspace", "ServerScriptService", "ServerStorage" } do
		for _, d in game:GetService(service):GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				n += 1
				local full = d:GetFullName()
				local stored = string.find(full, "_Rollback", 1, true) ~= nil
				if not handled[full] and not stored then
					local ok, src = pcall(function()
						return (d :: any).Source
					end)
					if ok and type(src) == "string" then
						local lineNo = 0
						for line in string.gmatch(src .. "\n", "([^\n]*)\n") do
							lineNo += 1
							for _, pattern in patterns do
								if string.find(line, pattern, 1, true) then
									local text = string.gsub(line, "^%s+", "")
									table.insert(hits, string.format("%s:%d: %s", full, lineNo, string.sub(text, 1, 140)))
									break
								end
							end
						end
					end
				end
				if n % 40 == 0 then
					task.wait()
				end
			end
		end
	end
	flag:SetAttribute("AuditServerGrep3", string.format("done %d scripts\n%s", n, table.concat(hits, "\n")))
end)
return "started"

-- audit-server window 2 (read-only): prints the live sources of the StoreService Lows' files and of shared #3's configs,
-- readers and specs to the Studio log (tools/unpull.py ASRVPULL8 <outdir> rebuilds them, checking bytes + checksum), and
-- greps every script in the place for shared #3's field paths. Writes ServerStorage.DevTools attributes:
-- AuditServerPull = "ASRVPULL8 done <n> (missing: ...)", AuditServerGrep = "<pattern>: <script>, ..." lines.
local TAG = "ASRVPULL8"
local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local S = "ServerScriptService.Server.Services."
local R = "ReplicatedStorage.Shared."
local T = "ServerStorage.Tests."
local paths = {
	-- StoreService Lows
	S .. "StoreService", S .. "StoreService.Store", S .. "StoreService.StoreConfig", S .. "StoreService.GiftInbox",
	S .. "DataService.Gems", S .. "DataService.ProfileSchema",
	-- client_ui_hud#9 (RewardGranted MatchId): the sender, its spec, and whether Net checks server->client payloads
	S .. "ProgressionService.Progression", T .. "Data.Progression.spec", R .. "Networking.Net", R .. "Networking.Remotes",
	R .. "Types.Net",
	-- shared #3: the Shared configs and the Shared code that must keep reading them
	R .. "Config.PlayerConfig", R .. "Config.WeaponConfig", R .. "Config.SubWeaponConfig", R .. "Config.MeleeConfig",
	R .. "Config.NetworkConfig", R .. "Config.SlideConfig", R .. "Config.BalanceConfig", R .. "Weapons.WeaponData",
	R .. "Movement.Slide", R .. "Weapons.Archetypes.Common.ShooterRules", R .. "Weapons.Subs.RequestGate",
	R .. "Networking.Schema", R .. "Paint.PaintTransport",
	-- shared #3: server readers
	S .. "MovementValidationService.MovementValidator", S .. "MovementValidationService", S .. "SpecialService.InkTempest",
	S .. "WeaponService.FireValidator", S .. "WeaponService.Archetypes.Common.ServerKit", S .. "WeaponService",
	S .. "WeaponService.Melee", S .. "ProjectileService", S .. "BombService",
	-- shared #3: specs that read moved fields (audit-gameplay's list)
	T .. "Movement.Integration.Validation.spec", T .. "Movement.LagStalls.spec", T .. "Movement.MovementValidator.spec",
	T .. "Movement.Slide.spec", T .. "Security.Integration.SpecialAndLobbyExploits.spec", T .. "Squid.Integration.SquidLive.spec",
	T .. "Squid.SquidValidation.spec", T .. "Weapons.OriginLead.spec", T .. "QA.Probe.ThreeHitSplat.spec",
	T .. "Weapons.Archetypes.ArchetypeConfig.spec", T .. "Weapons.FireValidator.spec", T .. "Weapons.Integration.WeaponLive.spec",
	T .. "Bombs.GrenadeCooldown.spec", T .. "Weapons.Melee.spec", T .. "Weapons.WeaponConfig.spec", T .. "Weapons.ShotGeometry.spec",
	T .. "Foundation.Schema.spec", T .. "Security.WeaponTiming.spec", T .. "Character.CombatantStore.spec",
	T .. "QA.Integration.RemoteFuzz.spec",
}
local list, missing = {}, {}
for _, p in paths do
	local inst = H.resolve(p)
	if inst ~= nil and inst:IsA("LuaSourceContainer") then
		table.insert(list, inst)
	else
		table.insert(missing, p)
	end
end
-- every Store / gift spec and its support modules (names not known offline)
local tests = game:GetService("ServerStorage"):FindFirstChild("Tests")
for _, d in (if tests then tests:GetDescendants() else {}) do
	if d:IsA("ModuleScript") then
		local full = d:GetFullName()
		if (string.find(full, "Store", 1, true) or string.find(full, "Gift", 1, true)) and table.find(list, d) == nil then
			table.insert(list, d)
		end
	end
end
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c)
		return string.format("\\x%02X", string.byte(c))
	end)
	s = string.gsub(s, "[^ -~]", function(c)
		return string.format("\\x%02X", string.byte(c))
	end)
	return s
end
local flag = game:GetService("ServerStorage").DevTools
flag:SetAttribute("AuditServerPull", TAG .. " running " .. #list)
flag:SetAttribute("AuditServerGrep", "running")
task.spawn(function()
	local lines = 0
	for id, inst in list do
		local src = (inst :: any).Source
		local chunks, cur = {}, ""
		for at = 1, #src, 64 do
			local piece = esc(string.sub(src, at, at + 63))
			if #cur + #piece > 840 then
				table.insert(chunks, cur)
				cur = ""
			end
			cur ..= piece
		end
		if cur ~= "" or #chunks == 0 then
			table.insert(chunks, cur)
		end
		print(string.format("[%s] B %d %d %d %d %s", TAG, id, #chunks, #src, H.sum(src), inst:GetFullName()))
		for i, c in chunks do
			print(string.format("[%s] C %d %d %s|", TAG, id, i, c))
			lines += 1
			if lines % 50 == 0 then
				task.wait()
			end
		end
		task.wait()
	end
	flag:SetAttribute("AuditServerPull", string.format("%s done %d (missing: %s)", TAG, #list, table.concat(missing, ", ")))
	-- the live grep (every script in the place)
	local patterns = {
		"Movement.Validation", "Squid.Validation", "Framework.Validation", "MeleeConfig.Server", "MaxMuzzleOffset",
		"SubWeaponConfig.Framework", "WeaponData.Framework", "SlideConfig.Server",
	}
	local hits: { [string]: { string } } = {}
	local n = 0
	for _, service in { "ReplicatedStorage", "ReplicatedFirst", "StarterPlayer", "StarterGui", "StarterPack", "Workspace", "ServerScriptService", "ServerStorage" } do
		for _, d in game:GetService(service):GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				n += 1
				local ok, src = pcall(function()
					return (d :: any).Source
				end)
				if ok and type(src) == "string" then
					for _, pattern in patterns do
						if string.find(src, pattern, 1, true) then
							hits[pattern] = hits[pattern] or {}
							table.insert(hits[pattern], d:GetFullName())
						end
					end
				end
				if n % 40 == 0 then
					task.wait()
				end
			end
		end
	end
	local out = { string.format("done %d scripts", n) }
	for _, pattern in patterns do
		table.insert(out, pattern .. ": " .. table.concat(hits[pattern] or {}, ", "))
	end
	flag:SetAttribute("AuditServerGrep", table.concat(out, "\n"))
end)
return TAG .. " started " .. #list .. " (missing now: " .. #missing .. ")"

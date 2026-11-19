--!strict
--[[
	Showcase (playtest tooling, Server datamodel) — equips the Studio player's combatant with the weapon
	named by the ServerStorage attribute "ArchetypeShowcase" (and fills the ink tank), so the local
	client can fire it for screenshots / manual checks. Skipped unless the attribute is set:
		-- execute_luau, Server datamodel:
		game.ServerStorage:SetAttribute("ArchetypeShowcase", "InkSniper")
		return game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Archetypes/Integration/Showcase" })
	Then drive the client with WeaponController.DevBridge ("Trigger", "Move", "Jump"). The attribute
	lives only in the playtest datamodel.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")

return function(t: TestKit.Context)
	local weaponId = ServerStorage:GetAttribute("ArchetypeShowcase")
	if not (RunService:IsRunning() and RunService:IsServer()) or type(weaponId) ~= "string" then
		t.skip("archetype showcase (set ServerStorage.ArchetypeShowcase in a playtest)", function() end)
		return
	end
	local CharacterService = (require :: any)(Services:WaitForChild("CharacterService"))
	local WeaponService = (require :: any)(Services:WaitForChild("WeaponService"))
	if not CharacterService:IsStarted() then
		t.skip("archetype showcase (services not booted in this VM: use the DevBridge)", function() end)
		return
	end
	t.it("equips the Studio player with " .. weaponId, function()
		-- The server-side verdict on what the player's client fired since the previous showcase run.
		local stats = WeaponService:GetStats()
		local rejected = {}
		for reason, count in stats.Rejected do
			table.insert(rejected, reason .. "=" .. tostring(count))
		end
		table.sort(rejected)
		local line = string.format("accepted=%d rejected={%s} shotFired=%d", stats.Accepted, table.concat(rejected, ","), stats.ShotFiredSent)
		print("[Showcase] before equipping " .. weaponId .. ": " .. line)
		ServerStorage:SetAttribute("ArchetypeShowcaseStats", line)
		WeaponService:ResetStats()
		local player = Players:GetPlayers()[1]
		t.expect(player).never.toBeNil()
		local combatant = CharacterService:GetCombatantByPlayer(player)
		t.expect(combatant).never.toBeNil()
		t.expect(WeaponService:Equip(combatant.Id, { WeaponId = weaponId, SubWeaponId = "", SpecialId = "" })).toBe(true)
		CharacterService:AddInk(combatant.Id, 100)
		t.expect(WeaponService:GetLoadout(combatant.Id).WeaponId).toBe(weaponId)
	end)
end

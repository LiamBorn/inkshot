--!strict
--[[
	Commands/weapon — swaps players' gun; saved loadouts are untouched (PLAN §6 Players).
	WeaponService:IsImplemented(weaponId) first, then WeaponService:Equip(id, { WeaponId = w,
	SubWeaponId = "", SpecialId = "" }): the weapon becomes the primary, the utility stays and the special
	becomes the weapon's kit special.
	(admin dashboard 2026-10-14, commands helper; reference/admin_dashboard/build/CONTRACT.md §5) [until]:
	  * spawn (the default, the old behaviour): until their next spawn (a spawn re-applies their own loadout).
	  * changed: also the session power Weapon (AdminService.Powers, Player attribute AdminWeapon); PowerEffects
	    re-equips it on every spawn until `unweapon` (the dashboard's "My Loadout") or another `weapon`.
	  * A lobby player (Deployed false, or no combatant) is armed for the deploy (" · starts when you deploy").
	    Before 2026-10-14 a lobby player was skipped. (review fix 2026-10-14) `spawn` arms that one life only
	    (PowerEffects.armOneLife: "for one life"); only an explicit `changed` keeps it until changed.
	  * (review fix 2026-10-14) `spawn` on a player who holds a `changed` gun ends that power (their next spawn brings
	    their own loadout back); `changed` writes the power after the equip, so PowerEffects finds the gun held.
	  * Bots (since 2026-10-14): until their next spawn only; `changed` equips them for this life and says so.
	Owner: players helper (wave 2), admin panel 2026-10-08; commands helper 2026-10-14. Contract:
	reference/admin_panel/CONTRACT.md §4.2, §4.5 (ctx), §4.6 (guards), §5 (Players, Weapon).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Guards = require(script.Parent.Parent.Guards)
local Powers = require(script.Parent.Parent.Powers)
local PowerEffects = require(script.Parent.Parent.PowerEffects) -- (review fix 2026-10-14) one-life weapons
local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

local function weaponName(weaponId: string): string
	local ok, definition = pcall(WeaponData.Get, weaponId)
	if ok and type(definition) == "table" and type(definition.DisplayName) == "string" and definition.DisplayName ~= "" then
		return definition.DisplayName
	end
	return weaponId
end

return {
	Name = "weapon",
	Group = "Players",
	Description = "Swap their gun until their next spawn, or until changed (saved loadouts are untouched)",
	Order = 130,
	Args = {
		{ Name = "players", Type = "Players", Options = { Bots = true } },
		{ Name = "weapon", Type = "Weapon" },
		{ Name = "until", Type = "Choice", Optional = true, Default = "spawn", Options = { Choices = { "spawn", "changed" } } },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }, weaponId: string, untilWhen: string?): any
		local WeaponService = ctx.Services.WeaponService
		local name = weaponName(weaponId)
		if not WeaponService:IsImplemented(weaponId) then
			return ctx.Fail("%s can't be equipped yet", name)
		end
		local keep = untilWhen == "changed"
		local thisLife: { any } = {}
		local kept: { any } = {}
		local nextLife: { any } = {} -- (review fix 2026-10-14) lobby players armed for one life
		local lobby: { any } = {}
		local problems: { string } = {}
		for _, target in targets do
			if target.Kind == "Player" and PowerCommand.inLobby(ctx, target) then
				-- armed: equipped at the deploy. (review fix 2026-10-14, #4) "changed" keeps it; "spawn" (the default)
				-- is that one life only (PowerEffects clears it after the deploy's spawn)
				if keep then
					PowerEffects.clearOneLife(target.Player)
					Powers.SetForPlayer(target.Player, "Weapon", weaponId)
					table.insert(kept, target)
					table.insert(lobby, target)
				else
					PowerEffects.armOneLife(target.Player, weaponId)
					table.insert(nextLife, target) -- every one of them is in the lobby
				end
				continue
			end
			local id = ctx.CombatantOf(target)
			if id == nil then
				table.insert(problems, string.format("%s has no character yet", tostring(target.Name)))
				continue
			end
			local keepThis = keep and target.Kind == "Player"
			if target.Kind == "Player" then
				-- (review fix 2026-10-14, #11) a new choice replaces an earlier one: "spawn" ends a "changed" gun, so their
				-- next spawn brings their own loadout back
				PowerEffects.clearOneLife(target.Player)
				if not keepThis and Powers.ForPlayer(target.Player).Weapon ~= nil then
					Powers.SetForPlayer(target.Player, "Weapon", nil)
				end
			end
			local equipped = WeaponService:Equip(id, { WeaponId = weaponId, SubWeaponId = "", SpecialId = "" })
			if keepThis then
				-- (review fix 2026-10-14, #11) the power last: PowerEffects then finds the gun already held
				Powers.SetForPlayer(target.Player, "Weapon", weaponId)
			end
			if equipped then
				table.insert(if keepThis then kept else thisLife, target)
				if keep and target.Kind == "Bot" then
					table.insert(problems, string.format("%s is a bot: until its next spawn", tostring(target.Name)))
				end
			elseif keepThis then
				table.insert(kept, target)
				table.insert(problems, string.format("Couldn't equip %s on %s now: from their next spawn", name, tostring(target.Name)))
			else
				table.insert(problems, string.format("Couldn't equip %s on %s", name, tostring(target.Name)))
			end
		end
		if #thisLife == 0 and #kept == 0 and #nextLife == 0 then
			if #problems == 1 then
				return ctx.Fail("%s", problems[1])
			end
			return ctx.Lines("Nobody got a new weapon", problems, false)
		end
		local parts: { string } = {}
		if #thisLife > 0 then
			table.insert(parts, string.format("Gave %s the %s until their next spawn", ctx.Describe(thisLife), name))
		end
		if #nextLife > 0 then
			table.insert(
				parts,
				string.format("Gave %s the %s for one life", ctx.Describe(nextLife), name) .. PowerCommand.lobbySuffix(ctx, nextLife, nextLife)
			)
		end
		if #kept > 0 then
			table.insert(
				parts,
				string.format("Gave %s the %s until changed", ctx.Describe(kept), name) .. PowerCommand.lobbySuffix(ctx, lobby, kept)
			)
		end
		local text = table.concat(parts, "; ")
		if #problems > 0 then
			return ctx.Lines(text, problems)
		end
		return ctx.Ok("%s", text)
	end,
}

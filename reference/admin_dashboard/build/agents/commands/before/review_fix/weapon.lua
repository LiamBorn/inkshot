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
	  * A lobby player (Deployed false, or no combatant) always gets `changed`: armed for the deploy
	    (" · starts when you deploy"). Before 2026-10-14 a lobby player was skipped.
	  * Bots (since 2026-10-14): until their next spawn only; `changed` equips them for this life and says so.
	Owner: players helper (wave 2), admin panel 2026-10-08; commands helper 2026-10-14. Contract:
	reference/admin_panel/CONTRACT.md §4.2, §4.5 (ctx), §4.6 (guards), §5 (Players, Weapon).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Guards = require(script.Parent.Parent.Guards)
local Powers = require(script.Parent.Parent.Powers)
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
		local lobby: { any } = {}
		local problems: { string } = {}
		for _, target in targets do
			if target.Kind == "Player" and PowerCommand.inLobby(ctx, target) then
				Powers.SetForPlayer(target.Player, "Weapon", weaponId) -- armed: equipped at the deploy
				table.insert(kept, target)
				table.insert(lobby, target)
				continue
			end
			local id = ctx.CombatantOf(target)
			if id == nil then
				table.insert(problems, string.format("%s has no character yet", tostring(target.Name)))
				continue
			end
			local keepThis = keep and target.Kind == "Player"
			if keepThis then
				Powers.SetForPlayer(target.Player, "Weapon", weaponId)
			end
			if WeaponService:Equip(id, { WeaponId = weaponId, SubWeaponId = "", SpecialId = "" }) then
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
		if #thisLife == 0 and #kept == 0 then
			if #problems == 1 then
				return ctx.Fail("%s", problems[1])
			end
			return ctx.Lines("Nobody got a new weapon", problems, false)
		end
		local parts: { string } = {}
		if #thisLife > 0 then
			table.insert(parts, string.format("Gave %s the %s until their next spawn", ctx.Describe(thisLife), name))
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

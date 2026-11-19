--!strict
--[[
	Commands/unweapon: clears an admin weapon, "My Loadout" on the dashboard (admin dashboard 2026-10-14).
	Clears the session power Weapon (AdminService.Powers, Player attribute AdminWeapon) and, for a player alive in the
	round, re-equips their own loadout now (PowerEffects.equipOwnLoadout: what their next spawn would equip, through
	WeaponService:EquipSlots; nothing happens when they already carry it). So it also ends a `weapon ... spawn` swap.
	A splatted player gets their loadout back at the respawn, a lobby player at the deploy. A mode that picks the
	weapons (Gun Game) keeps the current gun until their next spawn, and the answer says so. Players only.
	Args: [players = me]. Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5.
]]

local Guards = require(script.Parent.Parent.Guards)
local Powers = require(script.Parent.Parent.Powers)
local PowerEffects = require(script.Parent.Parent.PowerEffects)
local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

return {
	Name = "unweapon",
	Group = "Players",
	Description = "Clear an admin weapon: back to their own loadout",
	Order = 131,
	Args = {
		{ Name = "players", Type = "Players", Optional = true, Default = "me" },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }): any
		local DamageService = ctx.Services.DamageService
		local now: { any } = {}
		local later: { any } = {}
		local problems: { string } = {}
		for _, target in targets do
			if target.Kind ~= "Player" or target.Player == nil then
				table.insert(problems, string.format("%s is a bot: its weapon lasts until its next spawn", tostring(target.Name)))
				continue
			end
			PowerEffects.clearOneLife(target.Player) -- (review fix 2026-10-14) a one-life lobby weapon too
			if Powers.ForPlayer(target.Player).Weapon ~= nil then
				Powers.SetForPlayer(target.Player, "Weapon", nil)
			end
			local id = if PowerCommand.inLobby(ctx, target) then nil else ctx.CombatantOf(target)
			if id == nil or not DamageService:IsAlive(id) then
				table.insert(later, target)
				continue
			end
			local ok, why = PowerEffects.equipOwnLoadout(ctx.Services, id, target.Player)
			if ok then
				table.insert(now, target)
			else
				table.insert(problems, string.format("%s: %s, so the gun stays until their next spawn", tostring(target.Name), why or "couldn't equip their loadout"))
			end
		end
		if #now == 0 and #later == 0 then
			return ctx.Fail("%s", problems[1] or "Nobody to change")
		end
		local parts: { string } = {}
		if #now > 0 then
			table.insert(parts, string.format("Back to their own loadout: %s", ctx.Describe(now)))
		end
		if #later > 0 then
			table.insert(parts, string.format("Admin weapon cleared: %s (their own loadout at the next spawn)", ctx.Describe(later)))
		end
		local text = table.concat(parts, "; ")
		if #problems > 0 then
			return ctx.Lines(text, problems)
		end
		return ctx.Ok("%s", text)
	end,
}

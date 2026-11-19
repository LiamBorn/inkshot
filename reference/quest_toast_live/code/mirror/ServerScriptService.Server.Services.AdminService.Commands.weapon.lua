--!strict
--[[
	Commands/weapon — swaps players' gun until their next spawn; saved loadouts are untouched (PLAN §6 Players).
	WeaponService:IsImplemented(weaponId) first, then WeaponService:Equip(id, { WeaponId = w,
	SubWeaponId = "", SpecialId = "" }): the weapon becomes the primary, the utility stays and the special
	becomes the weapon's kit special. A spawn re-applies the player's saved loadout, so a lobby player
	(Deployed false) is skipped: the swap would end as soon as they deploy.
	Owner: players helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2,
	§4.5 (ctx), §4.6 (guards), §5 (Players, Weapon).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Guards = require(script.Parent.Parent.Guards)

local DEPLOYED = Keys.PlayerAttributes.Deployed

local function inLobby(target: any): boolean
	if target.Kind ~= "Player" or target.Player == nil then
		return false
	end
	local ok, deployed = pcall(function(): any
		return target.Player:GetAttribute(DEPLOYED)
	end)
	return ok and deployed == false
end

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
	Description = "Swap their gun until their next spawn (saved loadouts are untouched)",
	Order = 130,
	Args = {
		{ Name = "players", Type = "Players" },
		{ Name = "weapon", Type = "Weapon" },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }, weaponId: string): any
		local WeaponService = ctx.Services.WeaponService
		local name = weaponName(weaponId)
		if not WeaponService:IsImplemented(weaponId) then
			return ctx.Fail("%s can't be equipped yet", name)
		end
		local equipped: { any } = {}
		local problems: { string } = {}
		for _, target in targets do
			if inLobby(target) then
				table.insert(problems, string.format("%s is in the lobby (a deploy brings back their loadout)", tostring(target.Name)))
				continue
			end
			local id = ctx.CombatantOf(target)
			if id == nil then
				table.insert(problems, string.format("%s has no character yet", tostring(target.Name)))
			elseif WeaponService:Equip(id, { WeaponId = weaponId, SubWeaponId = "", SpecialId = "" }) then
				table.insert(equipped, target)
			else
				table.insert(problems, string.format("Couldn't equip %s on %s", name, tostring(target.Name)))
			end
		end
		if #equipped == 0 then
			if #problems == 1 then
				return ctx.Fail(problems[1])
			end
			return ctx.Lines("Nobody got a new weapon", problems, false)
		end
		local text = string.format("Gave %s the %s until their next spawn", ctx.Describe(equipped), name)
		if #problems > 0 then
			return ctx.Lines(text, problems)
		end
		return ctx.Ok(text)
	end,
}

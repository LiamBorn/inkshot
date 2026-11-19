--!strict
--[[
	Commands/refill — full ink and full magazines for players in the round (PLAN §6 Players).
	CharacterService:AddInk(id, PlayerConfig.Ink.Max) + WeaponService:RefillAmmo(id) (every slot's
	magazine, cancelling a running reload). Splatted targets are skipped: their next spawn refills them.
	Owner: players helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2,
	§4.5 (ctx), §4.6 (guards), §5 (Players).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Guards = require(script.Parent.Parent.Guards)

return {
	Name = "refill",
	Group = "Players",
	Description = "Full ink and full magazines",
	Order = 120,
	Args = {
		{ Name = "players", Type = "Players", Optional = true, Default = "me", Needs = "Body" },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }): any
		local DamageService = ctx.Services.DamageService
		local CharacterService = ctx.Services.CharacterService
		local WeaponService = ctx.Services.WeaponService
		local refilled: { any } = {}
		local skipped: { any } = {}
		for _, target in targets do
			local id = ctx.CombatantOf(target)
			if id ~= nil and DamageService:IsAlive(id) then
				CharacterService:AddInk(id, PlayerConfig.Ink.Max)
				WeaponService:RefillAmmo(id)
				table.insert(refilled, target)
			else
				table.insert(skipped, target)
			end
		end
		if #refilled == 0 then
			return ctx.Fail("Can't refill %s right now (splatted)", ctx.Describe(targets))
		end
		if #skipped > 0 then
			return ctx.Ok("Refilled ink and ammo for %s; %s splatted", ctx.Describe(refilled), ctx.Describe(skipped))
		end
		return ctx.Ok("Refilled ink and ammo for %s", ctx.Describe(refilled))
	end,
}

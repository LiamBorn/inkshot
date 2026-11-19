--!strict
--[[
	Commands/heal — full health and ink for players or bots in the round (PLAN §6 Players).
	DamageService:ResetHealth (full HP, combat history cleared) + CharacterService:AddInk(Ink.Max).
	A splatted target stays splatted (ResetHealth never revives) and is skipped.
	Owner: server helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Guards = require(script.Parent.Parent.Guards)

return {
	Name = "heal",
	Aliases = { "hp" },
	Group = "Players",
	Description = "Full health and ink",
	Order = 110,
	Args = {
		{
			Name = "players",
			Type = "Players",
			Optional = true,
			Default = "me",
			Needs = "Body",
			Options = { Bots = true },
		},
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }): any
		local DamageService = ctx.Services.DamageService
		local CharacterService = ctx.Services.CharacterService
		local healed: { any } = {}
		local skipped: { any } = {}
		for _, target in targets do
			local id = ctx.CombatantOf(target)
			if id ~= nil and DamageService:IsAlive(id) then
				DamageService:ResetHealth(id)
				CharacterService:AddInk(id, PlayerConfig.Ink.Max)
				table.insert(healed, target)
			else
				table.insert(skipped, target)
			end
		end
		if #healed == 0 then
			return ctx.Fail("Can't heal %s right now (splatted)", ctx.Describe(targets))
		end
		if #skipped > 0 then
			return ctx.Ok("Healed %s; %s splatted", ctx.Describe(healed), ctx.Describe(skipped))
		end
		return ctx.Ok("Healed %s", ctx.Describe(healed))
	end,
}

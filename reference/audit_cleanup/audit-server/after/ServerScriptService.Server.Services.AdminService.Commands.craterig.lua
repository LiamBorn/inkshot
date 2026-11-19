--!strict
--[[
	Commands/craterig — forces the rarity of the caller's own next crate rolls (skin crates build, helper B, 2026-10-12;
	reference/skin_crates/build/CONTRACT.md §4 Rig, PLAN.md §6.1 "craterig"). Contract: reference/admin_panel/
	CONTRACT.md §4.2, §4.5, §5 (Choice, Number).

	  craterig <tier> <count 1..CrateConfig.MaxOpen>
	  CrateService:Rig(caller, tier, count): the caller's next `count` rolled crates come out `tier` (a crate without a
	  skin of that tier gives the best tier below it). Session only (this server, until the caller leaves), the caller's
	  own crates only, never saved; the next rig replaces it. Logged (ctx.Log) besides the admin audit line.
	(audit 2026-11-12, D3 / server_meta#10) Studio only: crates are paid random items (gems), so a live server never rigs
	a roll (CrateService:Rig refuses there too).
	  Tier choices: every tier some crate has skins of (Common..Legendary today; Mythic appears with its first skin).
	Never fires a remote or opens a store itself.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)

-- Tiers some crate has a skin of, Common first.
local CHOICES: { string } = {}
for _, tier in CrateConfig.Tiers do
	for _, crate in CrateConfig.List do
		if #CrateConfig.skinsOf(crate.Id, tier) > 0 then
			table.insert(CHOICES, tier)
			break
		end
	end
end

local function crateService(ctx: any): any
	local ok, service = pcall(function(): any
		return ctx.Services.CrateService
	end)
	return if ok then service else nil
end

local function run(ctx: any, tier: any, count: any): any
	if ctx.IsStudio ~= true then -- (audit 2026-11-12, D3 / server_meta#10)
		return ctx.Fail("Crate rigging is a Studio test tool: never on a live server")
	end
	local service = crateService(ctx)
	if service == nil then
		return ctx.Fail("Crates aren't available")
	end
	if type(tier) ~= "string" or table.find(CHOICES, tier) == nil then
		return ctx.Fail("Pick a rarity")
	end
	if type(count) ~= "number" or count ~= math.floor(count) or count < 1 or count > CrateConfig.MaxOpen then
		return ctx.Fail("Pick 1 to %d crates", CrateConfig.MaxOpen)
	end
	local ok, why = service:Rig(ctx.Caller, tier, count)
	if not ok then
		return ctx.Fail("%s", tostring(why or "failed"))
	end
	ctx.Log("%s (%d) rigged their next %d crate roll%s to %s", tostring(ctx.Caller.Name), ctx.Caller.UserId, count, if count == 1 then "" else "s", tier)
	return ctx.Ok("Your next %d crate%s roll %s (this server only, your own crates)", count, if count == 1 then "" else "s", tier)
end

return {
	Name = "craterig",
	Aliases = { "forcerarity" },
	Group = "Data",
	Description = "Force the rarity of your own next crate rolls (Studio only)",
	Order = 439,
	Args = {
		{ Name = "tier", Type = "Choice", Options = { Choices = CHOICES } },
		{
			Name = "count",
			Type = "Number",
			Options = { Min = 1, Max = CrateConfig.MaxOpen, Integer = true, Presets = { 1, 5, 10 } },
		},
	},
	Run = run,
}

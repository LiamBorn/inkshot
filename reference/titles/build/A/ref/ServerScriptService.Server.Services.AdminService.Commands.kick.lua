--!strict
--[[
	Commands/kick — disconnects a player with a reason; never another admin (PLAN §6 Moderation, §7b).
	Owner: data helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md
	§4.2 (Confirm, StudioDryRun), §4.3 (effects), §4.5 (ctx), §4.6 (NotAdmin, MaxTextLength), §5.

	Args: player (Player, no bots), reason (Text, Span, optional; Default "Removed by an admin"),
	then the confirm prompt. Guards: NotAdmin (an admin can never be kicked) and MaxTextLength 400.
	The reason is filtered for the target (effects.FilterForUser); a filter failure refuses and nobody
	is kicked. Then effects.Kick(player, filtered reason). In Studio (ctx.DryRun) it only reports what
	it would do: no filter call, no kick.
]]

local Guards = require(script.Parent.Parent.Guards)

local DEFAULT_REASON = "Removed by an admin"
local MAX_REASON = 400

local function run(ctx: any, target: any, reason: any): any
	if type(target) ~= "table" or target.Kind ~= "Player" or target.Player == nil then
		return ctx.Fail("Pick a player")
	end
	if target.Player == ctx.Caller then
		return ctx.Fail("You can't kick yourself")
	end
	local text = if type(reason) == "string" and reason ~= "" then reason else DEFAULT_REASON
	if ctx.DryRun then
		return ctx.Ok('Studio dry run: would kick %s ("%s")', target.Name, text)
	end
	local effects = ctx.Effects
	local called, ok, filtered = pcall(effects.FilterForUser, text, ctx.Caller.UserId, target.UserId)
	if not called or ok ~= true or type(filtered) ~= "string" or filtered == "" then
		return ctx.Fail("Couldn't filter the reason, so %s wasn't kicked", target.Name)
	end
	local kicked, problem = pcall(effects.Kick, target.Player, filtered)
	if not kicked then
		return ctx.Fail("Couldn't kick %s: %s", target.Name, tostring(problem))
	end
	ctx.Log("kicked %s (%d): %s", target.Name, target.UserId, text)
	return ctx.Ok("Kicked %s", target.Name)
end

return {
	Name = "kick",
	Group = "Moderation",
	Description = "Disconnect a player with a reason (never an admin)",
	Order = 500,
	Confirm = true,
	StudioDryRun = true,
	Args = {
		{ Name = "player", Type = "Player" },
		{
			Name = "reason",
			Type = "Text",
			Optional = true,
			Default = DEFAULT_REASON,
			Options = { Span = true, MaxLength = MAX_REASON },
		},
	},
	Guards = { Guards.NotAdmin(1), Guards.MaxTextLength(2, MAX_REASON) },
	Run = run,
}

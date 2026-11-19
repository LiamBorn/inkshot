--!strict
--[[
	Commands/ban — bans a player from every server of the game; never another admin (PLAN §6
	Moderation, §7b: Cmdr's ban).
	Owner: data helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md
	§4.2 (Confirm, StudioDryRun), §4.3 (effects), §4.5 (ctx), §4.6 (NotAdmin, MaxTextLength), §5.

	Args: player (Player, no bots), duration (Duration: whole seconds, -1 = forever), reason (Text,
	Span), then the confirm prompt. Guards: NotAdmin (an admin can never be banned), MaxTextLength 400.
	The reason is filtered for the target (effects.FilterForUser); a filter failure refuses. Then
	effects.Ban (pcall Players:BanAsync) with
		{ UserIds = { id }, Duration = seconds or -1, DisplayReason = filtered reason (≤ 400),
		  PrivateReason = reason .. " (admin <caller UserId>)" (≤ 1000), ExcludeAltAccounts = false,
		  ApplyToUniverse = true }
	BanAsync also removes the player from the servers they are in. No ban DataStore (Roblox's ban API
	needs none; Tests/Data/SingleStore forbids new stores). In Studio (ctx.DryRun) it only reports what
	it would do: no filter call, no ban.
]]

local Guards = require(script.Parent.Parent.Guards)

local MAX_REASON = 400
local MAX_PRIVATE = 1000

local function clip(text: string, limit: number): string
	if (utf8.len(text) or #text) <= limit then
		return text
	end
	local cut = utf8.offset(text, limit + 1)
	return if cut ~= nil then string.sub(text, 1, cut - 1) else string.sub(text, 1, limit)
end

-- 604800 -> "for 7 days", -1 -> "forever"
local function lengthText(seconds: number): string
	if seconds == -1 then
		return "forever"
	end
	for _, unit in { { 86400, "day" }, { 3600, "hour" }, { 60, "minute" } } do
		local size = unit[1] :: number
		if seconds >= size and seconds % size == 0 then
			local count = seconds // size
			return string.format("for %d %s%s", count, unit[2] :: string, if count == 1 then "" else "s")
		end
	end
	return string.format("for %d seconds", seconds)
end

local function run(ctx: any, target: any, seconds: any, reason: any): any
	if type(target) ~= "table" or target.Kind ~= "Player" or target.Player == nil then
		return ctx.Fail("Pick a player")
	end
	if target.Player == ctx.Caller then
		return ctx.Fail("You can't ban yourself")
	end
	local valid = type(seconds) == "number" and seconds == math.floor(seconds) and (seconds > 0 or seconds == -1)
	if not valid then
		return ctx.Fail("Pick how long the ban lasts")
	end
	local duration = seconds :: number
	if type(reason) ~= "string" or reason == "" then
		return ctx.Fail("Type a reason")
	end
	local length = lengthText(duration)
	if ctx.DryRun then
		return ctx.Ok('Studio dry run: would ban %s %s ("%s")', target.Name, length, reason)
	end
	local effects = ctx.Effects
	local called, ok, filtered = pcall(effects.FilterForUser, reason, ctx.Caller.UserId, target.UserId)
	if not called or ok ~= true or type(filtered) ~= "string" or filtered == "" then
		return ctx.Fail("Couldn't filter the reason, so %s wasn't banned", target.Name)
	end
	local config = {
		UserIds = { target.UserId },
		Duration = duration,
		DisplayReason = clip(filtered, MAX_REASON),
		PrivateReason = clip(string.format("%s (admin %d)", reason, ctx.Caller.UserId), MAX_PRIVATE),
		ExcludeAltAccounts = false,
		ApplyToUniverse = true,
	}
	local ran, banned, problem = pcall(effects.Ban, config)
	if not ran then
		return ctx.Fail("Couldn't ban %s: %s", target.Name, tostring(banned))
	end
	if banned ~= true then
		return ctx.Fail("Couldn't ban %s: %s", target.Name, tostring(problem or "the ban was refused"))
	end
	ctx.Log("banned %s (%d) %s: %s", target.Name, target.UserId, length, reason)
	return ctx.Ok("Banned %s %s", target.Name, length)
end

return {
	Name = "ban",
	Group = "Moderation",
	Description = "Ban a player from every server (never an admin)",
	Order = 510,
	Confirm = true,
	StudioDryRun = true,
	Args = {
		{ Name = "player", Type = "Player" },
		{ Name = "duration", Type = "Duration" },
		{ Name = "reason", Type = "Text", Options = { Span = true, MaxLength = MAX_REASON } },
	},
	Guards = { Guards.NotAdmin(1), Guards.MaxTextLength(3, MAX_REASON) },
	Run = run,
}

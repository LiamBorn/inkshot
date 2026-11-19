--!strict
--[[
	Commands/unban — lifts a ban (PLAN §6 Moderation).
	Owner: data helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md
	§4.2 (StudioDryRun), §4.3 (effects), §4.5 (ctx), §5 (User).

	Args: user (User: a username or a UserId; the banned player is offline). A numeric string is used
	as the UserId; a name goes through effects.GetUserIdFromName (Players:GetUserIdFromNameAsync, may
	yield; an unknown name refuses). Then effects.Unban (pcall Players:UnbanAsync) with
	{ UserIds = { id }, ApplyToUniverse = true }. In Studio (ctx.DryRun) it only reports what it would
	do: the name is still looked up, nothing is unbanned.
]]

local function run(ctx: any, user: any): any
	local text = if type(user) == "string" then string.match(user, "^%s*(.-)%s*$") or "" else ""
	if text == "" then
		return ctx.Fail("Type a username or a UserId")
	end
	local effects = ctx.Effects
	local userId: number? = nil
	local label = text
	if string.match(text, "^%d+$") ~= nil then
		userId = tonumber(text)
	else
		local called, found = pcall(effects.GetUserIdFromName, text)
		if called and type(found) == "number" then
			userId = found
			label = string.format("%s (%d)", text, found)
		end
	end
	if userId == nil or userId <= 0 then
		return ctx.Fail("No Roblox user is called %s", text)
	end
	if ctx.DryRun then
		return ctx.Ok("Studio dry run: would unban %s", label)
	end
	local ran, unbanned, problem = pcall(effects.Unban, { UserIds = { userId }, ApplyToUniverse = true })
	if not ran then
		return ctx.Fail("Couldn't unban %s: %s", label, tostring(unbanned))
	end
	if unbanned ~= true then
		return ctx.Fail("Couldn't unban %s: %s", label, tostring(problem or "the unban was refused"))
	end
	ctx.Log("unbanned %s", label)
	return ctx.Ok("Unbanned %s", label)
end

return {
	Name = "unban",
	Group = "Moderation",
	Description = "Lift a ban (username or UserId)",
	Order = 520,
	StudioDryRun = true,
	Args = {
		{ Name = "user", Type = "User" },
	},
	Run = run,
}

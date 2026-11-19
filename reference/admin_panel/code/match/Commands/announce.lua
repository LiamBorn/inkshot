--!strict
--[[
	Commands/announce — a banner for everyone, in the lobby and in matches (PLAN §6, §7b).
	The text (Text with Options.Span: it may fill the remaining arg slots; the dispatcher joins them) goes through
	the FilterBroadcast effect (TextService FilterStringAsync + GetNonChatStringForBroadcastAsync); a filter
	failure refuses the command and nothing is sent. Then the FireAll effect sends
	Notify { Kind = "AdminAnnouncement", Text = filtered, Data = { From = caller.DisplayName } } (CONTRACT §4.4),
	which AdminController shows as the banner.
	Owner: match helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2, §4.4.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MAX_LENGTH = 200 -- characters on the banner

-- AdminProtocol.Notify.Announcement, loaded without letting a missing module break the command.
local function announcementKind(): string
	local ok, kind = pcall(function(): any
		return (require :: any)((ReplicatedStorage :: any).Shared.Admin.AdminProtocol).Notify.Announcement
	end)
	return if ok and type(kind) == "string" then kind else "AdminAnnouncement"
end

return {
	Name = "announce",
	Aliases = { "say", "broadcast" },
	Group = "Match",
	Description = "Show a banner to everyone",
	Order = 280,
	Args = {
		{ Name = "message", Type = "Text", Options = { Span = true, MaxLength = MAX_LENGTH } },
	},
	Run = function(ctx: any, text: string): any
		local effects = ctx.Effects
		local filter = if type(effects) == "table" then effects.FilterBroadcast else nil
		local fireAll = if type(effects) == "table" then effects.FireAll else nil
		if type(filter) ~= "function" or type(fireAll) ~= "function" then
			return ctx.Fail("Announcements aren't available")
		end
		local caller = ctx.Caller
		local userId = if caller ~= nil then caller.UserId else nil
		local called, ok, filtered = pcall(filter, text, userId)
		if not called or ok ~= true or type(filtered) ~= "string" or string.match(filtered, "^%s*$") ~= nil then
			ctx.Log("announcement not sent: the filter failed (%s)", tostring(if called then filtered else ok))
			return ctx.Fail("Couldn't filter the message, so it wasn't sent")
		end
		local from = if caller ~= nil and type(caller.DisplayName) == "string" then caller.DisplayName else "Admin"
		fireAll({ Kind = announcementKind(), Text = filtered, Data = { From = from } })
		return ctx.Ok("Announced to everyone")
	end,
}

--!strict
--[[
	ShutdownNotice — (audit 2026-11-13, rules + scale "Update day" / overnight decision 11) what a closing server tells its
	players. Bootstrap's BindToClose passes Roblox's close reason here: on a developer update or a developer shutdown every
	player gets the admin banner (Notify "AdminAnnouncement", the path the admin `shutdown` command uses) before the
	services stop; DataService:Stop then flushes the saves as before. Other reasons (empty server, Roblox's own) say nothing.
	(audit 2026-11-14, round 8 C) The soft-shutdown teleport (a lobby server sends its players to a fresh server of the
	new version) is built behind SoftShutdown.Config.Enabled, OFF by default (ServerScriptService.Server.SoftShutdown, run
	by ShutdownChain with Bootstrap's close reason). This notice is unchanged either way.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminProtocol = require(ReplicatedStorage.Shared.Admin.AdminProtocol)

local ShutdownNotice = {}

ShutdownNotice.From = "INKSHOT"
ShutdownNotice.Texts = table.freeze({
	DeveloperUpdate = "Server restarting for an update. Your progress is being saved.",
	DeveloperShutdown = "Server shutting down. Your progress is being saved.",
})

-- The close reason's name ("Unknown" when the runtime passes none).
function ShutdownNotice.reasonName(reason: any): string
	return if typeof(reason) == "EnumItem" then reason.Name else "Unknown"
end

-- The Notify payload for a close reason, or nil when the players are not told.
function ShutdownNotice.payload(reason: any): { [string]: any }?
	local name = ShutdownNotice.reasonName(reason)
	local text = ShutdownNotice.Texts[name]
	if text == nil then
		return nil
	end
	return {
		Kind = AdminProtocol.Notify.Announcement,
		Text = text,
		Data = { From = ShutdownNotice.From, Shutdown = true, Reason = name },
	}
end

return table.freeze(ShutdownNotice)

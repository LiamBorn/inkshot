--!strict
--[[
	PartyController.PartyScreen — the dispatcher (2026-11-17, Party Invite go-live; record
	reference/party_invite_plan/build/CHANGES.md). The controller calls PartyScreen.bind(gui, actions) as before; the gui's
	Version attribute picks the binder:
	  "PartyInvite" -> PartyInviteScreen (Figma NewInkShot 2292:3354, live since 2026-11-17)
	  anything else -> PartyScreenV1 (PartyUI 1761:1812, the 11-08 binder, its source unchanged)
	The rollback is a template swap (build/rollback.lua), never a code change. Fields other scripts read (PartyScreen.Grid,
	.Headshot, ...) read through to PartyScreenV1.
]]

local PartyScreen = {}

PartyScreen.Designs = table.freeze({ PartyInvite = "PartyInviteScreen" })
PartyScreen.Fallback = "PartyScreenV1"

function PartyScreen.binderFor(gui: Instance): any
	local version = gui:GetAttribute("Version")
	local name = if type(version) == "string" and PartyScreen.Designs[version] ~= nil then PartyScreen.Designs[version] else PartyScreen.Fallback
	return require(script.Parent:FindFirstChild(name) :: any) :: any
end

function PartyScreen.bind(gui: ScreenGui, actions: any): any
	return PartyScreen.binderFor(gui).bind(gui, actions)
end

return setmetatable(PartyScreen, {
	__index = function(_: any, key: any): any
		return (require(script.Parent:FindFirstChild(PartyScreen.Fallback) :: any) :: any)[key]
	end,
})

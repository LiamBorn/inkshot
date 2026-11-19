--[[
	PartyUI rollback (2026-11-08 build; record reference/party_ui/build/CHANGES.md). Run in Studio (Edit) from the
	command bar or execute_luau.

	QUICK OFF (keeps everything in place; the lobby's "+" says Soon! again, no invite card, no P key):
		game.StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController:SetAttribute("Enabled", false)
	and, for the server's two new rules only (members inviting, no ready check), in QueueConfig.Party:
		MembersCanInvite = false, RequireReadyToQueue = true

	FULL ROLLBACK (this script): every module the build edited goes back to its exact copy in
	ServerStorage.PartyUI_Rollback (taken just before the edit), and what the build added goes away: StarterGui.UI.PartyScreen
	(the draft StarterGui.UI.Drafts.PartyScreen_Import stays), Tests.Social["PartyModel.spec"] and, with REMOVE_CONTROLLER,
	the PartyController module (its four children with it). The server's PartyService / PartyCore keep working as before.
]]

local REMOVE_CONTROLLER = true

local SS = game:GetService("ServerStorage")
local folder = SS:FindFirstChild("PartyUI_Rollback")
assert(folder ~= nil, "ServerStorage.PartyUI_Rollback is missing: nothing to restore from")

-- "ServerStorage.Tests.UIKit.UiScreens.spec" -> the instance (names may contain dots: the longest child name wins)
local function resolve(full: string): Instance?
	local inst: Instance = game
	local pos = 1
	while pos <= #full do
		local best: Instance? = nil
		for _, child in inst:GetChildren() do
			local name = child.Name
			if string.sub(full, pos, pos + #name - 1) == name then
				local after = string.sub(full, pos + #name, pos + #name)
				if (after == "" or after == ".") and (best == nil or #name > #(best :: Instance).Name) then
					best = child
				end
			end
		end
		if best == nil then
			return nil
		end
		inst = best
		pos += #best.Name + 1
	end
	return inst
end

local report = {}
for _, copy in folder:GetChildren() do
	local from = copy:GetAttribute("From")
	local target = if type(from) == "string" then resolve(from) else nil
	if target ~= nil and target:IsA("LuaSourceContainer") and copy:IsA("LuaSourceContainer") then
		(target :: any).Source = (copy :: any).Source
		table.insert(report, "restored " .. from)
	else
		table.insert(report, "SKIPPED " .. tostring(from) .. " (not found)")
	end
end

local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local live = if UI then UI:FindFirstChild("PartyScreen") else nil
if live then
	live:Destroy()
	table.insert(report, "removed StarterGui.UI.PartyScreen (the draft stays in UI.Drafts)")
end
for _, name in { "PartyModel.spec", "PartyLayout.spec", "PartyTrips.spec", "PartyMatch.spec", "PartyClientR2.spec" } do -- (+ round 2's four)
	local spec = SS.Tests.Social:FindFirstChild(name)
	if spec then
		spec:Destroy()
		table.insert(report, "removed Tests.Social." .. name)
	end
end
do -- (round 2) the trip record module
	local trips = game:GetService("ServerScriptService").Server.Services.PartyService.SocialKit:FindFirstChild("PartyTrips")
	if trips then
		trips:Destroy()
		table.insert(report, "removed PartyService.SocialKit.PartyTrips")
	end
end
local controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers
local pc = controllers:FindFirstChild("PartyController")
if pc then
	if REMOVE_CONTROLLER then
		pc:Destroy()
		table.insert(report, "removed Controllers.PartyController")
	else
		pc:SetAttribute("Enabled", false)
		table.insert(report, "PartyController Enabled = false")
	end
end
return table.concat(report, "\n")

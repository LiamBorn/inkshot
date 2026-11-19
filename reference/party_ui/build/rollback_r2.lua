--[[
	PartyUI round 2 rollback (2026-11-08, "Go with all the recommended picks"; record reference/party_ui/build/CHANGES.md §7).
	Run in Studio (Edit) from the command bar or execute_luau. It puts the place back to how it stood after the overnight
	build, keeping that build. To remove the whole party system instead, run build/rollback.lua.

	ONE PICK AT A TIME (nothing else changes; every value is a switch):
	  D15 the heads next to PLAY:        Controllers.PartyController attribute RowStyle = "Two"
	  D11 invites over other menus:      PartyController attribute ToastOverMenus = false
	  D26 the party line:                Controllers.MatchmakingController attribute PartyLine = false
	  D8  parties in FFA:                QueueConfig FFA_PARTY_SIZE = 1
	  D9  back together after a match:   QueueConfig.Party.KeepAfterMatch = false
	  D10 drop-ins on one team:          QueueConfig.Matchmaking.PartyDropInTogether = false
	  D18 invite privacy enforced:       QueueConfig.Party.InvitePrivacy = false
	  D19 Roblox invites join the party: QueueConfig.Party.GameInviteTtl = 0

	THIS SCRIPT (all of round 2): every module round 2 edited goes back to its exact copy in
	ServerStorage.PartyUI_Rollback_R2 (taken just before round 2), what round 2 added goes away, and the two attributes
	go back to the overnight defaults.
]]

local SS = game:GetService("ServerStorage")
local folder = SS:FindFirstChild("PartyUI_Rollback_R2")
assert(folder ~= nil, "ServerStorage.PartyUI_Rollback_R2 is missing: nothing to restore from")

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
	if copy:IsA("LuaSourceContainer") and type(from) == "string" then
		local target = resolve(from)
		if target ~= nil and target:IsA("LuaSourceContainer") then
			(target :: any).Source = (copy :: any).Source
			table.insert(report, "restored " .. from)
		else
			table.insert(report, "SKIPPED " .. from .. " (not found)")
		end
	end
end

-- what round 2 added
local controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers
local function remove(parent: Instance?, name: string)
	local inst = if parent then parent:FindFirstChild(name) else nil
	if inst then
		inst:Destroy()
		table.insert(report, "removed " .. name)
	end
end
remove(controllers:FindFirstChild("PartyController"), "PartyLayout")
remove(game:GetService("ServerScriptService").Server.Services.PartyService.SocialKit, "PartyTrips")
local social = SS.Tests.Social
for _, name in { "PartyLayout.spec", "PartyTrips.spec", "PartyMatch.spec", "PartyClientR2.spec" } do
	remove(social, name)
end

local pc = controllers:FindFirstChild("PartyController")
if pc then
	pc:SetAttribute("RowStyle", nil)
	pc:SetAttribute("ToastOverMenus", nil)
	table.insert(report, "PartyController: RowStyle and ToastOverMenus cleared (overnight defaults: \"Two\" / false)")
end
return table.concat(report, "\n")

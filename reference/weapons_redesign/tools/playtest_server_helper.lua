-- playtest_server_helper.lua (Weapons screen playtest, 2026-10-13). Paste as the Source of a temporary non-Archivable
-- Script in ServerScriptService during a Studio playtest (runtime scripts share the live services). It reads its
-- "Action" attribute once, writes "Result", and destroys itself. Studio profile store only.
--   Setup:  Currency >= 6000, WeaponKills.InkAK >= 60 (passives I and II unlocked), then a re-sync
--   Report: version, coins, owned guns, Passives, Seen count, WeaponKills
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")

local DataService = require(ServerScriptService.Server.Services.DataService) :: any
local player = Players:GetPlayers()[1]
local action = script:GetAttribute("Action") or "Report"

local function report(profile: any): string
	local owned = {}
	local items = profile.Inventory and profile.Inventory.Items or {}
	for _, copy in items do
		if copy.SkinId == nil then
			table.insert(owned, copy.ItemId)
		end
	end
	table.sort(owned)
	local seen = if type(profile.Seen) == "table" then #profile.Seen else -1
	return HttpService:JSONEncode({
		Version = profile.Version or profile.SchemaVersion or profile.DataVersion,
		Currency = profile.Currency,
		Owned = owned,
		Passives = profile.Passives,
		Seen = seen,
		WeaponKills = profile.WeaponKills,
	})
end

local ok, result = pcall(function(): string
	if player == nil then
		return "no player"
	end
	local text = ""
	local updated, why = DataService:Update(player, function(profile: any)
		if action == "Setup" then
			profile.Currency = math.max(profile.Currency or 0, 6000)
			profile.WeaponKills = profile.WeaponKills or {}
			profile.WeaponKills.InkAK = math.max(profile.WeaponKills.InkAK or 0, 60)
		end
		text = report(profile)
	end)
	if action == "Setup" then
		DataService:RequestSync(player)
	end
	return tostring(updated) .. " " .. tostring(why) .. " " .. text
end)
script:SetAttribute("Result", if ok then result else "ERROR " .. tostring(result))
task.delay(1, function()
	script:Destroy()
end)

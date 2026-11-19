--!nocheck
--[[
	(d) SERVER datamodel — after the respawn: the record's weapons and the PROFILE's selected loadout, as the live server
	sees them. execute_luau's own `require` returns a separate copy of a module (the plugin VM) with no live state, so
	this creates a temporary NON-Archivable Script in ServerScriptService (runtime scripts share the live module cache),
	which reads InventoryService and writes JSON to its own attribute "Result"; this call waits for it (<= 5 s), reads
	ReplicatedStorage.Combatants.<id> directly, compares with EXPECT, and destroys the Script.
	Read-only: the temp Script only calls GetSelectedLoadoutIndex / GetLoadout / Owns (GRANT = {} by default; a grant
	writes the Studio test profile, DataStore InkwaveProfiles_Studio — ask before using it).
	Pass USER = a player name, or nil for the first player.
]]

local USER: string? = nil
local EXPECT: { [string]: string } = { Primary = "InkBurstRifle", Utility = "InkRPG", Special = "InkTempest" }
local EXPECT_INDEX: number? = nil -- e.g. 3 after f_join
local GRANT: { string } = {} -- e.g. { "InkBurstRifle", "InkRPG" } (writes the Studio profile!)

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local player = if USER ~= nil then Players:FindFirstChild(USER) else Players:GetPlayers()[1]
if player == nil then
	return "no player"
end

local source = [[
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ok, result = pcall(function()
	local Inventory = require(game:GetService("ServerScriptService").Server.Services.InventoryService)
	local player = Players:FindFirstChild(script:GetAttribute("User"))
	if player == nil then
		return { Error = "no player" }
	end
	local grants = {}
	for id in string.gmatch(script:GetAttribute("Grant") or "", "[^,]+") do
		local okG, granted, reason = pcall(Inventory.GrantItem, Inventory, player, id, "QA equip frame")
		grants[id] = { okG, granted, reason }
	end
	local loadouts = {}
	for i = 1, 4 do
		local okL, loadout = pcall(Inventory.GetLoadout, Inventory, player, i)
		loadouts[i] = if okL then loadout else tostring(loadout)
	end
	local owns = {}
	for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkGrenade", "InkRPG", "TidalSlam", "InkTempest" } do
		owns[id] = Inventory:Owns(player, id)
	end
	return {
		Selected = Inventory:GetSelectedLoadoutIndex(player),
		Loadout = Inventory:GetLoadout(player),
		Loadouts = loadouts,
		Owns = owns,
		Grants = grants,
		LoadoutIndexAttribute = player:GetAttribute("LoadoutIndex"),
	}
end)
local okJ, text = pcall(HttpService.JSONEncode, HttpService, { Ok = ok, Data = if ok then result else tostring(result) })
script:SetAttribute("Result", if okJ then text else ("{\"Ok\":false,\"Data\":\"encode: " .. tostring(text) .. "\"}"))
]]

local probe = Instance.new("Script")
probe.Name = "EquipQaProbe"
probe.Archivable = false
probe:SetAttribute("User", player.Name)
probe:SetAttribute("Grant", table.concat(GRANT, ","))
probe.Source = source
probe.Parent = ServerScriptService
local t0 = os.clock()
while probe:GetAttribute("Result") == nil and os.clock() - t0 < 5 do
	task.wait(0.05)
end
local raw = probe:GetAttribute("Result")
probe:Destroy()

local out = {}
local function enc(v: any): string
	if type(v) ~= "table" then
		return tostring(v)
	end
	local ok, text = pcall(HttpService.JSONEncode, HttpService, v)
	return if ok then text else tostring(v)
end
local function add(k: string, v: any)
	table.insert(out, k .. ": " .. enc(v))
end

local id = player:GetAttribute("CombatantId")
local record = ReplicatedStorage:FindFirstChild("Combatants") and ReplicatedStorage.Combatants:FindFirstChild(tostring(id))
local a = if record ~= nil then record:GetAttributes() else {}
add("player / combatant", { player.Name, id, a.Kind, a.TeamId })
add("record", { Alive = a.Alive, WeaponPrimary = a.WeaponPrimary, WeaponSecondary = a.WeaponSecondary, WeaponUtility = a.WeaponUtility, SpecialId = a.SpecialId, WeaponId = a.WeaponId })
if raw == nil then
	add("profile", "the temp Script wrote nothing in 5 s (scripts can't run? not in play?)")
	return table.concat(out, "\n")
end
local decoded = HttpService:JSONDecode(raw)
if not decoded.Ok then
	add("profile read failed", decoded.Data)
	return table.concat(out, "\n")
end
local data = decoded.Data
add("profile Selected / LoadoutIndex attr", { data.Selected, data.LoadoutIndexAttribute })
add("profile selected loadout", data.Loadout)
add("profile loadouts 1-4", data.Loadouts)
add("owns", data.Owns)
if #GRANT > 0 then
	add("grants", data.Grants)
end
local ATTRIBUTE = { Primary = "WeaponPrimary", Secondary = "WeaponSecondary", Utility = "WeaponUtility", Special = "SpecialId" }
local verdicts = {}
for key, item in EXPECT do
	local inRecord = a[ATTRIBUTE[key]]
	local inProfile = if type(data.Loadout) == "table" then data.Loadout[key] else nil
	table.insert(verdicts, string.format("%s %s: want %s | record %s | profile %s", if inRecord == item and inProfile == item then "PASS" else "FAIL", key, item, tostring(inRecord), tostring(inProfile)))
end
if EXPECT_INDEX ~= nil then
	table.insert(verdicts, string.format("%s selected loadout: want %d, profile %s", if data.Selected == EXPECT_INDEX then "PASS" else "FAIL", EXPECT_INDEX, tostring(data.Selected)))
end
add("verdicts", verdicts)
return table.concat(out, "\n")

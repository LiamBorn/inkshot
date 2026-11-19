--!nocheck
--[[
	CLIENT datamodel — after a respawn (c: the automatic one; e: RESPAWN NOW) or after the join deploy (f): does the
	local combatant record carry the picks? Reads ReplicatedStorage.Combatants.<id>: WeaponPrimary / WeaponSecondary /
	WeaponUtility / SpecialId (+ WeaponId, the gun in hand) and compares them with EXPECT (default: the PlayerGui
	attribute EqQaExpect that c_pick / e_respawn_now / f_join wrote). Also prints the frame's state (it should be closed:
	Session nil) and the HUD's death / respawn marks.
	Run it once the player is alive again (don't wait through the respawn inside one call: execute_luau resets a camera
	changed during a call). The server's view of the profile is d_server_loadout.lua.
]]

local EXPECT: { [string]: string }? = nil -- nil = PlayerGui.EqQaExpect
local EXPECT_INDEX: number? = nil -- e.g. 3 after f_join (the Player attribute LoadoutIndex); nil = PlayerGui.EqQaExpectIndex

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ATTRIBUTE = { Primary = "WeaponPrimary", Secondary = "WeaponSecondary", Utility = "WeaponUtility", Special = "SpecialId" }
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

local player = Players.LocalPlayer
local gui = player:FindFirstChildOfClass("PlayerGui")
local expect = EXPECT
if expect == nil then
	local raw = gui:GetAttribute("EqQaExpect")
	expect = if type(raw) == "string" then HttpService:JSONDecode(raw) else {}
end
local expectIndex = EXPECT_INDEX or gui:GetAttribute("EqQaExpectIndex")
local id = player:GetAttribute("CombatantId")
local record = ReplicatedStorage.Combatants:FindFirstChild(tostring(id))
if record == nil then
	return "no record for combatant " .. tostring(id)
end
local a = record:GetAttributes()
add("record", { Alive = a.Alive, State = a.State, WeaponPrimary = a.WeaponPrimary, WeaponSecondary = a.WeaponSecondary, WeaponUtility = a.WeaponUtility, SpecialId = a.SpecialId, WeaponId = a.WeaponId, ActiveSlot = a.ActiveSlot })
add("Deployed / LoadoutIndex", { player:GetAttribute("Deployed"), player:GetAttribute("LoadoutIndex") })
local verdicts = {}
local pass = a.Alive == true
for key, item in expect :: { [string]: string } do
	local got = a[ATTRIBUTE[key]]
	table.insert(verdicts, string.format("%s %s: want %s, got %s", if got == item then "PASS" else "FAIL", key, item, tostring(got)))
	pass = pass and got == item
end
if expectIndex ~= nil then
	local got = player:GetAttribute("LoadoutIndex")
	table.insert(verdicts, string.format("%s LoadoutIndex: want %s, got %s", if got == expectIndex then "PASS" else "FAIL", tostring(expectIndex), tostring(got)))
	pass = pass and got == expectIndex
end
add("verdicts", verdicts)
local times = {}
for _, name in { "EqQaDeadAt", "EqQaOpenAt", "EqQaLastPickAt", "EqQaPressAt" } do
	times[name] = gui:GetAttribute(name)
end
add("marks (os.clock)", times)
add("now (os.clock / server)", { os.clock(), Workspace:GetServerTimeNow() })
local bridge = player.PlayerScripts.Client.Controllers.EquipController:FindFirstChild("DevBridge")
local ok, s = pcall(bridge.Invoke, bridge, "State")
if ok and type(s) == "table" then
	add("Equip", { Session = s.Session, Sender = s.Sender, DeathKey = s.DeathKey, InputBound = s.InputBound })
end
table.insert(out, if pass then "RESULT: PASS" else "RESULT: FAIL (or not respawned yet)")
return table.concat(out, "\n")

--!nocheck
--[[
	(c) CLIENT datamodel — with the respawn frame open (b2 said so): pick Burst Rifle, then the RPG, then Ink Tempest
	through EquipController.DevBridge ("Slot" i opens a category, "Pick" k picks tile k of the CURRENT step).
	Tile order = EquipModel.choices: the owned items of the category (State.Model.Choices[key], shop order) with
	"Random" first when 2+ are owned, so tile k = (1 if 2+ owned) + the item's place in Choices. The script works that
	out from the live State, opens the category first if the model is on another step, and checks each pick landed
	(Model.Loadout[key] == item). Secondary (Ink Pistol only) is skipped by the model on its own.
	PICKS is a parameter: e_respawn_now.lua reuses this logic with other items.
	An item the Studio test profile doesn't own is reported (owned list printed) and skipped. To own it, grant it on the
	server (InventoryService:GrantItem(player, id, "QA") from a temp Script — that writes the Studio test profile; ask
	first).
	After this: let the automatic respawn happen (about 10 s after the death; the frame locks at RespawnAt - 1.4), then
	check_record.lua (client) and d_server_loadout.lua (server) with EXPECT = these picks.
]]

local PICKS = {
	{ Key = "Primary", Item = "InkBurstRifle" },
	{ Key = "Utility", Item = "InkRPG" },
	{ Key = "Special", Item = "InkTempest" },
}
local GAP = 0.4 -- seconds between picks (a player's pace; the fly-in is ~0.3 s)

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local KEYS = { "Primary", "Secondary", "Utility", "Special" }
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
local bridge = player.PlayerScripts.Client.Controllers.EquipController:FindFirstChild("DevBridge")
local function call(command: string, argument: any?): any
	local ok, result = pcall(bridge.Invoke, bridge, command, argument)
	if not ok then
		error(command .. " failed: " .. tostring(result), 0)
	end
	return result
end

local state = call("State")
if state.Session == nil or state.Session.Locked or state.Model == nil then
	add("no open session", state.Session)
	return table.concat(out, "\n")
end
add("before", { Step = state.Model.Step, Selected = state.Model.Selected, Loadout = state.Model.Loadout })

local picked = {}
for i, want in PICKS do
	local step = table.find(KEYS, want.Key)
	local owned = state.Model.Choices[want.Key] or {}
	local place = table.find(owned, want.Item)
	if place == nil then
		add("NOT OWNED " .. want.Item .. " (owned " .. want.Key .. ")", owned)
		continue
	end
	if state.Model.Step ~= step then
		state = call("Slot", step)
	end
	local k = (if #owned >= 2 then 1 else 0) + place
	local tiles = if state.View ~= nil then state.View.Tiles else nil
	if type(tiles) == "table" and #tiles > 0 and tiles[k] ~= want.Item then
		add("NOTE tiles disagree", { k = k, tiles = tiles })
	end
	local at = os.clock()
	state = call("Pick", k)
	local landed = state.Model ~= nil and state.Model.Loadout[want.Key] == want.Item
	table.insert(picked, { Key = want.Key, Item = want.Item, Tile = k, Ok = landed, NextStep = state.Model and state.Model.Step, At = string.format("%.2f", at) })
	gui:SetAttribute("EqQaLastPickAt", at)
	if i < #PICKS then
		task.wait(GAP)
		state = call("State")
	end
end
add("picks", picked)
add("after", if state.Model ~= nil then { Phase = state.Model.Phase, Step = state.Model.Step, Selected = state.Model.Selected, Loadout = state.Model.Loadout } else nil)
add("Sender", state.Sender) -- Pending 1 = the debounced save (0.35 s), then Sent gets RequestSaveLoadout
task.wait(0.5)
add("Sender +0.5 s", call("State").Sender)
local expect = {}
for _, want in PICKS do
	expect[want.Key] = want.Item
end
gui:SetAttribute("EqQaExpect", HttpService:JSONEncode(expect))
table.insert(out, "EqQaExpect set for check_record.lua")
return table.concat(out, "\n")

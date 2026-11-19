--!nocheck
--[[
	(e) CLIENT datamodel — the RESPAWN NOW variant: picks, then RESPAWN NOW 0.1 s after the last pick, all inside this one
	call (exact timing). Run after b1_sea_death + b2_wait_frame (a fresh death, the frame open).
	Which RESPAWN NOW: user_keyboard_input Space lands 0.5-5 s after the call, so it can't hit "0.1 s after the pick".
	This uses the death screen's own path instead: LobbyController.DevBridge "Press" { Screen = "SplattedScreen",
	Path = <the RespawnButton> } = UiFx.Activate on the death card's RESPAWN NOW press area (the handle SplattedScreen
	bound) -> DeathScreen:TryRespawnNow -> MatchHud RequestRespawnNow -> UIController OnRespawnNow ->
	EquipController:BeforeRespawnNow() (lock: the pending, still-debounced save is flushed) -> RequestRespawnNow, and
	MatchHud starts the cover. It is the click / tap path; Space differs only in its first hop (UIController JumpPressed
	-> BlocksJump -> hud:TryRespawnNow -> the same TryRespawnNow). Both are synchronous, so the order save -> respawn
	request is the same.
	Steps: wait until RESPAWN NOW is ready (server time >= RespawnReadyAt + READY_MARGIN), pick PICKS (different from the
	current loadout, or nothing is saved: after c_pick the starter items are), wait DELAY, press, read the frame's state
	right after (Locked; Sender.Sent gained RequestSaveLoadout), return within ~0.2 s of the press (the camera swap
	comes later). Then check_record.lua (~3 s later) and d_server_loadout.lua with EXPECT = PICKS.
]]

local PICKS = {
	{ Key = "Primary", Item = "InkAK" },
	{ Key = "Utility", Item = "InkGrenade" },
	{ Key = "Special", Item = "TidalSlam" },
}
local GAP = 0.25
local DELAY = 0.1 -- seconds from the last pick to RESPAWN NOW
local READY_MARGIN = 0.15
local MAX_WAIT = 7

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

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
local controllers = player.PlayerScripts.Client.Controllers
local bridge = controllers.EquipController:FindFirstChild("DevBridge")
local lobbyBridge = controllers.LobbyController:FindFirstChild("DevBridge")
local function call(command: string, argument: any?): any
	local ok, result = pcall(bridge.Invoke, bridge, command, argument)
	if not ok then
		error(command .. " failed: " .. tostring(result), 0)
	end
	return result
end
local record = ReplicatedStorage.Combatants:FindFirstChild(tostring(player:GetAttribute("CombatantId")))

-- the death card's RESPAWN NOW press area, as a path inside the SplattedScreen clone (for LobbyController "Press")
local splatted = gui:FindFirstChild("SplattedScreen")
local button = if splatted ~= nil then splatted:FindFirstChild("RespawnButton", true) else nil
if button == nil then
	return "no RespawnButton under PlayerGui.SplattedScreen"
end
local parts = {}
local node: Instance? = button
while node ~= nil and node ~= splatted do
	table.insert(parts, 1, node.Name)
	node = node.Parent
end
local path = table.concat(parts, ".")
add("RespawnButton path", path)

local state = call("State")
if state.Session == nil or state.Session.Mode ~= "Respawn" or state.Session.Locked then
	add("no open respawn session", state.Session)
	return table.concat(out, "\n")
end

-- RESPAWN NOW opens at RespawnReadyAt (the countdown's 0)
local t0 = os.clock()
while true do
	local readyAt = record:GetAttribute("RespawnReadyAt")
	if type(readyAt) == "number" and Workspace:GetServerTimeNow() >= readyAt + READY_MARGIN then
		break
	end
	if os.clock() - t0 > MAX_WAIT or record:GetAttribute("Alive") == true then
		add("gave up waiting for RESPAWN NOW", { readyAt = readyAt, now = Workspace:GetServerTimeNow(), alive = record:GetAttribute("Alive") })
		return table.concat(out, "\n")
	end
	task.wait()
end
add("ready; waited", string.format("%.2f s", os.clock() - t0))

state = call("State")
local changed = false
local picked = {}
for i, want in PICKS do
	local step = table.find(KEYS, want.Key)
	local owned = state.Model.Choices[want.Key] or {}
	local place = table.find(owned, want.Item)
	if place == nil then
		add("NOT OWNED " .. want.Item, owned)
		continue
	end
	if state.Model.Loadout[want.Key] ~= want.Item then
		changed = true
	end
	if state.Model.Step ~= step then
		state = call("Slot", step)
	end
	state = call("Pick", (if #owned >= 2 then 1 else 0) + place)
	table.insert(picked, { Key = want.Key, Item = want.Item, Ok = state.Model.Loadout[want.Key] == want.Item })
	if i < #PICKS then
		task.wait(GAP)
	end
end
local lastPickAt = os.clock()
gui:SetAttribute("EqQaLastPickAt", lastPickAt)
local sentBefore = #(state.Sender and state.Sender.Sent or {})
add("picks", picked)
add("sender after the picks", state.Sender)
if not changed then
	table.insert(out, "WARN: the picks equal the loadout already: no save is pending, so this run can't show the flush")
end

task.wait(DELAY)
local pressAt = os.clock()
gui:SetAttribute("EqQaPressAt", pressAt)
local okPress, pressed = pcall(lobbyBridge.Invoke, lobbyBridge, "Press", { Screen = "SplattedScreen", Path = path })
local after = call("State")
add("press", { ok = okPress, activated = pressed, afterLastPick = string.format("%.3f s", pressAt - lastPickAt) })
local sent = after.Sender and after.Sender.Sent or {}
local fresh = {}
for i = sentBefore + 1, #sent do
	table.insert(fresh, sent[i])
end
add("frame right after", { Session = after.Session, SentByTheLock = fresh, Pending = after.Sender and after.Sender.Pending })
add("record", { Alive = record:GetAttribute("Alive"), RespawnAt = record:GetAttribute("RespawnAt") })
local expect = {}
for _, want in PICKS do
	expect[want.Key] = want.Item
end
gui:SetAttribute("EqQaExpect", HttpService:JSONEncode(expect))
if after.Session ~= nil and after.Session.Locked and table.find(fresh, "RequestSaveLoadout") then
	table.insert(out, "OK so far: locked by RESPAWN NOW and the save left first. Run check_record.lua in ~3 s.")
elseif after.Session == nil or after.Session.Locked then
	table.insert(out, "Locked, but no RequestSaveLoadout in this lock (already sent by the debounce, or nothing changed). check_record.lua in ~3 s.")
else
	table.insert(out, "NOT LOCKED: RESPAWN NOW did not go through the frame's lock (TryRespawnNow refused? see press.activated)")
end
return table.concat(out, "\n")

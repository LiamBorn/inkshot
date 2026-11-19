--!nocheck
--[[
	(f) CLIENT datamodel — the JOIN path after apply_lobby_hook.lua: in the lobby (Deployed = false, SPAWN Ready), press
	SPAWN, take QUICK LOADOUT 3, then confirm. Get to the lobby with a fresh playtest (a_boot_deploy.lua with
	DEPLOY = false first, for the loading-screen wait) or the HUD's "Lobby [L]" (one press, 5 s in-combat lock).
	  1. LobbyController.DevBridge "Action" "Deploy" (= F / the SPAWN plate). With the hook this OPENS the join frame and
	     sends nothing (no camera change, so it runs inline). The hook is checked first (EquipPassed in the source).
	  2. EquipController.DevBridge "Quick" 3: the frame's model takes loadout 3 (RequestSelectLoadout 3 goes out at once).
	  3. CONFIRM:
	       "SpawnBtn" (default) the frame's own SPAWN button (LobbyController "Press" Screen.Board.SpawnBtn: UiFx.Activate,
	                  the click path) -> lock("Spawn") -> the hook's Spawn -> deploy() -> RequestDeploy{LoadoutIndex 3};
	       "F"        LobbyController "Action" "Deploy" again: the lobby's F -> the SPAWN plate -> deploy() -> the hook sees
	                  the frame open -> equip:Confirm() -> the same lock("Spawn");
	       "Lock"     EquipController.DevBridge "Lock" = lock("Dev"): closes the frame WITHOUT deploying (Spawn runs only
	                  for reason "Spawn") — use it only to see that BACK-like close; the player stays in the lobby.
	     The confirm runs in a task.spawn (the deploy cuts the camera). Then check_record.lua (~3 s) with the expectation
	     written here (EqQaExpect = loadout 3's items, EqQaExpectIndex = 3): LoadoutIndex 3 and the record's weapons.
	     Without apply_lobby_hook's FIX_LOADOUT_INDEX the deploy re-selects the lobby's old index (expect a FAIL then).
]]

local QUICK = 3
local CONFIRM = "SpawnBtn" -- "SpawnBtn" | "F" | "Lock"
local OPEN_WAIT = 1.0 -- the entrance before the quick tap

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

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
local function call(target: BindableFunction, command: string, argument: any?): any
	local ok, result = pcall(target.Invoke, target, command, argument)
	if not ok then
		error(command .. " failed: " .. tostring(result), 0)
	end
	return result
end

local okSource, source = pcall(function(): string
	return (controllers.LobbyController :: ModuleScript).Source
end)
add("hook in LobbyController", if okSource then string.find(source, "EquipPassed", 1, true) ~= nil else "can't read Source here (" .. tostring(source) .. ")")
if player:GetAttribute("Deployed") == true then
	add("ABORT", "deployed: go to the lobby first")
	return table.concat(out, "\n")
end
local lobbyState = call(lobbyBridge, "State")
add("lobby", { Spawn = lobbyState.Presentation and lobbyState.Presentation.Spawn, SpawnEnabled = lobbyState.Presentation and lobbyState.Presentation.SpawnEnabled, LoadingUp = lobbyState.LoadingUp, Selected = lobbyState.Data and lobbyState.Data.Selected })

-- 1. SPAWN
add("Action Deploy", call(lobbyBridge, "Action", "Deploy"))
task.wait(OPEN_WAIT)
local state = call(bridge, "State")
add("after SPAWN", { Session = state.Session, Deployed = player:GetAttribute("Deployed") })
if state.Session == nil or state.Session.Mode ~= "Join" then
	add("NO JOIN FRAME", "hook missing, EquipController off (Enabled / Join), not bound, or SPAWN not ready (between rounds it queues)")
	return table.concat(out, "\n")
end
add("frame", { Selected = state.Model.Selected, Loadout = state.Model.Loadout, Tiles = state.View and state.View.Tiles })

-- 2. QUICK LOADOUT
state = call(bridge, "Quick", QUICK)
add("after Quick " .. QUICK, { Selected = state.Model.Selected, Loadout = state.Model.Loadout, Phase = state.Model.Phase, Sender = state.Sender })
local loadout = state.Model.Loadout
gui:SetAttribute("EqQaExpect", HttpService:JSONEncode({ Primary = loadout.Primary, Secondary = loadout.Secondary, Utility = loadout.Utility, Special = loadout.Special }))
gui:SetAttribute("EqQaExpectIndex", QUICK)

-- 3. confirm
gui:SetAttribute("EqQaConfirm", nil)
gui:SetAttribute("EqQaPressAt", os.clock())
task.spawn(function()
	local ok, result
	if CONFIRM == "F" then
		ok, result = pcall(lobbyBridge.Invoke, lobbyBridge, "Action", "Deploy")
	elseif CONFIRM == "Lock" then
		ok, result = pcall(bridge.Invoke, bridge, "Lock")
		result = "Lock (no deploy by design)"
	else
		ok, result = pcall(lobbyBridge.Invoke, lobbyBridge, "Press", { Screen = "EquipScreen", Path = "Screen.Board.SpawnBtn" })
	end
	gui:SetAttribute("EqQaConfirm", CONFIRM .. ": " .. tostring(ok) .. " " .. tostring(result))
end)
table.insert(out, "confirm (" .. CONFIRM .. ") sent in a task.spawn. Next: check_record.lua in ~3 s (a2_after_deploy.lua shows the deploy too).")
return table.concat(out, "\n")

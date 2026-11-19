--!nocheck
--[[
	(a2) CLIENT datamodel — after a_boot_deploy.lua (or after any SPAWN press): where did it go?
	  * the join frame is open (lobby hook installed): CONFIRM = true presses the frame's own SPAWN button
	    (LobbyController.DevBridge "Press" { Screen = "EquipScreen", Path = "Screen.Board.SpawnBtn" }: UiFx.Activate, the
	    same Activated as a click -> EquipView OnSpawn -> lock("Spawn") -> the hook's Spawn -> deploy()), in a task.spawn.
	    NOT EquipController.DevBridge "Lock": that is lock("Dev"), which closes the frame WITHOUT calling Spawn.
	  * deployed: prints the record (Alive, team, weapons) and the HUD state.
	Run it again ~2 s later to see the deploy land (Deployed = true, MatchPhase Playing / FinalPhase).
]]

local CONFIRM = true

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
local equipBridge = controllers.EquipController:FindFirstChild("DevBridge")
local lobbyBridge = controllers.LobbyController:FindFirstChild("DevBridge")

add("deploy action", gui:GetAttribute("EqQaDeployAction"))
add("Deployed / LoadoutIndex / CombatantId", { player:GetAttribute("Deployed"), player:GetAttribute("LoadoutIndex"), player:GetAttribute("CombatantId") })
add("MatchPhase / ModeId / MapId", { ReplicatedStorage:GetAttribute("MatchPhase"), ReplicatedStorage:GetAttribute("ModeId"), ReplicatedStorage:GetAttribute("MapId") })

local id = player:GetAttribute("CombatantId")
local folder = ReplicatedStorage:FindFirstChild("Combatants")
local record = if folder ~= nil and id ~= nil then folder:FindFirstChild(tostring(id)) else nil
if record ~= nil then
	local a = record:GetAttributes()
	add("record", { Alive = a.Alive, TeamId = a.TeamId, State = a.State, WeaponPrimary = a.WeaponPrimary, WeaponSecondary = a.WeaponSecondary, WeaponUtility = a.WeaponUtility, SpecialId = a.SpecialId, WeaponId = a.WeaponId })
else
	add("record", "none (not a combatant yet)")
end

local ok, s = pcall(equipBridge.Invoke, equipBridge, "State")
if ok and type(s) == "table" then
	add("Equip.Session", s.Session)
	add("Equip.Model", if s.Model ~= nil then { Phase = s.Model.Phase, Step = s.Model.Step, Selected = s.Model.Selected, Loadout = s.Model.Loadout } else nil)
	add("Equip.View", if s.View ~= nil then { Open = s.View.Open, Mode = s.View.Mode, Tiles = s.View.Tiles } else nil)
	add("Equip.Sender", s.Sender)
	local session = s.Session
	if session ~= nil and session.Mode == "Join" and not session.Locked then
		if CONFIRM then
			gui:SetAttribute("EqQaConfirm", nil)
			task.spawn(function()
				local okP, pressed = pcall(lobbyBridge.Invoke, lobbyBridge, "Press", { Screen = "EquipScreen", Path = "Screen.Board.SpawnBtn" })
				gui:SetAttribute("EqQaConfirm", tostring(okP) .. " " .. tostring(pressed) .. " @" .. string.format("%.2f", os.clock()))
			end)
			table.insert(out, "JOIN FRAME OPEN -> pressed its SPAWN button (task.spawn). Run this again in ~2 s.")
		else
			table.insert(out, "JOIN FRAME OPEN (CONFIRM = false: left open)")
		end
	end
else
	add("Equip State failed", s)
end
add("confirm", gui:GetAttribute("EqQaConfirm"))
return table.concat(out, "\n")

--!nocheck
--[[
	(b2) CLIENT datamodel — after b1_sea_death.lua: polls EquipController.DevBridge "State" until the frame's RESPAWN
	session is open (up to WAIT s), then reports:
	  * timing: death -> open (PLAN: ~0.55 s = EquipMotion.T.OpenDelay, plus a frame), server time vs RespawnReadyAt /
	    RespawnAt (open must come before RespawnAt - 1.4 - 0.5);
	  * the screens: EquipScreen enabled + DisplayOrder (53), SplattedScreen enabled (the death card stays), the blur
	    (Camera.EquipBlur, target 6);
	  * the model: step, selected loadout, the owned choices per category, the current tiles;
	  * the RESPAWN NOW hit test: what sits on top of the death card's RespawnButton centre
	    (PlayerGui:GetGuiObjectsAtPosition). If an EquipScreen object that takes input is above it, mouse / touch can't
	    press RESPAWN NOW (Space / pad X still work) — a template layout problem to report.
	Keep the call short (it returns as soon as the frame is open).
]]

local WAIT = 4

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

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
local id = player:GetAttribute("CombatantId")
local record = ReplicatedStorage.Combatants:FindFirstChild(tostring(id))

local state = nil
local t0 = os.clock()
repeat
	local ok, s = pcall(bridge.Invoke, bridge, "State")
	if ok and type(s) == "table" and s.Session ~= nil and s.Session.Mode == "Respawn" and not s.Session.Preview then
		state = s
		break
	end
	task.wait(0.05)
until os.clock() - t0 > WAIT
local openAt = os.clock()
local deadAt = gui:GetAttribute("EqQaDeadAt")
add("sea", { gui:GetAttribute("EqQaSea"), deadAt })
if state == nil then
	add("FRAME DID NOT OPEN within", WAIT)
	local ok, s = pcall(bridge.Invoke, bridge, "State")
	add("Equip", if ok and type(s) == "table" then { Enabled = s.Enabled, Bound = s.Bound, Broken = s.Broken, Source = s.Source, DeathKey = s.DeathKey, Session = s.Session } else s)
	add("record", if record ~= nil then { Alive = record:GetAttribute("Alive"), RespawnAt = record:GetAttribute("RespawnAt"), RespawnReadyAt = record:GetAttribute("RespawnReadyAt") } else nil)
	add("phase / mode / deployed", { ReplicatedStorage:GetAttribute("MatchPhase"), ReplicatedStorage:GetAttribute("ModeId"), player:GetAttribute("Deployed") })
	return table.concat(out, "\n")
end
gui:SetAttribute("EqQaOpenAt", openAt)
add("open after death", if type(deadAt) == "number" then string.format("%.2f s (polled; +-0.05)", openAt - deadAt) else "? (no EqQaDeadAt)")
local serverNow = Workspace:GetServerTimeNow()
local readyAt, respawnAt = record:GetAttribute("RespawnReadyAt"), record:GetAttribute("RespawnAt")
add("server: now / ReadyAt / RespawnAt", { serverNow, readyAt, respawnAt })
if type(respawnAt) == "number" then
	add("seconds to RespawnAt / to the lock (RespawnAt - 1.4)", { respawnAt - serverNow, respawnAt - 1.4 - serverNow })
end
add("Session", state.Session)
add("Model", if state.Model ~= nil then { Phase = state.Model.Phase, Step = state.Model.Step, Selected = state.Model.Selected, Loadout = state.Model.Loadout, Random = state.Model.Random } else nil)
add("Choices (owned)", if state.Model ~= nil then state.Model.Choices else nil)
add("Tiles (current step, Random first when 2+)", if state.View ~= nil then state.View.Tiles else nil)
add("InputBound", state.InputBound)

local equipGui = gui:FindFirstChild("EquipScreen")
local splatted = gui:FindFirstChild("SplattedScreen")
add("EquipScreen", if equipGui ~= nil then { Enabled = equipGui.Enabled, DisplayOrder = equipGui.DisplayOrder } else "not in PlayerGui")
add("SplattedScreen", if splatted ~= nil then { Enabled = splatted.Enabled, DisplayOrder = splatted.DisplayOrder } else "not in PlayerGui")
local blur = Workspace.CurrentCamera and Workspace.CurrentCamera:FindFirstChild("EquipBlur")
add("EquipBlur", if blur ~= nil then blur.Size else "none")

-- RESPAWN NOW hit test
local button = if splatted ~= nil then splatted:FindFirstChild("RespawnButton", true) else nil
if button ~= nil and button:IsA("GuiObject") then
	local centre = button.AbsolutePosition + button.AbsoluteSize / 2
	local hits = gui:GetGuiObjectsAtPosition(centre.X, centre.Y)
	local list, blocking = {}, {}
	for i, object in hits do
		if i <= 8 then
			table.insert(list, object:GetFullName():gsub("^Players%.[^%.]+%.PlayerGui%.", "") .. (if object.Active then " [Active]" else ""))
		end
		if object == button then
			break
		end
		if equipGui ~= nil and object:IsDescendantOf(equipGui) and object.Visible and (object.Active or object:IsA("GuiButton")) then
			table.insert(blocking, object:GetFullName())
		end
	end
	add("RespawnButton centre", centre)
	add("objects on top (first 8, top first)", list)
	add("EquipScreen input objects above RESPAWN NOW", if #blocking == 0 then "none (click / tap reach it)" else blocking)
else
	add("RespawnButton", "not found under PlayerGui.SplattedScreen")
end
return table.concat(out, "\n")

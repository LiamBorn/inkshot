--!nocheck
--[[
	(a) CLIENT datamodel — boot check + deploy into the bot round (equip frame playtest, prepared 2026-10-13).
	Before running: get_studio_state = Play, and the playtest is YOURS (wip-place-codebase memory: a running playtest may be
	a peer's; compare get_console_output's boot / match id). Studio must be in front (RenderStepped: the frame's watch and
	MatchHud.Step run on it; ViewportSize 1,1 = not drawing).
	  1. waits for the loading screen (PlayerGui attribute LoadingDoneAt; Studio "Short" mode opens every playtest with it)
	  2. checks EquipController.DevBridge "State": Enabled, Bound (UiScreens bound EquipScreen = the registry patch is in),
	     Broken (a missing sibling module), Source (the profile view arrived)
	  3. reports stuck mouse buttons (release them with user_mouse_input mouseButtonUp before anything else)
	  4. DEPLOY = true: presses SPAWN through LobbyController.DevBridge "Action" "Deploy" (= F) in a task.spawn, so this
	     call returns before the camera cuts (execute_luau resets a camera changed during a call).
	     Before the lobby hook it deploys at once; after it, it OPENS THE JOIN FRAME: run a2_after_deploy.lua next
	     (it confirms the frame with its SPAWN button).
	The bot round: RotationService runs one from server start (TDM / CTF, Test Arena and Tidewater alternate).
]]

local WAIT = 50
local DEPLOY = true

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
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
local gui = player:WaitForChild("PlayerGui", 10)
local controllers = player:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local t0 = os.clock()
while gui:GetAttribute("LoadingDoneAt") == nil and os.clock() - t0 < WAIT do
	task.wait(0.25)
end
add("LoadingDoneAt", gui:GetAttribute("LoadingDoneAt"))
add("waited", string.format("%.1f s", os.clock() - t0))
add("ViewportSize", Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize)
add("MatchPhase / ModeId / MapId", { ReplicatedStorage:GetAttribute("MatchPhase"), ReplicatedStorage:GetAttribute("ModeId"), ReplicatedStorage:GetAttribute("MapId") })
add("Deployed / LoadoutIndex / CombatantId", { player:GetAttribute("Deployed"), player:GetAttribute("LoadoutIndex"), player:GetAttribute("CombatantId") })
add("mouse down (L, R)", { UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1), UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) })

local equip = controllers:FindFirstChild("EquipController")
local equipBridge = if equip ~= nil then equip:WaitForChild("DevBridge", 10) else nil
if equipBridge == nil then
	add("EquipController", if equip == nil then "MISSING" else "no DevBridge (Start not run? not Studio?)")
else
	local ok, s = pcall(equipBridge.Invoke, equipBridge, "State")
	if ok and type(s) == "table" then
		add("Equip", { Enabled = s.Enabled, Bound = s.Bound, Broken = s.Broken, Source = s.Source, Selected = s.Selected, Session = s.Session, InputBound = s.InputBound })
		add("Equip attributes", equip:GetAttributes())
		if not s.Bound then
			table.insert(out, "NOTE: not bound = UiScreens has no EquipScreen (registry patch not applied, or the screen bound late)")
		end
	else
		add("Equip State failed", s)
	end
end

local lobby = controllers:FindFirstChild("LobbyController")
local lobbyBridge = if lobby ~= nil then lobby:FindFirstChild("DevBridge") else nil
if lobbyBridge == nil then
	add("LobbyController DevBridge", "MISSING")
	return table.concat(out, "\n")
end
local okL, ls = pcall(lobbyBridge.Invoke, lobbyBridge, "State")
if okL and type(ls) == "table" then
	local f, p, d = ls.Flow or {}, ls.Presentation or {}, ls.Data or {}
	add("Lobby", {
		LoadingUp = ls.LoadingUp,
		Deployed = f.Deployed,
		Deploy = f.Deploy,
		Phase = f.Phase,
		Screen = p.Screen,
		Spawn = p.Spawn,
		SpawnEnabled = p.SpawnEnabled,
		Selected = d.Selected,
		Source = d.Source,
	})
	if p.Spawn ~= "Ready" or p.SpawnEnabled ~= true then
		table.insert(out, "NOTE: SPAWN is not ready (between rounds a press only queues; the join frame opens when the round lets it)")
	end
end

if DEPLOY then
	gui:SetAttribute("EqQaDeployAction", nil)
	task.spawn(function()
		local ok, result = pcall(lobbyBridge.Invoke, lobbyBridge, "Action", "Deploy")
		gui:SetAttribute("EqQaDeployAction", tostring(ok) .. " " .. tostring(result) .. " @" .. string.format("%.2f", os.clock()))
	end)
	table.insert(out, "SPAWN pressed (Action Deploy, in a task.spawn). Next: a2_after_deploy.lua in ~2 s.")
end
return table.concat(out, "\n")

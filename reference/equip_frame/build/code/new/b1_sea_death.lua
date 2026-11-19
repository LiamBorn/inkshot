--!nocheck
--[[
	(b1) CLIENT datamodel — the sea death (wip-place-codebase memory): a Heartbeat steps the HumanoidRootPart sideways
	toward (x, -15, -300) at ~100 studs/s until the local record turns dead (about 1-1.6 s on both maps; a straight
	drop gets pulled back). This call only ARMS the stepper and returns at once (the death cam must not start inside
	a long execute_luau call). The connection disconnects itself on death or after GIVE_UP s.
	Marks on PlayerGui: EqQaSeaAt (os.clock when armed), EqQaDeadAt (os.clock of the death), EqQaSea ("dead" /
	"gave up" / "no root").
	Needs: deployed, alive, Playing / FinalPhase. Then run b2_wait_frame.lua (the frame should land ~0.55 s after death).
]]

local SPEED = 100
local GIVE_UP = 5

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local gui = player:FindFirstChildOfClass("PlayerGui")
local id = player:GetAttribute("CombatantId")
local folder = ReplicatedStorage:FindFirstChild("Combatants")
local record = if folder ~= nil and id ~= nil then folder:FindFirstChild(tostring(id)) else nil
if record == nil then
	return "no combatant record (not deployed?)"
end
if record:GetAttribute("Alive") ~= true then
	return "already dead (Alive = " .. tostring(record:GetAttribute("Alive")) .. ")"
end
local phase = ReplicatedStorage:GetAttribute("MatchPhase")
if phase ~= "Playing" and phase ~= "FinalPhase" then
	return "MatchPhase is " .. tostring(phase) .. ": the frame only opens in Playing / FinalPhase"
end

local function root(): BasePart?
	local character = player.Character
	if character == nil then
		return nil
	end
	local part = character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
	return if part ~= nil and part:IsA("BasePart") then part else nil
end

for _, name in { "EqQaDeadAt", "EqQaSea", "EqQaOpenAt" } do
	gui:SetAttribute(name, nil)
end
local armed = os.clock()
gui:SetAttribute("EqQaSeaAt", armed)
local connection: RBXScriptConnection? = nil
connection = RunService.Heartbeat:Connect(function(dt: number)
	if record:GetAttribute("Alive") == false then
		gui:SetAttribute("EqQaDeadAt", os.clock())
		gui:SetAttribute("EqQaSea", "dead")
		;(connection :: RBXScriptConnection):Disconnect()
		return
	end
	if os.clock() - armed > GIVE_UP then
		gui:SetAttribute("EqQaSea", "gave up")
		;(connection :: RBXScriptConnection):Disconnect()
		return
	end
	local part = root()
	if part == nil then
		gui:SetAttribute("EqQaSea", "no root")
		return
	end
	local position = part.Position
	local delta = Vector3.new(position.X, -15, -300) - position
	local step = math.min(delta.Magnitude, SPEED * dt)
	if step > 0.01 then
		part.CFrame = part.CFrame + delta.Unit * step
	end
end)
return string.format("sea death armed at %.2f (record %s, phase %s, root %s)", armed, tostring(id), tostring(phase), tostring(root() ~= nil))

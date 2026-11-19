--!strict
--[[
	CharacterController — the local player's character and combatant record for other controllers
	(CONTRACTS §7 CharacterController).

	  * CombatantId from the Player attribute; the record ReplicatedStorage.Combatants.<Id>;
	    RecordAttributeChanged for every record attribute, ServerStateChanged for the
	    server-confirmed `State` (also fired once when the record is bound).
	  * CharacterAdded fires only once the server has rigged the character (model attribute
	    CombatantId set and the collider replicated), so MovementController never drives an
	    unconfigured Roblox avatar; CharacterRemoving mirrors it.
	  * Sends ClientReady once the client boot reports Ready.
	Owner: Chat 03.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

type Signal<T...> = Core.Signal<T...>
type StateId = CharacterState.StateId

local CharacterController = {
	Name = "CharacterController",
	Dependencies = {},

	CharacterAdded = (nil :: any) :: Signal<Model>,
	CharacterRemoving = (nil :: any) :: Signal<Model>,
	ServerStateChanged = (nil :: any) :: Signal<StateId>,
	RecordAttributeChanged = (nil :: any) :: Signal<string, any>,
}

local player = Players.LocalPlayer

local combatantId: number? = nil
local record: Folder? = nil
local recordConnection: RBXScriptConnection? = nil
local recordThread: thread? = nil
local character: Model? = nil
local characterThread: thread? = nil

local function cancel(thread: thread?)
	if thread ~= nil and coroutine.status(thread) ~= "dead" and thread ~= coroutine.running() then
		task.cancel(thread)
	end
end

local function bindRecord(folder: Folder)
	if recordConnection ~= nil then
		recordConnection:Disconnect()
	end
	record = folder
	recordConnection = folder.AttributeChanged:Connect(function(name: string)
		local value = folder:GetAttribute(name)
		CharacterController.RecordAttributeChanged:Fire(name, value)
		if name == Keys.CombatantAttributes.State and CharacterState.IsValidId(value) then
			CharacterController.ServerStateChanged:Fire(value :: number)
		end
	end)
	local state = folder:GetAttribute(Keys.CombatantAttributes.State)
	if CharacterState.IsValidId(state) then
		CharacterController.ServerStateChanged:Fire(state :: number)
	end
end

local function refreshCombatant()
	local id = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
	local newId: number? = if type(id) == "number" then id else nil
	if newId == combatantId then
		return
	end
	combatantId = newId
	cancel(recordThread)
	recordThread = nil
	if recordConnection ~= nil then
		recordConnection:Disconnect()
		recordConnection = nil
	end
	record = nil
	if newId == nil then
		return
	end
	recordThread = task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(Keys.Instances.CombatantsFolder)
		local found = folder:WaitForChild(tostring(newId))
		if combatantId == newId and found:IsA("Folder") then
			bindRecord(found)
		end
	end)
end

local function onCharacterRemoving(model: Model)
	if characterThread ~= nil then
		cancel(characterThread)
		characterThread = nil
	end
	if character == model then
		character = nil
		CharacterController.CharacterRemoving:Fire(model)
	end
end

local function onCharacterAdded(model: Model)
	local previous = character
	if previous ~= nil and previous ~= model then
		onCharacterRemoving(previous)
	end
	cancel(characterThread)
	-- Wait for the server's rig (collider + neutralised Humanoid) and its CombatantId marker.
	characterThread = task.spawn(function()
		while player.Character == model and model.Parent ~= nil do
			if model:GetAttribute(Keys.CharacterAttributes.CombatantId) ~= nil and CharacterRig.IsConfigured(model) then
				characterThread = nil
				character = model
				CharacterController.CharacterAdded:Fire(model)
				return
			end
			task.wait()
		end
		characterThread = nil
	end)
end

-- ClientReady once the whole client boot (every controller) reports Ready.
local function sendClientReady()
	local clientRoot = script.Parent.Parent
	local attribute = Keys.BootAttributes.BootState
	task.spawn(function()
		while clientRoot:GetAttribute(attribute) ~= "Ready" do
			if clientRoot:GetAttribute(attribute) == "Failed" then
				return
			end
			clientRoot:GetAttributeChangedSignal(attribute):Wait()
		end
		Net.Client.Fire("ClientReady", {})
	end)
end

function CharacterController:Init()
	self.CharacterAdded = Signal.new()
	self.CharacterRemoving = Signal.new()
	self.ServerStateChanged = Signal.new()
	self.RecordAttributeChanged = Signal.new()
end

function CharacterController:Start()
	player:GetAttributeChangedSignal(Keys.PlayerAttributes.CombatantId):Connect(refreshCombatant)
	refreshCombatant()
	player.CharacterAdded:Connect(onCharacterAdded)
	player.CharacterRemoving:Connect(onCharacterRemoving)
	local current = player.Character
	if current ~= nil then
		onCharacterAdded(current)
	end
	sendClientReady()
end

function CharacterController:GetCombatantId(): number?
	return combatantId
end

-- The rigged local character (nil until the server configured it, and while dead/despawned).
function CharacterController:GetCharacter(): Model?
	return character
end

function CharacterController:GetRootPart(): BasePart?
	local model = character
	if model == nil then
		return nil
	end
	return CharacterRig.FindRoot(model)
end

function CharacterController:GetRecord(): Folder?
	return record
end

function CharacterController:GetRecordAttribute(name: string): any
	local folder = record
	if folder == nil then
		return nil
	end
	return folder:GetAttribute(name)
end

-- Alive per the server-confirmed state (false before the record replicates).
function CharacterController:IsAlive(): boolean
	local state = self:GetRecordAttribute(Keys.CombatantAttributes.State)
	return CharacterState.IsValidId(state) and CharacterState.GetInfo(state).Alive and character ~= nil
end

return CharacterController

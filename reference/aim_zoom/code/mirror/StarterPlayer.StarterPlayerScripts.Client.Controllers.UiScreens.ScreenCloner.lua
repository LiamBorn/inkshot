--!strict
--[[
	ScreenCloner — the instance plumbing of UiScreens, kept free of the controller so Edit-mode specs can
	run it on detached copies (never on the place's StarterGui.UI).

	  ScreenCloner.FindTemplates(replicatedStorage, starterGui) -> (Instance?, "UITemplates" | "StarterGui" | nil)
	      ReplicatedStorage.UITemplates (moved there by the server's UiTemplateService), else StarterGui.UI
	      (a server without the relocation: still cloned script-free).
	  ScreenCloner.StripScripts(root) -> number      destroys every LuaSourceContainer below root
	  ScreenCloner.CountScripts(root) -> number
	  ScreenCloner.CloneScreen(template, parent?, displayOrder?) -> ScreenGui
	      a script-free copy (stripped BEFORE it is parented, so nothing in it can ever run), disabled,
	      ResetOnSpawn = false (it survives respawns), marked with the attribute UiScreensClone = true
	  ScreenCloner.RemoveEngineCopies(playerGui) -> number   destroys StarterGui copies of the "UI" folder
	Owner: Chat 30.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local CLONE_ATTRIBUTE = "UiScreensClone"

local ScreenCloner = {}

ScreenCloner.CloneAttribute = CLONE_ATTRIBUTE

function ScreenCloner.FindTemplates(replicatedStorage: Instance, starterGui: Instance): (Instance?, string?)
	local moved = replicatedStorage:FindFirstChild(Keys.Instances.UiTemplates)
	if moved ~= nil then
		return moved, "UITemplates"
	end
	local authored = starterGui:FindFirstChild(Keys.Instances.StarterUi)
	if authored ~= nil then
		return authored, "StarterGui"
	end
	return nil, nil
end

function ScreenCloner.CountScripts(root: Instance): number
	local count = 0
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			count += 1
		end
	end
	return count
end

function ScreenCloner.StripScripts(root: Instance): number
	local doomed: { Instance } = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			table.insert(doomed, descendant)
		end
	end
	for _, item in doomed do
		item:Destroy()
	end
	return #doomed
end

function ScreenCloner.CloneScreen(template: ScreenGui, parent: Instance?, displayOrder: number?): ScreenGui
	if typeof(template) ~= "Instance" or not template:IsA("ScreenGui") then
		error("ScreenCloner.CloneScreen: template must be a ScreenGui", 2)
	end
	local clone = template:Clone()
	ScreenCloner.StripScripts(clone)
	clone.Enabled = false
	clone.ResetOnSpawn = false
	if displayOrder ~= nil then
		clone.DisplayOrder = displayOrder
	end
	clone:SetAttribute(CLONE_ATTRIBUTE, true)
	if parent ~= nil then
		clone.Parent = parent
	end
	return clone
end

function ScreenCloner.RemoveEngineCopies(playerGui: Instance): number
	local removed = 0
	for _, child in playerGui:GetChildren() do
		if child.Name == Keys.Instances.StarterUi and child:IsA("Folder") then
			child:Destroy()
			removed += 1
		end
	end
	return removed
end

return ScreenCloner

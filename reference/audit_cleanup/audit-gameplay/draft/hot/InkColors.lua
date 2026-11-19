--!strict
--[[
	InkColors — ink colour per PaintOwnerId for puppet tinting.

	Source of truth: ReplicatedStorage.PaintOwners.<OwnerId> Color3Values (TeamService, CONTRACTS §4).
	Until TeamService creates them (or for an owner without a value) a deterministic fallback palette
	from CharacterVisualConfig is used, so puppets are tinted in bare playtests too.
	Fires Changed(ownerId) whenever an owner's colour may have changed; ownerId = -1 means "all".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local COLORS = CharacterVisualConfig.Colors

export type InkColors = {
	Changed: any,
	Get: (self: InkColors, ownerId: number) -> Color3,
	Destroy: (self: InkColors) -> (),
	_maid: any,
	_folderMaid: any,
	_folder: Instance?,
	_parent: Instance,
}

local InkColors = {}
InkColors.__index = InkColors

-- Deterministic fallback for an owner without a replicated colour.
function InkColors.fallback(ownerId: number): Color3
	if ownerId <= 0 or ownerId ~= ownerId then
		return COLORS.Neutral
	end
	local list = COLORS.FallbackInks
	return list[((math.floor(ownerId) - 1) % #list) + 1]
end

local function watchFolder(self: InkColors, folder: Instance)
	self._folderMaid:Cleanup()
	self._folder = folder
	local function hook(child: Instance)
		if child:IsA("Color3Value") then
			local ownerId = tonumber(child.Name) or -1
			-- (audit 2026-11-12, client_gameplay#43) one slot per value name: a replaced value's watch goes with it
			self._folderMaid:Set("value:" .. child.Name, child.Changed:Connect(function()
				self.Changed:Fire(ownerId)
			end))
		end
		self.Changed:Fire(tonumber(child.Name) or -1)
	end
	for _, child in folder:GetChildren() do
		hook(child)
	end
	self._folderMaid:Add(folder.ChildAdded:Connect(hook))
	self._folderMaid:Add(folder.ChildRemoved:Connect(function(child)
		self.Changed:Fire(tonumber(child.Name) or -1)
	end))
	self._folderMaid:Add(folder.AncestryChanged:Connect(function()
		if folder.Parent ~= self._parent then
			self._folderMaid:Cleanup()
			self._folder = nil
			self.Changed:Fire(-1)
		end
	end))
	self.Changed:Fire(-1)
end

-- `parent` defaults to ReplicatedStorage (tests pass their own container).
function InkColors.new(parent: Instance?): InkColors
	local self = setmetatable({}, InkColors) :: any
	self.Changed = Signal.new()
	self._maid = Maid.new()
	self._folderMaid = Maid.new()
	self._folder = nil
	self._parent = parent or ReplicatedStorage
	local folderName = Keys.Instances.PaintOwnersFolder
	local existing = self._parent:FindFirstChild(folderName)
	if existing then
		watchFolder(self, existing)
	end
	self._maid:Add(self._parent.ChildAdded:Connect(function(child)
		if child.Name == folderName and self._folder == nil then
			watchFolder(self, child)
		end
	end))
	return self :: InkColors
end

function InkColors.Get(self: InkColors, ownerId: number): Color3
	local folder = self._folder
	if folder then
		local value = folder:FindFirstChild(tostring(ownerId))
		if value and value:IsA("Color3Value") then
			return value.Value
		end
	end
	return InkColors.fallback(ownerId)
end

function InkColors.Destroy(self: InkColors)
	self._folderMaid:Cleanup()
	self._maid:Cleanup()
	self.Changed:Destroy()
end

return InkColors

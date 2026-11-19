--!strict
--[[
	AvatarSource — which avatar template a combatant's kid form uses (Chat 18B).

	Templates are replicated by the server's AvatarService in ReplicatedStorage.Avatars
	(RigContract.AvatarsFolderName): one Model per combatant named by its CombatantId, plus
	`Default`. Selection: the combatant's own complete template, else the complete Default template,
	else none (the puppet then uses a local Mannequin). A template is complete when its Ready
	attribute is true and all its PartCount BaseParts have replicated.
	Changed(name) fires whenever a template becomes usable or goes away ("Default" or "<id>").
	(Chat 48) TemplateReady(template) fires with the instance when any template becomes complete (prebuilt
	bot looks "Staged<n>" included: the controller clones those ahead), TemplateGone(template) when any
	template leaves the folder, complete or not (its cached clones are dropped). A template renamed in
	place (a bot taking a prebuilt look) fires neither.
	The container is injected so the selection is testable with plain folders in Edit mode.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Types = require(ReplicatedStorage.Shared.Types.Core)

export type Selection = "Own" | "Default" | "None"

export type AvatarSource = {
	Changed: Types.Signal<string>,
	TemplateReady: Types.Signal<Instance>, -- (Chat 48) a template (any name) became complete
	TemplateGone: Types.Signal<Instance>, -- (Chat 48) a template (any name) left the folder
	Get: (self: AvatarSource, combatantId: number?) -> (Model?, Selection),
	FindByUserId: (self: AvatarSource, userId: number) -> Model?,
	GetFolder: (self: AvatarSource) -> Instance?,
	Destroy: (self: AvatarSource) -> (),
}

local ATTR = RigContract.TemplateAttributes

local AvatarSource = {}

-- True when a template has its Ready attribute and every BasePart it announced.
function AvatarSource.isComplete(template: Instance): boolean
	if not template:IsA("Model") or template:GetAttribute(ATTR.Ready) ~= true then
		return false
	end
	local expected = template:GetAttribute(ATTR.PartCount)
	if type(expected) ~= "number" then
		return true
	end
	local count = 0
	for _, descendant in template:GetDescendants() do
		if descendant:IsA("BasePart") then
			count += 1
		end
	end
	return count >= expected
end

function AvatarSource.new(parent: Instance): AvatarSource
	assert(typeof(parent) == "Instance", "AvatarSource.new: parent must be an Instance")
	local maid = Maid.new()
	local changed = Signal.new() :: Types.Signal<string>
	local ready = Signal.new() :: Types.Signal<Instance>
	local gone = Signal.new() :: Types.Signal<Instance>
	local folder: Instance? = nil
	local complete: { [Instance]: boolean } = {}
	local watchers: { [Instance]: any } = {}

	local self = {} :: AvatarSource
	self.Changed = changed
	self.TemplateReady = ready
	self.TemplateGone = gone

	local function evaluate(template: Instance)
		local now = AvatarSource.isComplete(template)
		if complete[template] ~= now then
			complete[template] = now
			if now then
				changed:Fire(template.Name)
				ready:Fire(template)
			end
		end
	end

	local function watch(template: Instance)
		if watchers[template] ~= nil then
			return
		end
		local templateMaid = Maid.new()
		watchers[template] = templateMaid
		templateMaid:Add(template:GetAttributeChangedSignal(ATTR.Ready):Connect(function()
			evaluate(template)
		end))
		templateMaid:Add(template.DescendantAdded:Connect(function(descendant: Instance)
			if descendant:IsA("BasePart") and complete[template] ~= true then
				evaluate(template)
			end
		end))
		evaluate(template)
	end

	local function unwatch(template: Instance)
		local templateMaid = watchers[template]
		if templateMaid == nil then
			return -- never watched (or already gone): nothing to report
		end
		watchers[template] = nil
		templateMaid:Destroy()
		local was = complete[template]
		complete[template] = nil
		if was then
			changed:Fire(template.Name)
		end
		gone:Fire(template)
	end

	local function attach(found: Instance)
		if folder == found then
			return
		end
		folder = found
		local folderMaid = maid:Add(Maid.new())
		for _, child in found:GetChildren() do
			watch(child)
		end
		folderMaid:Add(found.ChildAdded:Connect(watch))
		folderMaid:Add(found.ChildRemoved:Connect(unwatch))
		folderMaid:Add(found.AncestryChanged:Connect(function()
			if found.Parent == nil and folder == found then
				folder = nil
				for _, child in found:GetChildren() do
					unwatch(child)
				end
				folderMaid:Cleanup()
			end
		end))
	end

	local existing = parent:FindFirstChild(RigContract.AvatarsFolderName)
	if existing then
		attach(existing)
	end
	maid:Add(parent.ChildAdded:Connect(function(child: Instance)
		if child.Name == RigContract.AvatarsFolderName then
			attach(child)
		end
	end))

	-- Selection reads the instances directly (events may be deferred); the watchers only notify.
	local function currentFolder(): Instance?
		return folder or parent:FindFirstChild(RigContract.AvatarsFolderName)
	end

	local function usable(name: string): Model?
		local current = currentFolder()
		local template = if current then current:FindFirstChild(name) else nil
		if template ~= nil and AvatarSource.isComplete(template) then
			return template :: Model
		end
		return nil
	end

	function self.Get(_self: AvatarSource, combatantId: number?): (Model?, Selection)
		if combatantId ~= nil then
			local own = usable(tostring(combatantId))
			if own then
				return own, "Own"
			end
		end
		local default = usable(RigContract.DefaultTemplateName)
		if default then
			return default, "Default"
		end
		return nil, "None"
	end

	function self.FindByUserId(_self: AvatarSource, userId: number): Model?
		local current = currentFolder()
		if current == nil or type(userId) ~= "number" or userId <= 0 then
			return nil
		end
		for _, template in current:GetChildren() do
			if template:GetAttribute(ATTR.UserId) == userId and AvatarSource.isComplete(template) then
				return template :: Model
			end
		end
		return nil
	end

	function self.GetFolder(_self: AvatarSource): Instance?
		return currentFolder()
	end

	function self.Destroy(_self: AvatarSource)
		for template in watchers do
			local templateMaid = watchers[template]
			templateMaid:Destroy()
		end
		table.clear(watchers)
		table.clear(complete)
		maid:Destroy()
		changed:Destroy()
		ready:Destroy()
		gone:Destroy()
	end

	return self
end

return AvatarSource

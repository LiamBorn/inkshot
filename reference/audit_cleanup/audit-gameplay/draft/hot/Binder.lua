--!strict
--[[
	Binder — pairs replicated combatant records with their gameplay characters.

	Owner: Chat 18. Follows the contracts only (CONTRACTS §4, Keys):
	  * records: ReplicatedStorage.Combatants.<CombatantId> Folders (Id attribute, name fallback)
	  * characters: Models with the CombatantId attribute — players' characters (Player.Character)
	    and bots' characters (Workspace.BotCharacters children)
	  * root: the character's HumanoidRootPart (or PrimaryPart)
	A binding exists while a combatant has a record AND a character with a root. Bound characters
	are hidden locally (LocalTransparencyModifier), the puppet is what everyone sees.
	All containers are injected so the binder is testable with plain folders in Edit mode.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)

export type Binding = {
	Id: number,
	Record: Instance,
	Character: Model,
	Root: BasePart,
}

export type Options = {
	CombatantsParent: Instance, -- the Combatants folder appears here (ReplicatedStorage)
	BotsParent: Instance?, -- the BotCharacters folder appears here (Workspace)
	Players: Players?, -- player characters (nil in tests)
	OnBind: (Binding) -> (),
	OnUnbind: (Binding) -> (),
	HideCharacters: boolean?, -- default true
}

export type Binder = {
	Start: (self: Binder) -> (),
	Destroy: (self: Binder) -> (),
	GetBinding: (self: Binder, id: number) -> Binding?,
	GetBindings: (self: Binder) -> { [number]: Binding },
	GetRecord: (self: Binder, id: number) -> Instance?,
	EnforceHidden: (self: Binder) -> (),
}

type CharacterEntry = { Model: Model, Id: number?, Order: number, Maid: any }

local ATTR = Keys.CombatantAttributes
local CHARACTER_ID = Keys.CharacterAttributes.CombatantId

local Binder = {}

-- Combatant id of a record: the Id attribute (contract), else the folder name.
function Binder.recordId(record: Instance): number?
	local id = record:GetAttribute(ATTR.Id)
	if type(id) == "number" and id == id then
		return id
	end
	return tonumber(record.Name)
end

function Binder.rootOf(model: Model): BasePart?
	local root = model:FindFirstChild(RigContract.RootPartName)
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart
end

local function isHideable(instance: Instance): boolean
	return instance:IsA("BasePart") or instance:IsA("Decal") or instance:IsA("Texture")
end

-- Emitters and lights ignore LocalTransparencyModifier (e.g. a sparkle hat on the hidden gameplay
-- character): they are switched off locally instead and restored on unhide.
local function isEffect(instance: Instance): boolean
	return instance:IsA("ParticleEmitter")
		or instance:IsA("Fire")
		or instance:IsA("Smoke")
		or instance:IsA("Sparkles")
		or instance:IsA("Trail")
		or instance:IsA("Beam")
		or instance:IsA("Light")
end

function Binder.new(options: Options): Binder
	assert(type(options) == "table", "Binder.new: options required")
	assert(typeof(options.CombatantsParent) == "Instance", "Binder.new: CombatantsParent must be an Instance")
	assert(type(options.OnBind) == "function" and type(options.OnUnbind) == "function", "Binder.new: OnBind/OnUnbind required")

	local maid = Maid.new()
	local records: { [number]: Instance } = {}
	local recordIds: { [Instance]: number? } = {}
	local entries: { [Model]: CharacterEntry } = {}
	local order = 0
	local bindings: { [number]: Binding } = {}
	local hidden: { [number]: { Instance } } = {}
	local silenced: { [number]: { [Instance]: boolean } } = {} -- effect -> its Enabled before hiding
	local hiddenMaids: { [number]: any } = {}
	local hideCharacters = options.HideCharacters ~= false
	local started = false
	-- (audit 2026-11-12, client_gameplay#19) each record's Id watch sits in a named slot of its folder maid, emptied when
	-- the record goes; each player's maid in a slot of the binder's maid, emptied when the player leaves
	local recordSlots: { [Instance]: string } = {}
	local slotCount = 0

	local self = {} :: Binder

	local function currentCharacter(id: number): Model?
		local best: CharacterEntry? = nil
		for _, entry in entries do
			if entry.Id == id and entry.Model.Parent ~= nil and (best == nil or entry.Order > best.Order) then
				best = entry
			end
		end
		return if best then best.Model else nil
	end

	local function hide(id: number, model: Model)
		if not hideCharacters then
			return
		end
		local list: { Instance } = {}
		local effects: { [Instance]: boolean } = {}
		local hideMaid = Maid.new()
		local function add(instance: Instance)
			if isHideable(instance) then
				(instance :: any).LocalTransparencyModifier = 1
				table.insert(list, instance)
			elseif isEffect(instance) and effects[instance] == nil then
				local effect = instance :: any
				effects[instance] = effect.Enabled == true
				effect.Enabled = false
			end
		end
		for _, descendant in model:GetDescendants() do
			add(descendant)
		end
		hideMaid:Add(model.DescendantAdded:Connect(add))
		hidden[id] = list
		silenced[id] = effects
		hiddenMaids[id] = hideMaid
	end

	local function unhide(id: number)
		local list = hidden[id]
		if list then
			for _, instance in list do
				if instance.Parent ~= nil then
					(instance :: any).LocalTransparencyModifier = 0
				end
			end
		end
		local effects = silenced[id]
		if effects then
			for instance, was in effects do
				if instance.Parent ~= nil then
					(instance :: any).Enabled = was
				end
			end
		end
		silenced[id] = nil
		hidden[id] = nil
		local hideMaid = hiddenMaids[id]
		if hideMaid then
			hideMaid:Cleanup()
		end
		hiddenMaids[id] = nil
	end

	local function unbind(id: number)
		local binding = bindings[id]
		if binding == nil then
			return
		end
		bindings[id] = nil
		unhide(id)
		options.OnUnbind(binding)
	end

	local function refresh(id: number?)
		if id == nil or not started then
			return
		end
		local record = records[id]
		local model = currentCharacter(id)
		local root = if model then Binder.rootOf(model) else nil
		local existing = bindings[id]
		if record and model and root then
			if existing and existing.Record == record and existing.Character == model and existing.Root == root then
				return
			end
			if existing then
				unbind(id)
			end
			local binding: Binding = { Id = id, Record = record, Character = model, Root = root }
			bindings[id] = binding
			hide(id, model)
			options.OnBind(binding)
		elseif existing then
			unbind(id)
		end
	end

	-- Records ------------------------------------------------------------------------------------
	local function addRecord(record: Instance, folderMaid: any)
		local function register()
			local previous = recordIds[record]
			local id = Binder.recordId(record)
			if previous == id then
				return
			end
			if previous ~= nil and records[previous] == record then
				records[previous] = nil
				refresh(previous)
			end
			recordIds[record] = id
			if id ~= nil then
				records[id] = record
				refresh(id)
			end
		end
		slotCount += 1
		local slot = "record" .. slotCount
		recordSlots[record] = slot
		folderMaid:Set(slot, record:GetAttributeChangedSignal(ATTR.Id):Connect(register))
		register()
	end

	local function removeRecord(record: Instance, folderMaid: any?)
		local slot = recordSlots[record]
		recordSlots[record] = nil
		if slot ~= nil and folderMaid ~= nil then
			folderMaid:Remove(slot)
		end
		local id = recordIds[record]
		recordIds[record] = nil
		if id ~= nil and records[id] == record then
			records[id] = nil
			refresh(id)
		end
	end

	local function watchRecords(folder: Instance)
		local folderMaid = maid:Add(Maid.new())
		for _, child in folder:GetChildren() do
			addRecord(child, folderMaid)
		end
		folderMaid:Add(folder.ChildAdded:Connect(function(child)
			addRecord(child, folderMaid)
		end))
		folderMaid:Add(folder.ChildRemoved:Connect(function(child)
			removeRecord(child, folderMaid)
		end))
		folderMaid:Add(folder.AncestryChanged:Connect(function()
			if folder.Parent == nil then
				for _, child in folder:GetChildren() do
					removeRecord(child)
				end
				folderMaid:Cleanup()
			end
		end))
	end

	-- Characters ---------------------------------------------------------------------------------
	local function removeCharacter(model: Model)
		local entry = entries[model]
		if entry == nil then
			return
		end
		entries[model] = nil
		entry.Maid:Cleanup()
		refresh(entry.Id)
	end

	local function addCharacter(model: Instance)
		if not model:IsA("Model") or entries[model] ~= nil then
			return
		end
		order += 1
		local entry: CharacterEntry = { Model = model, Id = nil, Order = order, Maid = Maid.new() }
		entries[model] = entry
		local function register()
			local value = model:GetAttribute(CHARACTER_ID)
			local id = if type(value) == "number" and value == value then value else nil
			local previous = entry.Id
			entry.Id = id
			if previous ~= id then
				refresh(previous)
			end
			refresh(id)
		end
		entry.Maid:Add(model:GetAttributeChangedSignal(CHARACTER_ID):Connect(register))
		-- The root can arrive after the model (streaming) or be replaced.
		entry.Maid:Add(model.ChildAdded:Connect(function(child)
			if child.Name == RigContract.RootPartName then
				refresh(entry.Id)
			end
		end))
		entry.Maid:Add(model.ChildRemoved:Connect(function(child)
			if child.Name == RigContract.RootPartName then
				refresh(entry.Id)
			end
		end))
		entry.Maid:Add(model.AncestryChanged:Connect(function()
			if model.Parent == nil then
				removeCharacter(model)
			end
		end))
		register()
	end

	local function watchBots(folder: Instance)
		local folderMaid = maid:Add(Maid.new())
		for _, child in folder:GetChildren() do
			addCharacter(child)
		end
		folderMaid:Add(folder.ChildAdded:Connect(addCharacter))
		folderMaid:Add(folder.ChildRemoved:Connect(function(child)
			if child:IsA("Model") then
				removeCharacter(child)
			end
		end))
	end

	local function watchPlayer(player: Player)
		local playerSlot = "player" .. player.UserId
		local playerMaid = maid:Set(playerSlot, Maid.new())
		if player.Character then
			addCharacter(player.Character)
		end
		playerMaid:Add(player.CharacterAdded:Connect(addCharacter))
		playerMaid:Add(player.CharacterRemoving:Connect(removeCharacter))
		playerMaid:Add(player.AncestryChanged:Connect(function()
			if player.Parent == nil then
				local character = player.Character
				if character then
					removeCharacter(character)
				end
				maid:Remove(playerSlot)
			end
		end))
	end

	-- Watches `parent` for a child called `name` (now or later) and calls onFound for it.
	local function watchNamed(parent: Instance, name: string, onFound: (Instance) -> ())
		local current: Instance? = parent:FindFirstChild(name)
		if current then
			onFound(current)
		end
		maid:Add(parent.ChildAdded:Connect(function(child)
			if child.Name == name and child ~= current then
				current = child
				onFound(child)
			end
		end))
	end

	function self.Start(_self: Binder)
		if started then
			return
		end
		started = true
		watchNamed(options.CombatantsParent, Keys.Instances.CombatantsFolder, watchRecords)
		local botsParent = options.BotsParent
		if botsParent then
			watchNamed(botsParent, Keys.Instances.BotCharacters, watchBots)
		end
		local players = options.Players
		if players then
			for _, player in players:GetPlayers() do
				watchPlayer(player)
			end
			maid:Add(players.PlayerAdded:Connect(watchPlayer))
		end
	end

	function self.Destroy(_self: Binder)
		local ids: { number } = {}
		for id in bindings do
			table.insert(ids, id)
		end
		for _, id in ids do
			unbind(id)
		end
		started = false
		for model in entries do
			entries[model].Maid:Cleanup()
		end
		table.clear(entries)
		table.clear(records)
		table.clear(recordIds)
		maid:Cleanup()
	end

	function self.GetBinding(_self: Binder, id: number): Binding?
		return bindings[id]
	end

	function self.GetBindings(_self: Binder): { [number]: Binding }
		return bindings
	end

	function self.GetRecord(_self: Binder, id: number): Instance?
		return records[id]
	end

	-- Re-applies local hiding (another script, e.g. the default camera, may reset the modifier).
	function self.EnforceHidden(_self: Binder)
		for _, list in hidden do
			for _, instance in list do
				local target = instance :: any
				if target.LocalTransparencyModifier ~= 1 and instance.Parent ~= nil then
					target.LocalTransparencyModifier = 1
				end
			end
		end
		for _, effects in silenced do
			for instance in effects do
				local effect = instance :: any
				if effect.Enabled and instance.Parent ~= nil then
					effect.Enabled = false
				end
			end
		end
	end

	return self
end

return Binder

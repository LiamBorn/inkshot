--!strict
--[[
	SkinLook — draws a weapon skin on a clone of a hand-held weapon model (weapon showroom, 2026-10-08;
	reference/weapon_showroom/PLAN.md §12.1). Before it, skins were plumbing only: loadouts, inventory copies and
	the Skin* combatant attributes carried a SkinId, but every gun was drawn as authored.

	Models: ReplicatedStorage.WeaponModels.<ItemId>. PrimaryPart `Grip` (invisible, the pivot) and the MeshParts
	`Ivory` and `Dark`: the two halves of ONE gun, both textured with the same palette atlas (8 flat colour
	swatches, no painted UVs). Templates are never edited; callers skin their own clones
	(LobbyController.WeaponModels.clone, CharacterVisualController.Puppet:SetWeaponModel).

	Looks: ReplicatedStorage.WeaponSkins.<SkinId>, a Folder (attribute ItemId = the weapon it fits) holding
	  * one Configuration per part name ("Ivory", "Dark"). Its attributes set that part: Color (Color3),
	    Material (an Enum.Material name), MaterialVariant (string), Reflectance (number), TextureID (string; ""
	    drops the palette texture so Color and Material show). It may also hold a SurfaceAppearance, which is
	    cloned onto the part (game scripts can't set SurfaceAppearance maps, so painted skins are authored in
	    Studio and cloned in);
	  * an optional Folder "Decor" of parts posed as if the gun's Grip sat at the origin. Each is cloned onto the
	    gun at Grip.CFrame * part.CFrame. Like the two halves, decor isn't welded: every user anchors the clone
	    and moves it whole (PivotTo / BulkMoveTo), and a decor part copies the Grip's Anchored.

	  SkinLook.apply(model, skinId?, looks?) -> boolean
	      Idempotent. First removes the look the model shows: every property it changed is restored from the
	      part's "SkinLookWas<Property>" attributes and every instance it added (attribute SkinLookAdded) goes.
	      Then it draws `skinId`'s look. nil or "Default" leave the authored model (true); a skin without a
	      look also leaves it as authored (false). The model's attribute "SkinLook" names the look drawn.
	  SkinLook.current(model) -> string           the look drawn ("Default" when none)
	  SkinLook.find(skinId?, looks?) -> Instance? the look folder (looks: default ReplicatedStorage.WeaponSkins)
	  SkinLook.writesOf(attributes) -> { [string]: any }   pure: the property writes a part look makes
	  SkinLook.problems(look, model?) -> { string }        authoring checks for specs (empty = fine)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkinLook = {}

SkinLook.FolderName = "WeaponSkins"
SkinLook.DefaultSkin = "Default"
SkinLook.DecorName = "Decor"
SkinLook.Attribute = "SkinLook" -- on the model: the look drawn (absent = as authored)
SkinLook.AddedAttribute = "SkinLookAdded" -- on every instance a look added (decor parts, SurfaceAppearances)
SkinLook.SavedPrefix = "SkinLookWas" -- part attributes holding the authored values: SkinLookWasColor, ...
SkinLook.StashName = "SkinLookStash" -- holds a part's authored SurfaceAppearance while a look replaces it

-- The part properties a look may set, and the attribute type each one takes.
local PROPERTY_TYPES: { [string]: string } = {
	Color = "Color3",
	Material = "string",
	MaterialVariant = "string",
	Reflectance = "number",
	TextureID = "string",
}
local PROPERTIES = { "Color", "Material", "MaterialVariant", "Reflectance", "TextureID" }
SkinLook.Properties = table.freeze(table.clone(PROPERTIES))

local MATERIALS: { [string]: Enum.Material } = {}
for _, item in Enum.Material:GetEnumItems() do
	MATERIALS[item.Name] = item :: any
end

--[[
	Pure: the property writes a part look's attributes make, in a fixed order. Unknown attributes, values of the
	wrong type and unknown material names are ignored; Reflectance is clamped to 0..1.
]]
function SkinLook.writesOf(attributes: { [string]: any }): { [string]: any }
	local writes: { [string]: any } = {}
	for _, property in PROPERTIES do
		local value = attributes[property]
		if value ~= nil and typeof(value) == PROPERTY_TYPES[property] then
			if property == "Material" then
				writes.Material = MATERIALS[value :: string]
			elseif property == "Reflectance" then
				writes.Reflectance = math.clamp(value :: number, 0, 1)
			else
				writes[property] = value
			end
		end
	end
	return writes
end

function SkinLook.find(skinId: string?, looks: Instance?): Instance?
	if skinId == nil or skinId == SkinLook.DefaultSkin or skinId == "" then
		return nil
	end
	local folder = looks or ReplicatedStorage:FindFirstChild(SkinLook.FolderName)
	return if folder ~= nil then folder:FindFirstChild(skinId) else nil
end

function SkinLook.current(model: Model): string
	local value = model:GetAttribute(SkinLook.Attribute)
	return if type(value) == "string" then value else SkinLook.DefaultSkin
end

-- Remembers a part's authored value of `property` once (the first look to change it).
local function save(part: BasePart, property: string)
	local key = SkinLook.SavedPrefix .. property
	if part:GetAttribute(key) ~= nil then
		return
	end
	local value: any = (part :: any)[property]
	if property == "Material" then
		value = (value :: Enum.Material).Name
	end
	part:SetAttribute(key, value)
end

-- Removes the drawn look: added instances go, saved properties and stashed SurfaceAppearances come back.
local function restore(model: Model)
	for _, item in model:GetDescendants() do
		if item:GetAttribute(SkinLook.AddedAttribute) == true then
			item:Destroy()
		end
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			local target: any = item
			for _, property in PROPERTIES do
				local key = SkinLook.SavedPrefix .. property
				local value = item:GetAttribute(key)
				if value ~= nil then
					if property == "Material" then
						local material = MATERIALS[value :: string]
						if material ~= nil then
							item.Material = material
						end
					else
						target[property] = value
					end
					item:SetAttribute(key, nil)
				end
			end
			local stash = item:FindFirstChild(SkinLook.StashName)
			if stash ~= nil then
				for _, child in stash:GetChildren() do
					child.Parent = item
				end
				stash:Destroy()
			end
		end
	end
	model:SetAttribute(SkinLook.Attribute, nil)
end

-- Draws one part look (a Configuration) on `part`.
local function paint(part: BasePart, partLook: Instance)
	local writes = SkinLook.writesOf(partLook:GetAttributes())
	local target: any = part
	for _, property in PROPERTIES do
		local value = writes[property]
		if value ~= nil and (property ~= "TextureID" or part:IsA("MeshPart")) then
			save(part, property)
			target[property] = value
		end
	end
	local appearance = partLook:FindFirstChildOfClass("SurfaceAppearance")
	if appearance ~= nil and part:IsA("MeshPart") then
		-- only one SurfaceAppearance may render: an authored one waits in a stash until the look is removed
		local stash: Instance? = nil
		for _, child in part:GetChildren() do
			if child:IsA("SurfaceAppearance") then
				if stash == nil then
					local folder = Instance.new("Configuration")
					folder.Name = SkinLook.StashName
					folder.Parent = part
					stash = folder
				end
				child.Parent = stash
			end
		end
		local copy = appearance:Clone()
		copy:SetAttribute(SkinLook.AddedAttribute, true)
		copy.Parent = part
	end
end

function SkinLook.apply(model: Model, skinId: string?, looks: Instance?): boolean
	restore(model)
	if skinId == nil or skinId == SkinLook.DefaultSkin or skinId == "" then
		return true
	end
	local look = SkinLook.find(skinId, looks)
	if look == nil then
		return false
	end
	for _, partLook in look:GetChildren() do
		if partLook:IsA("Configuration") then
			for _, item in model:GetDescendants() do
				if item:IsA("BasePart") and item.Name == partLook.Name and item:GetAttribute(SkinLook.AddedAttribute) == nil then
					paint(item, partLook)
				end
			end
		end
	end
	local decor = look:FindFirstChild(SkinLook.DecorName)
	local grip = model.PrimaryPart
	if decor ~= nil and grip ~= nil then
		for _, source in decor:GetChildren() do
			if source:IsA("BasePart") then
				local part = source:Clone()
				part.CFrame = grip.CFrame * source.CFrame
				part.Anchored = grip.Anchored
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.Massless = true
				part:SetAttribute(SkinLook.AddedAttribute, true)
				part.Parent = model
			end
		end
	end
	model:SetAttribute(SkinLook.Attribute, skinId)
	return true
end

--[[
	Authoring checks (specs): every child of a look is a part look (Configuration) or the Decor folder; part
	looks name a part of `model` and carry only known attributes of the right type (and known materials), with
	at most one SurfaceAppearance; Decor holds only parts whose names don't clash with the model's; the folder's
	ItemId (when set) is the model's name. Returns the problems found (empty = fine).
]]
function SkinLook.problems(look: Instance, model: Model?): { string }
	local list: { string } = {}
	local itemId = look:GetAttribute("ItemId")
	if model ~= nil and itemId ~= nil and itemId ~= model.Name then
		table.insert(list, string.format("ItemId %s does not match the model %s", tostring(itemId), model.Name))
	end
	for _, child in look:GetChildren() do
		if child:IsA("Configuration") then
			if model ~= nil then
				local part = model:FindFirstChild(child.Name, true)
				if part == nil or not part:IsA("BasePart") then
					table.insert(list, child.Name .. ": the model has no part of that name")
				end
			end
			for name, value in child:GetAttributes() do
				local expected = PROPERTY_TYPES[name]
				if expected == nil then
					table.insert(list, child.Name .. "." .. name .. ": not a look attribute")
				elseif typeof(value) ~= expected then
					table.insert(list, string.format("%s.%s: %s expected, got %s", child.Name, name, expected, typeof(value)))
				elseif name == "Material" and MATERIALS[value :: string] == nil then
					table.insert(list, child.Name .. ".Material: unknown material " .. tostring(value))
				end
			end
			local appearances = 0
			for _, item in child:GetChildren() do
				if item:IsA("SurfaceAppearance") then
					appearances += 1
				end
			end
			if appearances > 1 then
				table.insert(list, child.Name .. ": more than one SurfaceAppearance")
			end
		elseif child.Name == SkinLook.DecorName and (child:IsA("Folder") or child:IsA("Model")) then
			for _, part in child:GetChildren() do
				if not part:IsA("BasePart") then
					table.insert(list, "Decor." .. part.Name .. ": not a part")
				elseif model ~= nil and model:FindFirstChild(part.Name, true) ~= nil then
					table.insert(list, "Decor." .. part.Name .. ": clashes with a part of the model")
				end
			end
		else
			table.insert(list, child.Name .. ": not a part look (Configuration) or the Decor folder")
		end
	end
	return list
end

return table.freeze(SkinLook)

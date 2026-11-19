--!strict
--[[
	AssetVetting — keeps items whose assets fail to load for everyone off the avatars bots wear (private
	helper of AvatarService; 2026-11-06 live audit fix, reference/live_audit_2026-11-06/fixes/bot_avatars).

	Bots wear real users' avatars (AvatarPool: random users and the humans' friends). Some of their items are
	broken for everyone, and Roblox still builds them:
	  * moderated or deleted catalog items (e.g. 113749057944064): CreateHumanoidModelFromDescription skips
	    them, but the server logs "Asset is not approved for the requester";
	  * accessories whose own content is broken. Example: Roblox's "Brown Hair" (62234425) has TextureID
	    81504106, which is a MESH. Every client logs "Request asset was not found" and draws the hair
	    untextured.
	Two layers, both off a bot's spawn path:
	  * VetDescription runs in AvatarPool's background loop, before a look is pooled. It removes catalog items
	    (accessories, classic clothing, face) that are deny-listed, or, with CheckItems, that GetProductInfo
	    cannot find. AvatarConfig keeps CheckItems off: GetProductInfo answers HTTP 400 for valid off-sale
	    items too, and Roblox already leaves moderated items out of a build (only a server log line).
	  * VetTemplate runs in AvatarService's build job, after the template is built. It destroys accessories
	    whose mesh / texture ids are deny-listed, missing, or of the wrong asset type: a texture must be an
	    Image, a mesh a Mesh.
	    With LegacyOnly, only legacy-format content ("http://www.roblox.com/asset/?id=") is looked up: every
	    broken id seen so far is legacy, and modern rbxassetid content went through upload validation.
	    Deny-listed ids are dropped in any format.
	Lookups (MarketplaceService:GetProductInfoAsync):
	  * Each id is looked up once per server (cached). (audit 2026-11-13, Lows: server_meta#52) A "Missing" answer is
	    kept for MissingSeconds only, then the id is asked again (a 400 / invalid answer is not always final).
	  * A token bucket of MaxPerMinute, shared by both layers.
	  * At most MaxPerLook per look, run in parallel and waited for at most Timeout seconds.
	  * A lookup that fails for another reason (throttled, timed out, HTTP 5xx) is "unknown": the item stays
	    (fail open) and the id is asked again next time.
	The lookup and the clock are injectable (deterministic specs, no web calls).

	  AssetVetting.new(options) -> Vetter
	  AssetVetting.itemIds(description) -> { number }      catalog items: accessories, Shirt, Pants, GraphicTShirt, Face
	  AssetVetting.removeItems(description, bad) -> number  removes those ids from the description (in place)
	  AssetVetting.contentOf(accessory) -> { Entry }        the mesh / texture ids of an accessory's handle
	  vetter:Verdict(id, slot) -> boolean?                  cached only: true = broken, false = fine, nil = unknown
	  vetter:Check(entries, lookups) -> { [string]: true }  (yields) broken entries, keyed AssetVetting.key(id, slot)
	  vetter:VetDescription(description) -> number          (yields) catalog items removed
	  vetter:VetTemplate(model) -> number                   (yields) accessories destroyed
	  vetter:GetStats() -> Stats
]]

local MarketplaceService = game:GetService("MarketplaceService")

-- "Item": a catalog item on a description; "Texture" / "Mesh": content of an accessory's handle.
export type Slot = "Item" | "Texture" | "Mesh"
export type Failure = "Missing" | "Unknown"
-- (yields) The asset's AssetTypeId, or nil and why: "Missing" = moderated / deleted (cached), "Unknown" = ask later.
export type Lookup = (id: number) -> (number?, Failure?)

export type Options = {
	DenyIds: { number }?,
	MaxPerMinute: number,
	MaxPerLook: number,
	Timeout: number,
	LegacyOnly: boolean,
	CheckItems: boolean?, -- look catalog items up (default true; deny-listed ones always go)
	CheckContent: boolean?, -- look accessory content up (default true; deny-listed ones always go)
	Lookup: Lookup?,
	Clock: (() -> number)?,
	MissingSeconds: number?, -- (audit 2026-11-13, Lows: server_meta#52) a "Missing" answer expires after this long (nil = never)
}

export type Entry = { Id: number, Slot: Slot, Legacy: boolean }

export type Stats = {
	Lookups: number, -- answered lookups
	Missing: number, -- ids GetProductInfo could not find (moderated / deleted)
	Unknown: number, -- lookups that failed for another reason (not cached)
	Throttled: number, -- ids left unchecked because the budget was spent
	Cached: number, -- ids with a cached answer
	ItemsRemoved: number, -- catalog items removed from pooled descriptions
	AccessoriesDropped: number, -- accessories destroyed in built templates
}

export type Vetter = {
	Verdict: (self: Vetter, id: number, slot: Slot) -> boolean?,
	Check: (self: Vetter, entries: { Entry }, lookups: boolean) -> { [string]: boolean },
	VetDescription: (self: Vetter, description: HumanoidDescription) -> number,
	VetTemplate: (self: Vetter, model: Model) -> number,
	GetStats: (self: Vetter) -> Stats,
}

local AssetVetting = {}

-- AssetTypeIds a slot accepts: textures must be Images; meshes Meshes (or MeshPart assets).
AssetVetting.TextureTypes = table.freeze({ [1] = true })
AssetVetting.MeshTypes = table.freeze({ [4] = true, [40] = true })

local LEGACY_ACCESSORY_PROPERTIES = {
	"HatAccessory",
	"HairAccessory",
	"FaceAccessory",
	"NeckAccessory",
	"ShouldersAccessory",
	"FrontAccessory",
	"BackAccessory",
	"WaistAccessory",
}
AssetVetting.LegacyAccessoryProperties = table.freeze(table.clone(LEGACY_ACCESSORY_PROPERTIES)) -- (audit 2026-11-12, modular) the one list (AvatarPool reads it)
local ITEM_NUMBER_PROPERTIES = { "Shirt", "Pants", "GraphicTShirt", "Face" }
local SURFACE_MAPS = { "ColorMap", "NormalMap", "MetalnessMap", "RoughnessMap" }

function AssetVetting.key(id: number, slot: Slot): string
	return slot .. ":" .. tostring(id)
end

-- The asset id in a content string and whether it is legacy-format ("http://www.roblox.com/asset/?id=").
function AssetVetting.contentId(value: any): (number?, boolean)
	if typeof(value) == "Content" then
		local ok, uri = pcall(function(): any
			return (value :: any).Uri
		end)
		value = if ok then uri else nil
	end
	if type(value) ~= "string" or value == "" then
		return nil, false
	end
	local digits = string.match(value, "rbxassetid://(%d+)") or string.match(value, "[?&][iI][dD]=(%d+)")
	local id = if digits ~= nil then tonumber(digits) else nil
	if id == nil or id <= 0 then
		return nil, false
	end
	return id, string.find(string.lower(value), "roblox.com/asset", 1, true) ~= nil
end

-- The default lookup: GetProductInfoAsync, pcall'd. HTTP 400 / 404 / "invalid" = Missing; anything else Unknown.
function AssetVetting.robloxLookup(id: number): (number?, Failure?)
	local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, Enum.InfoType.Asset) -- (audit 2026-11-13, round 5: server_meta#53)
	if ok and type(info) == "table" then
		local typeId = (info :: any).AssetTypeId
		if type(typeId) == "number" then
			return typeId, nil
		end
		return nil, "Unknown"
	end
	local message = string.lower(tostring(info))
	if
		string.find(message, "http 400", 1, true)
		or string.find(message, "http 404", 1, true)
		or string.find(message, "not found", 1, true)
		or string.find(message, "invalid", 1, true)
	then
		return nil, "Missing"
	end
	return nil, "Unknown"
end

-- Catalog item ids of a description: accessories (list and legacy properties), classic clothing, face.
function AssetVetting.itemIds(description: HumanoidDescription): { number }
	local set: { [number]: boolean } = {}
	local ok, list = pcall(function()
		return description:GetAccessories(true)
	end)
	if ok and type(list) == "table" then
		for _, entry in list do
			local id = if type(entry) == "table" then entry.AssetId else nil
			if type(id) == "number" and id > 0 then
				set[id] = true
			end
		end
	end
	local target = description :: any
	for _, property in LEGACY_ACCESSORY_PROPERTIES do
		local value = target[property]
		if type(value) == "string" then
			for token in string.gmatch(value, "%d+") do
				local id = tonumber(token)
				if id ~= nil and id > 0 then
					set[id] = true
				end
			end
		end
	end
	for _, property in ITEM_NUMBER_PROPERTIES do
		local value = target[property]
		if type(value) == "number" and value > 0 then
			set[value] = true
		end
	end
	local ids: { number } = {}
	for id in set do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

-- Removes the `bad` item ids from the description (in place). Returns how many entries were removed.
function AssetVetting.removeItems(description: HumanoidDescription, bad: { [number]: boolean }): number
	if next(bad) == nil then
		return 0
	end
	local removed = 0
	-- the accessory list (layered items; newer descriptions keep some rigid ones there too)
	local ok, list = pcall(function()
		return description:GetAccessories(false)
	end)
	if ok and type(list) == "table" then
		local kept = {}
		local changed = false
		for _, entry in list do
			local id = if type(entry) == "table" then entry.AssetId else nil
			if type(id) == "number" and bad[id] then
				removed += 1
				changed = true
			else
				table.insert(kept, entry)
			end
		end
		if changed then
			pcall(function()
				description:SetAccessories(kept, false)
			end)
		end
	end
	local target = description :: any
	for _, property in LEGACY_ACCESSORY_PROPERTIES do
		local value = target[property]
		if type(value) == "string" and value ~= "" then
			local kept: { string } = {}
			local changed = false
			for token in string.gmatch(value, "[^,]+") do
				local id = tonumber((string.gsub(token, "%s", "")))
				if id ~= nil and bad[id] then
					removed += 1
					changed = true
				else
					table.insert(kept, token)
				end
			end
			if changed then
				target[property] = table.concat(kept, ",")
			end
		end
	end
	for _, property in ITEM_NUMBER_PROPERTIES do
		local value = target[property]
		if type(value) == "number" and bad[value] then
			target[property] = 0
			removed += 1
		end
	end
	return removed
end

-- The mesh and texture ids of an accessory's handle (MeshPart, SpecialMesh, SurfaceAppearance, decals).
function AssetVetting.contentOf(accessory: Instance): { Entry }
	local entries: { Entry } = {}
	local handle = accessory:FindFirstChild("Handle")
	if handle == nil then
		return entries
	end
	local function add(object: Instance, property: string, slot: Slot)
		local ok, value = pcall(function(): any
			return (object :: any)[property]
		end)
		if ok then
			local id, legacy = AssetVetting.contentId(value)
			if id ~= nil then
				table.insert(entries, { Id = id, Slot = slot, Legacy = legacy })
			end
		end
	end
	local objects: { Instance } = { handle }
	for _, descendant in handle:GetDescendants() do
		table.insert(objects, descendant)
	end
	for _, object in objects do
		if object:IsA("MeshPart") then
			add(object, "MeshId", "Mesh")
			add(object, "TextureID", "Texture")
		elseif object:IsA("SpecialMesh") then
			add(object, "MeshId", "Mesh")
			add(object, "TextureId", "Texture")
		elseif object:IsA("SurfaceAppearance") then
			for _, map in SURFACE_MAPS do
				add(object, map, "Texture")
			end
		elseif object:IsA("Decal") then -- Decal and Texture
			add(object, "Texture", "Texture")
		end
	end
	return entries
end

function AssetVetting.new(options: Options): Vetter
	assert(type(options) == "table", "AssetVetting.new: options required")
	local lookup: Lookup = options.Lookup or AssetVetting.robloxLookup
	local clock: () -> number = options.Clock or os.clock
	local checkItems = options.CheckItems ~= false
	local checkContent = options.CheckContent ~= false
	local deny: { [number]: boolean } = {}
	for _, id in options.DenyIds or {} do
		deny[id] = true
	end
	local cache: { [number]: number | false } = {} -- id -> AssetTypeId, false = missing
	local missingAt: { [number]: number } = {} -- (audit 2026-11-13, Lows: server_meta#52) id -> clock() of its "Missing" answer
	local pending: { [number]: boolean } = {}
	local tokens = options.MaxPerMinute
	local refilledAt = clock()
	local stats = { Lookups = 0, Missing = 0, Unknown = 0, Throttled = 0, Cached = 0, ItemsRemoved = 0, AccessoriesDropped = 0 }

	local function takeToken(): boolean
		local now = clock()
		tokens = math.min(options.MaxPerMinute, tokens + math.max(0, now - refilledAt) * options.MaxPerMinute / 60)
		refilledAt = now
		if tokens >= 1 then
			tokens -= 1
			return true
		end
		return false
	end

	local vetter = {} :: Vetter

	function vetter.Verdict(_self: Vetter, id: number, slot: Slot): boolean?
		if deny[id] then
			return true
		end
		local known = cache[id]
		if known == nil then
			return nil
		elseif known == false then
			-- (audit 2026-11-13, Lows: server_meta#52) a "Missing" answer (HTTP 400 / invalid included) expires after
			-- MissingSeconds: the id is unknown again, so Check asks for it again
			local expiry = options.MissingSeconds
			if expiry ~= nil and clock() - (missingAt[id] or 0) >= expiry then
				cache[id] = nil
				missingAt[id] = nil
				stats.Cached -= 1
				return nil
			end
			return true
		end
		local typeId = known :: number
		if slot == "Texture" then
			return AssetVetting.TextureTypes[typeId] ~= true
		elseif slot == "Mesh" then
			return AssetVetting.MeshTypes[typeId] ~= true
		end
		return false
	end

	function vetter.Check(self: Vetter, entries: { Entry }, lookups: boolean): { [string]: boolean }
		local bad: { [string]: boolean } = {}
		local ask: { number } = {}
		local asking: { [number]: boolean } = {}
		for _, entry in entries do
			local verdict = self:Verdict(entry.Id, entry.Slot)
			if verdict == true then
				bad[AssetVetting.key(entry.Id, entry.Slot)] = true
			elseif
				verdict == nil
				and lookups
				and (entry.Slot == "Item" or entry.Legacy or not options.LegacyOnly)
				and not asking[entry.Id]
				and not pending[entry.Id]
			then
				if #ask < options.MaxPerLook and takeToken() then
					asking[entry.Id] = true
					table.insert(ask, entry.Id)
				else
					stats.Throttled += 1
				end
			end
		end
		if #ask == 0 then
			return bad
		end
		local remaining = #ask
		for _, id in ask do
			pending[id] = true
			task.spawn(function()
				local ok, typeId, failure = pcall(lookup, id)
				pending[id] = nil
				if ok and type(typeId) == "number" then
					cache[id] = typeId
					stats.Lookups += 1
					stats.Cached += 1
				elseif ok and failure == "Missing" then
					cache[id] = false
					missingAt[id] = clock() -- (audit 2026-11-13, Lows: server_meta#52) expires after MissingSeconds
					stats.Lookups += 1
					stats.Missing += 1
					stats.Cached += 1
				else
					stats.Unknown += 1
				end
				remaining -= 1
			end)
		end
		local deadline = os.clock() + options.Timeout
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.05)
		end
		for _, entry in entries do
			if self:Verdict(entry.Id, entry.Slot) == true then
				bad[AssetVetting.key(entry.Id, entry.Slot)] = true
			end
		end
		return bad
	end

	function vetter.VetDescription(self: Vetter, description: HumanoidDescription): number
		local entries: { Entry } = {}
		for _, id in AssetVetting.itemIds(description) do
			table.insert(entries, { Id = id, Slot = "Item", Legacy = false })
		end
		if #entries == 0 then
			return 0
		end
		local flagged = self:Check(entries, checkItems)
		local bad: { [number]: boolean } = {}
		for _, entry in entries do
			if flagged[AssetVetting.key(entry.Id, "Item")] then
				bad[entry.Id] = true
			end
		end
		local removed = AssetVetting.removeItems(description, bad)
		stats.ItemsRemoved += removed
		return removed
	end

	function vetter.VetTemplate(self: Vetter, model: Model): number
		local found: { { Accessory: Instance, Entries: { Entry } } } = {}
		local all: { Entry } = {}
		for _, child in model:GetChildren() do
			if child:IsA("Accessory") then
				local entries = AssetVetting.contentOf(child)
				table.insert(found, { Accessory = child, Entries = entries })
				for _, entry in entries do
					table.insert(all, entry)
				end
			end
		end
		if #all == 0 then
			return 0
		end
		local flagged = self:Check(all, checkContent)
		local dropped = 0
		for _, item in found do
			for _, entry in item.Entries do
				if flagged[AssetVetting.key(entry.Id, entry.Slot)] then
					if item.Accessory.Parent ~= nil then
						item.Accessory:Destroy()
						dropped += 1
					end
					break
				end
			end
		end
		stats.AccessoriesDropped += dropped
		return dropped
	end

	function vetter.GetStats(_self: Vetter): Stats
		return {
			Lookups = stats.Lookups,
			Missing = stats.Missing,
			Unknown = stats.Unknown,
			Throttled = stats.Throttled,
			Cached = stats.Cached,
			ItemsRemoved = stats.ItemsRemoved,
			AccessoriesDropped = stats.AccessoriesDropped,
		}
	end

	return vetter
end

return table.freeze(AssetVetting)

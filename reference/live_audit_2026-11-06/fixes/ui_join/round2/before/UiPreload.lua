--!strict
--[[
	UiPreload — warms the content cache for the game's UI so nothing pops in the first time it shows during a match
	(2026-10-10, user request: "Fix this UI's need to be preloaded in the during the gameplay"). Before it, only sounds
	(AudioController), the lobby showroom and the shot VFX preloaded; every HUD / death-screen picture and every
	avatar headshot was fetched the first time it was drawn, mid-match.

	What it loads (UiScreens starts it once the designer screens are bound):
	  * Screens: every picture (Image / HoverImage / PressedImage, decals, textures) in the bound designer screens,
	    including the parts that stay hidden until their moment: the death screen and its goo border, the kill banner
	    and call-outs, the respawn wipes, the enemy health bars, the results / judging screens...
	  * Models: the gun models the HUD draws (WeaponIcon sketches in the weapon bar, kill feed, loadouts): their
	    meshes and textures.
	  * Records: the avatar headshot (UiPreload.headshot: the same rbxthumb url the kill bar, the death screen and the
	    map build) of every combatant record's AvatarUserId (else UserId), as records appear or change.
	Everything runs in a background thread, BatchSize items at a time with a frame between batches (never blocks a
	frame), and each id is loaded once (a failed one is tried once more RetryDelay later). Pictures and meshes are preloaded through the INSTANCE that holds them (the
	first one per id): ContentProvider can't tell an image from a bare "rbxassetid://" string and reports it as a
	Failure (measured in a playtest: 248 of 266); the headshot urls (rbxthumb) load as strings.

	  UiPreload.collect(roots) -> { string }        content ids under the roots (pure: deduped, no "" / rbxasset://)
	  UiPreload.targets(roots) -> { Instance }      the first instance holding each of those ids (what gets preloaded)
	  UiPreload.headshot(userId) -> string?          the HUD's headshot url (nil for a missing / non-positive id)
	  UiPreload.Start(options) -> Handle             options { Screens: { Instance }?, Models: Instance?,
	                                                 Records: Instance?, Preload: ((items, report) -> ())? (specs),
	                                                 Log: ((message) -> ())? (specs) }
	  handle:Inspect() -> { Queued, Loaded, Failed, Retried, Pending, Headshots, Done, FailedIds }   handle:Push(ids)
	  handle:Stop()
	(2026-11-06, live audit S3: reference/live_audit_2026-11-06/fixes/ui_join) The failures are named: Inspect's
	FailedIds lists the distinct content ids behind Failed (the first FailedKeep, in order), and each time the queue
	drains with new failure reports one line is logged, next to UiScreens' "preloaded ... (N failed)":
	  [UiPreload] failed ids (N failure report(s) so far): <id> x<reports>[ loaded on retry][ @ <holder's path>], ...
	Logging only: what loads, and when, is unchanged.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log) -- (2026-11-06) the failed ids' line

local UiPreload = {}

UiPreload.BatchSize = 40
UiPreload.RetryDelay = 5 -- s after the queue drains before the failed ones are tried once more (a slow boot's timeouts)
UiPreload.HeadshotFormat = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"
UiPreload.FailedKeep = 20 -- (2026-11-06) distinct failed ids kept for Inspect and the log line

local log = Log.new("UiPreload")

-- the content properties read per class (a property the client may not read is skipped)
local CONTENT_PROPERTIES: { [string]: { string } } = {
	ImageLabel = { "Image" },
	ImageButton = { "Image", "HoverImage", "PressedImage" },
	Decal = { "Texture" },
	Texture = { "Texture" },
	MeshPart = { "MeshId", "TextureID" },
	SpecialMesh = { "MeshId", "TextureId" },
	SurfaceAppearance = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" },
}

export type Options = {
	Screens: { Instance }?,
	Models: Instance?,
	Records: Instance?, -- ReplicatedStorage.Combatants: one child per combatant with AvatarUserId / UserId attributes
	-- default ContentProvider:PreloadAsync; items are Instances (pictures, meshes) or strings (headshots); report is
	-- called once per content id loaded or failed
	Preload: ((items: { any }, report: (id: string, ok: boolean) -> ()) -> ())?,
	-- (2026-11-06) default: the "UiPreload" Log at Info; called with the failed ids' line (specs capture it)
	Log: ((message: string) -> ())?,
}

export type Inspection = {
	Queued: number,
	Loaded: number,
	Failed: number, -- failure reports (an id retried and then loaded counts here once and in Loaded)
	Retried: number,
	Pending: number,
	Headshots: number,
	Done: boolean,
	FailedIds: { string }, -- (2026-11-06) the distinct content ids behind Failed (the first FailedKeep), in order
}

export type Handle = {
	Inspect: (self: Handle) -> Inspection,
	Push: (self: Handle, ids: { string }) -> (),
	Stop: (self: Handle) -> (),
}

local function usable(id: any): boolean
	return type(id) == "string" and id ~= "" and string.sub(id, 1, 11) ~= "rbxasset://"
end

local function readContent(object: Instance, property: string): any
	local ok, value = pcall(function(): any
		return (object :: any)[property]
	end)
	if not ok then
		return nil
	end
	if typeof(value) == "Content" then
		-- the newer Content type: its Uri (nil for an object reference)
		local uriOk, uri = pcall(function(): any
			return (value :: any).Uri
		end)
		return if uriOk then uri else nil
	end
	return value
end

-- Walks the roots (themselves included) in tree order: each instance holding a content id not seen before.
local function walk(roots: { Instance }, found: (object: Instance, ids: { string }) -> ())
	local seen: { [string]: boolean } = {}
	local function visit(object: Instance)
		local properties = CONTENT_PROPERTIES[object.ClassName]
		if properties == nil then
			return
		end
		local fresh: { string } = {}
		for _, property in properties do
			local id = readContent(object, property)
			if usable(id) and not seen[id] then
				seen[id] = true
				table.insert(fresh, id)
			end
		end
		if #fresh > 0 then
			found(object, fresh)
		end
	end
	for _, root in roots do
		visit(root)
		for _, object in root:GetDescendants() do
			visit(object)
		end
	end
end

-- Every content id under the roots (the roots themselves included), once each, in tree order.
function UiPreload.collect(roots: { Instance }): { string }
	local ids: { string } = {}
	walk(roots, function(_object: Instance, fresh: { string })
		for _, id in fresh do
			table.insert(ids, id)
		end
	end)
	return ids
end

-- The first instance holding each content id under the roots: what gets preloaded (an image's type comes from it).
function UiPreload.targets(roots: { Instance }): { Instance }
	local list: { Instance } = {}
	walk(roots, function(object: Instance)
		table.insert(list, object)
	end)
	return list
end

-- The headshot url the HUD uses for a user id (the kill bar, the death screen, the map): nil without a usable id.
function UiPreload.headshot(userId: any): string?
	if type(userId) ~= "number" or userId ~= userId or userId <= 0 or userId == math.huge then
		return nil
	end
	return string.format(UiPreload.HeadshotFormat, math.floor(userId))
end

local function defaultPreload(items: { any }, report: (id: string, ok: boolean) -> ())
	ContentProvider:PreloadAsync(items, function(contentId: string, status: Enum.AssetFetchStatus)
		report(contentId, status == Enum.AssetFetchStatus.Success)
	end)
end

function UiPreload.Start(options: Options): Handle
	local preload = options.Preload or defaultPreload
	local emit = options.Log or function(message: string)
		log:Info(message)
	end
	local stats = { Queued = 0, Loaded = 0, Failed = 0, Retried = 0, Headshots = 0 }
	local seen: { [string]: boolean } = {}
	local holders: { [string]: any } = {} -- id -> the item that loads it (its instance, or the url itself)
	local retried: { [any]: boolean } = {} -- items (an Instance or a url) already tried once more
	local retry: { any } = {}
	local queue: { any } = {} -- Instances (pictures, meshes) and strings (headshots)
	local running = false
	local stopped = false
	local collecting = true
	local connections: { RBXScriptConnection } = {}
	-- (2026-11-06, live audit S3) the failed ids: Inspect's FailedIds and the log line
	local failedIds: { string } = {} -- distinct, in order, the first FailedKeep
	local failures: { [string]: number } = {} -- failure reports per id
	local recovered: { [string]: boolean } = {} -- failed, then loaded (the retry)
	local loggedFailures: { [string]: number } = {} -- the reports per id the last line named
	local loggedTotal = 0

	local function noteFailure(id: string)
		if failures[id] == nil and #failedIds < UiPreload.FailedKeep then
			table.insert(failedIds, id)
		end
		failures[id] = (failures[id] or 0) + 1
	end

	-- the id an item loads (a whole failed batch reports none): a url itself, else its first usable content id
	local function idOf(item: any): string
		if type(item) == "string" then
			return item
		end
		if typeof(item) == "Instance" then
			for _, property in CONTENT_PROPERTIES[item.ClassName] or {} do
				local id = readContent(item, property)
				if usable(id) then
					return id
				end
			end
			return item:GetFullName()
		end
		return tostring(item)
	end

	-- one line naming the ids with failure reports since the last line (each drain of the queue)
	local function logFailures()
		if stats.Failed <= loggedTotal then
			return
		end
		local parts: { string } = {}
		for _, id in failedIds do
			local count = failures[id] or 0
			if count ~= (loggedFailures[id] or 0) then
				loggedFailures[id] = count
				local holder = holders[id]
				local from = if typeof(holder) == "Instance" then " @ " .. (holder :: Instance):GetFullName() else ""
				table.insert(parts, string.format("%s x%d%s%s", id, count, if recovered[id] then " loaded on retry" else "", from))
			end
		end
		local more = 0
		for id in failures do
			if table.find(failedIds, id) == nil then
				more += 1
			end
		end
		if more > 0 then
			table.insert(parts, string.format("+%d more id(s)", more))
		end
		loggedTotal = stats.Failed
		pcall(emit, string.format("failed ids (%d failure report(s) so far): %s", stats.Failed, table.concat(parts, ", ")))
	end

	local function pump()
		if running or stopped then
			return
		end
		running = true
		task.spawn(function()
			while #queue > 0 and not stopped do
				local batch: { any } = {}
				for _ = 1, math.min(UiPreload.BatchSize, #queue) do
					table.insert(batch, table.remove(queue, 1))
				end
				local reports = 0
				local ok = pcall(preload, batch, function(id: string, loaded: boolean)
					reports += 1
					if loaded then
						stats.Loaded += 1
						if failures[id] ~= nil then
							recovered[id] = true
						end
					else
						stats.Failed += 1
						noteFailure(id)
						-- once more later (the item that loads it)
						local item = holders[id]
						if item ~= nil and not retried[item] then
							retried[item] = true
							table.insert(retry, item)
						end
					end
				end)
				if not ok and reports == 0 then
					stats.Failed += #batch -- the whole batch failed: once more later
					for _, item in batch do
						noteFailure(idOf(item))
						if not retried[item] then
							retried[item] = true
							table.insert(retry, item)
						end
					end
				end
				task.wait()
				if #queue == 0 and #retry > 0 and not stopped then
					task.wait(UiPreload.RetryDelay)
					stats.Retried += #retry
					for _, item in retry do
						table.insert(queue, item)
					end
					table.clear(retry)
				end
			end
			running = false
			logFailures()
		end)
	end

	local self = {} :: Handle

	function self.Push(_self: Handle, ids: { string })
		if stopped then
			return
		end
		for _, id in ids do
			if usable(id) and not seen[id] then
				seen[id] = true
				holders[id] = id
				stats.Queued += 1
				table.insert(queue, id)
			end
		end
		pump()
	end

	-- the screens' and the models' holders: preloaded as instances (their ids marked seen)
	local function pushTargets(list: { Instance })
		if stopped then
			return
		end
		for _, object in list do
			local fresh = false
			for _, property in CONTENT_PROPERTIES[object.ClassName] or {} do
				local id = readContent(object, property)
				if usable(id) and not seen[id] then
					seen[id] = true
					holders[id] = object
					fresh = true
				end
			end
			if fresh then
				stats.Queued += 1
				table.insert(queue, object)
			end
		end
		pump()
	end

	-- the combatants' headshots, as their records appear or change
	local records = options.Records
	if records ~= nil then
		local function headshotOf(record: Instance)
			local id = record:GetAttribute("AvatarUserId")
			if type(id) ~= "number" or id <= 0 then
				id = record:GetAttribute("UserId")
			end
			local url = UiPreload.headshot(id)
			if url ~= nil and not seen[url] then
				stats.Headshots += 1
				self:Push({ url })
			end
		end
		local function watch(record: Instance)
			headshotOf(record)
			table.insert(connections, record:GetAttributeChangedSignal("AvatarUserId"):Connect(function()
				headshotOf(record)
			end))
			table.insert(connections, record:GetAttributeChangedSignal("UserId"):Connect(function()
				headshotOf(record)
			end))
		end
		for _, record in records:GetChildren() do
			watch(record)
		end
		table.insert(connections, records.ChildAdded:Connect(watch))
	end

	-- the screens' and the models' art (collected in its own thread: big trees)
	task.spawn(function()
		local roots: { Instance } = {}
		for _, screen in options.Screens or {} do
			table.insert(roots, screen)
		end
		if options.Models ~= nil then
			table.insert(roots, options.Models :: Instance)
		end
		local ok, list = pcall(UiPreload.targets, roots)
		collecting = false
		if ok then
			pushTargets(list)
		end
	end)

	function self.Inspect(_self: Handle): Inspection
		return {
			Queued = stats.Queued,
			Loaded = stats.Loaded,
			Failed = stats.Failed,
			Retried = stats.Retried,
			Pending = #queue + #retry,
			Headshots = stats.Headshots,
			Done = not collecting and not running and #queue == 0 and #retry == 0,
			FailedIds = table.clone(failedIds),
		}
	end

	function self.Stop(_self: Handle)
		stopped = true
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		table.clear(queue)
		table.clear(retry)
	end

	return self
end

return UiPreload

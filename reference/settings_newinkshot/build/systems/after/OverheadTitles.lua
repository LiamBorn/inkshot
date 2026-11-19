--!strict
--[[
	TitleController.OverheadTitles — titles above heads in a match (titles build, helper B2, 2026-10-12;
	reference/titles/build/CONTRACT.md §5, PLAN.md §4.2 / §4.3 / §3b.2).

	One pooled BillboardGui (TitleMount.overhead) per combatant whose record (ReplicatedStorage.Combatants.<id>) has a
	TitleId: adorned to the puppet's HeadTop attachment, SquidTop in squid form, through
	CharacterVisualController:GetAttachment (options.Attachment, EnemyBars' lookup).
	Nobody else gets a name (D3). Hidden (billboard off, not stepped):
	  * the viewer's own character ("Self");
	  * a splatted one (record Alive ~= true: "Splatted"); the equip intro plays again when they respawn;
	  * an enemy swimming hidden in its ink (EnemyBars' / NameTags' rule: CharacterState.GetInfo(State).Submerged on
	    another team, or with no viewer team: "Submerged"); a teammate swimming keeps it, on SquidTop;
	  * no puppet anchor ("NoPuppet": not streamed in, or the match-end show's SetLiveHidden, when GetAttachment
	    gives nil);
	  * while the lobby view is up (options.Suppressed: the pedestal shows your own title, "Lobby");
	  * (2026-11-18, NewInkShot Settings) while the player's SHOW NAMETAGS is off (options.Unnamed: "Nametags").
	LOD (OverheadTitles.assignLod, pure): Full = the nearest FullStandard (6) Standard / FullShowcase (3) Showcase
	on-screen titles within FullRange (60) studs (+ Hysteresis to stay Full); Lite = the other on-screen ones within
	LiteRange (120); Off = the rest. Graphics quality 1-3 (options.Quality: the saved Roblox level) turns Full into
	Lite. Only Full kid-form titles get the 3-D Rig anchors (SetWorld): never in squid form.
	Who shows and where is worked out Rate (10) times a second; each shown title draws at <= 30 Hz (TitleMount).

		OverheadTitles.new(options) -> OverheadTitles
		:Refresh()   one pass now        :Step(dt)   the pass when due, then every shown title's render
		:Hide()      everything off      :Inspect()  :Destroy()
		OverheadTitles.assignLod(list, low) -> { Lod }   (pure)
	Nothing yields; requiring has no side effects.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local TitleMount = require(script.Parent.TitleMount)

type Handle = TitleMount.Handle
export type Lod = TitleMount.Lod

export type Options = {
	Records: Instance?, -- ReplicatedStorage.Combatants (looked up at each pass when nil)
	PaintOwners: Instance?, -- ReplicatedStorage.PaintOwners (ink colours; looked up when nil)
	Attachment: ((combatantId: number, name: string) -> Attachment?)?, -- the puppet lookup
	Root: ((combatantId: number) -> BasePart?)?, -- the body for Rig hooks (Full only)
	Camera: (() -> any)?, -- Workspace.CurrentCamera (specs: a fake with CFrame / ViewportSize / WorldToViewportPoint)
	ViewerId: (() -> number?)?, -- the local player's CombatantId
	Parent: (() -> Instance?)?, -- where the billboards go
	Render: (() -> any)?, -- the TitleRender module (nil: not there yet)
	IsTitle: ((id: any) -> boolean)?,
	SizeClass: ((id: string) -> string?)?,
	Quality: (() -> number?)?, -- the saved graphics level 1..10 (nil: Automatic)
	Suppressed: (() -> boolean)?, -- the lobby view is up
	Unnamed: (() -> boolean)?, -- (2026-11-18, NewInkShot Settings) SHOW NAMETAGS is off: no titles over heads
	Attribute: string?, -- the record attribute (Keys.CombatantAttributes.TitleId)
}

export type LodInput = { Distance: number, OnScreen: boolean, Showcase: boolean, Previous: Lod }

type Entry = {
	Id: number,
	TitleId: string,
	Name: string,
	Ink: Color3?,
	Handle: Handle?,
	Alive: boolean,
	Pending: boolean, -- the equip intro plays when it next shows
	Anchor: Attachment?,
	Squid: boolean,
	Showcase: boolean,
	Distance: number,
	OnScreen: boolean,
	Lod: Lod,
	Reason: string,
	Declined: boolean?, -- (2026-11-12, audit client_ui_meta#20) the renderer declined this look: not built again until it changes
}

local OverheadTitles = {}
OverheadTitles.__index = OverheadTitles

OverheadTitles.Rate = 10 -- passes per second
OverheadTitles.FullRange = 60
OverheadTitles.LiteRange = 120
OverheadTitles.Hysteresis = 4 -- studs a Full title may drift past FullRange before it drops to Lite
OverheadTitles.FullStandard = 6
OverheadTitles.FullShowcase = 3
OverheadTitles.LowQuality = 3 -- saved graphics levels 1..this: Full becomes Lite (D8)
OverheadTitles.ScreenMargin = 0.12 -- of the viewport height: a title just past the edge still counts as on screen

local ATTR = Keys.CombatantAttributes
local COMBATANT_ID = Keys.PlayerAttributes.CombatantId

type Fields = {
	_options: Options,
	_attribute: string,
	_entries: { [number]: Entry },
	_shells: { BillboardGui },
	_elapsed: number,
	_warned: boolean,
	_destroyed: boolean,
}

export type OverheadTitles = typeof(setmetatable({} :: Fields, OverheadTitles))

local function attribute(instance: Instance?, name: string): any
	if instance == nil then
		return nil
	end
	local ok, value = pcall(instance.GetAttribute, instance, name)
	return if ok then value else nil
end

function OverheadTitles.new(options: Options?): OverheadTitles
	local opts: Options = options or {}
	local fields: Fields = {
		_options = opts,
		_attribute = opts.Attribute or "TitleId",
		_entries = {},
		_shells = {},
		_elapsed = math.huge,
		_warned = false,
		_destroyed = false,
	}
	return setmetatable(fields, OverheadTitles)
end

--[[
	Pure: each title's LOD, nearest first. Full needs to be on screen within FullRange (FullRange + Hysteresis when it
	was Full) and a free Full slot of its size class; Lite = on screen within LiteRange; Off = the rest. `low`: no Full.
]]
function OverheadTitles.assignLod(list: { LodInput }, low: boolean): { Lod }
	local order: { number } = {}
	for index in list do
		table.insert(order, index)
	end
	table.sort(order, function(a: number, b: number): boolean
		local da, db = list[a].Distance, list[b].Distance
		if da ~= db then
			return da < db
		end
		return a < b
	end)
	local standard, showcase = 0, 0
	local result: { Lod } = table.create(#list, "Off" :: Lod)
	for _, index in order do
		local item = list[index]
		local lod: Lod = "Off"
		if item.OnScreen and item.Distance <= OverheadTitles.LiteRange then
			local reach = OverheadTitles.FullRange + (if item.Previous == "Full" then OverheadTitles.Hysteresis else 0)
			local full = item.Distance <= reach
			if full then
				if item.Showcase then
					full = showcase < OverheadTitles.FullShowcase
					if full then
						showcase += 1
					end
				else
					full = standard < OverheadTitles.FullStandard
					if full then
						standard += 1
					end
				end
			end
			lod = if full and not low then "Full" else "Lite"
		end
		result[index] = lod
	end
	return result
end

local function recordId(record: Instance): number?
	local id = attribute(record, ATTR.Id)
	if type(id) ~= "number" then
		id = tonumber(record.Name)
	end
	return if type(id) == "number" then id else nil
end

function OverheadTitles._records(self: OverheadTitles): Instance?
	return self._options.Records or ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
end

function OverheadTitles._ink(self: OverheadTitles, record: Instance): Color3?
	local owners = self._options.PaintOwners or ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local owner = attribute(record, ATTR.PaintOwnerId)
	if owners ~= nil and type(owner) == "number" then
		local value = owners:FindFirstChild(tostring(owner))
		if value ~= nil and value:IsA("Color3Value") then
			return value.Value
		end
	end
	return nil
end

function OverheadTitles._viewerId(self: OverheadTitles): number?
	local getter = self._options.ViewerId
	if getter ~= nil then
		return getter()
	end
	local id = attribute(Players.LocalPlayer, COMBATANT_ID)
	return if type(id) == "number" then id else nil
end

function OverheadTitles._isTitle(self: OverheadTitles, id: any): boolean
	local check = self._options.IsTitle
	if check ~= nil then
		return check(id)
	end
	return type(id) == "string" and id ~= ""
end

function OverheadTitles._release(self: OverheadTitles, entry: Entry)
	local handle = entry.Handle
	entry.Handle = nil
	if handle ~= nil then
		local shell = handle:Release()
		if shell ~= nil then
			table.insert(self._shells, shell)
		end
	end
end

-- The entry for `id`, its handle (re)built when the look changed or its billboard went away.
function OverheadTitles._entry(self: OverheadTitles, id: number, titleId: string, name: string, ink: Color3?): Entry
	local entry = self._entries[id]
	if entry ~= nil and (entry.TitleId ~= titleId or entry.Name ~= name or entry.Ink ~= ink) then
		self:_release(entry)
		entry.TitleId = titleId
		entry.Name = name
		entry.Ink = ink
		entry.Pending = true
		entry.Declined = nil -- (audit client_ui_meta#20) a new look is tried again
	end
	if entry == nil then
		local made: Entry = {
			Id = id,
			TitleId = titleId,
			Name = name,
			Ink = ink,
			Handle = nil,
			Alive = false,
			Pending = true,
			Anchor = nil,
			Squid = false,
			Showcase = false,
			Distance = math.huge,
			OnScreen = false,
			Lod = "Off",
			Reason = "",
		}
		self._entries[id] = made
		entry = made
	end
	local found = entry :: Entry
	local handle = found.Handle
	if handle ~= nil and (handle.Destroyed or handle.Root.Parent == nil) then
		handle:Destroy() -- its billboard went with a cleared PlayerGui
		found.Handle = nil
	end
	if found.Handle == nil and found.Declined ~= true then
		local getRender = self._options.Render
		local Render = if getRender ~= nil then getRender() else nil
		if Render ~= nil then
			local sizeOf = self._options.SizeClass
			local class = if sizeOf ~= nil then sizeOf(titleId) else nil
			found.Showcase = class == "Showcase"
			local getParent = self._options.Parent
			local parent = if getParent ~= nil then getParent() else nil
			local shell = table.remove(self._shells)
			local made = TitleMount.overhead(Render, parent, titleId, name, ink, class, shell)
			if made ~= nil then
				made.Root.Name = "Title" .. id
				found.Handle = made
				found.Pending = true
			else
				found.Declined = true -- (audit client_ui_meta#20)
				if shell ~= nil and shell.Parent ~= nil then
					table.insert(self._shells, shell)
				end
			end
		end
	end
	return found
end

-- The anchor: SquidTop in squid form (HeadTop when it has none), else HeadTop.
local function anchorOf(attach: (number, string) -> Attachment?, id: number, squid: boolean): Attachment?
	local ok, found = pcall(function(): Attachment?
		return (if squid then attach(id, "SquidTop") else nil) or attach(id, "HeadTop")
	end)
	return if ok then found else nil
end

function OverheadTitles.Refresh(self: OverheadTitles)
	if self._destroyed then
		return
	end
	local options = self._options
	local records = self:_records()
	local attach = options.Attachment
	local getCamera = options.Camera
	local camera: any = if getCamera ~= nil then getCamera() else Workspace.CurrentCamera
	local eye: Vector3? = if camera ~= nil then camera.CFrame.Position else nil
	local viewport: Vector2 = if camera ~= nil then camera.ViewportSize else Vector2.zero
	local suppressed = options.Suppressed ~= nil and options.Suppressed() == true
	local unnamed = options.Unnamed ~= nil and options.Unnamed() == true -- (2026-11-18) SHOW NAMETAGS off
	local viewerId = self:_viewerId()
	local viewerTeam = 0
	if records ~= nil and viewerId ~= nil then
		local own = records:FindFirstChild(tostring(viewerId))
		local team = attribute(own, ATTR.TeamId)
		viewerTeam = if type(team) == "number" then team else 0
	end
	local seen: { [number]: boolean } = {}
	local shown: { Entry } = {}
	if records ~= nil then
		for _, record in records:GetChildren() do
			local id = recordId(record)
			if id == nil then
				continue
			end
			local titleId = attribute(record, self._attribute)
			if not self:_isTitle(titleId) then
				continue
			end
			seen[id] = true
			local display = attribute(record, ATTR.DisplayName)
			local name = if type(display) == "string" and display ~= "" then display else record.Name
			local entry = self:_entry(id, titleId :: string, name, self:_ink(record))
			local alive = attribute(record, ATTR.Alive) == true
			if alive and not entry.Alive then
				entry.Pending = true -- (re)spawned: the intro again
			end
			entry.Alive = alive
			entry.Anchor = nil
			entry.Squid = false
			entry.OnScreen = false
			entry.Distance = math.huge
			local reason = "Shown"
			if suppressed then
				reason = "Lobby"
			elseif unnamed then
				reason = "Nametags" -- (2026-11-18, NewInkShot Settings) SHOW NAMETAGS off
			elseif id == viewerId then
				reason = "Self"
			elseif not alive then
				reason = "Splatted"
			else
				local ok, info = pcall(CharacterState.GetInfo, attribute(record, ATTR.State))
				local squid = ok and info ~= nil and info.Form == "Squid"
				entry.Squid = squid
				local team = attribute(record, ATTR.TeamId)
				if ok and info ~= nil and info.Submerged and (viewerTeam == 0 or team ~= viewerTeam) then
					reason = "Submerged" -- an enemy swimming hidden in its ink
				elseif attach == nil then
					reason = "NoPuppet"
				else
					local anchor = anchorOf(attach, id, squid)
					if anchor == nil then
						reason = "NoPuppet"
					else
						entry.Anchor = anchor
					end
				end
			end
			local anchor = entry.Anchor
			if anchor ~= nil then
				local position = anchor.WorldPosition + Vector3.new(0, TitleMount.Lift, 0)
				if eye ~= nil then
					entry.Distance = (position - eye).Magnitude
					local point: Vector3 = camera:WorldToViewportPoint(position)
					local margin = viewport.Y * OverheadTitles.ScreenMargin
					entry.OnScreen = point.Z > 0
						and point.X >= -margin
						and point.X <= viewport.X + margin
						and point.Y >= -margin
						and point.Y <= viewport.Y + margin
					if not entry.OnScreen then
						reason = "OffScreen"
					elseif entry.Distance > OverheadTitles.LiteRange then
						reason = "Far"
					end
				else
					entry.Distance = 0
					entry.OnScreen = true
				end
			end
			entry.Reason = reason
			table.insert(shown, entry)
		end
	end
	for id, entry in self._entries do
		if not seen[id] then
			self:_release(entry)
			self._entries[id] = nil
		end
	end
	local inputs: { LodInput } = {}
	for index, entry in shown do
		inputs[index] = { Distance = entry.Distance, OnScreen = entry.OnScreen, Showcase = entry.Showcase, Previous = entry.Lod }
	end
	local level = if options.Quality ~= nil then options.Quality() else nil
	local low = type(level) == "number" and level >= 1 and level <= OverheadTitles.LowQuality
	local lods = OverheadTitles.assignLod(inputs, low)
	local getRoot = options.Root
	for index, entry in shown do
		local lod = lods[index]
		entry.Lod = lod
		local handle = entry.Handle
		if handle == nil then
			continue
		end
		if lod == "Off" then
			handle:SetShown(false)
			handle:SetWorld(nil)
			continue
		end
		handle:SetAdornee(entry.Anchor)
		handle:SetLod(lod)
		if entry.Pending then
			entry.Pending = false
			handle:Restart()
		end
		handle:SetShown(true)
		if lod == "Full" and not entry.Squid then
			local root: BasePart? = nil
			if getRoot ~= nil then
				local ok, found = pcall(getRoot, entry.Id)
				root = if ok then found else nil
			end
			handle:SetWorld({ HeadTop = entry.Anchor, Root = root })
		else
			handle:SetWorld(nil)
		end
	end
end

function OverheadTitles.Step(self: OverheadTitles, dt: number)
	if self._destroyed then
		return
	end
	self._elapsed += dt
	if self._elapsed >= 1 / OverheadTitles.Rate then
		self._elapsed = 0
		local ok, problem = pcall(OverheadTitles.Refresh, self)
		if not ok and not self._warned then
			self._warned = true
			warn("[Titles] overhead titles: " .. tostring(problem))
		end
	end
	for _, entry in self._entries do
		local handle = entry.Handle
		if handle ~= nil then
			handle:Step(dt)
		end
	end
end

function OverheadTitles.Hide(self: OverheadTitles)
	for _, entry in self._entries do
		entry.Lod = "Off"
		local handle = entry.Handle
		if handle ~= nil then
			handle:SetShown(false)
			handle:SetWorld(nil)
		end
	end
end

function OverheadTitles.Inspect(self: OverheadTitles): { [string]: any }
	local titles = {}
	for id, entry in self._entries do
		local handle = entry.Handle
		table.insert(titles, {
			Id = id,
			TitleId = entry.TitleId,
			Name = entry.Name,
			Reason = entry.Reason,
			Lod = entry.Lod,
			Squid = entry.Squid,
			Showcase = entry.Showcase,
			Distance = if entry.Distance < math.huge then math.round(entry.Distance * 10) / 10 else nil,
			Anchor = if entry.Anchor ~= nil then (entry.Anchor :: Attachment).Name else nil,
			Enabled = if handle ~= nil then (handle.Root :: any).Enabled else nil,
			Rendered = handle ~= nil,
		})
	end
	table.sort(titles, function(a, b)
		return a.Id < b.Id
	end)
	return { Titles = titles, Pool = #self._shells }
end

function OverheadTitles.Destroy(self: OverheadTitles)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, entry in self._entries do
		local handle = entry.Handle
		entry.Handle = nil
		if handle ~= nil then
			handle:Destroy()
		end
	end
	table.clear(self._entries)
	for _, shell in self._shells do
		shell:Destroy()
	end
	table.clear(self._shells)
end

return OverheadTitles

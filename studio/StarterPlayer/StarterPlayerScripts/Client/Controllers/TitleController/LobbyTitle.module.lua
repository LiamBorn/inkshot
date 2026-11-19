--!strict
--[[
	TitleController.LobbyTitle — titles in the lobby (titles build, helper B2, 2026-10-12;
	reference/titles/build/CONTRACT.md §0 D2 and §5; the walkable lobby per the coordinator's update the same day).
	The lobby view comes from options.View: LobbyController.LobbyWalk.current() (walk mode) or LobbyView.current()
	(the pedestal), nil off the lobby.
	  * Walk mode (the view has GetWalkers()): a title over EVERY walker on the plate whose player has one: the local
	    walker (only while view:GetAvatar() gives it: not under the editor / shop preview, not while the weapon showroom
	    has the camera) and other players' walkers ({ UserId, Local, Puppet, Root }).
	  * The pedestal (no walkers): your own title over view:GetAvatar()'s display puppet (SquidTop in the squid
	    loading pose).
	A walker's title is its player's TitleId attribute (options.TitleOf: TitleService writes it from the profile),
	the name their DisplayName (options.NameOf), the ink the local avatar's (others: none). The "Overhead" surface on
	the puppet's HeadTop (DisplayPuppet:GetAttachment), with OverheadTitles' LOD (assignLod: the nearest 6 Standard /
	3 Showcase on screen within 60 studs Full, Lite to 120, graphics 1-3 no Full) and the Rig anchors for Full kid
	titles. The walkers are polled Rate (4) times a second; each shown title draws at <= 30 Hz. A title plays its
	intro each time it appears. Billboards are pooled.

		LobbyTitle.new(options) -> LobbyTitle
		:Refresh()   :Step(dt)   :Inspect()   :Destroy()
	(2026-11-18, NewInkShot Settings) options.Unnamed (the player's SHOW NAMETAGS is off): no title over other players'
	walkers; your own (the pedestal, your walker) stays.
	Nothing yields; requiring has no side effects.
]]

local Workspace = game:GetService("Workspace")

local OverheadTitles = require(script.Parent.OverheadTitles)
local TitleMount = require(script.Parent.TitleMount)

type Handle = TitleMount.Handle
type Lod = TitleMount.Lod

export type Walker = { Key: string, Local: boolean, UserId: number?, Puppet: any, Root: BasePart?, Form: string?, Ink: Color3? }

export type Options = {
	View: (() -> any)?, -- the lobby view: LobbyWalk.current() or LobbyView.current()
	TitleOf: ((userId: number?, isLocal: boolean) -> any)?,
	NameOf: ((userId: number?, isLocal: boolean) -> string?)?,
	Camera: (() -> any)?, -- Workspace.CurrentCamera
	Parent: (() -> Instance?)?,
	Render: (() -> any)?,
	IsTitle: ((id: any) -> boolean)?,
	SizeClass: ((id: string) -> string?)?,
	Quality: (() -> number?)?,
	Unnamed: (() -> boolean)?, -- (2026-11-18, NewInkShot Settings) SHOW NAMETAGS is off
}

type Entry = {
	Key: string,
	TitleId: string,
	Name: string,
	Ink: Color3?,
	Handle: Handle?,
	Showcase: boolean,
	Pending: boolean,
	Anchor: Attachment?,
	Root: BasePart?,
	Squid: boolean,
	Distance: number,
	OnScreen: boolean,
	Lod: Lod,
	Reason: string,
	Declined: boolean?, -- (2026-11-12, audit client_ui_meta#20) the renderer declined this look: not built again until it changes
}

local LobbyTitle = {}
LobbyTitle.__index = LobbyTitle

LobbyTitle.Rate = 4 -- walker polls per second

type Fields = {
	_options: Options,
	_entries: { [string]: Entry },
	_shells: { BillboardGui },
	_mode: string, -- "Off" | "Pedestal" | "Walk"
	_elapsed: number,
	_warned: boolean,
	_destroyed: boolean,
}

export type LobbyTitle = typeof(setmetatable({} :: Fields, LobbyTitle))

function LobbyTitle.new(options: Options?): LobbyTitle
	local fields: Fields = {
		_options = options or {},
		_entries = {},
		_shells = {},
		_mode = "Off",
		_elapsed = math.huge,
		_warned = false,
		_destroyed = false,
	}
	return setmetatable(fields, LobbyTitle)
end

local function call(view: any, method: string): any
	local fn = view[method]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, view)
	return if ok then result else nil
end

-- The walkers to title right now, and the mode ("Walk" with walkers, "Pedestal" with only the local avatar).
function LobbyTitle._walkers(self: LobbyTitle): ({ Walker }, string)
	local getView = self._options.View
	local view = if getView ~= nil then getView() else nil
	if view == nil then
		return {}, "Off"
	end
	local avatar = call(view, "GetAvatar")
	local walkers = call(view, "GetWalkers")
	local list: { Walker } = {}
	if type(walkers) == "table" and #walkers > 0 then
		for _, walker in walkers do
			if type(walker) ~= "table" then
				continue
			end
			if walker.Local == true then
				if type(avatar) == "table" and avatar.Puppet ~= nil then
					table.insert(list, {
						Key = "Local",
						Local = true,
						UserId = walker.UserId,
						Puppet = walker.Puppet or avatar.Puppet,
						Root = walker.Root,
						Form = avatar.Form,
						Ink = avatar.Ink,
					})
				end
			elseif type(walker.UserId) == "number" and walker.Puppet ~= nil then
				table.insert(list, {
					Key = "User" .. walker.UserId,
					Local = false,
					UserId = walker.UserId,
					Puppet = walker.Puppet,
					Root = walker.Root,
					Form = nil,
					Ink = nil,
				})
			end
		end
		return list, "Walk"
	end
	if type(avatar) == "table" and avatar.Puppet ~= nil then
		table.insert(list, { Key = "Local", Local = true, UserId = nil, Puppet = avatar.Puppet, Root = nil, Form = avatar.Form, Ink = avatar.Ink })
	end
	return list, "Pedestal"
end

function LobbyTitle._release(self: LobbyTitle, entry: Entry)
	local handle = entry.Handle
	entry.Handle = nil
	if handle ~= nil then
		local shell = handle:Release()
		if shell ~= nil then
			table.insert(self._shells, shell)
		end
	end
end

function LobbyTitle._entry(self: LobbyTitle, key: string, titleId: string, name: string, ink: Color3?): Entry
	local entry = self._entries[key]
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
			Key = key,
			TitleId = titleId,
			Name = name,
			Ink = ink,
			Handle = nil,
			Showcase = false,
			Pending = true,
			Anchor = nil,
			Root = nil,
			Squid = false,
			Distance = math.huge,
			OnScreen = false,
			Lod = "Off",
			Reason = "",
		}
		self._entries[key] = made
		entry = made
	end
	local found = entry :: Entry
	local handle = found.Handle
	if handle ~= nil and (handle.Destroyed or handle.Root.Parent == nil) then
		handle:Destroy()
		found.Handle = nil
	end
	if found.Handle == nil and found.Declined ~= true then
		local options = self._options
		local Render = if options.Render ~= nil then options.Render() else nil
		if Render ~= nil then
			local class = if options.SizeClass ~= nil then options.SizeClass(titleId) else nil
			found.Showcase = class == "Showcase"
			local parent = if options.Parent ~= nil then options.Parent() else nil
			local shell = table.remove(self._shells)
			local made = TitleMount.overhead(Render, parent, titleId, name, ink, class, shell)
			if made ~= nil then
				made.Root.Name = "Lobby" .. key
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

local function anchorOf(puppet: any, squid: boolean): Attachment?
	local ok, found = pcall(function(): Attachment?
		if type(puppet) == "table" and type(puppet.GetAttachment) == "function" then
			return (if squid then puppet:GetAttachment("SquidTop") else nil) or puppet:GetAttachment("HeadTop")
		elseif typeof(puppet) == "Instance" then
			local attachment = (if squid then (puppet :: Instance):FindFirstChild("SquidTop", true) else nil)
				or (puppet :: Instance):FindFirstChild("HeadTop", true)
			return if attachment ~= nil and attachment:IsA("Attachment") then attachment else nil
		end
		return nil
	end)
	return if ok then found else nil
end

local function rootOf(walker: Walker): BasePart?
	if walker.Root ~= nil then
		return walker.Root
	end
	local ok, root = pcall(function(): BasePart?
		local model = if type(walker.Puppet) == "table" then walker.Puppet.Model else walker.Puppet
		if typeof(model) == "Instance" and (model :: Instance):IsA("Model") then
			return (model :: Model).PrimaryPart
		end
		return nil
	end)
	return if ok then root else nil
end

function LobbyTitle.Refresh(self: LobbyTitle)
	if self._destroyed then
		return
	end
	local options = self._options
	local walkers, mode = self:_walkers()
	self._mode = mode
	local getCamera = options.Camera
	local camera: any = if getCamera ~= nil then getCamera() else Workspace.CurrentCamera
	local eye: Vector3? = if camera ~= nil then camera.CFrame.Position else nil
	local viewport: Vector2 = if camera ~= nil then camera.ViewportSize else Vector2.zero
	local seen: { [string]: boolean } = {}
	local shown: { Entry } = {}
	local unnamed = options.Unnamed ~= nil and options.Unnamed() == true -- (2026-11-18) SHOW NAMETAGS off
	for _, walker in walkers do
		if seen[walker.Key] or (unnamed and walker.Local ~= true) then
			continue
		end
		local titleId = if options.TitleOf ~= nil then options.TitleOf(walker.UserId, walker.Local) else nil
		local valid = type(titleId) == "string" and titleId ~= "" and (options.IsTitle == nil or options.IsTitle(titleId))
		if not valid then
			continue
		end
		seen[walker.Key] = true
		local name = (if options.NameOf ~= nil then options.NameOf(walker.UserId, walker.Local) else nil) or ""
		local entry = self:_entry(walker.Key, titleId :: string, name, walker.Ink)
		local squid = walker.Form == "Squid"
		local anchor = anchorOf(walker.Puppet, squid)
		entry.Squid = squid
		entry.Anchor = anchor
		entry.Root = if anchor ~= nil then rootOf(walker) else nil
		entry.OnScreen = false
		entry.Distance = math.huge
		entry.Reason = "Shown"
		if anchor == nil then
			entry.Reason = "NoAnchor"
		elseif eye ~= nil then
			local position = anchor.WorldPosition + Vector3.new(0, TitleMount.Lift, 0)
			entry.Distance = (position - eye).Magnitude
			local point: Vector3 = camera:WorldToViewportPoint(position)
			local margin = viewport.Y * OverheadTitles.ScreenMargin
			entry.OnScreen = point.Z > 0
				and point.X >= -margin
				and point.X <= viewport.X + margin
				and point.Y >= -margin
				and point.Y <= viewport.Y + margin
			if not entry.OnScreen then
				entry.Reason = "OffScreen"
			elseif entry.Distance > OverheadTitles.LiteRange then
				entry.Reason = "Far"
			end
		else
			entry.Distance = 0
			entry.OnScreen = true
		end
		table.insert(shown, entry)
	end
	for key, entry in self._entries do
		if not seen[key] then
			self:_release(entry) -- gone, untitled or the lobby is off: the intro again next time
			self._entries[key] = nil
		end
	end
	local inputs: { OverheadTitles.LodInput } = {}
	for index, entry in shown do
		inputs[index] = { Distance = entry.Distance, OnScreen = entry.OnScreen, Showcase = entry.Showcase, Previous = entry.Lod }
	end
	local level = if options.Quality ~= nil then options.Quality() else nil
	local low = type(level) == "number" and level >= 1 and level <= OverheadTitles.LowQuality
	local lods = OverheadTitles.assignLod(inputs, low)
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
			handle:SetWorld({ HeadTop = entry.Anchor, Root = entry.Root })
		else
			handle:SetWorld(nil)
		end
	end
end

function LobbyTitle.Step(self: LobbyTitle, dt: number)
	if self._destroyed then
		return
	end
	self._elapsed += dt
	if self._elapsed >= 1 / LobbyTitle.Rate then
		self._elapsed = 0
		local ok, problem = pcall(LobbyTitle.Refresh, self)
		if not ok and not self._warned then
			self._warned = true
			warn("[Titles] lobby titles: " .. tostring(problem))
		end
	end
	for _, entry in self._entries do
		local handle = entry.Handle
		if handle ~= nil then
			handle:Step(dt)
		end
	end
end

function LobbyTitle.Inspect(self: LobbyTitle): { [string]: any }
	local titles = {}
	for key, entry in self._entries do
		local handle = entry.Handle
		table.insert(titles, {
			Key = key,
			TitleId = entry.TitleId,
			Name = entry.Name,
			Reason = entry.Reason,
			Lod = entry.Lod,
			Anchor = if entry.Anchor ~= nil then (entry.Anchor :: Attachment).Name else nil,
			Distance = if entry.Distance < math.huge then math.round(entry.Distance * 10) / 10 else nil,
			Enabled = if handle ~= nil then (handle.Root :: any).Enabled else nil,
			World = if handle ~= nil then handle.HasWorld else nil,
			Rendered = handle ~= nil,
		})
	end
	table.sort(titles, function(a, b)
		return a.Key < b.Key
	end)
	return { Mode = self._mode, Titles = titles, Pool = #self._shells }
end

function LobbyTitle.Destroy(self: LobbyTitle)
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

return LobbyTitle

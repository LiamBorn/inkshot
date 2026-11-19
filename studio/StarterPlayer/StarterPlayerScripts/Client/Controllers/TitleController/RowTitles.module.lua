--!strict
--[[
	TitleController.RowTitles — titles in the TAB leaderboard's rows (titles build, helper B2, 2026-10-12;
	reference/titles/build/CONTRACT.md §5, PLAN.md §4.2). LeaderboardScreen owns one board (TitleController:RowBoard())
	and tells it, keyed by the row's CombatantId:
	  :Restyle(id, frame, titleId, name, ink?)   after the row's highlight code in _rebuild. With a title, a "Row"
	                     render is mounted in the row's name cell (Row.Bar.Player) and the cell's plain name labels
	                     (Text / Shadow) are hidden with Visible = false (never a transparency: UiScreens' fade records
	                     and restores those). Without one (or when the renderer is missing or fails) the mount goes and
	                     the plain name is back. A new frame for the same id (a rebuilt row) gets a new mount.
	  :Prune(used)       rows that left the list (their frames are destroyed by the screen)
	  :SetShown(shown)   every frame from LeaderboardScreen:Step: the rows animate only while the board shows
	  :Clear()           every mount away (LeaderboardScreen:Reset)    :Destroy()    :Inspect()
	The mounts are stepped by TitleController's one render loop (the handles it hands out), never here.
	Only a Frame cell with Text / Shadow labels (the live template) gets a title; any other layout keeps its name.
]]

local TitleMount = require(script.Parent.TitleMount)

type Handle = TitleMount.Handle

export type Options = {
	Mount: (cell: GuiObject, titleId: string, name: string, ink: Color3?) -> Handle?,
	IsTitle: ((id: any) -> boolean)?,
}

type Mount = {
	Frame: Instance,
	Cell: GuiObject,
	TitleId: string,
	Name: string,
	Ink: Color3?,
	Handle: Handle,
	Hidden: { GuiObject },
}

local LABELS: { [string]: boolean } = { Text = true, Shadow = true }

local RowTitles = {}
RowTitles.__index = RowTitles

type Fields = {
	_options: Options,
	_mounts: { [number]: Mount },
	_shown: boolean,
	_destroyed: boolean,
}

export type RowTitles = typeof(setmetatable({} :: Fields, RowTitles))

function RowTitles.new(options: Options): RowTitles
	local fields: Fields = {
		_options = options,
		_mounts = {},
		_shown = false,
		_destroyed = false,
	}
	return setmetatable(fields, RowTitles)
end

local function cellOf(frame: Instance): GuiObject?
	local bar = frame:FindFirstChild("Bar")
	local cell = if bar ~= nil then bar:FindFirstChild("Player") else nil
	if cell ~= nil and cell:IsA("GuiObject") and not cell:IsA("TextLabel") then
		return cell
	end
	return nil
end

local function drop(mount: Mount)
	mount.Handle:Destroy()
	for _, label in mount.Hidden do
		if label.Parent ~= nil then
			label.Visible = true
		end
	end
	table.clear(mount.Hidden)
end

function RowTitles._valid(self: RowTitles, titleId: any): boolean
	if type(titleId) ~= "string" or titleId == "" then
		return false
	end
	local check = self._options.IsTitle
	return if check ~= nil then check(titleId) else true
end

function RowTitles.Restyle(self: RowTitles, id: number, frame: Instance, titleId: any, name: string, ink: Color3?)
	if self._destroyed then
		return
	end
	local cell = cellOf(frame)
	local valid = cell ~= nil and self:_valid(titleId)
	local mount = self._mounts[id]
	if mount ~= nil then
		local same = valid
			and mount.Frame == frame
			and mount.Cell == cell
			and mount.TitleId == titleId
			and mount.Name == name
			and mount.Ink == ink
			and not mount.Handle.Destroyed
		if same then
			return
		end
		drop(mount)
		self._mounts[id] = nil
	end
	if not valid or cell == nil then
		return
	end
	local ok, handle = pcall(self._options.Mount, cell, titleId :: string, name, ink)
	if not ok then
		warn("[Titles] row mount failed: " .. tostring(handle))
		return
	end
	if handle == nil then
		return -- no renderer: the plain name stays
	end
	local hidden: { GuiObject } = {}
	for _, child in cell:GetChildren() do
		if LABELS[child.Name] and child:IsA("GuiObject") and child.Visible then
			child.Visible = false
			table.insert(hidden, child)
		end
	end
	handle:SetShown(self._shown)
	self._mounts[id] = {
		Frame = frame,
		Cell = cell,
		TitleId = titleId :: string,
		Name = name,
		Ink = ink,
		Handle = handle,
		Hidden = hidden,
	}
end

function RowTitles.Prune(self: RowTitles, used: { [number]: boolean })
	for id, mount in self._mounts do
		if not used[id] then
			drop(mount)
			self._mounts[id] = nil
		end
	end
end

function RowTitles.SetShown(self: RowTitles, shown: boolean)
	if self._shown == shown then
		return
	end
	self._shown = shown
	for _, mount in self._mounts do
		mount.Handle:SetShown(shown)
	end
end

function RowTitles.Clear(self: RowTitles)
	for _, mount in self._mounts do
		drop(mount)
	end
	table.clear(self._mounts)
	self._shown = false
end

function RowTitles.Destroy(self: RowTitles)
	self:Clear()
	self._destroyed = true
end

function RowTitles.Inspect(self: RowTitles): { [string]: any }
	local rows = {}
	local count = 0
	for id, mount in self._mounts do
		count += 1
		rows[tostring(id)] = { TitleId = mount.TitleId, Name = mount.Name, Hidden = #mount.Hidden, Handle = mount.Handle:Inspect() }
	end
	return { Shown = self._shown, Count = count, Rows = rows }
end

return RowTitles

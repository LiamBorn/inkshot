--!strict
--[[
	Directory — the HUD's cache of combatants, teams and ink colours, fed by HudBindings from the
	replicated records (ReplicatedStorage.Combatants/Teams/PaintOwners). Pure data, no Instances.

	Entries survive their record's removal (Present = false) so kill feed lines and the results screen
	can still name a bot that left. Colour lookups fall back owner -> team -> neutral.
]]

local Theme = require(script.Parent.Parent.Theme)

export type Entry = {
	Id: number,
	Name: string,
	Kind: string,
	TeamId: number,
	PaintOwnerId: number,
	WeaponId: string,
	SubWeaponId: string,
	SpecialId: string,
	Alive: boolean,
	RespawnAt: number?,
	SpecialReady: boolean,
	Present: boolean,
}

export type Fields = {
	Name: string?,
	Kind: string?,
	TeamId: number?,
	PaintOwnerId: number?,
	WeaponId: string?,
	SubWeaponId: string?,
	SpecialId: string?,
	Alive: boolean?,
	RespawnAt: number?,
	ClearRespawnAt: boolean?,
	SpecialReady: boolean?,
}

export type TeamInfo = { Name: string?, Color: Color3? }

export type Directory = {
	Upsert: (self: Directory, id: number, fields: Fields) -> Entry,
	MarkRemoved: (self: Directory, id: number) -> (),
	Get: (self: Directory, id: number?) -> Entry?,
	GetPresent: (self: Directory) -> { Entry },
	Name: (self: Directory, id: number?) -> string,
	SetTeam: (self: Directory, teamId: number, info: TeamInfo) -> (),
	TeamName: (self: Directory, teamId: number) -> string,
	TeamColor: (self: Directory, teamId: number) -> Color3,
	HasTeamColor: (self: Directory, teamId: number) -> boolean,
	SetOwnerColor: (self: Directory, ownerId: number, color: Color3?) -> (),
	OwnerColor: (self: Directory, ownerId: number) -> Color3,
	InkColorOf: (self: Directory, id: number?) -> Color3,
	Clear: (self: Directory) -> (),
	Version: number,
	-- (Chat 14B) bumped only when a team / owner colour changes (colour-blind remap, new palette), so
	-- views that bake colours (the results screen) know when to recolour.
	ColorVersion: number,
	_entries: { [number]: Entry },
	_teams: { [number]: TeamInfo },
	_owners: { [number]: Color3 },
}

local DEFAULT_TEAM_NAMES: { [number]: string } = { [1] = "Alpha", [2] = "Bravo" }

local function fallbackTeamColor(teamId: number): Color3
	if teamId == 1 then
		return Theme.Color.AlphaFallback
	elseif teamId == 2 then
		return Theme.Color.BravoFallback
	end
	return Theme.Color.Neutral
end

local DirectoryModule = {}

local function upsert(self: Directory, id: number, fields: Fields): Entry
	local entry = self._entries[id]
	if entry == nil then
		entry = {
			Id = id,
			Name = "",
			Kind = "Player",
			TeamId = 0,
			PaintOwnerId = 0,
			WeaponId = "",
			SubWeaponId = "",
			SpecialId = "",
			Alive = true,
			RespawnAt = nil,
			SpecialReady = false,
			Present = true,
		}
		self._entries[id] = entry
	end
	local target = entry :: Entry
	target.Present = true
	if fields.Name ~= nil then
		target.Name = fields.Name
	end
	if fields.Kind ~= nil then
		target.Kind = fields.Kind
	end
	if fields.TeamId ~= nil then
		target.TeamId = fields.TeamId
	end
	if fields.PaintOwnerId ~= nil then
		target.PaintOwnerId = fields.PaintOwnerId
	end
	if fields.WeaponId ~= nil then
		target.WeaponId = fields.WeaponId
	end
	if fields.SubWeaponId ~= nil then
		target.SubWeaponId = fields.SubWeaponId
	end
	if fields.SpecialId ~= nil then
		target.SpecialId = fields.SpecialId
	end
	if fields.Alive ~= nil then
		target.Alive = fields.Alive
	end
	if fields.RespawnAt ~= nil then
		target.RespawnAt = fields.RespawnAt
	elseif fields.ClearRespawnAt then
		target.RespawnAt = nil
	end
	if fields.SpecialReady ~= nil then
		target.SpecialReady = fields.SpecialReady
	end
	self.Version += 1
	return target
end

local function name(self: Directory, id: number?): string
	if id == nil then
		return ""
	end
	local entry = self._entries[id]
	if entry ~= nil and entry.Name ~= "" then
		return entry.Name
	end
	return "Squid " .. tostring(id)
end

function DirectoryModule.new(): Directory
	local directory: Directory = {
		Upsert = upsert,
		MarkRemoved = function(self: Directory, id: number)
			local entry = self._entries[id]
			if entry ~= nil then
				entry.Present = false
				self.Version += 1
			end
		end,
		Get = function(self: Directory, id: number?): Entry?
			if id == nil then
				return nil
			end
			return self._entries[id]
		end,
		GetPresent = function(self: Directory): { Entry }
			local list: { Entry } = {}
			for _, entry in self._entries do
				if entry.Present then
					table.insert(list, entry)
				end
			end
			table.sort(list, function(a, b)
				return a.Id < b.Id
			end)
			return list
		end,
		Name = name,
		SetTeam = function(self: Directory, teamId: number, info: TeamInfo)
			local current: TeamInfo = self._teams[teamId] or {}
			local color = if info.Color ~= nil then info.Color else current.Color
			self._teams[teamId] = {
				Name = if info.Name ~= nil and info.Name ~= "" then info.Name else current.Name,
				Color = color,
			}
			if color ~= current.Color then
				self.ColorVersion += 1
			end
			self.Version += 1
		end,
		TeamName = function(self: Directory, teamId: number): string
			local info = self._teams[teamId]
			if info ~= nil and info.Name ~= nil then
				return info.Name
			end
			return DEFAULT_TEAM_NAMES[teamId] or ("Team " .. tostring(teamId))
		end,
		TeamColor = function(self: Directory, teamId: number): Color3
			local info = self._teams[teamId]
			if info ~= nil and info.Color ~= nil then
				return info.Color
			end
			local owner: Color3? = self._owners[teamId]
			if owner ~= nil then
				return owner
			end
			return fallbackTeamColor(teamId)
		end,
		HasTeamColor = function(self: Directory, teamId: number): boolean
			local info = self._teams[teamId]
			local owner: Color3? = self._owners[teamId]
			return (info ~= nil and info.Color ~= nil) or owner ~= nil
		end,
		SetOwnerColor = function(self: Directory, ownerId: number, color: Color3?)
			local previous: Color3? = self._owners[ownerId]
			if previous ~= color then
				self.ColorVersion += 1
			end
			(self._owners :: any)[ownerId] = color
			self.Version += 1
		end,
		OwnerColor = function(self: Directory, ownerId: number): Color3
			local owner: Color3? = self._owners[ownerId]
			return owner or fallbackTeamColor(ownerId)
		end,
		InkColorOf = function(self: Directory, id: number?): Color3
			local entry = if id ~= nil then self._entries[id] else nil
			if entry == nil then
				return Theme.Color.Neutral
			end
			local owner: Color3? = self._owners[entry.PaintOwnerId]
			if owner ~= nil then
				return owner
			end
			if entry.TeamId ~= 0 then
				return self:TeamColor(entry.TeamId)
			end
			return fallbackTeamColor(entry.PaintOwnerId)
		end,
		Clear = function(self: Directory)
			table.clear(self._entries)
			table.clear(self._teams)
			table.clear(self._owners)
			self.Version += 1
			self.ColorVersion += 1
		end,
		Version = 0,
		ColorVersion = 0,
		_entries = {},
		_teams = {},
		_owners = {},
	}
	return directory
end

return DirectoryModule

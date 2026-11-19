--!strict
--[[
	TeamManager — team layout, assignment, paint owners, hostility and colours, and their
	replication (ReplicatedStorage.Teams.<TeamId> folders, ReplicatedStorage.PaintOwners.<OwnerId>
	Color3Values). TeamService owns one; tests build their own with a scratch root.

	Identity rules (Documentation/ARCHITECTURE.md §7, CONTRACTS.md §4):
	  * Team modes: TeamId 1..TeamCount, PaintOwnerId = TeamId.
	  * Free-for-all: TeamId 0, each combatant gets its own owner slot 1..255 for the configuration.
	    Slots are never reused within a configuration while fresh ones remain, so ink left by someone who
	    left never turns friendly to a newcomer. (audit 2026-11-13, Lows: server_match#48) Once all 255
	    were handed out, a newcomer takes the lowest slot whose holder left (was owner 0: no paint, hostile
	    to nobody); with none free it still gets 0.
	  * Ink relation: owner 0 = Neutral, owner == viewer's PaintOwnerId = Friendly, else Hostile.
	Balancing is deterministic: explicit assignments first, then humans before bots, by Id, each to
	the team with the fewest members (ties go to the lower TeamId).
	(Chat 28) Members are counted only within the match roster once one exists: the `roster`
	AssignTeams is given, else every combatant placed through AssignTeams since the last Configure.
	Combatants outside it (spectators, benched quitters, lobby players) never skew the teams.
	Owner: Chat 09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type TeamId = Core.TeamId
type PaintOwnerId = Core.PaintOwnerId
type TeamType = Match.TeamType
type InkRelation = Paint.InkRelation
type Palette = TeamConfig.Palette

export type ChangeHandler = (combatant: Combatant, teamId: TeamId, paintOwnerId: PaintOwnerId) -> ()

export type TeamManagerOptions = {
	-- Parent of the replicated Teams / PaintOwners folders; nil disables replication.
	Root: Instance?,
	-- Called whenever a combatant's (TeamId, PaintOwnerId) actually changes.
	OnAssignmentChanged: ChangeHandler?,
}

export type Configuration = {
	TeamType: TeamType,
	TeamCount: number,
	PaletteId: string,
}

type Assignment = {
	Combatant: Combatant,
	TeamId: TeamId,
	OwnerId: PaintOwnerId,
}

type ManagerData = {
	_root: Instance?,
	_onChanged: ChangeHandler?,
	_teamType: TeamType,
	_teamCount: number,
	_palette: Palette,
	_assignments: { [CombatantId]: Assignment },
	_roster: { [CombatantId]: boolean }?, -- (Chat 28) the balance pool; nil = every tracked combatant
	_ownerSlots: { [PaintOwnerId]: CombatantId },
	_nextOwnerSlot: number,
	_friendlyFire: boolean,
	_teamsFolder: Instance?,
	_ownersFolder: Instance?,
}

local TEAM_ATTRIBUTES = Keys.TeamAttributes
local INSTANCES = Keys.Instances

local TeamManager = {}
TeamManager.__index = TeamManager

export type TeamManager = typeof(setmetatable({} :: ManagerData, TeamManager))

local function findPalette(paletteId: string): Palette?
	for _, palette in TeamConfig.Palettes do
		if palette.Id == paletteId then
			return palette
		end
	end
	return nil
end

local function isInteger(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value > -math.huge and value < math.huge
end

local function checkId(value: any, method: string, label: string)
	if not isInteger(value) then
		error(string.format("TeamService:%s: %s must be an integer (got %s)", method, label, tostring(value)), 3)
	end
end

local function checkCombatant(value: any, method: string)
	if type(value) ~= "table" or not isInteger(value.Id) then
		error(string.format("TeamService:%s: expected a Combatant (table with an integer Id)", method), 3)
	end
end

-- Humans before bots, then by Id: balancing is deterministic and spreads humans first.
local function balanceOrder(a: Combatant, b: Combatant): boolean
	local aBot, bBot = a.Kind == "Bot", b.Kind == "Bot"
	if aBot ~= bBot then
		return not aBot
	end
	return a.Id < b.Id
end

local function ensureChild(parent: Instance, className: string, name: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing ~= nil and existing.ClassName == className then
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = parent
	return created
end

function TeamManager.new(options: TeamManagerOptions?): TeamManager
	local opts: TeamManagerOptions = options or {}
	local defaultPalette = findPalette(TeamConfig.DefaultPaletteId)
	assert(defaultPalette ~= nil, "TeamConfig.DefaultPaletteId does not name a palette")
	local self = setmetatable({
		_root = opts.Root,
		_onChanged = opts.OnAssignmentChanged,
		_teamType = TeamConfig.DefaultTeamType,
		_teamCount = TeamConfig.DefaultTeamCount,
		_palette = defaultPalette,
		_assignments = {},
		_roster = nil,
		_ownerSlots = {},
		_nextOwnerSlot = 1,
		_friendlyFire = false,
		_teamsFolder = nil,
		_ownersFolder = nil,
	} :: ManagerData, TeamManager)
	self:_syncReplication()
	return self
end

------------------------------------------------------------------------------------------------
-- Configuration
------------------------------------------------------------------------------------------------

--[[
	Sets the team layout and palette for a match (nil palette = TeamConfig.DefaultPaletteId), resets
	free-for-all owner slots and re-places every tracked combatant under the new layout.
]]
function TeamManager.Configure(self: TeamManager, teamType: TeamType, teamCount: number, paletteId: string?)
	if teamType ~= "Teams" and teamType ~= "FreeForAll" then
		error('TeamService:ConfigureMatch: teamType must be "Teams" or "FreeForAll" (got ' .. tostring(teamType) .. ")", 2)
	end
	if not isInteger(teamCount) then
		error("TeamService:ConfigureMatch: teamCount must be an integer (got " .. tostring(teamCount) .. ")", 2)
	end
	if teamType == "Teams" and (teamCount < 2 or teamCount > TeamConfig.MaxTeams) then
		error(string.format("TeamService:ConfigureMatch: teamCount must be 2..%d for Teams (got %d)", TeamConfig.MaxTeams, teamCount), 2)
	end
	if teamType == "FreeForAll" and teamCount ~= 0 then
		error("TeamService:ConfigureMatch: teamCount must be 0 for FreeForAll (got " .. tostring(teamCount) .. ")", 2)
	end
	local id = if paletteId == nil then TeamConfig.DefaultPaletteId else paletteId
	local palette = if type(id) == "string" then findPalette(id) else nil
	if palette == nil then
		error("TeamService:ConfigureMatch: unknown palette " .. tostring(paletteId), 2)
	end

	self._teamType = teamType
	self._teamCount = teamCount
	self._palette = palette
	self._roster = nil -- a new configuration starts without a roster
	self._ownerSlots = {}
	self._nextOwnerSlot = 1
	self:_syncReplication()
	self:_place(self:_trackedCombatants(), nil)
end

function TeamManager.GetConfiguration(self: TeamManager): Configuration
	return { TeamType = self._teamType, TeamCount = self._teamCount, PaletteId = self._palette.Id }
end

------------------------------------------------------------------------------------------------
-- Membership
------------------------------------------------------------------------------------------------

function TeamManager.IsTracked(self: TeamManager, combatantId: CombatantId): boolean
	return self._assignments[combatantId] ~= nil
end

-- Starts tracking a combatant and auto-assigns it (balanced team, or a new free-for-all slot).
function TeamManager.Track(self: TeamManager, combatant: Combatant)
	checkCombatant(combatant, "Track")
	local existing = self._assignments[combatant.Id]
	if existing ~= nil then
		existing.Combatant = combatant
		return
	end
	self._assignments[combatant.Id] = { Combatant = combatant, TeamId = 0, OwnerId = 0 }
	self:_place({ combatant }, nil)
end

-- Forgets a combatant (leaving). Its free-for-all slot stays reserved for this configuration ((audit 2026-11-13,
-- Lows: server_match#48) until the 255 fresh slots are out: then _slotFor may hand it to a newcomer).
function TeamManager.Untrack(self: TeamManager, combatantId: CombatantId)
	self._assignments[combatantId] = nil
	local roster = self._roster
	if roster ~= nil then
		roster[combatantId] = nil
	end
end

--[[
	(Re)assigns the listed combatants. Team modes: `assignments` (UserId -> TeamId, customs) first,
	then balance the rest against the current teams of the other roster members. `roster` is the
	match roster (it replaces the balance pool; the listed combatants always join it); without it the
	pool keeps every combatant placed through AssignTeams since the last Configure. Free-for-all:
	every listed combatant keeps its slot for this configuration or gets the next free one.
]]
function TeamManager.AssignTeams(
	self: TeamManager,
	combatants: { Combatant },
	assignments: { [number]: TeamId }?,
	roster: { Combatant }?
)
	if type(combatants) ~= "table" then
		error("TeamService:AssignTeams: combatants must be an array of Combatants", 2)
	end
	for _, combatant in combatants do
		checkCombatant(combatant, "AssignTeams")
	end
	if assignments ~= nil and type(assignments) ~= "table" then
		error("TeamService:AssignTeams: assignments must be a UserId -> TeamId table or nil", 2)
	end
	if roster ~= nil then
		if type(roster) ~= "table" then
			error("TeamService:AssignTeams: roster must be an array of Combatants or nil", 2)
		end
		for _, member in roster do
			checkCombatant(member, "AssignTeams")
		end
	end
	local pool: { [CombatantId]: boolean } = {}
	if roster ~= nil then
		for _, member in roster do
			pool[member.Id] = true
		end
	elseif self._roster ~= nil then
		pool = self._roster :: { [CombatantId]: boolean }
	end
	for _, combatant in combatants do
		pool[combatant.Id] = true
	end
	self._roster = pool
	for _, combatant in combatants do
		local existing = self._assignments[combatant.Id]
		if existing == nil then
			self._assignments[combatant.Id] = { Combatant = combatant, TeamId = 0, OwnerId = 0 }
		else
			existing.Combatant = combatant
		end
	end
	self:_place(combatants, assignments)
end

-- Explicit move. Team modes: 0 (unassigned) .. TeamCount. Free-for-all: only 0.
function TeamManager.SetTeam(self: TeamManager, combatantId: CombatantId, teamId: TeamId)
	checkId(combatantId, "SetTeam", "combatantId")
	checkId(teamId, "SetTeam", "teamId")
	local assignment = self._assignments[combatantId]
	if assignment == nil then
		error("TeamService:SetTeam: unknown combatant " .. tostring(combatantId), 2)
	end
	if self._teamType == "FreeForAll" then
		if teamId ~= 0 then
			error("TeamService:SetTeam: free-for-all combatants have TeamId 0 (got " .. tostring(teamId) .. ")", 2)
		end
		self:_apply(assignment, 0, self:_slotFor(assignment))
		return
	end
	if teamId < 0 or teamId > self._teamCount then
		error(string.format("TeamService:SetTeam: teamId must be 0..%d (got %d)", self._teamCount, teamId), 2)
	end
	self:_apply(assignment, teamId, teamId)
end

------------------------------------------------------------------------------------------------
-- Queries
------------------------------------------------------------------------------------------------

function TeamManager.GetTeam(self: TeamManager, combatantId: CombatantId): TeamId
	local assignment = self._assignments[combatantId]
	return if assignment then assignment.TeamId else 0
end

function TeamManager.GetPaintOwnerId(self: TeamManager, combatantId: CombatantId): PaintOwnerId
	local assignment = self._assignments[combatantId]
	return if assignment then assignment.OwnerId else 0
end

-- Free-for-all: the combatant holding an owner slot. Team modes own paint per team, so nil.
function TeamManager.GetCombatantByPaintOwner(self: TeamManager, ownerId: PaintOwnerId): Combatant?
	if self._teamType ~= "FreeForAll" then
		return nil
	end
	local combatantId = self._ownerSlots[ownerId]
	local assignment = if combatantId then self._assignments[combatantId] else nil
	return if assignment then assignment.Combatant else nil
end

--[[
	Enemies? Never yourself. Team modes: both on a team and on different teams. Free-for-all:
	everyone who holds an owner slot is hostile to everyone else. Unknown combatants are never
	hostile.
]]
function TeamManager.AreHostile(self: TeamManager, a: CombatantId, b: CombatantId): boolean
	checkId(a, "AreHostile", "a")
	checkId(b, "AreHostile", "b")
	if a == b then
		return false
	end
	local first, second = self._assignments[a], self._assignments[b]
	if first == nil or second == nil then
		return false
	end
	if self._teamType == "FreeForAll" then
		return first.OwnerId ~= 0 and second.OwnerId ~= 0
	end
	return first.TeamId ~= 0 and second.TeamId ~= 0 and first.TeamId ~= second.TeamId
end

-- Owner 0 = Neutral, the viewer's own PaintOwnerId = Friendly, anything else = Hostile.
function TeamManager.GetInkRelation(self: TeamManager, viewerId: CombatantId, ownerId: PaintOwnerId): InkRelation
	checkId(viewerId, "GetInkRelation", "viewerId")
	checkId(ownerId, "GetInkRelation", "ownerId")
	if ownerId == 0 then
		return "Neutral"
	end
	return if self:GetPaintOwnerId(viewerId) == ownerId then "Friendly" else "Hostile"
end

function TeamManager.GetOwnerColor(self: TeamManager, ownerId: PaintOwnerId): Color3
	checkId(ownerId, "GetOwnerColor", "ownerId")
	if ownerId == 0 then
		return TeamConfig.NeutralColor
	end
	if self._teamType == "Teams" then
		return self._palette.Colors[ownerId] or TeamConfig.UnknownOwnerColor
	end
	if ownerId < 1 or ownerId >= self._nextOwnerSlot then
		return TeamConfig.UnknownOwnerColor
	end
	local colors = TeamConfig.FreeForAllColors
	return colors[(ownerId - 1) % #colors + 1]
end

-- Palette ink name for a team ("Tangerine"); "" for team 0 or an unknown team.
function TeamManager.GetTeamDisplayName(self: TeamManager, teamId: TeamId): string
	checkId(teamId, "GetTeamDisplayName", "teamId")
	if self._teamType ~= "Teams" or teamId < 1 or teamId > self._teamCount then
		return ""
	end
	return self._palette.Names[teamId] or ""
end

-- Combatants currently on `teamId` (free-for-all: 0), ordered by Id.
function TeamManager.GetTeamMembers(self: TeamManager, teamId: TeamId): { Combatant }
	checkId(teamId, "GetTeamMembers", "teamId")
	local members: { Combatant } = {}
	for _, assignment in self._assignments do
		if assignment.TeamId == teamId then
			table.insert(members, assignment.Combatant)
		end
	end
	table.sort(members, function(a, b)
		return a.Id < b.Id
	end)
	return members
end

------------------------------------------------------------------------------------------------
-- Friendly fire (MatchSettings.FriendlyFire): damage permission, separate from hostility, which
-- also drives ink relation, aim assist and Super Jump targets.
------------------------------------------------------------------------------------------------

function TeamManager.SetFriendlyFire(self: TeamManager, enabled: boolean)
	if type(enabled) ~= "boolean" then
		error("TeamService:SetFriendlyFire: enabled must be a boolean", 2)
	end
	self._friendlyFire = enabled
end

function TeamManager.IsFriendlyFireEnabled(self: TeamManager): boolean
	return self._friendlyFire
end

-- May `attackerId` damage `victimId`? Enemies always; teammates only with friendly fire; never self.
function TeamManager.CanDamage(self: TeamManager, attackerId: CombatantId, victimId: CombatantId): boolean
	if self:AreHostile(attackerId, victimId) then
		return true
	end
	if not self._friendlyFire or attackerId == victimId then
		return false
	end
	local first, second = self._assignments[attackerId], self._assignments[victimId]
	return first ~= nil and second ~= nil and first.TeamId ~= 0 and first.TeamId == second.TeamId
end

------------------------------------------------------------------------------------------------
-- Internals
------------------------------------------------------------------------------------------------

function TeamManager._trackedCombatants(self: TeamManager): { Combatant }
	local list: { Combatant } = {}
	for _, assignment in self._assignments do
		table.insert(list, assignment.Combatant)
	end
	return list
end

function TeamManager._slotFor(self: TeamManager, assignment: Assignment): PaintOwnerId
	local current = assignment.OwnerId
	if current ~= 0 and self._ownerSlots[current] == assignment.Combatant.Id then
		return current
	end
	local slot = self._nextOwnerSlot
	if slot > TeamConfig.MaxPaintOwnerId then
		-- (audit 2026-11-13, Lows: server_match#48) out of fresh u8 owner ids: the lowest slot no tracked combatant
		-- holds any more (its holder left) is reused. Fresh slots come first, so a leaver's ink turns friendly only past 255.
		for reused = 1, TeamConfig.MaxPaintOwnerId do
			local holder = self._ownerSlots[reused]
			local held = if holder ~= nil then self._assignments[holder] else nil
			if held == nil or held.OwnerId ~= reused then
				self._ownerSlots[reused] = assignment.Combatant.Id
				self:_ensureOwnerValue(reused, self:GetOwnerColor(reused))
				return reused
			end
		end
		-- Out of u8 owner ids: the combatant can still play but cannot paint distinctly.
		return 0
	end
	self._nextOwnerSlot = slot + 1
	self._ownerSlots[slot] = assignment.Combatant.Id
	self:_ensureOwnerValue(slot, self:GetOwnerColor(slot))
	return slot
end

function TeamManager._place(self: TeamManager, combatants: { Combatant }, assignments: { [number]: TeamId }?)
	local ordered = table.clone(combatants)
	table.sort(ordered, balanceOrder)

	if self._teamType == "FreeForAll" then
		for _, combatant in ordered do
			local assignment = self._assignments[combatant.Id]
			if assignment ~= nil then
				self:_apply(assignment, 0, self:_slotFor(assignment))
			end
		end
		return
	end

	local placing: { [CombatantId]: boolean } = {}
	for _, combatant in ordered do
		placing[combatant.Id] = true
	end
	-- Only roster members count once a roster exists (Chat 28): spectators never skew the teams.
	local pool = self._roster
	local counts: { number } = table.create(self._teamCount, 0)
	for id, assignment in self._assignments do
		local counted = pool == nil or pool[id] == true
		if counted and not placing[id] and assignment.TeamId >= 1 and assignment.TeamId <= self._teamCount then
			counts[assignment.TeamId] += 1
		end
	end

	local planned: { [CombatantId]: TeamId } = {}
	local remaining: { Combatant } = {}
	for _, combatant in ordered do
		local wanted: number? = nil
		local player = combatant.Player
		if assignments ~= nil and player ~= nil then
			local requested = assignments[player.UserId]
			if isInteger(requested) and requested >= 1 and requested <= self._teamCount then
				wanted = requested
			end
		end
		if wanted ~= nil then
			planned[combatant.Id] = wanted
			counts[wanted] += 1
		else
			table.insert(remaining, combatant)
		end
	end
	for _, combatant in remaining do
		local best = 1
		for teamId = 2, self._teamCount do
			if counts[teamId] < counts[best] then
				best = teamId
			end
		end
		planned[combatant.Id] = best
		counts[best] += 1
	end

	for _, combatant in ordered do
		local assignment = self._assignments[combatant.Id]
		local teamId = planned[combatant.Id]
		if assignment ~= nil and teamId ~= nil then
			self:_apply(assignment, teamId, teamId)
		end
	end
end

function TeamManager._apply(self: TeamManager, assignment: Assignment, teamId: TeamId, ownerId: PaintOwnerId)
	if assignment.TeamId == teamId and assignment.OwnerId == ownerId then
		return
	end
	assignment.TeamId = teamId
	assignment.OwnerId = ownerId
	local handler = self._onChanged
	if handler ~= nil then
		handler(assignment.Combatant, teamId, ownerId)
	end
end

function TeamManager._ensureOwnerValue(self: TeamManager, ownerId: PaintOwnerId, color: Color3)
	local folder = self._ownersFolder
	if folder == nil then
		return
	end
	local value = ensureChild(folder, "Color3Value", tostring(ownerId)) :: Color3Value
	value.Value = color
end

-- Reconciles ReplicatedStorage.Teams / PaintOwners in place (listeners keep their instances).
function TeamManager._syncReplication(self: TeamManager)
	local root = self._root
	if root == nil then
		return
	end
	local teams = ensureChild(root, "Folder", INSTANCES.TeamsFolder)
	local owners = ensureChild(root, "Folder", INSTANCES.PaintOwnersFolder)
	self._teamsFolder = teams
	self._ownersFolder = owners

	local wantedTeams: { [string]: boolean } = {}
	local wantedOwners: { [string]: boolean } = {}
	if self._teamType == "Teams" then
		for teamId = 1, self._teamCount do
			local name = tostring(teamId)
			wantedTeams[name] = true
			wantedOwners[name] = true
			local folder = ensureChild(teams, "Folder", name)
			folder:SetAttribute(TEAM_ATTRIBUTES.TeamId, teamId)
			folder:SetAttribute(TEAM_ATTRIBUTES.DisplayName, self._palette.Names[teamId])
			folder:SetAttribute(TEAM_ATTRIBUTES.Color, self._palette.Colors[teamId])
			self:_ensureOwnerValue(teamId, self._palette.Colors[teamId])
		end
	else
		for slot in self._ownerSlots do
			wantedOwners[tostring(slot)] = true
		end
	end
	for _, child in teams:GetChildren() do
		if not wantedTeams[child.Name] then
			child:Destroy()
		end
	end
	for _, child in owners:GetChildren() do
		if not wantedOwners[child.Name] then
			child:Destroy()
		end
	end
end

-- Removes the replicated folders this manager created or adopted.
function TeamManager.Destroy(self: TeamManager)
	local teams, owners = self._teamsFolder, self._ownersFolder
	self._teamsFolder = nil
	self._ownersFolder = nil
	if teams ~= nil then
		teams:Destroy()
	end
	if owners ~= nil then
		owners:Destroy()
	end
	self._assignments = {}
	self._ownerSlots = {}
end

return TeamManager

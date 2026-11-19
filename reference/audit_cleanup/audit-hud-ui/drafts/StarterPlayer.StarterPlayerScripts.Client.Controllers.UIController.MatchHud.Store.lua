--!strict
--[[
	Store — the match HUD's view of the world, fed by Bindings (replicated records, team / ink colours,
	match attributes, the local player's attributes and server messages). Pure data, no Instances: the
	screens read it every frame and redraw only what changed (the version counters tell them).

	* Combatants: one entry per ReplicatedStorage.Combatants record (Keys.CombatantAttributes). An entry
	  survives its record (Present = false) so the kill feed and the results can still name a leaver.
	* Teams / owners: names and ink colours (the colour-blind remap writes the same values on this client,
	  so following them respects the setting).
	* Match: Keys.MatchAttributes + MatchStateChanged (+ Data.ScoreLimit) + MatchScoreUpdated team scores.
	* Rotation: the latest RotationStateChanged (Chat 31); Player: Deployed / LoadoutIndex / CombatantId.
	  (2026-10-22, map voting D1) A match server's vote state (Source "Match", MatchVote) never sets Deployed.
	* VoteAnswer: (2026-10-22, map voting B11) the server's latest answer to RequestMapVote (Notify MapVote).
	* Results / Reward / Profile: MatchResults, RewardGranted, PlayerDataSync.
	Versions: Version (anything), RosterVersion (names, teams, presence, kills / deaths / assists),
	ColorVersion (team or ink colours),
	ScoresVersion ((2026-11-12) MatchScoreUpdated and score clears: the CTF board's captures), StreakVersion ((2026-11-12)
	the Streak attribute).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Theme = require(script.Parent.Parent.Theme)

type MatchResults = MatchTypes.MatchResults

local ATTR = Keys.CombatantAttributes
-- (titles build, helper B2, 2026-10-12; reference/titles/build/CONTRACT.md §5) the equipped title on a record
-- ("TitleId" until Keys.CombatantAttributes has it)
local TITLE_ID: string = (ATTR :: any).TitleId or "TitleId"
-- (2026-10-16, GameplayHUDNew) the grenade cooldown's record attribute (BombService; "GrenadeLockedUntil" until Keys has it)
local GRENADE_LOCKED: string = (ATTR :: any).GrenadeLockedUntil or "GrenadeLockedUntil"
-- (2026-10-21, FinalGameplayHUD D11) the live splat streak's record attribute (MatchMachine; "Streak" until Keys has it)
local STREAK: string = (ATTR :: any).Streak or "Streak"

export type Combatant = {
	Id: number,
	Present: boolean,
	Order: number, -- first-seen order (stable tie-break for display)
	Name: string,
	Kind: string,
	UserId: number,
	AvatarUserId: number,
	TeamId: number,
	PaintOwnerId: number,
	Alive: boolean,
	RespawnAt: number?, -- the automatic respawn (ServerTime)
	RespawnReadyAt: number?, -- (2026-10-11, respawn grace) the death screen's countdown ends, RESPAWN NOW from here
	State: number, -- (2026-10-06) CharacterState id (EnemyBars: no bar over an enemy swimming in its ink)
	HP: number,
	MaxHP: number,
	Ink: number,
	MaxInk: number,
	Kills: number,
	Deaths: number,
	Assists: number,
	Streak: number, -- (2026-10-21, FinalGameplayHUD D11) splats in a row this match (0 after a splat)
	SpecialCharge: number,
	SpecialReady: boolean,
	SpecialLockedUntil: number, -- (2026-10-07) ServerTime the special stays locked until (0: never locked)
	GrenadeLockedUntil: number, -- (2026-10-16, GameplayHUDNew) ServerTime the grenade's 10 s cooldown ends (BombService; 0: none)
	SpecialId: string,
	WeaponId: string,
	SubWeaponId: string,
	ActiveSlot: number?,
	Ammo: number?,
	MagSize: number?,
	Reloading: boolean,
	ReloadEndsAt: number?,
	Weapons: { [number]: string }, -- slot 1 Primary, 2 Secondary, 3 Utility (wave H item ids)
	Skins: { [number]: string },
	TitleId: string, -- (titles build, 2026-10-12) the equipped title id ("": none); the TAB rows show it
}

export type MatchInfo = {
	MatchId: string?,
	Phase: string?,
	ModeId: string?,
	MapId: string?,
	PhaseEndsAt: number?,
	MatchEndsAt: number?,
	Overtime: boolean,
	OvertimeStartedAt: number?, -- (2026-10-21, FinalGameplayHUD D22) ServerTime the sudden death began (the clock counts up)
	ScoreLimit: number?,
	ScoresHidden: boolean,
	TeamScores: { [number]: number },
	CombatantScores: { [number]: number },
}

export type PlayerInfo = {
	CombatantId: number?,
	Deployed: boolean?, -- nil until RotationService (Chat 31) writes it
	LoadoutIndex: number?,
}

-- (2026-10-22, map voting B11 / D19) Notify { Kind = "MapVote", Data = { Ok, Reason?, OptionId?, MapId? } }, sanitised;
-- At = the os.clock() it arrived
export type VoteAnswer = { Ok: boolean, Reason: string?, OptionId: string?, MapId: string?, At: number }

export type Store = {
	Combatants: { [number]: Combatant },
	Teams: { [number]: { Name: string?, Color: Color3? } },
	Owners: { [number]: Color3 },
	Match: MatchInfo,
	Player: PlayerInfo,
	Rotation: NetTypes.RotationState?,
	RotationAt: number?, -- os.clock() of the last RotationStateChanged
	VoteAnswer: VoteAnswer?, -- (2026-10-22, map voting) the latest Notify MapVote
	Results: MatchResults?,
	Reward: NetTypes.RewardGranted?,
	Profile: { [string]: any }?,
	Version: number,
	RosterVersion: number,
	ColorVersion: number,
	ScoresVersion: number, -- (2026-11-12, audit client_ui_hud#22) MatchScoreUpdated arrivals and score clears
	StreakVersion: number, -- (2026-11-12, audit client_ui_hud#1) the Streak attribute's changes (the Final HUD's streak lines)
	_order: number,

	Get: (self: Store, id: number?) -> Combatant?,
	Ensure: (self: Store, id: number) -> Combatant,
	ApplyAttribute: (self: Store, id: number, name: string, value: any) -> boolean,
	MarkRemoved: (self: Store, id: number) -> (),
	Local: (self: Store) -> Combatant?,
	LocalTeam: (self: Store) -> number,
	Participants: (self: Store) -> { Combatant },
	Name: (self: Store, id: number?) -> string,
	TeamOf: (self: Store, id: number?) -> number,
	SetTeam: (self: Store, teamId: number, name: string?, color: Color3?) -> (),
	SetOwnerColor: (self: Store, ownerId: number, color: Color3?) -> (),
	TeamName: (self: Store, teamId: number) -> string,
	TeamColor: (self: Store, teamId: number) -> Color3,
	InkColor: (self: Store, id: number?) -> Color3,
	SetMatchAttribute: (self: Store, name: string, value: any) -> boolean,
	SetPlayerAttribute: (self: Store, name: string, value: any) -> (),
	OnMatchState: (self: Store, payload: NetTypes.MatchStateChanged) -> (),
	OnScores: (self: Store, payload: NetTypes.MatchScoreUpdated) -> { [number]: number },
	OnRotation: (self: Store, state: NetTypes.RotationState, clock: number) -> (),
	OnVoteAnswer: (self: Store, data: { [string]: any }, clock: number) -> VoteAnswer, -- (2026-10-22, map voting)
	Clear: (self: Store) -> (),
}

local StoreModule = {}

local DEFAULT_TEAM_NAMES: { [number]: string } = { [1] = "Alpha", [2] = "Bravo" }
local SLOT_WEAPON: { [string]: number } = {
	[ATTR.WeaponPrimary] = 1,
	[ATTR.WeaponSecondary] = 2,
	[ATTR.WeaponUtility] = 3,
}
local SLOT_SKIN: { [string]: number } = {
	[ATTR.SkinPrimary] = 1,
	[ATTR.SkinSecondary] = 2,
	[ATTR.SkinUtility] = 3,
}
-- Attributes that change what the kill bar / results / names show.
local ROSTER_FIELDS: { [string]: boolean } = {
	[ATTR.DisplayName] = true,
	[ATTR.TeamId] = true,
	[ATTR.Kills] = true,
	[ATTR.Deaths] = true,
	[ATTR.Assists] = true,
	[ATTR.AvatarUserId] = true,
	[ATTR.UserId] = true,
	[ATTR.Alive] = true,
	[TITLE_ID] = true, -- (titles build, 2026-10-12) the TAB rows show titles
}

local function num(value: any): number?
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return nil
end

local function str(value: any): string?
	return if type(value) == "string" then value else nil
end

local function fallbackColor(teamId: number): Color3
	if teamId == 1 then
		return Theme.Color.AlphaFallback
	elseif teamId == 2 then
		return Theme.Color.BravoFallback
	end
	return Theme.Color.Neutral
end

local function newCombatant(id: number, order: number): Combatant
	return {
		Id = id,
		Present = true,
		Order = order,
		Name = "",
		Kind = "Player",
		UserId = 0,
		AvatarUserId = 0,
		TeamId = 0,
		PaintOwnerId = 0,
		Alive = true,
		RespawnAt = nil,
		RespawnReadyAt = nil,
		State = 0,
		HP = 200,
		MaxHP = 200,
		Ink = 100,
		MaxInk = 100,
		Kills = 0,
		Deaths = 0,
		Assists = 0,
		Streak = 0,
		SpecialCharge = 0,
		SpecialReady = false,
		SpecialLockedUntil = 0,
		GrenadeLockedUntil = 0,
		SpecialId = "",
		WeaponId = "",
		SubWeaponId = "",
		ActiveSlot = nil,
		Ammo = nil,
		MagSize = nil,
		Reloading = false,
		ReloadEndsAt = nil,
		Weapons = {},
		Skins = {},
		TitleId = "",
	}
end

-- Writes one record attribute into `entry`; true when a field changed.
local function apply(entry: Combatant, name: string, value: any): boolean
	local target = entry :: any
	local function set(field: string, new: any): boolean
		if target[field] == new then
			return false
		end
		target[field] = new
		return true
	end
	if name == ATTR.DisplayName then
		return set("Name", str(value) or "")
	elseif name == ATTR.Kind then
		return set("Kind", str(value) or "Player")
	elseif name == ATTR.UserId then
		return set("UserId", num(value) or 0)
	elseif name == ATTR.AvatarUserId then
		return set("AvatarUserId", num(value) or 0)
	elseif name == ATTR.TeamId then
		return set("TeamId", num(value) or 0)
	elseif name == ATTR.PaintOwnerId then
		return set("PaintOwnerId", num(value) or 0)
	elseif name == ATTR.Alive then
		return set("Alive", value ~= false)
	elseif name == ATTR.RespawnAt then
		return set("RespawnAt", num(value))
	elseif name == ATTR.RespawnReadyAt then
		return set("RespawnReadyAt", num(value)) -- (2026-10-11)
	elseif name == ATTR.State then
		return set("State", num(value) or 0)
	elseif name == ATTR.HP then
		return set("HP", num(value) or 0)
	elseif name == ATTR.MaxHP then
		local max = num(value)
		return set("MaxHP", if max ~= nil and max > 0 then max else 200)
	elseif name == ATTR.Ink then
		return set("Ink", num(value) or 0)
	elseif name == ATTR.MaxInk then
		local max = num(value)
		return set("MaxInk", if max ~= nil and max > 0 then max else 100)
	elseif name == ATTR.Kills then
		return set("Kills", num(value) or 0)
	elseif name == ATTR.Deaths then
		return set("Deaths", num(value) or 0)
	elseif name == ATTR.Assists then
		return set("Assists", num(value) or 0)
	elseif name == STREAK then
		return set("Streak", num(value) or 0) -- (2026-10-21, FinalGameplayHUD D11)
	elseif name == ATTR.SpecialCharge then
		return set("SpecialCharge", math.clamp(num(value) or 0, 0, 1))
	elseif name == ATTR.SpecialReady then
		return set("SpecialReady", value == true)
	elseif name == ATTR.SpecialLockedUntil then
		return set("SpecialLockedUntil", num(value) or 0)
	elseif name == ATTR.SpecialId then
		return set("SpecialId", str(value) or "")
	elseif name == ATTR.WeaponId then
		return set("WeaponId", str(value) or "")
	elseif name == ATTR.SubWeaponId then
		return set("SubWeaponId", str(value) or "")
	elseif name == ATTR.ActiveSlot then
		local slot = num(value)
		return set("ActiveSlot", if slot ~= nil then math.clamp(math.floor(slot), 1, 3) else nil)
	elseif name == ATTR.Ammo then
		return set("Ammo", num(value))
	elseif name == ATTR.MagSize then
		return set("MagSize", num(value))
	elseif name == ATTR.Reloading then
		return set("Reloading", value == true)
	elseif name == ATTR.ReloadEndsAt then
		return set("ReloadEndsAt", num(value))
	end
	if name == TITLE_ID then
		return set("TitleId", str(value) or "") -- (titles build, 2026-10-12)
	end
	if name == GRENADE_LOCKED then
		return set("GrenadeLockedUntil", num(value) or 0) -- (2026-10-16, GameplayHUDNew)
	end
	local slot = SLOT_WEAPON[name]
	if slot ~= nil then
		local id = str(value) or ""
		if entry.Weapons[slot] == id then
			return false
		end
		entry.Weapons[slot] = id
		return true
	end
	local skinSlot = SLOT_SKIN[name]
	if skinSlot ~= nil then
		local id = str(value) or ""
		if entry.Skins[skinSlot] == id then
			return false
		end
		entry.Skins[skinSlot] = id
		return true
	end
	return false
end

function StoreModule.new(): Store
	local store: Store
	store = {
		Combatants = {},
		Teams = {},
		Owners = {},
		Match = {
			MatchId = nil,
			Phase = nil,
			ModeId = nil,
			MapId = nil,
			PhaseEndsAt = nil,
			MatchEndsAt = nil,
			Overtime = false,
			ScoreLimit = nil,
			ScoresHidden = false,
			TeamScores = {},
			CombatantScores = {},
		},
		Player = { CombatantId = nil, Deployed = nil, LoadoutIndex = nil },
		Rotation = nil,
		RotationAt = nil,
		VoteAnswer = nil,
		Results = nil,
		Reward = nil,
		Profile = nil,
		Version = 0,
		RosterVersion = 0,
		ColorVersion = 0,
		ScoresVersion = 0,
		StreakVersion = 0,
		_order = 0,

		Get = function(self: Store, id: number?): Combatant?
			if id == nil then
				return nil
			end
			return self.Combatants[id]
		end,
		Ensure = function(self: Store, id: number): Combatant
			local entry = self.Combatants[id]
			if entry == nil then
				self._order += 1
				entry = newCombatant(id, self._order)
				self.Combatants[id] = entry
				self.RosterVersion += 1
				self.Version += 1
			end
			local found = entry :: Combatant
			if not found.Present then
				found.Present = true
				self.RosterVersion += 1
				self.Version += 1
			end
			return found
		end,
		ApplyAttribute = function(self: Store, id: number, name: string, value: any): boolean
			local entry = self:Ensure(id)
			local changed = apply(entry, name, value)
			if changed then
				self.Version += 1
				if ROSTER_FIELDS[name] then
					self.RosterVersion += 1
				end
				if name == ATTR.TeamId or name == ATTR.PaintOwnerId then
					self.ColorVersion += 1
				end
				if name == STREAK then
					self.StreakVersion += 1 -- (2026-11-12, audit client_ui_hud#1) Streak is no roster field: its own counter
				end
			end
			return changed
		end,
		MarkRemoved = function(self: Store, id: number)
			local entry = self.Combatants[id]
			if entry ~= nil and entry.Present then
				entry.Present = false
				self.RosterVersion += 1
				self.Version += 1
			end
		end,
		Local = function(self: Store): Combatant?
			local id = self.Player.CombatantId
			local entry = if id ~= nil then self.Combatants[id] else nil
			return if entry ~= nil and entry.Present then entry else nil
		end,
		LocalTeam = function(self: Store): number
			local entry = self:Local()
			return if entry ~= nil then entry.TeamId else 0
		end,
		Participants = function(self: Store): { Combatant }
			local list: { Combatant } = {}
			for _, entry in self.Combatants do
				if entry.Present and entry.TeamId > 0 then
					table.insert(list, entry)
				end
			end
			table.sort(list, function(a: Combatant, b: Combatant): boolean
				return a.Order < b.Order
			end)
			return list
		end,
		Name = function(self: Store, id: number?): string
			local entry = if id ~= nil then self.Combatants[id] else nil
			if entry ~= nil and entry.Name ~= "" then
				return entry.Name
			end
			return if id ~= nil then "Player " .. tostring(id) else ""
		end,
		TeamOf = function(self: Store, id: number?): number
			local entry = if id ~= nil then self.Combatants[id] else nil
			return if entry ~= nil then entry.TeamId else 0
		end,
		SetTeam = function(self: Store, teamId: number, name: string?, color: Color3?)
			local existing = self.Teams[teamId]
			local currentName: string? = if existing ~= nil then existing.Name else nil
			local currentColor: Color3? = if existing ~= nil then existing.Color else nil
			local newName = if name ~= nil and name ~= "" then name else currentName
			local newColor = if color ~= nil then color else currentColor
			if newName == currentName and newColor == currentColor then
				return
			end
			if newColor ~= currentColor then
				self.ColorVersion += 1
			end
			self.Teams[teamId] = { Name = newName, Color = newColor }
			self.RosterVersion += 1
			self.Version += 1
		end,
		SetOwnerColor = function(self: Store, ownerId: number, color: Color3?)
			local previous: Color3? = self.Owners[ownerId]
			if previous == color then
				return
			end
			(self.Owners :: any)[ownerId] = color
			self.ColorVersion += 1
			self.Version += 1
		end,
		TeamName = function(self: Store, teamId: number): string
			local info = self.Teams[teamId]
			if info ~= nil and info.Name ~= nil then
				return info.Name
			end
			return DEFAULT_TEAM_NAMES[teamId] or ("Team " .. tostring(teamId))
		end,
		TeamColor = function(self: Store, teamId: number): Color3
			local info = self.Teams[teamId]
			if info ~= nil and info.Color ~= nil then
				return info.Color
			end
			return self.Owners[teamId] or fallbackColor(teamId)
		end,
		InkColor = function(self: Store, id: number?): Color3
			local entry = if id ~= nil then self.Combatants[id] else nil
			if entry == nil then
				return Theme.Color.Neutral
			end
			local owner: Color3? = self.Owners[entry.PaintOwnerId]
			if owner ~= nil then
				return owner
			end
			if entry.TeamId ~= 0 then
				return self:TeamColor(entry.TeamId)
			end
			return fallbackColor(entry.PaintOwnerId)
		end,
		SetMatchAttribute = function(self: Store, name: string, value: any): boolean
			local match = self.Match
			local MATCH = Keys.MatchAttributes
			local before: any
			if name == MATCH.MatchId then
				before = match.MatchId
				match.MatchId = if type(value) == "string" and value ~= "" then value else nil
				-- (2026-11-12, audit client_ui_hud#14) a new match: entries whose record went before it leave the store (ids are never
				-- reused, so every bot and leaver of the session would stay); within a match they still name a leaver
				if match.MatchId ~= nil and before ~= match.MatchId then
					local pruned = false
					for id, entry in self.Combatants do
						if not entry.Present then
							self.Combatants[id] = nil
							pruned = true
						end
					end
					if pruned then
						self.RosterVersion += 1
						self.Version += 1
					end
				end
				return before ~= match.MatchId
			elseif name == MATCH.MatchPhase then
				before = match.Phase
				match.Phase = if type(value) == "string" and value ~= "" then value else nil
				return before ~= match.Phase
			elseif name == MATCH.ModeId then
				before = match.ModeId
				match.ModeId = if type(value) == "string" and value ~= "" then value else nil
				return before ~= match.ModeId
			elseif name == MATCH.MapId then
				before = match.MapId
				match.MapId = if type(value) == "string" and value ~= "" then value else nil
				return before ~= match.MapId
			elseif name == MATCH.PhaseEndsAt then
				-- (2026-11-12, audit client_ui_hud#59) end-time changes are changes too (Bindings bumps Version on them)
				before = match.PhaseEndsAt
				match.PhaseEndsAt = num(value)
				return before ~= match.PhaseEndsAt
			elseif name == MATCH.MatchEndsAt then
				before = match.MatchEndsAt
				match.MatchEndsAt = num(value)
				return before ~= match.MatchEndsAt
			end
			return false
		end,
		SetPlayerAttribute = function(self: Store, name: string, value: any)
			local PLAYER = Keys.PlayerAttributes
			if name == PLAYER.CombatantId then
				self.Player.CombatantId = num(value)
			elseif name == PLAYER.Deployed then
				self.Player.Deployed = if type(value) == "boolean" then value else nil
			elseif name == PLAYER.LoadoutIndex then
				self.Player.LoadoutIndex = num(value)
			end
			self.RosterVersion += 1
			self.Version += 1
		end,
		OnMatchState = function(self: Store, payload: NetTypes.MatchStateChanged)
			local match = self.Match
			if match.MatchId ~= payload.MatchId then
				table.clear(match.TeamScores)
				table.clear(match.CombatantScores)
				self.ScoresVersion += 1 -- (2026-11-12, audit client_ui_hud#22)
			end
			match.Overtime = payload.Overtime == true
			local data: { [string]: any } = if type(payload.Data) == "table" then payload.Data else {}
			-- (2026-10-21, FinalGameplayHUD D22) when the sudden death began, so the clock can count up through it
			match.OvertimeStartedAt = if match.Overtime then num(data.OvertimeStartedAt) else nil
			local limit = num(data.ScoreLimit)
			match.ScoreLimit = if limit ~= nil and limit >= 1 then limit else nil
			if type(data.HideScore) == "boolean" then
				match.ScoresHidden = data.HideScore
			end
			local MATCH = Keys.MatchAttributes
			self:SetMatchAttribute(MATCH.MatchId, payload.MatchId)
			self:SetMatchAttribute(MATCH.MatchPhase, payload.Phase)
			self:SetMatchAttribute(MATCH.ModeId, payload.ModeId)
			self:SetMatchAttribute(MATCH.MapId, payload.MapId)
			self:SetMatchAttribute(MATCH.PhaseEndsAt, payload.PhaseEndsAt)
			self:SetMatchAttribute(MATCH.MatchEndsAt, payload.MatchEndsAt)
			self.Version += 1
		end,
		-- Returns the per-combatant score increase of this update (for points pop-ups).
		OnScores = function(self: Store, payload: NetTypes.MatchScoreUpdated): { [number]: number }
			local match = self.Match
			match.ScoresHidden = payload.Hidden == true
			for _, entry in payload.Teams do
				local id, score = num(entry.Id), num(entry.Score)
				if id ~= nil and score ~= nil then
					match.TeamScores[id] = score
				end
			end
			local gains: { [number]: number } = {}
			local combatants: { NetTypes.ScoreEntry } = if type(payload.Combatants) == "table" then payload.Combatants else {}
			for _, entry in combatants do
				local id, score = num(entry.Id), num(entry.Score)
				if id ~= nil and score ~= nil then
					local before = match.CombatantScores[id]
					if before ~= nil and score > before then
						gains[id] = score - before
					end
					match.CombatantScores[id] = score
				end
			end
			self.Version += 1
			self.ScoresVersion += 1 -- (2026-11-12, audit client_ui_hud#22)
			return gains
		end,
		OnRotation = function(self: Store, state: NetTypes.RotationState, clock: number)
			self.Rotation = state
			self.RotationAt = clock
			-- (2026-10-22, map voting D1) a match server's vote (Source "Match") says nothing about the lobby's Deployed
			if type(state.Deployed) == "boolean" and (state :: any).Source ~= "Match" then
				self.Player.Deployed = state.Deployed
			end
			self.RosterVersion += 1
			self.Version += 1
		end,
		-- (2026-10-22, map voting B11 / D19) the server's answer to RequestMapVote (Bindings: Notify MapVote)
		OnVoteAnswer = function(self: Store, data: { [string]: any }, clock: number): VoteAnswer
			local answer: VoteAnswer = {
				Ok = data.Ok == true,
				Reason = str(data.Reason),
				OptionId = str(data.OptionId),
				MapId = str(data.MapId),
				At = clock,
			}
			self.VoteAnswer = answer
			self.Version += 1
			return answer
		end,
		Clear = function(self: Store)
			table.clear(self.Combatants)
			table.clear(self.Teams)
			table.clear(self.Owners)
			self.Match = {
				MatchId = nil,
				Phase = nil,
				ModeId = nil,
				MapId = nil,
				PhaseEndsAt = nil,
				MatchEndsAt = nil,
				Overtime = false,
				ScoreLimit = nil,
				ScoresHidden = false,
				TeamScores = {},
				CombatantScores = {},
			}
			self.Player = { CombatantId = nil, Deployed = nil, LoadoutIndex = nil }
			self.Rotation = nil
			self.RotationAt = nil
			self.VoteAnswer = nil
			self.Results = nil
			self.Reward = nil
			self.Profile = nil
			self.ScoresVersion += 1
			self.Version += 1
			self.RosterVersion += 1
			self.ColorVersion += 1
		end,
	}
	return store
end

return StoreModule

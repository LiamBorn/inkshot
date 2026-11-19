--!strict
--[[
	FeedModel — the top-right kill feed (Hypershot style: killer, the icon of what made the kill, victim) for
	every elimination of the round, the viewer's own included (they are highlighted). No headshot marks: a
	row says WHO splatted WHOM WITH WHAT (user decision 2026-10-04, Chat 42).

	`describe` turns a CombatantEliminated payload into a line (nil for silent system removals). Every line is
	complete (Chat 42, the user's live-session bugs: a row with an empty killer and no icon, rows without an
	icon for special kills):
	  * names come from the event first (`KillerName` / `VictimName`, written by the server at the splat, so a
	    bot removed right after its kill or a player who left still has a name), then from the HUD's own cache
	    of records (MatchHud Store entries outlive their records), never an empty string;
	  * a splat nobody caused (the sea / a kill volume / a fall with nobody to credit) names its cause on the
	    killer side in neutral grey ("The sea") with a skull: the victim alone with an environment icon;
	  * the icon is the weapon's model (ReplicatedStorage.WeaponModels: the guns and the Ink Grenade) or a
	    UI/Icons pictogram: specials (Ink Tempest, Tidal Slam), bombs without a model, retired weapons
	    without a model, the environment (skull), enemy ink (droplet), anything unknown (skull).
	`new()` is a queue that keeps at most MaxItems lines for Lifetime seconds each (oldest dropped first).
	Pure: no Instances.
	(2026-10-19, user request: the "Trythis" HUD, reference/gameplay_hud_trythis/PLAN.md §6 K5 / D15) Event lines for the
	strip feed (GameplayScreen:OnFeedEvent, only on a KillFeed with FeedStyle = "Strip"): `eventLine` makes a line whose
	Event = { Kind, Text, Key } names a player and what happened, in the same queue as the kills:
	  Special  a teammate's special became ready: "OKKO" + "TIDAL SLAM READY" (SpecialConfig's DisplayName in capitals)
	  Flag     a CTF flag banner (Notify "Banner", CaptureTheFlagMode): "FROND" + "TOOK YOUR FLAG" / "TOOK THE FLAG",
	           "DROPPED ...", "CAPTURED ...", "RETURNED ..."; a flag that went home by itself names its team ("Lime" +
	           "FLAG RETURNED")
	Key says which event it is (the same event twice within GameplayScreen.FeedEventRepeat s is one row).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig) -- (2026-10-19, Trythis D15) the specials' names
local Icons = require(script.Parent.Parent.Parent.UI.Icons)

type EliminationEvent = CombatTypes.EliminationEvent

-- What made the kill: decides the icon (model or pictogram) and, without a killer, the cause text.
export type IconKind = "Weapon" | "Bomb" | "Special" | "Environment" | "EnemyInk" | "Unknown"

export type Line = {
	KillerId: number?,
	-- The killer's name; a splat nobody caused shows its cause here ("The sea"). Never "".
	KillerName: string,
	KillerTeam: number, -- 0 = neutral (no killer: grey)
	HasKiller: boolean,
	VictimId: number,
	VictimName: string, -- never ""
	VictimTeam: number,
	IconKind: IconKind,
	IconId: string?, -- the weapon / sub / special id behind the icon (nil for causes)
	ModelId: string?, -- ReplicatedStorage.WeaponModels.<ModelId> to draw, when the source has a model
	Pictogram: string, -- the UI/Icons pictogram drawn when there is no model (always a known icon)
	Mine: boolean, -- the viewer splatted, was splatted or assisted
	-- (2026-10-19, Trythis D15) an event line (eventLine): the player is the Killer side, Text says what happened
	Event: EventInfo?,
}

export type EventInfo = {
	Kind: string, -- "Special" | "Flag"
	Text: string, -- "TIDAL SLAM READY", "TOOK YOUR FLAG"
	Key: string, -- which event ("Special:<id>:<special>", "Flag:<banner id>:<actor id>:<flag team>")
}

export type Item = Line & { Id: number, CreatedAt: number }

export type Queue = {
	MaxItems: number,
	Lifetime: number,
	Push: (self: Queue, line: Line, now: number) -> (Item, Item?),
	Step: (self: Queue, now: number) -> { Item },
	GetItems: (self: Queue) -> { Item },
	Clear: (self: Queue) -> (),
	_items: { Item },
	_nextId: number,
}

-- The HUD's cache of combatants (MatchHud Store): names and teams outlive the records.
export type Lookup = {
	Name: (id: number) -> string,
	Team: (id: number) -> number,
	TeamName: ((teamId: number) -> string)?, -- (2026-10-19, Trythis D15) a flag that went home by itself names its team
}

local FeedModel = {}

FeedModel.MaxItems = 5
FeedModel.Lifetime = 6

-- Killer-side text of a splat nobody caused (INKWAVE's death card: "the sea" / "enemy ink").
FeedModel.Causes = table.freeze({
	Environment = "The sea",
	EnemyInk = "Enemy ink",
	Unknown = "Splatted",
})

-- Pictograms of the causes (UI/Icons; the splatted card uses the same ones).
local CAUSE_PICTOGRAMS: { [string]: string } = {
	Environment = "Skull",
	EnemyInk = "Droplet",
	Unknown = "Skull",
}

local function text(value: any): string?
	return if type(value) == "string" and value ~= "" then value else nil
end

-- A name for `id`: the event's (the server's, at the splat), else the HUD cache's, else "Player <id>".
function FeedModel.nameOf(id: number, fromEvent: any, lookup: Lookup): string
	local name = text(fromEvent)
	if name ~= nil then
		return name
	end
	local ok, cached = pcall(lookup.Name, id)
	if ok and type(cached) == "string" and cached ~= "" then
		return cached
	end
	return "Player " .. tostring(id)
end

-- The WeaponModels model of a sub weapon (SubWeaponConfig Visual.Model, else its id).
local function subModel(subId: string): string
	local entry = (SubWeaponConfig.Subs :: any)[subId]
	local visual = if type(entry) == "table" then entry.Visual else nil
	local model = if type(visual) == "table" then text(visual.Model) else nil
	return model or subId
end

--[[
	What made the kill -> (kind, id, model, pictogram): the source kind's own id first (Special -> SpecialId,
	Bomb -> SubWeaponId, Weapon -> WeaponId), the causes (Environment: the sea / kill volumes / falls, credited
	or not; EnemyInk), then whatever id the event carries; nothing at all = Unknown (skull).
]]
function FeedModel.iconFor(event: EliminationEvent): (IconKind, string?, string?, string)
	local kind = event.SourceKind
	local special = text(event.SpecialId)
	local sub = text(event.SubWeaponId)
	local weapon = text(event.WeaponId)
	if kind == "Special" and special ~= nil then
		return "Special", special, nil, Icons.forSpecial(special)
	elseif kind == "Bomb" and sub ~= nil then
		return "Bomb", sub, subModel(sub), "Bomb"
	elseif kind == "Environment" then
		return "Environment", nil, nil, CAUSE_PICTOGRAMS.Environment
	elseif kind == "EnemyInk" then
		return "EnemyInk", nil, nil, CAUSE_PICTOGRAMS.EnemyInk
	elseif weapon ~= nil then
		return "Weapon", weapon, weapon, Icons.forWeapon(weapon)
	elseif sub ~= nil then
		return "Bomb", sub, subModel(sub), "Bomb"
	elseif special ~= nil then
		return "Special", special, nil, Icons.forSpecial(special)
	end
	return "Unknown", nil, nil, CAUSE_PICTOGRAMS.Unknown
end

function FeedModel.describe(event: EliminationEvent, lookup: Lookup, localId: number?): Line?
	if event.SourceKind == "System" then
		return nil
	end
	local killerId = event.KillerId
	if killerId == event.VictimId then
		killerId = nil -- self-splat: no killer column
	end
	local hasKiller = killerId ~= nil
	local kind: IconKind, iconId: string?, modelId: string?, pictogram: string = FeedModel.iconFor(event)
	local killerName: string
	if killerId ~= nil then
		killerName = FeedModel.nameOf(killerId, event.KillerName, lookup)
	else
		local causeKey = if kind == "Environment" or kind == "EnemyInk" then kind else "Unknown"
		killerName = (FeedModel.Causes :: any)[causeKey]
	end
	local assisted = false
	if localId ~= nil and type(event.AssistIds) == "table" then
		assisted = table.find(event.AssistIds, localId) ~= nil
	end
	local function team(id: number): number
		local ok, value = pcall(lookup.Team, id)
		return if ok and type(value) == "number" then value else 0
	end
	return {
		KillerId = killerId,
		KillerName = killerName,
		KillerTeam = if killerId ~= nil then team(killerId) else 0,
		HasKiller = hasKiller,
		VictimId = event.VictimId,
		VictimName = FeedModel.nameOf(event.VictimId, event.VictimName, lookup),
		VictimTeam = team(event.VictimId),
		IconKind = kind,
		IconId = iconId,
		ModelId = modelId,
		Pictogram = pictogram,
		Mine = localId ~= nil and (event.VictimId == localId or killerId == localId or assisted),
	}
end

local function push(self: Queue, line: Line, now: number): (Item, Item?)
	self._nextId += 1
	local item: Item = table.clone(line) :: any
	item.Id = self._nextId
	item.CreatedAt = now
	table.insert(self._items, item)
	local dropped: Item? = nil
	if #self._items > self.MaxItems then
		dropped = table.remove(self._items, 1)
	end
	return item, dropped
end

local function step(self: Queue, now: number): { Item }
	local expired: { Item } = {}
	local index = 1
	while index <= #self._items do
		local item = self._items[index]
		if now - item.CreatedAt >= self.Lifetime then
			table.insert(expired, table.remove(self._items, index) :: Item)
		else
			index += 1
		end
	end
	return expired
end

function FeedModel.new(maxItems: number?, lifetime: number?): Queue
	return {
		MaxItems = maxItems or FeedModel.MaxItems,
		Lifetime = lifetime or FeedModel.Lifetime,
		Push = push,
		Step = step,
		GetItems = function(self: Queue): { Item }
			return table.clone(self._items)
		end,
		Clear = function(self: Queue)
			table.clear(self._items)
		end,
		_items = {},
		_nextId = 0,
	}
end

------------------------------------------------------------------------------------------------
-- (2026-10-19, user request: the "Trythis" HUD; reference/gameplay_hud_trythis/PLAN.md §6 K5, D15;
-- build/feed/CHANGES.md) Event lines for the strip feed. Pure. Nothing above this section changed.
------------------------------------------------------------------------------------------------

-- A special's words: its DisplayName in capitals + " READY" ("TIDAL SLAM READY"); nil for an unknown special.
function FeedModel.specialText(specialId: string?): string?
	local id = text(specialId)
	if id == nil then
		return nil
	end
	local entry = (SpecialConfig.Specials :: any)[id]
	local name = if type(entry) == "table" then text(entry.DisplayName) else nil
	if name == nil then
		return nil
	end
	return string.upper(name :: string) .. " READY"
end

-- What a CTF banner's actor did, from the viewer's side (the flag of `flagTeamId`; `localTeam` = the viewer's team).
local FLAG_WORDS: { [string]: { Mine: string, Other: string } } = {
	FlagTaken = { Mine = "TOOK YOUR FLAG", Other = "TOOK THE FLAG" },
	FlagDropped = { Mine = "DROPPED YOUR FLAG", Other = "DROPPED THE FLAG" },
	FlagCaptured = { Mine = "CAPTURED YOUR FLAG", Other = "CAPTURED THE FLAG" },
	FlagReturned = { Mine = "RETURNED YOUR FLAG", Other = "RETURNED THEIR FLAG" },
}
FeedModel.FlagWords = FLAG_WORDS
FeedModel.FlagHome = "FLAG RETURNED" -- a flag that went home by itself (a timeout, lost at sea): "<team> FLAG RETURNED"

function FeedModel.flagText(id: string?, flagTeamId: number?, localTeam: number?): string?
	local words = if type(id) == "string" then FLAG_WORDS[id] else nil
	if words == nil then
		return nil
	end
	local mine = flagTeamId ~= nil and localTeam ~= nil and localTeam > 0 and flagTeamId == localTeam
	return if mine then words.Mine else words.Other
end

local function positive(value: any): number?
	return if type(value) == "number" and value == value and value > 0 and value < math.huge then value else nil
end

--[[
	An event as a feed line (nil when it can't be told): `event` is what MatchHud saw:
	  { Kind = "Special", CombatantId, SpecialId }                      a combatant's special became ready
	  { Kind = "Flag", Id, CombatantId?, TeamId?, FlagTeamId? }         a CTF Notify banner's Data
	The player (CombatantId) is the line's killer side (name and team from the event's lookup); IconKind "Unknown",
	no victim; Mine = false (an event row is never gold or red).
]]
function FeedModel.eventLine(event: { [string]: any }, lookup: Lookup, localTeam: number?): Line?
	if type(event) ~= "table" then
		return nil
	end
	local function team(id: number): number
		local ok, value = pcall(lookup.Team, id)
		return if ok and type(value) == "number" then value else 0
	end
	local kind = event.Kind
	local actor = positive(event.CombatantId)
	local name: string
	local teamId: number
	local words: string?
	local key: string
	if kind == "Special" then
		if actor == nil then
			return nil
		end
		words = FeedModel.specialText(event.SpecialId)
		name = FeedModel.nameOf(actor :: number, event.Name, lookup)
		teamId = team(actor :: number)
		key = string.format("Special:%d:%s", actor :: number, tostring(event.SpecialId))
	elseif kind == "Flag" then
		local flagTeam = positive(event.FlagTeamId)
		if actor ~= nil then
			words = FeedModel.flagText(event.Id, flagTeam, localTeam)
			name = FeedModel.nameOf(actor :: number, event.Name, lookup)
			teamId = team(actor :: number)
			if teamId <= 0 then
				teamId = positive(event.TeamId) or 0
			end
		elseif event.Id == "FlagReturned" and flagTeam ~= nil then
			-- nobody returned it (a timeout, or it fell where nothing can stand): the flag's team names it
			words = FeedModel.FlagHome
			local teamName: string? = nil
			if lookup.TeamName ~= nil then
				local ok, value = pcall(lookup.TeamName :: (number) -> string, flagTeam :: number)
				teamName = if ok then text(value) else nil
			end
			name = teamName or "Flag"
			teamId = flagTeam :: number
		else
			return nil
		end
		key = string.format("Flag:%s:%d:%d", tostring(event.Id), actor or 0, flagTeam or 0)
	else
		return nil
	end
	if words == nil then
		return nil
	end
	return {
		KillerId = actor,
		KillerName = name,
		KillerTeam = teamId,
		HasKiller = teamId > 0,
		VictimId = 0,
		VictimName = "",
		VictimTeam = 0,
		IconKind = "Unknown",
		IconId = nil,
		ModelId = nil,
		Pictogram = CAUSE_PICTOGRAMS.Unknown,
		Mine = false,
		Event = { Kind = kind :: string, Text = words :: string, Key = key },
	}
end

return FeedModel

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
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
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

return FeedModel

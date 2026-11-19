--!strict
--[[
	TitleService/TitleCore — the title rules over profiles and the TitleId attributes (titles build, helper A,
	2026-10-12; reference/titles/build/CONTRACT.md §2, §6; reference/titles/PLAN.md §4.1). No game services: TitleService
	wires it to DataService / InventoryService / ReplicatedStorage.Combatants, and specs build it over Data.Support's
	ProfileManager with fake players and a detached records folder.

	Ownership: a title is owned when its id is in the profile's OwnedCosmetics (ItemCatalog Slot "Title"; never
	auto-unlocked). The worn title is the profile's EquippedTitle (schema v7, "" = none).
	  :Load(player) -> string        on profile load: the developer rules (below), then publish. Returns the worn id.
	  :Get(player) -> string         the worn title ("" = none or not loaded)
	  :Owns(player, id) -> boolean   the id is a title in the profile's OwnedCosmetics
	  :Equip(player, id) -> (ok, why?)               "" = take it off; must own it; Developer only for developers
	  :Grant(player, id, source) -> (ok, why?)       adds it to OwnedCosmetics (idempotent; the Grant dependency =
	                                                 InventoryService:GrantItem), RequestSave
	  :GiveAndEquip(player, id, source) -> (ok, why?, granted)   Grant when missing, then Equip ("" = Equip(""))
	  :SetBotTitle(combatantId, id?) -> (ok, why?)   a bot record's TitleId (nil / "" = clear); this round only
	  :OnRecord(record)              a combatant record appeared: a player's record gets that player's title
	  :Forget(player)                the player left
	Reasons: NotLoaded | UnknownTitle | DevelopersOnly | NotOwned | NoRecord | NotABot | an Update reason.

	Developer rules (D5), on every Load: a developer (Options.IsDeveloper(UserId)) owns Developer and wears it while
	EquippedTitle is "" (they can switch, and "none" lasts until the next load); anyone else loses Developer from
	OwnedCosmetics and from EquippedTitle (whatever granted it). One profile write, only when something changes.

	Publishing (the only writer of both attributes): Player attribute Keys.PlayerAttributes.TitleId and every
	Combatants record whose Kind is "Player" and UserId is the player's get the worn id (nil when ""). Bot records are
	set only by SetBotTitle. OnChanged(player, id) runs when a player's published title changes (the first publish
	only when a title is worn).
	(2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/CONTRACT.md §4.6) The Inventory's
	EQUIP on a title (RequestEquipTitle, wired by TitleService):
	  :EquipRequest(player, payload) -> (ok, why?, data)   :Equip(payload.TitleId) ("" takes it off); a payload without a
	                                                 string TitleId is Malformed. data = the Notify EquipTitleResult's
	                                                 { TitleId, Ok, Reason? }
	  TitleCore.equipText(reason?) -> string?        a refusal as the line to show (the Notify's Text)
	Owner: titles build, helper A, 2026-10-12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig)

local NONE = TitleConfig.None
local DEVELOPER = TitleConfig.DeveloperId
local PLAYER_TITLE = Keys.PlayerAttributes.TitleId
local RECORD = Keys.CombatantAttributes

export type DataLike = {
	GetData: (player: any) -> any,
	Update: (player: any, mutator: (profile: any) -> ()) -> (boolean, string?),
	RequestSave: (player: any) -> (),
}

export type Options = {
	Data: DataLike,
	-- Grants a cosmetic (InventoryService:GrantItem). nil: TitleCore writes OwnedCosmetics itself.
	Grant: ((player: any, id: string, source: string) -> (boolean, string?))?,
	IsDeveloper: (userId: number) -> boolean,
	-- The combatant records folder (ReplicatedStorage.Combatants), or nil while it does not exist.
	Records: () -> Instance?,
	OnChanged: ((player: any, id: string) -> ())?,
	Log: any?,
}

type CoreData = {
	_data: DataLike,
	_grant: ((player: any, id: string, source: string) -> (boolean, string?))?,
	_isDeveloper: (userId: number) -> boolean,
	_records: () -> Instance?,
	_onChanged: ((player: any, id: string) -> ())?,
	_log: any?,
	_published: { [any]: string }, -- player -> the published id
	_byUser: { [number]: string }, -- UserId -> the published id (records of that user)
}

local TitleCore = {}
TitleCore.__index = TitleCore

export type Core = typeof(setmetatable({} :: CoreData, TitleCore))

function TitleCore.new(options: Options): Core
	local self: CoreData = {
		_data = options.Data,
		_grant = options.Grant,
		_isDeveloper = options.IsDeveloper,
		_records = options.Records,
		_onChanged = options.OnChanged,
		_log = options.Log,
		_published = {},
		_byUser = {},
	}
	return setmetatable(self, TitleCore)
end

local function info(self: Core, format: string, ...: any)
	local log = self._log
	if log ~= nil then
		log:Info(format, ...)
	end
end

local function userIdOf(player: any): number?
	local id = if type(player) == "table" or typeof(player) == "Instance" then player.UserId else nil
	return if type(id) == "number" then id else nil
end

-- A player's attribute write (a player that already left is skipped quietly).
local function setPlayerAttribute(player: any, value: string?)
	pcall(function()
		player:SetAttribute(PLAYER_TITLE, value)
	end)
end

local function ownedIn(data: any, id: string): boolean
	local list = if type(data) == "table" then data.OwnedCosmetics else nil
	return type(list) == "table" and table.find(list, id) ~= nil
end

local function storedTitle(data: any): string
	local id = if type(data) == "table" then data.EquippedTitle else nil
	return if type(id) == "string" then id else NONE
end

function TitleCore.IsDeveloper(self: Core, player: any): boolean
	local userId = userIdOf(player)
	return userId ~= nil and self._isDeveloper(userId) == true
end

-- Every record of `userId` (Kind "Player") gets `id` (nil attribute when "").
function TitleCore._writeRecords(self: Core, userId: number, id: string)
	local folder = self._records()
	if folder == nil then
		return
	end
	for _, record in folder:GetChildren() do
		if record:GetAttribute(RECORD.Kind) == "Player" and record:GetAttribute(RECORD.UserId) == userId then
			record:SetAttribute(RECORD.TitleId, if id == NONE then nil else id)
		end
	end
end

-- Publishes the worn id on the Player and the player's records; OnChanged when it changed.
function TitleCore._publish(self: Core, player: any, id: string)
	local previous = self._published[player]
	self._published[player] = id
	local userId = userIdOf(player)
	if userId ~= nil then
		self._byUser[userId] = id
	end
	setPlayerAttribute(player, if id == NONE then nil else id)
	if userId ~= nil then
		self:_writeRecords(userId, id)
	end
	local changed = if previous == nil then id ~= NONE else previous ~= id
	local onChanged = self._onChanged
	if changed and onChanged ~= nil then
		onChanged(player, id)
	end
end

--[[
	On profile load (and to refresh after an outside write): the developer rules, then publish. A read-only profile
	(stored by a newer server) can't be written: it is published as the rules would leave it. Returns the worn id.
]]
function TitleCore.Load(self: Core, player: any): string
	local data = self._data.GetData(player)
	if data == nil then
		return NONE
	end
	local developer = self:IsDeveloper(player)
	local owned = ownedIn(data, DEVELOPER)
	local worn = storedTitle(data)
	local needs = if developer then (not owned or worn == NONE) else (owned or worn == DEVELOPER)
	if needs then
		local ok, why = self._data.Update(player, function(profile: any)
			local list = profile.OwnedCosmetics
			local at = table.find(list, DEVELOPER)
			if developer then
				if at == nil then
					table.insert(list, DEVELOPER)
				end
				if profile.EquippedTitle == NONE then
					profile.EquippedTitle = DEVELOPER
				end
			else
				if at ~= nil then
					table.remove(list, at)
				end
				if profile.EquippedTitle == DEVELOPER then
					profile.EquippedTitle = NONE
				end
			end
		end)
		if ok then
			self._data.RequestSave(player)
			info(
				self,
				"%s (%s): %s",
				tostring(player.Name),
				tostring(userIdOf(player)),
				if developer then "developer title granted / equipped" else "Developer title removed (not a developer)"
			)
		else
			info(self, "%s: title rules not saved on load: %s", tostring(player.Name), tostring(why))
		end
		data = self._data.GetData(player) or data
		worn = storedTitle(data)
		if not ok then
			-- read-only or locked: publish what the rules allow
			if developer and worn == NONE then
				worn = DEVELOPER
			elseif not developer and worn == DEVELOPER then
				worn = NONE
			end
		end
	end
	if worn ~= NONE and not TitleConfig.IsTitle(worn) then
		worn = NONE
	end
	self:_publish(player, worn)
	return worn
end

-- The worn title ("" = none, or the profile isn't loaded).
function TitleCore.Get(self: Core, player: any): string
	local published = self._published[player]
	if published ~= nil then
		return published
	end
	local data = self._data.GetData(player)
	return if data ~= nil then storedTitle(data) else NONE
end

function TitleCore.Owns(self: Core, player: any, id: any): boolean
	if not TitleConfig.IsTitle(id) then
		return false
	end
	return ownedIn(self._data.GetData(player), id)
end

-- The id may be worn / owned by this player: a known title, and Developer only for developers.
function TitleCore._allowed(self: Core, player: any, id: any): (boolean, string?)
	if not TitleConfig.IsTitle(id) then
		return false, "UnknownTitle"
	end
	if TitleConfig.ById[id].DevOnly and not self:IsDeveloper(player) then
		return false, "DevelopersOnly"
	end
	return true, nil
end

function TitleCore.Equip(self: Core, player: any, id: any): (boolean, string?)
	if type(id) ~= "string" then
		return false, "UnknownTitle"
	end
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded"
	end
	if id ~= NONE then
		local allowed, why = self:_allowed(player, id)
		if not allowed then
			return false, why
		end
		if not ownedIn(data, id) then
			return false, "NotOwned"
		end
	end
	if storedTitle(data) ~= id then
		local ok, why = self._data.Update(player, function(profile: any)
			profile.EquippedTitle = id
		end)
		if not ok then
			return false, why
		end
		self._data.RequestSave(player)
		info(self, "%s (%s): title %s", tostring(player.Name), tostring(userIdOf(player)), if id == NONE then "taken off" else id)
	end
	self:_publish(player, id)
	return true, nil
end

function TitleCore.Grant(self: Core, player: any, id: any, source: string): (boolean, string?)
	local allowed, why = self:_allowed(player, id)
	if not allowed then
		return false, why
	end
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded"
	end
	if ownedIn(data, id) then
		return true, nil
	end
	local ok, reason
	local grant = self._grant
	if grant ~= nil then
		ok, reason = grant(player, id, source)
	else
		ok, reason = self._data.Update(player, function(profile: any)
			if table.find(profile.OwnedCosmetics, id) == nil then
				table.insert(profile.OwnedCosmetics, id)
			end
		end)
	end
	if not ok then
		return false, reason
	end
	self._data.RequestSave(player)
	info(self, "%s (%s): title %s granted (%s)", tostring(player.Name), tostring(userIdOf(player)), id, tostring(source))
	return true, nil
end

-- Grants the title when missing, then wears it ("" takes the title off). The third value: it was newly granted.
function TitleCore.GiveAndEquip(self: Core, player: any, id: any, source: string): (boolean, string?, boolean)
	if id == NONE then
		local ok, why = self:Equip(player, NONE)
		return ok, why, false
	end
	local allowed, why = self:_allowed(player, id)
	if not allowed then
		return false, why, false
	end
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", false
	end
	local granted = false
	if not ownedIn(data, id) then
		local ok, reason = self:Grant(player, id, source)
		if not ok then
			return false, reason, false
		end
		granted = true
	end
	local ok, reason = self:Equip(player, id)
	return ok, reason, granted
end

-- A bot record's title for this round (records are never reused). nil / "" clears it. Developer is refused.
function TitleCore.SetBotTitle(self: Core, combatantId: any, id: any): (boolean, string?)
	local folder = self._records()
	local record = if folder ~= nil and type(combatantId) == "number" then folder:FindFirstChild(tostring(combatantId)) else nil
	if record == nil then
		return false, "NoRecord"
	end
	if record:GetAttribute(RECORD.Kind) ~= "Bot" then
		return false, "NotABot"
	end
	if id == nil or id == NONE then
		record:SetAttribute(RECORD.TitleId, nil)
		return true, nil
	end
	if not TitleConfig.IsTitle(id) then
		return false, "UnknownTitle"
	end
	if TitleConfig.ById[id].DevOnly then
		return false, "DevelopersOnly"
	end
	record:SetAttribute(RECORD.TitleId, id)
	info(self, "bot %d wears %s this round", combatantId, id)
	return true, nil
end

-- A combatant record appeared: a player's record carries that player's published title (bots: untouched).
function TitleCore.OnRecord(self: Core, record: Instance)
	if record:GetAttribute(RECORD.Kind) ~= "Player" then
		return
	end
	local userId = record:GetAttribute(RECORD.UserId)
	if type(userId) ~= "number" then
		return
	end
	local id = self._byUser[userId]
	if id ~= nil then
		record:SetAttribute(RECORD.TitleId, if id == NONE then nil else id)
	end
end

-- Whether this player's title was published (loaded).
function TitleCore.IsPublished(self: Core, player: any): boolean
	return self._published[player] ~= nil
end

function TitleCore.Forget(self: Core, player: any)
	self._published[player] = nil
	local userId = userIdOf(player)
	if userId ~= nil then
		self._byUser[userId] = nil
	end
end

------------------------------------------------------------------------------------------------
-- (2026-11-11, FinalInventory pages build, inv2-data; CONTRACT §4.6) RequestEquipTitle
------------------------------------------------------------------------------------------------

-- stylua: ignore
local EQUIP_TEXT: { [string]: string } = {
	NotLoaded      = "Your profile isn't loaded yet",
	Malformed      = "That can't be equipped",
	UnknownTitle   = "That title can't be worn",
	DevelopersOnly = "Only developers can wear that title",
	NotOwned       = "You don't own that title",
}

-- RequestEquipTitle { TitleId } (Net's validator already checked the shape: this is the second line): :Equip ("" takes
-- the worn title off; must own it; Developer only for developers). Returns (ok, why?, the Notify data).
function TitleCore.EquipRequest(self: Core, player: any, payload: any): (boolean, string?, { [string]: any })
	local id = if type(payload) == "table" then payload.TitleId else nil
	if type(id) ~= "string" then
		return false, "Malformed", { Ok = false, Reason = "Malformed" }
	end
	local ok, why = self:Equip(player, id)
	return ok, why, { TitleId = id, Ok = ok, Reason = why }
end

-- A refusal as the line to show; an unknown reason (a DataService:Update one) reads as not saved. nil for a success.
function TitleCore.equipText(reason: string?): string?
	if reason == nil then
		return nil
	end
	return EQUIP_TEXT[reason] or "Title not saved. Try again"
end

return TitleCore

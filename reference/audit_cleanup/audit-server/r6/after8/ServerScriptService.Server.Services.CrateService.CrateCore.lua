--!strict
--[[
	CrateService/CrateCore — the crate rules on the server, over injected dependencies so specs run them on fakes
	(skin crates build, helper B, 2026-10-12; build/CONTRACT.md §0, §3, §4). CrateService wires it to DataService,
	InventoryService, Net and the lobby plate. Nothing here yields except Open (InventoryService:GrantCopiesAsync).

	  core:Count(player, crateId) -> number
	  core:Give(player, crateId, count) -> (true, newCount, added) | (false, err)   clamped to CrateConfig.MaxOwned
	  core:Open(player, crateId, count) -> (true, data) | (false, err)    data = the CrateShow Data (CONTRACT §3)
	  core:Rig(player, tier, count) -> (true, nil) | (false, err)          session only; count 0 clears
	  core:FakeShow(player?, crateId, count, rarities?, options?) -> data  broadcast only, no data change (Studio)
	  core:OnDeployed(player) / core:OnReady(player) / core:Replay(player) / core:Forget(player)   late join (§3)
	  core:IsBusy(player) -> boolean, core:State() -> table, core:Sessions() -> { Session }

	Open checks, in this order (the first failing one answers): a known crate; lobby only (Deployed ~= true); 1 <= count
	<= MaxOpen (integer); the profile is loaded and has crate data; the player owns `count`; not busy (one opening per
	player until StartAt + CrateMath.duration, and none while one is saving). Then:
	  1. rolls with a fresh deps.NewRandom() (CrateRoll; a rig forces the opener's next tiers);
	  2. ONE deps.Inventory.GrantCopiesAsync(player, grants, apply): grants = each rolled skin the player does not own
	     (first copy only), its base weapon first when missing; apply(profile) re-checks the count, decrements
	     Crates[crateId], adds CrateConfig.refundOf per duplicate to Currency (clamped to CurrencyMax) and appends one
	     CrateLog row per crate { At, CrateId, SkinId, Rarity, Dupe, Refund } (exactly these: schema v8; last LogSize kept). A duplicate = a skin the
	     profile already has, rolled twice in this opening, or not granted. A failed save spends nothing and shows
	     nothing;
	  3. places the crates (deps.Place(player, count, crateId): "Plate" with Origin / Yaw / slot floor points, or "Pedestal");
	  4. FireAll one Notify CrateShow (Items in drop order) and, for Best >= CrateConfig.FeedTier, one CrateFeed.
	Late join: sessions stay until StartAt + duration. A player entering the lobby (Deployed turns false while their
	client is ready, or their client becomes ready in the lobby) is sent every active CrateShow they have not had during
	this lobby stay (Pedestal shows only to their opener).
	(Koi Crate, helper KA, 2026-10-12; build/KOI_CONTRACT.md) "duration" is the crate's own:
	CrateMath.duration(count, best, crateId) (the Koi show runs about 1.3 s longer), for both the busy lock and the
	late-join session; the drop order and the slot layout come from CrateMath with the crateId too. The payload is
	unchanged: its CrateId tells the clients the style.
	(InkShot Inventory build, helper S, 2026-10-13; reference/inventory/build/CONTRACT.md "Crates") players open crates
	from the Inventory:
	  core:Open(player, crateId, count, options?) -> (true, data) | (false, err, reason)   options.Lead = seconds from
	      now to StartAt (default CrateConfig.Timing.StartDelay; a finite 0..5); reason = CrateCore.Reasons: Unknown |
	      NotInLobby | BadCount | NotEnough | Busy | Error (not loaded, no crate data, a failed / declined save, a crash)
	  core:HandleOpenRequest(player, payload) -> result   RequestOpenCrate { CrateId, Count }: Open with
	      Lead = CrateConfig.MenuLead, then Notify { Kind = "CrateResult", Text = <err or "">, Data = result } to the
	      opener; result = { Ok, Reason?, CrateId?, Count?, SessionId?, StartAt?, End?, Balance? } where StartAt / End are server
	      time (workspace:GetServerTimeNow()) and End = StartAt + CrateMath.duration(count, best, crateId) (the show's
	      end; the results strip leaves 2 s later). An unknown crate id is reported (deps.Report, Low). The CrateShow
	      broadcast itself is unchanged (it goes out first).
	      (audit 2026-11-14, round 6: client_ui_meta#32) Balance (a successful open only): the opener's coins after the open, its
	      duplicate refunds included, so the crate show's coin chip shows the real balance, not a client-side sum.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)

local CrateRoll = require(script.Parent.CrateRoll)

export type Placement = {
	Place: string, -- "Plate" | "Pedestal"
	Origin: Vector3?,
	Yaw: number,
	Positions: { Vector3 }?, -- slot index order (Plate)
}

export type Grant = { ItemId: string, SkinId: string? }

export type Logger = {
	Info: (self: any, format: string, ...any) -> (),
	Warn: (self: any, format: string, ...any) -> (),
}

export type Deps = {
	Data: {
		GetData: (player: any) -> any,
		Update: (player: any, mutator: (profile: any) -> ()) -> (boolean, string?),
		RequestSave: (player: any) -> (),
	},
	Inventory: {
		Owns: (player: any, id: string) -> boolean,
		GrantCopiesAsync: (player: any, grants: { Grant }, apply: (profile: any) -> boolean) -> (boolean, string?, any),
	},
	FireAll: (payload: any) -> (),
	Fire: (player: any, payload: any) -> (),
	Now: () -> number, -- server time (workspace:GetServerTimeNow)
	Clock: (() -> number)?, -- CrateLog At (default os.time)
	NewRandom: (() -> Random)?, -- default Random.new()
	NewId: () -> string,
	Place: (player: any, count: number, crateId: string?) -> Placement, -- crateId: CrateMath.layout / spacing (Koi)
	IsDeployed: (player: any) -> boolean,
	Players: (() -> { any })?, -- everyone online (marks who got a broadcast in the lobby)
	CurrencyMax: number,
	Roll: ((crateId: string, rng: Random, rigTier: string?) -> CrateRoll.Roll)?, -- specs script the rolls
	Log: Logger?,
	-- (Inventory build) SecurityService:ReportViolation for an unknown crate id in a RequestOpenCrate
	Report: ((player: any, category: string, severity: string, detail: string?) -> ())?,
	-- (Lobby Minimal C11, 2026-10-29) seconds a new opening may wait for the player's running plate show: StartAt =
	-- that show's end, refused while it ends more than QueueMax from now. nil / 0 = no queue (one opening per player
	-- until StartAt + duration, as before; CrateService passes CrateConfig.QueueMax)
	QueueMax: number?,
	-- (audit 2026-11-12, D5 / server_meta#6) whether this player may not open this crate: a crate type sold for gems where
	-- paid random items are restricted (CrateService: PolicyService, fail closed). nil = never restricted (specs)
	PaidRandomRestricted: ((player: any, crateId: string) -> boolean)?,
}

-- (Inventory build) Open's options: Lead = seconds from now to StartAt (default CrateConfig.Timing.StartDelay).
export type OpenOptions = { Lead: number? }

export type Item = {
	Slot: number,
	SkinId: string,
	ItemId: string,
	Rarity: string,
	Pos: Vector3?,
	Seed: number,
	Dupe: boolean,
	Refund: number,
}

export type Session = {
	Id: string,
	UserId: number,
	CrateId: string,
	Place: string,
	Count: number,
	Best: number,
	EndAt: number,
	Fake: boolean,
	Payload: { Kind: string, Text: string, Data: any },
}

local CrateCore = {}
CrateCore.__index = CrateCore

CrateCore.ShowKind = "CrateShow"
CrateCore.FeedKind = "CrateFeed"
CrateCore.ResultKind = "CrateResult" -- (Inventory build) the answer to a RequestOpenCrate
CrateCore.Category = "Crates.Open" -- (Inventory build) SecurityService category of an unknown crate id
CrateCore.MaxLead = 5 -- (Inventory build) the longest Open options.Lead accepted

-- (Inventory build) Open's refusal codes (the CrateResult Reason).
CrateCore.Reasons = table.freeze({
	Unknown = "Unknown",
	NotInLobby = "NotInLobby",
	BadCount = "BadCount",
	NotEnough = "NotEnough",
	Busy = "Busy",
	Error = "Error",
	Restricted = "Restricted", -- (audit 2026-11-12, D5)
})

local R = CrateCore.Reasons
CrateCore.SeedMax = 2147483646

-- User-facing answers (the admin commands show them as they are).
CrateCore.Messages = table.freeze({
	UnknownCrate = "Unknown crate",
	Lobby = "Crates open only in the lobby",
	Count = string.format("Open 1 to %d crates at a time", CrateConfig.MaxOpen),
	NotLoaded = "Your profile isn't loaded yet",
	NotReady = "Crates aren't ready yet (the profile has no crate data)",
	Busy = "Your crates are still opening",
	SaveFailed = "Couldn't open the crates: the save failed (nothing was spent)",
	Failed = "Couldn't open the crates (nothing was spent)",
	GiveCount = string.format("Give 1 to %d crates", CrateConfig.MaxGive), -- (audit 2026-11-13, Lows: server_meta#32) MaxGive per call
	UnknownTier = "Unknown rarity",
	RigCount = string.format("Rig 0 to %d crates", CrateConfig.MaxOpen),
	Restricted = "This crate can't be opened on your account (paid random items aren't available)", -- (audit 2026-11-12, D5)
})

local M = CrateCore.Messages

type CoreFields = {
	_deps: Deps,
	_sessions: { Session },
	_busyUntil: { [number]: number }, -- UserId -> EndAt of their last opening
	_opening: { [number]: boolean }, -- UserId -> an opening is saving
	_rigs: { [any]: { Tier: string, Left: number } }, -- Player -> forced tiers
	_sent: { [any]: { [string]: boolean } }, -- Player -> session ids they had during this lobby stay
	_ready: { [any]: boolean }, -- Player -> their client is ready
	_opened: number,
}

export type CrateCore = typeof(setmetatable({} :: CoreFields, CrateCore))

function CrateCore.new(deps: Deps): CrateCore
	return setmetatable({
		_deps = deps,
		_sessions = {},
		_busyUntil = {},
		_opening = {},
		_rigs = {},
		_sent = {},
		_ready = {},
		_opened = 0,
	} :: CoreFields, CrateCore)
end

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

-- A copy { ItemId, SkinId } in the profile (SkinId nil = the base weapon).
local function hasCopy(profile: any, itemId: string, skinId: string?): boolean
	local inventory = if type(profile) == "table" then profile.Inventory else nil
	local items = if type(inventory) == "table" then inventory.Items else nil
	if type(items) ~= "table" then
		return false
	end
	for _, copy in items do
		if type(copy) == "table" and copy.ItemId == itemId and copy.SkinId == skinId then
			return true
		end
	end
	return false
end
CrateCore.hasCopy = hasCopy

local function ownedIn(profile: any, crateId: string): number
	local crates = if type(profile) == "table" then profile.Crates else nil
	local value = if type(crates) == "table" then crates[crateId] else nil
	return if type(value) == "number" then value else 0
end

local function isCount(value: any, min: number, max: number): boolean
	return type(value) == "number" and value == math.floor(value) and value >= min and value <= max
end

local function plural(crate: any): string
	return crate.DisplayName .. "s"
end

local function notEnough(crate: any, have: number): string
	if have <= 0 then
		return string.format("You don't have any %s", plural(crate))
	end
	return string.format("You only have %d %s", have, if have == 1 then crate.DisplayName else plural(crate))
end
CrateCore.notEnough = notEnough

-- "Ink AK | Wildstyle"
function CrateCore.skinTitle(skinId: string): string
	local skin = CrateConfig.SkinById[skinId]
	if skin == nil then
		return skinId
	end
	local item = ItemCatalog.Items[skin.ItemId]
	local weapon = if item ~= nil and type(item.DisplayName) == "string" then item.DisplayName else skin.ItemId
	return weapon .. " | " .. skin.Name
end

function CrateCore._log(self: CrateCore, warnLevel: boolean, format: string, ...: any)
	local log = self._deps.Log
	if log == nil then
		return
	end
	if warnLevel then
		log:Warn(format, ...)
	else
		log:Info(format, ...)
	end
end

function CrateCore._fireAll(self: CrateCore, payload: any)
	local ok, problem = pcall(self._deps.FireAll, payload)
	if not ok then
		self:_log(true, "[Crates] %s broadcast failed: %s", tostring(payload.Kind), tostring(problem))
	end
end

function CrateCore._fire(self: CrateCore, player: any, payload: any)
	local ok, problem = pcall(self._deps.Fire, player, payload)
	if not ok then
		self:_log(true, "[Crates] %s to %s failed: %s", tostring(payload.Kind), tostring(player and player.Name), tostring(problem))
	end
end

function CrateCore._prune(self: CrateCore, now: number)
	local kept: { Session } = {}
	for _, session in self._sessions do
		if session.EndAt > now then
			table.insert(kept, session)
		end
	end
	self._sessions = kept
	for userId, endAt in self._busyUntil do
		if endAt <= now then
			self._busyUntil[userId] = nil
		end
	end
end

function CrateCore._place(self: CrateCore, player: any, count: number, crateId: string?): Placement
	if player == nil then
		return { Place = "Pedestal", Yaw = 0 }
	end
	local ok, result = pcall(self._deps.Place, player, count, crateId)
	if ok and type(result) == "table" and (result.Place == "Plate" or result.Place == "Pedestal") then
		if result.Place == "Plate" and (typeof(result.Origin) ~= "Vector3" or type(result.Positions) ~= "table") then
			return { Place = "Pedestal", Yaw = 0 }
		end
		return result :: Placement
	end
	if not ok then
		self:_log(true, "[Crates] placement failed for %s: %s", tostring(player.Name), tostring(result))
	end
	return { Place = "Pedestal", Yaw = 0 }
end

------------------------------------------------------------------------------------------------
-- Counts and gifts
------------------------------------------------------------------------------------------------

function CrateCore.Count(self: CrateCore, player: any, crateId: string): number
	return ownedIn(self._deps.Data.GetData(player), crateId)
end

function CrateCore.Give(self: CrateCore, player: any, crateId: any, count: any): (boolean, any, number?)
	if not CrateConfig.IsCrate(crateId) then
		return false, M.UnknownCrate
	end
	-- (audit 2026-11-13, Lows: server_meta#32) at most CrateConfig.MaxGive per call, as the config and the message say
	if type(count) ~= "number" or count ~= math.floor(count) or count < 1 or count > CrateConfig.MaxGive then
		return false, M.GiveCount
	end
	if self._deps.Data.GetData(player) == nil then
		return false, M.NotLoaded
	end
	local newCount, added = 0, 0
	local missing = false
	local ok, why = self._deps.Data.Update(player, function(profile: any)
		newCount, added, missing = 0, 0, false
		local crates = profile.Crates
		if type(crates) ~= "table" then
			missing = true
			return
		end
		local have = ownedIn(profile, crateId)
		newCount = math.min(have + math.min(count, CrateConfig.MaxOwned), CrateConfig.MaxOwned)
		added = math.max(newCount - have, 0)
		crates[crateId] = newCount
	end)
	if not ok then
		return false, if why == "NotLoaded" then M.NotLoaded else string.format("Couldn't save (%s)", tostring(why))
	end
	if missing then
		return false, M.NotReady
	end
	if added > 0 then
		self._deps.Data.RequestSave(player)
	end
	return true, newCount, added
end

------------------------------------------------------------------------------------------------
-- Rig (admin craterig)
------------------------------------------------------------------------------------------------

function CrateCore.Rig(self: CrateCore, player: any, tier: any, count: any): (boolean, string?)
	if type(tier) ~= "string" or table.find(CrateConfig.Tiers, tier) == nil then
		return false, M.UnknownTier
	end
	if not isCount(count, 0, CrateConfig.MaxOpen) then
		return false, M.RigCount
	end
	if count == 0 then
		self._rigs[player] = nil
	else
		self._rigs[player] = { Tier = tier, Left = count }
	end
	return true, nil
end

function CrateCore.GetRig(self: CrateCore, player: any): { Tier: string, Left: number }?
	local rig = self._rigs[player]
	return if rig ~= nil then { Tier = rig.Tier, Left = rig.Left } else nil
end

------------------------------------------------------------------------------------------------
-- Opening
------------------------------------------------------------------------------------------------

function CrateCore.IsBusy(self: CrateCore, player: any): boolean
	local userId = player.UserId
	if self._opening[userId] then
		return true
	end
	local endAt = self._busyUntil[userId]
	return endAt ~= nil and self._deps.Now() < endAt
end

-- (Lobby Minimal C11) Open's refusal: saving, or the player's plate show (running or queued) ends more than QueueMax
-- seconds from now. With QueueMax 0 this is exactly IsBusy.
function CrateCore.QueueFull(self: CrateCore, player: any): boolean
	local userId = player.UserId
	if self._opening[userId] then
		return true
	end
	local endAt = self._busyUntil[userId]
	local queueMax = math.max(0, tonumber(self._deps.QueueMax) or 0)
	return endAt ~= nil and endAt - self._deps.Now() > queueMax
end

-- Rolls `count` crates (rig tiers first). Returns the items in drop order and how many rig tiers were used.
function CrateCore._roll(self: CrateCore, player: any?, crateId: string, count: number, forced: { string }?): ({ Item }, number)
	local rng = if self._deps.NewRandom ~= nil then self._deps.NewRandom() else Random.new()
	local roll = self._deps.Roll or CrateRoll.roll
	local rig = if player ~= nil then self._rigs[player] else nil
	local order = CrateMath.dropOrder(count, crateId)
	local items: { Item } = {}
	local rigUsed = 0
	for k = 1, count do
		local tier: string? = if forced ~= nil then forced[k] else nil
		if tier == nil and rig ~= nil and rigUsed < rig.Left then
			tier = rig.Tier
			rigUsed += 1
		end
		local result = roll(crateId, rng, tier)
		local skin = CrateConfig.SkinById[result.SkinId]
		items[k] = {
			Slot = order[k],
			SkinId = result.SkinId,
			ItemId = if skin ~= nil then skin.ItemId else "",
			Rarity = result.Tier,
			Pos = nil,
			Seed = rng:NextInteger(1, CrateCore.SeedMax),
			Dupe = false,
			Refund = 0,
		}
	end
	return items, rigUsed
end

-- Places, broadcasts and keeps the session. Returns the CrateShow Data.
function CrateCore._broadcast(self: CrateCore, player: any?, crateId: string, items: { Item }, fake: boolean, feed: boolean, lead: number?): any
	local count = #items
	local best, refund = 1, 0
	for _, item in items do
		best = math.max(best, CrateConfig.tierOrder(item.Rarity))
		refund += item.Refund
	end
	local placement = self:_place(player, count, crateId)
	local plate = placement.Place == "Plate"
	for _, item in items do
		item.Pos = if plate and placement.Positions ~= nil then placement.Positions[item.Slot] else nil
	end
	local startAt = self._deps.Now() + (lead or CrateConfig.Timing.StartDelay) -- (Inventory build) MenuLead for the Inventory
	-- (Lobby Minimal C11) queued behind the player's running plate show (Open let it in: QueueFull)
	local queuedAfter = if player ~= nil and not fake then self._busyUntil[player.UserId] else nil
	if queuedAfter ~= nil and queuedAfter > startAt then
		startAt = queuedAfter
	end
	local data = {
		SessionId = self._deps.NewId(),
		UserId = if player ~= nil then player.UserId else 0,
		DisplayName = if player ~= nil then (player.DisplayName or player.Name) else "Preview",
		CrateId = crateId,
		StartAt = startAt,
		Place = placement.Place,
		Origin = if plate then placement.Origin else nil,
		Yaw = if type(placement.Yaw) == "number" then placement.Yaw else 0,
		Best = best,
		Refund = refund,
		Items = items,
	}
	local payload = { Kind = CrateCore.ShowKind, Text = "", Data = data }
	local endAt = startAt + CrateMath.duration(count, best, crateId) -- (Koi) the crate's own show length
	self:_prune(self._deps.Now())
	table.insert(self._sessions, {
		Id = data.SessionId,
		UserId = data.UserId,
		CrateId = crateId,
		Place = placement.Place,
		Count = count,
		Best = best,
		EndAt = endAt,
		Fake = fake,
		Payload = payload,
	})
	if player ~= nil and not fake then
		self._busyUntil[player.UserId] = endAt
	end
	self:_fireAll(payload)
	-- everyone in the lobby has it now (late-join replays skip it during this lobby stay)
	local everyone = if self._deps.Players ~= nil then self._deps.Players() else {}
	for _, other in everyone do
		if not self._deps.IsDeployed(other) then
			local sent = self._sent[other] or {}
			self._sent[other] = sent
			sent[data.SessionId] = true
		end
	end
	if feed and best >= CrateConfig.FeedTier then
		for _, item in items do
			if CrateConfig.tierOrder(item.Rarity) == best then
				self:_fireAll({
					Kind = CrateCore.FeedKind,
					Text = string.format("%s unboxed %s", data.DisplayName, CrateCore.skinTitle(item.SkinId)),
					Data = { UserId = data.UserId, SkinId = item.SkinId, Rarity = item.Rarity, CrateId = crateId },
				})
				break
			end
		end
	end
	return data
end

function CrateCore._openNow(self: CrateCore, player: any, crate: any, count: number, data: any, lead: number?): (boolean, any, string?)
	local items, rigUsed = self:_roll(player, crate.Id, count, nil)

	-- grants: each rolled skin the player doesn't own (first copy), its missing base weapon first
	local grants: { Grant } = {}
	local granted: { [string]: boolean } = {}
	local weaponAdded: { [string]: boolean } = {}
	for _, item in items do
		if granted[item.SkinId] or self._deps.Inventory.Owns(player, item.SkinId) or hasCopy(data, item.ItemId, item.SkinId) then
			continue
		end
		if not weaponAdded[item.ItemId] and not hasCopy(data, item.ItemId, nil) then
			weaponAdded[item.ItemId] = true
			table.insert(grants, { ItemId = item.ItemId })
		end
		granted[item.SkinId] = true
		table.insert(grants, { ItemId = item.ItemId, SkinId = item.SkinId })
	end

	local refundEach = CrateConfig.refundOf(crate.Id)
	local currencyMax = self._deps.CurrencyMax
	local at = if self._deps.Clock ~= nil then self._deps.Clock() else os.time()
	local dupes: { boolean } = {}
	local declined: string? = nil
	local function apply(profile: any): boolean
		declined = nil
		table.clear(dupes)
		local crates = profile.Crates
		local log = profile.CrateLog
		if type(crates) ~= "table" or type(log) ~= "table" then
			declined = "NotReady"
			return false
		end
		local owned = ownedIn(profile, crate.Id)
		if owned < count then
			declined = "NotEnough"
			return false
		end
		local seen: { [string]: boolean } = {}
		local refund = 0
		for k, item in items do
			local dupe = seen[item.SkinId] == true or not granted[item.SkinId] or hasCopy(profile, item.ItemId, item.SkinId)
			seen[item.SkinId] = true
			dupes[k] = dupe
			if dupe then
				refund += refundEach
			end
		end
		crates[crate.Id] = owned - count
		if refund > 0 then
			local before = if type(profile.Currency) == "number" then profile.Currency else 0
			profile.Currency = math.clamp(math.floor(before + refund), 0, math.max(currencyMax, before))
		end
		for k, item in items do
			local dupe = dupes[k] == true
			table.insert(log, {
				At = at,
				CrateId = crate.Id,
				SkinId = item.SkinId,
				Rarity = item.Rarity,
				Dupe = dupe,
				Refund = if dupe then refundEach else 0,
			})
		end
		while #log > CrateConfig.LogSize do
			table.remove(log, 1)
		end
		return true
	end

	local ok, _why, result = self._deps.Inventory.GrantCopiesAsync(player, grants, apply)
	if not ok then
		return false, M.SaveFailed, R.Error
	end
	if type(result) ~= "table" or result.Applied ~= true then
		if declined == "NotEnough" then
			return false, notEnough(crate, ownedIn(self._deps.Data.GetData(player), crate.Id)), R.NotEnough
		elseif declined == "NotReady" then
			return false, M.NotReady, R.Error
		end
		return false, M.SaveFailed, R.Error
	end

	for k, item in items do
		item.Dupe = dupes[k] == true
		item.Refund = if item.Dupe then refundEach else 0
	end
	local rig = self._rigs[player]
	if rig ~= nil and rigUsed > 0 then
		rig.Left -= rigUsed
		if rig.Left <= 0 then
			self._rigs[player] = nil
		end
	end
	self._deps.Data.RequestSave(player)
	local show = self:_broadcast(player, crate.Id, items, false, true, lead)
	self._opened += 1
	local dupeCount = 0
	for _, item in items do
		if item.Dupe then
			dupeCount += 1
		end
	end
	self:_log(
		false,
		"%s (%d) opened %d %s: best %s, %d duplicate(s) +%d coins, %s",
		tostring(player.Name),
		player.UserId,
		count,
		crate.Id,
		CrateConfig.Tiers[show.Best] or "?",
		dupeCount,
		show.Refund,
		show.Place
	)
	return true, show
end

-- (Inventory build) options.Lead: a finite number of seconds in 0..MaxLead, else nil (StartDelay).
local function leadOf(options: any): number?
	local lead = if type(options) == "table" then options.Lead else nil
	if type(lead) == "number" and lead == lead and lead >= 0 and lead <= CrateCore.MaxLead then
		return lead
	end
	return nil
end

-- Returns (true, data) or (false, err, reason): reason = CrateCore.Reasons (Inventory build).
function CrateCore.Open(self: CrateCore, player: any, crateId: any, count: any, options: OpenOptions?): (boolean, any, string?)
	local crate = if CrateConfig.IsCrate(crateId) then CrateConfig.ById[crateId] else nil
	if crate == nil then
		return false, M.UnknownCrate, R.Unknown
	end
	-- (audit 2026-11-12, D5 / server_meta#6) a crate type sold for gems is a paid random item: never opened where they are
	-- restricted (a check that fails counts as restricted)
	local restricted = self._deps.PaidRandomRestricted
	if restricted ~= nil then
		local checked, answer = pcall(restricted, player, crate.Id)
		if not checked or answer ~= false then
			return false, M.Restricted, R.Restricted
		end
	end
	if self._deps.IsDeployed(player) then
		return false, M.Lobby, R.NotInLobby
	end
	if not isCount(count, 1, CrateConfig.MaxOpen) then
		return false, M.Count, R.BadCount
	end
	local data = self._deps.Data.GetData(player)
	if data == nil then
		return false, M.NotLoaded, R.Error
	end
	if type(data.Crates) ~= "table" then
		return false, M.NotReady, R.Error
	end
	local have = ownedIn(data, crate.Id)
	if have < count then
		return false, notEnough(crate, have), R.NotEnough
	end
	if self:QueueFull(player) then -- (Lobby Minimal C11) was IsBusy: a running plate show may queue the next one
		return false, M.Busy, R.Busy
	end
	local userId = player.UserId
	self._opening[userId] = true
	local ran, ok, result, reason = pcall(self._openNow, self, player, crate, count, data, leadOf(options))
	self._opening[userId] = nil
	if not ran then
		self:_log(true, "[Crates] opening failed for %s: %s", tostring(player.Name), tostring(ok))
		return false, M.Failed, R.Error
	end
	if not ok then
		return false, result, reason or R.Error
	end
	return true, result
end

--[[
	(Inventory build) RequestOpenCrate { CrateId, Count } (validated by RequestSchemas): Open with Lead =
	CrateConfig.MenuLead, then answer the opener with Notify CrateResult (see the header). Yields (the save): call it
	outside Net's dispatch. Returns the result table.
]]
function CrateCore.HandleOpenRequest(self: CrateCore, player: any, payload: any): { [string]: any }
	local crateId = if type(payload) == "table" then payload.CrateId else nil
	local count = if type(payload) == "table" then payload.Count else nil
	local ok, outcome, reason = self:Open(player, crateId, count, { Lead = CrateConfig.MenuLead })
	local result: { [string]: any } = {
		Ok = ok,
		CrateId = if type(crateId) == "string" then crateId else nil,
		Count = if type(count) == "number" and count == count then count else nil,
	}
	if ok then
		result.SessionId = outcome.SessionId
		result.StartAt = outcome.StartAt
		result.End = outcome.StartAt + CrateMath.duration(#outcome.Items, outcome.Best, outcome.CrateId)
		-- (audit 2026-11-14, round 6: client_ui_meta#32) the coins after the open (the open's one write has landed)
		local after = self._deps.Data.GetData(player)
		if type(after) == "table" and type(after.Currency) == "number" then
			result.Balance = after.Currency
		end
	else
		result.Reason = reason or R.Error
		if result.Reason == R.Unknown then
			local report = self._deps.Report
			if report ~= nil then
				pcall(report, player, CrateCore.Category, "Low", "Unknown: " .. tostring(crateId))
			end
		end
	end
	self:_fire(player, { Kind = CrateCore.ResultKind, Text = if ok then "" else tostring(outcome), Data = result })
	return result
end

-- (Studio DevBridge FakeShow) A CrateShow with no data change: rolls (or `rarities[k]` tiers), no duplicates, no
-- busy lock, kept for late joiners. `player` nil = a Pedestal preview by "Preview".
function CrateCore.FakeShow(self: CrateCore, player: any?, crateId: any, count: any, rarities: { string }?, options: { NoFeed: boolean? }?): (boolean, any)
	if not CrateConfig.IsCrate(crateId) then
		return false, M.UnknownCrate
	end
	if not isCount(count, 1, CrateConfig.MaxOpen) then
		return false, M.Count
	end
	local forced: { string }? = nil
	if type(rarities) == "table" then
		forced = {}
		for k = 1, count do
			local tier = rarities[k]
			if type(tier) == "string" and table.find(CrateConfig.Tiers, tier) ~= nil then
				(forced :: { string })[k] = tier
			end
		end
	end
	local items = self:_roll(nil, crateId, count, forced)
	local noFeed = type(options) == "table" and options.NoFeed == true
	return true, self:_broadcast(player, crateId, items, true, not noFeed)
end

------------------------------------------------------------------------------------------------
-- Late join (CONTRACT §3)
------------------------------------------------------------------------------------------------

function CrateCore.Sessions(self: CrateCore): { Session }
	self:_prune(self._deps.Now())
	return self._sessions
end

-- Sends `player` every active CrateShow they haven't had during this lobby stay. Returns how many.
function CrateCore.Replay(self: CrateCore, player: any): number
	if self._deps.IsDeployed(player) then
		return 0
	end
	local sent = self._sent[player] or {}
	self._sent[player] = sent
	local count = 0
	for _, session in self:Sessions() do
		if sent[session.Id] then
			continue
		end
		if session.Place ~= "Plate" and session.UserId ~= player.UserId then
			continue -- a Pedestal show is the opener's alone
		end
		sent[session.Id] = true
		self:_fire(player, session.Payload)
		count += 1
	end
	return count
end

-- The player's Deployed attribute changed: deployed = forget what they were sent; back in the lobby = replay.
function CrateCore.OnDeployed(self: CrateCore, player: any): number
	if self._deps.IsDeployed(player) then
		self._sent[player] = nil
		return 0
	end
	if self._ready[player] then
		return self:Replay(player)
	end
	return 0
end

-- The player's client is ready (CharacterService.ClientReady): replay when in the lobby.
function CrateCore.OnReady(self: CrateCore, player: any): number
	self._ready[player] = true
	return self:Replay(player)
end

function CrateCore.Forget(self: CrateCore, player: any)
	self._rigs[player] = nil
	self._sent[player] = nil
	self._ready[player] = nil
end

function CrateCore.State(self: CrateCore): { [string]: any }
	local now = self._deps.Now()
	local sessions = {}
	for _, session in self:Sessions() do
		table.insert(sessions, {
			SessionId = session.Id,
			UserId = session.UserId,
			CrateId = session.CrateId,
			Place = session.Place,
			Count = session.Count,
			Best = session.Best,
			EndsIn = session.EndAt - now,
			Fake = session.Fake,
		})
	end
	local rigs = {}
	for player, rig in self._rigs do
		rigs[tostring(player.UserId)] = { Tier = rig.Tier, Left = rig.Left }
	end
	local busy = {}
	for userId, endAt in self._busyUntil do
		busy[tostring(userId)] = endAt - now
	end
	return { Sessions = sessions, Rigs = rigs, Busy = busy, Opened = self._opened }
end

return CrateCore

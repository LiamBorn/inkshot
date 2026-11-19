--!strict
--[[
	Arsenal — one combatant's wave H slots, magazines, switching and reloading (Documentation/WAVE_H.md
	§4.4), pure. WeaponService runs it authoritatively (request times bounded by the measured latency)
	and WeaponController runs the same rules to predict (local times), so both agree shot for shot.

	Rules
	  * Three slots (Shared/Weapons/WeaponSlots). A weapon slot with a Magazine fires rounds from it (one
	    per shot / burst round / pump / charged shot); a weapon without one (retired archetypes) spends
	    ink per shot as before; a Throwable slot (the Ink Grenade) is thrown from the tank (BombService).
	  * Switch(index, time): the new slot is ready at max(time + SwitchTime, its last shot + FireInterval)
	    (switching back never skips a bolt / pump). A switch cancels a running reload. Same slot = no-op.
	    (2026-10-11, user request) Each slot keeps its own rounds: neither a switch nor idle time refills a
	    magazine (only a completed reload, which an emptied magazine starts by itself, and Refill do).
	  * Fire is allowed when ready (not switching, not reloading) and the magazine holds a round. The shot
	    that empties a magazine returns the time an automatic reload starts (Magazine.AutoReloadAt).
	  * A reload may start for the ACTIVE slot when ready, something is missing and the tank holds one
	    round's ink; it never starts before the slot's last shot. It completes at start + ReloadTime and
	    then adds min(missing, ink / InkPerRound) rounds for InkPerRound ink each (a partial reload when the
	    tank ran low meanwhile; nothing when it ran dry).
	  * Refill(): a new life — every magazine full, slot 1 active, no switch or reload running.
	  * (2026-10-12, user request: "if a user stops shooting the ink bar will automatically fill up") TopUp: once
	    the gun in hand has fired since it came into hand and then not fired for TopUpDelay, it gains a round
	    every ReloadTime / Size seconds (a whole magazine in one reload time), each paid with InkPerRound ink
	    from the tank. There is no reload state: nothing waits, nothing says "RELOADING", and a shot at any
	    moment just stops it. A gun switched into hand keeps its rounds until it fires again (2026-10-11).
	    WeaponService runs it every Heartbeat; the client adopts the published Ammo (ArsenalPredictor).
	  * (2026-11-03, weapon balance; reference/weapon_balance) Cooldown: a weapon with `Cooldown` > 0 (WeaponConfig;
	    the Ink RPG, set in BalanceConfig; the Hot Loader passive shortens it) fires again only `Cooldown` seconds after
	    its last shot: IsReady / CheckFire answer "Cooldown" while the ACTIVE slot waits (a reload may still run). The
	    wait survives Refill (a new life), like the grenade's. WeaponService publishes it as GrenadeLockedUntil (the
	    HUD's G slot countdown); the client predictor sets it in NoteShot. TopUpDelay now reads
	    WeaponConfig.Framework.Magazine.TopUpDelay (was the constant 0.5).

		Arsenal.new(slots: WeaponSlots.SlotLoadout, passives?): Arsenal
			-- (2026-10-13, Weapons screen) passives: { [SlotName]: { PassiveId } } (WeaponTuning): each slot's
			-- magazine, FireInterval and SwitchTime come from its derived definition
		Arsenal.Refill(a)
		Arsenal.GetSlot(a, index?): SlotState?        -- default: the active slot
		Arsenal.Switch(a, index, time): (boolean, string?)        -- "BadSlot" | "EmptySlot"; "Same" (ok)
		Arsenal.IsReady(a, time, slack?): (boolean, string?)     -- "Switching" | "Reloading"
		Arsenal.CheckFire(a, time, slack?): (boolean, string?)   -- + "NoAmmo"
		Arsenal.Fire(a, time): number?                -- consumes a round; the auto-reload start when emptied
		Arsenal.CheckReload(a, index, ink, time, slack?): (boolean, string?)
			-- "NotActive" | "NoMagazine" | "Reloading" | "Switching" | "Full" | "NoInk"
		Arsenal.StartReload(a, start, auto?): Reload
		Arsenal.CancelReload(a): boolean
		Arsenal.IsReloadDue(a, now): boolean
		Arsenal.CompleteReload(a, ink): (number, number)   -- rounds added, ink to spend
		Arsenal.TopUp(a, time, ink, spend?): number   -- rounds the stopped gun in hand gained by `time`
		Arsenal.GetAmmo(a, index?), Arsenal.GetMagSize(a, index?)   -- 0 for slots without a magazine
		Arsenal.GetCooldownUntil(a, index?): number?   -- (2026-11-03) when the slot's cooldown ends (nil: none)
		Arsenal.UsesMagazine(a, index?): boolean
	Owner: Chat 32.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Magazine = require(script.Parent.Magazine)
local WeaponSlots = require(script.Parent.WeaponSlots)
local WeaponTuning = require(script.Parent.WeaponTuning)

export type SlotState = {
	Index: number,
	Name: WeaponSlots.SlotName,
	ItemId: string,
	Kind: WeaponSlots.ItemKind,
	Magazine: Magazine.Params?,
	FireInterval: number, -- the spacing owed after this slot's last shot when switching back to it
	Ammo: number,
	LastShot: number?,
	Skin: string,
	TopUpNext: number?, -- (2026-10-12) when the stopped gun gains its next round (TopUp)
	Passives: { string }, -- (2026-10-13) the slot's passive ids (WeaponTuning.effective; {} = plain numbers)
	SwitchTime: number, -- (2026-10-13) seconds to bring this slot into hand (Quick Draw shortens it)
	Cooldown: number, -- (2026-11-03, weapon balance) seconds after each shot before this slot fires again; 0 = none
	CooldownUntil: number?, -- (2026-11-03) when the running cooldown ends (kept through Refill)
}

export type Reload = { Slot: number, Start: number, End: number, Auto: boolean }

export type Arsenal = {
	Slots: { SlotState },
	Active: number,
	SwitchedAt: number?,
	ReadyAt: number, -- the active slot may act from here (switch end, a bolt owed from before a switch)
	Reload: Reload?,
}

local WEAPONS = (WeaponConfig :: any).Weapons :: { [string]: any }
local SUBS = (SubWeaponConfig :: any).Subs :: { [string]: any }
local SWITCH_TIME = WeaponConfig.Framework.Slots.SwitchTime

local Arsenal = {}

Arsenal.SwitchTime = SWITCH_TIME
-- (2026-10-12) seconds without a shot before the gun in hand starts filling back up; (2026-11-03, weapon balance) read
-- from WeaponConfig.Framework.Magazine.TopUpDelay (BalanceConfig Rules.TopUpDelay), 0.5 when missing
local topUpDelay = (WeaponConfig.Framework.Magazine :: any).TopUpDelay
Arsenal.TopUpDelay = if type(topUpDelay) == "number" and topUpDelay >= 0 then topUpDelay else 0.5

local function slotState(index: number, slots: WeaponSlots.SlotLoadout, passives: { [string]: { string } }?): SlotState
	local name: WeaponSlots.SlotName = WeaponSlots.NameOf(index) :: any
	local itemId = (slots :: any)[name] :: string
	local kind: WeaponSlots.ItemKind = WeaponSlots.KindOf(itemId) or "Weapon" :: any
	local ids = WeaponTuning.effective(itemId, if passives ~= nil then passives[name] else nil)
	local definition = if #ids > 0 then WeaponTuning.resolve(itemId, ids)
		elseif kind == "Weapon" then WEAPONS[itemId]
		else SUBS[itemId]
	local magazine = if kind == "Weapon" then Magazine.Params(definition) else nil
	return {
		Index = index,
		Name = name,
		ItemId = itemId,
		Kind = kind,
		Magazine = magazine,
		FireInterval = if kind == "Weapon" and type(definition) == "table" then definition.FireInterval else 0,
		Ammo = if magazine ~= nil then magazine.Size else 0,
		LastShot = nil,
		Skin = WeaponSlots.SkinOf(slots, name),
		Passives = ids,
		SwitchTime = if type(definition) == "table" and type(definition.SwitchTime) == "number"
			then definition.SwitchTime
			else SWITCH_TIME,
		-- (2026-11-03, weapon balance) the tuned definition's Cooldown (Hot Loader shortens it)
		Cooldown = if kind == "Weapon" and type(definition) == "table" and type(definition.Cooldown) == "number" and definition.Cooldown > 0
			then definition.Cooldown
			else 0,
		CooldownUntil = nil,
	}
end

function Arsenal.new(slots: WeaponSlots.SlotLoadout, passives: { [string]: { string } }?): Arsenal
	local sanitized = WeaponSlots.Sanitize(slots)
	local states: { SlotState } = {}
	for index = 1, WeaponSlots.Count do
		table.insert(states, slotState(index, sanitized, passives))
	end
	return {
		Slots = states,
		Active = 1,
		SwitchedAt = nil,
		ReadyAt = -math.huge,
		Reload = nil,
	}
end

function Arsenal.Refill(a: Arsenal)
	for _, slot in a.Slots do
		local magazine = slot.Magazine
		slot.Ammo = if magazine ~= nil then magazine.Size else 0
		slot.LastShot = nil
		slot.TopUpNext = nil
	end
	a.Active = 1
	a.SwitchedAt = nil
	a.ReadyAt = -math.huge
	a.Reload = nil
end

function Arsenal.GetSlot(a: Arsenal, index: number?): SlotState?
	return a.Slots[index or a.Active]
end

function Arsenal.UsesMagazine(a: Arsenal, index: number?): boolean
	local slot = a.Slots[index or a.Active]
	return slot ~= nil and slot.Magazine ~= nil
end

function Arsenal.GetAmmo(a: Arsenal, index: number?): number
	local slot = a.Slots[index or a.Active]
	return if slot ~= nil and slot.Magazine ~= nil then slot.Ammo else 0
end

function Arsenal.GetMagSize(a: Arsenal, index: number?): number
	local slot = a.Slots[index or a.Active]
	local magazine = if slot ~= nil then slot.Magazine else nil
	return if magazine ~= nil then magazine.Size else 0
end

-- (2026-11-03, weapon balance) when the slot's cooldown ends (nil: no cooldown, or none started yet)
function Arsenal.GetCooldownUntil(a: Arsenal, index: number?): number?
	local slot = a.Slots[index or a.Active]
	return if slot ~= nil and slot.Cooldown > 0 then slot.CooldownUntil else nil
end

function Arsenal.CancelReload(a: Arsenal): boolean
	if a.Reload == nil then
		return false
	end
	a.Reload = nil
	return true
end

function Arsenal.Switch(a: Arsenal, index: number, time: number): (boolean, string?)
	if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > WeaponSlots.Count then
		return false, "BadSlot"
	end
	local slot = a.Slots[index]
	if slot == nil or slot.ItemId == "" then
		return false, "EmptySlot"
	end
	if index == a.Active then
		return true, "Same"
	end
	Arsenal.CancelReload(a)
	a.Active = index
	a.SwitchedAt = time
	local ready = time + (slot.SwitchTime or SWITCH_TIME)
	local last = slot.LastShot
	if last ~= nil then
		ready = math.max(ready, last + slot.FireInterval)
	end
	a.ReadyAt = ready
	return true, nil
end

function Arsenal.IsReady(a: Arsenal, time: number, slack: number?): (boolean, string?)
	if time < a.ReadyAt - (slack or 0) then
		return false, "Switching"
	end
	if a.Reload ~= nil then
		return false, "Reloading"
	end
	-- (2026-11-03, weapon balance) the slot in hand waits out its cooldown (the Ink RPG)
	local slot = a.Slots[a.Active]
	if slot ~= nil and slot.Cooldown > 0 and slot.CooldownUntil ~= nil and time < (slot.CooldownUntil :: number) - (slack or 0) then
		return false, "Cooldown"
	end
	return true, nil
end

function Arsenal.CheckFire(a: Arsenal, time: number, slack: number?): (boolean, string?)
	local ready, reason = Arsenal.IsReady(a, time, slack)
	if not ready then
		return false, reason
	end
	local slot = a.Slots[a.Active]
	if slot.Magazine ~= nil and slot.Ammo < 1 then
		return false, "NoAmmo"
	end
	return true, nil
end

-- Records an accepted shot of the active slot (one round for magazine slots). Returns the time an
-- automatic reload starts when this shot emptied the magazine.
function Arsenal.Fire(a: Arsenal, time: number): number?
	local slot = a.Slots[a.Active]
	slot.LastShot = if slot.LastShot ~= nil then math.max(slot.LastShot :: number, time) else time
	if slot.Cooldown > 0 then
		slot.CooldownUntil = time + slot.Cooldown -- (2026-11-03, weapon balance)
	end
	if slot.Magazine == nil then
		return nil
	end
	slot.Ammo = math.max(0, slot.Ammo - 1)
	if slot.Ammo == 0 then
		return Magazine.AutoReloadAt(time)
	end
	return nil
end

function Arsenal.CheckReload(a: Arsenal, index: number, ink: number, time: number, slack: number?): (boolean, string?)
	if index ~= a.Active then
		return false, "NotActive"
	end
	local slot = a.Slots[index]
	local magazine = if slot ~= nil then slot.Magazine else nil
	if magazine == nil then
		return false, "NoMagazine"
	end
	if a.Reload ~= nil then
		return false, "Reloading"
	end
	if time < a.ReadyAt - (slack or 0) then
		return false, "Switching"
	end
	return Magazine.CanReload(magazine, slot.Ammo, ink)
end

-- Starts the active slot's reload at `start` (never before its last shot). CheckReload first.
function Arsenal.StartReload(a: Arsenal, start: number, auto: boolean?): Reload
	local slot = a.Slots[a.Active]
	local magazine = slot.Magazine
	if magazine == nil then
		error("Arsenal.StartReload: the active slot has no magazine", 2)
	end
	local begin = start
	if slot.LastShot ~= nil then
		begin = math.max(begin, slot.LastShot :: number)
	end
	local reload: Reload = {
		Slot = a.Active,
		Start = begin,
		End = Magazine.ReloadEndsAt(magazine, begin),
		Auto = auto == true,
	}
	a.Reload = reload
	return reload
end

function Arsenal.IsReloadDue(a: Arsenal, now: number): boolean
	local reload = a.Reload
	return reload ~= nil and now >= reload.End
end

--[[
	Ends the running reload: the rounds it adds with `ink` in the tank and the ink they cost. `spend`
	(optional) pays that ink and returns false when it could not (nothing is added then); without it the
	caller spends the returned cost. 0 rounds when the tank cannot pay for one.
]]
function Arsenal.CompleteReload(a: Arsenal, ink: number, spend: ((cost: number) -> boolean)?): (number, number)
	local reload = a.Reload
	a.Reload = nil
	if reload == nil then
		return 0, 0
	end
	local slot = a.Slots[reload.Slot]
	local magazine = if slot ~= nil then slot.Magazine else nil
	if magazine == nil then
		return 0, 0
	end
	local rounds = Magazine.RoundsFor(magazine, slot.Ammo, ink)
	if rounds <= 0 then
		return 0, 0
	end
	local cost = Magazine.InkFor(magazine, rounds)
	if spend ~= nil and not spend(cost) then
		return 0, 0
	end
	slot.Ammo += rounds
	return rounds, cost
end

--[[
	(2026-10-12, user request) The gun in hand fills back up once the player stops shooting it: from TopUpDelay
	after its last shot (that shot made since it came into hand), one round every ReloadTime / Size seconds until
	the magazine is full, each paid with InkPerRound ink. `ink` is the tank now; `spend` (optional) pays a round's
	ink and returns false when it could not (the top-up stops there). Returns the rounds added at `time`. Nothing
	happens while a reload runs, while switching, for an empty magazine (the automatic reload owns that) or without
	a magazine.
]]
function Arsenal.TopUp(a: Arsenal, time: number, ink: number, spend: ((cost: number) -> boolean)?): number
	local slot = a.Slots[a.Active]
	local magazine = if slot ~= nil then slot.Magazine else nil
	if slot == nil or magazine == nil then
		return 0
	end
	local last = slot.LastShot
	if a.Reload ~= nil or last == nil or slot.Ammo < 1 or slot.Ammo >= magazine.Size or time < a.ReadyAt then
		slot.TopUpNext = nil
		return 0
	end
	-- a gun switched into hand keeps its rounds until it fires again
	if a.SwitchedAt ~= nil and (last :: number) < (a.SwitchedAt :: number) then
		slot.TopUpNext = nil
		return 0
	end
	local start = (last :: number) + Arsenal.TopUpDelay
	local step = magazine.ReloadTime / math.max(magazine.Size, 1)
	local nextAt = slot.TopUpNext
	if nextAt == nil or nextAt < start then
		nextAt = start + step -- (re)armed after the latest shot
	end
	local added = 0
	local tank = ink
	while time >= (nextAt :: number) and slot.Ammo < magazine.Size do
		local cost = magazine.InkPerRound
		if Magazine.Reserve(magazine, tank) < 1 or (spend ~= nil and not spend(cost)) then
			break
		end
		tank -= cost
		slot.Ammo += 1
		added += 1
		nextAt = (nextAt :: number) + step
	end
	slot.TopUpNext = if slot.Ammo < magazine.Size then nextAt else nil
	return added
end

return table.freeze(Arsenal)

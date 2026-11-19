--!strict
--[[
	ArsenalPredictor — the local combatant's predicted weapon slots, magazines, switch and reload (wave H,
	Chat 32), run on the same Shared/Weapons/Arsenal rules as WeaponService and reconciled with the
	server's record attributes (ActiveSlot, Ammo, Reloading, ReloadEndsAt; Weapon* / Skin* for the slots).

	The client acts at once (a switch, a shot, a reload) and sends the request; the attributes lag one
	round trip. For SettleMargin + the round trip after its last own action the prediction wins; once
	settled, a different server value is adopted (a refused request, a reload the server started, a
	respawn or equip done on the server).

		local p = ArsenalPredictor.new(clock?)            -- clock: os.clock (local actions)
		p:SyncSlots(slots, activeSlot?): boolean          -- rebuild when the slot items / skins changed
		p:Respawn()                                       -- a new life: full magazines, slot 1
		p:Get(): Arsenal?
		p:Act()                                           -- the client just acted (keeps its prediction)
		p:IsSettled(rtt): boolean
		p:SpendRound(): boolean                           -- one round of the active magazine
		p:NoteShot(time): number?                         -- a shot left: last-shot time; the auto reload start when empty
		p:Reconcile(server, rtt): boolean                 -- adopts the server view once settled; true = changed
		p:SetInfinite(fn?)                                -- (2026-10-14, admin dashboard N1) fn() = the AdminInfInk power
		p:IsInfinite(): boolean
		p:KeepFull(): boolean                             -- infinite: refills the magazine in hand, ends its reload
	With the infinite power (WeaponService keeps the server's magazines full the same way) SpendRound takes no round
	and NoteShot never schedules an automatic reload.
	Owner: Chat 32 (private helper of WeaponController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Arsenal = require(ReplicatedStorage.Shared.Weapons.Arsenal)
local Magazine = require(ReplicatedStorage.Shared.Weapons.Magazine)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)

export type ServerView = {
	ActiveSlot: number?,
	Ammo: number?,
	Reloading: boolean,
	ReloadEndsAt: number?,
}

local SETTLE_MARGIN = 0.35 -- seconds on top of the round trip before the server view wins

local ArsenalPredictor = {}
ArsenalPredictor.__index = ArsenalPredictor

type Fields = {
	_clock: () -> number,
	_arsenal: Arsenal.Arsenal?,
	_slots: WeaponSlots.SlotLoadout?,
	_passives: string, -- (2026-10-13) the passives the arsenal was built with (a key)
	_lastAct: number,
	_infinite: (() -> boolean)?, -- (2026-10-14, admin dashboard N1) the AdminInfInk power
}

export type Predictor = typeof(setmetatable({} :: Fields, ArsenalPredictor))

ArsenalPredictor.SettleMargin = SETTLE_MARGIN

function ArsenalPredictor.new(clock: (() -> number)?): Predictor
	return setmetatable({
		_clock = clock or os.clock,
		_arsenal = nil,
		_slots = nil,
		_passives = "",
		_lastAct = -math.huge,
		_infinite = nil,
	} :: Fields, ArsenalPredictor)
end

-- (2026-10-14, admin dashboard N1) The AdminInfInk power: `fn()` true = magazines never run dry (nil = never).
function ArsenalPredictor.SetInfinite(self: Predictor, fn: (() -> boolean)?)
	self._infinite = fn
end

function ArsenalPredictor.IsInfinite(self: Predictor): boolean
	local fn = self._infinite
	return fn ~= nil and fn() == true
end

-- (2026-10-14, admin dashboard N1) With the power: the magazine in hand is full and no reload of it runs. True when
-- something changed (the caller drops a pending automatic reload).
function ArsenalPredictor.KeepFull(self: Predictor): boolean
	local arsenal = self._arsenal
	if arsenal == nil or not self:IsInfinite() then
		return false
	end
	local slot = Arsenal.GetSlot(arsenal)
	local magazine = if slot ~= nil then slot.Magazine else nil
	if slot == nil or magazine == nil then
		return false
	end
	local changed = false
	if slot.Ammo < (magazine :: Magazine.Params).Size then
		slot.Ammo = (magazine :: Magazine.Params).Size
		changed = true
	end
	local reload = arsenal.Reload
	if reload ~= nil and reload.Slot == arsenal.Active then
		arsenal.Reload = nil
		changed = true
	end
	if changed then
		self:Act()
	end
	return changed
end

function ArsenalPredictor.Get(self: Predictor): Arsenal.Arsenal?
	return self._arsenal
end

function ArsenalPredictor.GetSlots(self: Predictor): WeaponSlots.SlotLoadout?
	return self._slots
end

-- Rebuilds the arsenal when the server's slot items or skins differ from ours (equip, new loadout), or (2026-10-13)
-- the passives it published per slot (WeaponTuning: magazines, reloads, fire spacing and switch time follow them).
function ArsenalPredictor.SyncSlots(
	self: Predictor,
	slots: WeaponSlots.SlotLoadout,
	activeSlot: number?,
	passives: { [string]: { string } }?
): boolean
	local key = ""
	for _, name in WeaponSlots.Names do
		local ids = if passives ~= nil then passives[name] else nil
		key ..= name .. "=" .. (if ids ~= nil then table.concat(ids, ",") else "") .. ";"
	end
	if self._arsenal ~= nil and WeaponSlots.Equal(self._slots, slots) and key == self._passives then
		return false
	end
	self._slots = slots
	self._passives = key
	local arsenal = Arsenal.new(slots, passives)
	if type(activeSlot) == "number" and arsenal.Slots[activeSlot] ~= nil then
		arsenal.Active = activeSlot
	end
	self._arsenal = arsenal
	self._lastAct = -math.huge
	return true
end

function ArsenalPredictor.Respawn(self: Predictor)
	local arsenal = self._arsenal
	if arsenal ~= nil then
		Arsenal.Refill(arsenal)
	end
	self._lastAct = -math.huge
end

function ArsenalPredictor.Act(self: Predictor)
	self._lastAct = self._clock()
end

function ArsenalPredictor.IsSettled(self: Predictor, rtt: number): boolean
	return self._clock() - self._lastAct > math.max(0, rtt) + SETTLE_MARGIN
end

function ArsenalPredictor.SpendRound(self: Predictor): boolean
	local arsenal = self._arsenal
	local slot = if arsenal ~= nil then Arsenal.GetSlot(arsenal) else nil
	-- (2026-10-14, admin dashboard N1) the AdminInfInk power: the round is not taken (the server's comes back too)
	if slot ~= nil and slot.Magazine ~= nil and self:IsInfinite() then
		slot.Ammo = (slot.Magazine :: Magazine.Params).Size
		self:Act()
		return true
	end
	if slot == nil or slot.Magazine == nil or slot.Ammo < 1 then
		return false
	end
	slot.Ammo -= 1
	self:Act()
	return true
end

-- A predicted shot of the active slot left at `time` (rounds are spent by SpendRound). Returns the
-- automatic reload start when the magazine is now empty.
function ArsenalPredictor.NoteShot(self: Predictor, time: number): number?
	local arsenal = self._arsenal
	local slot = if arsenal ~= nil then Arsenal.GetSlot(arsenal) else nil
	if slot == nil then
		return nil
	end
	slot.LastShot = if slot.LastShot ~= nil then math.max(slot.LastShot :: number, time) else time
	-- (2026-11-03, weapon balance) a cooldown slot (the Ink RPG) waits like the server's Arsenal.Fire makes it wait
	if (slot :: any).Cooldown ~= nil and (slot :: any).Cooldown > 0 then
		(slot :: any).CooldownUntil = time + (slot :: any).Cooldown
	end
	self:Act()
	if slot.Magazine ~= nil and slot.Ammo <= 0 and not self:IsInfinite() then
		return Magazine.AutoReloadAt(time)
	end
	return nil
end

-- Adopts the server's view once our own actions have settled. Returns true when something changed.
function ArsenalPredictor.Reconcile(self: Predictor, server: ServerView, rtt: number): boolean
	local arsenal = self._arsenal
	if arsenal == nil or not self:IsSettled(rtt) then
		return false
	end
	local changed = false
	local active = server.ActiveSlot
	if type(active) == "number" and active ~= arsenal.Active and arsenal.Slots[active] ~= nil then
		arsenal.Active = active
		arsenal.ReadyAt = -math.huge
		arsenal.Reload = nil
		changed = true
	end
	local slot = Arsenal.GetSlot(arsenal)
	local magazine = if slot ~= nil then slot.Magazine else nil
	if slot ~= nil and magazine ~= nil and type(server.Ammo) == "number" and server.Ammo ~= slot.Ammo then
		slot.Ammo = math.clamp(server.Ammo :: number, 0, magazine.Size)
		changed = true
	end
	local reloading = arsenal.Reload ~= nil
	if server.Reloading ~= reloading then
		local ends = server.ReloadEndsAt
		if server.Reloading and magazine ~= nil and type(ends) == "number" then
			arsenal.Reload = { Slot = arsenal.Active, Start = ends - magazine.ReloadTime, End = ends, Auto = true }
		else
			arsenal.Reload = nil
		end
		changed = true
	end
	return changed
end

return ArsenalPredictor

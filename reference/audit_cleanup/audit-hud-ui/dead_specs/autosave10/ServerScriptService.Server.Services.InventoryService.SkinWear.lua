--!strict
--[[
	InventoryService/SkinWear — (2026-10-30, minimal Weapons screen W3 ★A, option b: additive, no schema bump;
	reference/lobby_minimal/build/weapons/CHANGES.md) the pure rules for the skin worn PER GUN: the profile's
	SkinByGun = { [ItemId]: SkinId } (only non-default skins are stored; "Default" removes the entry). Never yields and
	never touches services (Inventory runs these inside DataService:Update mutators and on copies).

	  SkinWear.plan(profile, itemId, skinId, skins?) -> (true) | (false, reason, detail)   RequestWearSkin's checks, in
	      order: Malformed (not two 1..MaxIdLength strings), UnknownItem (not a shown arsenal item: specials, hidden and
	      unknown ids), NotOwned (the gun), UnknownSkin, WrongSkin (another item's), SkinNotOwned. "Default" always fits.
	  SkinWear.same(profile, itemId, skinId) -> boolean   nothing would change (SkinByGun and every slot holding the gun)
	  SkinWear.apply(profile, itemId, skinId) -> number   writes SkinByGun and the skin of every saved loadout slot that
	      holds the gun; returns how many slots changed
	  SkinWear.applyLoadout(loadout, itemId, skinId) -> number   the same for one loadout table (the Equip frame's slots)
	  SkinWear.worn(profile, itemId, skins?) -> skinId?   the stored skin when it still fits (owned, that gun's), else nil
	  SkinWear.dress(profile, loadout, skins?) -> loadout   a copy in which every slot showing "Default" (or nothing)
	      wears its gun's stored skin: what a spawn equips, so a gun picked at match join wears its skin
	Owner: lm-weapons (minimal lobby build).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Arsenal = require(script.Parent.Arsenal)

type LoadoutData = Arsenal.LoadoutData

export type Reason = "Malformed" | "UnknownItem" | "NotOwned" | "UnknownSkin" | "WrongSkin" | "SkinNotOwned"

local SLOTS = ItemCatalog.SlotNames
local MAX_ID = ItemCatalog.MaxIdLength
local DEFAULT_SKIN = ItemCatalog.DefaultSkinId

local SkinWear = {}

SkinWear.DefaultSkin = DEFAULT_SKIN

local function shortString(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_ID
end

function SkinWear.plan(profile: any, itemId: any, skinId: any, skins: Arsenal.Skins?): (boolean, Reason?, string?)
	if not shortString(itemId) or not shortString(skinId) then
		return false, "Malformed", nil
	end
	if ItemCatalog.SlotOf(itemId) == nil then
		return false, "UnknownItem", itemId
	end
	if not Arsenal.ownsItem(profile, itemId) then
		return false, "NotOwned", itemId
	end
	if skinId == DEFAULT_SKIN then
		return true, nil, nil
	end
	local skin = (skins or ItemCatalog.Skins)[skinId]
	if skin == nil then
		return false, "UnknownSkin", skinId
	end
	if skin.ItemId ~= itemId then
		return false, "WrongSkin", string.format("%s on %s", skinId, itemId)
	end
	if not Arsenal.ownsSkin(profile, skinId, skins) then
		return false, "SkinNotOwned", skinId
	end
	return true, nil, nil
end

local function stored(profile: any, itemId: string): string?
	local byGun = profile.SkinByGun
	return if type(byGun) == "table" then byGun[itemId] else nil
end

function SkinWear.same(profile: any, itemId: string, skinId: string): boolean
	local want = if skinId == DEFAULT_SKIN then nil else skinId
	if stored(profile, itemId) ~= want then
		return false
	end
	for _, loadout in profile.Loadouts do
		for _, slot in SLOTS do
			if (loadout :: any)[slot] == itemId and (loadout.Skins[slot] or DEFAULT_SKIN) ~= skinId then
				return false
			end
		end
	end
	return true
end

function SkinWear.applyLoadout(loadout: any, itemId: string, skinId: string): number
	local changed = 0
	for _, slot in SLOTS do
		if loadout[slot] == itemId and loadout.Skins[slot] ~= skinId then
			loadout.Skins[slot] = skinId
			changed += 1
		end
	end
	return changed
end

function SkinWear.apply(profile: any, itemId: string, skinId: string): number
	if type(profile.SkinByGun) ~= "table" then
		profile.SkinByGun = {}
	end
	profile.SkinByGun[itemId] = if skinId == DEFAULT_SKIN then nil else skinId
	local changed = 0
	for _, loadout in profile.Loadouts do
		changed += SkinWear.applyLoadout(loadout, itemId, skinId)
	end
	return changed
end

function SkinWear.worn(profile: any, itemId: string, skins: Arsenal.Skins?): string?
	local skinId = stored(profile, itemId)
	if skinId == nil or skinId == DEFAULT_SKIN then
		return nil
	end
	return if Arsenal.canUseSkin(profile, itemId, skinId, skins) then skinId else nil
end

function SkinWear.dress(profile: any, loadout: LoadoutData, skins: Arsenal.Skins?): LoadoutData
	local dressed = table.clone(loadout)
	dressed.Skins = table.clone(loadout.Skins)
	for _, slot in SLOTS do
		local itemId = (loadout :: any)[slot]
		if type(itemId) == "string" and (dressed.Skins[slot] or DEFAULT_SKIN) == DEFAULT_SKIN then
			local skinId = SkinWear.worn(profile, itemId, skins)
			if skinId ~= nil then
				dressed.Skins[slot] = skinId
			end
		end
	end
	return dressed
end

return SkinWear

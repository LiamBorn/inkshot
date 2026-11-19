--!strict
-- Wave H loadouts (Chat 35): Arsenal.validateSlots (slot types, hidden items, ownership, skins, specials),
-- SaveLoadout / SelectLoadout / the legacy one-weapon SetLoadout, GetLoadout's shape (slots, skins,
-- legacy fields), LoadoutChanged, repairs, and the RequestSaveLoadout / RequestSelectLoadout /
-- RequestSetLoadout handlers (violations, re-syncs, Notify answers). Legacy Ownership rules: Menus specs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local InventoryFolder = ServerScriptService.Server.Services.InventoryService
local Arsenal = require(InventoryFolder.Arsenal)
local ProfileSchema = require(ServerScriptService.Server.Services.DataService.ProfileSchema)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1700000000
local FUTURE = Support.FUTURE_SKINS -- future sellable skins (the real catalog has none today)
local DEFAULT_SKINS = { Primary = "Default", Secondary = "Default", Utility = "Default" }

-- A stored v4 profile owning the starters plus `extra` keys (item ids or FUTURE skin ids).
local function owner(extra: { string }?, level: number?): any
	local profile: any = ProfileSchema.new(NOW)
	profile.Level = level or 1
	local keys: { string } = extra or {}
	for _, key in keys do
		local skin = FUTURE[key]
		local copy = if skin ~= nil
			then { ItemId = skin.ItemId, SkinId = key, Serial = 1, AcquiredAt = NOW }
			else { ItemId = key, Serial = 1, AcquiredAt = NOW }
		profile.Inventory.Items["i" .. profile.Inventory.NextId] = copy
		profile.Inventory.NextId += 1
	end
	return profile
end

local function slots(primary: any, secondary: any, utility: any, special: any, skins: any?): any
	return { Primary = primary, Secondary = secondary, Utility = utility, Special = special, Skins = skins }
end

return function(t: TestKit.Context)
	local function rejects(payload: any, expected: string, profile: any?, skins: any?)
		local result, reason, detail = Arsenal.validateSlots(profile or owner(), payload, skins)
		t.expect(result).toBeNil()
		t.expect(reason).toBe(expected)
		t.expect(type(detail)).toBe("string")
	end

	t.describe("validateSlots", function()
		t.it("accepts the starter loadout, fills the free Default skin and returns a clean copy", function()
			local payload = slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam")
			payload.Extra = "ignored"
			local result = Arsenal.validateSlots(owner(), payload)
			t.expect(result).toEqual({
				Primary = "InkAK",
				Secondary = "InkPistol",
				Utility = "InkGrenade",
				Special = "TidalSlam",
				Skins = DEFAULT_SKINS,
			})
			t.expect(result == payload).toBe(false)
		end)

		t.it("rejects malformed payloads", function()
			rejects(nil, "Malformed")
			rejects("InkAK", "Malformed")
			rejects({}, "Malformed")
			rejects(slots("InkAK", "InkPistol", "InkGrenade", nil), "Malformed")
			rejects(slots(5, "InkPistol", "InkGrenade", "TidalSlam"), "Malformed")
			rejects(slots("", "InkPistol", "InkGrenade", "TidalSlam"), "Malformed")
			rejects(slots(string.rep("x", 65), "InkPistol", "InkGrenade", "TidalSlam"), "Malformed")
			rejects(slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", "skins"), "Malformed")
			rejects(slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Melee = "Default" }), "Malformed")
		end)

		t.it("rejects unknown ids and skins", function()
			rejects(slots("Bazooka", "InkPistol", "InkGrenade", "TidalSlam"), "UnknownItem")
			rejects(slots("InkAK", "InkPistol", "InkGrenade", "MegaLaser"), "UnknownItem")
			rejects(slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = "InkAK_Gold" }), "UnknownSkin")
		end)

		t.it("puts only arsenal items of the slot in each slot (primary-only in Primary, ...)", function()
			local all = owner({ "InkSniper", "InkRPG" })
			rejects(slots("InkPistol", "InkPistol", "InkGrenade", "TidalSlam"), "WrongSlot", all)
			rejects(slots("InkAK", "InkSniper", "InkGrenade", "TidalSlam"), "WrongSlot", all)
			rejects(slots("InkAK", "InkPistol", "InkAK", "TidalSlam"), "WrongSlot", all)
			rejects(slots("InkRPG", "InkPistol", "InkGrenade", "TidalSlam"), "WrongSlot", all)
			rejects(slots("InkAK", "InkPistol", "InkGrenade", "InkAK"), "WrongSlot", all)
			rejects(slots("InkAK", "InkPistol", "TidalSlam", "TidalSlam"), "WrongSlot", all)
		end)

		t.it("never allows the hidden INKWAVE weapons, even when owned", function()
			local roller = owner({ "SwellRoller", "GyreSplatling" })
			rejects(slots("SwellRoller", "InkPistol", "InkGrenade", "TidalSlam"), "Hidden", roller)
			rejects(slots("GyreSplatling", "InkPistol", "InkGrenade", "TidalSlam"), "Hidden", roller)
		end)

		t.it("needs owned items and a special of the level", function()
			rejects(slots("InkSniper", "InkPistol", "InkGrenade", "TidalSlam"), "NotOwned")
			rejects(slots("InkAK", "InkPistol", "InkRPG", "TidalSlam"), "NotOwned")
			-- every launch special unlocks at level 1 (ItemCatalog UnlockLevel); a special above the level is refused
			t.expect((Arsenal.validateSlots(owner(), slots("InkAK", "InkPistol", "InkGrenade", "InkTempest")))).never.toBeNil()
			rejects(slots("InkAK", "InkPistol", "InkGrenade", "InkTempest"), "NotOwned", owner(nil, 0))
		end)

		t.it("takes the free Default skin on any slot; no other skin exists in the catalog today", function()
			local result = Arsenal.validateSlots(owner(), slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Utility = "Default" }))
			t.expect(result).never.toBeNil()
			t.expect((result :: any).Skins).toEqual(DEFAULT_SKINS)
			rejects(slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = "InkAK_Gold" }), "UnknownSkin")
			rejects(slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = "InkAK_Ivory" }), "UnknownSkin")
		end)

		t.it("future skins: only an owned skin of the slot's own item", function()
			rejects(slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = "InkAK_Gold" }), "SkinNotOwned", nil, FUTURE)
			rejects(
				slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = "InkSniper_Gold" }),
				"WrongSkin",
				owner({ "InkSniper", "InkSniper_Gold" }),
				FUTURE
			)
			local gold = owner({ "InkSniper", "InkSniper_Gold" })
			local result = Arsenal.validateSlots(gold, slots("InkSniper", "InkPistol", "InkGrenade", "TidalSlam", { Primary = "InkSniper_Gold" }), FUTURE)
			t.expect(result).never.toBeNil()
			t.expect((result :: any).Skins).toEqual({ Primary = "InkSniper_Gold", Secondary = "Default", Utility = "Default" })
			t.expect(Arsenal.canUseSkin(gold, "InkSniper", "InkSniper_Gold", FUTURE)).toBe(true)
			t.expect(Arsenal.canUseSkin(gold, "InkSniper", "Default", FUTURE)).toBe(true)
			t.expect(Arsenal.canUseSkin(gold, "SwellRoller", "Default", FUTURE)).toBe(false) -- not a loadout item
			t.expect(Arsenal.canUseSkin(gold, "InkAK", "InkSniper_Gold", FUTURE)).toBe(false)
		end)
	end)

	t.describe("repair", function()
		t.it("keeps valid picks, falls back to the starter item / special / default skin", function()
			local profile = owner({ "InkSniper" })
			local repaired, changed = Arsenal.repairLoadout(profile, slots("InkSniper", "InkRPG", "SwellRoller", "MegaLaser", {
				Primary = "InkSniper_Gold",
				Secondary = "Default",
			}))
			t.expect(changed).toBe(true)
			t.expect(repaired).toEqual({
				Primary = "InkSniper",
				Secondary = "InkPistol",
				Utility = "InkGrenade",
				Special = "TidalSlam",
				Skins = DEFAULT_SKINS,
			})
			local same, unchanged = Arsenal.repairLoadout(profile, repaired)
			t.expect(unchanged).toBe(false)
			t.expect(same).toEqual(repaired)
		end)
	end)

	t.describe("SaveLoadout, SelectLoadout, GetLoadout", function()
		t.it("saves a loadout to its index, selects it and answers GetLoadout with slots, skins and legacy fields", function()
			local env = Support.inventory(nil, FUTURE)
			local player, profile = Support.join(env, 1)
			Support.set(env.Server, player, { Currency = 10000 })
			t.expect((env.Inventory:Purchase(player, "InkSniper"))).toBe(true)
			t.expect((env.Inventory:Purchase(player, "InkSniper", "InkSniper_Gold"))).toBe(true) -- a future skin
			local ok, reason = env.Inventory:SaveLoadout(player, 3, slots("InkSniper", "InkPistol", "InkGrenade", "TidalSlam", { Primary = "InkSniper_Gold" }))
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(profile.Data.Loadouts[3].Primary).toBe("InkSniper")
			t.expect(#env.Changes).toBe(0) -- loadout 1 is still the selected one
			t.expect((env.Inventory:SelectLoadout(player, 3))).toBe(true)
			t.expect(profile.Data.SelectedLoadout).toBe(3)
			t.expect(#env.Changes).toBe(1)
			t.expect(env.Indices[#env.Indices].Index).toBe(3)
			local info = env.Inventory:GetLoadout(player)
			t.expect(info).toEqual({
				Index = 3,
				Primary = "InkSniper",
				Secondary = "InkPistol",
				Utility = "InkGrenade",
				Special = "TidalSlam",
				Skins = { Primary = "InkSniper_Gold", Secondary = "Default", Utility = "Default" },
				WeaponId = "InkSniper",
				SubWeaponId = "InkGrenade",
				SpecialId = "TidalSlam",
			})
			t.expect(env.Changes[1].Loadout).toEqual(info)
			t.expect(env.Inventory:GetLoadout(player, 1).Primary).toBe("InkAK")
			t.expect(env.Inventory:GetLoadout(player, 9).Index).toBe(3) -- a bad index: the selected loadout
			-- saving the selected loadout fires LoadoutChanged; re-sending it is a no-op
			t.expect((env.Inventory:SaveLoadout(player, 3, slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam")))).toBe(true)
			t.expect(#env.Changes).toBe(2)
			local revision = profile.Revision
			t.expect((env.Inventory:SaveLoadout(player, 3, slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam")))).toBe(true)
			t.expect(profile.Revision).toBe(revision)
			t.expect(#env.Changes).toBe(2)
		end)

		t.it("refuses bad indices and unloaded players; GetLoadout answers the starter loadout", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			t.expect((select(2, env.Inventory:SaveLoadout(player, 0, slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam"))))).toBe("BadIndex")
			t.expect((select(2, env.Inventory:SelectLoadout(player, 5)))).toBe("BadIndex")
			t.expect((select(2, env.Inventory:SelectLoadout(player, 1.5)))).toBe("BadIndex")
			local stranger = Support.fakePlayer(404)
			t.expect((select(2, env.Inventory:SelectLoadout(stranger, 2)))).toBe("NotLoaded")
			local starter = env.Inventory:GetLoadout(stranger)
			t.expect(starter.Index).toBe(1)
			t.expect(starter.Primary).toBe(ItemCatalog.StarterLoadout.Primary)
			t.expect(starter.WeaponId).toBe(ItemCatalog.DefaultLoadout.WeaponId)
			t.expect(starter.Skins).toEqual(DEFAULT_SKINS)
		end)

		t.it("maps the legacy one-weapon SetLoadout onto the selected loadout and restores a GetLoadout copy", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			Support.set(env.Server, player, { Currency = 10000, Level = 2 })
			t.expect((env.Inventory:Purchase(player, "InkRPG"))).toBe(true)
			local original = env.Inventory:GetLoadout(player)
			t.expect((env.Inventory:SetLoadout(player, { WeaponId = "InkRPG", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" }))).toBe(true)
			local loadout = profile.Data.Loadouts[1]
			t.expect(loadout.Utility).toBe("InkRPG") -- the weapon took Utility: the sub does not replace it
			t.expect(loadout.Skins.Utility).toBe("Default")
			t.expect(loadout.Special).toBe("InkTempest")
			t.expect(env.Inventory:GetLoadout(player).SubWeaponId).toBe("InkGrenade") -- legacy view of a non-sub utility
			t.expect((env.Inventory:SetLoadout(player, { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }))).toBe(true)
			t.expect(profile.Data.Loadouts[1].Utility).toBe("InkGrenade")
			-- refusals keep the legacy reasons (+ Hidden)
			t.expect((select(2, env.Inventory:SetLoadout(player, { WeaponId = "Bazooka", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })))).toBe("UnknownItem")
			t.expect((select(2, env.Inventory:SetLoadout(player, { WeaponId = "InkGrenade", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })))).toBe("WrongSlot")
			t.expect((select(2, env.Inventory:SetLoadout(player, { WeaponId = "SwellRoller", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })))).toBe("Hidden")
			t.expect((select(2, env.Inventory:SetLoadout(player, { WeaponId = "InkSniper", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })))).toBe("NotOwned")
			t.expect((select(2, env.Inventory:SetLoadout(player, { WeaponId = "InkAK" })))).toBe("Malformed")
			-- a GetLoadout copy (slot shape with Index) restores exactly
			t.expect((env.Inventory:SetLoadout(player, original))).toBe(true)
			t.expect(env.Inventory:GetLoadout(player)).toEqual(original)
		end)

		t.it("repairs every stored loadout on sync and fires LoadoutChanged for the selected one", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			local broken = slots("InkSniper", "InkRPG", "SwellRoller", "MegaLaser", { Primary = "InkSniper_Gold" })
			Support.set(env.Server, player, {
				Loadouts = { broken, table.clone(profile.Data.Loadouts[2]), broken, table.clone(profile.Data.Loadouts[4]) },
			})
			local before = #env.Changes
			env.Inventory:SyncUnlocks(player)
			local starter = ProfileSchema.starterLoadout()
			t.expect(profile.Data.Loadouts[1]).toEqual(starter)
			t.expect(profile.Data.Loadouts[3]).toEqual(starter)
			t.expect(#env.Changes).toBe(before + 1)
			t.expect(env.Changes[#env.Changes].Loadout.Primary).toBe("InkAK")
		end)
	end)

	t.describe("request handlers", function()
		t.it("RequestSaveLoadout: saves, answers LoadoutResult and re-sends nothing on success", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			Support.set(env.Server, player, { Level = 2 })
			local payload = slots("InkAK", "InkPistol", "InkGrenade", "InkTempest")
			payload.Index = 2
			local ok = env.Inventory:HandleSaveLoadoutRequest(player, payload)
			t.expect(ok).toBe(true)
			t.expect(profile.Data.Loadouts[2].Special).toBe("InkTempest")
			t.expect(env.Notes[#env.Notes].Kind).toBe("LoadoutResult")
			t.expect(env.Notes[#env.Notes].Data).toEqual({ Action = "Save", Index = 2, Ok = true })
			t.expect(#env.Reports).toBe(0)
		end)

		t.it("RequestSaveLoadout: reports refusals (Malformed Medium, others Low), re-syncs and answers the reason", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			local unowned = slots("InkSniper", "InkPistol", "InkGrenade", "TidalSlam")
			unowned.Index = 1
			t.expect((select(2, env.Inventory:HandleSaveLoadoutRequest(player, unowned)))).toBe("NotOwned")
			t.expect(env.Reports[1].Category).toBe("Inventory.SaveLoadout")
			t.expect(env.Reports[1].Severity).toBe("Low")
			t.expect(env.Syncs).toEqual({ player })
			t.expect(env.Notes[#env.Notes].Data).toEqual({ Action = "Save", Index = 1, Ok = false, Reason = "NotOwned" })
			local malformed = slots(5, "InkPistol", "InkGrenade", "TidalSlam")
			malformed.Index = 1
			env.Inventory:HandleSaveLoadoutRequest(player, malformed)
			t.expect(env.Reports[2].Severity).toBe("Medium")
			t.expect(profile.Data.Loadouts[1].Primary).toBe("InkAK")
			t.expect(#env.Changes).toBe(0)
		end)

		t.it("RequestSelectLoadout: selects, publishes LoadoutIndex and answers", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			t.expect((env.Inventory:HandleSelectLoadoutRequest(player, { Index = 4 }))).toBe(true)
			t.expect(profile.Data.SelectedLoadout).toBe(4)
			t.expect(env.Indices[#env.Indices].Index).toBe(4)
			t.expect(env.Notes[#env.Notes].Data).toEqual({ Action = "Select", Index = 4, Ok = true })
			-- four identical starter loadouts: selecting another index is a change of index only
			t.expect(#env.Changes).toBe(1)
		end)

		t.it("RequestSetLoadout (legacy): reports unowned picks Low and malformed ones Medium, re-syncs", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			local ok, reason = env.Inventory:HandleSetLoadoutRequest(player, { WeaponId = "InkShotgun", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotOwned")
			t.expect(env.Reports[1].Category).toBe("Inventory.SetLoadout")
			t.expect(env.Reports[1].Severity).toBe("Low")
			t.expect(env.Syncs).toEqual({ player })
			env.Inventory:HandleSetLoadoutRequest(player, { WeaponId = 12 })
			env.Inventory:HandleSetLoadoutRequest(player, "hack")
			t.expect(env.Reports[2].Severity).toBe("Medium")
			t.expect(env.Reports[3].Severity).toBe("Medium")
			t.expect(profile.Data.Loadouts[1].Primary).toBe("InkAK")
		end)

		t.it("ignores requests from players whose profile is not loaded (no report, no answer)", function()
			local env = Support.inventory()
			Support.join(env, 1)
			local stranger = Support.fakePlayer(404)
			local payload = slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam")
			payload.Index = 1
			t.expect((select(2, env.Inventory:HandleSaveLoadoutRequest(stranger, payload)))).toBe("NotLoaded")
			t.expect((select(2, env.Inventory:HandleSelectLoadoutRequest(stranger, { Index = 1 })))).toBe("NotLoaded")
			t.expect((select(2, env.Inventory:HandleSetLoadoutRequest(stranger, { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })))).toBe("NotLoaded")
			t.expect(#env.Reports).toBe(0)
			t.expect(#env.Syncs).toBe(0)
			t.expect(#env.Notes).toBe(0)
		end)
	end)
end

--!strict
-- Data/EquipLoadout (2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md §10.2, D2 A / D7 A): the Equip frame's
-- server side. Random loadout slots (validateSlots, rolled, repairLoadout, saved, GetLoadout), the unsaved slots for the
-- next spawn (EquipNextSpawn / RequestEquipLoadout, GetSpawnLoadout, one roll per spawn, cleared by SelectLoadout /
-- Forget / ClearPending) and the RequestEquipLoadout / RequestSaveLoadout validators.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local InventoryFolder = ServerScriptService.Server.Services.InventoryService
local Arsenal = require(InventoryFolder.Arsenal)
local Inventory = require(InventoryFolder.Inventory)
local ProfileSchema = require(ServerScriptService.Server.Services.DataService.ProfileSchema)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1700000000

local function owner(extra: { string }?): any
	local profile: any = ProfileSchema.new(NOW)
	for _, key in extra or {} do
		profile.Inventory.Items["i" .. profile.Inventory.NextId] = { ItemId = key, Serial = 1, AcquiredAt = NOW }
		profile.Inventory.NextId += 1
	end
	return profile
end

local function slots(primary: string, secondary: string, utility: string, special: string, random: any?): any
	return { Primary = primary, Secondary = secondary, Utility = utility, Special = special, Random = random }
end

local function last(list: { string }): string
	return list[#list]
end

return function(t: TestKit.Context)
	t.describe("Random slots (Arsenal)", function()
		t.it("validateSlots keeps the true entries and refuses anything but slot names -> booleans", function()
			local result = Arsenal.validateSlots(owner(), slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = true, Special = true, Utility = false }))
			t.expect(result).never.toBeNil()
			t.expect((result :: any).Random).toEqual({ Primary = true, Special = true })
			local none = Arsenal.validateSlots(owner(), slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = false }))
			t.expect((none :: any).Random).toBeNil()
			for _, bad in { "Primary", { Melee = true }, { Primary = "yes" }, { true } } :: { any } do
				local refused, reason = Arsenal.validateSlots(owner(), slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", bad))
				t.expect(refused).toBeNil()
				t.expect(reason).toBe("Malformed")
			end
		end)

		t.it("rolled picks one owned item of the slot, keeps a skin only on the same item and drops the field", function()
			local profile = owner({ "InkSniper", "InkShotgun" })
			local loadout: any = {
				Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam",
				Skins = { Primary = "InkAK_Koi", Secondary = "Default", Utility = "Default" },
				Random = { Primary = true, Special = true },
			}
			local result = Arsenal.rolled(profile, loadout, last)
			t.expect(result.Random).toBeNil()
			t.expect(result.Primary).toBe("InkSniper") -- AK, Shotgun, Sniper owned (shop order): the last one
			t.expect(result.Skins.Primary).toBe("Default") -- a new gun starts on its default skin
			t.expect(result.Special == "TidalSlam" or result.Special == "InkTempest").toBe(true)
			t.expect(result.Secondary).toBe("InkPistol")
			local kept = Arsenal.rolled(profile, loadout, function(list: { string }): string
				return if table.find(list, "InkAK") ~= nil then "InkAK" else list[1]
			end)
			t.expect(kept.Skins.Primary).toBe("InkAK_Koi") -- the same item keeps its skin
			local bogus = Arsenal.rolled(profile, loadout, function(): string
				return "NotOwned"
			end)
			t.expect(bogus.Primary).toBe("InkAK") -- a bad roll falls back to the first owned item
			t.expect(loadout.Random).toEqual({ Primary = true, Special = true }) -- the input is not modified
		end)

		t.it("repairLoadout keeps valid Random slots (an unowned fallback is repaired, the roll stays)", function()
			local profile = owner()
			local repaired, changed = Arsenal.repairLoadout(profile, {
				Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam",
				Skins = { Primary = "Default", Secondary = "Default", Utility = "Default" },
				Random = { Primary = true, Melee = true },
			})
			t.expect(changed).toBe(true)
			t.expect(repaired.Primary).toBe("InkAK")
			t.expect((repaired :: any).Random).toEqual({ Primary = true })
			local same, unchanged = Arsenal.repairLoadout(profile, repaired)
			t.expect(unchanged).toBe(false)
			t.expect((same :: any).Random).toEqual({ Primary = true })
			t.expect(Arsenal.sameLoadout(repaired, { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} })).toBe(false)
		end)
	end)

	t.describe("saved Random and the next spawn (Inventory)", function()
		t.it("saves Random into a loadout, GetLoadout shows it, a spawn rolls it", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			Support.set(env.Server, player, { Currency = 10000 })
			t.expect((env.Inventory:Purchase(player, "InkSniper"))).toBe(true)
			local ok, reason = env.Inventory:SaveLoadout(player, 1, slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = true }))
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(profile.Data.Loadouts[1].Random).toEqual({ Primary = true })
			t.expect((ProfileSchema.validate(profile.Data))).toBe(true)
			t.expect(env.Inventory:GetLoadout(player).Random).toEqual({ Primary = true })
			t.expect(env.Inventory:GetLoadout(player).Primary).toBe("InkAK") -- the stored fallback
			local spawn = env.Inventory:GetSpawnLoadout(player, last)
			t.expect(spawn.Primary).toBe("InkSniper")
			t.expect(spawn.Random).toBeNil()
			-- saving without Random clears it (another screen saved real items)
			t.expect((env.Inventory:SaveLoadout(player, 1, slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam")))).toBe(true)
			t.expect(profile.Data.Loadouts[1].Random).toBeNil()
		end)

		t.it("EquipNextSpawn: validated like a save, used by the next spawn, never written to the profile", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			local refused, reason = env.Inventory:EquipNextSpawn(player, slots("InkSniper", "InkPistol", "InkGrenade", "TidalSlam"))
			t.expect(refused).toBe(false)
			t.expect(reason).toBe("NotOwned")
			t.expect(env.Inventory:HasPending(player)).toBe(false)
			local revision = profile.Revision
			t.expect((env.Inventory:EquipNextSpawn(player, slots("InkAK", "InkPistol", "InkGrenade", "InkTempest")))).toBe(true)
			t.expect(env.Inventory:HasPending(player)).toBe(true)
			t.expect(profile.Revision).toBe(revision)
			t.expect(profile.Data.Loadouts[1].Special).toBe("TidalSlam")
			Inventory.RollWindow = -1 -- no cache between the calls of this test
			local spawn = env.Inventory:GetSpawnLoadout(player)
			t.expect(spawn.Special).toBe("InkTempest")
			t.expect(spawn.Index).toBe(1)
			t.expect(env.Inventory:GetLoadout(player).Special).toBe("TidalSlam") -- the saved one is untouched
			Inventory.RollWindow = 2
		end)

		t.it("one Random roll per spawn: calls inside RollWindow share it", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			Support.set(env.Server, player, { Currency = 10000 })
			t.expect((env.Inventory:Purchase(player, "InkSniper"))).toBe(true)
			t.expect((env.Inventory:EquipNextSpawn(player, slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = true })))).toBe(true)
			local first = env.Inventory:GetSpawnLoadout(player, last)
			local second = env.Inventory:GetSpawnLoadout(player, function(list: { string }): string
				return list[1]
			end)
			t.expect(first.Primary).toBe("InkSniper")
			t.expect(second.Primary).toBe("InkSniper") -- the same roll (equipInitial + CharacterSpawned agree)
		end)

		t.it("SelectLoadout, Forget and ClearPending drop the unsaved slots", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			local function arm()
				t.expect((env.Inventory:EquipNextSpawn(player, slots("InkAK", "InkPistol", "InkGrenade", "InkTempest")))).toBe(true)
			end
			arm()
			t.expect((env.Inventory:SelectLoadout(player, 2))).toBe(true)
			t.expect(env.Inventory:HasPending(player)).toBe(false)
			arm()
			env.Inventory:ClearPending(nil)
			t.expect(env.Inventory:HasPending(player)).toBe(false)
			arm()
			env.Inventory:ClearPending(player)
			t.expect(env.Inventory:HasPending(player)).toBe(false)
			arm()
			env.Inventory:Forget(player)
			t.expect(env.Inventory:HasPending(player)).toBe(false)
			Inventory.RollWindow = -1
			t.expect(env.Inventory:GetSpawnLoadout(player).Special).toBe("TidalSlam") -- back to loadout 2
			Inventory.RollWindow = 2
		end)

		t.it("re-selecting the loadout already selected (the lobby deploy) keeps the unsaved slots", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			t.expect((env.Inventory:EquipNextSpawn(player, slots("InkAK", "InkPistol", "InkGrenade", "InkTempest")))).toBe(true)
			t.expect((env.Inventory:SelectLoadout(player, 1))).toBe(true)
			t.expect(env.Inventory:HasPending(player)).toBe(true)
			Inventory.RollWindow = -1
			t.expect(env.Inventory:GetSpawnLoadout(player).Special).toBe("InkTempest")
			Inventory.RollWindow = 2
		end)

		t.it("RequestEquipLoadout: refusals are reported, re-synced and answered; NotLoaded is silent", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			t.expect((env.Inventory:HandleEquipLoadoutRequest(player, slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam")))).toBe(true)
			t.expect(#env.Notes).toBe(0) -- no answer on success
			t.expect((select(2, env.Inventory:HandleEquipLoadoutRequest(player, slots("InkSniper", "InkPistol", "InkGrenade", "TidalSlam"))))).toBe("NotOwned")
			t.expect(env.Reports[1].Category).toBe("Inventory.EquipLoadout")
			t.expect(env.Notes[#env.Notes].Data).toEqual({ Action = "Equip", Ok = false, Reason = "NotOwned" })
			local stranger = Support.fakePlayer(404)
			t.expect((select(2, env.Inventory:HandleEquipLoadoutRequest(stranger, slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam"))))).toBe("NotLoaded")
			t.expect(#env.Reports).toBe(1)
		end)
	end)

	t.describe("contracts", function()
		t.it("declares RequestEquipLoadout and validates its shape (and Random on saves)", function()
			local definition = Remotes.RequestEquipLoadout
			t.expect(definition).never.toBeNil()
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Owner).toBe("InventoryService")
			t.expect(definition.Payload).toBe("EquipLoadoutRequest")
			local equip = RequestSchemas.Validators.RequestEquipLoadout
			local save = RequestSchemas.Validators.RequestSaveLoadout
			local good = slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Primary = true })
			t.expect((equip(good))).toBe(true)
			t.expect((equip(slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam")))).toBe(true)
			t.expect((equip(slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", "Primary")))).toBe(false)
			t.expect((equip(slots("InkAK", "InkPistol", "InkGrenade", "TidalSlam", { Melee = true })))).toBe(false)
			local withIndex = table.clone(good)
			withIndex.Index = 1
			t.expect((equip(withIndex))).toBe(false) -- closed: no Index
			t.expect((save(withIndex))).toBe(true)
		end)
	end)
end

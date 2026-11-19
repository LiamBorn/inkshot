--!strict
--[[
	Data/WearSkin (2026-10-30, minimal Weapons screen W3 ★A, option b; reference/lobby_minimal/build/weapons/CHANGES.md):
	the skin worn PER GUN. InventoryService WearSkin / RequestWearSkin (the refusals in order, SkinByGun plus every saved
	loadout slot holding the gun, "Default" takes it off, nothing written twice, LoadoutChanged, the Notify
	WearSkinResult answer, reports and re-syncs), the spawn dressing a "Default" slot in its gun's worn skin (a gun picked
	at match join), the pure InventoryService/SkinWear rules, ProfileSchema's ADDITIVE field (still v12: a profile saved
	before it loads with no repair; reconcile / validate / the owner view), the request contract, and the client
	ProfileAdapter. On an Inventory over a ProfileManager + MockDataStore (Data/Support.inventory).
	Owner: lm-weapons (minimal lobby build).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local ProfileSchema = require(ServerScriptService.Server.Services.DataService.ProfileSchema)
local SkinWear = require(ServerScriptService.Server.Services.InventoryService.SkinWear)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ProfileAdapter = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.ProfileAdapter)

local NOW = 1_800_000_000

-- Support's future skins plus a second Ink AK skin (an explicit skin against the worn one).
local function skins(): { [string]: any }
	local all = table.clone(Support.FUTURE_SKINS)
	all.InkAK_Neon = { Id = "InkAK_Neon", ItemId = "InkAK", DisplayName = "Ink AK Neon", SortOrder = 2, Price = 500, Value = 500 }
	return all
end

local function slots(primary: string, skin: string?): { [string]: any }
	return {
		Primary = primary,
		Secondary = "InkPistol",
		Utility = "InkGrenade",
		Special = "TidalSlam",
		Skins = if skin ~= nil then { Primary = skin } else nil,
	}
end

local function primarySkins(data: any): { string }
	local list: { string } = {}
	for index, loadout in data.Loadouts do
		list[index] = loadout.Skins.Primary or "Default"
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("WearSkin", function()
		t.it("refuses in order: NotLoaded, Malformed, UnknownItem, NotOwned, UnknownSkin, WrongSkin, SkinNotOwned", function()
			local env = Support.inventory(nil, skins())
			t.expect({ env.Inventory:WearSkin(Support.fakePlayer(99), "InkAK", "Default") }).toEqual({ false, "NotLoaded" })
			local player, profile = Support.join(env, 1)
			local function reason(itemId: any, skinId: any): string
				local ok, why = env.Inventory:WearSkin(player, itemId, skinId)
				return if ok then "Ok" else tostring(why)
			end
			t.expect(reason(5, "Default")).toBe("Malformed")
			t.expect(reason("InkAK", 7)).toBe("Malformed")
			t.expect(reason("", "Default")).toBe("Malformed")
			t.expect(reason("InkAK", string.rep("x", 65))).toBe("Malformed")
			t.expect(reason("Bogus", "QaNoSuchSkin")).toBe("UnknownItem") -- before anything about the skin
			t.expect(reason("TidalSlam", "Default")).toBe("UnknownItem") -- abilities wear no skins
			t.expect(reason("InkSniper", "InkSniper_Gold")).toBe("NotOwned") -- the gun first
			t.expect(reason("InkAK", "QaNoSuchSkin")).toBe("UnknownSkin")
			t.expect(reason("InkAK", "InkPistol_Promo")).toBe("WrongSkin") -- another gun's skin
			t.expect(reason("InkAK", "InkAK_Gold")).toBe("SkinNotOwned")
			t.expect(profile.Data.SkinByGun).toEqual({}) -- nothing stored
			t.expect(primarySkins(profile.Data)).toEqual({ "Default", "Default", "Default", "Default" })
		end)

		t.it("wears an owned skin per gun: SkinByGun and every saved slot holding the gun; Default takes it off", function()
			local env = Support.inventory(nil, skins())
			local player, profile = Support.join(env, 1)
			t.expect((env.Inventory:GrantItem(player, "InkAK", "test", "InkAK_Gold"))).toBe(true)
			t.expect((env.Inventory:GrantItem(player, "InkSniper", "test"))).toBe(true)
			t.expect((env.Inventory:SaveLoadout(player, 2, slots("InkSniper")))).toBe(true) -- loadout 2 holds no Ink AK
			t.expect({ env.Inventory:WearSkin(player, "InkAK", "InkAK_Gold") }).toEqual({ true })
			t.expect(profile.Data.SkinByGun).toEqual({ InkAK = "InkAK_Gold" })
			t.expect(primarySkins(profile.Data)).toEqual({ "InkAK_Gold", "Default", "InkAK_Gold", "InkAK_Gold" })
			t.expect(profile.Data.Loadouts[1].Primary).toBe("InkAK") -- the gun never changes
			t.expect((ProfileSchema.validate(profile.Data))).toBe(true)
			-- the same skin again writes nothing
			local revision = profile.Revision
			t.expect({ env.Inventory:WearSkin(player, "InkAK", "InkAK_Gold") }).toEqual({ true })
			t.expect(profile.Revision).toBe(revision)
			-- "Default" takes it off everywhere
			t.expect({ env.Inventory:WearSkin(player, "InkAK", "Default") }).toEqual({ true })
			t.expect(profile.Data.SkinByGun).toEqual({})
			t.expect(primarySkins(profile.Data)).toEqual({ "Default", "Default", "Default", "Default" })
			-- a gun in no loadout still keeps its worn skin (for when it is picked)
			t.expect((env.Inventory:GrantItem(player, "InkSniper", "test", "InkSniper_Gold"))).toBe(true)
			t.expect((env.Inventory:SaveLoadout(player, 2, slots("InkAK")))).toBe(true)
			t.expect({ env.Inventory:WearSkin(player, "InkSniper", "InkSniper_Gold") }).toEqual({ true })
			t.expect(profile.Data.SkinByGun).toEqual({ InkSniper = "InkSniper_Gold" })
			t.expect(primarySkins(profile.Data)).toEqual({ "Default", "Default", "Default", "Default" })
			t.expect((ProfileSchema.validate(profile.Data))).toBe(true)
		end)

		t.it("fires LoadoutChanged only when the selected loadout changes; the owner's view carries SkinByGun", function()
			local env = Support.inventory(nil, skins())
			local player, profile = Support.join(env, 1)
			t.expect((env.Inventory:GrantItem(player, "InkAK", "test", "InkAK_Gold"))).toBe(true)
			t.expect((env.Inventory:GrantItem(player, "InkSniper", "test", "InkSniper_Gold"))).toBe(true)
			local changes = #env.Changes
			t.expect((env.Inventory:WearSkin(player, "InkSniper", "InkSniper_Gold"))).toBe(true) -- in no loadout
			t.expect(#env.Changes).toBe(changes)
			t.expect((env.Inventory:WearSkin(player, "InkAK", "InkAK_Gold"))).toBe(true) -- the selected loadout's primary
			t.expect(#env.Changes).toBe(changes + 1)
			local change = env.Changes[#env.Changes]
			t.expect(change.Player).toBe(player)
			t.expect(change.Loadout.Skins.Primary).toBe("InkAK_Gold")
			local view = env.Server.Manager:GetView(player) :: any
			t.expect(view.SkinByGun).toEqual({ InkAK = "InkAK_Gold", InkSniper = "InkSniper_Gold" })
			view.SkinByGun.InkAK = "Default"
			t.expect(profile.Data.SkinByGun.InkAK).toBe("InkAK_Gold") -- a copy
			local again, repairs = ProfileSchema.reconcile(profile.Data, NOW)
			t.expect(repairs).toEqual({})
			t.expect(again.SkinByGun).toEqual({ InkAK = "InkAK_Gold", InkSniper = "InkSniper_Gold" })
		end)

		t.it("answers RequestWearSkin on Notify WearSkinResult, reports unknown ids (Low), re-syncs refusals", function()
			local env = Support.inventory(nil, skins())
			local player = Support.join(env, 1)
			t.expect((env.Inventory:GrantItem(player, "InkAK", "test", "InkAK_Gold"))).toBe(true)
			local function last(): any
				local note = env.Notes[#env.Notes]
				t.expect(note.Kind).toBe("WearSkinResult")
				t.expect(note.Player).toBe(player)
				return note.Data
			end
			t.expect({ env.Inventory:HandleWearSkinRequest(player, { ItemId = "InkAK", SkinId = "InkAK_Gold" }) }).toEqual({ true })
			t.expect(last()).toEqual({ ItemId = "InkAK", SkinId = "InkAK_Gold", Ok = true })
			t.expect(#env.Reports).toBe(0)
			t.expect(#env.Syncs).toBe(0)
			env.Inventory:HandleWearSkinRequest(player, { ItemId = "QaNoSuchItem", SkinId = "QaNoSuchSkin" })
			t.expect(last()).toEqual({ ItemId = "QaNoSuchItem", SkinId = "QaNoSuchSkin", Ok = false, Reason = "UnknownItem" })
			t.expect(#env.Reports).toBe(1)
			t.expect(env.Reports[1].Category).toBe("Inventory.WearSkin")
			t.expect(env.Reports[1].Severity).toBe("Low")
			t.expect(env.Reports[1].Detail).toBe("UnknownItem: QaNoSuchItem")
			t.expect(env.Syncs).toEqual({ player })
			env.Inventory:HandleWearSkinRequest(player, { ItemId = "InkAK", SkinId = "InkPistol_Promo" })
			t.expect(last()).toEqual({ ItemId = "InkAK", SkinId = "InkPistol_Promo", Ok = false, Reason = "WrongSkin" })
			t.expect(env.Reports[2].Detail).toBe("WrongSkin: InkPistol_Promo on InkAK")
			-- an honest refusal (not owned yet) re-syncs without a report
			env.Inventory:HandleWearSkinRequest(player, { ItemId = "InkAK", SkinId = "InkAK_Neon" })
			t.expect(last()).toEqual({ ItemId = "InkAK", SkinId = "InkAK_Neon", Ok = false, Reason = "SkinNotOwned" })
			env.Inventory:HandleWearSkinRequest(player, { ItemId = "InkSniper", SkinId = "Default" })
			t.expect(last()).toEqual({ ItemId = "InkSniper", SkinId = "Default", Ok = false, Reason = "NotOwned" })
			t.expect(#env.Reports).toBe(2)
			t.expect(#env.Syncs).toBe(4)
			-- not loaded: no answer
			local notes = #env.Notes
			env.Inventory:HandleWearSkinRequest(Support.fakePlayer(99), { ItemId = "InkAK", SkinId = "Default" })
			t.expect(#env.Notes).toBe(notes)
		end)
	end)

	t.describe("the next spawn", function()
		t.it("dresses a Default slot in its gun's worn skin (a gun picked at match join); a chosen skin wins", function()
			local env = Support.inventory(nil, skins())
			local player = Support.join(env, 1)
			t.expect((env.Inventory:GrantItem(player, "InkAK", "test", "InkAK_Gold"))).toBe(true)
			t.expect((env.Inventory:GrantItem(player, "InkAK", "test", "InkAK_Neon"))).toBe(true)
			t.expect((env.Inventory:GrantItem(player, "InkSniper", "test", "InkSniper_Gold"))).toBe(true)
			t.expect((env.Inventory:WearSkin(player, "InkSniper", "InkSniper_Gold"))).toBe(true)
			-- the join-time pick puts the Ink Sniper in a slot with no skin: the spawn wears its Gold
			t.expect((env.Inventory:EquipNextSpawn(player, slots("InkSniper")))).toBe(true)
			t.expect(env.Inventory:GetSpawnLoadout(player).Skins.Primary).toBe("InkSniper_Gold")
			-- a skin chosen for that slot wins over the worn one
			t.expect((env.Inventory:WearSkin(player, "InkAK", "InkAK_Gold"))).toBe(true)
			t.expect((env.Inventory:EquipNextSpawn(player, slots("InkAK", "InkAK_Neon")))).toBe(true)
			t.expect(env.Inventory:GetSpawnLoadout(player).Skins.Primary).toBe("InkAK_Neon")
			-- wearing it again (nothing saved changes) still dresses the waiting slots
			t.expect((env.Inventory:WearSkin(player, "InkAK", "InkAK_Gold"))).toBe(true)
			t.expect(env.Inventory:GetSpawnLoadout(player).Skins.Primary).toBe("InkAK_Gold")
			env.Inventory:ClearPending(player)
			-- a saved slot showing Default (a rollback screen's save) spawns in the worn skin
			t.expect((env.Inventory:SaveLoadout(player, 1, slots("InkAK", "Default")))).toBe(true)
			t.expect(env.Inventory:GetLoadout(player, 1).Skins.Primary).toBe("Default") -- saved as asked
			t.expect(env.Inventory:GetSpawnLoadout(player).Skins.Primary).toBe("InkAK_Gold")
			env.Inventory:ClearPending(player)
			t.expect((env.Inventory:SaveLoadout(player, 1, slots("InkAK", "InkAK_Neon")))).toBe(true)
			t.expect(env.Inventory:GetSpawnLoadout(player).Skins.Primary).toBe("InkAK_Neon")
		end)

		t.it("never dresses a gun in a skin the profile does not own or that is another gun's", function()
			local env = Support.inventory(nil, skins())
			local player = Support.join(env, 1)
			t.expect((env.Inventory:GrantItem(player, "InkAK", "test", "InkAK_Neon"))).toBe(true) -- owned, but the Ink AK's
			Support.set(env.Server, player, { SkinByGun = { InkAK = "InkAK_Gold", InkPistol = "InkAK_Neon" } })
			local spawn = env.Inventory:GetSpawnLoadout(player)
			t.expect(spawn.Skins.Primary).toBe("Default") -- Gold not owned
			t.expect(spawn.Skins.Secondary).toBe("Default") -- an Ink AK skin on the pistol
		end)
	end)

	t.describe("SkinWear (pure)", function()
		t.it("dresses only Default slots, never changes its input, and reads the worn skin only when it still fits", function()
			local profile: any = ProfileSchema.new(NOW)
			profile.Inventory.Items.q1 = { ItemId = "InkAK", SkinId = "InkAK_Gold", Serial = 0, AcquiredAt = NOW }
			profile.SkinByGun = { InkAK = "InkAK_Gold" }
			local all = skins()
			t.expect(SkinWear.worn(profile, "InkAK", all)).toBe("InkAK_Gold")
			t.expect(SkinWear.worn(profile, "InkPistol", all)).toBeNil()
			local loadout = ProfileSchema.starterLoadout()
			local dressed = SkinWear.dress(profile, loadout, all)
			t.expect(dressed.Skins.Primary).toBe("InkAK_Gold")
			t.expect(loadout.Skins.Primary).toBe("Default") -- a copy
			t.expect(SkinWear.same(profile, "InkAK", "InkAK_Gold")).toBe(false) -- the loadouts still show Default
			t.expect(SkinWear.apply(profile, "InkAK", "InkAK_Gold")).toBe(4)
			t.expect(SkinWear.same(profile, "InkAK", "InkAK_Gold")).toBe(true)
			t.expect(SkinWear.apply(profile, "InkAK", "Default")).toBe(4)
			t.expect(profile.SkinByGun).toEqual({})
			t.expect(SkinWear.DefaultSkin).toBe(ItemCatalog.DefaultSkinId)
		end)
	end)

	t.describe("ProfileSchema (additive at v12, no version bump)", function()
		t.it("stays at v12; a profile saved before SkinByGun loads with {} and no repair; new profiles start with {}", function()
			t.expect(ProfileSchema.CurrentVersion).toBe(15) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping it; (audit 2026-11-13, decisions 1 and 6) v14 and v15 likewise
			t.expect(ProfileSchema.new(NOW).SkinByGun).toEqual({})
			t.expect(#ItemCatalog.Arsenal <= ProfileSchema.MaxSkinGuns).toBe(true)
			local before: any = ProfileSchema.new(NOW)
			before.SkinByGun = nil
			t.expect((ProfileSchema.validate(before))).toBe(true) -- absent is valid (Migrations.run output)
			local data, repairs = ProfileSchema.reconcile(before, NOW)
			t.expect(repairs).toEqual({})
			t.expect(data.SkinByGun).toEqual({})
			local loaded = ProfileSchema.load(before, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(false)
			t.expect(loaded.Repairs).toEqual({})
			t.expect((loaded.Data :: any).SkinByGun).toEqual({})
		end)

		t.it("reconcile keeps the short-string pairs, drops Default and bad entries, and keeps at most MaxSkinGuns", function()
			local broken: any = ProfileSchema.new(NOW)
			broken.SkinByGun = {
				InkAK = "InkAK_Koi",
				InkPistol = "Default",
				InkSniper = 7,
				[5] = "InkAK_Gold",
				[string.rep("k", 65)] = "X",
				InkShotgun = "",
			}
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(data.SkinByGun).toEqual({ InkAK = "InkAK_Koi" })
			t.expect(repairs).toEqual({ "SkinByGun" })
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local garbage: any = ProfileSchema.new(NOW)
			garbage.SkinByGun = 42
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.SkinByGun).toEqual({})
			t.expect(garbageRepairs).toEqual({ "SkinByGun" })
			local many: any = ProfileSchema.new(NOW)
			many.SkinByGun = {}
			for index = 1, ProfileSchema.MaxSkinGuns + 6 do
				many.SkinByGun[string.format("Gun%03d", index)] = "Skin"
			end
			local trimmed = ProfileSchema.reconcile(many, NOW)
			local kept = 0
			for _ in trimmed.SkinByGun do
				kept += 1
			end
			t.expect(kept).toBe(ProfileSchema.MaxSkinGuns)
			t.expect(trimmed.SkinByGun.Gun001).toBe("Skin")
			t.expect(trimmed.SkinByGun[string.format("Gun%03d", ProfileSchema.MaxSkinGuns + 1)]).toBeNil()
		end)

		t.it("validate refuses a bad SkinByGun", function()
			for _, bad in { 42, { InkAK = "Default" }, { InkAK = 5 }, { [1] = "InkAK_Koi" }, { InkAK = "" } } :: { any } do
				local data: any = ProfileSchema.new(NOW)
				data.SkinByGun = bad
				t.expect((ProfileSchema.validate(data))).toBe(false)
			end
			local full: any = ProfileSchema.new(NOW)
			for index = 1, ProfileSchema.MaxSkinGuns + 1 do
				full.SkinByGun[string.format("Gun%03d", index)] = "Skin"
			end
			t.expect((ProfileSchema.validate(full))).toBe(false)
		end)
	end)

	t.describe("the request contract", function()
		t.it("declares RequestWearSkin: InventoryService, WearSkinRequest, rate limited like a save; a closed { ItemId, SkinId }", function()
			local definition = Remotes.RequestWearSkin :: any
			t.expect(definition).never.toBeNil()
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Reliability).toBe("Reliable")
			t.expect(definition.Owner).toBe("InventoryService")
			t.expect(definition.Payload).toBe("WearSkinRequest")
			t.expect(definition.RateLimit.Burst).toBe(4)
			t.expect(definition.RateLimit.PerSecond).toBe(1)
			local validate = RequestSchemas.Validators.RequestWearSkin
			t.expect((validate({ ItemId = "InkAK", SkinId = "InkAK_Koi" }))).toBe(true)
			t.expect((validate({ ItemId = "InkAK", SkinId = "Default" }))).toBe(true)
			for _, bad in {
				{ ItemId = "InkAK" },
				{ SkinId = "InkAK_Koi" },
				{ ItemId = "InkAK", SkinId = "InkAK_Koi", Extra = true },
				{ ItemId = "", SkinId = "Default" },
				{ ItemId = "InkAK", SkinId = string.rep("x", 65) },
				{ ItemId = 5, SkinId = "Default" },
				"InkAK",
			} :: { any } do
				t.expect((validate(bad))).toBe(false)
			end
		end)
	end)

	t.describe("the client's ProfileAdapter", function()
		t.it("reads SkinByGun from the view (strings only, Default dropped); {} without one", function()
			local data = ProfileAdapter.fromView({
				Inventory = { Version = 1, Coins = 5 },
				SkinByGun = { InkAK = "InkAK_Koi", InkPistol = "Default", InkSniper = 7, [3] = "X" },
			})
			t.expect(data.SkinByGun).toEqual({ InkAK = "InkAK_Koi" })
			t.expect(ProfileAdapter.fromView({ Inventory = { Version = 1 } }).SkinByGun).toEqual({})
			t.expect(ProfileAdapter.empty().SkinByGun).toEqual({})
		end)
	end)
end

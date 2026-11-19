--!strict
--[[
	Data/Passives (2026-10-13, weapons screen build, helper S; reference/weapons_redesign/build/CONTRACT.md §2.2): the
	passives equipped per weapon (InventoryService SetPassives / RequestSetPassives: the refusals in the contract's order,
	unlocks by the weapon's all-time kills 10 / 50 / 150, PassiveConfig.Slots, an empty list, one list per weapon kept
	across loadouts, the Notify PassiveResult answer, reports and re-syncs) and the NEW-badge Seen list (MarkSeen /
	RequestMarkSeen: known keys only, unique, at most MaxSeenPerRequest read per request, trimmed to the newest MaxSeen,
	no answer), on an Inventory over a ProfileManager + MockDataStore (Data/Support.inventory), plus the pure
	InventoryService/Passives rules.
	Owner: weapons screen build, helper S.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local PassiveConfig: any = require(ReplicatedStorage.Shared.Config.PassiveConfig)
local Passives = require(ServerScriptService.Server.Services.InventoryService.Passives)
local ProfileSchema = require(ServerScriptService.Server.Services.DataService.ProfileSchema)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

-- `count` placeholder skins of the Ink AK ("QaSkin1".."QaSkinN"), for the Seen limits.
local function manySkins(count: number): { [string]: any }
	local skins: { [string]: any } = {}
	for index = 1, count do
		local id = "QaSkin" .. index
		skins[id] = { Id = id, ItemId = "InkAK", DisplayName = id, SortOrder = index, Price = 0, Value = 0 }
	end
	return skins
end

return function(t: TestKit.Context)
	t.describe("the rules the server relies on", function()
		t.it("gives every PassiveConfig weapon three passives of a real arsenal item, unlocked at 10 / 50 / 150 kills", function()
			t.expect(PassiveConfig.Unlocks).toEqual({ 10, 50, 150 })
			t.expect(PassiveConfig.Slots).toBe(2)
			t.expect(ProfileSchema.MaxSeen).toBe(PassiveConfig.MaxSeen)
			local weapons = 0
			for itemId, list in PassiveConfig.Weapons do
				weapons += 1
				local item = ItemCatalog.Items[itemId]
				t.expect(item).never.toBeNil()
				t.expect(item.Kind == "Weapon" or item.Kind == "SubWeapon").toBe(true)
				t.expect(#list).toBe(3)
				for tier, passive in list do
					local found, foundTier = PassiveConfig.find(itemId, passive.Id)
					t.expect(found).toBe(passive)
					t.expect(foundTier).toBe(tier)
					t.expect(#PassiveConfig.seenKey("Passive", itemId .. "." .. passive.Id) <= ProfileSchema.SeenKeyLength).toBe(true)
				end
			end
			t.expect(weapons).toBe(7)
			t.expect(PassiveConfig.unlockedCount(9)).toBe(0)
			t.expect(PassiveConfig.unlockedCount(10)).toBe(1)
			t.expect(PassiveConfig.unlockedCount(149)).toBe(2)
			t.expect(PassiveConfig.unlockedCount(150)).toBe(3)
			t.expect(PassiveConfig.unlockedCount(nil)).toBe(0)
		end)

		t.it("knows the Seen keys: catalog skins and PassiveConfig passives only", function()
			t.expect(Passives.isSeenKey("Skin:InkAK_Koi")).toBe(true)
			t.expect(Passives.isSeenKey("Passive:InkAK.QuickMag")).toBe(true)
			t.expect(Passives.isSeenKey("Passive:InkGrenade.BigSplash")).toBe(true)
			-- (2026-11-11, FinalInventory pages build, inv2-data) the Inventory's one-time shine on a title card
			t.expect(Passives.isSeenKey("Title:GoldVolt")).toBe(true)
			for _, key in {
				"Skin:Default", -- the free default skin is not an item
				"Skin:",
				"Skin:Nope",
				"skin:InkAK_Koi",
				"Passive:InkAK.Choke", -- the Shotgun's
				"Passive:InkAK",
				"Passive:.QuickMag",
				"Passive:TidalSlam.QuickMag",
				"Title:Nope", -- (2026-11-11, pages build) "Title:<Id>" of a real TitleConfig title only
				"Title:",
				"title:GoldVolt",
				"",
				string.rep("x", 65),
			} do
				if Passives.isSeenKey(key) then
					t.fail("accepted the seen key " .. key)
				end
			end
			t.expect(Passives.isSeenKey(7)).toBe(false)
			t.expect(Passives.isSeenKey("Skin:QaSkin3", manySkins(5))).toBe(true) -- specs' own skins
		end)

		t.it("plans a copy of the list, compares stored lists and stores nil for an empty one", function()
			local profile = ProfileSchema.new(0)
			profile.WeaponKills = { InkAK = 50 }
			local list = { "SteadyGrip", "QuickMag" }
			local clean = Passives.plan(profile, "InkAK", list) :: { string }
			t.expect(clean).toEqual(list)
			t.expect(clean == list).toBe(false)
			t.expect(Passives.same(nil, {})).toBe(true)
			t.expect(Passives.same({ "QuickMag" }, { "QuickMag" })).toBe(true)
			t.expect(Passives.same({ "QuickMag", "SteadyGrip" }, { "SteadyGrip", "QuickMag" })).toBe(false)
			Passives.apply(profile, "InkAK", clean)
			t.expect(profile.Passives).toEqual({ InkAK = { "SteadyGrip", "QuickMag" } })
			Passives.apply(profile, "InkAK", {})
			t.expect(profile.Passives).toEqual({})
		end)
	end)

	t.describe("SetPassives", function()
		t.it("refuses in the contract's order: NotLoaded, Malformed, UnknownItem, NotOwned, UnknownPassive, Duplicate, TooMany, Locked", function()
			local env = Support.inventory()
			t.expect({ env.Inventory:SetPassives(Support.fakePlayer(99), "InkAK", {}) }).toEqual({ false, "NotLoaded" })
			local player, profile = Support.join(env, 1)
			Support.set(env.Server, player, { WeaponKills = { InkAK = 9 } })
			local function reason(itemId: any, list: any): string
				local ok, why = env.Inventory:SetPassives(player, itemId, list)
				return if ok then "Ok" else tostring(why)
			end
			t.expect(reason(5, {})).toBe("Malformed")
			t.expect(reason("InkAK", "QuickMag")).toBe("Malformed")
			t.expect(reason("InkAK", { a = "QuickMag" })).toBe("Malformed")
			t.expect(reason("InkAK", { "QuickMag", 7 })).toBe("Malformed")
			t.expect(reason("Bogus", { "Nope", "Nope", "Nope" })).toBe("UnknownItem") -- before anything about the list
			t.expect(reason("TidalSlam", {})).toBe("UnknownItem") -- abilities have no passives
			t.expect(reason("InkSniper", { "Nope" })).toBe("NotOwned") -- not bought: before the ids
			t.expect(reason("InkAK", { "QuickMag", "Choke" })).toBe("UnknownPassive") -- the Shotgun's
			t.expect(reason("InkAK", { "DeepMag", "DeepMag", "QuickMag" })).toBe("Duplicate") -- before TooMany
			t.expect(reason("InkAK", { "QuickMag", "SteadyGrip", "DeepMag" })).toBe("TooMany") -- before Locked
			t.expect(reason("InkAK", { "QuickMag" })).toBe("Locked") -- 9 splats: tier I needs 10
			t.expect(profile.Data.Passives).toEqual({}) -- nothing stored
		end)

		t.it("unlocks tier by tier with that weapon's own splats (10 / 50 / 150), two at most, an empty list takes them off", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			local function set(itemId: string, list: { string }): string
				local ok, why = env.Inventory:SetPassives(player, itemId, list)
				return if ok then "Ok" else tostring(why)
			end
			Support.set(env.Server, player, { WeaponKills = { InkAK = 10, InkPistol = 400 } })
			t.expect(set("InkAK", { "QuickMag" })).toBe("Ok")
			t.expect(set("InkAK", { "QuickMag", "SteadyGrip" })).toBe("Locked")
			t.expect(profile.Data.Passives).toEqual({ InkAK = { "QuickMag" } })
			Support.set(env.Server, player, { WeaponKills = { InkAK = 50, InkPistol = 400 } })
			t.expect(set("InkAK", { "SteadyGrip", "QuickMag" })).toBe("Ok") -- stored in the order asked
			t.expect(set("InkAK", { "DeepMag" })).toBe("Locked")
			t.expect(profile.Data.Passives).toEqual({ InkAK = { "SteadyGrip", "QuickMag" } })
			Support.set(env.Server, player, { WeaponKills = { InkAK = 150, InkPistol = 400 } })
			t.expect(set("InkAK", { "DeepMag" })).toBe("Ok")
			t.expect(profile.Data.Passives).toEqual({ InkAK = { "DeepMag" } })
			-- another weapon's splats unlock nothing here; the grenade (a starter sub) has none yet
			t.expect(set("InkGrenade", { "LongThrow" })).toBe("Locked")
			t.expect(set("InkPistol", { "QuickDraw", "SteadyAim" })).toBe("Ok")
			-- the same list again is fine (nothing written), an empty one takes them all off
			local revision = profile.Revision
			t.expect(set("InkAK", { "DeepMag" })).toBe("Ok")
			t.expect(profile.Revision).toBe(revision)
			t.expect(set("InkAK", {})).toBe("Ok")
			t.expect(profile.Data.Passives).toEqual({ InkPistol = { "QuickDraw", "SteadyAim" } })
			t.expect((ProfileSchema.validate(profile.Data))).toBe(true)
		end)

		t.it("keeps one list per weapon in every loadout, and the owner's view shows it", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			Support.set(env.Server, player, { WeaponKills = { InkAK = 60, InkGrenade = 10 } })
			t.expect((env.Inventory:SetPassives(player, "InkAK", { "QuickMag", "SteadyGrip" }))).toBe(true)
			t.expect((env.Inventory:SetPassives(player, "InkGrenade", { "LongThrow" }))).toBe(true)
			t.expect((env.Inventory:SelectLoadout(player, 3))).toBe(true)
			t.expect(profile.Data.Passives).toEqual({ InkAK = { "QuickMag", "SteadyGrip" }, InkGrenade = { "LongThrow" } })
			local view = env.Server.Manager:GetView(player) :: any
			t.expect(view.Passives).toEqual({ InkAK = { "QuickMag", "SteadyGrip" }, InkGrenade = { "LongThrow" } })
			t.expect(view.WeaponKills).toEqual({ InkAK = 60, InkGrenade = 10 }) -- the client works the unlocks out from these
		end)

		t.it("answers RequestSetPassives on Notify PassiveResult, reports unknown items and passives (Low), re-syncs refusals", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			Support.set(env.Server, player, { WeaponKills = { InkAK = 10 } })
			local function last(): any
				local note = env.Notes[#env.Notes]
				t.expect(note.Kind).toBe("PassiveResult")
				t.expect(note.Player).toBe(player)
				return note.Data
			end
			t.expect({ env.Inventory:HandleSetPassivesRequest(player, { ItemId = "InkAK", Passives = { "QuickMag" } }) }).toEqual({ true })
			t.expect(last()).toEqual({ ItemId = "InkAK", Ok = true })
			t.expect(#env.Reports).toBe(0)
			t.expect(#env.Syncs).toBe(0)
			env.Inventory:HandleSetPassivesRequest(player, { ItemId = "QaNoSuchItem", Passives = {} })
			t.expect(last()).toEqual({ ItemId = "QaNoSuchItem", Ok = false, Reason = "UnknownItem" })
			t.expect(#env.Reports).toBe(1)
			t.expect(env.Reports[1].Category).toBe("Inventory.Passives")
			t.expect(env.Reports[1].Severity).toBe("Low")
			t.expect(env.Syncs).toEqual({ player })
			env.Inventory:HandleSetPassivesRequest(player, { ItemId = "InkAK", Passives = { "Choke" } })
			t.expect(last()).toEqual({ ItemId = "InkAK", Ok = false, Reason = "UnknownPassive" })
			t.expect(#env.Reports).toBe(2)
			t.expect(env.Reports[2].Detail).toBe("UnknownPassive: InkAK.Choke")
			-- an honest refusal (locked, not owned, too many) re-syncs without a report
			env.Inventory:HandleSetPassivesRequest(player, { ItemId = "InkAK", Passives = { "DeepMag" } })
			t.expect(last()).toEqual({ ItemId = "InkAK", Ok = false, Reason = "Locked" })
			env.Inventory:HandleSetPassivesRequest(player, { ItemId = "InkSniper", Passives = {} })
			t.expect(last()).toEqual({ ItemId = "InkSniper", Ok = false, Reason = "NotOwned" })
			t.expect(#env.Reports).toBe(2)
			t.expect(#env.Syncs).toBe(4)
			-- not loaded: no answer
			local notes = #env.Notes
			env.Inventory:HandleSetPassivesRequest(Support.fakePlayer(99), { ItemId = "InkAK", Passives = {} })
			t.expect(#env.Notes).toBe(notes)
		end)
	end)

	t.describe("MarkSeen", function()
		t.it("adds the known keys only, once each, in request order; unknown keys are dropped silently", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			t.expect(profile.Data.Seen).toEqual({})
			local keys: { any } = {
				"Skin:InkAK_Koi", -- a skin the player doesn't own may be seen (the screen shows every skin)
				"Passive:InkAK.QuickMag",
				"Skin:InkAK_Koi",
				"Skin:Nope",
				"Passive:InkAK.Choke",
				"Passive:InkAK",
				"Hat:Bogus",
				7,
				"",
			}
			t.expect(env.Inventory:MarkSeen(player, keys)).toBe(2)
			t.expect(profile.Data.Seen).toEqual({ "Skin:InkAK_Koi", "Passive:InkAK.QuickMag" })
			local revision = profile.Revision
			t.expect(env.Inventory:MarkSeen(player, { "Passive:InkAK.QuickMag", "Skin:Nope" })).toBe(0) -- nothing new: no write
			t.expect(profile.Revision).toBe(revision)
			t.expect(env.Inventory:MarkSeen(player, "Skin:InkAK_Koi")).toBe(0)
			t.expect(env.Inventory:MarkSeen(Support.fakePlayer(99), { "Skin:InkAK_Koi" })).toBe(0) -- not loaded
			t.expect(env.Inventory:MarkSeen(player, { "Skin:InkPistol_Koi" })).toBe(1)
			t.expect(profile.Data.Seen).toEqual({ "Skin:InkAK_Koi", "Passive:InkAK.QuickMag", "Skin:InkPistol_Koi" })
			t.expect(#env.Reports).toBe(0)
		end)

		t.it("reads at most MaxSeenPerRequest keys a request and keeps the newest MaxSeen", function()
			local total = PassiveConfig.MaxSeen + 44
			local env = Support.inventory(nil, manySkins(total))
			local player, profile = Support.join(env, 1)
			local per = PassiveConfig.MaxSeenPerRequest
			local first: { string } = {}
			for index = 1, per + 8 do
				table.insert(first, "Skin:QaSkin" .. index)
			end
			t.expect(env.Inventory:MarkSeen(player, first)).toBe(per)
			t.expect(#profile.Data.Seen).toBe(per)
			t.expect(profile.Data.Seen[per]).toBe("Skin:QaSkin" .. per)
			local done = per
			while done < total do
				local batch: { string } = {}
				for index = done + 1, math.min(done + per, total) do
					table.insert(batch, "Skin:QaSkin" .. index)
				end
				t.expect(env.Inventory:MarkSeen(player, batch)).toBe(#batch)
				done += #batch
			end
			t.expect(#profile.Data.Seen).toBe(PassiveConfig.MaxSeen)
			t.expect(profile.Data.Seen[1]).toBe("Skin:QaSkin" .. (total - PassiveConfig.MaxSeen + 1)) -- the oldest dropped
			t.expect(profile.Data.Seen[PassiveConfig.MaxSeen]).toBe("Skin:QaSkin" .. total)
			t.expect((ProfileSchema.validate(profile.Data))).toBe(true)
		end)

		t.it("RequestMarkSeen sends no answer and reports nothing; the owner's view carries Seen", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			local notes = #env.Notes
			t.expect(env.Inventory:HandleMarkSeenRequest(player, { Keys = { "Skin:InkAK_Koi", "QaNoSuch:Key" } })).toBe(1)
			t.expect(env.Inventory:HandleMarkSeenRequest(player, { Keys = { "QaNoSuch:Key" } })).toBe(0)
			t.expect(#env.Notes).toBe(notes)
			t.expect(#env.Reports).toBe(0)
			t.expect(#env.Syncs).toBe(0)
			local view = env.Server.Manager:GetView(player) :: any
			t.expect(view.Seen).toEqual({ "Skin:InkAK_Koi" })
		end)
	end)
end

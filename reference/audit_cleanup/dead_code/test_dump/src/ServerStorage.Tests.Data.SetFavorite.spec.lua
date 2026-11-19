--!strict
--[[
	Data/SetFavorite (2026-11-08, FinalWeapons FAVORITE; reference/final_weapons/build_v2/favorite/CHANGES.md): a gun's saved
	favourite star. InventoryService SetFavorite / RequestSetFavorite: the refusals in order, add, remove, idempotent (nothing
	written twice), Full at DataConfig.MaxFavorites, the Notify SetFavoriteResult answer, reports and re-syncs, a reload
	keeping the list, the client's ProfileAdapter reading what is written, the real Net pipeline and the Remotes /
	RequestSchemas declaration. On an Inventory over a ProfileManager + MockDataStore (Data/Support.inventory).
	Owner: FinalWeapons build v2.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig)
local ProfileSchema = require(ServerScriptService.Server.Services.DataService.ProfileSchema)
local Arsenal = require(ServerScriptService.Server.Services.InventoryService.Arsenal)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ProfileAdapter = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.ProfileAdapter)

local NAME = "RequestSetFavorite"
local NOW = 1_800_000_000

-- `count` extra owned copies of made-up guns, all favourites (the arsenal has fewer than MaxFavorites guns).
local function fillFavorites(env: any, player: any, count: number)
	local ok, why = env.Server.Manager:Update(player, function(profile: any)
		for index = 1, count do
			table.insert(profile.Favorites, Arsenal.addCopy(profile, { ItemId = "QaGun" .. index }, 0, NOW))
		end
	end)
	assert(ok, "fillFavorites failed: " .. tostring(why))
end

return function(t: TestKit.Context)
	t.describe("SetFavorite", function()
		t.it("refuses in order: NotLoaded, Malformed, UnknownItem, NotOwned", function()
			local env = Support.inventory()
			t.expect({ env.Inventory:SetFavorite(Support.fakePlayer(99), "InkAK", true) }).toEqual({ false, "NotLoaded" })
			local player, profile = Support.join(env, 1)
			local function reason(itemId: any, on: any): string
				local ok, why = env.Inventory:SetFavorite(player, itemId, on)
				return if ok then "Ok" else tostring(why)
			end
			t.expect(reason(5, true)).toBe("Malformed")
			t.expect(reason(nil, true)).toBe("Malformed")
			t.expect(reason("", true)).toBe("Malformed")
			t.expect(reason(string.rep("x", 65), true)).toBe("Malformed")
			t.expect(reason("InkAK", "yes")).toBe("Malformed")
			t.expect(reason("InkAK", 1)).toBe("Malformed")
			t.expect(reason("InkAK", nil)).toBe("Malformed")
			t.expect(reason("Bogus", "yes")).toBe("Malformed") -- the shape before the catalog
			t.expect(reason("Bogus", true)).toBe("UnknownItem")
			t.expect(reason("Bogus", false)).toBe("UnknownItem")
			t.expect(reason("TidalSlam", true)).toBe("UnknownItem") -- abilities have no owned copy
			t.expect(reason("InkSniper", true)).toBe("NotOwned")
			t.expect(reason("InkSniper", false)).toBe("NotOwned") -- off too, like WearSkin's "Default"
			t.expect(profile.Data.Favorites).toEqual({}) -- nothing stored
		end)

		t.it("adds the gun's own copy (never a skin's), keeps the profile valid, and off removes only that gun", function()
			local env = Support.inventory(nil, Support.FUTURE_SKINS)
			local player, profile = Support.join(env, 1)
			t.expect((env.Inventory:GrantItem(player, "InkAK", "test", "InkAK_Gold"))).toBe(true)
			local ak = Arsenal.findCopy(profile.Data, "InkAK", nil)
			local pistol = Arsenal.findCopy(profile.Data, "InkPistol", nil)
			t.expect(ak).never.toBeNil()
			t.expect(pistol).never.toBeNil()
			t.expect({ env.Inventory:SetFavorite(player, "InkAK", true) }).toEqual({ true })
			t.expect(profile.Data.Favorites).toEqual({ ak })
			t.expect({ env.Inventory:SetFavorite(player, "InkPistol", true) }).toEqual({ true })
			t.expect(profile.Data.Favorites).toEqual({ ak, pistol })
			t.expect((ProfileSchema.validate(profile.Data))).toBe(true)
			t.expect({ env.Inventory:SetFavorite(player, "InkAK", false) }).toEqual({ true })
			t.expect(profile.Data.Favorites).toEqual({ pistol })
			t.expect((ProfileSchema.validate(profile.Data))).toBe(true)
		end)

		t.it("is idempotent: the same On again or an absent off succeeds and writes nothing", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			local ak = Arsenal.findCopy(profile.Data, "InkAK", nil)
			local revision = profile.Revision
			local changed = #env.Server.Changed
			t.expect({ env.Inventory:SetFavorite(player, "InkAK", false) }).toEqual({ true }) -- absent
			t.expect(profile.Revision).toBe(revision)
			t.expect(#env.Server.Changed).toBe(changed)
			t.expect(profile.Data.Favorites).toEqual({})
			t.expect({ env.Inventory:SetFavorite(player, "InkAK", true) }).toEqual({ true })
			t.expect(profile.Revision).toBe(revision + 1)
			t.expect(#env.Server.Changed).toBe(changed + 1) -- a real change syncs the owner (ProfileManager OnChanged)
			t.expect({ env.Inventory:SetFavorite(player, "InkAK", true) }).toEqual({ true }) -- already there
			t.expect(profile.Revision).toBe(revision + 1)
			t.expect(#env.Server.Changed).toBe(changed + 1)
			t.expect(profile.Data.Favorites).toEqual({ ak })
			t.expect({ env.Inventory:SetFavorite(player, "InkAK", false) }).toEqual({ true })
			t.expect(profile.Revision).toBe(revision + 2)
			t.expect({ env.Inventory:SetFavorite(player, "InkAK", false) }).toEqual({ true }) -- already gone
			t.expect(profile.Revision).toBe(revision + 2)
			t.expect(profile.Data.Favorites).toEqual({})
		end)

		t.it("refuses a new favourite with Full at DataConfig.MaxFavorites; a gun already in still succeeds; off makes room", function()
			t.expect(DataConfig.MaxFavorites).toBe(50)
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			fillFavorites(env, player, DataConfig.MaxFavorites - 1)
			t.expect({ env.Inventory:SetFavorite(player, "InkPistol", true) }).toEqual({ true }) -- the 50th
			t.expect(#profile.Data.Favorites).toBe(50)
			t.expect((ProfileSchema.validate(profile.Data))).toBe(true)
			local revision = profile.Revision
			t.expect({ env.Inventory:SetFavorite(player, "InkAK", true) }).toEqual({ false, "Full", "InkAK" })
			t.expect({ env.Inventory:SetFavorite(player, "InkPistol", true) }).toEqual({ true }) -- already in: no refusal
			t.expect(profile.Revision).toBe(revision)
			t.expect(#profile.Data.Favorites).toBe(50)
			-- the other refusals come first
			t.expect((select(2, env.Inventory:SetFavorite(player, "InkSniper", true)))).toBe("NotOwned")
			t.expect((select(2, env.Inventory:SetFavorite(player, "Bogus", true)))).toBe("UnknownItem")
			-- an honest refusal: answered and re-synced, never reported
			env.Inventory:HandleSetFavoriteRequest(player, { ItemId = "InkAK", On = true })
			t.expect(env.Notes[#env.Notes].Data).toEqual({ Ok = false, ItemId = "InkAK", On = true, Reason = "Full" })
			t.expect(#env.Reports).toBe(0)
			t.expect(env.Syncs).toEqual({ player })
			-- off works on a full list and makes room
			t.expect({ env.Inventory:SetFavorite(player, "InkPistol", false) }).toEqual({ true })
			t.expect(#profile.Data.Favorites).toBe(49)
			t.expect({ env.Inventory:SetFavorite(player, "InkAK", true) }).toEqual({ true })
			t.expect(#profile.Data.Favorites).toBe(50)
			t.expect((ProfileSchema.validate(profile.Data))).toBe(true)
		end)

		t.it("answers UpdateFailed when the profile cannot be written, and keeps the list", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			profile.LockLost = true
			local ok, reason = env.Inventory:SetFavorite(player, "InkAK", true)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("UpdateFailed")
			t.expect(profile.Data.Favorites).toEqual({})
		end)

		t.it("answers RequestSetFavorite on Notify SetFavoriteResult, reports unknown ids (Low), re-syncs refusals", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			local function last(): any
				local note = env.Notes[#env.Notes]
				t.expect(note.Kind).toBe("SetFavoriteResult")
				t.expect(note.Player).toBe(player)
				return note.Data
			end
			t.expect({ env.Inventory:HandleSetFavoriteRequest(player, { ItemId = "InkAK", On = true }) }).toEqual({ true })
			t.expect(last()).toEqual({ Ok = true, ItemId = "InkAK", On = true })
			t.expect({ env.Inventory:HandleSetFavoriteRequest(player, { ItemId = "InkAK", On = false }) }).toEqual({ true })
			t.expect(last()).toEqual({ Ok = true, ItemId = "InkAK", On = false })
			t.expect(#env.Reports).toBe(0)
			t.expect(#env.Syncs).toBe(0)
			env.Inventory:HandleSetFavoriteRequest(player, { ItemId = "QaNoSuchItem", On = true })
			t.expect(last()).toEqual({ Ok = false, ItemId = "QaNoSuchItem", On = true, Reason = "UnknownItem" })
			t.expect(#env.Reports).toBe(1)
			t.expect(env.Reports[1].Category).toBe("Inventory.SetFavorite")
			t.expect(env.Reports[1].Severity).toBe("Low")
			t.expect(env.Reports[1].Detail).toBe("UnknownItem: QaNoSuchItem")
			t.expect(env.Syncs).toEqual({ player })
			-- an honest refusal re-syncs without a report
			env.Inventory:HandleSetFavoriteRequest(player, { ItemId = "InkSniper", On = true })
			t.expect(last()).toEqual({ Ok = false, ItemId = "InkSniper", On = true, Reason = "NotOwned" })
			-- past Net only from server code: junk is not echoed back
			env.Inventory:HandleSetFavoriteRequest(player, { ItemId = 5, On = "yes" })
			t.expect(last()).toEqual({ Ok = false, Reason = "Malformed" })
			env.Inventory:HandleSetFavoriteRequest(player, "junk")
			t.expect(last()).toEqual({ Ok = false, Reason = "Malformed" })
			t.expect(#env.Reports).toBe(1)
			t.expect(#env.Syncs).toBe(4)
			-- not loaded: no answer
			local notes = #env.Notes
			env.Inventory:HandleSetFavoriteRequest(Support.fakePlayer(99), { ItemId = "InkAK", On = true })
			t.expect(#env.Notes).toBe(notes)
		end)

		t.it("stays saved: reconcile needs no repair and a reload brings the same list back", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			local ak = Arsenal.findCopy(profile.Data, "InkAK", nil)
			t.expect((env.Inventory:SetFavorite(player, "InkAK", true))).toBe(true)
			local again, repairs = ProfileSchema.reconcile(profile.Data, NOW)
			t.expect(repairs).toEqual({})
			t.expect(again.Favorites).toEqual({ ak })
			t.expect(env.Server.Manager:ReleaseAsync(player, "Leave")).toBe(true)
			env.Server.Clock.Time += 3600
			local _, reloaded = Support.load(env.Server, 1)
			t.expect(reloaded.Data.Favorites).toEqual({ ak })
		end)
	end)

	t.describe("the client's ProfileAdapter", function()
		t.it("maps what SetFavorite writes back to the gun through the owner's view (on, then off)", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			t.expect((env.Inventory:SetFavorite(player, "InkAK", true))).toBe(true)
			t.expect((env.Inventory:SetFavorite(player, "InkPistol", true))).toBe(true)
			local data = ProfileAdapter.fromView(env.Server.Manager:GetView(player))
			t.expect(data.Favorites).toEqual({ InkAK = true, InkPistol = true })
			t.expect((env.Inventory:SetFavorite(player, "InkAK", false))).toBe(true)
			t.expect(ProfileAdapter.fromView(env.Server.Manager:GetView(player)).Favorites).toEqual({ InkPistol = true })
		end)
	end)

	t.describe("the request contract", function()
		t.it("declares RequestSetFavorite: InventoryService, SetFavoriteRequest, rate limited like RequestWearSkin; a closed { ItemId, On }", function()
			local definition = (Remotes :: any)[NAME]
			t.expect(definition).never.toBeNil()
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Reliability).toBe("Reliable")
			t.expect(definition.Owner).toBe("InventoryService")
			t.expect(definition.Payload).toBe("SetFavoriteRequest")
			t.expect(definition.RateLimit).toEqual({ Burst = 4, PerSecond = 1 })
			t.expect(definition.RateLimit).toEqual((Remotes :: any).RequestWearSkin.RateLimit)
			local validate = RequestSchemas.Validators.RequestSetFavorite
			t.expect((validate({ ItemId = "InkAK", On = true }))).toBe(true)
			t.expect((validate({ ItemId = "InkAK", On = false }))).toBe(true)
			t.expect((validate({ ItemId = "QaNoSuchItem", On = true }))).toBe(true) -- the server answers UnknownItem
			for _, bad in {
				{ ItemId = "InkAK" },
				{ On = true },
				{ ItemId = "InkAK", On = true, Extra = true },
				{ ItemId = "", On = true },
				{ ItemId = string.rep("x", 65), On = true },
				{ ItemId = 5, On = true },
				{ ItemId = "\255\254", On = true },
				{ ItemId = "InkAK", On = "yes" },
				{ ItemId = "InkAK", On = 1 },
				"InkAK",
			} :: { any } do
				t.expect((validate(bad))).toBe(false)
			end
		end)

		t.it("runs the real Net pipeline: bad payloads dropped as Schema, a flood as RateLimit, the rest handled", function()
			local folder = Instance.new("Folder")
			local server = Net._createServer({
				Parent = folder :: Instance,
				Clock = function(): number
					return 0
				end,
				Transport = {
					FireClient = function(_remote: Instance, _player: Player, _payload: any) end,
					FireAllClients = function(_remote: Instance, _payload: any) end,
					FireServer = function(_remote: Instance, _payload: any) end,
				},
			})
			server.Init()
			local violations: { string } = {}
			server.SetViolationHandler(function(_player: Player, name: string, reason: string)
				table.insert(violations, name .. ":" .. reason)
			end)
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			local handled = 0
			server.SetValidator(NAME, RequestSchemas.Validators.RequestSetFavorite)
			server.On(NAME, function(who: Player, payload: any)
				handled += 1
				env.Inventory:HandleSetFavoriteRequest(who, payload)
			end)
			server._Dispatch(player, NAME, { ItemId = "InkAK", On = true })
			t.expect(handled).toBe(1)
			t.expect(#profile.Data.Favorites).toBe(1)
			t.expect(violations).toEqual({})
			-- each from its own player: the rate limiter runs before the validator
			server._Dispatch(Support.fakePlayer(2), NAME, { ItemId = "InkAK" })
			server._Dispatch(Support.fakePlayer(3), NAME, { ItemId = "InkAK", On = "yes" })
			server._Dispatch(Support.fakePlayer(4), NAME, { ItemId = "InkAK", On = true, Admin = true })
			server._Dispatch(Support.fakePlayer(5), NAME, { ItemId = "", On = true })
			t.expect(handled).toBe(1)
			t.expect(violations).toEqual({ NAME .. ":Schema", NAME .. ":Schema", NAME .. ":Schema", NAME .. ":Schema" })
			table.clear(violations)
			-- the burst is 4 and the clock stands still: the 5th is dropped
			local flooder = Support.fakePlayer(6)
			for _ = 1, 5 do
				server._Dispatch(flooder, NAME, { ItemId = "InkAK", On = true })
			end
			t.expect(handled).toBe(5)
			t.expect(violations).toEqual({ NAME .. ":RateLimit" })
			server._Destroy()
			folder:Destroy()
		end)
	end)
end

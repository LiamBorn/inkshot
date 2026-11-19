--!strict
--[[
	Crates/CrateAdmin (skin crates build, helper B, 2026-10-12; build/CONTRACT.md §0 "Opening", §4;
	reference/admin_panel/CONTRACT.md §4.2 / §4.5 / §5): the admin commands `crate` (givecrate, 437), `opencrate`
	(unbox, 438) and `craterig` (forcerarity, 439) — definitions (group, order, args, guards, registry + ArgWalk
	checks), Run against a fake ctx and a recording fake CrateService (give per player and crate, `all`, the cap note,
	failures, the Studio store note; open with the caller, summary lines and errors; rig on the caller, logged), and
	no remote or store of their own. Nothing here reaches the real CrateService, a profile or a remote.
	(Koi Crate, helper KA, 2026-10-12; build/KOI_CONTRACT.md) the choices come from CrateConfig.List, so KoiCrate is one;
	giving and opening it read "Koi Crate", a duplicate there refunds 2,500.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AdminFolder = ServerScriptService.Server.Services.AdminService
local Commands = AdminFolder.Commands

local function format(fmt: string, ...: any): string
	if select("#", ...) == 0 then
		return fmt
	end
	return string.format(fmt, ...)
end

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

local function fakePlayer(userId: number, name: string): any
	return { UserId = userId, Name = name, DisplayName = name }
end

local function target(player: any): any
	return { Kind = "Player", Player = player, UserId = player.UserId, Name = player.Name }
end

-- A recording CrateService.
local function fakeService(): any
	local service = {
		Gives = {},
		Opens = {},
		Rigs = {},
		Counts = {},
		Refuse = {} :: { [any]: string },
		OpenResult = nil :: any,
	}
	function service.Give(self: any, player: any, crateId: string, count: number): (boolean, any, number?)
		table.insert(self.Gives, { Player = player, CrateId = crateId, Count = count })
		if self.Refuse[player] ~= nil then
			return false, self.Refuse[player]
		end
		local key = tostring(player.UserId) .. crateId
		local have = self.Counts[key] or 0
		local new = math.min(have + count, CrateConfig.MaxOwned)
		self.Counts[key] = new
		return true, new, new - have
	end
	function service.Open(self: any, player: any, crateId: string, count: number): (boolean, any)
		table.insert(self.Opens, { Player = player, CrateId = crateId, Count = count })
		return table.unpack(self.OpenResult or { false, "Crates open only in the lobby" })
	end
	function service.Rig(self: any, player: any, tier: string, count: number): (boolean, string?)
		table.insert(self.Rigs, { Player = player, Tier = tier, Count = count })
		return true, nil
	end
	return service
end

local function newCtx(service: any, fields: { [string]: any }?): any
	local extra: { [string]: any } = fields or {}
	local ctx: any = {
		Caller = extra.Caller or fakePlayer(1001, "Boss"),
		Args = extra.Args or {},
		IsStudio = extra.IsStudio == true,
		DryRun = false,
		Services = extra.Services or {
			CrateService = service,
			DataService = {
				GetStoreKind = function(): string
					return extra.StoreKind or "DataStore"
				end,
			},
		},
		Effects = {},
		Logs = {},
	}
	function ctx.Ok(fmt: string, ...: any): any
		return { Ok = true, Text = format(fmt, ...) }
	end
	function ctx.Fail(fmt: string, ...: any): any
		return { Ok = false, Text = format(fmt, ...) }
	end
	function ctx.Lines(text: string, lines: { string }, ok: boolean?): any
		return { Ok = ok ~= false, Text = text, Lines = lines }
	end
	function ctx.Describe(targets: any): string
		local list = if targets.Kind ~= nil then { targets } else targets
		if #list == 1 then
			return if list[1].Player ~= nil and list[1].Player == ctx.Caller then "you" else list[1].Name
		end
		return string.format("%d players", #list)
	end
	function ctx.Log(fmt: string, ...: any)
		table.insert(ctx.Logs, format(fmt, ...))
	end
	return ctx
end

local function command(name: string): any
	return require(Commands:FindFirstChild(name) :: any)
end

local function item(skinId: string, dupe: boolean, slot: number): any
	local skin = CrateConfig.SkinById[skinId]
	return { Slot = slot, SkinId = skinId, ItemId = skin.ItemId, Rarity = skin.Rarity, Seed = 1, Dupe = dupe, Refund = if dupe then 750 else 0 }
end

return function(t: TestKit.Context)
	local ArgTypes = sharedModule("ArgTypes")
	local ArgWalk = sharedModule("ArgWalk")
	local crateIds: { string } = {}
	for _, crate in CrateConfig.List do
		table.insert(crateIds, crate.Id)
	end

	t.describe("definitions", function()
		t.it("crate: givecrate, Data 437, players + crate (ids, all) + amount 1..MaxGive, at most 50 players", function()
			local def = command("crate")
			t.expect(def.Name).toBe("crate")
			t.expect(def.Aliases).toEqual({ "givecrate" })
			t.expect(def.Group).toBe("Data")
			t.expect(def.Order).toBe(437)
			t.expect(#def.Args).toBe(3)
			t.expect(def.Args[1].Type).toBe("Players")
			t.expect(def.Args[2].Type).toBe("Choice")
			local choices = table.clone(crateIds)
			table.insert(choices, "all")
			t.expect(def.Args[2].Options.Choices).toEqual(choices)
			t.expect(def.Args[3].Type).toBe("Number")
			t.expect(def.Args[3].Options).toEqual({ Min = 1, Max = CrateConfig.MaxGive, Integer = true, Presets = { 1, 5, 10, 25 } })
			t.expect(#def.Guards).toBe(1)
			local ctx = newCtx(fakeService(), { Args = { {} } })
			t.expect((def.Guards[1](ctx))).toBe("Pick at least one target")
		end)

		t.it("(Koi) the crate choices are CrateConfig.List's ids: the four crates, KoiCrate last", function()
			t.expect(crateIds).toEqual({ "StreetPaint", "NeonArcade", "CosmicVault", "KoiCrate" })
			t.expect(table.find(command("crate").Args[2].Options.Choices, "KoiCrate")).never.toBeNil()
			t.expect(table.find(command("opencrate").Args[1].Options.Choices, "KoiCrate")).never.toBeNil()
		end)

		t.it("opencrate: unbox, Data 438, crate + count 1..MaxOpen, caller only", function()
			local def = command("opencrate")
			t.expect(def.Name).toBe("opencrate")
			t.expect(def.Aliases).toEqual({ "unbox" })
			t.expect(def.Group).toBe("Data")
			t.expect(def.Order).toBe(438)
			t.expect(#def.Args).toBe(2)
			t.expect(def.Args[1].Options.Choices).toEqual(crateIds)
			t.expect(def.Args[2].Options).toEqual({ Min = 1, Max = CrateConfig.MaxOpen, Integer = true, Presets = { 1, 5, 10 } })
		end)

		t.it("craterig: forcerarity, Data 439, tier Common..Legendary + count 1..MaxOpen, caller only", function()
			local def = command("craterig")
			t.expect(def.Name).toBe("craterig")
			t.expect(def.Aliases).toEqual({ "forcerarity" })
			t.expect(def.Group).toBe("Data")
			t.expect(def.Order).toBe(439)
			t.expect(#def.Args).toBe(2)
			t.expect(def.Args[1].Options.Choices).toEqual({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })
			t.expect(def.Args[2].Options).toEqual({ Min = 1, Max = CrateConfig.MaxOpen, Integer = true, Presets = { 1, 5, 10 } })
		end)

		t.it("pass the registry and ArgWalk checks; no remote, network module or DataStore of their own", function()
			local okRegistry, Registry = pcall(require, AdminFolder:FindFirstChild("Registry") :: any)
			if not okRegistry or ArgTypes == nil then
				t.fail("needs AdminService.Registry and Shared.Admin.ArgTypes")
				return
			end
			for _, name in { "crate", "opencrate", "craterig" } do
				local def = command(name)
				local ok, why = (Registry :: any).validate(def, ArgTypes, 8, "Admin.")
				if not ok then
					t.fail(name .. ": " .. tostring(why))
				end
				if ArgWalk ~= nil then
					local problem = ArgWalk.validate(def.Args or {}, ArgTypes)
					if problem ~= nil then
						t.fail(name .. ": " .. problem)
					end
				end
				local source = (Commands:FindFirstChild(name) :: any).Source
				t.expect(string.find(source, "Fire%(") == nil).toBe(true)
				t.expect(string.find(source, "Shared%.Networking") == nil).toBe(true)
				t.expect(string.find(source, "DataStoreService") == nil).toBe(true)
			end
		end)
	end)

	t.describe("crate", function()
		local def = command("crate")

		t.it("gives each player the crate and names the store in Studio", function()
			local service = fakeService()
			local alice = fakePlayer(3001, "Alice")
			local result = def.Run(newCtx(service), { target(alice) }, "CosmicVault", 10)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Gave 10 × Cosmic Vault Crate to Alice")
			t.expect(service.Gives).toEqual({ { Player = alice, CrateId = "CosmicVault", Count = 10 } })
			local studio = def.Run(newCtx(service, { IsStudio = true, StoreKind = "Mock" }), { target(alice) }, "StreetPaint", 1)
			t.expect(studio.Text).toBe("Gave 1 × Street Paint Crate to Alice (Studio mock store)")
			local caller = fakePlayer(1001, "Boss")
			local mine = def.Run(newCtx(service, { Caller = caller, IsStudio = true }), { target(caller) }, "NeonArcade", 5)
			t.expect(mine.Text).toBe("Gave 5 × Neon Arcade Crate to you (Studio profile store)")
			local koi = def.Run(newCtx(service), { target(alice) }, "KoiCrate", 3)
			t.expect(koi.Text).toBe("Gave 3 × Koi Crate to Alice")
			t.expect(service.Gives[#service.Gives]).toEqual({ Player = alice, CrateId = "KoiCrate", Count = 3 })
		end)

		t.it("all gives one stack of every crate", function()
			local service = fakeService()
			local alice = fakePlayer(3001, "Alice")
			local result = def.Run(newCtx(service), { target(alice) }, "all", 25)
			t.expect(result.Text).toBe("Gave 25 × each crate to Alice")
			t.expect(#service.Gives).toBe(#CrateConfig.List)
			for index, crate in CrateConfig.List do
				t.expect(service.Gives[index].CrateId).toBe(crate.Id)
				t.expect(service.Gives[index].Count).toBe(25)
			end
		end)

		t.it("says when the cap stopped it, and lists mixed results", function()
			local service = fakeService()
			local alice, bob = fakePlayer(3001, "Alice"), fakePlayer(3002, "Bob")
			service.Counts["3001StreetPaint"] = CrateConfig.MaxOwned - 2
			local capped = def.Run(newCtx(service), { target(alice) }, "StreetPaint", 10)
			t.expect(capped.Ok).toBe(true)
			t.expect(capped.Text).toBe(string.format("Gave 10 × Street Paint Crate to Alice (Street Paint at the %d cap)", CrateConfig.MaxOwned))
			service.Refuse[bob] = "Your profile isn't loaded yet"
			local single = def.Run(newCtx(service), { target(bob) }, "StreetPaint", 1)
			t.expect(single.Ok).toBe(false)
			t.expect(single.Text).toBe("Couldn't give Bob 1 × Street Paint Crate: Your profile isn't loaded yet")
			local mixed = def.Run(newCtx(service), { target(alice), target(bob) }, "NeonArcade", 1)
			t.expect(mixed.Ok).toBe(true)
			t.expect(mixed.Text).toBe("Gave 1 × Neon Arcade Crate to 1 of 2 players")
			t.expect(mixed.Lines).toEqual({ "Bob: Your profile isn't loaded yet" })
		end)

		t.it("refuses a bad crate or amount, no players, no service", function()
			local service = fakeService()
			local alice = fakePlayer(3001, "Alice")
			t.expect(def.Run(newCtx(service), { target(alice) }, "Nope", 1).Ok).toBe(false)
			t.expect(def.Run(newCtx(service), { target(alice) }, "StreetPaint", 0).Ok).toBe(false)
			t.expect(def.Run(newCtx(service), { target(alice) }, "StreetPaint", CrateConfig.MaxGive + 1).Ok).toBe(false)
			t.expect(def.Run(newCtx(service), {}, "StreetPaint", 1).Ok).toBe(false)
			t.expect(def.Run(newCtx(service, { Services = {} }), { target(alice) }, "StreetPaint", 1).Text).toBe("Crates aren't available")
			t.expect(#service.Gives).toBe(0)
		end)
	end)

	t.describe("opencrate", function()
		local def = command("opencrate")

		t.it("opens the caller's crates and sums the drops up, best first", function()
			local service = fakeService()
			local caller = fakePlayer(1001, "Boss")
			service.OpenResult = {
				true,
				{
					Refund = 1500,
					Items = {
						item("InkAK_Chalk", true, 1),
						item("InkAK_Wildstyle", false, 2),
						item("InkBurstRifle_ThrowUp", true, 3),
					},
				},
			}
			local result = def.Run(newCtx(service, { Caller = caller }), "StreetPaint", 3)
			t.expect(service.Opens).toEqual({ { Player = caller, CrateId = "StreetPaint", Count = 3 } })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Opened 3 × Street Paint Crate: best Legendary Ink AK | Wildstyle, 2 duplicates (+1,500 coins)")
			t.expect(result.Lines).toEqual({
				"Legendary Ink AK | Wildstyle",
				"Epic Ink Burst Rifle | Throw-Up (duplicate, +750 coins)",
				"Common Ink AK | Chalk (duplicate, +750 coins)",
			})
		end)

		t.it("one crate: one line; CrateService's errors as they are", function()
			local service = fakeService()
			service.OpenResult = { true, { Refund = 0, Items = { item("InkPistol_Stencil", false, 1) } } }
			local single = def.Run(newCtx(service), "StreetPaint", 1)
			t.expect(single.Text).toBe("Opened 1 × Street Paint Crate: best Uncommon Ink Pistol | Stencil")
			t.expect(single.Lines).toBeNil()
			service.OpenResult = { false, "Crates open only in the lobby" }
			local refused = def.Run(newCtx(service), "StreetPaint", 1)
			t.expect(refused.Ok).toBe(false)
			t.expect(refused.Text).toBe("Crates open only in the lobby")
			t.expect(def.Run(newCtx(service), "Nope", 1).Ok).toBe(false)
		end)

		t.it("(Koi) opens Koi Crates; a duplicate shows its 2,500 refund", function()
			local service = fakeService()
			local caller = fakePlayer(1001, "Boss")
			local pond = CrateConfig.SkinById.InkAK_KoiPond
			local stone = CrateConfig.SkinById.InkPistol_RiverStone
			service.OpenResult = {
				true,
				{
					Refund = 2500,
					Items = {
						{ Slot = 1, SkinId = stone.SkinId, ItemId = stone.ItemId, Rarity = stone.Rarity, Seed = 1, Dupe = true, Refund = 2500 },
						{ Slot = 2, SkinId = pond.SkinId, ItemId = pond.ItemId, Rarity = pond.Rarity, Seed = 2, Dupe = false, Refund = 0 },
					},
				},
			}
			local result = def.Run(newCtx(service, { Caller = caller }), "KoiCrate", 2)
			t.expect(service.Opens).toEqual({ { Player = caller, CrateId = "KoiCrate", Count = 2 } })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Opened 2 × Koi Crate: best Legendary Ink AK | Koi Pond, 1 duplicate (+2,500 coins)")
			t.expect(result.Lines).toEqual({
				"Legendary Ink AK | Koi Pond",
				"Common Ink Pistol | River Stone (duplicate, +2,500 coins)",
			})
		end)

		t.it("ten crates fit in 8 lines", function()
			local service = fakeService()
			local items = {}
			for slot = 1, 10 do
				table.insert(items, item("InkAK_Chalk", slot > 1, slot))
			end
			service.OpenResult = { true, { Refund = 6750, Items = items } }
			local result = def.Run(newCtx(service), "StreetPaint", 10)
			t.expect(#result.Lines).toBe(8)
			t.expect(result.Lines[8]).toBe("+3 more")
			t.expect(#result.Text <= 200).toBe(true)
		end)
	end)

	t.describe("craterig", function()
		local def = command("craterig")

		t.it("rigs the caller's own next rolls and logs it (in Studio)", function()
			local service = fakeService()
			local caller = fakePlayer(1001, "Boss")
			local ctx = newCtx(service, { Caller = caller, IsStudio = true })
			local result = def.Run(ctx, "Legendary", 3)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Your next 3 crates roll Legendary (this server only, your own crates)")
			t.expect(service.Rigs).toEqual({ { Player = caller, Tier = "Legendary", Count = 3 } })
			t.expect(ctx.Logs).toEqual({ "Boss (1001) rigged their next 3 crate rolls to Legendary" })
			t.expect(def.Run(newCtx(service, { IsStudio = true }), "Epic", 1).Text).toBe("Your next 1 crate roll Epic (this server only, your own crates)")
		end)

		t.it("(audit 2026-11-12, D3) never rigs on a live server", function()
			local service = fakeService()
			local result = def.Run(newCtx(service), "Legendary", 3)
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toContain("Studio")
			t.expect(#service.Rigs).toBe(0)
		end)

		t.it("refuses a tier no crate has, a bad count, no service", function()
			local service = fakeService()
			local studio = { IsStudio = true }
			t.expect(def.Run(newCtx(service, studio), "Mythic", 1).Ok).toBe(false)
			t.expect(def.Run(newCtx(service, studio), "Rare", 0).Ok).toBe(false)
			t.expect(def.Run(newCtx(service, studio), "Rare", CrateConfig.MaxOpen + 1).Ok).toBe(false)
			t.expect(def.Run(newCtx(service, { Services = {}, IsStudio = true }), "Rare", 1).Ok).toBe(false)
			t.expect(#service.Rigs).toBe(0)
		end)
	end)
end

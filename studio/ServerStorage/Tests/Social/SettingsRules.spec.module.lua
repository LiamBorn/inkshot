--!strict
-- SettingsRules + Catalog (Chat 21): custom lobby host settings are validated and clamped field by
-- field; client-only-forbidden fields are rejected; storable round trip for MemoryStore records.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Catalog = require(Services.MatchmakingService.Catalog)
local SettingsRules = require(Services.MatchmakingService.SettingsRules)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function catalog(withTurf: boolean?): Catalog.Catalog
	local modes: { [string]: any } = {
		FreeForAll = { TeamCount = 0, MaxPerTeam = 0, MaxPlayers = 8 },
		Duel = { TeamCount = 2, MaxPerTeam = 2, MaxPlayers = 4 },
	}
	if withTurf ~= false then
		modes.TurfWar = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 }
	end
	return Catalog.static({
		Modes = modes,
		Maps = { TurfWar = { "SpecArena", "Tidewater" }, FreeForAll = { "SpecArena" }, Duel = { "DuelBox" } },
		Weapons = { "InkAK", "SwellRoller", "InkSniper" },
	})
end

local function apply(patch: any)
	local cat = catalog()
	return SettingsRules.Apply(SettingsRules.Defaults(cat), patch, cat)
end

return function(t: TestKit.Context)
	t.describe("defaults", function()
		t.it("start from QueueConfig.Custom.Defaults", function()
			local settings = SettingsRules.Defaults(catalog())
			t.expect(settings.ModeId).toBe("TurfWar")
			t.expect(settings.MapId).toBe("SpecArena")
			t.expect(settings.Duration).toBe(180)
			t.expect(settings.BotFill).toBe(true)
			t.expect(settings.BotDifficulty).toBe("Fresh")
			t.expect(settings.TimeOfDay).toBe("Day")
			t.expect(settings.FriendlyFire).toBe(false)
			t.expect(settings.SpecialsEnabled).toBe(true)
			t.expect(settings.Ranked).toBe(false)
			t.expect(settings.TeamAssignments).toBeNil()
		end)

		t.it("fall back to an available mode and map", function()
			local settings = SettingsRules.Defaults(catalog(false))
			t.expect(settings.ModeId).never.toBe("TurfWar")
			t.expect(#catalog(false).GetMapsForMode(settings.ModeId)).toBeGreaterThan(0)
		end)
	end)

	t.describe("apply", function()
		t.it("applies a fully valid patch", function()
			local settings, rejected = apply({
				ModeId = "TurfWar",
				MapId = "Tidewater",
				Duration = 90,
				ScoreLimit = 10,
				BotFill = false,
				BotDifficulty = "Fierce",
				FriendlyFire = true,
				TimeOfDay = "Dusk",
				WeaponRestrictions = { "InkAK", "SwellRoller" },
				SpecialsEnabled = false,
				Ranked = false,
			})
			t.expect(rejected).toEqual({})
			t.expect(settings.MapId).toBe("Tidewater")
			t.expect(settings.Duration).toBe(90)
			t.expect(settings.ScoreLimit).toBe(10)
			t.expect(settings.BotFill).toBe(false)
			t.expect(settings.BotDifficulty).toBe("Fierce")
			t.expect(settings.FriendlyFire).toBe(true)
			t.expect(settings.TimeOfDay).toBe("Dusk")
			t.expect(settings.WeaponRestrictions).toEqual({ "InkAK", "SwellRoller" })
			t.expect(settings.SpecialsEnabled).toBe(false)
		end)

		t.it("clamps and rounds the duration to 60..600 s", function()
			t.expect((apply({ Duration = 5 })).Duration).toBe(60)
			t.expect((apply({ Duration = 99999 })).Duration).toBe(600)
			t.expect((apply({ Duration = 180.4 })).Duration).toBe(180)
			for _, bad in { 0 / 0, math.huge, -math.huge, "180", true } :: { any } do
				local settings, rejected = apply({ Duration = bad })
				t.expect(settings.Duration).toBe(180)
				t.expect(rejected).toEqual({ "Duration" })
			end
		end)

		t.it("clamps the score limit; zero or less means the mode default", function()
			t.expect((apply({ ScoreLimit = 0 })).ScoreLimit).toBeNil()
			t.expect((apply({ ScoreLimit = -5 })).ScoreLimit).toBeNil()
			t.expect((apply({ ScoreLimit = 250 })).ScoreLimit).toBe(100)
			t.expect((apply({ ScoreLimit = 3.6 })).ScoreLimit).toBe(4)
			local _, rejected = apply({ ScoreLimit = "x" })
			t.expect(rejected).toEqual({ "ScoreLimit" })
		end)

		t.it("validates the mode and keeps a map that supports it", function()
			local settings, rejected = apply({ ModeId = "Nope" })
			t.expect(settings.ModeId).toBe("TurfWar")
			t.expect(rejected).toEqual({ "ModeId" })
			settings, rejected = apply({ ModeId = "Duel" })
			t.expect(settings.ModeId).toBe("Duel")
			t.expect(settings.MapId).toBe("DuelBox")
			t.expect(rejected).toEqual({})
			settings, rejected = apply({ ModeId = "Duel", MapId = "Tidewater" })
			t.expect(settings.ModeId).toBe("Duel")
			t.expect(settings.MapId).toBe("DuelBox")
			t.expect(rejected).toEqual({ "MapId" })
		end)

		t.it("rejects unknown maps and keeps the previous one", function()
			local settings, rejected = apply({ MapId = "Moon" })
			t.expect(settings.MapId).toBe("SpecArena")
			t.expect(rejected).toEqual({ "MapId" })
		end)

		t.it("requires real booleans and known enums", function()
			local settings, rejected = apply({
				BotFill = "false",
				FriendlyFire = 1,
				SpecialsEnabled = {},
				BotDifficulty = "Impossible",
				TimeOfDay = "Night",
			})
			t.expect(settings.BotFill).toBe(true)
			t.expect(settings.FriendlyFire).toBe(false)
			t.expect(settings.SpecialsEnabled).toBe(true)
			t.expect(settings.BotDifficulty).toBe("Fresh")
			t.expect(settings.TimeOfDay).toBe("Day")
			t.expect(#rejected).toBe(5)
			for _, difficulty in { "Chill", "Fresh", "Fierce" } do
				t.expect((apply({ BotDifficulty = difficulty })).BotDifficulty).toBe(difficulty)
			end
		end)

		t.it("validates weapon restrictions", function()
			t.expect((apply({ WeaponRestrictions = { "InkAK", "InkAK" } })).WeaponRestrictions).toEqual({ "InkAK" })
			t.expect((apply({ WeaponRestrictions = {} })).WeaponRestrictions).toBeNil()
			local tooMany: { string } = {}
			for _ = 1, 17 do
				table.insert(tooMany, "InkAK")
			end
			local bad: { any } = {
				{ "InkAK", "Laser" },
				tooMany,
				{ First = "InkAK" },
				{ [1] = "InkAK", [3] = "SwellRoller" },
				"InkAK",
				{ 5 },
			}
			for _, restriction in bad do
				local settings, rejected = apply({ WeaponRestrictions = restriction })
				t.expect(settings.WeaponRestrictions).toBeNil()
				t.expect(rejected).toEqual({ "WeaponRestrictions" })
			end
		end)

		t.it("never takes team assignments or ranked from a client", function()
			local settings, rejected = apply({ TeamAssignments = { [1] = 2 }, Ranked = true })
			t.expect(settings.TeamAssignments).toBeNil()
			t.expect(settings.Ranked).toBe(false)
			t.expect(rejected).toEqual({ "TeamAssignments", "Ranked" })
		end)

		t.it("rejects non-table and oversized patches, flags unknown fields", function()
			local _, rejected = apply("TurfWar")
			t.expect(rejected).toEqual({ "Settings" })
			local huge: { [string]: any } = {}
			for index = 1, 40 do
				huge["F" .. index] = index
			end
			_, rejected = apply(huge)
			t.expect(rejected).toEqual({ "Settings" })
			local settings
			settings, rejected = apply({ Duration = 120, Sneaky = true })
			t.expect(settings.Duration).toBe(120)
			t.expect(rejected).toEqual({ "UnknownField" })
		end)
	end)

	t.describe("copy, equality and storage", function()
		t.it("copies deeply and compares by value", function()
			local settings = (apply({ WeaponRestrictions = { "InkAK" } }))
			local copy = SettingsRules.Copy(settings)
			t.expect(SettingsRules.Equal(settings, copy)).toBe(true)
			t.expect(copy.WeaponRestrictions).never.toBe(settings.WeaponRestrictions)
			copy.Duration = 61
			t.expect(SettingsRules.Equal(settings, copy)).toBe(false)
		end)

		t.it("round-trips through a MemoryStore-safe form", function()
			local settings = (apply({ WeaponRestrictions = { "InkAK" }, ScoreLimit = 5 }))
			settings.TeamAssignments = { [101] = 1, [202] = 2, [-3] = 1 }
			local store = MockMemoryStore.new()
			local map = store:GetSortedMap("Records")
			t.expect(function()
				map:SetAsync("raw", settings, 60)
			end).toThrow("arrays")
			map:SetAsync("safe", SettingsRules.ToStorable(settings), 60)
			local decoded = SettingsRules.FromStorable((map:GetAsync("safe"))) :: any
			t.expect(decoded).never.toBeNil()
			t.expect(SettingsRules.Equal(decoded, settings)).toBe(true)
			t.expect(decoded.TeamAssignments).toEqual({ [101] = 1, [202] = 2, [-3] = 1 })
		end)

		t.it("refuses malformed stored settings and drops bad team entries", function()
			t.expect(SettingsRules.FromStorable({ MapId = "SpecArena" })).toBeNil()
			t.expect(SettingsRules.FromStorable("TurfWar")).toBeNil()
			local decoded = SettingsRules.FromStorable({
				ModeId = "TurfWar",
				MapId = "SpecArena",
				Duration = "long",
				TimeOfDay = "Noon",
				TeamAssignments = { ["5"] = 1, ["x"] = 2, ["6"] = "Alpha" },
			}) :: any
			t.expect(decoded.Duration).toBeNil()
			t.expect(decoded.TimeOfDay).toBeNil()
			t.expect(decoded.TeamAssignments).toEqual({ [5] = 1 })
		end)

		-- (matchmaking 2026-10-20, BACKEND A3) a queued duel's size and the no-rewards flag reach the match server
		t.it("keeps TeamSize and NoRewards through the stored form and drops bad values", function()
			local settings = (apply({}))
			settings.TeamSize = 3
			settings.NoRewards = true
			local store = MockMemoryStore.new()
			local map = store:GetSortedMap("Records")
			map:SetAsync("duel", SettingsRules.ToStorable(settings), 60)
			local decoded = SettingsRules.FromStorable((map:GetAsync("duel"))) :: any
			t.expect(decoded.TeamSize).toBe(3)
			t.expect(decoded.NoRewards).toBe(true)
			for _, bad in { 0, 9, 2.5, "4", -1 } do
				local dropped = SettingsRules.FromStorable({
					ModeId = "Duel",
					MapId = "SpecArena",
					TeamSize = bad,
					NoRewards = "yes",
				}) :: any
				t.expect(dropped.TeamSize).toBeNil()
				t.expect(dropped.NoRewards).toBeNil()
			end
		end)
	end)
end

--!strict
--[[
	Data/WeaponKills (weapon showroom, 2026-10-08, decision S18 "your kills with this weapon, any skin, all time"):
	MatchService counts every splat for the killer's weapon (a weapon hit's WeaponId, a bomb's SubWeaponId; never the
	environment) into the results rows, Rewards keeps only catalog weapon / sub ids with whole capped counts, and
	Progression adds them to the profile's WeaponKills once per match, which the owner's view exposes (the showroom's
	KILLS chip).
	(2026-10-13, weapons screen build, helper S; decision D11) A special's splats count too, under its SpecialId (catalog
	specials pass Rewards), for the Weapons screen's ability cards.
	Owner: weapon showroom stream B (specials: weapons screen build, helper S).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local ProfileSchema = require(Services.DataService.ProfileSchema)
local Progression = require(Services.ProgressionService.Progression)
local Rewards = require(Services.ProgressionService.Rewards)
local MatchFakes = require(script.Parent.Parent.Match.Support.MatchFakes)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local function row(id: number, kills: number, weaponKills: { [string]: number }?): any
	return {
		CombatantId = id,
		TeamId = 1,
		Score = 0,
		Kills = kills,
		Deaths = 0,
		Assists = 0,
		TurfPoints = 100,
		Medals = {},
		WeaponKills = weaponKills,
	}
end

local function results(matchId: string, rows: { any }): any
	return {
		MatchId = matchId,
		ModeId = "TeamDeathmatch",
		MapId = "TestArena",
		DurationPlayed = 180,
		Winner = { Kind = "Team", TeamId = 1, Reason = "Most splats" },
		Teams = {},
		Combatants = rows,
	}
end

return function(t: TestKit.Context)
	t.describe("MatchService", function()
		t.it("counts each splat for the killer's weapon, sub or special (D11) on the results rows", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot") } })
			h:Run(0.1)
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			h:Run(1.05)
			h:Run(4.25)
			t.expect(h:Phase()).toBe("Playing")
			local function splat(victimId: number, killerId: number, kind: string, id: string)
				h.Fake.Signals.Eliminated:Fire({
					VictimId = victimId,
					KillerId = killerId,
					AssistIds = {},
					SourceKind = kind,
					WeaponId = if kind == "Weapon" then id else nil,
					SubWeaponId = if kind == "Bomb" then id else nil,
					SpecialId = if kind == "Special" then id else nil,
					Position = Vector3.zero,
					ServerTime = h.Fake.Time,
				})
				h:Run(0.1)
			end
			splat(1, 2, "Special", "TidalSlam") -- (D11) a special's splat counts for the special
			splat(2, 1, "Weapon", "InkAK")
			splat(4, 1, "Bomb", "InkGrenade")
			splat(2, 1, "Weapon", "InkAK") -- 1's third splat: the Dummy mode's score limit
			t.expect(h:Phase()).toBe("Ended")
			t.expect(h:RunUntil(function(): boolean
				return h:Phase() == "Results"
			end, 3)).toBe(true)
			local byId: { [number]: any } = {}
			for _, entry in h.Ended[1].Combatants do
				byId[entry.CombatantId] = entry
			end
			t.expect(byId[1].Kills).toBe(3)
			t.expect(byId[1].WeaponKills).toEqual({ InkAK = 2, InkGrenade = 1 })
			t.expect(byId[2].Kills).toBe(1)
			t.expect(byId[2].WeaponKills).toEqual({ TidalSlam = 1 })
			t.expect(byId[3].WeaponKills).toBeNil()
		end)
	end)

	t.describe("Rewards", function()
		t.it("keeps catalog weapon, sub and special (D11) ids only, whole counts capped like Kills; they pay nothing", function()
			local raw: any = { InkAK = 2.7, InkGrenade = 1, TidalSlam = 4, Bogus = 3, InkRPG = -1, TentacleHair = 2 }
			raw[5] = 2
			local stats = Rewards.sanitizeStats({ Kills = 3, WeaponKills = raw })
			t.expect(stats.WeaponKills).toEqual({ InkAK = 2, InkGrenade = 1, TidalSlam = 4 }) -- a cosmetic id never counts
			local capped = Rewards.sanitizeStats({ WeaponKills = { InkSniper = 10 ^ 9 } })
			t.expect(capped.WeaponKills.InkSniper).toBe(ProgressionConfig.MatchStatCaps.Kills)
			t.expect(Rewards.sanitizeStats({}).WeaponKills).toEqual({})
			t.expect(Rewards.sanitizeStats({ WeaponKills = "lots" }).WeaponKills).toEqual({})
			local plain = Rewards.compute(row(1, 3), { Kind = "Team", TeamId = 1 })
			local counted = Rewards.compute(row(1, 3, { InkAK = 3 }), { Kind = "Team", TeamId = 1 })
			t.expect(counted.Xp).toBe(plain.Xp)
			t.expect(counted.Currency).toBe(plain.Currency)
		end)
	end)

	t.describe("Progression", function()
		local function setup(): any
			local server = Support.harness()
			local data = Support.dataAdapter(server.Manager)
			local byCombatant: { [number]: any } = {}
			local progression = Progression.new({
				Data = data,
				ResolvePlayer = function(combatantId: number)
					return byCombatant[combatantId]
				end,
				Log = Support.recordingLogger(server.Logs),
			})
			local alpha, profile = Support.load(server, 101, "Alpha")
			byCombatant[1] = alpha
			return { Server = server, Progression = progression, Alpha = alpha, Profile = profile }
		end

		t.it("adds the row's splats per weapon to the profile once per match, all time, and the view shows them", function()
			local env = setup()
			env.Progression:GrantMatchRewards(results("m-1", { row(1, 3, { InkAK = 2, InkGrenade = 1 }) }))
			t.expect(env.Profile.Data.WeaponKills).toEqual({ InkAK = 2, InkGrenade = 1 })
			env.Progression:GrantMatchRewards(results("m-1", { row(1, 3, { InkAK = 2, InkGrenade = 1 }) })) -- duplicate
			t.expect(env.Profile.Data.WeaponKills).toEqual({ InkAK = 2, InkGrenade = 1 })
			env.Progression:GrantMatchRewards(results("m-2", { row(1, 4, { InkAK = 1, InkRPG = 3 }) }))
			t.expect(env.Profile.Data.WeaponKills).toEqual({ InkAK = 3, InkGrenade = 1, InkRPG = 3 })
			t.expect(env.Profile.Data.Stats.Kills).toBe(7) -- the all-time total is still counted as before
			local view = env.Server.Manager:GetView(env.Alpha) :: any
			t.expect(view.WeaponKills).toEqual({ InkAK = 3, InkGrenade = 1, InkRPG = 3 })
			t.expect((ProfileSchema.validate(env.Profile.Data))).toBe(true)
		end)

		t.it("(D11) adds a special's splats to the profile like a weapon's, and the view shows them", function()
			local env = setup()
			env.Progression:GrantMatchRewards(results("m-4", { row(1, 3, { InkAK = 1, TidalSlam = 2 }) }))
			env.Progression:GrantMatchRewards(results("m-5", { row(1, 1, { TidalSlam = 1 }) }))
			t.expect(env.Profile.Data.WeaponKills).toEqual({ InkAK = 1, TidalSlam = 3 })
			local view = env.Server.Manager:GetView(env.Alpha) :: any
			t.expect(view.WeaponKills.TidalSlam).toBe(3)
			t.expect((ProfileSchema.validate(env.Profile.Data))).toBe(true)
		end)

		t.it("grants rows without WeaponKills (older producers) exactly as before", function()
			local env = setup()
			local reports = env.Progression:GrantMatchRewards(results("m-3", { row(1, 2) }))
			t.expect(#reports).toBe(1)
			t.expect(env.Profile.Data.WeaponKills).toEqual({})
			t.expect(env.Profile.Data.Stats.Kills).toBe(2)
		end)
	end)
end

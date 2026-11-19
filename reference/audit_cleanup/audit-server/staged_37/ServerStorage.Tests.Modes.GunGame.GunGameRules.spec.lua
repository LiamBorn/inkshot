--!strict
-- GunGameMode + GunGameConfig: the Mode contract, the ladder (ItemCatalog weapons, stand-ins for
-- unimplemented archetypes), climbing on main-weapon splats, demotion, finishing, equips through
-- MatchContext (with failures), the winner at time and the results on a fake MatchContext.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GunGameConfig = require(ServerScriptService.Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local GunGameMode = require(ServerScriptService.Server.Modes.GunGameMode)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local ModeRegistry = require(ServerScriptService.Server.Services.ModeService.ModeRegistry)
local ModeValidator = require(ServerScriptService.Server.Services.ModeService.ModeValidator)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local ModeFakes = require(script.Parent.Parent.TeamDeathmatch.Support.ModeFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local mode = GunGameMode
local LADDER = GunGameConfig.Ladder
local resolveLadder: (((string) -> boolean)?) -> { string } = (GunGameMode :: any).ResolveLadder

local function allAvailable(): boolean
	return true
end

-- A started Gun Game whose ladder plays every configured weapon (as if every archetype existed).
local function started(count: number, options: ModeFakes.ContextOptions?): ModeFakes.FakeContext
	local fake = ModeFakes.context(mode, ModeFakes.ffa(count), options)
	fake.Context.State.Weapons = resolveLadder(allAvailable)
	mode.OnMatchStarted(fake.Context)
	return fake
end

local function climber(fake: ModeFakes.FakeContext, id: number): any
	return fake.Context.State.Climbers[id]
end

-- `count` main-weapon splats of `victimId` by `killerId`.
local function splats(fake: ModeFakes.FakeContext, killerId: number, victimId: number, count: number)
	for _ = 1, count do
		ModeFakes.kill(mode, fake, victimId, killerId, "Weapon")
	end
end

return function(t: TestKit.Context)
	t.describe("definition and ladder", function()
		t.it("passes ModeService's validator and matches its catalog entry and playlist", function()
			t.expect(ModeValidator.Collect(mode)).toEqual({})
			ModeRegistry.new():Register(mode)
			local entry = ModeCatalog.Get("GunGame") :: any
			t.expect(mode.DisplayName).toBe(entry.DisplayName)
			t.expect(mode.TeamType).toBe("FreeForAll")
			t.expect(QueueConfig.Playlists.QuickGunGame.ModeId).toBe(mode.Id)
			t.expect(mode.WeaponRules.Mode).toBe("Progression")
			t.expect(mode.ScoreLimit).toBeNil()
			t.expect(mode.AllowOvertime).toBe(false)
			t.expect(mode.SpawnRules.Strategy).toBe("FarthestFromEnemies")
			t.expect(mode.RespawnRules.Delay).toBe(GunGameConfig.RespawnDelay)
		end)

		t.it("climbs the nine weapons in ItemCatalog order, all known to WeaponData", function()
			local weapons: { any } = {}
			for _, item in ItemCatalog.Items do
				if item.Kind == "Weapon" then
					table.insert(weapons, item)
				end
			end
			table.sort(weapons, function(a, b)
				return a.SortOrder < b.SortOrder
			end)
			t.expect(#LADDER).toBe(9)
			for index, item in weapons do
				t.expect(LADDER[index]).toBe(item.Id)
				t.expect(WeaponData.Get(item.Id)).never.toBeNil()
			end
		end)

		t.it("plays unimplemented steps with the nearest implemented weapon below, else above", function()
			t.expect(resolveLadder(allAvailable)).toEqual(table.clone(LADDER))
			local function only(ids: { string }): (string) -> boolean
				return function(weaponId: string): boolean
					return table.find(ids, weaponId) ~= nil
				end
			end
			t.expect(resolveLadder(only({ "InkAK" }))).toEqual({
				"InkAK", "InkAK", "InkAK", "InkAK", "InkAK", "InkAK", "InkAK", "InkAK", "InkAK",
			})
			t.expect(resolveLadder(only({ "InkAK", "InkShotgun" }))).toEqual({
				"InkAK", "InkAK", "InkAK", "InkAK", "InkShotgun", "InkShotgun", "InkShotgun", "InkShotgun", "InkShotgun",
			})
			t.expect(resolveLadder(only({ "InkSniper" }))[1]).toBe("InkSniper")
			t.expect(resolveLadder(only({}))).toEqual({ "", "", "", "", "", "", "", "", "" })
			-- The live default follows the implemented archetypes (the InkAK today).
			t.expect(resolveLadder(nil)[1]).toBe("InkAK")
		end)
	end)

	t.describe("climbing", function()
		t.it("equips the first weapon for everyone when the match starts", function()
			local fake = started(3)
			t.expect(fake.Equips).toEqual({
				{ Id = 1, WeaponId = LADDER[1] },
				{ Id = 2, WeaponId = LADDER[1] },
				{ Id = 3, WeaponId = LADDER[1] },
			})
			t.expect(fake.CombatantScores).toEqual({ [1] = 0, [2] = 0, [3] = 0 })
		end)

		t.it("climbs one step per two main-weapon splats and equips the next weapon", function()
			local fake = started(3)
			splats(fake, 1, 2, 1)
			t.expect(climber(fake, 1).Step).toBe(1)
			t.expect(climber(fake, 1).Progress).toBe(1)
			splats(fake, 1, 3, 1)
			t.expect(climber(fake, 1).Step).toBe(2)
			t.expect(climber(fake, 1).Progress).toBe(0)
			t.expect(fake.Equips[#fake.Equips]).toEqual({ Id = 1, WeaponId = LADDER[2] })
			t.expect(fake.CombatantScores[1]).toBe(1)
		end)

		t.it("does not climb on bomb, special or credited sea splats", function()
			local fake = started(2)
			ModeFakes.kill(mode, fake, 2, 1, "Bomb")
			ModeFakes.kill(mode, fake, 2, 1, "Special")
			ModeFakes.kill(mode, fake, 2, 1, "Environment")
			t.expect(climber(fake, 1).Progress).toBe(0)
			t.expect(climber(fake, 2).Step).toBe(1) -- a credited splat never demotes the victim
		end)

		t.it("demotes a splat nobody is credited for by one step (progress only on the first step)", function()
			local fake = started(3)
			splats(fake, 1, 2, 4) -- step 3
			t.expect(climber(fake, 1).Step).toBe(3)
			ModeFakes.kill(mode, fake, 1, nil, "Environment")
			t.expect(climber(fake, 1).Step).toBe(2)
			t.expect(fake.Equips[#fake.Equips]).toEqual({ Id = 1, WeaponId = LADDER[2] })
			splats(fake, 3, 2, 1)
			ModeFakes.kill(mode, fake, 3, 3, "Bomb") -- own bomb
			t.expect(climber(fake, 3).Step).toBe(1)
			t.expect(climber(fake, 3).Progress).toBe(0)
		end)

		t.it("announces the final weapon and wins at once when the ladder is finished", function()
			local fake = started(2)
			splats(fake, 1, 2, 16) -- 8 steps x 2 splats: on the last weapon
			t.expect(climber(fake, 1).Step).toBe(9)
			t.expect(fake.Equips[#fake.Equips]).toEqual({ Id = 1, WeaponId = LADDER[9] })
			local banner = fake.Announcements[#fake.Announcements]
			t.expect(banner.Kind).toBe("Banner")
			t.expect(banner.Data.Id).toBe("FinalWeapon")
			t.expect(banner.Data.CombatantId).toBe(1)
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			splats(fake, 1, 2, 1)
			t.expect(climber(fake, 1).Finished).toBe(true)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Ladder complete")
			t.expect(fake.CombatantScores[1]).toBe(9)
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Combatant", CombatantId = 1, Reason = "Ladder complete" })
			t.expect(ModeFakes.rowsById(results)[1].Score).toBe(9)
		end)

		t.it("starts a late joiner on the first step", function()
			local fake = started(2)
			splats(fake, 1, 2, 2)
			local joiner = ModeFakes.combatant(3, 0)
			fake:Join(joiner)
			mode.OnPlayerJoined(fake.Context, joiner)
			t.expect(climber(fake, 3).Step).toBe(1)
			t.expect(fake.Equips[#fake.Equips]).toEqual({ Id = 3, WeaponId = LADDER[1] })
		end)

		t.it("keeps tracking when an equip fails and retries it on respawn", function()
			local fake = started(2, { EquipResult = false })
			t.expect(climber(fake, 1).Equipped).toBe(false)
			splats(fake, 1, 2, 2)
			t.expect(climber(fake, 1).Step).toBe(2)
			local before = #fake.Equips
			fake.EquipResult = true
			ModeFakes.respawn(mode, fake, 1)
			t.expect(#fake.Equips).toBe(before + 1)
			t.expect(climber(fake, 1).Equipped).toBe(true)
			ModeFakes.respawn(mode, fake, 1) -- nothing left to retry
			t.expect(#fake.Equips).toBe(before + 1)
		end)
	end)

	t.describe("results", function()
		t.it("ranks by step, then progress, then who got there first; draws when nobody climbed", function()
			local fake = started(4)
			fake.Elapsed = 10
			splats(fake, 1, 4, 2) -- 1: step 2
			fake.Elapsed = 20
			splats(fake, 2, 4, 2) -- 2: step 2, later
			splats(fake, 3, 4, 1) -- 3: step 1 + 1
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Combatant", CombatantId = 1, Reason = "First to step" })
			t.expect(results.Teams).toEqual({})
			local standings = results.ModeData.Standings
			t.expect(standings[1].CombatantId).toBe(1)
			t.expect(standings[2].CombatantId).toBe(2)
			t.expect(standings[3]).toEqual({
				CombatantId = 3,
				Place = 3,
				Step = 1,
				Progress = 1,
				Steps = 0,
				Finished = false,
				WeaponId = LADDER[1],
			})
			t.expect(results.ModeData.Ladder).toEqual(table.clone(LADDER))
			t.expect(results.ModeData.Weapons).toEqual(table.clone(LADDER))
			t.expect(results.ModeData.KillsPerLevel).toBe(2)
			t.expect(results.ModeData.FinalLevelKills).toBe(1)
			local rows = ModeFakes.rowsById(results)
			t.expect(rows[1].Score).toBe(1)
			t.expect(rows[1].TeamId).toBe(0)
			t.expect(rows[1].Medals).toContain("MVP")

			local quiet = started(3)
			t.expect((ModeFakes.finish(mode, quiet))).toEqual({ Kind = "Draw", Reason = "Tie" })
		end)

		t.it("gives the most steps the win at time", function()
			local fake = started(2)
			splats(fake, 2, 1, 3)
			t.expect((ModeFakes.finish(mode, fake))).toEqual({ Kind = "Combatant", CombatantId = 2, Reason = "Highest step" })
		end)

		t.it("leaves the pre-match loadouts to MatchService (no equip at the end)", function()
			local fake = ModeFakes.context(mode, {})
			fake.Context.State.Weapons = resolveLadder(allAvailable)
			local combatant = ModeFakes.combatant(1, 0)
			local record = Instance.new("Folder")
			record:SetAttribute(Keys.CombatantAttributes.WeaponId, "InkBurstRifle")
			combatant.Record = record
			fake:Join(combatant)
			fake:Join(ModeFakes.combatant(2, 0))
			mode.OnMatchStarted(fake.Context)
			local equips = #fake.Equips
			ModeFakes.finish(mode, fake)
			-- Chat 09B: MatchService restores every participant's loadout at Resetting.
			t.expect(#fake.Equips).toBe(equips)
			record:Destroy()
		end)
	end)
end

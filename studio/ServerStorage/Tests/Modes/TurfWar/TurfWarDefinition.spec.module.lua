--!strict
-- TurfWarMode's definition against the Mode contract, the catalog and the Turf War rules, and what
-- it does while a match runs (nothing: no early end, no overtime, no scores, no call-outs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local ModeRegistry = require(ServerScriptService.Server.Services.ModeService.ModeRegistry)
local ModeValidator = require(ServerScriptService.Server.Services.ModeService.ModeValidator)
local TurfWarMode = require(ServerScriptService.Server.Modes.TurfWarMode)
local TurfWarFakes = require(script.Parent.Support.TurfWarFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("definition", function()
		t.it("is a valid ModeDefinition that uses its catalog id and metadata", function()
			local ok, problem = ModeValidator.Validate(TurfWarMode)
			t.expect(problem).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(TurfWarMode.Id).toBe("TurfWar")
			local entry = ModeCatalog.Get(TurfWarMode.Id)
			t.expect(entry).never.toBeNil()
			if entry then
				t.expect(entry.Hidden).toBe(false)
				t.expect(entry.TeamType).toBe(TurfWarMode.TeamType)
				t.expect(entry.TeamCount).toBe(TurfWarMode.TeamCount)
				t.expect(entry.UsesTurf).toBe(true)
				t.expect(TurfWarMode.DisplayName).toBe(entry.DisplayName)
				t.expect(TurfWarMode.Description).toBe(entry.Description)
			end
		end)

		t.it("declares the Turf War rules: 4v4, 3:00 with a final ten, hidden score, no overtime", function()
			t.expect(TurfWarMode.TeamType).toBe("Teams")
			t.expect(TurfWarMode.TeamCount).toBe(2)
			t.expect(TurfWarMode.MinPlayers).toBe(1)
			t.expect(TurfWarMode.MaxPlayers).toBe(8)
			t.expect(TurfWarMode.Duration).toBe(180)
			t.expect(TurfWarMode.FinalPhaseDuration).toBe(10)
			t.expect(TurfWarMode.ScoreLimit).toBeNil()
			t.expect(TurfWarMode.AllowOvertime).toBe(false)
			t.expect(TurfWarMode.HideScoreDuringMatch).toBe(true)
			t.expect(TurfWarMode.UsesTurf).toBe(true)
			t.expect(TurfWarMode.UsesObjectives).toBe(false)
		end)

		t.it("respawns like INKWAVE (5.5 s, 1.6 s protection, 18-stud drop, Super Jump) with loadouts", function()
			t.expect(TurfWarMode.RespawnRules).toEqual({
				Enabled = true,
				Delay = 5.5,
				SpawnProtection = 1.6,
				SuperJumpOnRespawn = true,
			})
			t.expect(TurfWarMode.RespawnRules.Delay).toBe(PlayerConfig.Respawn.Time)
			t.expect(TurfWarMode.RespawnRules.SpawnProtection).toBe(PlayerConfig.Respawn.SpawnProtection)
			t.expect(TurfWarMode.SpawnRules).toEqual({ Strategy = "TeamBase", DropHeight = 18 })
			t.expect(TurfWarMode.SpawnRules.DropHeight).toBe(PlayerConfig.Respawn.DropHeight)
			t.expect(TurfWarMode.WeaponRules).toEqual({ Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true })
		end)

		t.it("registers in a ModeRegistry; MatchSettings may override the 180 s duration", function()
			local registry = ModeRegistry.new()
			registry:Register(TurfWarMode)
			t.expect(registry:Get("TurfWar")).toBe(TurfWarMode)
			local definition, resolved = registry:ResolveSettings({ ModeId = "TurfWar", MapId = "SpecArena" })
			t.expect(definition).toBe(TurfWarMode)
			t.expect(resolved.Duration).toBe(180)
			t.expect(resolved.ScoreLimit).toBeNil()
			t.expect(resolved.SpecialsEnabled).toBe(true)
			local _, custom = registry:ResolveSettings({ ModeId = "TurfWar", MapId = "SpecArena", Duration = 90 })
			t.expect(custom.Duration).toBe(90)
		end)
	end)

	t.describe("while the match runs", function()
		t.it("never ends early, even with a lopsided map or a lobby score limit, and never enters overtime", function()
			local fake = TurfWarFakes.context(TurfWarMode, TurfWarFakes.lobby(), { Settings = { ScoreLimit = 1 } })
			fake:SetCoverage(1000, { [0] = 1, [1] = 999 })
			t.expect(TurfWarMode.CheckEndCondition(fake.Context)).toBeNil()
			t.expect(TurfWarMode.ShouldEnterOvertime(fake.Context)).toBe(false)
		end)

		t.it("keeps no score, reads no turf and says nothing: the count is only judged once frozen", function()
			local roster = TurfWarFakes.lobby()
			local fake = TurfWarFakes.context(TurfWarMode, roster)
			fake:SetCoverage(1000, { [0] = 400, [1] = 350, [2] = 250 })
			local ctx = fake.Context
			TurfWarMode.OnMatchStarted(ctx)
			for _ = 1, 120 do
				TurfWarMode.Update(ctx, 1 / 60)
				t.expect(TurfWarMode.CheckEndCondition(ctx)).toBeNil()
			end
			TurfWarMode.OnPlayerKilled(ctx, {
				VictimId = 2,
				KillerId = 1,
				AssistIds = { 3 },
				SourceKind = "Weapon",
				Position = Vector3.zero,
				ServerTime = 0,
			})
			TurfWarMode.OnPlayerRespawned(ctx, roster[2])
			TurfWarMode.OnPlayerJoined(ctx, TurfWarFakes.combatant(9, 1))
			TurfWarMode.OnPlayerLeft(ctx, roster[8])
			TurfWarMode.OnObjectiveEvent(ctx, { ObjectiveId = "none", Kind = "Ping" })
			t.expect((next(fake.TeamScores))).toBeNil()
			t.expect((next(fake.CombatantScores))).toBeNil()
			t.expect(#fake.Announcements).toBe(0)
			t.expect(#fake.EndRequests).toBe(0)
			t.expect(fake.CoverageReads).toBe(0)
			t.expect(ctx.State.Judge).toBeNil()
		end)

		t.it("creates a fresh state for every match", function()
			local fake = TurfWarFakes.context(TurfWarMode, {})
			local first = TurfWarMode.CreateState(fake.Context)
			local second = TurfWarMode.CreateState(fake.Context)
			t.expect(type(first)).toBe("table")
			t.expect(first == second).toBe(false)
			t.expect(first.Judge).toBeNil()
		end)
	end)
end

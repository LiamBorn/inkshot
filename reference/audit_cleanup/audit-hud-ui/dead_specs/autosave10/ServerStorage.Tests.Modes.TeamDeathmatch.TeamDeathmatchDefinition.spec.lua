--!strict
-- TeamDeathmatchMode: the Mode contract (ModeService's validator and registry), catalog metadata,
-- the declared rules, settings resolution, and callbacks without side effects.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local ModeRegistry = require(ServerScriptService.Server.Services.ModeService.ModeRegistry)
local ModeValidator = require(ServerScriptService.Server.Services.ModeService.ModeValidator)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local TeamDeathmatchMode = require(ServerScriptService.Server.Modes.TeamDeathmatchMode)
local ModeFakes = require(script.Parent.Support.ModeFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.it("passes ModeService's validator and registers under its catalog id", function()
		t.expect(ModeValidator.Collect(TeamDeathmatchMode)).toEqual({})
		local ok, problem = ModeValidator.Validate(TeamDeathmatchMode)
		t.expect(problem).toBeNil()
		t.expect(ok).toBe(true)
		local registry = ModeRegistry.new()
		registry:Register(TeamDeathmatchMode)
		t.expect(registry:Get("TeamDeathmatch")).never.toBeNil()
		local entry = ModeCatalog.Get("TeamDeathmatch")
		t.expect(entry).never.toBeNil()
		t.expect(TeamDeathmatchMode.DisplayName).toBe((entry :: any).DisplayName)
		t.expect(TeamDeathmatchMode.TeamType).toBe((entry :: any).TeamType)
		t.expect(TeamDeathmatchMode.TeamCount).toBe((entry :: any).TeamCount)
	end)

	t.it("matches the QuickTeamDeathmatch playlist's mode id and 4v4 size", function()
		local playlist = QueueConfig.Playlists.QuickTeamDeathmatch
		t.expect(playlist.ModeId).toBe(TeamDeathmatchMode.Id)
		t.expect(playlist.MaxPlayers <= TeamDeathmatchMode.MaxPlayers).toBe(true)
	end)

	t.it("declares the deathmatch rules: 5:00, 30 splats, sudden-death overtime, live scores, 5 s respawns", function()
		t.expect(TeamDeathmatchMode.Duration).toBe(300)
		t.expect(TeamDeathmatchMode.ScoreLimit).toBe(30)
		t.expect(TeamDeathmatchMode.FinalPhaseDuration).toBe(10)
		t.expect(TeamDeathmatchMode.AllowOvertime).toBe(true)
		t.expect(TeamDeathmatchMode.HideScoreDuringMatch).toBe(false)
		t.expect(TeamDeathmatchMode.UsesTurf).toBe(false)
		t.expect(TeamDeathmatchMode.UsesObjectives).toBe(false)
		-- (Chat 31) room for the wave H rotation (8 v 8 bots, teams grow with humans); playlists cap at 4v4
		t.expect(TeamDeathmatchMode.MaxPlayers).toBe(RotationConfig.MaxPlayers)
		t.expect(TeamDeathmatchMode.MaxPlayers >= 2 * RotationConfig.MinTeamSize).toBe(true)
		t.expect(TeamDeathmatchMode.RespawnRules).toEqual({
			Enabled = true,
			Delay = 5, -- (Chat 40) the wave H rotation modes respawn after 5 s
			SpawnProtection = PlayerConfig.Respawn.SpawnProtection,
			SuperJumpOnRespawn = true,
		})
		t.expect(TeamDeathmatchMode.SpawnRules).toEqual({ Strategy = "TeamBase", DropHeight = PlayerConfig.Respawn.DropHeight })
		t.expect(TeamDeathmatchMode.WeaponRules.Mode).toBe("Loadout")
	end)

	t.it("resolves lobby overrides for the splat limit and duration", function()
		local registry = ModeRegistry.new()
		registry:Register(TeamDeathmatchMode)
		local _, defaults = registry:ResolveSettings({ ModeId = "TeamDeathmatch", MapId = "SpecArena" })
		t.expect(defaults.ScoreLimit).toBe(30)
		t.expect(defaults.Duration).toBe(300)
		local _, custom = registry:ResolveSettings({ ModeId = "TeamDeathmatch", MapId = "SpecArena", ScoreLimit = 5, Duration = 90 })
		t.expect(custom.ScoreLimit).toBe(5)
		t.expect(custom.Duration).toBe(90)
	end)

	t.it("has no side effects outside splats: start, joins, leaves, respawns, objectives and updates do nothing", function()
		local fake = ModeFakes.context(TeamDeathmatchMode, ModeFakes.teams(2))
		local ctx = fake.Context
		TeamDeathmatchMode.OnMatchStarted(ctx)
		TeamDeathmatchMode.OnPlayerJoined(ctx, ModeFakes.combatant(9, 1))
		TeamDeathmatchMode.OnPlayerLeft(ctx, fake.Roster[2])
		TeamDeathmatchMode.OnPlayerRespawned(ctx, fake.Roster[1])
		TeamDeathmatchMode.OnObjectiveEvent(ctx, { ObjectiveId = "Flag1", Kind = "FlagCaptured", TeamId = 1, CombatantId = 1 })
		TeamDeathmatchMode.Update(ctx, 0.1)
		t.expect(fake.TeamScores).toEqual({})
		t.expect(fake.CombatantScores).toEqual({})
		t.expect(fake.Announcements).toEqual({})
		t.expect(fake.EndRequests).toEqual({})
		t.expect(fake.RespawnToggles).toEqual({})
		t.expect(TeamDeathmatchMode.CheckEndCondition(ctx)).toBeNil()
	end)
end

--!strict
--[[
	AudioFX/Integration/FeedbackLive — drives the REAL gameplay events that the client's
	FXController / AudioController react to (playtest, Server datamodel, through the DevBridge):

		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "AudioFX/Integration" })

	  1. paint: PaintService:Paint splats next to the player (floor small, wall, big) -> impact FX +
	     SplatSmall / InkHitWall / SplatBig on the client;
	  2. a hostile bot placed in front of the player: a hit while it is spawn protected (CombatFeedback
	     Blocked -> immune tick), two hits (hit marker + sparks + body sound), a heavy hit on the player
	     (DamageTaken -> hurt + camera shake), then DamageService:Kill(bot, "Weapon", player)
	     (CombatantEliminated -> kill confirm + edge flash + death burst in the player's ink);
	  3. a hostile bot shooting at the player through WeaponService:SubmitFire (ShotFired -> positional
	     shot sounds, projectile impacts -> paint records -> splats, hits on the player);
	  4. the player splatted (DamageService:Kill) and respawned by RespawnService (splatted stinger +
	     music duck, death-screen 3-2-1 ticks, respawn pop + chime);
	  5. a short Turf War match on SpecArena through MatchService (Ready / GO / final count / time's up
	     callouts, battle then final music, judge drumroll / reveal / jingle).
	Each part can run alone with a Filter on its name ("FeedbackLive > Audio / FX live drive > paints",
	"hostile bot shoots", "a kill with a hostile bot", "respawns it", "Turf War match").

	The client side is read afterwards from PlayerScripts.Client.Controllers.{AudioController,
	FXController}.DevBridge ("Trace", "Stats"); see Documentation/handoffs/19-audio-fx.md. Skipped outside
	a running server; leaves no bot, restores health, respawn and phase settings.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Damage.Support.Live)

local Services = ServerScriptService.Server.Services
local PROTECTED = CharacterState.Modifier.SpawnProtected
local MATCH_PHASES = { Loading = 0.5, Intro = 2.5, Ended = 2.6, Results = 7, Resetting = 0.5 }
local MATCH_DURATION = 14
local IDLE: { [string]: boolean } = { Waiting = true, Lobby = true }

return function(t: TestKit.Context)
	if not Live.isLive() then
		t.skip("live audio / FX drive (needs a running playtest)", function() end)
		return
	end

	local CharacterService = (require :: any)(Services.CharacterService)
	local DamageService = (require :: any)(Services.DamageService)
	local MatchService = (require :: any)(Services.MatchService)
	local MovementValidationService = (require :: any)(Services.MovementValidationService)
	local PaintService = (require :: any)(Services.PaintService)
	local RespawnService = (require :: any)(Services.RespawnService)
	local TeamService = (require :: any)(Services.TeamService)

	local function human(): any
		local player = Players:GetPlayers()[1]
		local combatant = if player then CharacterService:GetCombatantByPlayer(player) else nil
		if combatant == nil then
			error("the playtest has no player combatant", 0)
		end
		return combatant
	end

	local function waitAlive(id: number): boolean
		return Live.waitFor(function()
			return DamageService:IsAlive(id) and CharacterService:GetRootPart(id) ~= nil and not RespawnService:IsSpawning(id)
		end)
	end

	--[[
		Chat 06B (integrator request, flake fix): tests that place things relative to the Studio player
		wait until it is really settled — alive, not spawning, standing on the ground in the server's
		own sample for a moment (right after Play it is still dropping in from the spawn, and
		RespawnService's boot respawn can replace its first character), with no match cycle running
		(a match reset respawns every combatant and resets teams).
	]]
	local function waitSettled(id: number): boolean
		local groundedSince: number? = nil
		return Live.waitFor(function()
			local phase = MatchService:GetPhase()
			local ready = DamageService:IsAlive(id)
				and CharacterService:GetRootPart(id) ~= nil
				and not RespawnService:IsSpawning(id)
				and (phase == nil or IDLE[phase] == true)
				and MovementValidationService:GetGroundSample(id).Grounded == true
			if not ready then
				groundedSince = nil
				return false
			end
			groundedSince = groundedSince or os.clock()
			return os.clock() - (groundedSince :: number) >= 0.5
		end, 20)
	end

	-- The player's feet and a horizontal "forward" (its root's look vector).
	local function feetAndForward(id: number): (Vector3, Vector3)
		local root = CharacterService:GetRootPart(id) :: BasePart
		local look = root.CFrame.LookVector
		local forward = Vector3.new(look.X, 0, look.Z)
		forward = if forward.Magnitude > 1e-3 then forward.Unit else Vector3.new(0, 0, -1)
		return root.Position - Vector3.new(0, CharacterRig.GetFeetOffset(), 0), forward
	end

	t.describe("Audio / FX live drive", function()
		t.it("paints splats next to the player through the live PaintService", function()
			local me = human()
			t.expect(waitSettled(me.Id)).toBe(true)
			local feet, forward = feetAndForward(me.Id)
			local owner = TeamService:GetPaintOwnerId(me.Id)
			local source = { OwnerId = owner, CombatantId = me.Id, Kind = "Weapon" }
			local right = forward:Cross(Vector3.yAxis)
			local painted = 0
			for i, radius in { 3, 3.4, 7 } do
				local position = feet + forward * (8 + i * 3) + right * ((i - 2) * 4)
				local result = PaintService:Paint(source, { Position = position, Radius = radius, Normal = Vector3.yAxis, Direction = forward, Stretch = 0.7 })
				if result.Record ~= nil then
					painted += 1
				end
				task.wait(0.25)
			end
			t.expect(painted).toBeGreaterThan(0)
			-- a strip of the player's ink straight ahead (the client can swim along it)
			for step = 0, 8 do
				PaintService:Paint(source, { Position = feet + forward * (4 + step * 4), Radius = 3.5, Normal = Vector3.yAxis })
			end
			task.wait(0.5)
		end)

		t.it("an immune hit, two hits, a heavy hit on the player and a kill with a hostile bot", function()
			local me = human()
			t.expect(waitSettled(me.Id)).toBe(true)
			local previousEnabled = RespawnService:IsEnabled()
			local previousDelay = RespawnService:GetDelay()
			RespawnService:SetEnabled(true)
			RespawnService:SetDelay(30) -- no respawn during the test; the bot is removed at the end
			local bot = CharacterService:RegisterBot("AudioFxBot")
			local ok, err = pcall(function()
				local enemyTeam = if TeamService:GetTeam(me.Id) == 1 then 2 else 1
				if TeamService:GetTeam(bot.Id) ~= enemyTeam then
					TeamService:SetTeam(bot.Id, enemyTeam)
				end
				assert(waitAlive(bot.Id), "the bot did not spawn")
				-- In front of the player, anchored (server-owned rig) with a validation grace.
				local feet, forward = feetAndForward(me.Id)
				MovementValidationService:GrantGrace(bot.Id, 10)
				local root = CharacterService:GetRootPart(bot.Id) :: BasePart
				root.Anchored = true
				root.AssemblyLinearVelocity = Vector3.zero
				local spot = feet + forward * 14 + Vector3.new(0, CharacterRig.GetFeetOffset(), 0)
				local model = CharacterService:GetCharacter(bot.Id) :: Model
				model:PivotTo(CFrame.lookAt(spot, spot - forward))
				task.wait(0.3)

				local hit = {
					VictimId = bot.Id,
					AttackerId = me.Id,
					Amount = 36,
					SourceKind = "Weapon",
					WeaponId = "InkAK",
					SourcePosition = feet,
				}
				if CharacterService:HasModifier(bot.Id, PROTECTED) then
					assert(DamageService:ApplyDamage(hit).Blocked, "a hit on a protected bot must be blocked")
				end
				assert(Live.waitFor(function()
					return not CharacterService:HasModifier(bot.Id, PROTECTED)
				end, PlayerConfig.Respawn.SpawnProtection + 1), "the bot stayed protected")
				-- Each hit lands on a full-health, hostile, unprotected bot (standing in the player's ink
				-- strip, or a team rebalance, must not change what is measured); a miss says why.
				local botModel = model
				local function landHit(label: string)
					if TeamService:GetTeam(bot.Id) ~= enemyTeam then
						TeamService:SetTeam(bot.Id, enemyTeam)
					end
					DamageService:ResetHealth(bot.Id)
					local result = DamageService:ApplyDamage(hit)
					assert(
						result.Applied == 36,
						string.format(
							"%s: applied %s, blocked %s, victim health %s, alive %s, protected %s, teams %s/%s, same character %s",
							label,
							tostring(result.Applied),
							tostring(result.Blocked),
							tostring(result.VictimHealth),
							tostring(DamageService:IsAlive(bot.Id)),
							tostring(CharacterService:HasModifier(bot.Id, PROTECTED)),
							tostring(TeamService:GetTeam(me.Id)),
							tostring(TeamService:GetTeam(bot.Id)),
							tostring(CharacterService:GetCharacter(bot.Id) == botModel)
						)
					)
				end
				landHit("first hit")
				task.wait(0.3)
				landHit("second hit")
				task.wait(0.4)

				-- A heavy hit on the player (DamageTaken) once it is not protected.
				Live.waitFor(function()
					return not CharacterService:HasModifier(me.Id, PROTECTED)
				end, PlayerConfig.Respawn.SpawnProtection + 1)
				local taken = DamageService:ApplyDamage({
					VictimId = me.Id,
					AttackerId = bot.Id,
					Amount = 45,
					SourceKind = "Weapon",
					WeaponId = "InkAK",
					SourcePosition = spot,
				})
				assert(taken.Applied == 45, "heavy hit on the player")
				task.wait(0.4)

				DamageService:Kill(bot.Id, "Weapon", me.Id)
				assert(not DamageService:IsAlive(bot.Id), "the bot died")
				task.wait(1)
			end)
			CharacterService:UnregisterBot(bot.Id)
			DamageService:ResetHealth(me.Id)
			RespawnService:SetDelay(previousDelay)
			RespawnService:SetEnabled(previousEnabled)
			if not ok then
				error(err, 0)
			end
		end)

		t.it("a hostile bot shoots at the player through WeaponService (ShotFired, impacts, hits)", function()
			local me = human()
			t.expect(waitSettled(me.Id)).toBe(true)
			local WeaponService = (require :: any)(Services.WeaponService)
			local previousEnabled = RespawnService:IsEnabled()
			local previousDelay = RespawnService:GetDelay()
			RespawnService:SetEnabled(true)
			RespawnService:SetDelay(30)
			local bot = CharacterService:RegisterBot("AudioFxShooter")
			local accepted = 0
			local ok, err = pcall(function()
				local enemyTeam = if TeamService:GetTeam(me.Id) == 1 then 2 else 1
				if TeamService:GetTeam(bot.Id) ~= enemyTeam then
					TeamService:SetTeam(bot.Id, enemyTeam)
				end
				assert(waitAlive(bot.Id), "the bot did not spawn")
				local feet, forward = feetAndForward(me.Id)
				MovementValidationService:GrantGrace(bot.Id, 10)
				local root = CharacterService:GetRootPart(bot.Id) :: BasePart
				root.Anchored = true
				root.AssemblyLinearVelocity = Vector3.zero
				local spot = feet + forward * 22 + Vector3.new(0, CharacterRig.GetFeetOffset(), 0)
				local model = CharacterService:GetCharacter(bot.Id) :: Model
				model:PivotTo(CFrame.lookAt(spot, spot - forward))
				task.wait(0.3)
				local loadout = WeaponService:GetLoadout(bot.Id)
				assert(loadout ~= nil, "the bot has no loadout")
				-- two shots at the player (hits, never a splat: 2 x 36 < 100), the rest at the floor between
				local chest = feet + Vector3.new(0, 2.5, 0)
				for seq = 1, 8 do
					local target = if seq <= 2 then chest else feet + forward * (5 + seq)
					local direction = (target - spot).Unit
					local origin = WeaponService:GetMuzzlePosition(bot.Id, direction) or spot
					local fired = WeaponService:SubmitFire(bot.Id, {
						Seq = seq,
						WeaponId = loadout.WeaponId,
						Origin = origin,
						Direction = (target - origin).Unit,
						ClientTime = workspace:GetServerTimeNow(),
					})
					if fired then
						accepted += 1
					end
					task.wait(0.15)
				end
				task.wait(1)
			end)
			CharacterService:UnregisterBot(bot.Id)
			DamageService:ResetHealth(me.Id)
			RespawnService:SetDelay(previousDelay)
			RespawnService:SetEnabled(previousEnabled)
			if not DamageService:IsAlive(me.Id) and not RespawnService:IsSpawning(me.Id) then
				RespawnService:SpawnNow(me.Id) -- never leave the player waiting on the long test delay
			end
			if not ok then
				error(err, 0)
			end
			t.expect(accepted).toBeGreaterThan(0)
		end)

		t.it("splats the player and respawns it (splatted stinger + duck, death-screen ticks, respawn pop)", function()
			local me = human()
			t.expect(waitAlive(me.Id)).toBe(true)
			local previousEnabled = RespawnService:IsEnabled()
			local previousDelay = RespawnService:GetDelay()
			RespawnService:SetEnabled(true)
			RespawnService:SetDelay(3.6) -- long enough for the 3-2-1 death-screen ticks
			local ok, err = pcall(function()
				DamageService:Kill(me.Id, "Environment", nil)
				assert(not DamageService:IsAlive(me.Id), "the player died")
				assert(Live.waitFor(function()
					return DamageService:IsAlive(me.Id) and not RespawnService:IsSpawning(me.Id)
				end, 12), "the player respawned")
				task.wait(1.2)
			end)
			RespawnService:SetDelay(previousDelay)
			RespawnService:SetEnabled(previousEnabled)
			if not ok then
				error(err, 0)
			end
		end)

		t.it("runs a short Turf War match on SpecArena (callouts, music, results stingers)", function()
			t.expect(IDLE[MatchService:GetPhase()] == true).toBe(true)
			local me = human()
			MatchService:SetPhaseDurations(MATCH_PHASES)
			local seen: { [string]: boolean } = {}
			local ok, err = pcall(function()
				-- NoRewards: the Studio player takes part; test matches never grant XP (Chat 09B).
				MatchService:StartMatch({ ModeId = "TurfWar", MapId = "SpecArena", Duration = MATCH_DURATION, NoRewards = true })
				local painted = false
				local deadline = os.clock() + 60
				while os.clock() < deadline do
					local phase = MatchService:GetPhase()
					seen[phase] = true
					if phase == "Playing" and not painted and DamageService:IsAlive(me.Id) then
						-- some turf for the player's team so the judge has a winner
						painted = true
						local feet, forward = feetAndForward(me.Id)
						local source = { OwnerId = TeamService:GetPaintOwnerId(me.Id), CombatantId = me.Id, Kind = "Weapon" }
						for i = 1, 4 do
							PaintService:Paint(source, { Position = feet + forward * (4 + i * 4), Radius = 6, Normal = Vector3.yAxis })
						end
					end
					if seen.Results and IDLE[phase] then
						return true
					end
					task.wait(0.1)
				end
				error("the match did not return to the lobby in time")
				return false
			end)
			MatchService:SetPhaseDurations(nil)
			if not ok then
				pcall(function()
					MatchService:EndMatch("AudioFX live test failed")
				end)
				error(err, 0)
			end
			for _, phase in { "Intro", "Playing", "FinalPhase", "Ended", "Results" } do
				t.expect(seen[phase]).toBe(true)
			end
		end)
	end)
end

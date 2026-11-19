--!strict
-- Cue mapping: server messages and world events -> sound cues / effects (AudioCues, MusicDirector,
-- FeedbackMap) and the integrity of the sound catalogue (every cue has a recorded, public sample).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local AudioCues = require(Controllers.AudioController.AudioCues)
local FeedbackMap = require(Controllers.FXController.FeedbackMap)
local MusicDirector = require(Controllers.AudioController.MusicDirector)
local ResultsTimeline = require(Controllers.UIController.MatchHud.Models.ResultsTimeline)

local STATE = CharacterState.Id

-- Every cue name the controllers and recipes can play (keep in sync with the code).
local USED_CUES = {
	-- AudioController (AudioCues / MusicDirector) and (Chat 43) the HUD's round end (ResultsTimeline)
	"Ready", "GoHorn", "OneMinute", "FinalCount", "Overtime", "TimesUp", "HitMarker", "HitImmune", "Hurt",
	"SplattedSelf", "SplatEnemy", "AllySplatted", "CountdownTick", "JudgeDrumroll", "JudgeReveal", "Victory",
	"Defeat", "DrawJingle", "XpTick", "LevelUp", "MusicBattle", "MusicFinal", "MusicLobby",
	-- (match end build, 2026-10-09) the round-end show (ResultsTimeline.showCues)
	"MvpReveal", "LineupPop",
	-- FXController
	"SplatSmall", "SplatBig", "InkHitWall", "InkHitBody", "SquidIn", "SquidOut", "SwimSplash", "Jump", "Land",
	"StepDry", "StepInk", "StepEnemy", "SwimLoop", "ClimbLoop", "EnemyInkSizzle", "SpecialReady", "Respawn",
	"LowInk", "RefillFull", "ShootShooter", "ShootDualies", "ShootSplatling", "ShootBlaster", "BlasterPump",
	"ShootCharger", "RollerFlick", "SloshThrow", "BombThrow", "SpecialActivate", "SpecialSlam", "StormThunder",
	"StormRain", "SuperJump", "SuperJumpLand", "FlagTaken", "FlagDropped", "FlagReturned", "FlagCaptured",
}

return function(t: TestKit.Context)
	t.describe("AudioCues (interface / match audio)", function()
		t.it("maps every MatchService callout id", function()
			t.expect((AudioCues.callout("Ready", nil) :: any).Cue).toBe("Ready")
			t.expect((AudioCues.callout("Go", nil) :: any).Cue).toBe("GoHorn")
			t.expect((AudioCues.callout("OneMinuteLeft", nil) :: any).Cue).toBe("OneMinute")
			t.expect((AudioCues.callout("Overtime", nil) :: any).Cue).toBe("Overtime")
			t.expect((AudioCues.callout("TimesUp", nil) :: any).Cue).toBe("TimesUp")
			t.expect((AudioCues.callout("Finish", nil) :: any).Cue).toBe("TimesUp")
			t.expect(AudioCues.callout("Banner", nil)).toBeNil()
			t.expect(AudioCues.callout(42, nil)).toBeNil()
		end)

		t.it("final countdown ticks, a touch higher for the hot 3-2-1", function()
			local ten = AudioCues.callout("Countdown", 10) :: any
			local two = AudioCues.callout("Countdown", 2) :: any
			t.expect(ten.Cue).toBe("FinalCount")
			t.expect(ten.Pitch).toBe(1)
			t.expect(two.Pitch).toBeGreaterThan(1)
		end)

		t.it("mode banners (Chat 15): flag events, rounds, final weapon", function()
			t.expect((AudioCues.banner("FlagTaken") :: any).Cue).toBe("FlagTaken")
			t.expect((AudioCues.banner("FlagCaptured") :: any).Cue).toBe("FlagCaptured")
			t.expect((AudioCues.banner("RoundStart") :: any).Cue).toBe("GoHorn")
			t.expect((AudioCues.banner("RoundOver") :: any).Cue).toBe("TimesUp")
			t.expect(AudioCues.banner("Toast")).toBeNil()
			t.expect(AudioCues.banner(nil)).toBeNil()
		end)

		t.it("hit marker tick, or the immune tick for Blocked (GAMEPLAY Q8)", function()
			local hit = AudioCues.combatFeedback({ VictimId = 2, Amount = 36, Killed = false, Blocked = false }) :: any
			t.expect(hit.Cue).toBe("HitMarker")
			t.expect(hit.Volume).toBe(0.6)
			local immune = AudioCues.combatFeedback({ VictimId = 2, Amount = 0, Killed = false, Blocked = true }) :: any
			t.expect(immune.Cue).toBe("HitImmune")
			t.expect(AudioCues.combatFeedback({ Amount = 0, Blocked = false })).toBeNil()
			t.expect(AudioCues.combatFeedback("junk")).toBeNil()
		end)

		t.it("the hit marker and immune cues are rate limited to 0.06 s, hurt to 0.25 s", function()
			local cues = AudioConfig.Cues :: { [string]: any }
			t.expect(cues.HitMarker.MinGap).toBe(0.06)
			t.expect(cues.HitImmune.MinGap).toBe(0.06)
			t.expect(cues.Hurt.MinGap).toBe(0.25)
			t.expect(cues.HitMarker.Bus).toBe("UI")
		end)

		t.it("hurt for damage taken", function()
			t.expect((AudioCues.damageTaken({ Amount = 20, SourceKind = "Weapon" }) :: any).Cue).toBe("Hurt")
			t.expect(AudioCues.damageTaken({ Amount = 0 })).toBeNil()
		end)

		t.it("eliminations: splatted (with duck), kill confirm, ally down, nothing for others", function()
			local me, mate, foe = 1, 2, 3
			local splatted = AudioCues.elimination({ VictimId = me, KillerId = foe }, me, 1, 1) :: any
			t.expect(splatted.Cue).toBe("SplattedSelf")
			t.expect(splatted.Duck).toBe(true)
			local kill = AudioCues.elimination({ VictimId = foe, KillerId = me }, me, 1, 2) :: any
			t.expect(kill.Cue).toBe("SplatEnemy")
			t.expect(kill.Duck).toBe(false)
			local ally = AudioCues.elimination({ VictimId = mate, KillerId = foe }, me, 1, 1) :: any
			t.expect(ally.Cue).toBe("AllySplatted")
			t.expect(AudioCues.elimination({ VictimId = foe, KillerId = mate }, me, 1, 2)).toBeNil()
			-- free-for-all (team 0): nobody is an ally
			t.expect(AudioCues.elimination({ VictimId = mate, KillerId = foe }, me, 0, 0)).toBeNil()
			t.expect(AudioCues.elimination({ VictimId = me }, nil, 1, 1)).toBeNil()
		end)

		t.it("death screen ticks at 3, 2 and 1 s before the respawn, only those still ahead", function()
			local delays = AudioCues.respawnTickDelays(105.5, 100)
			t.expect(#delays).toBe(3)
			t.expect(delays[1]).toBeCloseTo(2.5, 1e-9)
			t.expect(delays[3]).toBeCloseTo(4.5, 1e-9)
			t.expect(#AudioCues.respawnTickDelays(101.5, 100)).toBe(1)
			t.expect(#AudioCues.respawnTickDelays(nil, 100)).toBe(0)
		end)
	end)

	t.describe("MusicDirector", function()
		t.it("music only while playing: battle track, final track in the last minute / final phase / overtime", function()
			t.expect(MusicDirector.track("Waiting", false, false)).toBeNil()
			t.expect(MusicDirector.track("Lobby", false, false)).toBeNil()
			t.expect(MusicDirector.track("Intro", false, false)).toBeNil()
			t.expect(MusicDirector.track("Playing", false, false)).toBe("MusicBattle")
			t.expect(MusicDirector.track("Playing", true, false)).toBe("MusicFinal")
			t.expect(MusicDirector.track("Playing", false, true)).toBe("MusicFinal")
			t.expect(MusicDirector.track("FinalPhase", false, false)).toBe("MusicFinal")
			t.expect(MusicDirector.track("Ended", true, false)).toBeNil()
			t.expect(MusicDirector.track("Results", false, false)).toBeNil()
		end)

		t.it("the wave H lobby has its own calm track whatever the round does (Chat 39)", function()
			local lobby = MusicDirector.LobbyTrack
			t.expect(lobby).toBe("MusicLobby")
			for _, phase in { "Loading", "Intro", "Playing", "FinalPhase", "Resetting", "Waiting", "Lobby" } do
				t.expect(MusicDirector.trackFor(phase, false, false, true)).toBe(lobby)
				t.expect(MusicDirector.trackFor(phase, true, true, true)).toBe(lobby) -- never the final track
			end
			-- the round's end stays silent for everyone (the results stingers)
			t.expect(MusicDirector.trackFor("Ended", false, false, true)).toBeNil()
			t.expect(MusicDirector.trackFor("Results", false, false, true)).toBeNil()
			-- deployed (or the classic flow): the round's music, unchanged
			t.expect(MusicDirector.trackFor("Playing", false, false, false)).toBe("MusicBattle")
			t.expect(MusicDirector.trackFor("Playing", true, false, false)).toBe("MusicFinal")
			t.expect(MusicDirector.trackFor("Intro", false, false, false)).toBeNil()
			local cue = (AudioConfig.Cues :: { [string]: any })[lobby]
			t.expect(cue.Bus).toBe("Music")
			t.expect(cue.Loop).toBe(true)
			t.expect(cue.Gain < (AudioConfig.Cues :: { [string]: any }).MusicBattle.Gain).toBe(true) -- calmer
		end)

		local function results(kind: string, teamId: number?, winnerCombatant: number?, turf: boolean): any
			return {
				Winner = { Kind = kind, TeamId = teamId, CombatantId = winnerCombatant, Reason = "Test" },
				Teams = {
					{ TeamId = 1, Score = 1, TurfFraction = if turf then 0.5 else nil },
					{ TeamId = 2, Score = 0 },
				},
				Combatants = { { CombatantId = 7, TeamId = 1 }, { CombatantId = 8, TeamId = 2 } },
			}
		end

		t.it("outcome from the local combatant's results entry", function()
			t.expect(MusicDirector.outcome(results("Team", 1, nil, true), nil, 7)).toBe("Win")
			t.expect(MusicDirector.outcome(results("Team", 1, nil, true), nil, 8)).toBe("Lose")
			t.expect(MusicDirector.outcome(results("Draw", nil, nil, true), nil, 7)).toBe("Draw")
			t.expect(MusicDirector.outcome(results("Combatant", nil, 8, false), nil, 8)).toBe("Win")
			t.expect(MusicDirector.outcome(results("Team", 1, nil, true), 1, 99)).toBe("None") -- spectator
		end)

		-- (Chat 43) The results stingers left AudioController: the HUD's round end plays them from its frames
		-- (Hud/ResultsTimeline.spec has the beats); here: they exist and the reveal sits on the drums' end.
		t.it("the round end's cues exist and the reveal hit lands on the end of the drumroll sample", function()
			for _, cue in ResultsTimeline.cues({
				ScoreA = 50,
				ScoreB = 119,
				Winner = "B",
				Outcome = "Loss",
				Rows = 5,
				Xp = 340,
				LeveledUp = true,
				Participant = true,
			}) do
				t.expect((AudioConfig.Cues :: { [string]: any })[cue.Cue] ~= nil).toBe(true)
			end
			local spec = (AudioConfig.Cues :: { [string]: any }).JudgeDrumroll
			local roll = (AudioConfig.Samples :: { [string]: any })[spec.Sample]
			local beats = ResultsTimeline.Beats
			t.expect(beats.Reveal).toBeCloseTo(beats.Drumroll + roll.Length / (spec.Pitch or 1) - beats.RevealOverlap, 1e-9)
			t.expect((AudioConfig :: any).Results).toBeNil() -- no second timing table to drift from the HUD's
		end)
	end)

	t.describe("FeedbackMap (world events)", function()
		t.it("paint records: nothing for trail drips or roller bands, small / wall / big splats", function()
			t.expect(FeedbackMap.splat(0.5, Vector3.yAxis, 0.7, "Round")).toBeNil()
			local small = FeedbackMap.splat(3.4, Vector3.yAxis, 0.7, "Round") :: any -- a InkAK impact
			t.expect(small.Cue).toBe("SplatSmall")
			t.expect(small.Recipe).toBe("PaintImpact")
			t.expect(FeedbackMap.splat(2.2, Vector3.yAxis, 0.7, "Round")).never.toBeNil() -- stretched = an impact
			t.expect(FeedbackMap.splat(1.76, Vector3.yAxis, 0, "Round")).toBeNil() -- a trail drip
			t.expect(FeedbackMap.splat(2.4, Vector3.yAxis, nil, nil)).toBeNil()
			t.expect(FeedbackMap.splat(3, Vector3.yAxis, 0, "Round")).never.toBeNil() -- round but impact-sized
			t.expect(FeedbackMap.splat(2.48, Vector3.yAxis, 0, "Stripe")).toBeNil() -- roller band
			local wall = FeedbackMap.splat(3.4, Vector3.xAxis, 0.7, "Round") :: any
			t.expect(wall.Cue).toBe("InkHitWall")
			local big = FeedbackMap.splat(6.8, Vector3.yAxis) :: any
			t.expect(big.Cue).toBe("SplatBig")
			t.expect(big.Recipe).toBe("PaintImpactBig")
			t.expect(FeedbackMap.splat(0 / 0, nil)).toBeNil()
		end)

		t.it("body hits: louder with damage, lower pitch for heavy hits (INKWAVE weapons.js)", function()
			local lightVolume, lightPitch = FeedbackMap.bodyHit(36)
			local heavyVolume, heavyPitch = FeedbackMap.bodyHit(125)
			t.expect(lightVolume).toBeCloseTo(0.4 + 36 / 260, 1e-9)
			t.expect(lightPitch).toBe(1.05)
			t.expect(heavyVolume).toBeCloseTo(0.85, 1e-9)
			t.expect(heavyPitch).toBe(0.8)
		end)

		t.it("record HP drops: hits splash, enemy-ink damage ticks do not", function()
			t.expect(FeedbackMap.isHitDrop(36, STATE.KidGround)).toBe(true)
			t.expect(FeedbackMap.isHitDrop(2, STATE.KidGround)).toBe(false) -- 20 HP/s published every 0.1 s
			t.expect(FeedbackMap.isHitDrop(8, STATE.KidEnemyInk)).toBe(false)
			t.expect(FeedbackMap.isHitDrop(8, STATE.SquidEnemyInk)).toBe(false)
			t.expect(FeedbackMap.isHitDrop(36, STATE.SquidEnemyInk)).toBe(true)
			t.expect(FeedbackMap.isHitDrop(0 / 0, STATE.KidGround)).toBe(false)
		end)

		t.it("camera shake only for heavy hits, capped (INKWAVE main.js:427)", function()
			t.expect(FeedbackMap.hurtShake(36)).toBe(0)
			t.expect(FeedbackMap.hurtShake(40)).toBeCloseTo(10 / 220, 1e-9)
			t.expect(FeedbackMap.hurtShake(180)).toBe(0.4)
		end)

		t.it("form cues, landings and footsteps", function()
			t.expect(FeedbackMap.formCue("Squid")).toBe("SquidIn")
			t.expect(FeedbackMap.formCue("Kid")).toBe("SquidOut")
			t.expect(FeedbackMap.landing(10)).toBeNil() -- 2.5 m/s
			t.expect(FeedbackMap.landing(28)).toBeCloseTo(0.5, 1e-9) -- 7 m/s
			t.expect(FeedbackMap.landing(400)).toBe(0.9)
			t.expect(FeedbackMap.footstepCue("Friendly")).toBe("StepInk")
			t.expect(FeedbackMap.footstepCue("Hostile")).toBe("StepEnemy")
			t.expect(FeedbackMap.footstepCue(nil)).toBe("StepDry")
			t.expect(FeedbackMap.footstepVolume(true, 24)).toBeCloseTo(0.7, 1e-9)
			t.expect(FeedbackMap.footstepVolume(false, 0)).toBeCloseTo(0.45 * 0.45, 1e-9)
		end)

		t.it("two footsteps per gait cycle, none below the walking speed", function()
			local phase, steps = 0, 0
			for _ = 1, 60 do
				local stepped
				phase, stepped = FeedbackMap.advanceSteps(phase, 26, 1 / 60, 8)
				if stepped then
					steps += 1
				end
			end
			t.expect(steps).toBe(6) -- 26 studs in a second over 8-stud cycles = 3.25 cycles
			local _, slow = FeedbackMap.advanceSteps(0.49, 1, 1, 8)
			t.expect(slow).toBe(false)
		end)

		t.it("remote shot sounds per archetype (WeaponConfig first, then the launch weapons)", function()
			t.expect(FeedbackMap.archetypeOf("GyreSplatling", nil)).toBe("Splatling")
			t.expect(FeedbackMap.archetypeOf("InkAK", { Weapons = { InkAK = { Archetype = "Charger" } } })).toBe("Charger")
			t.expect(FeedbackMap.archetypeOf(12, nil)).toBeNil()
			t.expect(FeedbackMap.shotCues("Shooter", nil, nil, nil)[1].Cue).toBe("ShootShooter")
			local blaster = FeedbackMap.shotCues("Blaster", nil, nil, nil)
			t.expect(#blaster).toBe(2)
			t.expect(blaster[2].Cue).toBe("BlasterPump")
			t.expect(blaster[2].Delay).toBe(0.27)
			t.expect(FeedbackMap.shotCues("Charger", nil, 1, nil)[1].Pitch).toBeCloseTo(0.92, 1e-9)
			t.expect(#FeedbackMap.shotCues("Roller", "Roll", nil, nil)).toBe(0)
			t.expect(FeedbackMap.shotCues("Roller", "Flick", nil, nil)[1].Cue).toBe("RollerFlick")
			t.expect(FeedbackMap.shotCues("Roller", "FlickVertical", nil, nil)[1].Cue).toBe("RollerFlick")
			-- charger laser telegraphs (Chat 12) are not shots
			for _, variant in { "ChargeBegin", "ChargeHold", "ChargeEnd" } do
				t.expect(FeedbackMap.isChargeTelegraph(variant)).toBe(true)
				t.expect(#FeedbackMap.shotCues("Charger", variant, 0.5, nil)).toBe(0)
			end
			t.expect(FeedbackMap.isChargeTelegraph(nil)).toBe(false)
			t.expect(#FeedbackMap.shotCues("Charger", nil, 1, nil)).toBe(1)
			local left = FeedbackMap.shotCues("Dualies", nil, nil, 2)[1].Pitch
			local right = FeedbackMap.shotCues("Dualies", nil, nil, 3)[1].Pitch
			t.expect(left).never.toBe(right)
			t.expect(FeedbackMap.shotCues(nil, nil, nil, nil)[1].Cue).toBe("ShootShooter")
		end)

		t.it("death burst colour: killer's ink, else the hostile ink, else the victim's", function()
			local killer, hostile, victim = Color3.new(1, 0, 0), Color3.new(0, 1, 0), Color3.new(0, 0, 1)
			t.expect(FeedbackMap.deathColor(killer, hostile, victim)).toBe(killer)
			t.expect(FeedbackMap.deathColor(nil, hostile, victim)).toBe(hostile)
			t.expect(FeedbackMap.deathColor(nil, nil, victim)).toBe(victim)
			t.expect(FeedbackMap.hostileOwner(1)).toBe(2)
			t.expect(FeedbackMap.hostileOwner(2)).toBe(1)
			t.expect(FeedbackMap.hostileOwner(0)).toBeNil()
		end)

		t.it("local loops: swim with speed, climb on walls, sizzle on enemy ink, silence when dead", function()
			local fast = FeedbackMap.loopTargets(STATE.SquidSwimming, Vector3.new(47.2, 0, 0), true)
			t.expect(fast.Swim.Volume).toBeCloseTo(0.6, 1e-9)
			t.expect(fast.Climb.Volume).toBe(0)
			local still = FeedbackMap.loopTargets(STATE.SquidSwimming, Vector3.zero, true)
			t.expect(still.Swim.Volume).toBe(0)
			t.expect(fast.Swim.Pitch).toBeGreaterThan(still.Swim.Pitch)
			t.expect(FeedbackMap.loopTargets(STATE.SquidWallSwimming, Vector3.new(0, 20, 0), true).Climb.Volume).toBe(0.5)
			t.expect(FeedbackMap.loopTargets(STATE.KidEnemyInk, Vector3.zero, true).Sizzle.Volume).toBe(0.45)
			t.expect(FeedbackMap.loopTargets(STATE.SquidEnemyInk, Vector3.zero, true).Sizzle.Volume).toBe(0.45)
			local dead = FeedbackMap.loopTargets(STATE.SquidSwimming, Vector3.new(40, 0, 0), false)
			t.expect(dead.Swim.Volume + dead.Climb.Volume + dead.Sizzle.Volume).toBe(0)
		end)
	end)

	t.describe("catalogue", function()
		t.it("every cue the code plays exists and every recipe sound is a cue", function()
			local cues = AudioConfig.Cues :: { [string]: any }
			for _, name in USED_CUES do
				if cues[name] == nil then
					t.fail("missing cue " .. name)
				end
			end
			for name, recipe in FXConfig.Recipes :: { [string]: any } do
				if recipe.Sound ~= nil and cues[recipe.Sound] == nil then
					t.fail(string.format("recipe %s plays unknown cue %s", name, recipe.Sound))
				end
			end
		end)

		t.it("every cue has a sample with a public id, its asset name and creator", function()
			local samples = AudioConfig.Samples :: { [string]: any }
			for name, cue in AudioConfig.Cues :: { [string]: any } do
				local sample = samples[cue.Sample]
				if sample == nil then
					t.fail(string.format("cue %s: unknown sample %s", name, tostring(cue.Sample)))
					continue
				end
				-- (2026-10-15, InkShot Settings) + the Weapons / Movement buses (AudioFX/AudioBuses.spec)
				local bus = cue.Bus
				t.expect(bus == "SFX" or bus == "UI" or bus == "Music" or bus == "Weapons" or bus == "Movement").toBe(true)
				t.expect(cue.Gain > 0 and cue.Max >= 1 and cue.Jitter >= 0).toBe(true)
			end
			for name, sample in samples do
				local id = sample.Id :: string
				local builtin = string.match(id, "^rbxasset://sounds/.+") ~= nil
				local asset = string.match(id, "^rbxassetid://%d+$") ~= nil
				if not (builtin or asset) then
					t.fail(string.format("sample %s: id %q is neither rbxasset://sounds/ nor rbxassetid://", name, id))
				end
				t.expect(#sample.Name > 0).toBe(true)
				t.expect(#sample.Creator > 0).toBe(true)
				t.expect(sample.Volume > 0 and sample.Volume <= 10).toBe(true)
				-- the beep the user complained about must never be used
				t.expect(id).never.toBe("rbxassetid://12221990")
				local pingAt = string.find(id, "electronicping", 1, true)
				t.expect(pingAt).toBeNil()
			end
		end)

		t.it("INKWAVE names are aliases of existing cues (MapController plays ui_hover, super_jump...)", function()
			local cues = AudioConfig.Cues :: { [string]: any }
			for alias, target in AudioConfig.Aliases :: { [string]: string } do
				if cues[target] == nil then
					t.fail(string.format("alias %s -> unknown cue %s", alias, target))
				end
				t.expect(cues[alias]).toBeNil() -- aliases never shadow a cue
			end
			for _, name in { "ui_toggle", "ui_hover", "ui_confirm", "ui_error", "super_jump", "super_jump_land" } do
				t.expect((AudioConfig.Aliases :: any)[name]).never.toBeNil()
			end
		end)

		t.it("music tracks are loops on the Music bus; world cues on SFX", function()
			local cues = AudioConfig.Cues :: { [string]: any }
			t.expect(cues.MusicBattle.Bus).toBe("Music")
			t.expect(cues.MusicBattle.Loop).toBe(true)
			t.expect(cues.MusicFinal.Loop).toBe(true)
			t.expect(cues.SplatSmall.Bus).toBe("SFX")
			t.expect(cues.SwimLoop.Loop).toBe(true)
		end)
	end)
end

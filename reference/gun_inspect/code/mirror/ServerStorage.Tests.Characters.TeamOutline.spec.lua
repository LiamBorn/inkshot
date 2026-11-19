--!strict
-- Tests for CharacterVisualController/TeamOutline (+ Visibility, Budget, Tracker): who is an enemy /
-- ally of the local player, the match phases that show team outlines, and the wave H rules (Chat 36):
-- a teammate is outlined only while hidden from the camera (hysteresis, no flicker), enemies need no
-- rays, the Highlight budget keeps the nearest puppets, colour-blind colours. The tracker runs on
-- fake puppets with an injected ray test (deterministic, no Workspace).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline
local TeamOutline = require(Folder)
local Budget = require(Folder.Budget)
local Tracker = require(Folder.Tracker)
local Visibility = require(Folder.Visibility)

local OUTLINE = CharacterVisualConfig.TeamOutline
local RULES: Visibility.Rules = { HideSamples = 2, ShowSamples = 2, ClearPoints = 2 }
local CAMERA = Vector3.new(0, 6, 30)

-- A puppet as the tracker sees it: relation, culling, wants, and the animator's form and feet.
local function fakePuppet(relation: string, feet: Vector3, wants: boolean?): any
	return {
		Relation = relation,
		Culled = false,
		AccentWanted = wants ~= false,
		AllyHidden = false,
		HighlightAllowed = true,
		Animator = {
			Feet = feet,
			Shown = "Kid",
			KidVisible = true,
			SquidVisible = false,
			SquidBase = CFrame.new(feet),
			MoundVisible = false,
			MoundCFrame = CFrame.new(feet),
		},
	}
end

-- One tracker sample over `puppets`.
local function sample(tracker: Tracker.Tracker, puppets: { any })
	tracker:Begin(CAMERA)
	for _, puppet in puppets do
		tracker:Sample(puppet)
	end
	tracker:Finish()
end

return function(t: TestKit.Context)
	t.describe("TeamOutline", function()
		t.it("classifies combatants like the aim targets (team 0 is hostile to everyone)", function()
			t.expect(TeamOutline.classify(true, true, 1, 1)).toBe("Self")
			t.expect(TeamOutline.classify(true, false, 1, 2)).toBe("Self")
			t.expect(TeamOutline.classify(false, true, 1, 1)).toBe("Ally")
			t.expect(TeamOutline.classify(false, true, 1, 2)).toBe("Enemy")
			t.expect(TeamOutline.classify(false, true, 0, 0)).toBe("Enemy")
			t.expect(TeamOutline.classify(false, true, 2, 0)).toBe("Enemy")
			-- unknown teams and non-gameplay phases keep the ink outline
			t.expect(TeamOutline.classify(false, true, nil, 2)).toBe("None")
			t.expect(TeamOutline.classify(false, true, 1, nil)).toBe("None")
			t.expect(TeamOutline.classify(false, false, 1, 2)).toBe("None")
		end)

		t.it("shows outlines only in the gameplay phases", function()
			for _, phase in { "Intro", "Playing", "FinalPhase", "Ended" } do
				t.expect(TeamOutline.isActivePhase(phase)).toBe(true)
			end
			for _, phase in { "Waiting", "Lobby", "Loading", "Results", "Resetting" } do
				t.expect(TeamOutline.isActivePhase(phase)).toBe(false)
			end
			t.expect(TeamOutline.isActivePhase(nil)).toBe(false)
		end)

		t.it("styles: enemies always, teammates only while hidden, never the local player", function()
			t.expect(TeamOutline.style("Enemy", false)).toBe("Enemy")
			t.expect(TeamOutline.style("Enemy", true)).toBe("Enemy")
			t.expect(TeamOutline.style("Ally", false)).toBe("Off")
			t.expect(TeamOutline.style("Ally", true)).toBe("Ally")
			t.expect(TeamOutline.style("Self", true)).toBe("Off")
			t.expect(TeamOutline.style("None", false)).toBe("Ink")
			t.expect(TeamOutline.style("Muted", false)).toBe("Off")
			t.expect(TeamOutline.style("Muted", true)).toBe("Off")
		end)

		-- Chat 38 (user rule 2026-10-04): no outlines in the lobby / results / voting, back on deploy.
		t.it("draws no outlines while the local player is not deployed in a live round", function()
			-- the Player attribute Deployed (Chat 31) and the match phase
			t.expect(TeamOutline.shown(false, true)).toBe(false) -- the lobby while a round runs
			t.expect(TeamOutline.shown(true, true)).toBe(true) -- deployed in the round
			t.expect(TeamOutline.shown(true, false)).toBe(false) -- results / voting / loading
			t.expect(TeamOutline.shown(false, false)).toBe(false)
			-- without the attribute (older servers, specs): only the phase rule of classify
			t.expect(TeamOutline.shown(nil, true)).toBe(true)
			t.expect(TeamOutline.shown(nil, false)).toBe(true)
			t.expect(TeamOutline.shown("yes", true)).toBe(true)
			-- muted: every relation (teammates, enemies, unknown teams) gets no outline, even the ink one
			for _, case in { { false, 1, 1 }, { false, 1, 2 }, { false, nil, 2 }, { true, 1, 1 } } :: { { any } } do
				local relation = TeamOutline.classify(case[1], true, case[2], case[3], false)
				t.expect(relation).toBe("Muted")
				t.expect(TeamOutline.style(relation, true)).toBe("Off")
			end
			-- shown = true / nil keeps the wave H rules
			t.expect(TeamOutline.classify(false, true, 1, 1, true)).toBe("Ally")
			t.expect(TeamOutline.classify(false, true, 1, 2, nil)).toBe("Enemy")
			t.expect(TeamOutline.classify(false, false, 1, 2, true)).toBe("None")
		end)

		t.it("a muted puppet (display puppet, lobby) costs no rays and is never outlined as hidden", function()
			local rays = 0
			local tracker = Tracker.new({
				Cast = function(): boolean
					rays += 1
					return true -- everything hidden
				end,
				Rules = RULES,
			})
			local muted = fakePuppet("Muted", Vector3.new(0, 0, 0), false)
			for _ = 1, 4 do
				sample(tracker, { muted })
			end
			t.expect(rays).toBe(0)
			t.expect(muted.AllyHidden).toBe(false)
		end)

		t.it("colours: the OutlinePreview look, or the colour-blind palette (allies Sun, enemies Sea)", function()
			local normal = TeamOutline.palette(false)
			t.expect(normal.Ally).toBe(Color3.fromRGB(52, 235, 74))
			t.expect(normal.Enemy).toBe(Color3.fromRGB(255, 36, 36))
			t.expect(normal.Hit).toBe(Color3.fromRGB(255, 28, 28))
			local colorblind = TeamOutline.palette(true)
			t.expect(colorblind.Ally).toBe(TeamConfig.ColorblindPalette.Colors[1])
			t.expect(colorblind.Enemy).toBe(TeamConfig.ColorblindPalette.Colors[2])
			t.expect(colorblind.Hit).toBe(TeamConfig.ColorblindPalette.Colors[2])
			t.expect(TeamOutline.palette(true)).toBe(colorblind) -- shared, frozen
			t.expect(TeamOutline.MaxHighlights <= 31).toBe(true)
		end)
	end)

	t.describe("TeamOutline/Visibility", function()
		t.it("hides after HideSamples fully hidden samples and shows after ShowSamples clear ones", function()
			local track = Visibility.newTrack()
			t.expect(track.Hidden).toBe(false) -- never outlined before it was seen hidden
			t.expect(Visibility.sample(track, 0, 3, RULES)).toBe(false)
			t.expect(Visibility.sample(track, 0, 3, RULES)).toBe(true)
			t.expect(Visibility.sample(track, 3, 3, RULES)).toBe(true)
			t.expect(Visibility.sample(track, 2, 3, RULES)).toBe(false) -- 2 of 3 = clearly visible, twice
		end)

		t.it("does not flicker: alternating or partial samples keep the current state", function()
			local track = Visibility.newTrack()
			for _ = 1, 10 do
				Visibility.sample(track, 0, 3, RULES)
				t.expect(Visibility.sample(track, 3, 3, RULES)).toBe(false) -- never two hidden in a row
			end
			Visibility.sample(track, 0, 3, RULES)
			t.expect(Visibility.sample(track, 0, 3, RULES)).toBe(true)
			for _ = 1, 10 do
				-- only the head peeks out: still hidden
				t.expect(Visibility.sample(track, 1, 3, RULES)).toBe(true)
				Visibility.sample(track, 3, 3, RULES)
				t.expect(Visibility.sample(track, 0, 3, RULES)).toBe(true)
			end
			-- a squid / mound with fewer points than ClearPoints: all of them in view is clear
			Visibility.sample(track, 1, 1, RULES)
			t.expect(Visibility.sample(track, 1, 1, RULES)).toBe(false)
			Visibility.reset(track)
			t.expect(track.Hidden).toBe(false)
		end)
	end)

	t.describe("TeamOutline/Budget", function()
		t.it("everyone keeps a highlight while there are no more puppets than the limit", function()
			local allowed: { [any]: boolean } = {}
			local candidates = {
				{ Key = "a", Distance = 50, Wants = true },
				{ Key = "b", Distance = 5, Wants = false },
			}
			t.expect(Budget.select(candidates, 2, allowed)).toBe(2)
			t.expect(allowed.a).toBe(true)
			t.expect(allowed.b).toBe(true)
		end)

		t.it("beyond the limit only the nearest puppets that want one keep it", function()
			local allowed: { [any]: boolean } = {}
			local candidates = {
				{ Key = "far", Distance = 90, Wants = true },
				{ Key = "near", Distance = 5, Wants = true },
				{ Key = "idle", Distance = 1, Wants = false },
				{ Key = "mid", Distance = 40, Wants = true },
				{ Key = "midFar", Distance = 60, Wants = true },
			}
			t.expect(Budget.select(candidates, 3, allowed)).toBe(3)
			t.expect(allowed.near).toBe(true)
			t.expect(allowed.mid).toBe(true)
			t.expect(allowed.midFar).toBe(true)
			t.expect(allowed.far).toBe(false)
			t.expect(allowed.idle).toBe(false) -- wants nothing: uses no slot
		end)
	end)

	t.describe("TeamOutline/Tracker", function()
		-- The "map": everything left of x = 0 is behind a wall (as seen from CAMERA).
		local function wallCast(rays: { number }): Tracker.Cast
			return function(_origin: Vector3, target: Vector3): boolean
				rays[1] += 1
				return target.X < 0
			end
		end

		t.it("outlines a teammate behind the map after two samples; teammates in view, enemies and self get none", function()
			local rays = { 0 }
			local tracker = Tracker.new({ Cast = wallCast(rays), Rate = 10, Limit = 27, Rules = RULES })
			local hiddenAlly = fakePuppet("Ally", Vector3.new(-10, 0, 0))
			local visibleAlly = fakePuppet("Ally", Vector3.new(10, 0, 0))
			local hiddenEnemy = fakePuppet("Enemy", Vector3.new(-12, 0, 0))
			local me = fakePuppet("Self", Vector3.new(0, 0, 20))
			local puppets = { hiddenAlly, visibleAlly, hiddenEnemy, me }
			sample(tracker, puppets)
			t.expect(hiddenAlly.AllyHidden).toBe(false) -- one sample is not enough (hysteresis)
			-- 3 rays for the hidden teammate, 2 for the visible one (clearly visible: stop), 0 for the rest
			t.expect(rays[1]).toBe(5)
			t.expect(tracker:GetStats().LastRays).toBe(5)
			sample(tracker, puppets)
			t.expect(hiddenAlly.AllyHidden).toBe(true)
			t.expect(visibleAlly.AllyHidden).toBe(false)
			t.expect(hiddenEnemy.AllyHidden).toBe(false)
			t.expect(me.AllyHidden).toBe(false)
			local description = tracker:Describe(hiddenAlly)
			t.expect(description.Points).toBe(3)
			t.expect(description.Visible).toBe(0)
			-- it steps out: the outline goes away after two clear samples
			hiddenAlly.Animator.Feet = Vector3.new(4, 0, 0)
			sample(tracker, puppets)
			t.expect(hiddenAlly.AllyHidden).toBe(true)
			sample(tracker, puppets)
			t.expect(hiddenAlly.AllyHidden).toBe(false)
		end)

		t.it("a teammate whose head peeks out stays outlined; a dead one is seen afresh", function()
			local tracker = Tracker.new({
				Cast = function(_origin: Vector3, target: Vector3): boolean
					return target.Y < 4 -- a low wall: only the head point (4.7) is in view
				end,
				Rules = RULES,
			})
			local ally = fakePuppet("Ally", Vector3.new(0, 0, 0))
			local puppets = { ally }
			-- first seen fully hidden (crouched behind the wall)
			ally.Animator.Feet = Vector3.new(0, -2, 0)
			sample(tracker, puppets)
			sample(tracker, puppets)
			t.expect(ally.AllyHidden).toBe(true)
			ally.Animator.Feet = Vector3.new(0, 0, 0)
			for _ = 1, 5 do
				sample(tracker, puppets)
				t.expect(ally.AllyHidden).toBe(true) -- 1 of 3 points: not clearly visible
			end
			-- dead: no points -> reset, not outlined when it comes back until seen hidden again
			ally.Animator.KidVisible = false
			sample(tracker, puppets)
			t.expect(ally.AllyHidden).toBe(false)
		end)

		t.it("culled teammates and ones that stop being teammates lose the outline", function()
			local tracker = Tracker.new({ Cast = wallCast({ 0 }), Rules = RULES })
			local ally = fakePuppet("Ally", Vector3.new(-10, 0, 0))
			sample(tracker, { ally })
			sample(tracker, { ally })
			t.expect(ally.AllyHidden).toBe(true)
			ally.Culled = true
			sample(tracker, { ally })
			t.expect(ally.AllyHidden).toBe(false)
			ally.Culled = false
			sample(tracker, { ally })
			sample(tracker, { ally })
			t.expect(ally.AllyHidden).toBe(true)
			ally.Relation = "Enemy"
			sample(tracker, { ally })
			t.expect(ally.AllyHidden).toBe(false)
		end)

		t.it("tests squids along their up axis and a submerged teammate just above its mound", function()
			local points: { Vector3 } = {}
			local squid = fakePuppet("Ally", Vector3.new(0, 0, 0))
			squid.Animator.Shown = "Squid"
			squid.Animator.SquidVisible = true
			squid.Animator.SquidBase = CFrame.new(5, 10, 0) * CFrame.Angles(0, 0, math.rad(-90)) -- on a wall: up = +X
			t.expect(Tracker.pointsOf(squid, points)).toBe(#OUTLINE.Visibility.SquidPoints)
			t.expect(points[1].X).toBeCloseTo(5 + OUTLINE.Visibility.SquidPoints[1], 1e-4)
			t.expect(points[1].Y).toBeCloseTo(10, 1e-4)
			local mound = fakePuppet("Ally", Vector3.new(0, 0, 0))
			mound.Animator.MoundVisible = true
			mound.Animator.MoundCFrame = CFrame.new(1, 2, 3)
			t.expect(Tracker.pointsOf(mound, points)).toBe(1)
			t.expect(points[1]).toBeCloseTo(Vector3.new(1, 2 + OUTLINE.Visibility.MoundLift, 3), 1e-4)
			local kid = fakePuppet("Ally", Vector3.new(0, 0, 0))
			t.expect(Tracker.pointsOf(kid, points)).toBe(#OUTLINE.Visibility.KidPoints)
			kid.Animator.KidVisible = false
			t.expect(Tracker.pointsOf(kid, points)).toBe(0)
		end)

		t.it("throttles to the sample rate", function()
			local tracker = Tracker.new({ Cast = wallCast({ 0 }), Rate = 10 })
			t.expect(tracker:Advance(1 / 60)).toBe(true) -- the first frame samples at once
			local due = 0
			for _ = 1, 60 do
				if tracker:Advance(1 / 60) then
					due += 1
				end
			end
			t.expect(due >= 9 and due <= 11).toBe(true)
		end)

		t.it("keeps puppets within the Highlight budget, nearest first", function()
			local tracker = Tracker.new({ Cast = wallCast({ 0 }), Limit = 3, Rules = RULES })
			local puppets = {}
			for index = 1, 5 do
				table.insert(puppets, fakePuppet("Enemy", CAMERA + Vector3.new(0, -6, -index * 10)))
			end
			sample(tracker, puppets)
			for index, puppet in puppets do
				t.expect(puppet.HighlightAllowed).toBe(index <= 3)
			end
			local stats = tracker:GetStats()
			t.expect(stats.Puppets).toBe(5)
			t.expect(stats.Allowed).toBe(3)
			t.expect(stats.Wanting).toBe(5)
			-- fewer puppets again: everyone is allowed
			table.remove(puppets)
			table.remove(puppets)
			sample(tracker, puppets)
			for _, puppet in puppets do
				t.expect(puppet.HighlightAllowed).toBe(true)
			end
		end)
	end)
end

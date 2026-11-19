--!strict
-- (2026-10-10, user request) CameraController/FirstPerson: the CameraView setting's first-person view. When it is
-- wanted (kid form only, never in flights; the gun inspect plays in first person since 2026-10-10), the eased third -> first blend, the eye (snap,
-- no lag at a steady speed, under low ceilings) and the composed pose. Pure: FakeWorld geometry, fixed steps.
-- (2026-11-06) CameraConfig.FirstPerson.ForceInMatch: every match first person (the "ForceInMatch" block); the older
-- rules are kept and checked with forced = false (the rollback).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local FakeWorld = require(script.Parent.FakeWorld)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local CameraMath = require(CameraFolder.CameraMath)
local FirstPerson = require(CameraFolder.FirstPerson)

local DT = 1 / 60
local FIRST = CameraConfig.FirstPerson

local function open(): any
	return FakeWorld.caster(FakeWorld.new({ FakeWorld.box(Vector3.new(0, -2, 0), Vector3.new(400, 4, 400)) }))
end

return function(t: TestKit.Context)
	t.describe("CameraView setting", function()
		t.it("is a persisted enum, third person by default", function()
			local field = (SettingsConfig.Fields :: any).CameraView
			t.expect(field).never.toBeNil()
			t.expect(field.Kind).toBe("enum")
			t.expect(field.Default).toBe("Third")
			t.expect(field.Values).toEqual({ "Third", "First" })
			t.expect(field.Hidden).toBeNil()
		end)
	end)

	t.describe("FirstPerson.wanted", function()
		-- (2026-11-03, user request: "when a player is in Squid mode, it stays in 1st person") squid form, swimming and wall
		-- swimming (Submerged) stay first person with SquidFirstPerson; before, only the kid form could
		t.it("with CameraView First: the kid form, and squid form / swimming too (SquidFirstPerson)", function()
			t.expect(FIRST.SquidFirstPerson).toBe(true)
			t.expect(FirstPerson.wanted("First", "Kid", false, {})).toBe(true)
			t.expect(FirstPerson.wanted("Third", "Kid", false, {})).toBe(false)
			t.expect(FirstPerson.wanted(nil, "Kid", false, {})).toBe(false)
			t.expect(FirstPerson.wanted("First", "Squid", false, {})).toBe(true)
			t.expect(FirstPerson.wanted("First", "Submerged", false, {})).toBe(true)
			t.expect(FirstPerson.wanted("Third", "Squid", false, {})).toBe(false)
			t.expect(FirstPerson.wanted("Third", "Submerged", false, {})).toBe(false)
			t.expect(FirstPerson.wanted("First", "Other", false, {})).toBe(false)
			t.expect(FirstPerson.formAllows("Kid")).toBe(true)
			t.expect(FirstPerson.formAllows("Squid")).toBe(true)
			t.expect(FirstPerson.formAllows("Submerged")).toBe(true)
		end)

		t.it("puts a squid's eye low (dry, then lower in ink) and stops the head bob for it", function()
			t.expect(FirstPerson.eyeHeight("Kid")).toBe(FIRST.EyeHeight)
			t.expect(FirstPerson.eyeHeight("Squid")).toBe(FIRST.SquidEyeHeight)
			t.expect(FirstPerson.eyeHeight("Submerged")).toBe(FIRST.SubmergedEyeHeight)
			t.expect(FIRST.SquidEyeHeight).toBeLessThan(FIRST.EyeHeight)
			t.expect(FIRST.SubmergedEyeHeight).toBeLessThan(FIRST.SquidEyeHeight)
			t.expect(FirstPerson.steps("Kid")).toBe(true)
			t.expect(FirstPerson.steps("Squid")).toBe(false)
			t.expect(FirstPerson.steps("Submerged")).toBe(false)
			-- a squid that stops still bobs no more: stepFeel with grounded = false fades the bob to 0
			local state = FirstPerson.new()
			for _ = 1, 240 do
				FirstPerson.stepFeel(state, DT, Vector3.new(24, 0, 0), 0, FirstPerson.steps("Submerged"))
			end
			t.expect(state.Bob).toBeLessThan(1e-3)
		end)

		t.it("eases the eye down to the squid's height on the vertical spring (no snap), and back up", function()
			local state = FirstPerson.new()
			local cast = open()
			local feet = Vector3.zero
			FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 1, 0), feet, Vector3.zero, 0, cast, FirstPerson.eyeHeight("Kid"))
			local first = FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 1, 0), feet, Vector3.zero, 0, cast, FirstPerson.eyeHeight("Submerged"))
			t.expect(first.Y).toBeGreaterThan(FIRST.SubmergedEyeHeight + 0.5) -- one frame later: still on its way down
			local eye = first
			for _ = 1, 120 do
				eye = FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 1, 0), feet, Vector3.zero, 0, cast, FirstPerson.eyeHeight("Submerged"))
			end
			t.expect(eye.Y).toBeCloseTo(FIRST.SubmergedEyeHeight, 0.01)
			for _ = 1, 120 do
				eye = FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 1, 0), feet, Vector3.zero, 0, cast, FirstPerson.eyeHeight("Kid"))
			end
			t.expect(eye.Y).toBeCloseTo(FIRST.EyeHeight, 0.01)
			-- nil height = the kid's eyes (callers from before 2026-11-03)
			local plain = FirstPerson.new()
			t.expect(FirstPerson.stepEye(plain, DT, feet + Vector3.new(0, 1, 0), feet, Vector3.zero, 0, cast).Y).toBeCloseTo(FIRST.EyeHeight, 1e-4)
		end)

		-- (2026-10-10, gun inspect) the gun inspect plays in first person now (the view gun), so it no longer forces
		-- the third person
		-- (2026-11-06) the rule without ForceInMatch (forced = false: the rollback); the forced rule is under "ForceInMatch"
		t.it("keeps the third person in super-jump flights, not for boom modifiers (the gun inspect included)", function()
			t.expect(FirstPerson.wanted("First", "Kid", true, {}, false)).toBe(false)
			t.expect(FirstPerson.wanted("First", "Squid", true, {}, false)).toBe(false) -- (2026-11-03) a squid's flight too
			t.expect(FirstPerson.wanted("First", "Kid", false, { Inspect = -9 }, false)).toBe(true)
			t.expect(FirstPerson.wanted("First", "Kid", false, { Weapon = -2, Charge = -1 }, false)).toBe(true)
			t.expect(FirstPerson.wanted("First", "Kid", false, { Emote = 1.5 }, false)).toBe(false) -- the emote's key
			t.expect(table.find(FIRST.ThirdPersonBoomKeys, "Inspect")).toBeNil()
		end)

		-- (2026-10-11, user request: "The setting 1st Person or 3rd Person should only be visible while in Studio but Not
		-- inside the game") was Studio-only; (2026-11-03, user request, FPS template port: "Users will be able to switch
		-- from 3rd person to 1st person shooting") StudioOnly is false: live games may use first person. StudioOnly = true
		-- is the rollback (allowedView then answers "Third" outside Studio, the saved value untouched).
		-- (2026-11-06) without ForceInMatch (forced = false: the rollback) the saved view passes through
		t.it("is open in live games since 2026-11-03: allowedView passes the saved view in and out of Studio (not forced)", function()
			t.expect(FIRST.StudioOnly).toBe(false)
			t.expect(FirstPerson.allowedView("First", true, false)).toBe("First")
			t.expect(FirstPerson.allowedView("Third", true, false)).toBe("Third")
			t.expect(FirstPerson.allowedView("First", false, false)).toBe("First")
			t.expect(FirstPerson.allowedView("Third", false, false)).toBe("Third")
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", false, false), "Kid", false, {}, false)).toBe(true)
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", true, false), "Kid", false, {}, false)).toBe(true)
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", false, false), "Squid", false, {}, false)).toBe(true) -- (2026-11-03) squid too
		end)

		t.it("CameraController reads CameraView only through allowedView (no other path to first person)", function()
			local readable, source = pcall(function(): any
				return (CameraFolder :: any).Source
			end)
			if not readable or type(source) ~= "string" then
				return -- Source is readable in Edit-mode runs only
			end
			local reads = 0
			for _ in string.gmatch(source, 'GetValue%("CameraView"%)') do
				reads += 1
			end
			t.expect(reads).toBe(1)
			-- (2026-11-10) + the MatchView setting (reference/camera_view_setting)
			t.expect(string.find(source, 'FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO, nil, SettingsController:GetValue("MatchView"))', 1, true)).never.toBeNil()
		end)
	end)

	-- (2026-11-06, user bug: "Remove the 3rd person entirely from the gameplay, it'll now only be 1st person";
	-- reference/bugfix_2026-11-06/fp_only/CHANGES.md) every match is first person: CameraConfig.FirstPerson.ForceInMatch
	-- (2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person";
	-- reference/camera_view_setting/build/CHANGES.md) the MatchView setting picks the match view (MatchViewChoice)
	t.describe("MatchView (1st / 3rd person in SETTINGS while ForceInMatch)", function()
		t.it("is a new setting that starts in first person, and the choice is on", function()
			local field = (SettingsConfig.Fields :: any).MatchView
			t.expect(field).never.toBeNil()
			t.expect(field.Kind).toBe("enum")
			t.expect(field.Default).toBe("First")
			t.expect(field.Values).toEqual({ "First", "Third" })
			t.expect(FIRST.MatchViewChoice).toBe(true)
			t.expect(FirstPerson.choice()).toBe(true)
			t.expect((SettingsConfig.Fields :: any).CameraView.Default).toBe("Third") -- the 11-03 setting is untouched
		end)

		t.it("plays third person only when the player picked it, first person otherwise, whatever CameraView says", function()
			for _, studio in { true, false } do
				for _, saved in { "First", "Third", "?" } do
					t.expect(FirstPerson.allowedView(saved, studio, true, "Third")).toBe("Third")
					t.expect(FirstPerson.allowedView(saved, studio, true, "First")).toBe("First")
					t.expect(FirstPerson.allowedView(saved, studio, true, nil)).toBe("First")
					t.expect(FirstPerson.allowedView(saved, studio, true, "Sideways")).toBe("First")
					t.expect(FirstPerson.allowedView(saved, studio, nil, "Third")).toBe("Third") -- the config's rules
				end
			end
		end)

		t.it("with the choice off (the rollback) a picked third person is ignored; not forced, CameraView decides", function()
			t.expect(FirstPerson.allowedView("Third", false, true, "Third", false)).toBe("First")
			t.expect(FirstPerson.allowedView("First", true, true, "Third", false)).toBe("First")
			t.expect(FirstPerson.allowedView("Third", false, false, "First")).toBe("Third")
			t.expect(FirstPerson.allowedView("First", false, false, "Third")).toBe("First")
		end)

		t.it("a third person pick plays the match in third person (body shown); 1ST PERSON keeps every forced rule", function()
			local third = FirstPerson.allowedView("Third", false, true, "Third")
			for _, profile in { "Kid", "Squid", "Submerged" } do
				t.expect(FirstPerson.wanted(third, profile, false, {}, true)).toBe(false)
				t.expect(FirstPerson.wanted(third, profile, true, {}, true)).toBe(false) -- a Super Jump flight
			end
			local state = FirstPerson.new()
			state.Blend = 1
			for _ = 1, 120 do
				FirstPerson.stepBlend(state, DT, FirstPerson.wanted(third, "Kid", false, {}, true))
			end
			t.expect(state.Blend).toBe(0)
			t.expect(FirstPerson.hidesBody(state.Blend)).toBe(false)
			local first = FirstPerson.allowedView("Third", false, true, "First")
			for _ = 1, 120 do
				FirstPerson.stepBlend(state, DT, FirstPerson.wanted(first, "Kid", false, {}, true))
			end
			t.expect(state.Blend).toBe(1)
			t.expect(FirstPerson.hidesBody(state.Blend)).toBe(true)
			t.expect(FirstPerson.wanted(first, "Squid", true, {}, true)).toBe(true) -- squid + flight stay first person
		end)

		t.it("CameraController reads MatchView only through allowedView", function()
			local readable, source = pcall(function(): any
				return (CameraFolder :: any).Source
			end)
			if not readable or type(source) ~= "string" then
				return -- Source is readable in Edit-mode runs only
			end
			local reads = 0
			for _ in string.gmatch(source, 'GetValue%("MatchView"%)') do
				reads += 1
			end
			t.expect(reads).toBe(1)
		end)
	end)

	t.describe("ForceInMatch (matches are first person only)", function()
		-- (2026-11-06, user pick: "3rd person while emoting") an emote and the lobby's key keep the third person
		t.it("is on, and only an emote and the lobby's key keep the third person", function()
			t.expect(FIRST.ForceInMatch).toBe(true)
			t.expect(FirstPerson.forced()).toBe(true)
			t.expect(FIRST.ForcedThirdPersonKeys).toEqual({ "Emote", "Lobby" })
			t.expect(table.find(FIRST.ThirdPersonBoomKeys, "Lobby")).never.toBeNil() -- the rollback list keeps it too
		end)

		t.it("ignores the saved CameraView: allowedView answers First in and out of Studio", function()
			for _, studio in { true, false } do
				t.expect(FirstPerson.allowedView("Third", studio)).toBe("First")
				t.expect(FirstPerson.allowedView("First", studio)).toBe("First")
				t.expect(FirstPerson.allowedView(nil, studio)).toBe("First")
				t.expect(FirstPerson.allowedView("Third", studio, true)).toBe("First")
			end
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("Third", false), "Kid", false, {})).toBe(true)
		end)

		t.it("keeps squid form, swimming, Super Jump flights and the gun inspect in first person", function()
			for _, profile in { "Kid", "Squid", "Submerged" } do
				t.expect(FirstPerson.formAllows(profile, true)).toBe(true)
				t.expect(FirstPerson.wanted("First", profile, false, {}, true)).toBe(true)
				t.expect(FirstPerson.wanted("First", profile, true, {}, true)).toBe(true) -- a Super Jump flight
			end
			t.expect(FirstPerson.wanted("First", "Kid", false, { Inspect = -9 }, true)).toBe(true)
			t.expect(FirstPerson.wanted("First", "Kid", false, { Weapon = -2, Charge = -1 }, true)).toBe(true)
			t.expect(FirstPerson.wanted("First", "Other", false, {}, true)).toBe(false)
		end)

		-- (2026-11-06, user pick: "3rd person while emoting") the camera eases behind the player only while the emote plays
		t.it("eases to third person only while an emote plays, and back to first person after it", function()
			t.expect(FirstPerson.wanted("First", "Kid", false, { Emote = 1.5 }, true)).toBe(false)
			t.expect(FirstPerson.wanted("First", "Kid", false, { Emote = 1.5 })).toBe(false) -- the config's rule
			local state = FirstPerson.new()
			state.Blend = 1
			for _ = 1, 120 do
				FirstPerson.stepBlend(state, DT, FirstPerson.wanted("First", "Kid", false, { Emote = 1.5 }, true))
			end
			t.expect(state.Blend).toBe(0)
			t.expect(FirstPerson.hidesBody(state.Blend)).toBe(false) -- your own emote shows
			for _ = 1, 120 do
				FirstPerson.stepBlend(state, DT, FirstPerson.wanted("First", "Kid", false, {}, true))
			end
			t.expect(state.Blend).toBe(1)
		end)

		t.it("leaves the lobby's match-style walk camera in third person (its Lobby key)", function()
			t.expect(FirstPerson.wanted("First", "Kid", false, { Lobby = 0 }, true)).toBe(false)
			t.expect(FirstPerson.wanted("First", "Kid", false, { Lobby = 0, Emote = 1.5 }, true)).toBe(false)
		end)

		t.it("CameraController cuts straight to the eyes when Follow starts (no third-person ease in)", function()
			local state = FirstPerson.new()
			state.Blend = 1 -- what CameraController sets on entering Follow while forced
			t.expect(FirstPerson.stepBlend(state, DT, FirstPerson.wanted("First", "Kid", false, {}, true))).toBe(1)
			t.expect(FirstPerson.hidesBody(state.Blend)).toBe(true)
			local readable, source = pcall(function(): any
				return (CameraFolder :: any).Source
			end)
			if not readable or type(source) ~= "string" then
				return -- Source is readable in Edit-mode runs only
			end
			t.expect(string.find(source, "if wanted and FirstPerson.forced() then\n\t\t\tfirstPerson.Blend = 1", 1, true)).never.toBeNil()
			t.expect(string.find(source, "if FirstPerson.forced() then\n\t\t\tfollowEntered = true\n\t\t\tFirstPerson.reset(firstPerson)", 1, true)).never.toBeNil()
		end)
	end)

	t.describe("FirstPerson blend", function()
		t.it("eases in within about half a second, snaps at the ends and eases back out", function()
			local state = FirstPerson.new()
			local steps = 0
			while state.Blend < 1 and steps < 600 do
				FirstPerson.stepBlend(state, DT, true)
				steps += 1
			end
			t.expect(state.Blend).toBe(1)
			t.expect(steps * DT).toBeGreaterThan(0.25)
			t.expect(steps * DT).toBeLessThan(1)
			FirstPerson.stepBlend(state, DT, false)
			t.expect(state.Blend).toBeLessThan(1)
			t.expect(state.Blend).toBeGreaterThan(0.5)
			for _ = 1, 600 do
				FirstPerson.stepBlend(state, DT, false)
			end
			t.expect(state.Blend).toBe(0)
		end)

		t.it("hides the body only once the blend is past HideAt", function()
			t.expect(FirstPerson.hidesBody(0)).toBe(false)
			t.expect(FirstPerson.hidesBody(FIRST.HideAt - 0.01)).toBe(false)
			t.expect(FirstPerson.hidesBody(FIRST.HideAt)).toBe(true)
			t.expect(FirstPerson.hidesBody(1)).toBe(true)
		end)
	end)

	t.describe("FirstPerson eye", function()
		t.it("starts at the eyes: feet + EyeHeight, EyeForward along the aim", function()
			local state = FirstPerson.new()
			local feet = Vector3.new(10, 0, 20)
			local eye = FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 2.5, 0), feet, Vector3.zero, 0, open())
			local expected = feet + Vector3.new(0, FIRST.EyeHeight, 0) + CameraMath.forward(0, 0) * FIRST.EyeForward
			t.expect((eye - expected).Magnitude).toBeLessThan(1e-4)
		end)

		t.it("keeps up with a steady run (no lag) and snaps after a teleport", function()
			local state = FirstPerson.new()
			local cast = open()
			local velocity = Vector3.new(24, 0, -10)
			local feet = Vector3.zero
			for _ = 1, 120 do
				feet += velocity * DT
				FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 2.5, 0), feet, velocity, 0, cast)
			end
			local expected = feet + Vector3.new(0, FIRST.EyeHeight, 0) + CameraMath.forward(0, 0) * FIRST.EyeForward
			t.expect((state.Eye - expected).Magnitude).toBeLessThan(0.05)
			local far = feet + Vector3.new(200, 0, 0)
			local eye = FirstPerson.stepEye(state, DT, far + Vector3.new(0, 2.5, 0), far, Vector3.zero, 0, cast)
			t.expect((eye - (far + Vector3.new(0, FIRST.EyeHeight, 0) + CameraMath.forward(0, 0) * FIRST.EyeForward)).Magnitude).toBeLessThan(1e-4)
		end)

		t.it("eases a step up instead of jumping with it", function()
			local state = FirstPerson.new()
			local cast = open()
			local feet = Vector3.zero
			FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 2.5, 0), feet, Vector3.zero, 0, cast)
			local raised = Vector3.new(0, 1.5, 0)
			local eye = FirstPerson.stepEye(state, DT, raised + Vector3.new(0, 2.5, 0), raised, Vector3.zero, 0, cast)
			t.expect(eye.Y).toBeGreaterThan(FIRST.EyeHeight)
			t.expect(eye.Y).toBeLessThan(1.5 + FIRST.EyeHeight)
		end)

		t.it("stays under a low ceiling", function()
			local ceilingY = FIRST.EyeHeight - 0.5 -- the slab's underside is below the eye height
			local world = FakeWorld.new({
				FakeWorld.box(Vector3.new(0, -2, 0), Vector3.new(400, 4, 400)),
				FakeWorld.box(Vector3.new(0, ceilingY + 1, 0), Vector3.new(40, 2, 40)),
			})
			local state = FirstPerson.new()
			local feet = Vector3.zero
			local eye = FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 1, 0), feet, Vector3.zero, 0, FakeWorld.caster(world))
			t.expect(eye.Y).toBeLessThan(ceilingY - FIRST.Clearance + 0.05)
			t.expect(FakeWorld.contains(world, eye)).toBe(false)
		end)
	end)

	t.describe("FirstPerson.compose", function()
		t.it("is the third-person pose at 0, the eye looking along the aim at 1, in between otherwise", function()
			local third = CFrame.new(0, 10, 18)
			local eye = Vector3.new(0, 5.4, 0)
			local yaw, pitch = 0.4, -0.2
			t.expect(FirstPerson.compose(third, eye, yaw, pitch, 0, 0)).toBe(third)
			local first = FirstPerson.compose(third, eye, yaw, pitch, 0, 1)
			t.expect((first.Position - eye).Magnitude).toBeLessThan(1e-4)
			t.expect((first.LookVector - CameraMath.forward(yaw, pitch)).Magnitude).toBeLessThan(1e-4)
			local half = FirstPerson.compose(third, eye, yaw, pitch, 0, 0.5)
			local d = (half.Position - eye).Magnitude
			t.expect(d).toBeGreaterThan(0.1)
			t.expect(d).toBeLessThan((third.Position - eye).Magnitude)
		end)
	end)

	-- (2026-10-10, the user's reference video) the wide view, the lean and the head bob
	t.describe("FirstPerson feel", function()
		t.it("widens the FOV by FovExtra in first person, eased with the blend and capped", function()
			t.expect(FirstPerson.fov(82, 0)).toBe(82)
			t.expect(FirstPerson.fov(82, 1)).toBeCloseTo(math.min(82 + FIRST.FovExtra, FIRST.FovMaxHorizontal), 1e-6)
			t.expect(FirstPerson.fov(82, 0.5)).toBeCloseTo(82 + (FirstPerson.fov(82, 1) - 82) / 2, 1e-6)
			t.expect(FirstPerson.fov(100, 1)).toBeLessThan(FIRST.FovMaxHorizontal + 1e-6)
		end)

		-- (2026-11-05, user: first person "a bit slow like the camera ... speed it up a little to match Rivals") a faster
		-- look in first person, the RIVALS reference's ~80 degree vertical view, no roll into turns
		t.it("turns LookScale x faster in first person (eased with the blend), with a ~80 degree vertical view", function()
			t.expect(FIRST.LookScale).toBe(1.5)
			t.expect(FirstPerson.lookScale(0)).toBeNil()
			t.expect(FirstPerson.lookScale(1)).toBeCloseTo(FIRST.LookScale, 1e-9)
			t.expect(FirstPerson.lookScale(0.5)).toBeCloseTo(1 + (FIRST.LookScale - 1) / 2, 1e-9)
			t.expect(FIRST.LeanTurn).toBe(0)
			local vertical = CameraMath.horizontalToVerticalFov(FirstPerson.fov(82, 1), 16 / 9)
			t.expect(vertical).toBeGreaterThan(78)
			t.expect(vertical).toBeLessThan(82)
			local readable, source = pcall(function(): any
				return (CameraFolder :: any).Source
			end)
			if readable and type(source) == "string" then
				t.expect(string.find(source, 'lookScales.FirstPerson = if mode == "Follow" then FirstPerson.lookScale(firstPerson.Blend) else nil', 1, true)).never.toBeNil()
			end
		end)

		t.it("leans into a strafe and into a turn, never past LeanMax, without moving the aim", function()
			local yaw = 0
			local right = CameraMath.right(yaw)
			local strafeRight = FirstPerson.new()
			local feel
			for _ = 1, 120 do
				feel = FirstPerson.stepFeel(strafeRight, DT, right * FIRST.BobSpeed, yaw, false)
			end
			t.expect(math.deg(feel.Roll)).toBeCloseTo(-FIRST.LeanStrafe, 0.05) -- tilts right
			local turnLeft = FirstPerson.new()
			local turning = 0
			for _ = 1, 120 do
				turning += FIRST.LeanTurnRate * 2 * DT
				feel = FirstPerson.stepFeel(turnLeft, DT, Vector3.zero, turning, true)
			end
			t.expect(math.deg(feel.Roll)).toBeCloseTo(FIRST.LeanTurn, 0.05) -- tilts left
			local both = FirstPerson.new()
			turning = 0
			for _ = 1, 120 do
				turning -= FIRST.LeanTurnRate * 2 * DT
				feel = FirstPerson.stepFeel(both, DT, right * FIRST.BobSpeed * 3, turning, false)
			end
			t.expect(math.abs(math.deg(feel.Roll))).toBeLessThan(FIRST.LeanMax + 1e-3)
			local eye = Vector3.new(0, 3, 0)
			local plain = FirstPerson.compose(CFrame.identity, eye, 0.3, -0.1, 0, 1)
			local leaned = FirstPerson.compose(CFrame.identity, eye, 0.3, -0.1, 0, 1, { Roll = math.rad(6), Offset = Vector3.zero })
			t.expect((plain.LookVector - leaned.LookVector).Magnitude).toBeLessThan(1e-5)
			t.expect((plain.UpVector - leaned.UpVector).Magnitude).toBeGreaterThan(0.05)
		end)

		t.it("bobs the eye only while running on the ground, within BobHeight / BobSide", function()
			local state = FirstPerson.new()
			local lowest, widest = 0, 0
			for _ = 1, 240 do
				local feel = FirstPerson.stepFeel(state, DT, Vector3.new(0, 0, -FIRST.BobSpeed), 0, true)
				lowest = math.min(lowest, feel.Offset.Y)
				widest = math.max(widest, math.abs(feel.Offset.X))
			end
			-- (2026-11-11, first-person polish) the head bob x ViewFeelConfig.HeadBob.Scale (the first-person gun carries the steps)
			local bobScale = (require(ReplicatedStorage.Shared.Config.ViewFeelConfig) :: any).HeadBob.Scale :: number
			t.expect(-lowest).toBeGreaterThan(FIRST.BobHeight * 0.5 * bobScale)
			t.expect(-lowest).toBeLessThan(FIRST.BobHeight * bobScale + 1e-4)
			t.expect(widest).toBeLessThan(FIRST.BobSide * bobScale + 1e-4)
			local airborne = FirstPerson.new()
			local feel
			for _ = 1, 240 do
				feel = FirstPerson.stepFeel(airborne, DT, Vector3.new(0, 0, -FIRST.BobSpeed), 0, false)
			end
			t.expect(feel.Offset.Magnitude).toBeLessThan(1e-4)
		end)
	end)
end

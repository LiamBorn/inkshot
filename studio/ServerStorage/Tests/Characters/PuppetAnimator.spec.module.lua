--!strict
-- Tests for Shared/Characters/PuppetAnimator (Chat 18): state-driven visuals, events, visibility.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectMotion = require(ReplicatedStorage.Shared.Characters.InspectMotion)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)
local PuppetAnimator = require(ReplicatedStorage.Shared.Characters.PuppetAnimator)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ID = CharacterState.Id
local DT = 1 / 60
local HALF = 2.9

type Animator = PuppetAnimator.PuppetAnimator

local function input(state: number, feet: Vector3, isLocal: boolean?): PuppetAnimator.Input
	return {
		Dt = DT,
		HasRoot = true,
		RootCFrame = CFrame.new(feet + Vector3.new(0, HALF, 0)),
		FeetOffset = HALF,
		StateId = state,
		IsLocal = isLocal == true,
	}
end

local function hasEvent(anim: Animator, event: string): boolean
	return table.find(anim.Events, event :: any) ~= nil
end

-- Steps `frames` frames; returns true if `event` fired in any of them.
local function stepFor(anim: Animator, frames: number, make: (number) -> PuppetAnimator.Input, event: string?): boolean
	local seen = false
	for frame = 1, frames do
		anim:Step(make(frame))
		if event and hasEvent(anim, event) then
			seen = true
		end
	end
	return seen
end

return function(t: TestKit.Context)
	t.describe("form swap", function()
		t.it("switches the shown form in the same frame and animates the crossover", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			t.expect(anim.KidVisible).toBe(true)
			t.expect(anim.SquidVisible).toBe(false)

			anim:Step(input(ID.SquidDry, Vector3.zero))
			t.expect(anim.Shown).toBe("Squid")
			t.expect(hasEvent(anim, "FormChanged")).toBe(true)
			t.expect(anim.KidVisible).toBe(true) -- still dipping (gesture)
			t.expect(anim.SquidVisible).toBe(false) -- grows in after 0.045 s

			stepFor(anim, 5, function()
				return input(ID.SquidDry, Vector3.zero)
			end)
			t.expect(anim.SquidVisible).toBe(true)
			stepFor(anim, 30, function()
				return input(ID.SquidDry, Vector3.zero)
			end)
			t.expect(anim.KidVisible).toBe(false)
			t.expect(anim.SquidVisible).toBe(true)
			t.expect(anim.SquidScale.Y).toBeCloseTo(1, 0.02)
		end)

		t.it("re-toggling mid-gesture keeps both forms continuous", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			stepFor(anim, 4, function()
				return input(ID.SquidDry, Vector3.zero)
			end)
			local kidBefore, squidBefore = anim.KidScale.Y, anim.SquidScale.Y
			anim:Step(input(ID.KidGround, Vector3.zero))
			t.expect(math.abs(anim.KidScale.Y - kidBefore)).toBeLessThan(0.25)
			t.expect(math.abs(anim.SquidScale.Y - squidBefore)).toBeLessThan(0.25)
		end)
	end)

	t.describe("death and respawn", function()
		t.it("(death goo) swells a moment, then hides and fires Died once", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			local before = anim.KidScale.Y
			anim:Step(input(ID.Dead, Vector3.zero))
			t.expect(anim.Hidden).toBe(false) -- still shown: puffing up
			t.expect(hasEvent(anim, "Died")).toBe(false)
			local died, grew = 0, false
			for _ = 1, math.ceil((CharacterVisualConfig :: any).Death.SwellTime / DT) + 1 do
				anim:Step(input(ID.Dead, Vector3.zero))
				grew = grew or anim.KidScale.Y > before + 0.05
				if hasEvent(anim, "Died") then
					died += 1
				end
			end
			t.expect(grew).toBe(true)
			t.expect(died).toBe(1)
			t.expect(anim.Hidden).toBe(true)
			t.expect(anim.KidVisible).toBe(false)
			anim:Step(input(ID.Dead, Vector3.zero))
			t.expect(hasEvent(anim, "Died")).toBe(false)
		end)

		t.it("(death goo) pops at once without a root, and a respawn during the swell still fires Died", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:Step(input(ID.Dead, Vector3.zero))
			local rootless = input(ID.Dead, Vector3.zero)
			rootless.HasRoot = false
			anim:Step(rootless)
			t.expect(hasEvent(anim, "Died")).toBe(true)
			t.expect(anim.Hidden).toBe(true)
			local other = PuppetAnimator.new()
			other:Reset(ID.KidGround)
			other:Step(input(ID.KidGround, Vector3.zero))
			other:Step(input(ID.Dead, Vector3.zero))
			other:Step(input(ID.Respawning, Vector3.zero))
			t.expect(hasEvent(other, "Died")).toBe(true)
			t.expect(other.Hidden).toBe(true)
		end)

		t.it("(death goo) a submerged squid pops at once (no swell: the Dead state would surface it)", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidSwimming)
			anim:Step(input(ID.SquidSwimming, Vector3.zero))
			anim:Step(input(ID.Dead, Vector3.zero))
			t.expect(hasEvent(anim, "Died")).toBe(true)
			t.expect(anim.Hidden).toBe(true)
		end)

		t.it("pops back in with the spawn-protection flash after a respawn", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.Dead)
			anim:Step(input(ID.Dead, Vector3.zero))
			anim:Step(input(ID.Respawning, Vector3.zero))
			t.expect(anim.Hidden).toBe(true)
			anim:Step(input(ID.KidAir, Vector3.new(0, 18, 0)))
			t.expect(hasEvent(anim, "Spawned")).toBe(true)
			t.expect(anim.KidScale.Y).toBeLessThan(0.5) -- popping in from nothing
			local flashes, dark = 0, 0
			local frames = math.floor(CharacterVisualConfig.Spawn.FlashDuration / DT) - 2
			for _ = 1, frames do
				anim:Step(input(ID.KidAir, Vector3.new(0, 18, 0)))
				if anim.Flash then
					flashes += 1
				else
					dark += 1
				end
			end
			t.expect(flashes).toBeGreaterThan(10)
			t.expect(dark).toBeGreaterThan(10)
			stepFor(anim, 20, function()
				return input(ID.KidAir, Vector3.new(0, 18, 0))
			end)
			t.expect(anim.Flash).toBe(false)
			t.expect(anim.KidScale.Y).toBeCloseTo(1, 0.05)
		end)

		t.it("shows the first state of a new binding without a pop or a flash", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			t.expect(anim.KidVisible).toBe(true)
			t.expect(anim.KidScale.Y).toBeCloseTo(1, 1e-6)
			t.expect(anim.Flash).toBe(false)
			t.expect(#anim.Events).toBe(0)
		end)

		t.it("PlaySpawn between frames pops and flashes on the next Step", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidAir)
			anim:PlaySpawn(true)
			anim:Step(input(ID.KidAir, Vector3.new(0, 18, 0)))
			t.expect(hasEvent(anim, "Spawned")).toBe(true)
			t.expect(anim.KidScale.Y).toBeLessThan(0.5)
			t.expect(anim.Flash).toBe(true)
		end)

		t.it("hides when the root is missing", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			local missing = input(ID.KidGround, Vector3.zero)
			missing.HasRoot = false
			anim:Step(missing)
			t.expect(anim.Hidden).toBe(true)
			t.expect(anim.KidVisible).toBe(false)
		end)

		t.it("follows the replicated SpawnProtected flag exactly (6 Hz, starts on)", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:SetSpawnProtected(false)
			anim:Step(input(ID.KidGround, Vector3.zero))
			t.expect(anim.Flash).toBe(false)
			anim:SetSpawnProtected(true)
			anim:Step(input(ID.KidGround, Vector3.zero))
			t.expect(anim.Flash).toBe(true)
			local toggles, last = 0, true
			for _ = 1, 60 do -- one second at 60 fps: 6 on/off periods = 12 toggles
				anim:Step(input(ID.KidGround, Vector3.zero))
				if anim.Flash ~= last then
					toggles += 1
					last = anim.Flash
				end
			end
			t.expect(toggles).toBeGreaterThanOrEqual(11)
			t.expect(toggles).toBeLessThanOrEqual(12)
			anim:SetSpawnProtected(false)
			anim:Step(input(ID.KidGround, Vector3.zero))
			t.expect(anim.Flash).toBe(false)
		end)
	end)

	t.describe("avatar shape (posed, never scaled)", function()
		t.it("reports presence and stretch separately and feeds the stretch to the kid pose", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			t.expect(anim.KidPresence).toBeCloseTo(1, 1e-6)
			t.expect(anim.KidStretch).toBeCloseTo(1, 1e-6)
			t.expect(anim.Kid.Stretch).toBeCloseTo(0, 1e-6)
			anim:TriggerJump()
			local peak = 0
			for _ = 1, 8 do
				anim:Step(input(ID.KidAir, Vector3.zero))
				peak = math.max(peak, anim.Kid.Stretch)
			end
			t.expect(peak).toBeGreaterThan(0.03) -- jump stretch
			-- kid -> squid: the kid flattens (squash) and its presence runs out
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			local lowest, minPresence = 0, 1
			for _ = 1, 6 do
				anim:Step(input(ID.SquidDry, Vector3.zero))
				lowest = math.min(lowest, anim.Kid.Stretch)
				minPresence = math.min(minPresence, anim.KidPresence)
			end
			t.expect(lowest).toBeLessThan(-0.1)
			t.expect(minPresence).toBeLessThan(0.05)
		end)

		t.it("uses the avatar's roll pivot", function()
			local anim = PuppetAnimator.new()
			anim.RollPivotHeight = 2.2
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			for _ = 1, 9 do -- half-way through the 0.3 s roll the tumble is ~180 degrees
				anim:Step(input(ID.DodgeRoll, Vector3.zero))
			end
			-- rotated about a pivot 2.2 studs up, the form origin rises toward 2 * 2.2
			t.expect(anim.KidBase.Y).toBeGreaterThan(2.2)
		end)
	end)

	t.describe("jump and landing", function()
		t.it("detects a jump from upward root speed and not a walk-off", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			local jumped = stepFor(anim, 10, function(frame)
				return input(ID.KidAir, Vector3.new(0, 30 * frame * DT, 0))
			end, "Jumped")
			t.expect(jumped).toBe(true)

			local walker = PuppetAnimator.new()
			walker:Reset(ID.KidGround)
			walker:Step(input(ID.KidGround, Vector3.zero))
			local walkJumped = stepFor(walker, 30, function(frame)
				return input(ID.KidAir, Vector3.new(0, -5 * frame * DT, -24 * frame * DT))
			end, "Jumped")
			t.expect(walkJumped).toBe(false)
		end)

		t.it("lands with the fall speed and crouches", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidAir)
			anim:Step(input(ID.KidAir, Vector3.new(0, 20, 0)))
			local y = 20
			for _ = 1, 20 do
				y -= 50 * DT
				anim:Step(input(ID.KidAir, Vector3.new(0, y, 0)))
			end
			local landed = stepFor(anim, 6, function()
				return input(ID.KidGround, Vector3.new(0, y, 0))
			end, "Landed")
			t.expect(landed).toBe(true)
			t.expect(anim.Kid.Crouch).toBeGreaterThan(0.2)
		end)

		t.it("waits for a remote root that is still falling when the state says grounded", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidAir)
			local y = 30
			anim:Step(input(ID.KidAir, Vector3.new(0, y, 0)))
			for _ = 1, 15 do
				y -= 60 * DT
				anim:Step(input(ID.KidAir, Vector3.new(0, y, 0)))
			end
			-- state arrives early: grounded while the interpolated root keeps falling
			local early = stepFor(anim, 4, function()
				y -= 60 * DT
				return input(ID.KidGround, Vector3.new(0, y, 0))
			end, "Landed")
			t.expect(early).toBe(false)
			local landedFrame = nil
			for frame = 1, 10 do
				anim:Step(input(ID.KidGround, Vector3.new(0, y, 0)))
				if hasEvent(anim, "Landed") then
					landedFrame = frame
					t.expect(anim.EventData.LandSpeed).toBeGreaterThan(40)
					break
				end
			end
			t.expect(landedFrame).never.toBeNil()
			t.expect(landedFrame :: number).toBeLessThanOrEqual(3)
		end)

		t.it("does not play a jump twice when the local controller reported it", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:TriggerJump() -- between frames (MovementController.Jumped): reported by the next Step
			anim:Step(input(ID.KidAir, Vector3.new(0, 30 * DT, 0)))
			t.expect(hasEvent(anim, "Jumped")).toBe(true)
			local again = stepFor(anim, 10, function(frame)
				return input(ID.KidAir, Vector3.new(0, 30 * frame * DT, 0))
			end, "Jumped")
			t.expect(again).toBe(false)
		end)
	end)

	t.describe("visibility while submerged", function()
		t.it("remote viewers see only the mound over a swimmer", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidSwimming)
			stepFor(anim, 3, function(frame)
				return input(ID.SquidSwimming, Vector3.new(0, 0, -40 * frame * DT))
			end)
			t.expect(anim.SquidVisible).toBe(false)
			t.expect(anim.MoundVisible).toBe(true)
			t.expect(anim.MoundLength).toBeGreaterThan(CharacterVisualConfig.Visibility.MoundBaseLength)
		end)

		t.it("the local player sees a ghost under the surface", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidSwimming)
			stepFor(anim, 3, function()
				return input(ID.SquidSwimming, Vector3.zero, true)
			end)
			t.expect(anim.SquidVisible).toBe(true)
			t.expect(anim.SquidGhost).toBe(true)
			t.expect((anim.SquidBase * CFrame.new(0, 1.12, 0)).Y).toBeLessThan(0) -- body below the floor
		end)

		t.it("wall swimmers are inset with their eyes hidden for remote viewers, no mound", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidWallSwimming)
			local wallInput = input(ID.SquidWallSwimming, Vector3.new(0, 4, 0))
			wallInput.WallPoint = Vector3.new(0, 5, -1.5)
			wallInput.WallNormal = Vector3.new(0, 0, 1)
			anim:Step(wallInput)
			t.expect(anim.SquidVisible).toBe(true)
			t.expect(anim.SquidEyesHidden).toBe(true)
			t.expect(anim.MoundVisible).toBe(false)
			t.expect(anim.SquidGhost).toBe(false)
		end)
	end)

	t.describe("locomotion and actions", function()
		t.it("runs a gait cycle at run speed", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			local phases: { number } = {}
			stepFor(anim, 60, function(frame)
				return input(ID.KidGround, Vector3.new(0, 0, -24 * frame * DT))
			end)
			t.expect(anim.Kid.Speed).toBeCloseTo(24, 0.5)
			for frame = 61, 64 do
				anim:Step(input(ID.KidGround, Vector3.new(0, 0, -24 * frame * DT)))
				table.insert(phases, anim.Kid.GaitPhase)
			end
			t.expect(phases[2]).never.toBeCloseTo(phases[1], 1e-6)
			t.expect(anim.Kid.LeanForward).toBeGreaterThan(0.05)
		end)

		t.it("hops a dry squid and advances the hop with distance", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.SquidDry)
			stepFor(anim, 40, function(frame)
				return input(ID.SquidDry, Vector3.new(0, 0, -11.6 * frame * DT))
			end)
			t.expect(anim.Squid.Moving).toBeGreaterThan(0.9)
			t.expect(anim.Squid.Mode).toBe("Ground")
		end)

		t.it("raises the weapon after a shot and lowers it after the hold time", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:PlayAction("Fire")
			stepFor(anim, 15, function()
				return input(ID.KidGround, Vector3.zero)
			end)
			t.expect(anim.Kid.AimBlend).toBeGreaterThan(0.9)
			stepFor(anim, 60, function()
				return input(ID.KidGround, Vector3.zero)
			end)
			t.expect(anim.Kid.AimBlend).toBeLessThan(0.1)
		end)

		t.it("plays the dodge roll over its duration", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:Step(input(ID.DodgeRoll, Vector3.new(0, 0, -0.6)))
			local progress = anim.Kid.Roll
			t.expect(progress).toBeGreaterThanOrEqual(0)
			stepFor(anim, 30, function()
				return input(ID.DodgeRoll, Vector3.new(0, 0, -0.6))
			end)
			t.expect(anim.Kid.Roll).toBeCloseTo(1, 1e-9)
			anim:Step(input(ID.KidGround, Vector3.new(0, 0, -0.6)))
			t.expect(anim.Kid.Roll).toBe(-1)
		end)

		t.it("flinches away from the attacker and settles", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:PlayAction("Flinch", { Amount = 35, From = Vector3.new(0, 3, -20) }) -- hit from the front
			stepFor(anim, 4, function()
				return input(ID.KidGround, Vector3.zero)
			end)
			t.expect(anim.Kid.Flinch).toBeGreaterThan(0.05) -- torso knocked back
			stepFor(anim, 120, function()
				return input(ID.KidGround, Vector3.zero)
			end)
			t.expect(math.abs(anim.Kid.Flinch)).toBeLessThan(0.01)
		end)

		t.it("smooths a curb visually (INKWAVE smoothY) but follows a ramp", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			stepFor(anim, 30, function(frame)
				return input(ID.KidGround, Vector3.new(0, 0, -10 * frame * DT))
			end)
			local z = -10 * 31 * DT
			anim:Step(input(ID.KidGround, Vector3.new(0, 1, z))) -- 1-stud step up in one frame
			t.expect(anim.KidBase.Y).toBeLessThan(anim.Feet.Y - 0.8) -- absorbed: the body lags below
			stepFor(anim, 30, function(frame)
				return input(ID.KidGround, Vector3.new(0, 1, z - 10 * frame * DT))
			end)
			t.expect(anim.KidBase.Y).toBeCloseTo(anim.Feet.Y, 0.02) -- sprung back
			local ramp = PuppetAnimator.new()
			ramp:Reset(ID.KidGround)
			local worstLag = 0
			for frame = 1, 60 do
				ramp:Step(input(ID.KidGround, Vector3.new(0, 0.3 * frame, -18 * frame * DT)))
				if frame > 12 then
					worstLag = math.max(worstLag, math.abs(ramp.KidBase.Y - ramp.Feet.Y))
				end
			end
			t.expect(worstLag).toBeLessThan(0.1)
		end)

		t.it("ignores a teleport (no velocity spike, no events)", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:Step(input(ID.KidGround, Vector3.new(500, 0, 0)))
			t.expect(anim.Velocity.Magnitude).toBeLessThan(1e-6)
			t.expect(#anim.Events).toBe(0)
		end)
	end)

	-- (2026-10-10, gun inspect; stream A) "Inspect" / "InspectEnd": the inspect's own timed state and hold.
	t.describe("gun inspect", function()
		local function idle(anim: Animator, frames: number)
			stepFor(anim, frames, function()
				return input(ID.KidGround, Vector3.zero, true)
			end)
		end
		local function fresh(): Animator
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero, true))
			return anim
		end
		local function turned(anim: Animator): boolean
			return anim.Kid.InspectGun ~= CFrame.identity
		end
		local function playing(anim: Animator): boolean
			local active = anim:GetInspect()
			return active
		end
		local CANCEL_FRAMES = math.ceil(InspectConfig.CancelBlend / DT) + 1

		t.it("raises the arm and turns the gun with its own hold, never the zoom / charge hold", function()
			local anim = fresh()
			t.expect(turned(anim)).toBe(false)
			anim:PlayAction("Inspect")
			idle(anim, 30) -- 0.5 s: the first side
			t.expect(anim.Kid.AimBlend).toBeGreaterThan(0.95)
			t.expect(anim.Kid.AimPitch).toBeGreaterThan(0.8)
			t.expect(turned(anim)).toBe(true)
			t.expect(anim._aimHeld).toBe(false)
			local active, elapsed = anim:GetInspect()
			t.expect(active).toBe(true)
			t.expect(elapsed).toBeCloseTo(0.5, 0.02)
			anim:PlayAction("InspectEnd")
			idle(anim, 60)
			t.expect(anim._aimHeld).toBe(false)
			t.expect(anim.Kid.AimBlend).toBeLessThan(0.1) -- nothing holds the arm up afterwards
			-- a zoom / charge hold set by WeaponController survives an inspect untouched
			local held = fresh()
			held:PlayAction("AimStart")
			held:PlayAction("Inspect")
			idle(held, 20)
			held:PlayAction("InspectEnd", { Snap = true })
			idle(held, 5)
			t.expect(held._aimHeld).toBe(true)
			t.expect(held.Kid.AimBlend).toBeGreaterThan(0.95)
		end)

		t.it("Fire ends it at once: the gun is in the hold this frame, the arm on the aim", function()
			local anim = fresh()
			anim:PlayAction("Inspect")
			idle(anim, 60)
			t.expect(turned(anim)).toBe(true)
			-- (2026-10-10, first person) the view gun's pose plays with it and snaps back with it
			t.expect(anim.Kid.InspectView ~= CFrame.identity).toBe(true)
			anim:PlayAction("Fire")
			t.expect(turned(anim)).toBe(false)
			t.expect(anim.Kid.InspectView == CFrame.identity).toBe(true)
			t.expect(playing(anim)).toBe(false)
			idle(anim, 1)
			t.expect(turned(anim)).toBe(false)
			t.expect(anim.Kid.AimBlend).toBeGreaterThan(0.9)
			t.expect(anim.Kid.AimPitch).toBeCloseTo(0, 1e-9) -- the player's aim (none here), not the inspect's
		end)

		t.it("InspectEnd fades over CancelBlend, Snap ends it at once, and nothing playing is a no-op", function()
			local anim = fresh()
			anim:PlayAction("Inspect")
			idle(anim, 60)
			anim:PlayAction("InspectEnd")
			t.expect(playing(anim)).toBe(false)
			idle(anim, 1)
			t.expect(turned(anim)).toBe(true) -- still fading
			idle(anim, CANCEL_FRAMES)
			t.expect(turned(anim)).toBe(false)
			local snapped = fresh()
			snapped:PlayAction("Inspect")
			idle(snapped, 60)
			snapped:PlayAction("InspectEnd", { Snap = true })
			idle(snapped, 1)
			t.expect(turned(snapped)).toBe(false)
			local still = fresh()
			still:PlayAction("InspectEnd")
			still:PlayAction("InspectEnd", { Snap = true })
			idle(still, 1)
			t.expect(turned(still)).toBe(false)
			t.expect(playing(still)).toBe(false)
			t.expect(still.Kid.AimBlend).toBeLessThan(1e-6)
		end)

		t.it("ends with the ability to fire: a squid fades it out, death snaps it", function()
			local anim = fresh()
			anim:PlayAction("Inspect")
			idle(anim, 60)
			anim:Step(input(ID.SquidDry, Vector3.zero, true))
			t.expect(playing(anim)).toBe(false)
			stepFor(anim, 30, function()
				return input(ID.SquidDry, Vector3.zero, true)
			end)
			t.expect(turned(anim)).toBe(false)
			stepFor(anim, 30, function()
				return input(ID.KidGround, Vector3.zero, true)
			end)
			t.expect(turned(anim)).toBe(false) -- back in kid form: the hold, no leftover turn
			local dead = fresh()
			dead:PlayAction("Inspect")
			idle(dead, 60)
			dead:Step(input(ID.Dead, Vector3.zero, true))
			t.expect(playing(dead)).toBe(false)
			t.expect(turned(dead)).toBe(false)
		end)

		t.it("ends on the actions that use the arms or the gun", function()
			for _, action in { "Fire", "Flick", "AimStart", "ThrowWindup", "Dodge", "SpecialLeap", "SpecialSlam" } do
				local anim = fresh()
				anim:PlayAction("Inspect")
				idle(anim, 30)
				anim:PlayAction(action :: any)
				t.expect(playing(anim)).toBe(false)
			end
			-- moving, landing, aiming around and taking hits do not end it
			local anim = fresh()
			anim:PlayAction("Inspect")
			anim:PlayAction("Flinch", { Amount = 40 })
			anim:PlayAction("AimEnd")
			stepFor(anim, 30, function(frame)
				return input(ID.KidGround, Vector3.new(0, 0, -20 * frame * DT), true)
			end)
			t.expect(playing(anim)).toBe(true)
		end)

		t.it("Elapsed starts it part-way; re-sending one time holds that exact pose", function()
			local anim = fresh()
			anim:PlayAction("Inspect", { Elapsed = 1.0 })
			local active, elapsed = anim:GetInspect()
			t.expect(active).toBe(true)
			t.expect(elapsed).toBe(1.0)
			for _ = 1, 40 do
				anim:PlayAction("Inspect", { Elapsed = 1.2 })
				anim:Step(input(ID.KidGround, Vector3.zero, true))
			end
			local want = InspectMotion.sample(1.2)
			t.expect(anim.Kid.InspectGun == want.Gun).toBe(true)
			t.expect(anim.Kid.AimPitch).toBeCloseTo(want.AimPitch, 1e-6)
			t.expect(anim.Kid.AimYaw).toBeCloseTo(want.AimYaw, 1e-6)
			local _, held = anim:GetInspect()
			t.expect(held).toBeCloseTo(1.2 + DT, 1e-6)
		end)

		t.it("a restart (Elapsed 0) glides from the pose on screen instead of dropping the arm", function()
			local anim = fresh()
			anim:PlayAction("Inspect")
			idle(anim, 90)
			anim:PlayAction("Inspect", { Elapsed = 0 })
			local lowest = math.huge
			for _ = 1, 30 do
				anim:Step(input(ID.KidGround, Vector3.zero, true))
				lowest = math.min(lowest, anim.Kid.AimBlend)
			end
			t.expect(lowest).toBeGreaterThan(0.6) -- (lead) the re-lift dips to ~0.7, never down to the carry pose
			local active, elapsed = anim:GetInspect()
			t.expect(active).toBe(true)
			t.expect(elapsed).toBeCloseTo(0.5, 0.02)
		end)

		t.it("plays out by itself and ends exactly in the hold; Reset forgets it", function()
			local anim = fresh()
			anim:PlayAction("Inspect")
			idle(anim, math.ceil(InspectConfig.Duration / DT) + 2)
			t.expect(playing(anim)).toBe(false)
			t.expect(turned(anim)).toBe(false)
			idle(anim, 30)
			t.expect(anim.Kid.AimBlend).toBeLessThan(0.1)
			anim:PlayAction("Inspect", { Elapsed = InspectConfig.Duration + 1 }) -- already over: nothing plays
			t.expect(playing(anim)).toBe(false)
			anim:PlayAction("Inspect")
			idle(anim, 20)
			anim:Reset(ID.KidGround)
			t.expect(playing(anim)).toBe(false)
			t.expect(turned(anim)).toBe(false)
		end)
	end)

	-- (2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md §5-§6) "Inspect" { Preset, Weapon, Hold, Sway }
	t.describe("the Showcase inspect", function()
		local SHOW = InspectConfig.Showcase
		local function idle(anim: Animator, frames: number)
			stepFor(anim, frames, function()
				return input(ID.KidGround, Vector3.zero, true)
			end)
		end
		local function fresh(): Animator
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero, true))
			return anim
		end

		t.it("plays the gun's preset: the chest hold comes up, the gun turns in the hand, the head tips to it", function()
			local anim = fresh()
			local kid = anim.Kid
			t.expect(kid.InspectShow).toBe(0)
			t.expect(kid.InspectFade).toBe(0)
			t.expect(kid.InspectPreset).toBe("")
			anim:PlayAction("Inspect", { Elapsed = 0, Preset = "Rifle", Weapon = "InkAK" })
			idle(anim, 72) -- 1.2 s in: the left side
			local active, elapsed = anim:GetInspect()
			t.expect(active).toBe(true)
			t.expect(elapsed).toBeCloseTo(1.2, 0.02)
			t.expect(kid.InspectPreset).toBe("Rifle")
			t.expect(kid.InspectFade).toBe(1)
			t.expect(kid.InspectShow).toBeCloseTo(1, 1e-6)
			t.expect(kid.InspectWeight).toBeCloseTo(1, 1e-6)
			t.expect(kid.InspectElapsed).toBeCloseTo(1.2 - DT, 1e-6) -- the time this frame's pose was sampled at
			t.expect(kid.InspectLook).toBeCloseTo(SHOW.Chest.HeadTip, 1e-6)
			t.expect(kid.InspectLeft).toBeCloseTo(1, 1e-3)
			t.expect(kid.InspectGun ~= CFrame.identity).toBe(true)
			t.expect(kid.InspectGun.Position.Magnitude).toBeLessThan(1e-5)
			t.expect(kid.InspectView == CFrame.identity).toBe(true) -- the first-person rig plays the motion itself
			local weight, gun = InspectShow.third("Rifle", kid.InspectElapsed, "InkAK")
			t.expect(weight).toBeCloseTo(1, 1e-6)
			t.expect(kid.InspectGun == gun).toBe(true)
			t.expect(kid.AimBlend).toBeGreaterThan(0.99)
			t.expect(kid.AimPitch).toBeCloseTo(SHOW.Chest.AimPitch, 1e-6)
			t.expect(kid.AimYaw).toBeCloseTo(SHOW.Chest.AimYaw, 1e-6)
		end)

		t.it("Hold pins the clock where the sender puts it; without it the animator's own clock runs", function()
			local anim = fresh()
			for _ = 1, 40 do
				anim:PlayAction("Inspect", { Elapsed = 1.5, Preset = "Long", Weapon = "InkSniper", Hold = true, Sway = 0.6, SwayT = 2 })
				anim:Step(input(ID.KidGround, Vector3.zero, true))
			end
			local _, held = anim:GetInspect()
			t.expect(held).toBe(1.5) -- pinned: it did not move on
			t.expect(anim.Kid.InspectElapsed).toBe(1.5)
			t.expect(anim.Kid.InspectPreset).toBe("Long")
			t.expect(anim.Kid.InspectSway).toBe(0.6)
			t.expect(anim.Kid.InspectSwayT).toBe(2)
			-- one pinned action is enough: the clock stands until the sender moves it
			idle(anim, 30)
			t.expect(select(2, anim:GetInspect())).toBe(1.5)
			-- the sender stops holding: it runs on from there
			anim:PlayAction("Inspect", { Elapsed = 1.5, Preset = "Long", Weapon = "InkSniper" })
			idle(anim, 30)
			t.expect(select(2, anim:GetInspect())).toBeCloseTo(2.0, 0.02)
			t.expect(anim.Kid.InspectSway).toBe(0)
		end)

		t.it("lasts as long as its preset, then ends exactly in the hold", function()
			for _, name in { "Rifle", "Long", "Heavy", "Pistol" } do
				local anim = fresh()
				local duration = InspectShow.Presets[name].Duration
				t.expect(duration).toBeGreaterThan(InspectConfig.Duration + 1)
				anim:PlayAction("Inspect", { Preset = name, Weapon = "InkAK" })
				idle(anim, math.floor((InspectConfig.Duration + 0.5) / DT))
				t.expect((anim:GetInspect())).toBe(true) -- still playing where the Classic 3 s would be over
				idle(anim, math.ceil((duration - InspectConfig.Duration - 0.5) / DT) + 3)
				t.expect((anim:GetInspect())).toBe(false)
				t.expect(anim.Kid.InspectGun == CFrame.identity).toBe(true)
				t.expect(anim.Kid.InspectShow).toBe(0)
				t.expect(anim.Kid.InspectFade).toBe(0)
				t.expect(anim.Kid.InspectPreset).toBe("")
				idle(anim, 30)
				t.expect(anim.Kid.AimBlend).toBeLessThan(0.1)
			end
		end)

		t.it("a blended end fades the first-person motion out over Showcase.CancelBlend; a snap clears it at once", function()
			local anim = fresh()
			anim:PlayAction("Inspect", { Preset = "Rifle", Weapon = "InkAK" })
			idle(anim, 90)
			anim:PlayAction("InspectEnd")
			t.expect((anim:GetInspect())).toBe(false)
			idle(anim, 1)
			local fade = anim.Kid.InspectFade
			t.expect(fade).toBeGreaterThan(0)
			t.expect(fade).toBeLessThan(1)
			t.expect(anim.Kid.InspectPreset).toBe("Rifle") -- the rig still knows what it fades out of
			local last = fade
			for _ = 1, math.ceil(SHOW.CancelBlend / DT) + 1 do
				anim:Step(input(ID.KidGround, Vector3.zero, true))
				t.expect(anim.Kid.InspectFade).toBeLessThanOrEqual(last)
				last = anim.Kid.InspectFade
			end
			t.expect(anim.Kid.InspectFade).toBe(0)
			t.expect(anim.Kid.InspectPreset).toBe("")
			t.expect(anim.Kid.InspectGun == CFrame.identity).toBe(true)
			-- a snap (a shot): everything at rest on that frame
			local shot = fresh()
			shot:PlayAction("Inspect", { Preset = "Pistol", Weapon = "InkPistol" })
			idle(shot, 90)
			shot:PlayAction("Fire")
			t.expect(shot.Kid.InspectFade).toBe(0)
			t.expect(shot.Kid.InspectShow).toBe(0)
			t.expect(shot.Kid.InspectPreset).toBe("")
			t.expect(shot.Kid.InspectGun == CFrame.identity).toBe(true)
		end)

		t.it("a restart keeps the gun up; no preset (or one nobody knows) is the Classic motion again", function()
			local anim = fresh()
			anim:PlayAction("Inspect", { Preset = "Heavy", Weapon = "InkRPG" })
			idle(anim, 120)
			anim:PlayAction("Inspect", { Elapsed = 0, Preset = "Heavy", Weapon = "InkRPG" })
			local lowest = math.huge
			for _ = 1, 30 do
				anim:Step(input(ID.KidGround, Vector3.zero, true))
				lowest = math.min(lowest, anim.Kid.InspectShow)
			end
			t.expect(lowest).toBeGreaterThan(0.5) -- the chest hold never drops on a restart
			anim:PlayAction("Inspect", { Elapsed = 0 }) -- the Classic motion (Style "Classic", or a sender without presets)
			idle(anim, 30)
			t.expect(anim.Kid.InspectPreset).toBe("")
			t.expect(anim.Kid.InspectShow).toBe(0)
			t.expect(anim.Kid.InspectFade).toBe(0)
			t.expect(anim.Kid.InspectView ~= CFrame.identity).toBe(true) -- the Classic first-person turn is back
			local odd = fresh()
			odd:PlayAction("Inspect", { Preset = "NoSuchPreset" })
			idle(odd, 30)
			t.expect(odd.Kid.InspectPreset).toBe("")
			t.expect(odd.Kid.InspectView ~= CFrame.identity).toBe(true)
		end)
	end)
end

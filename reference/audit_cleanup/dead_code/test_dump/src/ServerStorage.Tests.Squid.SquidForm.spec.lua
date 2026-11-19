--!strict
--[[
	SquidForm specs: the kid <-> squid decision (INKWAVE §4.1 "most recent press wins" against fire,
	the fire buffer, weapon-busy and lock blocks; hold vs toggle lives in InputController) and the
	emerge delay. Fake clocks only.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SquidForm = require(ReplicatedStorage.Shared.Movement.SquidForm)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MOVEMENT = PlayerConfig.Movement
local NEVER = -math.huge

local function inputs(overrides: { [string]: any }?): SquidForm.Inputs
	local base: SquidForm.Inputs = {
		SquidHeld = false,
		FireHeld = false,
		LastSquidPress = NEVER,
		LastFirePress = NEVER,
		WeaponBusy = false,
		Blocked = false,
		Now = 10,
	}
	local changes: { [string]: any } = overrides or {}
	for key, value in changes do
		(base :: any)[key] = value
	end
	return base
end

return function(t: TestKit.Context)
	t.describe("form decision", function()
		t.it("is a squid exactly while the squid input is held (hold by default)", function()
			t.expect(SquidForm.WantsSquid(inputs({ SquidHeld = true, LastSquidPress = 9 }))).toBe(true)
			t.expect(SquidForm.WantsSquid(inputs({ SquidHeld = false, LastSquidPress = 9 }))).toBe(false)
		end)

		t.it("lets a later fire press win over a held squid, then drops back after the fire buffer", function()
			-- Squid held since t=9, fire pressed at t=10 and still held: kid (to shoot).
			local state = inputs({ SquidHeld = true, LastSquidPress = 9, FireHeld = true, LastFirePress = 10, Now = 10.5 })
			t.expect(SquidForm.FireWins(state)).toBe(true)
			t.expect(SquidForm.WantsSquid(state)).toBe(false)
			-- Fire released at 10.05: still kid inside the fire buffer...
			state.FireHeld = false
			state.Now = 10 + MOVEMENT.FireBuffer - 0.01
			t.expect(SquidForm.WantsSquid(state)).toBe(false)
			-- ...and straight back to squid once it expired, while squid is still held.
			state.Now = 10 + MOVEMENT.FireBuffer + 0.01
			t.expect(SquidForm.WantsSquid(state)).toBe(true)
		end)

		t.it("lets a later squid press win over a held fire", function()
			local state = inputs({ SquidHeld = true, LastSquidPress = 10.2, FireHeld = true, LastFirePress = 10, Now = 10.3 })
			t.expect(SquidForm.FireWins(state)).toBe(false)
			t.expect(SquidForm.WantsSquid(state)).toBe(true)
		end)

		t.it("treats a same-instant press as fire (fire >= squid)", function()
			local state = inputs({ SquidHeld = true, LastSquidPress = 10, FireHeld = true, LastFirePress = 10, Now = 10 })
			t.expect(SquidForm.WantsSquid(state)).toBe(false)
		end)

		t.it("is blocked by a busy weapon and by locks / server-owned states", function()
			t.expect(SquidForm.WantsSquid(inputs({ SquidHeld = true, LastSquidPress = 9, WeaponBusy = true }))).toBe(false)
			t.expect(SquidForm.WantsSquid(inputs({ SquidHeld = true, LastSquidPress = 9, Blocked = true }))).toBe(false)
		end)

		t.it("ignores an old fire press that is neither held nor buffered", function()
			local state = inputs({ SquidHeld = true, LastSquidPress = 5, LastFirePress = 9, Now = 10 })
			t.expect(SquidForm.FireWins(state)).toBe(false)
			t.expect(SquidForm.WantsSquid(state)).toBe(true)
		end)
	end)

	t.describe("emerge delay", function()
		t.it("holds the first shot for EmergeDelay after squid -> kid, and never for a kid that was never a squid", function()
			local tracker = SquidForm.newTracker()
			t.expect(SquidForm.EmergeRemaining(tracker, 1)).toBe(0)
			t.expect(SquidForm.Note(tracker, "Squid", 2)).toBe(true)
			t.expect(SquidForm.EmergeRemaining(tracker, 2.5)).toBe(MOVEMENT.EmergeDelay) -- squids never fire
			t.expect(SquidForm.Note(tracker, "Kid", 3)).toBe(true)
			t.expect(SquidForm.EmergeRemaining(tracker, 3)).toBeCloseTo(MOVEMENT.EmergeDelay, 1e-9)
			t.expect(SquidForm.EmergeRemaining(tracker, 3 + MOVEMENT.EmergeDelay / 2)).toBeCloseTo(MOVEMENT.EmergeDelay / 2, 1e-9)
			t.expect(SquidForm.EmergeRemaining(tracker, 3 + MOVEMENT.EmergeDelay + 1e-6)).toBe(0)
			t.expect(tracker.ChangedAt).toBe(3)
		end)

		t.it("reports only real changes", function()
			local tracker = SquidForm.newTracker()
			t.expect(SquidForm.Note(tracker, "Kid", 1)).toBe(false)
			t.expect(SquidForm.Note(tracker, "Squid", 1)).toBe(true)
			t.expect(SquidForm.Note(tracker, "Squid", 2)).toBe(false)
			t.expect(tracker.ChangedAt).toBe(1)
		end)
	end)
end

--!strict
-- InputCamera/FlagCarry (2026-10-16, GameplayHUDNew HUD, input session; reference/gameplay_hud_new/PLAN.md D6 / D7 / D8,
-- build/input/CHANGES.md): InputController.FlagCarry reads the carried CTF flag from ObjectiveUpdated payloads and turns
-- B into RequestObjectiveAction "DropFlag" (one request per carry, nothing outside a live phase, nothing with the
-- HudNewInput switch off); KeyHints names the new HUD's keys (X Special, Menu K, Drop = Emote's key, Z unbound SOON).
-- Pure: the environment (combatant id, phase, clock, sender, switch) is faked; nothing is sent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local FlagCarry = require(Controllers.InputController.FlagCarry)
local KeyHints = require(Controllers.UIController.MatchHud.KeyHints)

local ME = 7
local OTHER = 9

local function update(id: string, status: string, carrier: number?): any
	return { ObjectiveId = id, Kind = "Flag", State = { Kind = "Flag", TeamId = 2, Status = status, CarrierId = carrier } }
end

type Rig = { sent: { any }, changes: { boolean }, clock: number, live: boolean, enabled: boolean, me: number? }

local function rig(): Rig
	local state: Rig = { sent = {}, changes = {}, clock = 100, live = true, enabled = true, me = ME }
	FlagCarry.Reset()
	FlagCarry.SetEnvironment({
		CombatantId = function(): number?
			return state.me
		end,
		IsLive = function(): boolean
			return state.live
		end,
		Now = function(): number
			return state.clock
		end,
		Send = function(payload)
			table.insert(state.sent, payload)
		end,
		Enabled = function(): boolean
			return state.enabled
		end,
	})
	return state
end

return function(t: TestKit.Context)
	local connection: any = nil

	t.afterEach(function()
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		FlagCarry.SetEnvironment(nil)
		FlagCarry.Reset()
	end)

	t.describe("FlagCarry pure helpers", function()
		t.it("folds ObjectiveUpdated payloads and finds the carrier", function()
			local flags: FlagCarry.Flags = {}
			t.expect(FlagCarry.apply(flags, update("Flag2", "Home", nil))).toBe(true)
			t.expect(FlagCarry.apply(flags, update("Flag2", "Home", nil))).toBe(false) -- nothing changed
			t.expect(FlagCarry.carriedBy(flags, ME)).toBeNil()
			t.expect(FlagCarry.apply(flags, update("Flag2", "Carried", ME))).toBe(true)
			t.expect(FlagCarry.carriedBy(flags, ME)).toBe("Flag2")
			t.expect(FlagCarry.carriedBy(flags, OTHER)).toBeNil()
			t.expect(FlagCarry.carriedBy(flags, nil)).toBeNil()
			-- ObjectiveService:Clear sends Status "Removed" with no carrier: the flag is forgotten
			t.expect(FlagCarry.apply(flags, { ObjectiveId = "Flag2", Kind = "Flag", State = { Kind = "Flag", Status = "Removed" } })).toBe(true)
			t.expect(flags.Flag2).toBeNil()
			t.expect(FlagCarry.apply(flags, { ObjectiveId = "Hill", Kind = "Zone", State = { Status = "Carried", CarrierId = ME } })).toBe(false)
			t.expect(FlagCarry.apply(flags, "nope")).toBe(false)
			t.expect(FlagCarry.apply(flags, { Kind = "Flag" })).toBe(false)
		end)
	end)

	t.describe("FlagCarry drop", function()
		t.it("tracks the local carrier and fires Changed on pick-up and drop", function()
			local state = rig()
			connection = FlagCarry.Changed:Connect(function(carrying: boolean)
				table.insert(state.changes, carrying)
			end)
			FlagCarry.Inject(update("Flag1", "Carried", OTHER)) -- a teammate's carry is not ours
			t.expect(FlagCarry.IsCarryingFlag()).toBe(false)
			t.expect(FlagCarry.Hint()).toBe("Emote")
			FlagCarry.Inject(update("Flag2", "Carried", ME))
			t.expect(FlagCarry.IsCarryingFlag()).toBe(true)
			t.expect(FlagCarry.CarriedObjectiveId()).toBe("Flag2")
			t.expect(FlagCarry.CanDrop()).toBe(true)
			t.expect(FlagCarry.Hint()).toBe("Drop")
			FlagCarry.Inject(update("Flag2", "Dropped", nil))
			t.expect(FlagCarry.IsCarryingFlag()).toBe(false)
			t.expect(state.changes).toEqual({ true, false })
		end)

		t.it("sends one DropFlag per carry and waits for the server", function()
			local state = rig()
			t.expect(FlagCarry.Drop()).toBe(false) -- nothing carried: B emotes
			t.expect(#state.sent).toBe(0)
			FlagCarry.Inject(update("Flag2", "Carried", ME))
			t.expect(FlagCarry.Drop()).toBe(true)
			t.expect(state.sent).toEqual({ { ObjectiveId = "Flag2", Action = "DropFlag" } })
			state.clock += 0.2
			t.expect(FlagCarry.Drop()).toBe(true) -- a double tap: still the flag's, nothing sent
			t.expect(#state.sent).toBe(1)
			state.clock += FlagCarry.PendingSeconds -- no answer came: the next press asks again
			t.expect(FlagCarry.Drop()).toBe(true)
			t.expect(#state.sent).toBe(2)
			FlagCarry.Inject(update("Flag2", "Dropped", nil)) -- the server's answer
			t.expect(FlagCarry.Drop()).toBe(false)
			t.expect(FlagCarry.Inspect().Pending).toBeNil()
			-- picked up again at once: a new carry, a new request
			FlagCarry.Inject(update("Flag2", "Carried", ME))
			t.expect(FlagCarry.Drop()).toBe(true)
			t.expect(#state.sent).toBe(3)
		end)

		t.it("keeps B off the emote outside a live phase but sends nothing", function()
			local state = rig()
			FlagCarry.Inject(update("Flag1", "Carried", ME))
			state.live = false
			t.expect(FlagCarry.Drop()).toBe(true)
			t.expect(#state.sent).toBe(0)
		end)

		t.it("follows the local combatant id (a new match, a new combatant)", function()
			local state = rig()
			FlagCarry.Inject(update("Flag1", "Carried", OTHER))
			t.expect(FlagCarry.IsCarryingFlag()).toBe(false)
			state.me = OTHER -- the CombatantId attribute changed (Start re-reads on its change signal)
			FlagCarry.Inject(update("Flag2", "Home", nil)) -- any update re-reads the carrier too
			t.expect(FlagCarry.IsCarryingFlag()).toBe(true)
			t.expect(FlagCarry.CarriedObjectiveId()).toBe("Flag1")
		end)

		t.it("does nothing with the HudNewInput switch off: B emotes, the hint says Emote", function()
			local state = rig()
			state.enabled = false
			FlagCarry.Inject(update("Flag1", "Carried", ME))
			t.expect(FlagCarry.IsCarryingFlag()).toBe(true)
			t.expect(FlagCarry.CanDrop()).toBe(false)
			t.expect(FlagCarry.Hint()).toBe("Emote")
			t.expect(FlagCarry.Drop()).toBe(false)
			t.expect(#state.sent).toBe(0)
		end)

		t.it("is wired to the live switch by default", function()
			FlagCarry.SetEnvironment({ CombatantId = function(): number?
				return ME
			end })
			FlagCarry.Inject(update("Flag1", "Carried", ME))
			t.expect(FlagCarry.CanDrop()).toBe(InputConfig.HudNew == true)
		end)
	end)

	t.describe("KeyHints for the GameplayHUDNew hints", function()
		local hudCase = if InputConfig.HudNew == true then t.it else t.skip
		hudCase("names X for the Special, K / MENU for Menu, Emote's key for Drop, G for the grenade, Z for Ability 2", function()
			t.expect(KeyHints.text("Special", "KeyboardMouse")).toBe("X")
			t.expect(KeyHints.text("Special", "Gamepad")).toBe("Y")
			t.expect(KeyHints.text("Menu", "KeyboardMouse")).toBe("K")
			t.expect(KeyHints.text("Menu", "KeyboardMouse")).toBe(KeyHints.text("Settings", "KeyboardMouse"))
			t.expect(KeyHints.text("Menu", "Gamepad")).toBe(KeyHints.text("Settings", "Gamepad"))
			t.expect(KeyHints.text("Drop", "KeyboardMouse")).toBe("B")
			t.expect(KeyHints.text("Drop", "Gamepad")).toBe(KeyHints.text("Emote", "Gamepad"))
			t.expect(KeyHints.text("Grenade", "KeyboardMouse")).toBe("G")
			t.expect(KeyHints.text("Grenade", "Gamepad")).toBe("B")
			t.expect(KeyHints.text("Ability2", "KeyboardMouse")).toBe("Z")
			t.expect(KeyHints.text("Ability2", "Gamepad")).toBe("")
			for _, action in { "Special", "Menu", "Drop", "Grenade", "Ability2" } do
				t.expect(KeyHints.text(action, "Touch")).toBe("")
			end
			t.expect(KeyHints.isBound("Drop")).toBe(KeyHints.isBound("Emote"))
		end)
	end)
end

--!strict
--[[
	Audit/Lobby/MissionsBackJob (2026-11-13, audit client_ui_meta#37; reference/audit_cleanup/audit-lobby-ui/CHANGES.md
	"Skips re-read"): PassController.Missions on Lobby.MissionsFake's template, on the binder's own clock (Step, never
	os.clock). BACK schedules its close Missions.CloseDelay s later; Step doesn't run while the screen is hidden, so a hide
	in between left the job behind and it closed the NEXT show. Now the close belongs to the show that scheduled it, and a
	BACK on an open screen still closes and goes Back once.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Fake = require(script.Parent.Parent.Parent.Lobby.MissionsFake) :: any

local MissionsModule = StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions
local Missions = require(MissionsModule) :: any
local MissionsMotion = require(MissionsModule.MissionsMotion) :: any

local NOW = 1762231560 -- server time, as Lobby/MissionsScreen

local function world(): any
	local gui = Fake.template()
	local calls = { Back = 0 }
	local binder = Missions.bind(gui, {
		Back = function()
			calls.Back += 1
		end,
		Claim = function(): (boolean, string?)
			return false, "Refused"
		end,
		Reset = function(): (boolean, string?)
			return false, "Refused"
		end,
		Plus = function(): boolean
			return false
		end,
		Sound = function() end,
		Revealed = function(): boolean
			return true
		end,
		ServerNow = function(): number
			return NOW
		end,
		Input = function(): any
			return { Touch = false, TenFoot = false, Gamepad = false }
		end,
	})
	return { Gui = gui, Binder = binder, Calls = calls }
end

local function clock(w: any): number
	return w.Binder:Inspect().Clock
end

-- the binder's clock `seconds` on (Step clamps dt to 0.25); never more than 30 s, so a broken open can't spin
local function stepFor(w: any, seconds: number)
	local target = clock(w) + math.clamp(if seconds == seconds then seconds else 0, 0, 30)
	while clock(w) < target - 1e-9 do
		w.Binder:Step(math.min(0.25, target - clock(w)))
	end
end

-- data, show, and the open played out (OpenAt stays math.huge when no open starts: then just the open's length)
local function open(w: any)
	w.Binder:SetData(Fake.sampleView(NOW), 143879, 0, NOW)
	w.Binder:Shown()
	w.Binder:Step(1 / 60)
	local at = w.Binder:Inspect().OpenAt
	local wait = if type(at) == "number" and at < math.huge then math.max(0, at - clock(w)) else 0
	stepFor(w, math.min(wait, 5) + MissionsMotion.openEnd(10) + 0.3)
end

local function destroy(w: any)
	w.Binder:Destroy()
	w.Gui:Destroy()
end

return function(t: TestKit.Context)
	t.describe("BACK's close belongs to its own show", function()
		t.it("hidden before the close ran: the next show stays open and nothing goes Back", function()
			local w = world()
			open(w)
			t.expect(w.Binder:Inspect().Phase).toBe("open")
			t.expect(w.Binder:Press("Back")).toBe(true)
			w.Binder:Hidden() -- another way out inside CloseDelay
			stepFor(w, 0.5) -- hidden: Step doesn't run the job
			open(w)
			t.expect(w.Binder:Inspect().Phase).toBe("open")
			stepFor(w, 1)
			t.expect(w.Binder:Inspect().Phase).toBe("open")
			t.expect(w.Calls.Back).toBe(0)
			destroy(w)
		end)
		t.it("BACK on an open screen still closes and goes Back once", function()
			local w = world()
			open(w)
			t.expect(w.Binder:Press("Back")).toBe(true)
			stepFor(w, Missions.CloseDelay + 0.02)
			t.expect(w.Binder:Inspect().Phase).toBe("closing")
			stepFor(w, MissionsMotion.closeLength(10) + 0.2)
			t.expect(w.Calls.Back).toBe(1)
			destroy(w)
		end)
	end)
end

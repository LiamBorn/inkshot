--!strict
--[[
	Audit/Lobby/WalkerRetry (2026-11-12, audit fix client_ui_lobby#2; reference/audit_cleanup/audit-lobby-ui/CHANGES.md):
	a lobby walker whose display puppet fails to build is remembered. LobbyWalk's resolve() (every render frame, every
	walker) builds again only after Tuning.PuppetRetry seconds and at most Tuning.PuppetTries times, and the warning is
	printed once per walker; before the fix one broken avatar was rebuilt and warned about 60 times a second for ever.
	Drives LobbyWalk.mayBuildPuppet / notePuppetFailure (the gate resolve() and buildPuppet() use) on a fake clock.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local LobbyWalk = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk) :: any

local function walker(): any
	-- the fields LobbyWalk's addEntry gives a new walker
	return { Puppet = nil, PuppetFails = 0, PuppetRetryAt = 0, PuppetWarned = false }
end

-- `seconds` of render frames at 60 fps; `build` answers a puppet or nil (failed). Returns builds and warnings.
local function run(entry: any, from: number, seconds: number, build: (n: number) -> any): (number, number)
	local builds, warns = 0, 0
	for frame = 1, math.floor(seconds * 60) do
		local now = from + frame / 60
		if LobbyWalk.mayBuildPuppet(entry, now) then
			builds += 1
			local puppet = build(builds)
			if puppet ~= nil then
				entry.Puppet = puppet
				entry.PuppetFails = 0
			elseif LobbyWalk.notePuppetFailure(entry, now) then
				warns += 1
			end
		end
	end
	return builds, warns
end

return function(t: TestKit.Context)
	t.describe("client_ui_lobby#2: a failed lobby avatar is not rebuilt every frame", function()
		t.it("the tuning: 2 s between tries, 5 tries", function()
			t.expect(LobbyWalk.Tuning.PuppetRetry).toBe(2)
			t.expect(LobbyWalk.Tuning.PuppetTries).toBe(5)
		end)

		t.it("a walker that always fails: PuppetTries builds in 30 s at 60 fps (was 1800) and one warning", function()
			local builds, warns = run(walker(), 0, 30, function(): any
				return nil
			end)
			t.expect(builds).toBe(LobbyWalk.Tuning.PuppetTries)
			t.expect(warns).toBe(1)
		end)

		t.it("the next try waits PuppetRetry seconds after a failure", function()
			local entry = walker()
			t.expect(LobbyWalk.mayBuildPuppet(entry, 10)).toBe(true)
			t.expect(LobbyWalk.notePuppetFailure(entry, 10)).toBe(true)
			t.expect(LobbyWalk.mayBuildPuppet(entry, 10.5)).toBe(false)
			t.expect(LobbyWalk.mayBuildPuppet(entry, 11.99)).toBe(false)
			t.expect(LobbyWalk.mayBuildPuppet(entry, 12)).toBe(true)
			t.expect(LobbyWalk.notePuppetFailure(entry, 12)).toBe(false) -- warned once already
		end)

		t.it("a build that works on the third try stops the retries; a standing puppet is never rebuilt", function()
			local entry = walker()
			local builds, warns = run(entry, 0, 30, function(n: number): any
				return if n >= 3 then {} else nil
			end)
			t.expect(builds).toBe(3)
			t.expect(warns).toBe(1)
			t.expect(entry.PuppetFails).toBe(0)
			t.expect(LobbyWalk.mayBuildPuppet(entry, 1e6)).toBe(false)
		end)

		t.it("after the cap, no more tries from the frame loop", function()
			local entry = walker()
			run(entry, 0, 30, function(): any
				return nil
			end)
			t.expect(entry.PuppetFails).toBe(LobbyWalk.Tuning.PuppetTries)
			t.expect(LobbyWalk.mayBuildPuppet(entry, 1e6)).toBe(false)
		end)
	end)
end

local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function tabs(block)
	local out = {}
	for _, line in string.split(block, "\n") do
		local stripped = string.gsub(line, "^ +", "")
		local spaces = #line - #stripped
		table.insert(out, string.rep("\t", spaces // 4) .. string.rep(" ", spaces % 4) .. stripped)
	end
	return table.concat(out, "\n")
end
local src = tabs([==[--!strict
--[[
    Audit/Gameplay/MatchTripLoadedIn (audit 2026-11-12, client_gameplay#12; reference/audit_cleanup/audit-gameplay/
    CHANGES.md) MatchLoadedIn (the round's countdown waits for it) went out only from the arrival screen's reveal, after a
    mode line that could throw. Pins: it goes once per arrival (sendLoadedIn, the one path the reveal and the fallbacks
    use), Inspect shows it, and a failing send is logged, not raised.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Net = require(ReplicatedStorage.Shared.Networking.Net) :: any
local MatchTripController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchTripController) :: any

-- Runs body(fired) with Net.Client.Fire recording (or throwing when `fail`), always restoring it and the state.
local function withFire(fail: boolean, body: (fired: { string }) -> ())
    local client = Net.Client
    local realFire = client.Fire
    local state = MatchTripController._state
    local saved = table.clone(state)
    saved.Log = table.clone(state.Log)
    local fired: { string } = {}
    client.Fire = function(name: string, _payload: any)
        if fail then
            error("no remote")
        end
        table.insert(fired, name)
    end
    local ok, problem = pcall(body, fired)
    client.Fire = realFire
    table.clear(state)
    for key, value in saved do
        state[key] = value
    end
    if not ok then
        error(problem, 0)
    end
end

return function(t: TestKit.Context)
    t.describe("Audit: MatchLoadedIn goes once per arrival (client_gameplay#12)", function()
        t.it("sends once, whatever asks first; Inspect shows it", function()
            withFire(false, function(fired)
                MatchTripController._state.LoadedInSent = false
                MatchTripController._sendLoadedIn("arrived")
                MatchTripController._sendLoadedIn("fallback")
                t.expect(#fired).toBe(1)
                t.expect(fired[1]).toBe("MatchLoadedIn")
                t.expect(MatchTripController:Inspect().LoadedInSent).toBe(true)
            end)
        end)

        t.it("a failing send is logged, not raised", function()
            withFire(true, function(fired)
                MatchTripController._state.LoadedInSent = false
                local ok = pcall(MatchTripController._sendLoadedIn, "arrived")
                t.expect(ok).toBe(true)
                t.expect(#fired).toBe(0)
            end)
        end)
    end)
end
]==])
if sum(src) ~= 4066000821 then return "MISMATCH " .. sum(src) .. " " .. #src end
assert(loadstring(src), "does not compile")
local gameplay = game.ServerStorage.Tests.Audit.Gameplay
local name = "MatchTripLoadedIn.spec"
assert(gameplay:FindFirstChild(name) == nil, "exists already")
local m = Instance.new("ModuleScript")
m.Name = name
m.Archivable = true
m.Source = src
m.Parent = gameplay
return "OK " .. m:GetFullName() .. " " .. sum(m.Source) .. " (" .. #m.Source .. " B)"

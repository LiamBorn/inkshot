-- audit-gameplay Round 4 ("Remove Ranked"): create Tests.Audit.Gameplay["RankedOff.spec"] (refuses if it exists)
local folder = game.ServerStorage.Tests.Audit.Gameplay
assert(folder:FindFirstChild("RankedOff.spec") == nil, "RankedOff.spec already exists")
local SOURCE = [=====[--!strict
--[[
	Audit/Gameplay/RankedOff (audit 2026-11-13, Round 4, "Remove Ranked"; reference/audit_cleanup/audit-gameplay/CHANGES.md
	"Round 4"): with RankedConfig.Enabled = false RankedController does nothing: no RankedStatus / RankedLeaderboard
	listeners, no ranked playlists (so the menus host no ranked panel), JoinQueue refuses "Disabled" and sends nothing.
	Unset, it behaves as before. RankedController is compiled from its Source on a detached copy (its DevBridge lands
	there, not in the place) with a stand-in RankedConfig and Net.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MODULE = StarterPlayer.StarterPlayerScripts.Client.Controllers.RankedController
local RANKED_CONFIG = ReplicatedStorage.Shared.Config.RankedConfig
local NET = ReplicatedStorage.Shared.Networking.Net

-- A fresh RankedController on a detached copy; `enabledValue` is RankedConfig.Enabled (nil = unset).
local function load(enabledValue: boolean?): (any, { On: { string }, Fire: { string } }, Instance)
	local calls = { On = {} :: { string }, Fire = {} :: { string } }
	local realConfig = require(RANKED_CONFIG) :: any
	-- Enabled is the test's value (nil = unset) whatever the real switch says; the rest is the real config
	local fakeConfig = setmetatable({}, {
		__index = function(_: any, key: any): any
			if key == "Enabled" then
				return enabledValue
			end
			return realConfig[key]
		end,
	})
	local fakeNet = {
		Client = {
			On = function(name: string, _handler: any): any
				table.insert(calls.On, name)
				return function() end
			end,
			Fire = function(name: string, _payload: any)
				table.insert(calls.Fire, name)
			end,
		},
	}
	local copy = MODULE:Clone()
	local function loader(target: any): any
		if target == RANKED_CONFIG then
			return fakeConfig
		elseif target == NET then
			return fakeNet
		end
		return require(target)
	end
	local chunk = (loadstring :: any)((MODULE :: any).Source, "=RankedController (spec copy)")
	setfenv(chunk, setmetatable({ script = copy, require = loader }, { __index = getfenv() }))
	return chunk(), calls, copy
end

local function rankedQueue(): string?
	for id, playlist in QueueConfig.Playlists do
		if playlist.Ranked == true then
			return id
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("RankedController with ranked removed (RankedConfig.Enabled = false)", function()
		t.it("listens to nothing, lists no ranked playlist and sends no queue request", function()
			local controller, calls, copy = load(false)
			controller:Init()
			t.expect(controller:IsEnabled()).toBe(false)
			t.expect(#calls.On).toBe(0)
			t.expect(#controller:GetPlaylists()).toBe(0)
			local queue = rankedQueue() or "RankedSolo"
			local ok, reason = controller:JoinQueue(queue)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Disabled")
			t.expect(#calls.Fire).toBe(0)
			copy:Destroy()
		end)

		t.it("behaves as before while the switch is unset", function()
			local controller, calls, copy = load(nil)
			controller:Init()
			t.expect(controller:IsEnabled()).toBe(true)
			t.expect(table.concat(calls.On, ",")).toBe("RankedStatus,RankedLeaderboard")
			local expected = 0
			for _, playlist in QueueConfig.Playlists do
				if playlist.Ranked == true and playlist.Queueable then
					expected += 1
				end
			end
			t.expect(#controller:GetPlaylists()).toBe(expected)
			local queue = rankedQueue()
			if queue ~= nil then
				local ok = controller:JoinQueue(queue)
				t.expect(ok).toBe(true)
				t.expect(table.concat(calls.Fire, ",")).toBe("RequestJoinQueue")
			end
			copy:Destroy()
		end)
	end)
end
]=====]
local m = Instance.new("ModuleScript")
m.Name = "RankedOff.spec"
m.Parent = folder
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return SOURCE end)
local function sum(x) local h = 0 for i = 1, #x do h = (h * 31 + string.byte(x, i)) % 4294967296 end return h end
return string.format("created %s %d B %d (want %d / %d)", m:GetFullName(), #m.Source, sum(m.Source), 3818, 1167448612)

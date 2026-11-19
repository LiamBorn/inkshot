--!strict
--[[
	Integration tests for Networking/Net on a running server (Chat 01; adapted for the live VM by the
	integrator). Run in a playtest through the DevBridge (Server datamodel), so require returns the
	LIVE booted modules:
		game:GetService("ServerScriptService").Server.DevBridge:Invoke("RunTests", { Filter = "Integration" })
	The specs only observe the booted wiring; they never replace live handlers or validators.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	if not (RunService:IsRunning() and RunService:IsServer()) then
		t.skip("Net integration (needs a running server: playtest, Server datamodel)", function() end)
		return
	end

	t.describe("booted server", function()
		t.it("created exactly one remote per Remotes entry with the right class", function()
			local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.RemotesFolder)
			t.expect(folder).never.toBeNil()
			local remotesFolder = folder :: Instance
			t.expect(remotesFolder.ClassName).toBe("Folder")
			local expected = 0
			for name, definition in Remotes do
				expected += 1
				local matches = {}
				for _, child in remotesFolder:GetChildren() do
					if child.Name == name then
						table.insert(matches, child)
					end
				end
				t.expect(#matches).toBe(1)
				local className = if definition.Reliability == "Unreliable" then "UnreliableRemoteEvent" else "RemoteEvent"
				t.expect(matches[1].ClassName).toBe(className)
			end
			t.expect(#remotesFolder:GetChildren()).toBe(expected)
		end)

		t.it("finished booting (Net.Server.Init ran before the services)", function()
			t.expect(ReplicatedStorage:GetAttribute(Keys.BootAttributes.ServerBootState)).toBe("Ready")
			local serverRoot = ServerScriptService:FindFirstChild(Keys.Instances.ServerRoot) :: Instance
			t.expect(serverRoot:GetAttribute(Keys.BootAttributes.BootState)).toBe("Ready")
		end)
	end)

	local player = Players:GetPlayers()[1]
	if player == nil then
		t.skip("pipeline with SecurityService (needs a player in the playtest)", function() end)
		return
	end

	--[[
		Runs inside the LIVE game VM (DevBridge). It only OBSERVES the booted wiring: it never registers
		handlers, replaces validators or re-inits services, because other chats own live handlers
		(e.g. PaintService owns RequestPaintSnapshot, PartyService validates RequestSetReady).
	]]
	if not Net.Server.IsInitialized() then
		t.skip("pipeline with SecurityService (run through the DevBridge in a playtest)", function() end)
		return
	end

	t.describe("pipeline with the live SecurityService (real player)", function()
		local SecurityService = require(ServerScriptService.Server.Services.SecurityService)

		local function count(category: string): number
			return SecurityService:GetViolationCount(player, category)
		end

		t.beforeEach(function()
			Net.Server._RemovePlayer(player) -- fresh rate-limit buckets for this player
		end)

		t.it("lets the burst through, then drops every over-rate message and reports Net.RateLimit", function()
			local limit = Remotes.RequestPaintSnapshot.RateLimit :: Remotes.RateLimit
			local before = count("Net.RateLimit")
			for _ = 1, limit.Burst do
				Net.Server._Dispatch(player, "RequestPaintSnapshot", {})
			end
			t.expect(count("Net.RateLimit")).toBe(before)
			for _ = 1, 5 do
				Net.Server._Dispatch(player, "RequestPaintSnapshot", {})
			end
			t.expect(count("Net.RateLimit")).toBe(before + 5)
		end)

		t.it("reports malformed payloads, wrong-direction messages and schema rejects", function()
			local malformed, direction, schema = count("Net.Malformed"), count("Net.Direction"), count("Net.Schema")
			Net.Server._Dispatch(player, "RequestSetReady", "not a table")
			Net.Server._Dispatch(player, "RequestSetReady", {}, "extra argument")
			Net.Server._Dispatch(player, "MatchStateChanged", {})
			-- RequestSetReady's live validator (PartyService) rejects a non-boolean Ready.
			Net.Server._Dispatch(player, "RequestSetReady", { Ready = "yes" })
			t.expect(count("Net.Malformed")).toBe(malformed + 2)
			t.expect(count("Net.Direction")).toBe(direction + 1)
			t.expect(count("Net.Schema")).toBe(schema + 1)
		end)
	end)
end

--!strict
-- ServerRole (matchmaking 2026-10-20, BACKEND B1-B3; reference/matchmaking/build/CONTRACT.md): which server is a match
-- server. Deployment.Role() reads the game values (PlaceId, PrivateServerId, PrivateServerOwnerId; injected here with
-- _setGameForSpecs): a public server and a VIP / private server (an owner) are lobbies, a reserved server of this
-- place (no owner) is a match server; the Studio trip's override; the same-place ids; and Server.Bootstrap publishes
-- the role (ReplicatedStorage ServerRole) before any remote exists.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Deployment = require(ServerScriptService.Server.Services.PartyService.SocialKit.Deployment)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local PLACE = 116196356143708

-- Runs `body` with these game values, then restores the real ones (and clears any role override).
local function with(values: Deployment.GameValues, body: () -> ())
	Deployment._setGameForSpecs(values)
	local ok, problem = pcall(body)
	Deployment._setGameForSpecs(nil)
	Deployment.SetRoleOverride(nil)
	if not ok then
		error(problem, 0)
	end
end

return function(t: TestKit.Context)
	t.describe("Deployment.Role", function()
		t.it("runs phase 2 on servers of this same place", function()
			t.expect(QueueConfig.Deployment.Mode).toBe("LobbyAndMatch")
			t.expect(QueueConfig.Deployment.Places).toBe("Same")
		end)

		t.it("a public server is a lobby, and both place ids are this place", function()
			with({ PlaceId = PLACE, PrivateServerId = "", PrivateServerOwnerId = 0 }, function()
				t.expect(Deployment.Role()).toBe("Lobby")
				t.expect(Deployment.IsMatchServer()).toBe(false)
				t.expect(Deployment.GetMatchPlaceId()).toBe(PLACE)
				t.expect(Deployment.GetLobbyPlaceId()).toBe(PLACE)
			end)
		end)

		t.it("a reserved server of this place (no owner) is a match server", function()
			with({ PlaceId = PLACE, PrivateServerId = "ps-1", PrivateServerOwnerId = 0 }, function()
				t.expect(Deployment.Role()).toBe("Match")
				t.expect(Deployment.IsMatchServer()).toBe(true)
			end)
		end)

		t.it("a VIP / private server (it has an owner) stays a lobby", function()
			with({ PlaceId = PLACE, PrivateServerId = "vip-1", PrivateServerOwnerId = 12345 }, function()
				t.expect(Deployment.Role()).toBe("Lobby")
				t.expect(Deployment.IsMatchServer()).toBe(false)
			end)
		end)

		t.it("an unpublished Studio copy uses the stand-in place 1 with the mocks", function()
			with({ PlaceId = 0, PrivateServerId = "", PrivateServerOwnerId = 0 }, function()
				t.expect(Deployment.UseMocks()).toBe(true)
				t.expect(Deployment.GetMatchPlaceId()).toBe(1)
				t.expect(Deployment.Role()).toBe("Lobby")
			end)
		end)

		t.it("the Studio trip's override plays a match server and clears back", function()
			with({ PlaceId = PLACE, PrivateServerId = "", PrivateServerOwnerId = 0 }, function()
				Deployment.SetRoleOverride("Match")
				t.expect(Deployment.Role()).toBe("Match")
				t.expect(Deployment.IsMatchServer()).toBe(true)
				Deployment.SetRoleOverride(nil)
				t.expect(Deployment.Role()).toBe("Lobby")
				t.expect(function()
					Deployment.SetRoleOverride("Boss" :: any)
				end).toThrow()
			end)
		end)
	end)

	t.describe("Server.Bootstrap", function()
		t.it("publishes the role as ServerRole before Net.Server.Init()", function()
			t.expect(Keys.MatchmakingAttributes.ServerRole).toBe("ServerRole")
			-- the source is readable from Edit mode (plugin context) only; a live run skips the order check
			local readable, source = pcall(function(): string
				return (ServerScriptService.Server.Bootstrap :: any).Source
			end)
			if not readable then
				return
			end
			local role = string.find(source, "Keys.MatchmakingAttributes.ServerRole", 1, true)
			local net = string.find(source, "Net.Server.Init()", 1, true)
			t.expect(role).never.toBeNil()
			t.expect(net).never.toBeNil()
			t.expect((role :: number) < (net :: number)).toBe(true)
		end)
	end)
end

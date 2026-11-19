--!strict
-- MatchServerBoot (matchmaking 2026-10-20, BACKEND B4; reference/matchmaking/build/CONTRACT.md): a reserved match server
-- boots without the lobby's rotation and without the lobby plate. The role comes from Deployment (Social/ServerRole);
-- here the Studio override plays a match server. LobbyPlateService:Start is called only once the override is in force
-- (it must return before touching Workspace); RotationService's boot reads are checked in its source (booting the real
-- unit needs the whole service graph: the live Studio trip covers it).

local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyPlateConfig = require(ReplicatedStorage.Shared.Config.LobbyPlateConfig)
local Services = ServerScriptService.Server.Services
local Deployment = require(Services.PartyService.SocialKit.Deployment)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function sourceOf(instance: Instance): string?
	local ok, source = pcall(function(): string
		return (instance :: any).Source
	end)
	return if ok then source else nil
end

return function(t: TestKit.Context)
	t.describe("lobby plate", function()
		t.it("builds nothing on a match server", function()
			local LobbyPlateService = (require :: any)(Services.LobbyPlateService)
			local before = Workspace:FindFirstChild(LobbyPlateConfig.FolderName)
			Deployment.SetRoleOverride("Match")
			local ok, problem = pcall(function()
				t.expect(Deployment.IsMatchServer()).toBe(true)
				if Deployment.IsMatchServer() then -- never Start a lobby plate in Edit mode by mistake
					LobbyPlateService:Start()
				end
			end)
			Deployment.SetRoleOverride(nil)
			if not ok then
				error(problem, 0)
			end
			t.expect(Workspace:FindFirstChild(LobbyPlateConfig.FolderName)).toBe(before)
		end)
	end)

	t.describe("rotation", function()
		t.it("reads its boot switch through the match-server gate, at Init and at Start", function()
			local source = sourceOf(Services.RotationService)
			if source == nil then
				return -- a live run cannot read sources; the Studio trip covers the boot
			end
			t.expect(string.find(source, "RotationConfig.Enabled == true and not Deployment.IsMatchServer()", 1, true)).never.toBeNil()
			t.expect(string.find(source, "enablingAtBoot = rotationAtBoot()", 1, true)).never.toBeNil()
			local _, gates = string.gsub(source, "if rotationAtBoot%(%) then", "")
			t.expect(gates).toBe(2) -- the players already present, and the deferred Enable
			local _, raw = string.gsub(source, "\n%s*if RotationConfig%.Enabled then", "")
			t.expect(raw).toBe(0)
		end)
	end)

	t.describe("matchmaking", function()
		t.it("a match server refuses every queue search with MatchServer (QueueRules' first check)", function()
			local QueueRules = require(Services.MatchmakingService.QueueRules)
			local _, reason = QueueRules.availability({ Queueable = true }, {
				IsMatchServer = true,
				RotationRuns = true,
				LauncherKind = "InServer",
				IsStudio = true,
				PortAvailable = true,
				Catalog = {
					IsPlaylistAvailable = function(): (boolean, string?)
						return true, nil
					end,
				},
			})
			t.expect(reason).toBe("MatchServer")
			local source = sourceOf(Services.MatchmakingService)
			if source ~= nil then
				t.expect(string.find(source, "IsMatchServer = Deployment.IsMatchServer(),", 1, true)).never.toBeNil()
			end
		end)
	end)

	-- (live audit 2026-11-06, reference/live_audit_2026-11-06/server_roles_matchmaking.md 1.4 / 1.5 / 2.3) checked in the
	-- sources, like the rotation's gate: a real match-server boot needs the whole service graph
	t.describe("live audit 2026-11-06", function()
		t.it("BotService prebuilds no rotation nav graphs on a match server", function()
			local source = sourceOf(Services.BotService)
			if source == nil then
				return
			end
			t.expect(string.find(source, "if not RotationConfig.Enabled or isMatchServer() then", 1, true)).never.toBeNil()
			t.expect(string.find(source, "return Deployment.IsMatchServer() == true", 1, true)).never.toBeNil()
		end)

		t.it("a match server refuses custom-lobby actions and the lobby ready interceptor", function()
			local source = sourceOf(Services.MatchmakingService)
			if source == nil then
				return
			end
			local handler = string.find(source, "net:On(\"RequestCustomLobbyAction\"", 1, true)
			t.expect(handler).never.toBeNil()
			local gate = string.find(source, "if Deployment.IsMatchServer() then\n\t\t\treport(player, \"Lobby.Rejected\", \"Info\", tostring(action) .. \": MatchServer\")", handler, true)
			local rotation = string.find(source, "if rotationRuns() and not", handler, true)
			t.expect(gate).never.toBeNil()
			t.expect(gate ~= nil and rotation ~= nil and gate < rotation).toBe(true) -- refused before anything else
			t.expect(string.find(source, "if Deployment.IsMatchServer() or not current:IsInLobby(player.UserId) then", 1, true)).never.toBeNil()
		end)

		t.it("a match server closes its open-match entries when it shuts down (every arcade playlist)", function()
			local source = sourceOf(Services.MatchmakingService)
			if source == nil then
				return
			end
			local bind = string.find(source, "game:BindToClose(function()", 1, true)
			t.expect(bind).never.toBeNil()
			-- (audit 2026-11-13, round 4: server_match#7) keyed by the record's ReservedServerId (`key`), else the PrivateServerId
			local close = string.find(source, "registry:Close(queueId, key)", bind, true)
			t.expect(close).never.toBeNil()
			t.expect(string.find(source, "StaleAfter = 2 * QueueConfig.Matchmaking.OpenMatchRefresh,", 1, true)).never.toBeNil()
		end)
	end)
end

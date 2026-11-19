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
end

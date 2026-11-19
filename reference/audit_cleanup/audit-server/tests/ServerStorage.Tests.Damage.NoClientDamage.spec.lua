--!strict
-- Damage/NoClientDamage — proves there is no client -> server damage path: no client message is owned
-- by (or carries results for) the damage / respawn / spawn services, the services register no
-- network handlers, and a client firing their server -> client remotes is dropped by Net as a
-- Direction violation before anything could handle it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local OWNED = { DamageService = true, RespawnService = true, SpawnService = true }
local RESULT_WORDS = { "Damage", "Health", "Kill", "Eliminat", "Respawn", "Heal" }
local HANDLER_PATTERNS = { "Net.Server.On", "SetValidator", "OnServerEvent", "OnServerInvoke", "RemoteEvent", "RemoteFunction" }
-- Reviewed client requests whose NAME contains a result word but that carry no result (name -> owner).
-- RequestRespawnNow (empty payload) only asks MatchService to start a respawn that is already pending,
-- once RespawnNowRules checked the timer from server state (PlayerConfig.Respawn.RespawnNow).
local REVIEWED_REQUESTS: { [string]: string } = { RequestRespawnNow = "MatchService" }

local function unitModules(): { ModuleScript }
	local modules: { ModuleScript } = {}
	local services = ServerScriptService.Server.Services
	for name in OWNED do
		local unit = services:FindFirstChild(name)
		if unit ~= nil and unit:IsA("ModuleScript") then
			table.insert(modules, unit)
			for _, descendant in unit:GetDescendants() do
				if descendant:IsA("ModuleScript") then
					table.insert(modules, descendant)
				end
			end
		end
	end
	return modules
end

return function(t: TestKit.Context)
	t.it("routes no client -> server message to the damage, respawn or spawn services", function()
		local owned: { string } = {}
		for name, definition in Remotes do
			if OWNED[definition.Owner] then
				table.insert(owned, name)
				t.expect(definition.Direction).toBe("ServerToClient")
			end
			if definition.Direction == "ClientToServer" then
				t.expect(OWNED[definition.Owner] == nil).toBe(true)
				if REVIEWED_REQUESTS[name] ~= nil then
					t.expect(definition.Owner).toBe(REVIEWED_REQUESTS[name])
					t.expect(definition.Payload).toBe("ClientReady")
					continue
				end
				for _, word in RESULT_WORDS do
					if string.find(name, word, 1, true) or string.find(definition.Payload, word, 1, true) then
						t.fail(string.format("client message %s (%s) looks like a combat result", name, definition.Payload))
					end
				end
			end
		end
		table.sort(owned)
		t.expect(owned).toEqual({ "CombatFeedback", "CombatantEliminated", "DamageTaken" })
	end)

	local canReadSource = pcall(function()
		return (ServerScriptService.Server.Services :: any).DamageService.Source
	end)
	if canReadSource then
		t.it("registers no network handler in the damage, respawn and spawn services", function()
			local modules = unitModules()
			t.expect(#modules).toBeGreaterThanOrEqual(9)
			for _, module in modules do
				local source = (module :: any).Source :: string
				for _, pattern in HANDLER_PATTERNS do
					if string.find(source, pattern, 1, true) then
						t.fail(string.format("%s contains %q", module:GetFullName(), pattern))
					end
				end
			end
		end)
	else
		t.skip("registers no network handler in the damage, respawn and spawn services (needs Source)", function() end)
	end

	t.it("drops a client firing the damage remotes as a Direction violation, before any handler", function()
		local folder = Instance.new("Folder")
		local sent = 0
		local server = Net._createServer({
			Parent = folder :: Instance,
			Transport = {
				FireClient = function(_remote: Instance, _player: Player, _payload: any)
					sent += 1
				end,
				FireAllClients = function(_remote: Instance, _payload: any)
					sent += 1
				end,
				FireServer = function(_remote: Instance, _payload: any) end,
			},
		})
		server.Init()
		local violations: { string } = {}
		server.SetViolationHandler(function(_player: Player, name: string, reason: string)
			table.insert(violations, name .. ":" .. reason)
		end)
		local fakePlayer: any = { Name = "Cheater", UserId = 1 }
		server._Dispatch(fakePlayer, "DamageTaken", { AttackerId = 2, Amount = 100, SourceKind = "Weapon" })
		server._Dispatch(fakePlayer, "CombatFeedback", { VictimId = 2, Amount = 100, Killed = true, Blocked = false })
		server._Dispatch(fakePlayer, "CombatantEliminated", { VictimId = 2, KillerId = 1, AssistIds = {} })
		server._Dispatch(fakePlayer, "ApplyDamage", { VictimId = 2, Amount = 100 })
		t.expect(violations).toEqual({
			"DamageTaken:Direction",
			"CombatFeedback:Direction",
			"CombatantEliminated:Direction",
			"ApplyDamage:Malformed",
		})
		-- A server -> client message can never get a handler.
		t.expect(function()
			server.On("DamageTaken", function() end)
		end).toThrow()
		t.expect(sent).toBe(0)
		server._Destroy()
		folder:Destroy()
	end)
end

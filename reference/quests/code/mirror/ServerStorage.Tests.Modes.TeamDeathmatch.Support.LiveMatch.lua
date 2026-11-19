--!strict
--[[
	LiveMatch — helpers for Chat 15's live mode specs (playtest, Server datamodel, through the
	DevBridge). Not a spec itself; only usable inside the game VM where the booted services live.

	* LiveMatch.available(): a playtest server with a booted Loader.
	* LiveMatch.new(): a session. `session:AddBots(names)` registers real CharacterService bots and
	  limits the next match's roster to them (MatchService:SetEnvironmentOverrides GetCombatants),
	  so the Studio player only watches and ProgressionService grants nothing into their profile.
	  `session:Start(settings)` applies short phase durations and starts the match.
	  `session:Cleanup()` ends a running match, restores every override, removes the bots and
	  disconnects the listeners (call it from t.afterEach).
	Owner: Chat 15.
]]

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(game:GetService("ReplicatedStorage").Shared.Types.Keys)

export type Session = {
	Services: { [string]: any },
	Bots: { number },
	Results: { any },
	Phases: { string },
	WaitFor: (self: Session, predicate: () -> boolean, timeout: number) -> boolean,
	Idle: (self: Session) -> boolean,
	AddBots: (self: Session, names: { string }) -> { number },
	Start: (self: Session, settings: { [string]: any }) -> string,
	WaitPhase: (self: Session, phase: string, timeout: number) -> boolean,
	WaitAlive: (self: Session, ids: { number }, timeout: number) -> boolean,
	Teams: (self: Session, ids: { number }) -> { [number]: { number } },
	Track: (self: Session, connection: any) -> (),
	Cleanup: (self: Session) -> (),
}

local SHORT_PHASES = table.freeze({ Loading = 0.3, Intro = 0.5, Ended = 1.5, Results = 0.6, Resetting = 0.3 })

local LiveMatch = {}
LiveMatch.SHORT_PHASES = SHORT_PHASES

function LiveMatch.available(): boolean
	return RunService:IsRunning()
		and RunService:IsServer()
		and ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) == "Ready"
end

function LiveMatch.new(): Session
	local folder = ServerScriptService.Server.Services
	local services: { [string]: any } = {}
	for _, name in {
		"CharacterService",
		"DamageService",
		"MatchService",
		"ModeService",
		"MapService",
		"ObjectiveService",
		"PaintService",
		"RespawnService",
		"SpawnService",
		"TeamService",
		"TurfGridService",
		"WeaponService",
	} do
		services[name] = (require :: any)(folder:WaitForChild(name))
	end

	local session: any = {
		Services = services,
		Bots = {},
		Results = {},
		Phases = {},
		_connections = {},
	}

	function session.WaitFor(_self: any, predicate: () -> boolean, timeout: number): boolean
		local deadline = os.clock() + timeout
		while not predicate() do
			if os.clock() > deadline then
				return false
			end
			task.wait(0.05)
		end
		return true
	end

	function session.Idle(_self: any): boolean
		local phase = services.MatchService:GetPhase()
		return phase == "Waiting" or phase == "Lobby"
	end

	function session.Track(self: any, connection: any)
		table.insert(self._connections, connection)
	end

	function session.AddBots(self: any, names: { string }): { number }
		local added: { number } = {}
		for _, name in names do
			local id = services.CharacterService:RegisterBot(name).Id
			table.insert(self.Bots, id)
			table.insert(added, id)
		end
		local bots = self.Bots
		services.MatchService:SetEnvironmentOverrides({
			GetCombatants = function(): { any }
				local list = {}
				for _, id in bots do
					local combatant = services.CharacterService:GetCombatant(id)
					if combatant ~= nil then
						table.insert(list, combatant)
					end
				end
				return list
			end,
		})
		return added
	end

	function session.Start(self: any, settings: { [string]: any }): string
		self:Track(services.MatchService.MatchEnded:Connect(function(results: any)
			table.insert(self.Results, results)
		end))
		self:Track(services.MatchService.PhaseChanged:Connect(function(phase: string)
			table.insert(self.Phases, phase)
		end))
		services.MatchService:SetPhaseDurations(SHORT_PHASES)
		return services.MatchService:StartMatch(settings)
	end

	function session.WaitPhase(self: any, phase: string, timeout: number): boolean
		return self:WaitFor(function(): boolean
			return services.MatchService:GetPhase() == phase
		end, timeout)
	end

	-- TeamId -> the given combatants on that team (ascending ids), as TeamService balanced them.
	function session.Teams(_self: any, ids: { number }): { [number]: { number } }
		local byTeam: { [number]: { number } } = {}
		for _, id in ids do
			local teamId = services.TeamService:GetTeam(id)
			local list = byTeam[teamId]
			if list == nil then
				list = {}
				byTeam[teamId] = list
			end
			table.insert(list, id)
		end
		for _, list in byTeam do
			table.sort(list)
		end
		return byTeam
	end

	function session.WaitAlive(self: any, ids: { number }, timeout: number): boolean
		return self:WaitFor(function(): boolean
			for _, id in ids do
				if not services.DamageService:IsAlive(id) then
					return false
				end
			end
			return true
		end, timeout)
	end

	function session.Cleanup(self: any)
		for _, connection in self._connections do
			connection:Disconnect()
		end
		table.clear(self._connections)
		if not self:Idle() then
			services.MatchService:EndMatch("Integration cleanup")
			self:WaitFor(function(): boolean
				return self:Idle()
			end, 10)
		end
		pcall(function()
			services.MatchService:SetEnvironmentOverrides(nil)
		end)
		pcall(function()
			services.MatchService:SetPhaseDurations(nil)
		end)
		for _, id in self.Bots do
			services.CharacterService:UnregisterBot(id)
		end
		table.clear(self.Bots)
		table.clear(self.Results)
		table.clear(self.Phases)
	end

	return session :: Session
end

-- CombatantId -> CombatantResult.
function LiveMatch.rowsById(results: any): { [number]: any }
	local rows: { [number]: any } = {}
	for _, entry in results.Combatants do
		rows[entry.CombatantId] = entry
	end
	return rows
end

return LiveMatch

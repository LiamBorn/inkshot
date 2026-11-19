SRC = "../before/specs/Social.Integration.SocialFlow.spec.lua"
OUT = "../after/specs/Social.Integration.SocialFlow.spec.lua"

EDITS = [
    (
        """	Skipped outside a playtest or when this VM cannot see the booted services.
]]""",
        """	Skipped outside a playtest or when this VM cannot see the booted services.
	(matchmaking 2026-10-20) The queue and custom-lobby cases launch IN this server, which is phase 1
	(QueueConfig.Deployment.Mode "SinglePlace", the rollback): they run only then. In phase 2 ("LobbyAndMatch") the
	"[phase 2]" case runs instead: a DevDummy search becomes a reserved (mock) match server with its record, the player
	sees Found then, TeleportDelay later, Joining, and the Studio trip starts the recorded match on MatchService (the
	fake here) as this server plays the match server; the DevBridge's Return ends the trip.
]]""",
    ),
    (
        """	local live = RunService:IsRunning() and RunService:IsServer() and MatchmakingService:IsRunning()
	local it: (name: string, body: () -> ()) -> () = if live then t.it else t.skip""",
        """	local live = RunService:IsRunning() and RunService:IsServer() and MatchmakingService:IsRunning()
	local it: (name: string, body: () -> ()) -> () = if live then t.it else t.skip
	-- (matchmaking 2026-10-20) in-server launches (phase 1) vs reserved match servers (phase 2)
	local phase1 = QueueConfig.Deployment.Mode == "SinglePlace"
	local it1: (name: string, body: () -> ()) -> () = if live and phase1 then t.it else t.skip
	local it2: (name: string, body: () -> ()) -> () = if live and not phase1 then t.it else t.skip""",
    ),
    (
        """		it("[fake] queues, forms a bot-filled match and hands MatchService the playlist's settings", function()""",
        """		it1("[fake] queues, forms a bot-filled match and hands MatchService the playlist's settings", function()""",
    ),
    (
        """		it("[fake] runs a custom lobby from Create to StartMatch and back to the room", function()""",
        """		it1("[fake] runs a custom lobby from Create to StartMatch and back to the room", function()""",
    ),
    (
        """		it("[real] plays a custom lobby match on the real MatchService and reopens the room at Results", function()""",
        """		it1("[real] plays a custom lobby match on the real MatchService and reopens the room at Results", function()""",
    ),
    (
        """		it("[real] forms a DevDummy match from the queue on the real MatchService", function()""",
        """		it1("[real] forms a DevDummy match from the queue on the real MatchService", function()""",
    ),
    (
        """			t.expect(MatchService:GetLastResults().MatchId).toBe(matchId)
			t.expect(waitFor(matchIdle, 20)).toBe(true)
		end)
	end)
end""",
        """			t.expect(MatchService:GetLastResults().MatchId).toBe(matchId)
			t.expect(waitFor(matchIdle, 20)).toBe(true)
		end)

		it2("[phase 2] queues DevDummy into a reserved match server and plays the Studio trip", function()
			local bridge = Services.MatchmakingService:FindFirstChild("DevBridge") :: BindableFunction
			t.expect(bridge).never.toBeNil()
			send(player, "RequestJoinQueue", { QueueId = "DevDummy" })
			t.expect(QueueService:GetStatus(player.UserId).State).toBe("Searching")
			t.expect(MatchmakingService:RunFormationPass()).toBe(1)
			-- the ticket poll (every TicketPollInterval s) finds it: MATCH FOUND!, then Joining TeleportDelay s later
			t.expect(waitFor(function(): boolean
				return QueueService:GetStatus(player.UserId).State == "Found"
			end, QueueConfig.Matchmaking.TicketPollInterval + 2)).toBe(true)
			t.expect(waitFor(function(): boolean
				return QueueService:GetStatus(player.UserId).State == "Joining"
			end, QueueConfig.Matchmaking.TeleportDelay + 2)).toBe(true)
			-- the Studio trip: this server plays the match server and starts the recorded match (the fake MatchService)
			t.expect(waitFor(function(): boolean
				return #fake.Started == 1
			end, 15)).toBe(true)
			local settings = fake.Started[1]
			t.expect(settings.ModeId).toBe("Dummy")
			t.expect(settings.TeamSize).toBe(1)
			t.expect(settings.TeamAssignments).toEqual({ [player.UserId] = 1 })
			t.expect(ReplicatedStorage:GetAttribute("ServerRole")).toBe("Match")
			local state = bridge:Invoke("State")
			t.expect(state.Trip.Active).toBe(true)
			t.expect(state.Receiver.Phase).toBe("Started")
			t.expect(state.Mock.LastTeleport.Data.Kind).toBe("Match")
			t.expect(state.Mock.LastTeleport.Data.QueueId).toBe("DevDummy")
			t.expect(bridge:Invoke("Return", { Reason = "SocialSpec" }).Trip).toBe(true)
			t.expect(ReplicatedStorage:GetAttribute("ServerRole")).toBe("Lobby")
			t.expect(bridge:Invoke("State").Trip.Active).toBe(false)
		end)
	end)
end""",
    ),
]

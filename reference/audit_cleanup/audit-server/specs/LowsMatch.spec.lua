--!strict
--[[
	Audit/Server (2026-11-13) Lows server_match#31 / #33 / #44, in Edit mode on fakes:
	  * #33 MatchMachine (Match/Support/MatchFakes): recovery after a step error tears the world down like a normal end
	    (paint, friendly fire off, the lobby map, everyone respawned) through the one helper both use; a failing part of
	    that teardown leaves the rest to run, at a normal end and in recovery; an error inside LeaveMatch still reaches
	    the caller but never leaves the machine inside a transition.
	  * #31 RotationMachine (Rotation/Support/RotationFakes): an AddParticipant that raises is a failed deploy ("Failed"),
	    never a player stuck as deployed; a failing Enable setup rolls the rotation back off and raises; an error after
	    the setup still leaves the first round to the next Step.
	  * #44 SpecialService.Motion: the special's sweep builds its exclude list per cast (a character container that
	    appears after Begin is not world; it stands in for a respawned player, whose character sits in the Workspace
	    itself). Not pinned here: BombService's step loop and SpecialService's failed Start (both need the running
	    services).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Motion = require(ServerScriptService.Server.Services.SpecialService.Motion)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local RotationFakes = require(script.Parent.Parent.Parent.Rotation.Support.RotationFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant
local BOTS = Keys.Instances.BotCharacters
local SPOT = Vector3.new(-4000, 360, 4000) -- far from every map

-- What a match end does to the world, in order (Match/MatchContext pins it for the Resetting phase).
local NORMAL_END = {
	"SetRespawnEnabled",
	"ClearObjectives",
	"ResetPaint",
	"SetFriendlyFire",
	"ResetTeams",
	"UnloadMap",
	"LoadMap",
	"PrepareMap",
	"SetRespawnEnabled",
	"SpawnNow",
	"SpawnNow",
}

local function without(list: { string }, name: string): { string }
	local out: { string } = {}
	for _, item in list do
		if item ~= name then
			table.insert(out, item)
		end
	end
	return out
end

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function()
		return h:Phase() == phase
	end
end

local function logContains(h: MatchFakes.Harness, fragment: string): boolean
	for _, line in h.Log do
		if string.find(line, fragment, 1, true) then
			return true
		end
	end
	return false
end

-- A live match (Playing) of a mode whose callbacks do nothing (no mode code reads stats), friendly fire on, with a
-- player and a bot.
local function liveMatch(): MatchFakes.Harness
	local quiet = MatchFakes.validMode({ Id = "LowsQuiet" })
	local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") }, Modes = { quiet } })
	h.Machine:StartMatch({ ModeId = "LowsQuiet", MapId = "TestMap", FriendlyFire = true })
	assert(h:RunUntil(phaseIs(h, "Playing"), 10), "the match never reached Playing")
	assert(h.Fake.Teams:IsFriendlyFireEnabled(), "friendly fire is not on")
	return h
end

-- An error outside mode code on the next step: the live stats poll (env.GetTurfPoints) throws.
local function breakStep(h: MatchFakes.Harness)
	local env: any = h.Fake.Env
	env.GetTurfPoints = function(_id: number)
		error("turf exploded")
	end
end

-- An enabled rotation whose first round is live (Playing), with `humans` players in the lobby (Rotation/RotationMachine).
local function playing(humans: number): (RotationFakes.Fake, { any })
	local fake = RotationFakes.new()
	local players: { any } = {}
	for index = 1, humans do
		table.insert(players, fake:AddPlayer("P" .. index))
	end
	fake.Machine:Enable()
	fake:Run(0.45)
	fake:Advance("Intro")
	fake:Advance("Playing")
	return fake, players
end

return function(t: TestKit.Context)
	t.describe("MatchMachine: one teardown for a match end and recovery (server_match#33)", function()
		t.it("recovery after a step error does what a match end does: paint, friendly fire off, lobby map, respawns", function()
			local h = liveMatch()
			h.Fake:ClearLogs()
			breakStep(h)
			h:Run(0.2)
			t.expect(logContains(h, "match step failed")).toBe(true)
			t.expect(logContains(h, "turf exploded")).toBe(true)
			t.expect(logContains(h, "recovery failed")).toBe(false)
			t.expect(h.Machine:GetMatchId()).toBeNil()
			t.expect(h:Phase() == "Lobby" or h:Phase() == "Waiting").toBe(true)
			t.expect(#h.Ended).toBe(0) -- abandoned: no results
			t.expect(h.Fake:CallNames()).toEqual(NORMAL_END)
			t.expect(h.Fake.Teams:IsFriendlyFireEnabled()).toBe(false)
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
			t.expect(h.Fake.RespawnEnabled).toBe(true)
			t.expect(h.Machine:IsTransitioning()).toBe(false)
		end)

		t.it("a failing part does not stop the rest of a match end: the reset still runs to the lobby", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 2, FriendlyFire = true })
			t.expect(h:RunUntil(phaseIs(h, "Results"), 15)).toBe(true)
			h.Fake:ClearLogs()
			local env: any = h.Fake.Env
			env.ClearObjectives = function()
				error("objectives exploded")
			end
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 30)).toBe(true)
			t.expect(logContains(h, "objectives exploded")).toBe(true)
			t.expect(logContains(h, "match step failed")).toBe(false) -- no recovery: the reset itself went on
			t.expect(h.Fake:CallNames()).toEqual(without(NORMAL_END, "ClearObjectives"))
			t.expect(h.Fake.Teams:IsFriendlyFireEnabled()).toBe(false)
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
		end)

		t.it("a failing part does not stop the rest of a recovery either", function()
			local h = liveMatch()
			h.Fake:ClearLogs()
			local env: any = h.Fake.Env
			env.ResetPaint = function()
				error("paint exploded")
			end
			breakStep(h)
			h:Run(0.2)
			t.expect(logContains(h, "paint exploded")).toBe(true)
			t.expect(logContains(h, "recovery failed")).toBe(false)
			t.expect(h.Fake:CallNames()).toEqual(without(NORMAL_END, "ResetPaint"))
			t.expect(h.Fake.Teams:IsFriendlyFireEnabled()).toBe(false)
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
			t.expect(h.Machine:GetMatchId()).toBeNil()
		end)

		t.it("an error inside LeaveMatch reaches the caller but never leaves the machine inside a transition", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			local matchId = h.Machine:GetMatchId()
			local env: any = h.Fake.Env
			local preferred = env.GetPreferredLoadout
			env.GetPreferredLoadout = function(_id: number)
				error("loadout exploded")
			end
			t.expect(function()
				h.Machine:LeaveMatch(1, matchId)
			end).toThrow("loadout exploded")
			env.GetPreferredLoadout = preferred
			t.expect(h.Machine:IsTransitioning()).toBe(false)
			-- an entry point that refuses inside a transition still works
			t.expect(h.Machine:AbortMatch("Tests")).toBe(true)
			t.expect(h.Machine:GetMatchId()).toBeNil()
		end)
	end)

	t.describe("RotationMachine: no flag left behind by an error (server_match#31)", function()
		t.it("Deploy: an AddParticipant that raises is a failed deploy ('Failed'); the player can deploy again", function()
			local fake, players = playing(1)
			local alice = players[1]
			local env: any = fake.Env
			local add = env.AddParticipant
			env.AddParticipant = function(_id: number, _teamId: number)
				error("add exploded")
			end
			local ok, reason = fake.Machine:Deploy(alice)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Failed")
			t.expect(fake.Machine:IsDeployed(alice)).toBe(false)
			t.expect(fake.DeployedAttribute[alice]).toBe(false)
			env.AddParticipant = add
			local again, why = fake.Machine:Deploy(alice)
			t.expect(why).toBeNil()
			t.expect(again).toBe(true)
			t.expect(fake.Machine:IsDeployed(alice)).toBe(true)
		end)

		t.it("Enable: a failing setup rolls the rotation back off and raises; it can be enabled again", function()
			local fake = RotationFakes.new()
			local alice = fake:AddPlayer("Alice")
			local env: any = fake.Env
			local hold = env.Hold
			env.Hold = function(_player: any)
				error("hold exploded")
			end
			t.expect(function()
				fake.Machine:Enable()
			end).toThrow("hold exploded")
			t.expect(fake.Machine:IsEnabled()).toBe(false)
			t.expect(fake.Policy).toBe(false) -- MatchService's default policy back
			t.expect(fake.Held[alice]).toBeNil()
			t.expect(fake.DeployedAttribute[alice]).toBe(true) -- the classic flow
			fake:Run(1)
			t.expect(#fake.Started).toBe(0)
			env.Hold = hold
			fake.Machine:Enable()
			t.expect(fake.Machine:IsEnabled()).toBe(true)
			t.expect(#fake.Started).toBe(1)
			t.expect(fake.Held[alice]).toBe(true)
		end)

		t.it("Enable: the first round is owed at once, so an error after the setup still starts it on the next Step", function()
			local fake = RotationFakes.new()
			local env: any = fake.Env
			local armed = true
			env.GetMatchPhase = function(): string
				if armed and fake.Machine:IsEnabled() then
					armed = false
					error("phase exploded") -- the first read once the rotation is on: _startNext's
				end
				return fake.Phase
			end
			t.expect(function()
				fake.Machine:Enable()
			end).toThrow("phase exploded")
			t.expect(fake.Machine:IsEnabled()).toBe(true)
			t.expect(#fake.Started).toBe(0)
			fake:Run(0.1)
			t.expect(#fake.Started).toBe(1)
		end)
	end)

	t.describe("SpecialService.Motion: the sweep's exclude list per cast (server_match#44)", function()
		if RunService:IsRunning() or Workspace:FindFirstChild(BOTS) ~= nil or #Players:GetPlayers() > 0 then
			t.skip("a character container that appears after Begin is not world (Edit mode, no " .. BOTS .. " yet)", function() end)
			return
		end
		t.it("a character container that appears after Begin is not world (the stand-in for a respawned character)", function()
			local fixture = Instance.new("Folder")
			fixture.Name = "LowsMatchSpec"
			fixture.Archivable = false
			local root = Instance.new("Part")
			root.Name = "Root"
			root.Anchored = true
			root.CanCollide = false
			root.CanQuery = false
			root.Size = Vector3.new(2, 2, 2)
			root.CFrame = CFrame.new(SPOT)
			root.Parent = fixture
			fixture.Parent = Workspace
			local bots: Folder? = nil
			local ok, problem = pcall(function()
				local handle = Motion.Begin(root, nil)
				local start = handle.Feet
				-- the container only appears now, with a body across the way down
				local folder = Instance.new("Folder")
				folder.Name = BOTS
				folder.Archivable = false
				bots = folder
				local body = Instance.new("Part")
				body.Name = "Body"
				body.Anchored = true
				body.Size = Vector3.new(8, 1, 8)
				body.CFrame = CFrame.new(start - Vector3.new(0, 3, 0))
				body.Parent = folder
				folder.Parent = Workspace
				local result = Motion.Move(handle, Vector3.new(0, -6, 0))
				Motion.End(handle, Vector3.zero)
				t.expect(result.Grounded).toBe(false)
				t.expect(result.Feet.Y).toBeCloseTo(start.Y - 6, 1e-3)
			end)
			local made = bots
			if made ~= nil then
				made:Destroy()
			end
			fixture:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end

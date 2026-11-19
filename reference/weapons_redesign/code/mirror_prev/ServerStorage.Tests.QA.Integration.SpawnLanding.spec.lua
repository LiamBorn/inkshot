--!strict
--[[
	QA/Integration/SpawnLanding — the "KidGround rejected: NotGrounded" watch item (HANDOFF queue,
	Chats 06B / 13 / 23): the Studio player is respawned several times by the LIVE RespawnService and
	must land from the 18-stud drop without a single movement report (a respawn landing is never a
	cheat). Runs through the DevBridge with the real client simulating the character:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Integration/SpawnLanding" })
	Freeze the client input first when someone may use the Studio window (handoffs/06-squid.md).
	Skipped outside a running playtest with a player.
	Owner: Chat 26 (QA).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local RESPAWNS = 4
local CATEGORIES = { "Movement.State", "Movement.Teleport", "Movement.Speed", "Movement.Flight" }

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not QaKit.live() or player == nil then
		t.skip("spawn landings (needs a running playtest with a player)", function() end)
		return
	end
	local S = QaKit.services({ "CharacterService", "MatchService", "RespawnService", "SecurityService" })

	local function reports(): { [string]: number }
		local counts: { [string]: number } = {}
		for _, category in CATEGORIES do
			counts[category] = S.SecurityService:GetViolationCount(player, category)
		end
		return counts
	end

	t.it("lands from every respawn drop without a movement report", function()
		local combatant = S.CharacterService:GetCombatantByPlayer(player)
		t.expect(combatant).never.toBeNil()
		local id = combatant.Id
		-- Settle first: a respawn right after another spec's teleport is not what we measure.
		QaKit.waitFor(function(): boolean
			return S.CharacterService:GetState(id) == CharacterState.Id.KidGround
		end, 10)
		task.wait(1)
		local before = reports()
		local lines: { string } = {}
		local capture = QaKit.captureLog()
		local landed = 0
		for _ = 1, RESPAWNS do
			S.RespawnService:SpawnNow(id)
			-- The new life starts in the air (the drop), then the client lands it.
			QaKit.waitFor(function(): boolean
				return S.CharacterService:GetState(id) == CharacterState.Id.KidAir
			end, 6)
			if QaKit.waitFor(function(): boolean
				return S.CharacterService:GetState(id) == CharacterState.Id.KidGround
			end, 8) then
				landed += 1
			end
			task.wait(0.75)
		end
		capture:Stop()
		for _, entry in capture.Entries do
			if string.find(entry.Message, "Movement.", 1, true) ~= nil then
				table.insert(lines, entry.Message)
			end
		end
		local after = reports()
		local delta: { string } = {}
		for _, category in CATEGORIES do
			local added = after[category] - before[category]
			if added > 0 then
				table.insert(delta, category .. " +" .. added)
			end
		end
		t.expect(landed).toBe(RESPAWNS)
		t.expect(delta).toEqual({})
		t.expect(lines).toEqual({})
	end)
end

--!strict
--[[
	Integration (playtest, Server): the live CharacterService registers players, replicates records,
	rigs characters (ball collider only, neutralised Humanoid) and runs the bot lifecycle.

	These specs need the RUNNING services, so they must execute inside the game server VM through the
	Studio DevBridge (DEV_WORKFLOW §2), during a playtest on the Server datamodel:
		game:GetService("ServerScriptService").Server.DevBridge:Invoke("RunTests", { Filter = "Integration" })
	Anywhere else (Edit mode, plain execute_luau requires) they are reported as skipped.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ATTR = Keys.CombatantAttributes

return function(t: TestKit.Context)
	if not CharacterService:IsStarted() then
		t.skip("requires the running CharacterService (run inside the game server VM)", function() end)
		return
	end

	t.it("registers every player with a replicated record and a rigged character", function()
		local players = Players:GetPlayers()
		t.expect(#players).toBeGreaterThan(0)
		local records = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
		t.expect(records).never.toBeNil()
		for _, player in players do
			local combatant = CharacterService:GetCombatantByPlayer(player)
			t.expect(combatant).never.toBeNil()
			if combatant == nil or records == nil then
				continue
			end
			t.expect(player:GetAttribute(Keys.PlayerAttributes.CombatantId)).toBe(combatant.Id)
			local record = records:FindFirstChild(tostring(combatant.Id))
			t.expect(record).toBe(combatant.Record)
			t.expect(combatant.Record:GetAttribute(ATTR.Kind)).toBe("Player")
			t.expect(combatant.Record:GetAttribute(ATTR.UserId)).toBe(player.UserId)
			t.expect(typeof(combatant.Record:GetAttribute(ATTR.Ink))).toBe("number")

			local character = player.Character
			t.expect(character).never.toBeNil()
			if character == nil then
				continue
			end
			t.expect(combatant.Character).toBe(character)
			t.expect(character:GetAttribute(Keys.CharacterAttributes.CombatantId)).toBe(combatant.Id)
			-- (2026-10-12, live fix "streaming pop") never streamed out (KeepStreamed: one deferred step after the spawn)
			t.expect(character.ModelStreamingMode).toBe(Enum.ModelStreamingMode.Persistent)
			local state = CharacterService:GetState(combatant.Id)
			t.expect(CharacterState.GetInfo(state).Alive).toBe(true)
			t.expect(combatant.Record:GetAttribute(ATTR.State)).toBe(state)

			local root = CharacterRig.FindRoot(character)
			t.expect(root).never.toBeNil()
			if root == nil then
				continue
			end
			t.expect(CharacterService:GetRootPart(combatant.Id)).toBe(root)
			t.expect((root :: any).Shape).toBe(Enum.PartType.Ball)
			t.expect(root.Size).toBeCloseTo(CharacterRig.GetColliderSize(), 1e-4)
			-- The server's copy stays in kid form (the owning client switches the form colliders locally).
			t.expect(root.CanCollide).toBe(true)
			t.expect(root.CollisionGroup).toBe(CharacterRig.CollisionGroups.Body)
			local colliders = CharacterRig.FindFormColliders(root)
			t.expect(colliders).never.toBeNil()
			if colliders ~= nil then
				t.expect(colliders.KidTop.CollisionGroup).toBe(CharacterRig.CollisionGroups.Body)
				t.expect(colliders.Squid.CollisionGroup).toBe(CharacterRig.CollisionGroups.Squid)
				t.expect(colliders.Squid.Massless).toBe(true)
			end
			for _, descendant in character:GetDescendants() do
				if descendant:IsA("BasePart") and descendant ~= root and not CharacterRig.IsColliderPart(descendant) then
					t.expect(descendant.CanCollide).toBe(false)
					t.expect(descendant.CanQuery).toBe(false)
					t.expect(descendant.Massless).toBe(true)
					t.expect(descendant.CollisionGroup).toBe(CharacterRig.CollisionGroups.Visual)
				end
			end
			-- Chat 06B: the hidden gameplay character has no default Animate script.
			t.expect(character:FindFirstChild(CharacterRig.DefaultAnimateName)).toBeNil()
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid ~= nil then
				t.expect(humanoid.EvaluateStateMachine).toBe(false)
			end
			t.expect(CharacterService:GetCombatantByInstance(root)).toBe(combatant)
		end
	end)

	t.it("receives ClientReady and confirms the client's predicted ground state over Net", function()
		local MovementValidationService = require(ServerScriptService.Server.Services.MovementValidationService)
		for _, player in Players:GetPlayers() do
			local combatant = CharacterService:GetCombatantByPlayer(player)
			if combatant == nil or combatant.Character == nil then
				continue
			end
			t.expect(CharacterService:IsClientReady(combatant.Id)).toBe(true)
			-- An idle player standing on the ground has requested KidGround and the server confirmed it.
			local deadline = os.clock() + 2
			local grounded = false
			while os.clock() < deadline do
				grounded = MovementValidationService:GetGroundSample(combatant.Id).Grounded
				if grounded and CharacterService:GetState(combatant.Id) == CharacterState.Id.KidGround then
					break
				end
				task.wait(0.1)
			end
			if grounded then
				t.expect(CharacterService:GetState(combatant.Id)).toBe(CharacterState.Id.KidGround)
				t.expect(combatant.Record:GetAttribute(ATTR.State)).toBe(CharacterState.Id.KidGround)
			end
		end
	end)

	t.it("spawns, resolves, despawns and unregisters a bot; ids are never reused", function()
		local bot = CharacterService:RegisterBot("IntegrationBot")
		local lastId = 0
		for _, combatant in CharacterService:GetCombatants() do
			lastId = math.max(lastId, combatant.Id)
		end
		t.expect(bot.Id).toBe(lastId)
		t.expect(bot.Kind).toBe("Bot")

		local model = CharacterService:SpawnCharacter(bot.Id, CFrame.new(5000, 400, 5000)) -- far from any test geometry
		t.expect(model).never.toBeNil()
		if model ~= nil then
			local folder = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
			t.expect(model.Parent).toBe(folder)
			t.expect(model.ModelStreamingMode).toBe(Enum.ModelStreamingMode.Persistent) -- (2026-10-12, live fix "streaming pop")
			t.expect(model:GetAttribute(Keys.CharacterAttributes.CombatantId)).toBe(bot.Id)
			local root = CharacterService:GetRootPart(bot.Id)
			t.expect(root).never.toBeNil()
			if root ~= nil then
				t.expect(CharacterService:GetCombatantByInstance(root)).toBe(bot)
				t.expect(root:GetNetworkOwner()).toBeNil()
			end
			t.expect(CharacterService:GetState(bot.Id)).toBe(CharacterState.Id.KidAir)
			CharacterService:DespawnCharacter(bot.Id)
			t.expect(model.Parent).toBeNil()
			t.expect(CharacterService:GetState(bot.Id)).toBe(CharacterState.Id.None)
		end

		local record = bot.Record
		CharacterService:UnregisterBot(bot.Id)
		t.expect(CharacterService:GetCombatant(bot.Id)).toBeNil()
		t.expect(record.Parent).toBeNil()

		local next = CharacterService:RegisterBot("IntegrationBot2")
		t.expect(next.Id).toBeGreaterThan(bot.Id)
		CharacterService:UnregisterBot(next.Id)
	end)
end

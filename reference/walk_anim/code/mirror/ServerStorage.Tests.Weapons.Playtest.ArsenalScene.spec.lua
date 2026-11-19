--!strict
--[[
	Playtest scene (Server datamodel, through the DevBridge; NOT part of the Integration filter) for the
	wave H arsenal's client checks and screenshots (Chat 32, WAVE_H §4.4):
		task.spawn(function()
			game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Weapons/Playtest/ArsenalScene" })
		end)
	then poll ServerScriptService.Server attribute "ArsenalScene" ("building" -> JSON of the ids and
	points when ready -> "done").

	A Team Deathmatch (NoRewards) with the Studio player and one spec bot (no AI) on a platform built
	high above the map inside Workspace.ActiveMap (removed afterwards): the player respawns at the
	platform centre facing the enemy bot TARGET studs away (held, anchored, facing the player). The client
	check script freezes the player's movement input (MovementController DevBridge Override), drives its
	weapon (WeaponController DevBridge: Trigger, Slot, Reload; CameraController "Scripted" to aim at a
	zone) and reads the puppets (CharacterVisuals DevCommand "Gear"). The target stays alive (its health
	is reset once below half). Holds HOLD seconds (attribute "ArsenalSceneHold" on
	ServerScriptService.Server overrides; "ArsenalSceneStop" = true ends it early). Skipped outside
	playtests and without a player.
	Owner: Chat 32.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterRig = require(game:GetService("ReplicatedStorage").Shared.Movement.CharacterRig)
local CharacterState = require(game:GetService("ReplicatedStorage").Shared.Types.CharacterState)
local Keys = require(game:GetService("ReplicatedStorage").Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bots.Support.Live)

local HOLD = 120
local TARGET = 14 -- studs from the player to the target bot
local STATE = "ArsenalScene"
local FEET = CharacterRig.GetFeetOffset()
local SHORT_PHASES = { Loading = 0.5, Intro = 0.5, Ended = 1, Results = 0.5, Resetting = 0.5 }

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.1)
	end
	return true
end

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
		or player == nil
	then
		t.skip("arsenal scene (needs a playtest with the Studio player: Server datamodel)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local CharacterService = require(Services.CharacterService) :: any
	local DamageService = require(Services.DamageService) :: any
	local MapService = require(Services.MapService) :: any
	local MatchService = require(Services.MatchService) :: any
	local MovementValidationService = require(Services.MovementValidationService) :: any
	local TeamService = require(Services.TeamService) :: any
	local BotIdentity = require(ServerScriptService.Server.Bots.BotIdentity)

	t.it("holds the arsenal scene: the anchored player facing an enemy bot", function()
		local root = ServerScriptService.Server
		root:SetAttribute(STATE, "building")
		local scale = Live.LoadScale()
		local unclean = Live.Clean(Live.Services(), scale)
		if unclean ~= nil then
			t.fail("clean start: " .. unclean)
		end
		local me = CharacterService:GetCombatantByPlayer(player)
		t.expect(me).never.toBeNil()
		local targetId: number? = nil
		local scene: Model? = nil
		local ok, problem = pcall(function()
			local id = CharacterService:RegisterBot(BotIdentity.NextName()).Id
			targetId = id
			MatchService:SetEnvironmentOverrides({
				GetCombatants = function(): { any }
					return { CharacterService:GetCombatantByPlayer(player), CharacterService:GetCombatant(id) }
				end,
			})
			MatchService:SetPhaseDurations(SHORT_PHASES)
			local mapId = MapService:GetActiveMapId()
			if mapId == nil or not MapService:SupportsMode(mapId, "TeamDeathmatch") then
				for _, candidate in MapService:GetMapIds() do
					if MapService:SupportsMode(candidate, "TeamDeathmatch") then
						mapId = candidate
						break
					end
				end
			end
			MatchService:StartMatch({ ModeId = "TeamDeathmatch", MapId = mapId, Duration = 600, NoRewards = true })
			if not waitFor(function(): boolean
				return MatchService:GetPhase() == "Playing"
			end, 30 * scale) then
				t.fail("the match never reached Playing (phase " .. tostring(MatchService:GetPhase()) .. ")")
			end
			local myTeam = TeamService:GetTeam(me.Id)
			local otherTeam = if myTeam == 1 then 2 else 1
			if TeamService:GetTeam(id) ~= otherTeam then
				TeamService:SetTeam(id, otherTeam)
			end

			-- the platform high above the map (inside ActiveMap)
			local map = MapService:GetActiveMap() :: Model
			local boxCFrame, boxSize = map:GetBoundingBox()
			local origin = Vector3.new(boxCFrame.Position.X, boxCFrame.Position.Y + boxSize.Y / 2 + 120, boxCFrame.Position.Z)
			local model = Instance.new("Model")
			model.Name = "Chat32ArsenalScene"
			local floor = Instance.new("Part")
			floor.Name = "Floor"
			floor.Size = Vector3.new(80, 2, 80)
			floor.CFrame = CFrame.new(origin - Vector3.new(0, 1, 0))
			floor.Anchored = true
			floor.Color = Color3.fromRGB(196, 200, 210)
			floor.Material = Enum.Material.SmoothPlastic
			floor.Parent = model
			model.Parent = map
			scene = model

			-- the player at the centre facing -Z, the target TARGET studs ahead facing the player
			local function hold(combatantId: number, feet: Vector3, look: Vector3)
				if not waitFor(function(): boolean
					return CharacterService:GetRootPart(combatantId) ~= nil and CharacterState.GetInfo(CharacterService:GetState(combatantId)).Alive
				end, 15 * scale) then
					t.fail(string.format("combatant %d never spawned", combatantId))
				end
				MovementValidationService:GrantGrace(combatantId, 5)
				local rootPart = CharacterService:GetRootPart(combatantId) :: BasePart
				rootPart.Anchored = true
				rootPart.AssemblyLinearVelocity = Vector3.zero
				local model = CharacterService:GetCharacter(combatantId) :: Model
				model:PivotTo(CFrame.lookAt(feet + Vector3.new(0, FEET + 0.05, 0), look + Vector3.new(0, FEET + 0.05, 0)))
				CharacterService:RemoveModifier(combatantId, CharacterState.Modifier.SpawnProtected)
				if CharacterService:GetState(combatantId) ~= CharacterState.Id.KidGround then
					CharacterService:SetState(combatantId, CharacterState.Id.KidGround, "ArsenalScene")
				end
				DamageService:ResetHealth(combatantId)
			end
			local playerFeet = origin
			local targetFeet = origin + Vector3.new(0, 0, -TARGET)
			-- the player respawns on the platform (its client owns its motion: the client check freezes
			-- its movement input with MovementController's DevBridge Override); the target is held
			CharacterService:SpawnCharacter(
				me.Id,
				CFrame.lookAt(playerFeet + Vector3.new(0, FEET + 0.05, 0), targetFeet + Vector3.new(0, FEET + 0.05, 0))
			)
			if not waitFor(function(): boolean
				return CharacterService:GetRootPart(me.Id) ~= nil and CharacterState.GetInfo(CharacterService:GetState(me.Id)).Alive
			end, 15 * scale) then
				t.fail("the player never spawned on the platform")
			end
			CharacterService:RemoveModifier(me.Id, CharacterState.Modifier.SpawnProtected)
			hold(id, targetFeet, playerFeet)
			root:SetAttribute(STATE, HttpService:JSONEncode({
				Player = me.Id,
				Target = id,
				PlayerFeet = { playerFeet.X, playerFeet.Y, playerFeet.Z },
				TargetFeet = { targetFeet.X, targetFeet.Y, targetFeet.Z },
			}))

			-- hold: the target in place and alive
			local holdFor = root:GetAttribute("ArsenalSceneHold")
			local deadline = os.clock() + (if type(holdFor) == "number" then holdFor else HOLD)
			while os.clock() < deadline and root:GetAttribute("ArsenalSceneStop") ~= true do
				if DamageService:IsAlive(id) and DamageService:GetHealth(id) < DamageService:GetMaxHealth(id) * 0.5 then
					DamageService:ResetHealth(id)
				end
				if not DamageService:IsAlive(id) and CharacterService:GetRootPart(id) ~= nil then
					hold(id, targetFeet, playerFeet)
				end
				MovementValidationService:GrantGrace(me.Id, 2)
				task.wait(0.25)
			end
		end)
		-- cleanup (always)
		pcall(function()
			MatchService:EndMatch("ArsenalScene cleanup")
		end)
		waitFor(function(): boolean
			local phase = MatchService:GetPhase()
			return phase == "Waiting" or phase == "Lobby"
		end, 15)
		pcall(function()
			MatchService:SetEnvironmentOverrides(nil)
			MatchService:SetPhaseDurations(nil)
		end)
		if targetId ~= nil then
			pcall(function()
				CharacterService:UnregisterBot(targetId)
			end)
		end
		if scene ~= nil then
			(scene :: Model):Destroy()
		end
		root:SetAttribute("ArsenalSceneStop", nil)
		root:SetAttribute(STATE, "done")
		if not ok then
			error(problem, 0)
		end
	end)
end

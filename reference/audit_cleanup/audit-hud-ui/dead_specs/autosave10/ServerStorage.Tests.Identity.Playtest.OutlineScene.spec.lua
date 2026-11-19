--!strict
--[[
	Playtest scene (Server datamodel, through the DevBridge; NOT part of the Integration filter). Holds
	a deterministic scene for the client-side outline checks and screenshots (Chat 36, WAVE_H §1):
		task.spawn(function()
			game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Identity/Playtest/OutlineScene" })
		end)
	then poll ServerScriptService.Server attribute "OutlineScene" ("building" -> JSON of the ids when
	ready -> "done").

	A Team Deathmatch (NoRewards) with the Studio player and four spec bots (no AI, realistic names
	from BotIdentity), on a platform built high above the map inside Workspace.ActiveMap (removed
	afterwards). Seen from the scene camera (the wall part's attributes "SceneCamera" / "SceneFocus";
	the client puts CameraController in "Scripted" mode there), a teammate and an enemy stand behind
	a wall, a teammate and an enemy in view. Expected on the client (CharacterVisuals DevCommand
	"Outline"): hidden teammate = green outline AlwaysOnTop; visible teammate = none; visible enemy =
	red outline Occluded, with the hit fill flashing (the player hits it every HitInterval s through
	DamageService, so CombatFeedback reaches the client); hidden enemy = its Occluded outline draws
	nothing through the wall.
	Holds for HOLD seconds (attribute "OutlineSceneHold" on ServerScriptService.Server overrides;
	"OutlineSceneStop" = true ends it early). Skipped outside playtests and without a player.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bots.Support.Live)

local HOLD = 60
local HIT_INTERVAL = 0.25
local STATE = "OutlineScene"
local FEET = CharacterRig.GetFeetOffset()
local SHORT_PHASES = { Loading = 0.5, Intro = 0.5, Ended = 1, Results = 0.5, Resetting = 0.5 }

-- Scene layout relative to the platform centre (studs): the wall spans x -14..2 at z -10.
local CAMERA = Vector3.new(0, 6, 22)
local FOCUS = Vector3.new(0, 3, -12)
local SPOTS = {
	AllyHidden = Vector3.new(-10, 0, -20),
	EnemyHidden = Vector3.new(-4, 0, -20),
	AllyVisible = Vector3.new(10, 0, -14),
	EnemyVisible = Vector3.new(5, 0, -16),
}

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

local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local created = Instance.new("Part")
	created.Name = name
	created.Size = size
	created.CFrame = cframe
	created.Anchored = true
	created.Color = color
	created.Material = Enum.Material.SmoothPlastic
	created.TopSurface = Enum.SurfaceType.Smooth
	created.BottomSurface = Enum.SurfaceType.Smooth
	created.Parent = parent
	return created
end

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
		or player == nil
	then
		t.skip("outline scene (needs a playtest with the Studio player: Server datamodel)", function() end)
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

	t.it("holds the outline scene: teammate / enemy behind a wall and in view, enemy hit flashes", function()
		local root = ServerScriptService.Server
		root:SetAttribute(STATE, "building")
		local scale = Live.LoadScale()
		local unclean = Live.Clean(Live.Services(), scale)
		if unclean ~= nil then
			t.fail("clean start: " .. unclean)
		end
		local me = CharacterService:GetCombatantByPlayer(player)
		t.expect(me).never.toBeNil()
		local bots: { [string]: number } = {}
		local ids: { number } = {}
		local scene: Model? = nil
		local ok, problem = pcall(function()
			for _, role in { "AllyHidden", "EnemyHidden", "AllyVisible", "EnemyVisible" } do
				local id = CharacterService:RegisterBot(BotIdentity.NextName()).Id
				bots[role] = id
				table.insert(ids, id)
			end
			MatchService:SetEnvironmentOverrides({
				GetCombatants = function(): { any }
					local list = { CharacterService:GetCombatantByPlayer(player) }
					for _, id in ids do
						table.insert(list, CharacterService:GetCombatant(id))
					end
					return list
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

			-- teams: the player's team for the teammates, the other one for the enemies
			local myTeam = TeamService:GetTeam(me.Id)
			local otherTeam = if myTeam == 1 then 2 else 1
			for role, id in bots do
				local wanted = if string.sub(role, 1, 4) == "Ally" then myTeam else otherTeam
				if TeamService:GetTeam(id) ~= wanted then
					TeamService:SetTeam(id, wanted)
				end
			end

			-- the platform and the wall, high above the map (inside ActiveMap: the map hides teammates)
			local map = MapService:GetActiveMap() :: Model
			local boxCFrame, boxSize = map:GetBoundingBox()
			local origin = Vector3.new(boxCFrame.Position.X, boxCFrame.Position.Y + boxSize.Y / 2 + 120, boxCFrame.Position.Z)
			local model = Instance.new("Model")
			model.Name = "Chat36OutlineScene"
			part("Floor", Vector3.new(90, 2, 90), CFrame.new(origin - Vector3.new(0, 1, 0)), Color3.fromRGB(196, 200, 210), model)
			local wall = part("Wall", Vector3.new(16, 12, 1.5), CFrame.new(origin + Vector3.new(-6, 6, -10)), Color3.fromRGB(70, 74, 88), model)
			model.Parent = map
			scene = model
			local cameraPosition = origin + CAMERA
			wall:SetAttribute("SceneCamera", CFrame.lookAt(cameraPosition, origin + FOCUS))
			wall:SetAttribute("SceneFocus", origin + FOCUS)

			-- stand every bot on its spot, facing the camera, out of spawn protection
			local function hold(id: number, spot: Vector3)
				if not waitFor(function(): boolean
					return CharacterService:GetRootPart(id) ~= nil and CharacterState.GetInfo(CharacterService:GetState(id)).Alive
				end, 15 * scale) then
					t.fail(string.format("bot %d never spawned", id))
				end
				MovementValidationService:GrantGrace(id, 5)
				local rootPart = CharacterService:GetRootPart(id) :: BasePart
				rootPart.Anchored = true
				rootPart.AssemblyLinearVelocity = Vector3.zero
				local feet = origin + spot
				local look = Vector3.new(cameraPosition.X, feet.Y, cameraPosition.Z)
				local model = CharacterService:GetCharacter(id) :: Model
				model:PivotTo(CFrame.lookAt(feet + Vector3.new(0, FEET + 0.05, 0), look + Vector3.new(0, FEET + 0.05, 0)))
				CharacterService:RemoveModifier(id, CharacterState.Modifier.SpawnProtected)
				if CharacterService:GetState(id) ~= CharacterState.Id.KidGround then
					CharacterService:SetState(id, CharacterState.Id.KidGround, "OutlineScene")
				end
			end
			for role, id in bots do
				hold(id, SPOTS[role])
			end
			root:SetAttribute(STATE, HttpService:JSONEncode({
				Player = me.Id,
				Team = myTeam,
				AllyHidden = bots.AllyHidden,
				EnemyHidden = bots.EnemyHidden,
				AllyVisible = bots.AllyVisible,
				EnemyVisible = bots.EnemyVisible,
				Names = {
					AllyHidden = CharacterService:GetCombatant(bots.AllyHidden).DisplayName,
					EnemyHidden = CharacterService:GetCombatant(bots.EnemyHidden).DisplayName,
					AllyVisible = CharacterService:GetCombatant(bots.AllyVisible).DisplayName,
					EnemyVisible = CharacterService:GetCombatant(bots.EnemyVisible).DisplayName,
				},
			}))

			-- hold: the player keeps hitting the visible enemy (hit flash on the client)
			local holdFor = root:GetAttribute("OutlineSceneHold")
			local deadline = os.clock() + (if type(holdFor) == "number" then holdFor else HOLD)
			local hits = 0
			while os.clock() < deadline and root:GetAttribute("OutlineSceneStop") ~= true do
				local victim = bots.EnemyVisible
				if DamageService:IsAlive(victim) then
					local result = DamageService:ApplyDamage({
						VictimId = victim,
						AttackerId = me.Id,
						Amount = 1,
						SourceKind = "Weapon",
						WeaponId = "InkAK",
						SourcePosition = cameraPosition,
					})
					if result.Applied > 0 then
						hits += 1
					end
					if DamageService:GetHealth(victim) < DamageService:GetMaxHealth(victim) * 0.5 then
						DamageService:ResetHealth(victim)
					end
				end
				task.wait(HIT_INTERVAL)
			end
			t.expect(hits).toBeGreaterThan(0)
		end)
		-- cleanup (always)
		pcall(function()
			MatchService:EndMatch("OutlineScene cleanup")
		end)
		waitFor(function(): boolean
			local phase = MatchService:GetPhase()
			return phase == "Waiting" or phase == "Lobby"
		end, 15)
		pcall(function()
			MatchService:SetEnvironmentOverrides(nil)
			MatchService:SetPhaseDurations(nil)
		end)
		for _, id in ids do
			pcall(function()
				CharacterService:UnregisterBot(id)
			end)
		end
		if scene ~= nil then
			(scene :: Model):Destroy()
		end
		root:SetAttribute("OutlineSceneStop", nil)
		root:SetAttribute(STATE, "done")
		if not ok then
			error(problem, 0)
		end
	end)
end

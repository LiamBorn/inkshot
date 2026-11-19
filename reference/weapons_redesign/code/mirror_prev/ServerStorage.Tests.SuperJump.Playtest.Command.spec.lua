--!strict
--[[
	Playtest command runner for the manual Super Jump / tactical map checks (Chat 13). It does NOTHING
	unless its own ModuleScript carries a `Command` attribute (set from execute_luau on the Server
	datamodel during a playtest; the play datamodel is discarded when the playtest stops):

		local spec = game.ServerStorage.Tests.SuperJump.Playtest["Command.spec"]
		spec:SetAttribute("Command", "Demo")            -- + optional "Args" (JSON)
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "SuperJump/Playtest" })
		return spec:GetAttribute("Result")              -- JSON

	Commands (the first player's combatant):
	  Demo   two teammate bots and one enemy bot held at spots on the map, plus turf for both teams
	         painted through the real PaintService (what the tactical map and minimap show);
	  Jump   {Target = "Spawn" | 1 | 2} super jump the player to its pad or a demo teammate;
	  Status the player's state, team and the demo bots;
	  Clear  removes the demo bots.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local FEET = CharacterRig.GetFeetOffset()

type Handler = (combatantId: number, args: { [string]: any }) -> { [string]: any }

-- The demo bots (module state persists in the game VM's require cache between runs).
local demo: { Allies: { number }, Enemies: { number } } = { Allies = {}, Enemies = {} }

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.05)
	end
	return predicate()
end

local function services(): { [string]: any }
	return {
		Character = (require :: any)(Services.CharacterService),
		Movement = (require :: any)(Services.MovementValidationService),
		Paint = (require :: any)(Services.PaintService),
		SuperJump = (require :: any)(Services.SuperJumpService),
		Team = (require :: any)(Services.TeamService),
	}
end

local function clearDemo(s: { [string]: any })
	for _, list in { demo.Allies, demo.Enemies } do
		for _, id in list do
			if s.Character:GetCombatant(id) ~= nil then
				s.Character:UnregisterBot(id)
			end
		end
		table.clear(list)
	end
end

local function spawnHeld(s: { [string]: any }, name: string, teamId: number, spot: Vector3): number
	local bot = s.Character:RegisterBot(name)
	if s.Team:GetTeam(bot.Id) ~= teamId then
		s.Team:SetTeam(bot.Id, teamId)
	end
	waitFor(function()
		return s.Character:GetRootPart(bot.Id) ~= nil
	end, 8)
	local root = s.Character:GetRootPart(bot.Id)
	if root ~= nil then
		s.Movement:GrantGrace(bot.Id, 3)
		root.Anchored = true
		local model = s.Character:GetCharacter(bot.Id)
		if model ~= nil then
			model:PivotTo(CFrame.new(spot + Vector3.new(0, FEET, 0)))
		end
	end
	return bot.Id
end

local COMMANDS: { [string]: Handler } = {
	Demo = function(combatantId: number, _args: { [string]: any }): { [string]: any }
		local s = services()
		clearDemo(s)
		local team = s.Team:GetTeam(combatantId)
		local enemyTeam = if team == 1 then 2 else 1
		table.insert(demo.Allies, spawnHeld(s, "Ally_Kelp", team, Vector3.new(-30, 0, 24)))
		table.insert(demo.Allies, spawnHeld(s, "Ally_Coral", team, Vector3.new(34, 0, -30)))
		table.insert(demo.Enemies, spawnHeld(s, "Rival_Urchin", enemyTeam, Vector3.new(10, 0, 56)))
		-- turf for both teams (seeded spots), credited to the demo bots
		local rng = Random.new(1313)
		local painted = 0
		for i = 1, 28 do
			local ownerTeam = if i % 2 == 0 then team else enemyTeam
			local source = { OwnerId = s.Team:GetPaintOwnerId(if ownerTeam == team then demo.Allies[1] else demo.Enemies[1]), CombatantId = nil, Kind = "System" }
			local x = rng:NextNumber(-58, 58)
			local zSign = if ownerTeam == team then -1 else 1
			local z = zSign * rng:NextNumber(0, 90)
			if (team == 2) then
				z = -z
			end
			local ok = pcall(function()
				s.Paint:Paint(source, { Position = Vector3.new(x, 0.5, z), Radius = rng:NextNumber(5, 11), Normal = Vector3.yAxis })
			end)
			if ok then
				painted += 1
			end
		end
		return { Allies = demo.Allies, Enemies = demo.Enemies, Painted = painted, Team = team }
	end,

	Jump = function(combatantId: number, args: { [string]: any }): { [string]: any }
		local s = services()
		local target = args.Target
		local request: { [string]: any }
		if target == "Spawn" or target == nil then
			request = { TargetKind = "Spawn" }
		else
			request = { TargetKind = "Combatant", TargetCombatantId = demo.Allies[tonumber(target) or 1] }
		end
		local ok, reason = s.SuperJump:SubmitJump(combatantId, request)
		return { Ok = ok, Reason = reason }
	end,

	Status = function(combatantId: number, _args: { [string]: any }): { [string]: any }
		local s = services()
		local state = s.Character:GetState(combatantId)
		local root = s.Character:GetRootPart(combatantId)
		return {
			State = CharacterState.GetName(state),
			Team = s.Team:GetTeam(combatantId),
			Position = if root ~= nil then tostring(root.Position) else nil,
			Allies = demo.Allies,
			Enemies = demo.Enemies,
			Jumping = s.SuperJump:IsJumping(combatantId),
		}
	end,

	Clear = function(_combatantId: number, _args: { [string]: any }): { [string]: any }
		clearDemo(services())
		return { Cleared = true }
	end,
}

return function(t: TestKit.Context)
	local command = script:GetAttribute("Command")
	if type(command) ~= "string" or command == "" then
		t.skip("no Command attribute set (manual playtest helper)", function() end)
		return
	end
	t.it("runs the playtest command " .. command, function()
		script:SetAttribute("Command", nil)
		local handler = COMMANDS[command]
		assert(handler ~= nil, "unknown command " .. command)
		local player = Players:GetPlayers()[1]
		assert(player ~= nil, "no player")
		local character = (require :: any)(Services.CharacterService)
		local combatant = character:GetCombatantByPlayer(player)
		assert(combatant ~= nil, "the player has no combatant")
		local argsText = script:GetAttribute("Args")
		local args = if type(argsText) == "string" then HttpService:JSONDecode(argsText) else {}
		script:SetAttribute("Args", nil)
		local result = handler(combatant.Id, args)
		script:SetAttribute("Result", HttpService:JSONEncode(result))
	end)
end

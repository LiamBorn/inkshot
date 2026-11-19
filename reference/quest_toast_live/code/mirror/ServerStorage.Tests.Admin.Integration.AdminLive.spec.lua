--!strict
--[[
	Integration (playtest, Server), admin panel 2026-10-08 (movement helper, CONTRACT §6, PLAN §8):
	the movement commands on the Studio player and a bot in a DEV round, through the real command
	modules and the live AdminService.Actions: bring, freeze, to, tp, a player freeze, then fly (the
	player is lifted 20 studs and must hover, then land once fly is off). Positions are checked on the
	server, and no Movement.Teleport / Flight / Speed report may come for either combatant
	(MovementValidationService.Flagged, SecurityService:GetViolationCount).

	Needs the RUNNING services and a round in Playing with the Studio player deployed and a bot. The player
	is made Invulnerable for the run (bots shoot back). Edit mode: skipped. Targets are CONTRACT §5 Target
	tables (meT), never raw Players. Freeze puts both in AdminLocked (2026-10-08).

	How to run it: NOT through Server.DevBridge:Invoke("RunTests"), which pauses the rotation and aborts the
	round first (the spec then only skips). In a playtest that is yours, once the DEV Turf War is Playing
	with you deployed and a bot alive, create a temporary server Script from the Server datamodel and read
	its attributes about 15 s later (the run yields), then destroy it:
		local s = Instance.new("Script")
		s.Name = "AdminLiveRun"
		s.Archivable = false
		s.Source = 'local r = require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Admin/Integration" }) '
			.. 'script:SetAttribute("Report", (string.match(r.Report, "^[^\\n]*"))) script:SetAttribute("Failures", #r.Failures)'
		s.Parent = game.ServerScriptService
	A plain require (not FreshRequire) keeps the live AdminService.Actions instance under test.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Services = ServerScriptService.Server.Services
local CharacterService = require(Services.CharacterService)
local MovementValidationService = require(Services.MovementValidationService)
local SecurityService = require(Services.SecurityService)
local Actions = require(Services.AdminService.Actions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local CATEGORIES = { "Movement.Teleport", "Movement.Flight", "Movement.Speed" }
local FEET = CharacterRig.GetFeetOffset()

type Flag = { Id: number, Category: string, Detail: string }

local function command(name: string): any
	return (require :: any)(Services.AdminService.Commands:FindFirstChild(name))
end

local function describe(targets: { any }): string
	local names: { string } = {}
	for _, target in targets do
		table.insert(names, tostring(target.Name))
	end
	return table.concat(names, ", ")
end

local function ctxFor(player: Player): any
	return {
		Caller = player,
		Actions = Actions,
		IsStudio = true,
		DryRun = false,
		Ok = function(fmt: string, ...: any): any
			return { Ok = true, Text = string.format(fmt, ...) }
		end,
		Fail = function(fmt: string, ...: any): any
			return { Ok = false, Text = string.format(fmt, ...) }
		end,
		Describe = describe,
	}
end

-- The Studio player deployed and alive in the round, and a living bot.
local function findCast(): (Player?, number?, number?)
	local player: Player? = nil
	local playerId: number? = nil
	for _, candidate in Players:GetPlayers() do
		local combatant = CharacterService:GetCombatantByPlayer(candidate)
		if combatant ~= nil and CharacterService:GetRootPart(combatant.Id) ~= nil then
			if CharacterState.GetInfo(CharacterService:GetState(combatant.Id)).Alive then
				player = candidate
				playerId = combatant.Id
				break
			end
		end
	end
	local botId: number? = nil
	for _, combatant in CharacterService:GetCombatants() do
		if combatant.Player == nil and CharacterService:GetRootPart(combatant.Id) ~= nil then
			if CharacterState.GetInfo(CharacterService:GetState(combatant.Id)).Alive then
				botId = combatant.Id
				break
			end
		end
	end
	return player, playerId, botId
end

local function feetOf(id: number): Vector3
	local root = CharacterService:GetRootPart(id) :: BasePart
	return root.Position - Vector3.new(0, FEET, 0)
end

return function(t: TestKit.Context)
	if not CharacterService:IsStarted() then
		t.skip("admin movement live checks (run inside the game server VM, in a DEV round)", function() end)
		return
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	local player, playerId, botId = findCast()
	if (phase ~= "Playing" and phase ~= "FinalPhase") or player == nil or playerId == nil or botId == nil then
		t.skip("admin movement live checks (needs a Playing round with the Studio player deployed and a bot)", function() end)
		return
	end
	local me = player :: Player
	local meT = { Kind = "Player", Player = me, UserId = me.UserId, Name = me.Name }
	local myId = playerId :: number
	local bot = { Kind = "Bot", CombatantId = botId :: number, Name = "Bot" .. tostring(botId) }

	t.it("bring / freeze / to / tp / fly move the player and a bot without movement reports", function()
		local flags: { Flag } = {}
		local connection = MovementValidationService.Flagged:Connect(function(id: number, category: string, _severity: string, detail: string)
			if (id == myId or id == bot.CombatantId) and table.find(CATEGORIES, category) ~= nil then
				table.insert(flags, { Id = id, Category = category, Detail = detail })
			end
		end)
		local before: { [string]: number } = {}
		for _, category in CATEGORIES do
			before[category] = SecurityService:GetViolationCount(me, category)
		end
		-- AdminLocked is a quiet hold: a request in flight when the freeze lands is not reported.
		local serverOwnedBefore = SecurityService:GetViolationCount(me, "Character.ServerOwned")
		local start = (CharacterService:GetRootPart(myId) :: BasePart).CFrame
		local ctx = ctxFor(me)
		CharacterService:AddModifier(myId, CharacterState.Modifier.Invulnerable, 60)

		local ok, err = pcall(function()
			-- bring: the bot lands 2.5 studs behind the player.
			local spot = Actions.BesideOf(meT) :: CFrame
			local result = command("bring").Run(ctx, { bot })
			t.expect(result.Ok).toBe(true)
			t.expect((feetOf(bot.CombatantId) - spot.Position).Magnitude).toBeLessThan(1)

			-- freeze the bot where it stands (it would walk off).
			result = command("freeze").Run(ctx, { bot })
			t.expect(result.Ok).toBe(true)
			t.expect(CharacterService:GetState(bot.CombatantId)).toBe(Id.AdminLocked)
			local held = feetOf(bot.CombatantId)
			task.wait(1)
			t.expect((feetOf(bot.CombatantId) - held).Magnitude).toBeLessThan(0.5)

			-- to: the player goes next to the bot and stays there (no pull-back).
			local target = Actions.BesideOf(bot) :: CFrame
			result = command("to").Run(ctx, bot)
			t.expect(result.Ok).toBe(true)
			task.wait(1)
			t.expect((feetOf(myId) - target.Position).Magnitude).toBeLessThan(4)

			-- tp: the frozen bot goes next to the player.
			spot = Actions.BesideOf(meT) :: CFrame
			result = command("tp").Run(ctx, { bot }, { Kind = "Player", Player = me, UserId = me.UserId, Name = me.Name })
			t.expect(result.Ok).toBe(true)
			t.expect((feetOf(bot.CombatantId) - spot.Position).Magnitude).toBeLessThan(1)
			t.expect((command("unfreeze").Run(ctx, { bot })).Ok).toBe(true)

			-- freeze the player: anchored, AdminLocked, the attribute; unfreeze hands control back.
			result = command("freeze").Run(ctx, { meT })
			t.expect(result.Ok).toBe(true)
			t.expect(me:GetAttribute(Keys.PlayerAttributes.AdminFrozen)).toBe(true)
			t.expect(CharacterService:GetState(myId)).toBe(Id.AdminLocked)
			t.expect((CharacterService:GetRootPart(myId) :: BasePart).Anchored).toBe(true)
			task.wait(1)
			t.expect((command("unfreeze").Run(ctx, { meT })).Ok).toBe(true)
			t.expect(CharacterService:GetState(myId) ~= Id.AdminLocked).toBe(true)
			t.expect(me:GetAttribute(Keys.PlayerAttributes.AdminFrozen)).toBeNil()
			task.wait(1)

			-- fly: lifted 20 studs, the player hovers (no gravity) past the 1.5 s flight check...
			result = command("fly").Run(ctx, { meT })
			t.expect(result.Ok).toBe(true)
			t.expect(me:GetAttribute(Keys.PlayerAttributes.AdminFly)).toBe(true)
			t.expect(MovementValidationService:IsExempt(myId)).toBe(true)
			task.wait(0.5) -- the attribute reaches the client
			local lifted = (Actions.FeetOf(meT) :: CFrame) + Vector3.new(0, 20, 0)
			t.expect((Actions.Teleport(meT, lifted))).toBe(true)
			task.wait(2.5)
			t.expect(feetOf(myId).Y).toBeGreaterThan(lifted.Position.Y - 3)
			-- ...and lands once fly is off.
			result = command("fly").Run(ctx, { meT })
			t.expect(result.Ok).toBe(true)
			t.expect(me:GetAttribute(Keys.PlayerAttributes.AdminFly)).toBeNil()
			t.expect(MovementValidationService:IsExempt(myId)).toBe(false)
			task.wait(2.5)
			t.expect(feetOf(myId).Y).toBeLessThan(lifted.Position.Y - 10)
		end)

		-- Cleanup whatever happened: unfreeze, land, back to the start, vulnerable again.
		Actions.Unfreeze(bot)
		Actions.Unfreeze(meT)
		Actions.SetFly(meT, false)
		Actions.Teleport(meT, CFrame.new(start.Position - Vector3.new(0, FEET, 0)) * start.Rotation)
		CharacterService:RemoveModifier(myId, CharacterState.Modifier.Invulnerable)
		task.wait(0.5)
		connection:Disconnect()
		if not ok then
			error(err, 0)
		end

		for _, flag in flags do
			t.fail(string.format("combatant %d reported %s: %s", flag.Id, flag.Category, flag.Detail))
		end
		for _, category in CATEGORIES do
			t.expect(SecurityService:GetViolationCount(me, category)).toBe(before[category])
		end
		t.expect(SecurityService:GetViolationCount(me, "Character.ServerOwned")).toBe(serverOwnedBefore)
	end)
end

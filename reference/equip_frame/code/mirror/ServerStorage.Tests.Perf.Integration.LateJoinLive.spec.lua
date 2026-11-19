--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge) — Chat 25 late-join replay on the
	LIVE BombService / SpecialService / SuperJumpService: while a bomb flies, a Tidal Slam runs or a
	super jump charges, a client that sends ClientReady (simulated by firing
	CharacterService.ClientReady for the Studio player's combatant) is sent the events it missed;
	once the thing ended, nothing is replayed. Net.Server.Fire is intercepted during the simulated
	join (captured, not delivered: the real client already has these events).
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Perf/Integration" })
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bombs.Support.Live) :: any

type Captured = { Name: string, Payload: any }

return function(t: TestKit.Context)
	local S, why = Live.services()
	if S == nil then
		t.skip("late-join replay (" .. tostring(why) .. ")", function() end)
		return
	end
	local player = Players:GetPlayers()[1]
	if player == nil then
		t.skip("late-join replay (needs the Studio player)", function() end)
		return
	end
	local services = S :: any
	local SuperJumpService = (require :: any)(game:GetService("ServerScriptService").Server.Services.SuperJumpService)

	local function playerCombatant(): any
		local combatant = services.CharacterService:GetCombatantByPlayer(player)
		assert(combatant ~= nil, "the Studio player has no combatant")
		return combatant
	end

	-- Simulates the Studio client finishing its boot again and returns what the replays sent it.
	local function simulateJoin(): { Captured }
		local captured: { Captured } = {}
		local originalFire = Net.Server.Fire
		;(Net.Server :: any).Fire = function(name: string, target: Player, payload: any): boolean
			if target == player then
				table.insert(captured, { Name = name, Payload = payload })
				return true
			end
			return originalFire(name, target, payload)
		end
		local ok, problem = pcall(function()
			services.CharacterService.ClientReady:Fire(playerCombatant())
		end)
		;(Net.Server :: any).Fire = originalFire
		if not ok then
			error(problem, 0)
		end
		return captured
	end

	local function sentFor(captured: { Captured }, name: string, predicate: (any) -> boolean): { any }
		local list: { any } = {}
		for _, entry in captured do
			if entry.Name == name and predicate(entry.Payload) then
				table.insert(list, entry.Payload)
			end
		end
		return list
	end

	t.describe("bombs and specials", function()
		local session: any = nil
		t.beforeEach(function()
			session = Live.session(services)
			session.Begin()
		end)
		t.afterEach(function()
			if session ~= nil then
				session.Cleanup()
			end
		end)

		t.it("replays a bomb in flight (Thrown), then nothing once it exploded", function()
			local arena = Live.findArena(14)
			t.expect(arena).never.toBeNil()
			local thrower = session.SpawnBot("LateJoinThrower", 1, arena.Center, arena.Direction, ItemCatalog.DefaultLoadout)
			local ok, reason = services.BombService:SubmitThrow(thrower.Id, {
				Seq = services.BombService:GetThrowSequence(thrower.Id) + 1,
				SubWeaponId = ItemCatalog.DefaultLoadout.SubWeaponId,
				Origin = services.BombService:GetThrowOrigin(thrower.Id),
				Direction = (arena.Direction + Vector3.new(0, 0.5, 0)).Unit,
				ClientTime = Workspace:GetServerTimeNow(),
			})
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			local mine = function(payload: any): boolean
				return payload.OwnerId == thrower.Id
			end
			local replayed = sentFor(simulateJoin(), "BombEvent", mine)
			t.expect(#replayed).toBeGreaterThanOrEqual(1)
			t.expect(replayed[1].Kind).toBe("Thrown")
			t.expect(Live.waitFor(function(): boolean
				for _, bomb in services.BombService:GetActiveBombs() do
					if bomb.OwnerId == thrower.Id then
						return false
					end
				end
				return true
			end, 6)).toBe(true)
			t.expect(#sentFor(simulateJoin(), "BombEvent", mine)).toBe(0)
		end)

		t.it("replays a running Tidal Slam from its Activate, then nothing once it ended", function()
			local arena = Live.findArena(18)
			t.expect(arena).never.toBeNil()
			local slammer = session.SpawnBot("LateJoinSlammer", 1, arena.Center, arena.Direction, {
				WeaponId = "InkAK",
				SubWeaponId = "InkGrenade",
				SpecialId = "TidalSlam",
			})
			services.SpecialService:SetCharge(slammer.Id, 1)
			local ok, reason = services.SpecialService:SubmitUse(slammer.Id, {
				Seq = services.SpecialService:GetUseSequence(slammer.Id) + 1,
				SpecialId = "TidalSlam",
				ClientTime = Workspace:GetServerTimeNow(),
			})
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			local mine = function(payload: any): boolean
				return payload.CombatantId == slammer.Id
			end
			local replayed = sentFor(simulateJoin(), "SpecialEvent", mine)
			t.expect(#replayed).toBeGreaterThanOrEqual(1)
			t.expect(replayed[1].Phase).toBe("Activate")
			t.expect(Live.waitFor(function(): boolean
				return services.SpecialService:GetActive(slammer.Id) == nil
			end, 8)).toBe(true)
			t.expect(#sentFor(simulateJoin(), "SpecialEvent", mine)).toBe(0)
		end)
	end)

	t.describe("super jump", function()
		t.it("replays a charging super jump (Charge), then nothing once it landed", function()
			local id = playerCombatant().Id
			t.expect(Live.waitFor(function(): boolean
				local state = services.CharacterService:GetState(id)
				return CharacterState.GetInfo(state).CanSuperJump and services.CharacterService:GetRootPart(id) ~= nil
			end, 12)).toBe(true)
			local ok, reason = SuperJumpService:SubmitJump(id, { TargetKind = "Spawn" })
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			local mine = function(payload: any): boolean
				return payload.CombatantId == id
			end
			local replayed = sentFor(simulateJoin(), "SuperJumpEvent", mine)
			t.expect(#replayed).toBeGreaterThanOrEqual(1)
			t.expect(replayed[1].Phase).toBe("Charge")
			t.expect(Live.waitFor(function(): boolean
				return not SuperJumpService:IsJumping(id)
			end, 8)).toBe(true)
			t.expect(#sentFor(simulateJoin(), "SuperJumpEvent", mine)).toBe(0)
			task.wait(1) -- let the landing settle before the next spec moves the player
		end)
	end)
end

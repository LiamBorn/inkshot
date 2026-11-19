--!strict
-- Damage/RespawnGrace — (2026-10-11, user request: "it should auto respawn you when you didn't click respawn after the
-- timer reached 0 seconds and like i said after 5 seconds") RespawnModel on DamageFakes with the Adapter's AutoGrace:
-- the respawn delay ends at the READY time (record attribute RespawnReadyAt, GetReadyTime: the death screen's
-- countdown reaches 0 and RESPAWN NOW is allowed), and a PLAYER's automatic respawn (RespawnAt, GetRespawnTime) comes
-- PlayerConfig.Respawn.RespawnNow.AutoGrace seconds later. Bots respawn at the ready time. SpawnNow (RESPAWN NOW), a
-- hold, disabled respawns and a match reset clear both times; a hold's release and retries have no grace; a broken
-- AutoGrace means no grace. Adapter.autoGrace and the live Adapter's AutoGrace entry.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)
local RespawnService = ServerScriptService.Server.Services.RespawnService
local Adapter = require(RespawnService.Adapter)
local RespawnModel = require(RespawnService.RespawnModel)

local STATE = CharacterState.Id
local ATTR = Keys.CombatantAttributes
local RESPAWN = PlayerConfig.Respawn
local RULES = PlayerConfig.Respawn.RespawnNow
local GRACE = RULES.AutoGrace
local OFFSET = DamageFakes.SERVER_TIME_OFFSET

local PLAYER = 1
local BOT = 2

return function(t: TestKit.Context)
	local world: any
	local damage: any
	local signals: any
	local respawn: any
	local respawned: { any }

	-- A RespawnModel on the fake world whose AutoGrace is the live Adapter's rule (players: AutoGrace, bots: 0).
	local function build(autoGrace: ((id: number) -> number)?)
		respawned = {}
		local fired = Signal.new() :: any
		fired:Connect(function(combatant)
			table.insert(respawned, combatant)
		end)
		local env = world.RespawnEnv(signals.Eliminated)
		env.AutoGrace = autoGrace or function(id: number): number
			local combatant = world.GetCombatant(id)
			return Adapter.autoGrace(RULES, combatant ~= nil and combatant.Player ~= nil)
		end
		respawn = RespawnModel.new(env, { Respawned = fired })
		respawn:Connect()
	end

	local function kill(id: number)
		damage:Kill(id, "System")
	end

	local function advance(seconds: number)
		world.Advance(seconds)
		respawn:Step()
	end

	local function spawnCallsFor(id: number): number
		local count = 0
		for _, call in world.SpawnCalls do
			if call.Id == id then
				count += 1
			end
		end
		return count
	end

	local function attributes(id: number): (any, any)
		local record = world.Combatants[id].Record
		return record:GetAttribute(ATTR.RespawnReadyAt), record:GetAttribute(ATTR.RespawnAt)
	end

	t.beforeEach(function()
		world = DamageFakes.world()
		world.AddCombatant(PLAYER, { Team = 1 })
		world.AddCombatant(BOT, { Team = 2, Kind = "Bot" })
		damage, signals = DamageFakes.damage(world)
		build(nil)
	end)

	t.afterEach(function()
		respawn:Destroy()
		damage:Destroy()
	end)

	t.describe("the ready time and the grace", function()
		t.it("a splatted player: ready after the delay, respawned automatically AutoGrace s later", function()
			t.expect(GRACE).toBe(5)
			kill(PLAYER)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + RESPAWN.Time + GRACE)
			local ready, auto = attributes(PLAYER)
			t.expect(ready).toBe(OFFSET + RESPAWN.Time)
			t.expect(auto).toBe(OFFSET + RESPAWN.Time + GRACE)
			-- the countdown reaches 0: nothing happens on its own
			advance(RESPAWN.Time + 0.1)
			t.expect(spawnCallsFor(PLAYER)).toBe(0)
			t.expect(world.GetState(PLAYER)).toBe(STATE.Dead)
			advance(GRACE - 0.2)
			t.expect(spawnCallsFor(PLAYER)).toBe(0)
			-- the grace is over: the automatic respawn
			advance(0.2)
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
			t.expect(world.GetState(PLAYER)).toBe(STATE.KidAir)
			t.expect(#respawned).toBe(1)
			t.expect(respawn:GetReadyTime(PLAYER)).toBeNil()
			t.expect(respawn:GetRespawnTime(PLAYER)).toBeNil()
			local readyAfter, autoAfter = attributes(PLAYER)
			t.expect(readyAfter).toBeNil()
			t.expect(autoAfter).toBeNil()
		end)

		t.it("a bot respawns at the ready time: no grace (bots don't press RESPAWN NOW)", function()
			kill(BOT)
			t.expect(respawn:GetReadyTime(BOT)).toBe(OFFSET + RESPAWN.Time)
			t.expect(respawn:GetRespawnTime(BOT)).toBe(OFFSET + RESPAWN.Time)
			local ready, auto = attributes(BOT)
			t.expect(ready).toBe(auto)
			advance(RESPAWN.Time + 0.1)
			t.expect(spawnCallsFor(BOT)).toBe(1)
			t.expect(world.GetState(BOT)).toBe(STATE.KidAir)
		end)

		t.it("RESPAWN NOW during the grace (SpawnNow) spawns at once and clears both times", function()
			kill(PLAYER)
			advance(RESPAWN.Time + 1)
			t.expect(spawnCallsFor(PLAYER)).toBe(0)
			respawn:SpawnNow(PLAYER)
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
			t.expect(world.GetState(PLAYER)).toBe(STATE.KidAir)
			local ready, auto = attributes(PLAYER)
			t.expect(ready).toBeNil()
			t.expect(auto).toBeNil()
			advance(GRACE) -- the old automatic respawn's time passes: no second spawn
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
		end)

		t.it("SetDelay moves the ready time; the grace stays AutoGrace after it", function()
			respawn:SetDelay(2)
			kill(PLAYER)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + 2)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + 2 + GRACE)
		end)

		t.it("a lost character waits the delay and the grace too", function()
			world.LoseCharacter(PLAYER)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + RESPAWN.Time + GRACE)
			advance(RESPAWN.Time + GRACE + 0.1)
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
		end)

		t.it("RESPAWN NOW off: players respawn at the ready time too", function()
			t.expect(Adapter.autoGrace({ Enabled = false, AutoGrace = 5, MinRemaining = 0.3 }, true)).toBe(0)
			respawn:Destroy()
			build(function(_id: number): number
				return Adapter.autoGrace({ Enabled = false, AutoGrace = 5, MinRemaining = 0.3 }, true)
			end)
			kill(PLAYER)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(respawn:GetReadyTime(PLAYER))
		end)
	end)

	t.describe("phase changes, holds and retries", function()
		t.it("disabled respawns (the match ended) publish neither time; enabling brings both back", function()
			kill(PLAYER)
			respawn:SetEnabled(false)
			t.expect(respawn:GetReadyTime(PLAYER)).toBeNil()
			t.expect(respawn:GetRespawnTime(PLAYER)).toBeNil()
			local ready, auto = attributes(PLAYER)
			t.expect(ready).toBeNil()
			t.expect(auto).toBeNil()
			advance(RESPAWN.Time + GRACE + 1)
			t.expect(spawnCallsFor(PLAYER)).toBe(0) -- nothing spawns while disabled
			respawn:SetEnabled(true)
			local readyBack, autoBack = attributes(PLAYER)
			t.expect(readyBack).toBe(OFFSET + RESPAWN.Time)
			t.expect(autoBack).toBe(OFFSET + RESPAWN.Time + GRACE)
			respawn:Step() -- overdue: spawns at once
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
		end)

		t.it("a match reset's SpawnNow during the countdown clears both times", function()
			kill(PLAYER)
			advance(1)
			respawn:SpawnNow(PLAYER)
			t.expect(respawn:GetReadyTime(PLAYER)).toBeNil()
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
		end)

		t.it("a hold (QUIT MATCH) clears both; its release spawns at once, with no grace", function()
			kill(PLAYER)
			respawn:SetHeld(PLAYER, true)
			t.expect(respawn:GetReadyTime(PLAYER)).toBeNil()
			local ready, auto = attributes(PLAYER)
			t.expect(ready).toBeNil()
			t.expect(auto).toBeNil()
			advance(1)
			respawn:SetHeld(PLAYER, false)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + 1)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + 1)
			respawn:Step()
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
		end)

		t.it("a failed automatic respawn retries RetryDelay later with no grace", function()
			kill(PLAYER)
			world.SpawnMode = "Error"
			advance(RESPAWN.Time + GRACE + 0.05)
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
			local now = OFFSET + RESPAWN.Time + GRACE + 0.05
			t.expect(respawn:GetRespawnTime(PLAYER)).toBeCloseTo(now + RESPAWN.RetryDelay, 1e-6)
			t.expect(respawn:GetReadyTime(PLAYER)).toBeCloseTo(now + RESPAWN.RetryDelay, 1e-6)
			world.SpawnMode = "Sync"
			advance(RESPAWN.RetryDelay + 0.05)
			t.expect(spawnCallsFor(PLAYER)).toBe(2)
			t.expect(world.GetState(PLAYER)).toBe(STATE.KidAir)
		end)

		t.it("a broken AutoGrace (error, NaN, negative, infinite) means no grace", function()
			for _, grace in { "error", 0 / 0, -3, math.huge } :: { any } do
				respawn:Destroy()
				damage:Destroy()
				world = DamageFakes.world()
				world.AddCombatant(PLAYER, { Team = 1 })
				damage, signals = DamageFakes.damage(world)
				build(function(_id: number): number
					if grace == "error" then
						error("boom")
					end
					return grace
				end)
				kill(PLAYER)
				t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
				t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
			end
		end)

		t.it("an environment without AutoGrace (older fakes) has no grace", function()
			respawn:Destroy()
			respawn = (DamageFakes.respawn(world, signals.Eliminated))
			kill(PLAYER)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
		end)

		t.it("GetReadyTime checks its argument and knows nothing of unknown combatants", function()
			t.expect(respawn:GetReadyTime(99)).toBeNil()
			t.expect(respawn:GetReadyTime(PLAYER)).toBeNil() -- alive
			t.expect(pcall(function()
				respawn:GetReadyTime(1.5)
			end)).toBe(false)
		end)
	end)

	t.describe("Adapter", function()
		t.it("autoGrace: players get AutoGrace while RESPAWN NOW is on; bots and bad values get 0", function()
			t.expect(Adapter.autoGrace(RULES, true)).toBe(GRACE)
			t.expect(Adapter.autoGrace(RULES, false)).toBe(0)
			t.expect(Adapter.autoGrace(nil, true)).toBe(0)
			t.expect(Adapter.autoGrace({ Enabled = true, AutoGrace = 0 / 0 }, true)).toBe(0)
			t.expect(Adapter.autoGrace({ Enabled = true, AutoGrace = -1 }, true)).toBe(0)
			t.expect(Adapter.autoGrace({ Enabled = true, AutoGrace = math.huge }, true)).toBe(0)
			t.expect(Adapter.autoGrace({ Enabled = true }, true)).toBe(0)
			t.expect(Adapter.autoGrace({ Enabled = true, AutoGrace = 2 }, true)).toBe(2)
		end)

		t.it("the live environment's AutoGrace tells players from bots; tests may override it", function()
			local combatants: { [number]: any } = {
				[PLAYER] = { Id = PLAYER, Kind = "Player", Player = { UserId = 1001 } },
				[BOT] = { Id = BOT, Kind = "Bot", Player = nil },
			}
			local characters = {
				GetCombatant = function(_self: any, id: number): any
					return combatants[id]
				end,
				CombatantAdded = Signal.new(),
				CombatantRemoving = Signal.new(),
				CharacterSpawned = Signal.new(),
				StateChanged = Signal.new(),
			}
			local env = Adapter.live({
				CharacterService = characters,
				SpawnService = {},
				DamageService = { Eliminated = Signal.new() },
				ModeService = {},
			}, {})
			local autoGrace = env.AutoGrace :: (number) -> number
			t.expect(autoGrace(PLAYER)).toBe(GRACE)
			t.expect(autoGrace(BOT)).toBe(0)
			t.expect(autoGrace(99)).toBe(0)
			t.expect(Adapter.EntryNames.AutoGrace).toBe(true)
		end)
	end)
end

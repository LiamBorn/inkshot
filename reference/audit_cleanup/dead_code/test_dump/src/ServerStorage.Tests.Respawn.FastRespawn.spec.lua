--!strict
--[[
	Respawn/FastRespawn (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N12, §11 D7 A):
	Instant Respawn on RespawnModel (DamageFakes world) with the live Adapter's rules. A combatant with the admin power
	"FastRespawn" (AdminService.Powers, players and bots) is READY at once after a splat (RESPAWN NOW allowed,
	RespawnReadyAt = the splat's time; the death screen still shows) and respawns automatically
	Adapter.FAST_RESPAWN_AUTO (1.5) s later. Without the power nothing changes: the delay, then the AutoGrace.
	Powers is reset around every test.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Parent.Damage.Support.DamageFakes)
local Services = ServerScriptService.Server.Services
local Adapter = require(Services.RespawnService.Adapter)
local RespawnModel = require(Services.RespawnService.RespawnModel)
local RespawnNowRules = require(Services.MatchService.RespawnNowRules)
local Powers = require(Services.AdminService.Powers)

local STATE = CharacterState.Id
local ATTR = Keys.CombatantAttributes
local RESPAWN = PlayerConfig.Respawn
local RULES = PlayerConfig.Respawn.RespawnNow
local GRACE = RULES.AutoGrace
local OFFSET = DamageFakes.SERVER_TIME_OFFSET
local AUTO = Adapter.FAST_RESPAWN_AUTO

local PLAYER = 1
local BOT = 2

return function(t: TestKit.Context)
	local world: any
	local damage: any
	local signals: any
	local respawn: any

	-- A RespawnModel on the fake world with the live Adapter's AutoGrace and FastRespawn rules (or `fast`).
	local function build(fast: ((id: number) -> number?)?)
		local fired = Signal.new() :: any
		local env = world.RespawnEnv(signals.Eliminated)
		env.AutoGrace = function(id: number): number
			local combatant = world.GetCombatant(id)
			return Adapter.autoGrace(RULES, combatant ~= nil and combatant.Player ~= nil)
		end
		env.FastRespawn = fast or function(id: number): number?
			return Adapter.fastRespawn(Powers.Has(id, "FastRespawn"))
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

	-- RESPAWN NOW's server check for `id` right now (a live match phase).
	local function respawnNow(id: number): (boolean, string?)
		return RespawnNowRules.check({
			Config = RULES,
			Phase = "Playing",
			CombatantId = id,
			Benched = false,
			Held = false,
			Spawning = respawn:IsSpawning(id),
			RespawnAt = respawn:GetRespawnTime(id),
			ReadyAt = respawn:GetReadyTime(id),
			Now = world.ServerNow(),
		})
	end

	t.beforeEach(function()
		Powers._Reset()
		world = DamageFakes.world()
		world.AddCombatant(PLAYER, { Team = 1 })
		world.AddCombatant(BOT, { Team = 2, Kind = "Bot" })
		damage, signals = DamageFakes.damage(world)
		build(nil)
	end)

	t.afterEach(function()
		respawn:Destroy()
		damage:Destroy()
		Powers._Reset()
	end)

	t.describe("without the power nothing changes", function()
		t.it("a splatted player: ready after the delay, respawned AutoGrace s later; RESPAWN NOW too early before", function()
			kill(PLAYER)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + RESPAWN.Time + GRACE)
			local ready, auto = attributes(PLAYER)
			t.expect(ready).toBe(OFFSET + RESPAWN.Time)
			t.expect(auto).toBe(OFFSET + RESPAWN.Time + GRACE)
			local ok, reason = respawnNow(PLAYER)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("TooEarly")
			advance(AUTO + 0.1)
			t.expect(spawnCallsFor(PLAYER)).toBe(0)
			advance(RESPAWN.Time + GRACE - AUTO)
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
		end)

		t.it("a splatted bot respawns at the ready time, as before", function()
			kill(BOT)
			t.expect(respawn:GetReadyTime(BOT)).toBe(OFFSET + RESPAWN.Time)
			t.expect(respawn:GetRespawnTime(BOT)).toBe(OFFSET + RESPAWN.Time)
		end)

		t.it("another combatant's power changes nothing for this one", function()
			Powers.SetForCombatant(BOT, "FastRespawn", true)
			kill(PLAYER)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + RESPAWN.Time + GRACE)
		end)

		t.it("an environment without FastRespawn (older fakes) keeps the normal delay", function()
			respawn:Destroy()
			respawn = (DamageFakes.respawn(world, signals.Eliminated))
			Powers.SetForCombatant(PLAYER, "FastRespawn", true)
			kill(PLAYER)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
		end)
	end)

	t.describe("with the power", function()
		t.it("a player: ready at once (RESPAWN NOW allowed), the automatic respawn 1.5 s later", function()
			t.expect(AUTO).toBe(1.5)
			Powers.SetForCombatant(PLAYER, "FastRespawn", true)
			kill(PLAYER)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + AUTO)
			local ready, auto = attributes(PLAYER)
			t.expect(ready).toBe(OFFSET)
			t.expect(auto).toBe(OFFSET + AUTO)
			t.expect(world.GetState(PLAYER)).toBe(STATE.Dead) -- the death screen still shows
			local ok, reason = respawnNow(PLAYER)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			advance(AUTO - 0.1)
			t.expect(spawnCallsFor(PLAYER)).toBe(0)
			advance(0.2)
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
			t.expect(world.GetState(PLAYER)).toBe(STATE.KidAir)
		end)

		t.it("RESPAWN NOW right after the splat spawns at once", function()
			Powers.SetForCombatant(PLAYER, "FastRespawn", true)
			kill(PLAYER)
			advance(0.05)
			t.expect(respawnNow(PLAYER)).toBe(true)
			respawn:SpawnNow(PLAYER)
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
			advance(AUTO) -- the automatic respawn's time passes: no second spawn
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
		end)

		t.it("a bot: ready at once, respawned 1.5 s later", function()
			Powers.SetForCombatant(BOT, "FastRespawn", true)
			kill(BOT)
			t.expect(respawn:GetReadyTime(BOT)).toBe(OFFSET)
			t.expect(respawn:GetRespawnTime(BOT)).toBe(OFFSET + AUTO)
			advance(AUTO + 0.1)
			t.expect(spawnCallsFor(BOT)).toBe(1)
		end)

		t.it("a lost character comes back as fast", function()
			Powers.SetForCombatant(PLAYER, "FastRespawn", true)
			world.LoseCharacter(PLAYER)
			t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + AUTO)
		end)

		t.it("switched off again: the next splat waits the normal delay and grace", function()
			Powers.SetForCombatant(PLAYER, "FastRespawn", true)
			kill(PLAYER)
			advance(AUTO + 0.1)
			t.expect(spawnCallsFor(PLAYER)).toBe(1)
			Powers.SetForCombatant(PLAYER, "FastRespawn", false)
			advance(3) -- past the spawn protection
			local now = world.ServerNow()
			kill(PLAYER)
			t.expect(world.GetState(PLAYER)).toBe(STATE.Dead)
			t.expect(respawn:GetReadyTime(PLAYER)).toBeCloseTo(now + RESPAWN.Time, 1e-6)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBeCloseTo(now + RESPAWN.Time + GRACE, 1e-6)
		end)

		t.it("holds and disabled respawns still win over it", function()
			Powers.SetForCombatant(PLAYER, "FastRespawn", true)
			kill(PLAYER)
			respawn:SetHeld(PLAYER, true)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBeNil()
			advance(AUTO + 1)
			t.expect(spawnCallsFor(PLAYER)).toBe(0)
			respawn:SetHeld(PLAYER, false)
			respawn:SetEnabled(false)
			t.expect(respawn:GetRespawnTime(PLAYER)).toBeNil()
			advance(AUTO + 1)
			t.expect(spawnCallsFor(PLAYER)).toBe(0)
		end)

		t.it("a broken FastRespawn (error, NaN, negative, infinite) means the normal delay", function()
			for _, bad in { "error", 0 / 0, -1, math.huge } :: { any } do
				respawn:Destroy()
				damage:Destroy()
				world = DamageFakes.world()
				world.AddCombatant(PLAYER, { Team = 1 })
				damage, signals = DamageFakes.damage(world)
				build(function(_id: number): number?
					if bad == "error" then
						error("boom")
					end
					return bad
				end)
				kill(PLAYER)
				t.expect(respawn:GetReadyTime(PLAYER)).toBe(OFFSET + RESPAWN.Time)
				t.expect(respawn:GetRespawnTime(PLAYER)).toBe(OFFSET + RESPAWN.Time + GRACE)
			end
		end)
	end)

	t.describe("Adapter", function()
		t.it("fastRespawn: 1.5 with the power, nil without", function()
			t.expect(Adapter.fastRespawn(true)).toBe(1.5)
			t.expect(Adapter.fastRespawn(false)).toBeNil()
			t.expect(Adapter.EntryNames.FastRespawn).toBe(true)
		end)

		t.it("the live environment's FastRespawn reads Powers per combatant", function()
			local characters = {
				GetCombatant = function(_self: any, _id: number): any
					return nil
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
			local fast = env.FastRespawn :: (number) -> number?
			t.expect(fast(PLAYER)).toBeNil()
			Powers.SetForCombatant(PLAYER, "FastRespawn", true)
			t.expect(fast(PLAYER)).toBe(AUTO)
			t.expect(fast(BOT)).toBeNil()
			Powers.SetForCombatant(PLAYER, "FastRespawn", false)
			t.expect(fast(PLAYER)).toBeNil()
		end)
	end)
end

--!strict
-- Chat 25: WeaponService's ShotBatcher (Edit mode, recording transport, manual scheduler) — every
-- recipient gets exactly its shots, once, in order, decoded identical to the ShotFired payloads;
-- one flush per server step; chunking under the unreliable limit; legacy fallback; leavers skipped.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local ShotCodec = require(ReplicatedStorage.Shared.Weapons.ShotCodec)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ShotBatcher = require(ServerScriptService.Server.Services.WeaponService.ShotBatcher) :: any

type ShotFired = NetTypes.ShotFired
type Sent = { Name: string, Player: any, Players: { any }?, Payload: any }

local ALICE = { Name = "Alice", UserId = 1, Parent = true } :: any
local BOB = { Name = "Bob", UserId = 2, Parent = true } :: any
local CAROL = { Name = "Carol", UserId = 3, Parent = true } :: any

local function shot(shooterId: number, index: number, variant: string?): ShotFired
	return {
		ShooterId = shooterId,
		WeaponId = "InkAK",
		Origin = Vector3.new(index, 2, -index),
		Direction = Vector3.new(0, -0.25, 1).Unit,
		Seed = 1000 + index,
		ServerTime = 5000 + index / 60,
		Variant = variant,
	}
end

return function(t: TestKit.Context)
	local function harness(maxBytes: number?)
		local sent: { Sent } = {}
		local deferred: { () -> () } = {}
		local batcher = ShotBatcher.new({
			Fire = function(name: string, player: Player, payload: any): boolean
				table.insert(sent, { Name = name, Player = player, Payload = payload })
				return true
			end,
			FireList = function(name: string, players: { Player }, payload: any): boolean
				table.insert(sent, { Name = name, Player = nil, Players = players, Payload = payload })
				return true
			end,
			Defer = function(callback: () -> ())
				table.insert(deferred, callback)
			end,
			MaxBatchBytes = maxBytes,
		})
		local function runDeferred()
			local list = table.clone(deferred)
			table.clear(deferred)
			for _, callback in list do
				callback()
			end
		end
		local function received(player: any): { ShotFired }
			local shots: { ShotFired } = {}
			for _, entry in sent do
				if entry.Name == "ShotsFired" and entry.Player == player then
					for _, decoded in ShotCodec.Decode(entry.Payload.Data) do
						table.insert(shots, decoded)
					end
				end
			end
			return shots
		end
		return batcher, sent, deferred, runDeferred, received
	end

	local function same(a: ShotFired, b: ShotFired): boolean
		return a.ShooterId == b.ShooterId
			and a.WeaponId == b.WeaponId
			and a.Origin == b.Origin
			and a.Direction == b.Direction
			and a.Seed == b.Seed
			and a.ServerTime == b.ServerTime
			and a.Charge == b.Charge
			and a.Variant == b.Variant
	end

	t.describe("ShotBatcher", function()
		t.it("delivers each recipient exactly its shots, in order, in one flush per step", function()
			local batcher, sent, deferred, runDeferred, received = harness()
			local s1, s2, s3 = shot(7, 1), shot(8, 2, "L"), shot(9, 3)
			batcher:Queue({ ALICE, BOB }, s1)
			batcher:Queue({ BOB }, s2)
			batcher:Queue({ ALICE, BOB, CAROL }, s3)
			t.expect(#deferred).toBe(1) -- one flush scheduled for the whole step
			t.expect(#sent).toBe(0) -- nothing leaves before the flush
			runDeferred()
			local alice, bob, carol = received(ALICE), received(BOB), received(CAROL)
			t.expect(#alice).toBe(2)
			t.expect(same(alice[1], s1) and same(alice[2], s3)).toBe(true)
			t.expect(#bob).toBe(3)
			t.expect(same(bob[1], s1) and same(bob[2], s2) and same(bob[3], s3)).toBe(true)
			t.expect(#carol).toBe(1)
			t.expect(same(carol[1], s3)).toBe(true)
			t.expect(#sent).toBe(3) -- one ShotsFired per recipient
			local stats = batcher:GetStats()
			t.expect(stats.Shots).toBe(3)
			t.expect(stats.Messages).toBe(3)
			t.expect(stats.Records).toBe(6)
			-- the next step schedules a new flush
			batcher:Queue({ CAROL }, shot(9, 4))
			t.expect(#deferred).toBe(1)
			runDeferred()
			t.expect(#received(CAROL)).toBe(2)
		end)

		t.it("chunks a large step under the unreliable size limit, order preserved", function()
			local batcher, sent, _deferred, runDeferred, received = harness()
			local shots: { ShotFired } = {}
			for index = 1, 50 do
				local next = shot(3, index)
				table.insert(shots, next)
				batcher:Queue({ ALICE }, next)
			end
			runDeferred()
			t.expect(#sent).toBeGreaterThan(1)
			for _, entry in sent do
				t.expect(Net.EstimatePayloadBytes(entry.Payload)).toBeLessThanOrEqual(NetworkConfig.UnreliableMaxBytes)
			end
			local alice = received(ALICE)
			t.expect(#alice).toBe(50)
			local mismatches = 0
			for index, original in shots do
				if not same(alice[index], original) then
					mismatches += 1
				end
			end
			t.expect(mismatches).toBe(0)
		end)

		t.it("sends what the codec cannot encode as a legacy ShotFired, immediately", function()
			local batcher, sent, deferred = harness()
			local big = shot(70000, 1) -- CombatantId beyond u16
			t.expect(batcher:Queue({ ALICE, BOB }, big)).toBe(false)
			t.expect(#deferred).toBe(0)
			t.expect(#sent).toBe(1)
			t.expect(sent[1].Name).toBe("ShotFired")
			t.expect(sent[1].Payload).toBe(big)
			t.expect(#(sent[1].Players :: { any })).toBe(2)
			t.expect(batcher:GetStats().Fallbacks).toBe(1)
		end)

		t.it("switched off, flushes what is queued and sends every shot as a legacy ShotFired", function()
			local batcher, sent, _deferred, _runDeferred, received = harness()
			batcher:Queue({ ALICE }, shot(5, 1))
			batcher:SetEnabled(false)
			t.expect(batcher:IsEnabled()).toBe(false)
			t.expect(#received(ALICE)).toBe(1) -- flushed by the switch
			batcher:Queue({ ALICE }, shot(5, 2))
			t.expect(sent[#sent].Name).toBe("ShotFired")
			batcher:SetEnabled(true)
			t.expect(batcher:Queue({ ALICE }, shot(5, 3))).toBe(true)
		end)

		t.it("skips players who left before the flush and ignores empty recipient lists", function()
			local batcher, sent, deferred, runDeferred, received = harness()
			local leaver = { Name = "Leaver", UserId = 4, Parent = true } :: any
			t.expect(batcher:Queue({}, shot(1, 1))).toBe(true)
			t.expect(#deferred).toBe(0)
			batcher:Queue({ leaver, ALICE }, shot(1, 2))
			leaver.Parent = nil
			runDeferred()
			t.expect(#received(leaver)).toBe(0)
			t.expect(#received(ALICE)).toBe(1)
			t.expect(#sent).toBe(1)
		end)
	end)
end

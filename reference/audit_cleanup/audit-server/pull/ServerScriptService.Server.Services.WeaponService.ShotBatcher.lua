--!strict
--[[
	ShotBatcher — WeaponService's transport for cosmetic shots (Chat 25, Documentation/PERFORMANCE.md).

	Every accepted shot and charger telegraph is encoded ONCE (Shared/Weapons/ShotCodec, 40-49 bytes)
	and queued per recipient; the queues flush at the end of the current resumption (task.defer), so
	everything resolved in one server step (a bot loop, several requests handled together) reaches
	each client as one ShotsFired message, chunked under NetworkConfig.UnreliableMaxBytes. Per
	recipient the order is kept. A shot the codec cannot represent exactly (e.g. a CombatantId above
	65535) is sent as the legacy ShotFired table right away. No added latency: the flush runs in the
	same frame as the shot.

		local batcher = ShotBatcher.new()                -- Net.Server + task.defer
		batcher:Queue(recipients, payload)               -- true = batched, false = legacy ShotFired
		batcher:Flush()                                  -- normally scheduled; specs call it
		batcher:GetStats() -> { Shots, Fallbacks, Messages, Records }
		batcher:SetEnabled(false)                        -- every shot as a legacy ShotFired (A/B, kill switch)
	Owner: Chat 25 (inside WeaponService, Chat 07).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local ShotCodec = require(ReplicatedStorage.Shared.Weapons.ShotCodec)

local MESSAGE_SINGLE = "ShotFired"
local MESSAGE_BATCH = "ShotsFired"
-- { Data = buffer } adds ~14 estimated bytes around the buffer; keep a margin under the limit.
local MAX_BATCH_BYTES = NetworkConfig.UnreliableMaxBytes - 32

type FireFn = (name: string, player: Player, payload: any) -> boolean
type FireListFn = (name: string, players: { Player }, payload: any) -> boolean
type DeferFn = (callback: () -> ()) -> ()

export type Options = {
	Fire: FireFn?,
	FireList: FireListFn?,
	Defer: DeferFn?,
	MaxBatchBytes: number?,
}

export type Stats = {
	Shots: number, -- shots queued (each once, whatever the recipient count)
	Fallbacks: number, -- shots sent as legacy ShotFired
	Messages: number, -- ShotsFired messages sent (all recipients)
	Records: number, -- records sent (all recipients)
}

export type ShotBatcher = {
	Queue: (self: ShotBatcher, recipients: { Player }, payload: NetTypes.ShotFired) -> boolean,
	Flush: (self: ShotBatcher) -> (),
	SetEnabled: (self: ShotBatcher, enabled: boolean) -> (),
	IsEnabled: (self: ShotBatcher) -> boolean,
	GetStats: (self: ShotBatcher) -> Stats,
	ResetStats: (self: ShotBatcher) -> (),
}

local ShotBatcher = {}

function ShotBatcher.new(options: Options?): ShotBatcher
	local opts: Options = options or {}
	local fire: FireFn = opts.Fire or function(name: string, player: Player, payload: any): boolean
		return Net.Server.Fire(name, player, payload)
	end
	local fireList: FireListFn = opts.FireList or function(name: string, players: { Player }, payload: any): boolean
		return Net.Server.FireList(name, players, payload)
	end
	local defer: DeferFn = opts.Defer or function(callback: () -> ())
		task.defer(callback)
	end
	local maxBytes = opts.MaxBatchBytes or MAX_BATCH_BYTES

	local queues: { [Player]: { buffer } } = {}
	local order: { Player } = {}
	local scheduled = false
	local enabled = true
	local stats: Stats = { Shots = 0, Fallbacks = 0, Messages = 0, Records = 0 }

	local batcher = {} :: ShotBatcher

	function batcher.Flush(_self: ShotBatcher)
		scheduled = false
		if #order == 0 then
			return
		end
		local players = order
		order = {}
		for _, player in players do
			local queue = queues[player]
			queues[player] = nil
			-- a player who left has no replicator (the default transport skips them too)
			if queue ~= nil and (player :: any).Parent ~= nil then
				for _, chunk in ShotCodec.Chunk(queue, maxBytes) do
					fire(MESSAGE_BATCH, player, { Data = chunk })
					stats.Messages += 1
				end
				stats.Records += #queue
			end
		end
	end

	function batcher.Queue(self: ShotBatcher, recipients: { Player }, payload: NetTypes.ShotFired): boolean
		if #recipients == 0 then
			return true
		end
		if not enabled or not ShotCodec.CanEncode(payload) then
			stats.Fallbacks += 1
			fireList(MESSAGE_SINGLE, recipients, payload)
			return false
		end
		local record = ShotCodec.EncodeRecord(payload)
		for _, player in recipients do
			local queue = queues[player]
			if queue == nil then
				queue = {}
				queues[player] = queue
				table.insert(order, player)
			end
			table.insert(queue :: { buffer }, record)
		end
		stats.Shots += 1
		if not scheduled then
			scheduled = true
			defer(function()
				self:Flush()
			end)
		end
		return true
	end

	function batcher.SetEnabled(self: ShotBatcher, on: boolean)
		if type(on) ~= "boolean" then
			error("ShotBatcher:SetEnabled: enabled must be a boolean", 2)
		end
		if not on then
			self:Flush() -- nothing queued stays behind
		end
		enabled = on
	end

	function batcher.IsEnabled(_self: ShotBatcher): boolean
		return enabled
	end

	function batcher.GetStats(_self: ShotBatcher): Stats
		return table.clone(stats)
	end

	function batcher.ResetStats(_self: ShotBatcher)
		stats = { Shots = 0, Fallbacks = 0, Messages = 0, Records = 0 }
	end

	return batcher
end

return ShotBatcher

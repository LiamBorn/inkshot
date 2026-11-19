--!strict
--[[
	PaintService — the ONLY entry point for gameplay paint (CONTRACTS.md §6, PAINT_API.md §3, §5, §6).

	Paint(source, spec):
	  1. validates the spec (server code calling with bad data is a bug: it errors),
	  2. quantises it into a SplatRecord (PaintCodec) with the next Sequence of the paint session,
	  3. rasterises the RECORD through TurfGridService (never the raw spec),
	  4. queues the record for replication, credits turf points, fires Painted.
	A record that touches no registered surface consumes no sequence and is not replicated.
	(2026-10-11, base forcefields) before 2., a splat of another team is kept out of every base zone of the loaded map
	(Shared/Maps/BaseFields.clipSplat: its radius shrinks to the room left, or it is dropped). The clipped SPEC is
	quantised, so clients rasterise the same record (no grid divergence). BaseFieldConfig.Paint.Enabled.
	(2026-10-14, admin dashboard N9; reference/admin_dashboard/PLAN.md §5.2) Big Ink: before the base clip, a painter
	(source.CombatantId) with the admin BigInk power paints twice the radius (a Stripe's width too), capped at
	PaintConfig.MaxSplatRadius so the record still quantises. Without the power: one lookup, the same spec.

	Replication: every NetworkConfig.PaintBatchInterval (0.05 s) the queued records are encoded
	(PaintCodec) into reliable PaintSplatBatch messages, the last one carrying the grid hash.
	Session changes (reset, new map) broadcast PaintReset + a fresh PaintSnapshot. Clients that join
	or detect a gap/hash mismatch send RequestPaintSnapshot and receive PaintSnapshot.
	All network I/O goes through Shared/Paint/PaintTransport (Net; a fake transport in specs).

	Owner: Chat 04.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintTransport = require(ReplicatedStorage.Shared.Paint.PaintTransport)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local TurfGridService = require(script.Parent.TurfGridService)
local Powers = require(script.Parent.AdminService.Powers) -- (2026-10-14, admin dashboard N9) pure: requires only Players

type SplatSpec = PaintTypes.SplatSpec
type SplatRecord = PaintTypes.SplatRecord
type SplatResult = PaintTypes.SplatResult
type PaintSource = PaintTypes.PaintSource
type Signal<T...> = Core.Signal<T...>
type ServerTransport = PaintTransport.ServerTransport

export type PaintStats = {
	RecordsApplied: number, -- records that touched a surface this server session
	RecordsMissed: number, -- Paint calls that touched no surface
	CellsChanged: number,
	BatchesSent: number,
	RecordsSent: number,
	BytesSent: number, -- PaintSplatBatch Data bytes (payload tables add a small constant)
	LastBatchBytes: number,
	SnapshotsSent: number,
	SnapshotBytes: number,
	ApplyMicros: number, -- cumulative ApplyRecord time
}

local MESSAGES = PaintTransport.Messages
local SOURCE_KINDS = {
	Weapon = true,
	Trail = true,
	Roller = true,
	Bomb = true,
	Special = true,
	Environment = true,
	System = true,
}

local log = Log.new("PaintService")

local PaintService = {
	Name = "PaintService",
	Dependencies = { "TurfGridService", "CharacterService", "SecurityService" },

	Painted = Signal.new() :: Signal<PaintSource, SplatResult>,
}

local transport: ServerTransport = PaintTransport.InactiveServer()
local transportOverride: ServerTransport? = nil
local rng = Random.new()
local lastSequence = 0 -- last sequence assigned in the current session
local pending: { SplatRecord } = {}
local turfCells: { [number]: number } = {}
local accumulator = 0
local heartbeat: RBXScriptConnection? = nil
local sessionConnection: Core.Connection? = nil
local requestConnection: Core.Connection? = nil
local stats: PaintStats

local function resetStats()
	stats = {
		RecordsApplied = 0,
		RecordsMissed = 0,
		CellsChanged = 0,
		BatchesSent = 0,
		RecordsSent = 0,
		BytesSent = 0,
		LastBatchBytes = 0,
		SnapshotsSent = 0,
		SnapshotBytes = 0,
		ApplyMicros = 0,
	}
end
resetStats()

------------------------------------------------------------------------------------------------
-- Validation (server-side callers; a bad spec is a programming error)
------------------------------------------------------------------------------------------------

local function isFinite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function checkVector(value: any, label: string, allowNil: boolean)
	if value == nil and allowNil then
		return
	end
	if typeof(value) ~= "Vector3" then
		error(string.format("PaintService:Paint: %s must be a Vector3", label), 3)
	end
	local v = value :: Vector3
	if not (isFinite(v.X) and isFinite(v.Y) and isFinite(v.Z)) then
		error(string.format("PaintService:Paint: %s must be finite", label), 3)
	end
end

local function checkNumber(value: any, label: string, minimum: number, maximum: number, allowNil: boolean)
	if value == nil and allowNil then
		return
	end
	if type(value) ~= "number" or not isFinite(value) or value < minimum or value > maximum then
		error(string.format("PaintService:Paint: %s must be a number in [%g, %g]", label, minimum, maximum), 3)
	end
end

local function validate(source: any, spec: any)
	if type(source) ~= "table" then
		error("PaintService:Paint: source must be a PaintSource table", 3)
	end
	local owner = source.OwnerId
	if type(owner) ~= "number" or owner % 1 ~= 0 or owner < 0 or owner > PaintConfig.MaxOwnerId then
		error("PaintService:Paint: source.OwnerId must be an integer 0..255", 3)
	end
	if not SOURCE_KINDS[source.Kind] then
		error("PaintService:Paint: source.Kind must be a PaintSourceKind", 3)
	end
	if source.CombatantId ~= nil and type(source.CombatantId) ~= "number" then
		error("PaintService:Paint: source.CombatantId must be a number or nil", 3)
	end
	if type(spec) ~= "table" then
		error("PaintService:Paint: spec must be a SplatSpec table", 3)
	end
	checkVector(spec.Position, "spec.Position", false)
	local position = spec.Position :: Vector3
	local limit = NetworkConfig.MaxVectorMagnitude
	if math.abs(position.X) > limit or math.abs(position.Y) > limit or math.abs(position.Z) > limit then
		error("PaintService:Paint: spec.Position is out of range", 3)
	end
	checkNumber(spec.Radius, "spec.Radius", 0, PaintConfig.MaxSplatRadius, false)
	if spec.Radius <= 0 then
		error("PaintService:Paint: spec.Radius must be > 0", 3)
	end
	checkVector(spec.Normal, "spec.Normal", true)
	checkVector(spec.Direction, "spec.Direction", true)
	checkNumber(spec.Stretch, "spec.Stretch", 0, PaintConfig.MaxStretch, true)
	checkNumber(spec.Length, "spec.Length", 0, PaintConfig.MaxStripeLength, true)
	if spec.Shape ~= nil and spec.Shape ~= "Round" and spec.Shape ~= "Stripe" then
		error("PaintService:Paint: spec.Shape must be \"Round\" or \"Stripe\"", 3)
	end
end

------------------------------------------------------------------------------------------------
-- Replication
------------------------------------------------------------------------------------------------

local function snapshotPayload(): { Session: number, Sequence: number, Data: buffer }
	local data = TurfGridService:ExportSnapshot()
	stats.SnapshotsSent += 1
	stats.SnapshotBytes += buffer.len(data)
	return { Session = TurfGridService:GetSession(), Sequence = lastSequence, Data = data }
end

local function onSessionChanged(session: number, reason: string)
	-- Queued records belong to the old session; clients clear their grids on PaintReset.
	pending = {}
	lastSequence = 0
	transport.FireAll(MESSAGES.Reset, { Session = session, Reason = reason })
	transport.FireAll(MESSAGES.Snapshot, snapshotPayload())
end

local function onSnapshotRequest(player: Player, payload: any)
	if type(payload) ~= "table" then
		return -- Net already rejects non-table payloads and reports them
	end
	PaintService:SendSnapshot(player)
end

function PaintService:Init()
	-- (re-entrant so Edit-mode specs can re-initialise the module between tests)
	if sessionConnection ~= nil then
		sessionConnection:Disconnect()
	end
	if requestConnection ~= nil then
		requestConnection:Disconnect()
		requestConnection = nil
	end
	lastSequence = 0
	pending = {}
	turfCells = {}
	accumulator = 0
	resetStats()
	transport = transportOverride or PaintTransport.Server()
	if not transport.Available then
		log:Info("Net is not initialised in this VM: paint replication is disabled (server grid still authoritative)")
	end
	local setValidator = transport.SetValidator
	if setValidator ~= nil then
		setValidator(MESSAGES.RequestSnapshot, PaintTransport.RequestSnapshotValidator)
	end
	requestConnection = transport.On(MESSAGES.RequestSnapshot, onSnapshotRequest)
	sessionConnection = TurfGridService.SessionChanged:Connect(onSessionChanged)
end

function PaintService:Start()
	local interval = NetworkConfig.PaintBatchInterval
	if heartbeat ~= nil then
		heartbeat:Disconnect()
	end
	heartbeat = RunService.Heartbeat:Connect(PerfProbe.Wrap("PaintService", function(dt: number)
		accumulator += dt
		if accumulator >= interval then
			accumulator = math.min(accumulator - interval, interval)
			PaintService:Flush()
		end
	end))
end

function PaintService:Stop()
	if heartbeat ~= nil then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	PaintService:Flush()
end

--[[
	(2026-10-14, admin dashboard N9) Big Ink: `spec` at BIG_INK_SCALE x its radius when the painter has the admin BigInk
	power (a Stripe's Radius is its half width: the band widens; an explicit Length stays). Capped at
	PaintConfig.MaxSplatRadius (the codec stores Radius x 32 in 16 bits). A copy: the caller's spec is never changed.
]]
local BIG_INK_SCALE = 2
local function bigInk(source: PaintSource, spec: SplatSpec): SplatSpec
	local combatantId = source.CombatantId
	if combatantId == nil or not Powers.Has(combatantId, "BigInk") then
		return spec
	end
	local scaled = table.clone(spec)
	scaled.Radius = math.min(spec.Radius * BIG_INK_SCALE, PaintConfig.MaxSplatRadius)
	return scaled
end

--[[
	(2026-10-11, base forcefields) `spec` with the base zones of other teams out of its reach (BaseFields.clipSplat).
	The painter's team is its combatant's TeamId (no combatant, or free-for-all: untouched). nil = nothing is left.
]]
local function clipForFields(source: PaintSource, spec: SplatSpec): SplatSpec?
	local combatantId = source.CombatantId
	if not BaseFieldConfig.Paint.Enabled or combatantId == nil then
		return spec
	end
	local zones = BaseFields.Active().Zones
	if #zones == 0 then
		return spec
	end
	local ok, combatant = pcall(function(): any
		return (require(script.Parent.CharacterService) :: any):GetCombatant(combatantId)
	end)
	local team = if ok and type(combatant) == "table" and type(combatant.TeamId) == "number" then combatant.TeamId else 0
	return BaseFields.clipSplat(zones, team, spec :: any) :: any
end

------------------------------------------------------------------------------------------------
-- Public API (CONTRACTS.md §6)
------------------------------------------------------------------------------------------------

--[[
	Paints `spec` for `source`. Returns the SplatResult (Record = nil when no registered surface was
	in range). Credits CellsClaimed to source.CombatantId and fires Painted.
]]
function PaintService:Paint(source: PaintSource, spec: SplatSpec): SplatResult
	validate(source, spec)
	spec = bigInk(source, spec) -- (2026-10-14, admin dashboard N9) Big Ink, before the base clip (the fields still win)
	-- (2026-10-11, base forcefields) another team's ink never reaches into a base
	local clipped = clipForFields(source, spec)
	if clipped == nil then
		stats.RecordsMissed += 1
		return { Record = nil, CellsChanged = 0, CellsClaimed = 0, ScoreableCellsClaimed = 0, CellsTakenFrom = {} }
	end
	spec = clipped
	local sequence = lastSequence + 1
	local record = PaintCodec.QuantizeSpec(
		spec,
		source.OwnerId,
		rng:NextInteger(0, 65535),
		sequence,
		Workspace:GetServerTimeNow()
	)
	local started = os.clock()
	local result = TurfGridService:ApplyRecord(record)
	stats.ApplyMicros += (os.clock() - started) * 1e6
	if result.Record == nil then
		stats.RecordsMissed += 1
		return result
	end
	lastSequence = sequence
	table.insert(pending, record)
	stats.RecordsApplied += 1
	stats.CellsChanged += result.CellsChanged
	local combatantId = source.CombatantId
	if combatantId ~= nil and result.CellsClaimed > 0 then
		turfCells[combatantId] = (turfCells[combatantId] or 0) + result.CellsClaimed
	end
	PaintService.Painted:Fire(source, result)
	return result
end

-- Turf points this match: newly claimed cells on any face x PaintConfig.PointsPerCell.
function PaintService:GetTurfPoints(combatantId: number): number
	return (turfCells[combatantId] or 0) * PaintConfig.PointsPerCell
end

function PaintService:ResetMatchStats()
	turfCells = {}
end

-- Sends the full ownership snapshot of the current session to one player.
function PaintService:SendSnapshot(player: Player)
	transport.Fire(MESSAGES.Snapshot, player, snapshotPayload())
end

------------------------------------------------------------------------------------------------
-- Additive API
------------------------------------------------------------------------------------------------

-- Sends every queued record now (normally called by the 20 Hz heartbeat).
function PaintService:Flush()
	local queued = pending
	local total = #queued
	if total == 0 then
		return
	end
	pending = {}
	local session = TurfGridService:GetSession()
	local hash = TurfGridService:GetGridHash()
	local chunkSize = PaintConfig.MaxRecordsPerBatch
	local first = 1
	while first <= total do
		local last = math.min(total, first + chunkSize - 1)
		local chunk = table.move(queued, first, last, 1, table.create(last - first + 1))
		local data = PaintCodec.EncodeBatch(chunk, if last == total then hash else nil)
		transport.FireAll(MESSAGES.SplatBatch, {
			Session = session,
			FirstSequence = chunk[1].Sequence,
			Count = #chunk,
			Data = data,
		})
		stats.BatchesSent += 1
		stats.RecordsSent += #chunk
		stats.BytesSent += buffer.len(data)
		stats.LastBatchBytes = buffer.len(data)
		first = last + 1
	end
end

-- True once Start has connected the 20 Hz flush loop (diagnostics).
function PaintService:IsRunning(): boolean
	return heartbeat ~= nil
end

-- Whether replication has a live network transport (false when Net is not initialised, e.g. Edit mode).
function PaintService:IsReplicating(): boolean
	return transport.Available
end

-- Records applied but not flushed yet.
function PaintService:GetPendingCount(): number
	return #pending
end

-- Last sequence of the current paint session.
function PaintService:GetLastSequence(): number
	return lastSequence
end

function PaintService:GetStats(): PaintStats
	return table.clone(stats)
end

function PaintService:ResetStats()
	resetStats()
end

--[[
	Tests / tools: replace the network transport (outgoing messages switch immediately; incoming
	handlers are registered on the transport active during Init) and seed the splat RNG.
	`nil` restores the real transport.
]]
function PaintService:_SetTransport(fake: ServerTransport?)
	transportOverride = fake
	transport = fake or PaintTransport.Server()
end

function PaintService:_SetRandomSeed(seed: number)
	rng = Random.new(seed)
end

return PaintService

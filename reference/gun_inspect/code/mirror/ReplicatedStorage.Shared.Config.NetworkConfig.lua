--!strict
--[[
	NetworkConfig — transport budgets and validation bounds shared by client and server.
	Per-message rate limits live with each message in Networking/Remotes.
	Owner: Chat 00 (values), Chat 01 (Net implementation), Chat 25 (tuning).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

return Immutable.deepFreeze({
	-- The remotes folder name is Keys.Instances.RemotesFolder.

	-- UnreliableRemoteEvent payloads above ~1000 bytes are dropped by Roblox; stay well below.
	UnreliableMaxBytes = 900,

	-- Batching cadences (seconds).
	PaintBatchInterval = 0.05, -- confirmed SplatRecords, reliable
	AimSnapshotInterval = 0.05, -- 20 Hz, unreliable
	InkAttributeInterval = 0.1, -- replicated ink attribute refresh (quantised)
	DiagnosticsInterval = 30, -- ReportClientDiagnostics cadence (Chat 25; the remote allows one per 5 s)

	-- Chat 25: a CharacterDriver running on a live server (bots) skips constraint writes smaller than
	-- these (every property write on a server rig replicates to every client; measured: 8 bots wrote
	-- AlignOrientation.CFrame 540 times/s, ~9.5 KB/s per client). Client drivers write every step.
	ServerDriverWrites = {
		LineVelocity = 0.1, -- studs/s change of the grounded hold's vertical velocity
		Yaw = math.rad(1), -- radians change of the facing target
	},

	-- Request validation bounds (server).
	MaxClientTimeSkew = 1.0, -- |ClientTime - server now| beyond this is rejected (seconds)
	MaxLagCompensation = 0.3, -- rewind window for hit validation (seconds)
	MaxMuzzleOffset = 6.32, -- studs from the chest a claimed muzzle may be (INKWAVE 1.58 m)
	MaxVectorMagnitude = 100000, -- any |Vector3| above this is malformed
	MaxStringLength = 64, -- ids and enum strings
	MaxSequenceJump = 1000, -- Seq may not jump further than this per request

	-- Paint wire quantisation (see PAINT_API.md §Replication).
	PaintPositionStep = 1 / 64, -- studs
	PaintRadiusStep = 1 / 32, -- studs
	PaintDirectionStep = 1 / 127, -- unit-vector component step
})

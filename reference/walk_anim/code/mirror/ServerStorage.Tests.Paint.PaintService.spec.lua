--!strict
-- PaintService + TurfGridService (Edit mode, fake transport): quantise -> apply -> batch, turf points,
-- sessions, snapshots, validation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
local PaintService = (require :: any)(Services:WaitForChild("PaintService"))

type SplatRecord = PaintTypes.SplatRecord
type Message = { Name: string, Player: any, Payload: any }

return function(t: TestKit.Context)
	local model: Model
	local sent: { Message }
	local handlers: { [string]: (any, any) -> () }

	local function messages(name: string): { Message }
		local out = {}
		for _, message in sent do
			if message.Name == name then
				table.insert(out, message)
			end
		end
		return out
	end

	t.beforeEach(function()
		sent = {}
		handlers = {}
		PaintService:_SetTransport({
			Available = true,
			On = function(name: string, handler)
				handlers[name] = handler
			end,
			Fire = function(name: string, player: any, payload: any)
				table.insert(sent, { Name = name, Player = player, Payload = payload })
			end,
			FireAll = function(name: string, payload: any)
				table.insert(sent, { Name = name, Player = nil, Payload = payload })
			end,
		})
		TurfGridService:Init()
		PaintService:Init()
		PaintService:_SetRandomSeed(99)
		model = PaintFixtures.coverageMap()
		TurfGridService:RegisterMap(model)
	end)
	t.afterEach(function()
		PaintService:_SetTransport(nil)
		model:Destroy()
	end)

	t.it("registers the map in a new session and broadcasts PaintReset + a snapshot", function()
		t.expect(TurfGridService:GetSession()).toBe(1)
		t.expect(#TurfGridService:GetSurfaces()).toBe(3)
		local resets = messages("PaintReset")
		t.expect(#resets).toBe(1)
		t.expect(resets[1].Payload.Session).toBe(1)
		t.expect(resets[1].Payload.Reason).toBe("MapRegistered")
		local snapshots = messages("PaintSnapshot")
		t.expect(#snapshots).toBe(1)
		t.expect(snapshots[1].Payload.Sequence).toBe(0)
		t.expect(sent[1].Name).toBe("PaintReset") -- reset first, then the snapshot
	end)

	t.it("quantises, applies, credits and fires Painted", function()
		local painted: { any } = {}
		local connection = PaintService.Painted:Connect(function(source: any, result: any)
			table.insert(painted, { Source = source, Result = result })
		end)
		local result = PaintService:Paint(
			{ OwnerId = 1, CombatantId = 7, Kind = "Weapon" },
			{ Position = Vector3.new(0.004, 0.2, 0.004), Radius = 12 }
		)
		connection:Disconnect()
		local record = result.Record :: SplatRecord
		t.expect(record).never.toBeNil()
		t.expect(record.Sequence).toBe(1)
		t.expect(record.Position).toBe(Vector3.new(0, 0.203125, 0)) -- 1/64 stud grid
		t.expect(result.CellsClaimed).toBe(150)
		t.expect(PaintService:GetTurfPoints(7)).toBe(150 * PaintConfig.PointsPerCell)
		t.expect(#painted).toBe(1)
		t.expect(painted[1].Source.CombatantId).toBe(7)
		t.expect(TurfGridService:GetCoverage().ByOwner[1]).toBe(96)
		-- second paint gets the next sequence; a miss consumes none and credits nothing
		local miss = PaintService:Paint({ OwnerId = 2, CombatantId = 8, Kind = "Weapon" }, { Position = Vector3.new(0, 80, 0), Radius = 2 })
		t.expect(miss.Record).toBeNil()
		local second = PaintService:Paint({ OwnerId = 2, CombatantId = 8, Kind = "Bomb" }, { Position = Vector3.new(0, 0.2, 0), Radius = 2 })
		t.expect((second.Record :: SplatRecord).Sequence).toBe(2)
		t.expect(PaintService:GetTurfPoints(8)).toBe(second.CellsClaimed / 16)
		t.expect(PaintService:GetLastSequence()).toBe(2)
		PaintService:ResetMatchStats()
		t.expect(PaintService:GetTurfPoints(7)).toBe(0)
	end)

	t.it("flushes records as decodable 20 Hz batches carrying the grid hash", function()
		local applied: { SplatRecord } = {}
		local rng = Random.new(4401)
		for _ = 1, 30 do
			local spec = PaintFixtures.randomSpec(rng, TurfGridService:GetGrid())
			local result = PaintService:Paint({ OwnerId = rng:NextInteger(1, 3), Kind = "Weapon" }, spec)
			if result.Record ~= nil then
				table.insert(applied, result.Record)
			end
		end
		t.expect(#applied).toBeGreaterThan(10)
		t.expect(PaintService:GetPendingCount()).toBe(#applied)
		sent = {}
		PaintService:Flush()
		t.expect(PaintService:GetPendingCount()).toBe(0)
		local batches = messages("PaintSplatBatch")
		t.expect(#batches).toBe(1)
		local payload = batches[1].Payload
		t.expect(payload.Session).toBe(1)
		t.expect(payload.FirstSequence).toBe(1)
		t.expect(payload.Count).toBe(#applied)
		local decoded, hash = PaintCodec.DecodeBatch(payload.Data, payload.FirstSequence, payload.Count)
		t.expect(hash).toBe(TurfGridService:GetGridHash())
		for index, record in decoded :: { SplatRecord } do
			t.expect(record.Sequence).toBe(applied[index].Sequence)
			t.expect(record.Position).toBe(applied[index].Position)
			t.expect(record.Radius).toBe(applied[index].Radius)
			t.expect(record.Seed).toBe(applied[index].Seed)
			t.expect(record.OwnerId).toBe(applied[index].OwnerId)
		end
		local stats = PaintService:GetStats()
		t.expect(stats.BatchesSent).toBe(1)
		t.expect(stats.RecordsSent).toBe(#applied)
		t.expect(stats.BytesSent).toBe(buffer.len(payload.Data))
		-- nothing queued: nothing sent
		sent = {}
		PaintService:Flush()
		t.expect(#sent).toBe(0)
	end)

	t.it("splits large flushes and puts the hash only on the last batch", function()
		for n = 1, 300 do
			local i, j = (n - 1) % 10, ((n - 1) // 10) % 10
			local center = TurfGridService:GetGrid():GetCellCenter(1, i, j, 0.1)
			PaintService:Paint({ OwnerId = 1 + n % 2, Kind = "Trail" }, { Position = center, Radius = 0.6 })
		end
		sent = {}
		PaintService:Flush()
		local batches = messages("PaintSplatBatch")
		t.expect(#batches).toBe(2)
		t.expect(batches[1].Payload.Count).toBe(PaintConfig.MaxRecordsPerBatch)
		t.expect(batches[2].Payload.FirstSequence).toBe(PaintConfig.MaxRecordsPerBatch + 1)
		t.expect(batches[2].Payload.Count).toBe(300 - PaintConfig.MaxRecordsPerBatch)
		local _, firstHash = PaintCodec.DecodeBatch(batches[1].Payload.Data, 1, batches[1].Payload.Count)
		local _, lastHash = PaintCodec.DecodeBatch(batches[2].Payload.Data, batches[2].Payload.FirstSequence, batches[2].Payload.Count)
		t.expect(firstHash).toBeNil()
		t.expect(lastHash).toBe(TurfGridService:GetGridHash())
	end)

	t.it("starts a new session on ResetPaint: reset + snapshot, sequences restart, queue dropped", function()
		PaintService:Paint({ OwnerId = 1, Kind = "Weapon" }, { Position = Vector3.new(0, 0.2, 0), Radius = 3 })
		t.expect(PaintService:GetPendingCount()).toBe(1)
		sent = {}
		TurfGridService:ResetPaint()
		t.expect(TurfGridService:GetSession()).toBe(2)
		t.expect(PaintService:GetPendingCount()).toBe(0)
		t.expect(#messages("PaintReset")).toBe(1)
		t.expect(messages("PaintReset")[1].Payload.Reason).toBe("Reset")
		t.expect(#messages("PaintSnapshot")).toBe(1)
		t.expect(TurfGridService:GetCoverage().ByOwner).toEqual({ [0] = 116 })
		local result = PaintService:Paint({ OwnerId = 2, Kind = "Weapon" }, { Position = Vector3.new(0, 0.2, 0), Radius = 3 })
		t.expect((result.Record :: SplatRecord).Sequence).toBe(1)
		PaintService:Flush()
		t.expect(messages("PaintSplatBatch")[1].Payload.Session).toBe(2)
	end)

	t.it("answers RequestPaintSnapshot with the current session and sequence", function()
		PaintService:Paint({ OwnerId = 1, Kind = "Weapon" }, { Position = Vector3.new(0, 0.2, 0), Radius = 3 })
		PaintService:Paint({ OwnerId = 2, Kind = "Weapon" }, { Position = Vector3.new(1, 0.2, 1), Radius = 3 })
		sent = {}
		local player = { Name = "FakePlayer" }
		handlers.RequestPaintSnapshot(player, {})
		local snapshots = messages("PaintSnapshot")
		t.expect(#snapshots).toBe(1)
		t.expect(snapshots[1].Player).toBe(player)
		t.expect(snapshots[1].Payload.Session).toBe(1)
		t.expect(snapshots[1].Payload.Sequence).toBe(2)
		local header = PaintCodec.ReadSnapshotHeader(snapshots[1].Payload.Data) :: any
		t.expect(header.GridHash).toBe(TurfGridService:GetGridHash())
		-- malformed request payloads are ignored
		sent = {}
		handlers.RequestPaintSnapshot(player, "nope")
		t.expect(#sent).toBe(0)
	end)

	t.it("rejects invalid sources and specs with clear errors", function()
		local good = { OwnerId = 1, Kind = "Weapon" }
		local spec = { Position = Vector3.zero, Radius = 2 }
		t.expect(function()
			PaintService:Paint({ OwnerId = 256, Kind = "Weapon" }, spec)
		end).toThrow("OwnerId")
		t.expect(function()
			PaintService:Paint({ OwnerId = 1, Kind = "Laser" }, spec)
		end).toThrow("Kind")
		t.expect(function()
			PaintService:Paint(good, { Position = Vector3.zero, Radius = 0 })
		end).toThrow("Radius")
		t.expect(function()
			PaintService:Paint(good, { Position = Vector3.new(0 / 0, 0, 0), Radius = 2 })
		end).toThrow("Position")
		t.expect(function()
			PaintService:Paint(good, { Position = Vector3.zero, Radius = 2, Shape = "Square" } :: any)
		end).toThrow("Shape")
		t.expect(function()
			PaintService:Paint(good, { Position = Vector3.zero, Radius = 2, Stretch = -1 })
		end).toThrow("Stretch")
		t.expect(function()
			PaintService:Paint(good, { Position = Vector3.zero, Radius = 1000 })
		end).toThrow("Radius")
		t.expect(PaintService:GetLastSequence()).toBe(0)
	end)

	t.it("clears surfaces into an empty session", function()
		sent = {}
		TurfGridService:ClearSurfaces()
		t.expect(#TurfGridService:GetSurfaces()).toBe(0)
		t.expect(TurfGridService:GetSession()).toBe(2)
		t.expect(messages("PaintReset")[1].Payload.Reason).toBe("SurfacesCleared")
		local result = PaintService:Paint({ OwnerId = 1, Kind = "System" }, { Position = Vector3.zero, Radius = 5 })
		t.expect(result.Record).toBeNil()
		t.expect(TurfGridService:GetCoverage().TotalScoreableCells).toBe(0)
	end)
end

--!strict
--[[
	Audit/Gameplay/R5Shared (audit 2026-11-13, Round 5; reference/audit_cleanup/audit-gameplay/CHANGES.md "Round 5"):
	the shared clean-ups keep their answers.
	shared#21: the title-id limit, the paint message check and the key table are built on first use (same results).
	shared#27: the paint guards: bad snapshot arguments are refused without throwing; a snapshot whose hash does not
	match puts the owners back; NaN face coordinates clamp to the first cell; a non-finite splat position is refused.
	shared#35: Destroy wakes a pending Wait (no values); a runner thread someone cancelled is replaced.
	shared#42: MapPictures, BalanceConfig, AdminDashboardConfig, QuestCatalog, RecoilConfig and ViewFeelConfig are
	frozen all the way down.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.Parent.Parent.Paint.PaintFixtures) :: any
local RequestSchemas = require(Shared.Networking.RequestSchemas) :: any
local KeyBinds = require(Shared.Input.KeyBinds) :: any
local PaintTransport = require(Shared.Paint.PaintTransport) :: any
local PaintCodec = require(Shared.Paint.PaintCodec) :: any
local SurfaceMapping = require(Shared.Paint.SurfaceMapping) :: any
local TurfGrid = require(Shared.Paint.TurfGrid) :: any
local Signal = require(Shared.Utilities.Signal) :: any
local TitleConfig = require(Shared.Config.TitleConfig) :: any

-- The first table on `value` (or under it) that is not frozen, as a path; nil when everything is.
local function unfrozen(value: any, path: string, seen: { [any]: boolean }): string?
	if type(value) ~= "table" or seen[value] then
		return nil
	end
	seen[value] = true
	if not table.isfrozen(value) then
		return path
	end
	for key, child in value do
		local found = unfrozen(child, path .. "." .. tostring(key), seen)
		if found ~= nil then
			return found
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("shared#21: work moved from require time to the first call", function()
		t.it("RequestEquipTitle takes '' and the longest title id, and refuses one character more", function()
			local longest = ""
			for _, entry in TitleConfig.List do
				if #entry.Id > #longest then
					longest = entry.Id
				end
			end
			local validate = RequestSchemas.Validators.RequestEquipTitle
			t.expect((validate({ TitleId = "" }))).toBe(true)
			t.expect((validate({ TitleId = longest }))).toBe(true)
			t.expect((validate({ TitleId = longest .. "x" }))).toBe(false)
			t.expect((validate({}))).toBe(false)
			t.expect((validate({ TitleId = longest, Slot = 1 }))).toBe(false)
		end)

		t.it("PaintTransport keeps its message names and its live transports still start", function()
			t.expect(PaintTransport.Messages.Snapshot).toBe("PaintSnapshot")
			t.expect(PaintTransport.Messages.RequestSnapshot).toBe("RequestPaintSnapshot")
			local client = PaintTransport.Client() -- Edit mode: Net is not running, so it is the inactive one
			t.expect(client.Available).toBe(false)
		end)

		t.it("KeyBinds knows the same keys", function()
			t.expect(KeyBinds.IsKeyName("Space")).toBe(true)
			t.expect(KeyBinds.IsKeyName("Q")).toBe(true)
			t.expect(KeyBinds.IsKeyName("MouseButton2")).toBe(true)
			t.expect(KeyBinds.IsKeyName("ButtonA")).toBe(false)
			t.expect(KeyBinds.IsKeyName("Unknown")).toBe(false)
			t.expect(KeyBinds.InputOf("Q")).toBe(Enum.KeyCode.Q)
		end)
	end)

	t.describe("shared#27: paint guards", function()
		t.it("DecodeSnapshotOwners refuses bad arguments without throwing", function()
			local data = buffer.create(17)
			local none, problem = PaintCodec.DecodeSnapshotOwners("x" :: any, 4)
			t.expect(none).toBeNil()
			t.expect(problem).toBe("snapshot is not a buffer")
			for _, bad in { -1, 1.5, 0 / 0, 2 ^ 27, "4" :: any } do
				local owners, why = PaintCodec.DecodeSnapshotOwners(data, bad)
				t.expect(owners).toBeNil()
				t.expect(why).toBe("cell count out of range")
			end
		end)

		t.it("a snapshot whose grid hash does not match leaves the owners as they were", function()
			local model = PaintFixtures.coverageMap()
			local server, client = TurfGrid.new(), TurfGrid.new()
			server:RegisterMap(model)
			client:RegisterMap(model)
			local rng = Random.new(5151)
			for n = 1, 60 do
				server:ApplyRecord(PaintFixtures.randomRecord(rng, server, 5, n))
			end
			for n = 1, 20 do
				client:ApplyRecord(PaintFixtures.randomRecord(rng, client, 3, n))
			end
			local before = buffer.tostring(client:GetOwnersBuffer())
			local hashBefore = client:GetHash()
			local data = PaintCodec.EncodeSnapshot(server)
			buffer.writeu32(data, 13, (buffer.readu32(data, 13) + 1) % 4294967296) -- the header's GridHash
			local ok, problem = PaintCodec.ApplySnapshot(client, data)
			t.expect(ok).toBe(false)
			t.expect(problem).toBe("grid hash mismatch after load")
			t.expect(buffer.tostring(client:GetOwnersBuffer())).toBe(before)
			t.expect(client:GetHash()).toBe(hashBefore)
			model:Destroy()
		end)

		t.it("FaceToCell clamps NaN to the first cell and keeps its other clamps", function()
			local def = { InvCellU = 1, InvCellV = 1, CellsU = 4, CellsV = 3 }
			local i, j = SurfaceMapping.FaceToCell(def :: any, 0 / 0, 0 / 0)
			t.expect(i).toBe(0)
			t.expect(j).toBe(0)
			local i2, j2 = SurfaceMapping.FaceToCell(def :: any, 2.5, 99)
			t.expect(i2).toBe(2)
			t.expect(j2).toBe(2)
			local i3, j3 = SurfaceMapping.FaceToCell(def :: any, -5, 1.2)
			t.expect(i3).toBe(0)
			t.expect(j3).toBe(1)
		end)

		t.it("ApplyRecord refuses a position that is not finite", function()
			local model = PaintFixtures.coverageMap()
			local grid = TurfGrid.new()
			grid:RegisterMap(model)
			local record = table.clone(PaintFixtures.randomRecord(Random.new(7), grid, 2, 1))
			record.Position = Vector3.new(0 / 0, 0, 0)
			t.expect(function()
				grid:ApplyRecord(record)
			end).toThrow("finite Vector3")
			record.Position = Vector3.new(math.huge, 0, 0)
			t.expect(function()
				grid:ApplyRecord(record)
			end).toThrow("finite Vector3")
			model:Destroy()
		end)
	end)

	t.describe("shared#35: Signal", function()
		t.it("Destroy wakes a pending Wait with no values", function()
			local signal = Signal.new()
			local woke = false
			local count = -1
			task.spawn(function()
				local results = table.pack(signal:Wait())
				count = results.n
				woke = true
			end)
			t.expect(woke).toBe(false)
			signal:Destroy()
			t.expect(woke).toBe(true)
			t.expect(count).toBe(0)
		end)

		t.it("replaces a runner thread someone cancelled", function()
			local signal = Signal.new()
			local runner: thread? = nil
			local calls = 0
			signal:Connect(function()
				calls += 1
				runner = coroutine.running()
			end)
			signal:Fire()
			t.expect(calls).toBe(1)
			-- the handler's thread is the shared runner, back in the pool: cancel it the way a Maid could
			task.cancel(runner :: thread)
			signal:Fire()
			t.expect(calls).toBe(2)
			signal:Destroy()
		end)
	end)

	t.describe("shared#42: configs frozen all the way down", function()
		t.it("MapPictures, BalanceConfig, AdminDashboardConfig, QuestCatalog, RecoilConfig, ViewFeelConfig", function()
			for _, name in { "MapPictures", "BalanceConfig", "AdminDashboardConfig", "QuestCatalog", "RecoilConfig", "ViewFeelConfig" } do
				local module = require((Shared.Config :: any)[name]) :: any
				t.expect(unfrozen(module, name, {})).toBeNil()
			end
		end)
	end)
end

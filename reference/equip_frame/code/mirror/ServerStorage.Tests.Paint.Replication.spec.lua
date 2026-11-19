--!strict
--[[
	Replication in one VM: the real PaintService/TurfGridService on one side, client Replicas (the
	PaintController state machine) with their own TurfGrids on the other, joined by a fake transport
	that carries the real PaintCodec buffers. Proves that replicas stay bit-identical to the server
	(hash + owner bytes) through hundreds of random splats, late joins, resets, a lost batch, a
	diverged replica and a map layout that arrives late.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
local PaintService = (require :: any)(Services:WaitForChild("PaintService"))
local Replica = (require :: any)(
	StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client"):WaitForChild("Controllers"):WaitForChild(
		"PaintController"
	):WaitForChild("Replica")
)

type TurfGrid = TurfGrid.TurfGrid
type Message = { Name: string, Payload: any }
type Client = {
	Key: {},
	Grid: TurfGrid,
	Replica: any,
	Inbox: { Message },
	Drop: ((Message) -> boolean)?,
	Requests: { string },
	Warnings: { string },
	Applied: number,
}

local function testArena(): Instance?
	local maps = ServerStorage:FindFirstChild("Maps")
	return maps and maps:FindFirstChild("TestArena")
end

return function(t: TestKit.Context)
	local clients: { Client }
	local handlers: { [string]: (any, any) -> () }
	local clock: number
	local fixture: Model

	local function transport()
		return {
			Available = true,
			On = function(name: string, handler)
				handlers[name] = handler
			end,
			Fire = function(name: string, player: any, payload: any)
				for _, client in clients do
					if client.Key == player then
						table.insert(client.Inbox, { Name = name, Payload = payload })
					end
				end
			end,
			FireAll = function(name: string, payload: any)
				for _, client in clients do
					table.insert(client.Inbox, { Name = name, Payload = payload })
				end
			end,
		}
	end

	local function newClient(layoutRoot: () -> Instance?): Client
		local client: Client = {
			Key = {},
			Grid = TurfGrid.new(),
			Replica = nil,
			Inbox = {},
			Drop = nil,
			Requests = {},
			Warnings = {},
			Applied = 0,
		}
		client.Replica = Replica.new(client.Grid, {
			RequestSnapshot = function(reason: string)
				table.insert(client.Requests, reason)
				handlers.RequestPaintSnapshot(client.Key, {})
			end,
			RegisterLayout = function()
				local root = layoutRoot()
				if root ~= nil then
					client.Grid:RegisterMap(root)
				else
					client.Grid:Clear()
				end
			end,
			OnRecordApplied = function()
				client.Applied += 1
			end,
			OnReset = function() end,
			OnSnapshotApplied = function() end,
			Warn = function(message: string)
				table.insert(client.Warnings, message)
			end,
			Now = function()
				return clock
			end,
		})
		table.insert(clients, client)
		return client
	end

	local function deliver(client: Client)
		while #client.Inbox > 0 do
			local message = table.remove(client.Inbox, 1) :: Message
			local drop = client.Drop
			if drop ~= nil and drop(message) then
				continue
			end
			if message.Name == "PaintSplatBatch" then
				client.Replica:HandleBatch(message.Payload)
			elseif message.Name == "PaintSnapshot" then
				client.Replica:HandleSnapshot(message.Payload)
			elseif message.Name == "PaintReset" then
				client.Replica:HandleReset(message.Payload)
			end
		end
	end

	local function deliverAll()
		for _, client in clients do
			deliver(client)
		end
	end

	local function expectInSync(client: Client, label: string)
		if client.Grid:GetHash() ~= TurfGridService:GetGridHash() then
			t.fail(string.format("%s: replica hash %08x ~= server %08x", label, client.Grid:GetHash(), TurfGridService:GetGridHash()))
		end
		local server = TurfGridService:GetGrid()
		if buffer.tostring(client.Grid:GetOwnersBuffer()) ~= buffer.tostring(server:GetOwnersBuffer()) then
			t.fail(label .. ": owner bytes differ")
		end
	end

	local function paint(rng: Random, count: number)
		for _ = 1, count do
			local spec = PaintFixtures.randomSpec(rng, TurfGridService:GetGrid())
			PaintService:Paint({ OwnerId = rng:NextInteger(1, 4), Kind = "Weapon" }, spec)
		end
	end

	t.beforeEach(function()
		clients = {}
		handlers = {}
		clock = 0
		fixture = PaintFixtures.coverageMap()
		PaintService:_SetTransport(transport())
		TurfGridService:Init()
		PaintService:Init()
		PaintService:_SetRandomSeed(5)
	end)
	t.afterEach(function()
		PaintService:_SetTransport(nil)
		fixture:Destroy()
	end)

	t.it("keeps replicas bit-identical through hundreds of splats, a late join and a reset", function()
		local root: Instance = testArena() or fixture
		local a = newClient(function()
			return root
		end)
		a.Replica:Start() -- joins before the server has a map: it follows the server with an empty grid
		deliverAll()
		t.expect(a.Replica:IsReady()).toBe(true)
		t.expect(a.Grid:GetSurfaceCount()).toBe(0)
		TurfGridService:RegisterMap(root)
		deliverAll()
		t.expect(a.Replica:IsReady()).toBe(true)
		expectInSync(a, "after map registration")

		local rng = Random.new(4501)
		local b: Client? = nil
		local batchesChecked = 0
		for step = 1, 60 do
			paint(rng, 7)
			if step == 20 then
				-- late joiner: asks for a snapshot while records are still queued on the server
				local joiner = newClient(function()
					return root
				end)
				joiner.Replica:Start()
				b = joiner
			end
			if step == 40 then
				TurfGridService:ResetPaint()
			end
			PaintService:Flush()
			deliverAll()
			expectInSync(a, "client A step " .. step)
			if b ~= nil then
				expectInSync(b, "client B step " .. step)
			end
			batchesChecked += 1
		end
		t.expect(batchesChecked).toBe(60)
		local statsA = a.Replica:GetStats()
		t.expect(statsA.HashMismatches).toBe(0)
		t.expect(statsA.Gaps).toBe(0)
		t.expect(statsA.HashChecks).toBeGreaterThan(40)
		t.expect(statsA.RecordsApplied).toBeGreaterThan(200)
		local statsB = (b :: Client).Replica:GetStats()
		t.expect(statsB.HashMismatches).toBe(0)
		t.expect(statsB.SnapshotsApplied).toBe(2) -- join + post-reset
		-- a replica that drops everything re-joins through a snapshot of the painted grid
		a.Replica:Resync()
		t.expect(a.Replica:IsReady()).toBe(false)
		deliverAll()
		t.expect(a.Replica:IsReady()).toBe(true)
		expectInSync(a, "after resync")
		print(
			string.format(
				"[Replication] %d records applied on the server, replica A applied %d, B %d; server hash %08x",
				PaintService:GetStats().RecordsApplied,
				statsA.RecordsApplied,
				statsB.RecordsApplied,
				TurfGridService:GetGridHash()
			)
		)
	end)

	t.it("resyncs after a lost batch (gap) and after a diverged replica (hash mismatch)", function()
		local a = newClient(function()
			return fixture
		end)
		TurfGridService:RegisterMap(fixture)
		a.Replica:Start()
		deliverAll()
		t.expect(a.Replica:IsReady()).toBe(true)
		local rng = Random.new(4502)
		paint(rng, 10)
		PaintService:Flush()
		deliverAll()
		expectInSync(a, "baseline")

		-- lose exactly one batch
		local dropped = false
		a.Drop = function(message: Message): boolean
			if not dropped and message.Name == "PaintSplatBatch" then
				dropped = true
				return true
			end
			return false
		end
		paint(rng, 10)
		PaintService:Flush()
		deliverAll()
		t.expect(dropped).toBe(true)
		paint(rng, 10)
		PaintService:Flush()
		deliverAll() -- gap detected -> snapshot requested -> applied
		local stats = a.Replica:GetStats()
		t.expect(stats.Gaps).toBe(1)
		t.expect(table.find(a.Requests, "sequence gap")).never.toBeNil()
		expectInSync(a, "after gap")

		-- a replica that diverged (e.g. a platform rounding difference): extra local change
		a.Grid:ApplyRecord(PaintCodec.QuantizeSpec({ Position = Vector3.new(0, 0.2, 0), Radius = 4 }, 9, 1, 1, 0))
		paint(rng, 10)
		PaintService:Flush()
		clock += 10 -- past the request retry window
		deliverAll()
		stats = a.Replica:GetStats()
		t.expect(stats.HashMismatches).toBe(1)
		t.expect(table.find(a.Requests, "hash mismatch")).never.toBeNil()
		expectInSync(a, "after mismatch")
		paint(rng, 10)
		PaintService:Flush()
		deliverAll()
		expectInSync(a, "steady")
	end)

	t.it("queues batches that arrive before the join snapshot and skips what the snapshot contains", function()
		TurfGridService:RegisterMap(fixture)
		local rng = Random.new(4503)
		local c = newClient(function()
			return fixture
		end)
		-- c is connected (receives broadcasts) but has not asked for a snapshot yet
		table.clear(c.Inbox)
		paint(rng, 12)
		PaintService:Flush()
		paint(rng, 5) -- still queued on the server when the snapshot is taken
		c.Replica:Start()
		PaintService:Flush()
		deliverAll()
		t.expect(c.Replica:IsReady()).toBe(true)
		expectInSync(c, "late join")
		t.expect(c.Replica:GetLastSequence()).toBe(PaintService:GetLastSequence())
	end)

	t.it("waits for a matching map layout before applying a snapshot", function()
		local clientCopy = fixture:Clone()
		local ramp = clientCopy:FindFirstChild("Ramp") :: BasePart
		ramp.Parent = nil -- the client has not received this part yet
		TurfGridService:RegisterMap(fixture)
		local c = newClient(function()
			return clientCopy
		end)
		c.Replica:Start()
		deliverAll()
		t.expect(c.Replica:IsReady()).toBe(false)
		t.expect(c.Replica:HasPendingSnapshot()).toBe(true)
		t.expect(c.Grid:GetLayoutHash()).never.toBe(TurfGridService:GetLayoutHash())
		ramp.Parent = clientCopy
		c.Replica:LayoutChanged()
		t.expect(c.Replica:IsReady()).toBe(true)
		t.expect(c.Grid:GetLayoutHash()).toBe(TurfGridService:GetLayoutHash())
		local rng = Random.new(4504)
		paint(rng, 20)
		PaintService:Flush()
		deliverAll()
		expectInSync(c, "after late layout")
		clientCopy:Destroy()
	end)
end

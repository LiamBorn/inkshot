--!strict
--[[
	Paint/FillOwners (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14, the `fillink`
	command): TurfGridService:FillOwners(ownerId) on PaintFixtures.coverageMap (Edit mode, PaintService on a fake
	transport, like Paint/PaintService). Every registered cell becomes the owner's (void cells stay neutral), coverage
	and the grid hash follow, and a new paint session ("Filled") sends PaintReset + a snapshot a client replica loads
	to the same grid. Without the call nothing changes; bad owners raise; no map: 0 and no session.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
local PaintService = (require :: any)(Services:WaitForChild("PaintService"))

type Message = { Name: string, Player: any, Payload: any }

return function(t: TestKit.Context)
	local model: Model
	local sent: { Message }

	local function messages(name: string): { Message }
		local out = {}
		for _, message in sent do
			if message.Name == name then
				table.insert(out, message)
			end
		end
		return out
	end

	-- Cells that are not void (the ones a fill can own).
	local function paintable(grid: any): number
		local count = 0
		for _, def in PaintFixtures.defs(grid) do
			for j = 0, def.CellsV - 1 do
				for i = 0, def.CellsU - 1 do
					local _, _, void = grid:GetCellState(def.Id, i, j)
					if not void then
						count += 1
					end
				end
			end
		end
		return count
	end

	t.beforeEach(function()
		sent = {}
		PaintService:_SetTransport({
			Available = true,
			On = function(_name: string, _handler) end,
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
		table.clear(sent)
	end)

	t.afterEach(function()
		TurfGridService:ClearSurfaces()
		PaintService:_SetTransport(nil)
		model:Destroy()
	end)

	t.it("without a fill nothing changes: all neutral, no new session", function()
		local grid = TurfGridService:GetGrid()
		t.expect(TurfGridService:GetSession()).toBe(1)
		t.expect(PaintFixtures.countOwned(grid, 1)).toBe(0)
		local coverage = TurfGridService:GetCoverage()
		t.expect(coverage.ByOwner[0]).toBe(coverage.TotalScoreableCells)
		t.expect(#sent).toBe(0)
	end)

	t.it("paints every non-void cell the team's; coverage, hash and version follow", function()
		local grid = TurfGridService:GetGrid()
		local total = paintable(grid)
		local version = TurfGridService:GetVersion()
		local changed = TurfGridService:FillOwners(1)
		t.expect(changed).toBe(total)
		t.expect(PaintFixtures.countOwned(grid, 1)).toBe(total)
		local coverage = TurfGridService:GetCoverage()
		t.expect(coverage.ByOwner[1]).toBe(coverage.TotalScoreableCells)
		t.expect(coverage.ByOwner[0]).toBe(0)
		t.expect(TurfGridService:GetGridHash()).toBe(grid:ComputeHash())
		t.expect(TurfGridService:GetVersion()).toBeGreaterThan(version)
	end)

	t.it("over existing paint: the other team's cells change hands; a second fill changes nothing", function()
		PaintService:Paint({ OwnerId = 2, CombatantId = 7, Kind = "Weapon" }, { Position = Vector3.new(0, 0.2, 0), Radius = 6 })
		local grid = TurfGridService:GetGrid()
		local total = paintable(grid)
		local painted = PaintFixtures.countOwned(grid, 2)
		t.expect(painted).toBeGreaterThan(0)
		t.expect(TurfGridService:FillOwners(2)).toBe(total - painted)
		t.expect(PaintFixtures.countOwned(grid, 2)).toBe(total)
		t.expect(TurfGridService:FillOwners(2)).toBe(0)
		t.expect(TurfGridService:FillOwners(1)).toBe(total)
		t.expect(TurfGridService:FillOwners(0)).toBe(total) -- 0 = neutral again
		t.expect(TurfGridService:GetCoverage().ByOwner[1] or 0).toBe(0)
	end)

	t.it("starts a new session (\"Filled\"): PaintReset + a snapshot a replica loads to the same grid", function()
		local session = TurfGridService:GetSession()
		TurfGridService:FillOwners(2)
		t.expect(TurfGridService:GetSession()).toBe(session + 1)
		local resets = messages("PaintReset")
		t.expect(#resets).toBe(1)
		t.expect(resets[1].Payload.Reason).toBe("Filled")
		local snapshots = messages("PaintSnapshot")
		t.expect(#snapshots).toBe(1)
		t.expect(sent[1].Name).toBe("PaintReset")
		local replica = TurfGrid.new()
		replica:RegisterMap(model)
		local ok, problem = PaintCodec.ApplySnapshot(replica, snapshots[1].Payload.Data)
		t.expect(problem).toBeNil()
		t.expect(ok).toBe(true)
		t.expect(replica:GetHash()).toBe(TurfGridService:GetGridHash())
		t.expect(replica:GetCoverage().ByOwner[2]).toBe(replica:GetCoverage().TotalScoreableCells)
	end)

	t.it("raises for a bad owner and does nothing without a map", function()
		for _, bad in { -1, 1.5, PaintConfig.MaxOwnerId + 1, 0 / 0, "1" } :: { any } do
			t.expect(function()
				TurfGridService:FillOwners(bad)
			end).toThrow("FillOwners")
		end
		TurfGridService:ClearSurfaces()
		table.clear(sent)
		local session = TurfGridService:GetSession()
		t.expect(TurfGridService:FillOwners(1)).toBe(0)
		t.expect(TurfGridService:GetSession()).toBe(session)
		t.expect(#sent).toBe(0)
	end)
end

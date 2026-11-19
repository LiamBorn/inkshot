--!strict
--[[
	Paint/BigInk (2026-10-14, admin dashboard N9; reference/admin_dashboard/build/agents/weapons/CHANGES.md): the admin
	BigInk power in PaintService:Paint. A painter (source.CombatantId) with the power paints twice the radius (a Stripe's
	width; an explicit Length stays), capped at PaintConfig.MaxSplatRadius so the record still quantises; the caller's
	spec table is never changed. Without the power, for another painter, a source without a CombatantId, and after the
	power is turned off, the record is exactly the one asked for. Same setup as Paint/PaintService (fake transport, the
	coverage fixture, seeded splat RNG); combatant ids far above real ones, forgotten after each test.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
local PaintService = (require :: any)(Services:WaitForChild("PaintService"))
local Powers = (require :: any)(Services:WaitForChild("AdminService"):WaitForChild("Powers"))

type SplatRecord = PaintTypes.SplatRecord

local PAINTER = 906101
local OTHER = 906102
local CENTRE = Vector3.new(0, 0.2, 0)

return function(t: TestKit.Context)
	local model: Model? = nil

	local function paint(combatantId: number?, spec: { [string]: any }): any
		return PaintService:Paint({ OwnerId = 1, CombatantId = combatantId, Kind = "Weapon" }, spec :: any)
	end

	t.beforeEach(function()
		PaintService:_SetTransport({
			Available = true,
			On = function(_name: string, _handler) end,
			Fire = function(_name: string, _player: any, _payload: any) end,
			FireAll = function(_name: string, _payload: any) end,
		})
		TurfGridService:Init()
		PaintService:Init()
		PaintService:_SetRandomSeed(99)
		model = PaintFixtures.coverageMap()
		TurfGridService:RegisterMap(model)
	end)

	t.afterEach(function()
		Powers.ForgetCombatant(PAINTER)
		Powers.ForgetCombatant(OTHER)
		PaintService:_SetTransport(nil)
		if model ~= nil then
			model:Destroy()
			model = nil
		end
	end)

	t.it("without the power the record is the radius asked for", function()
		t.expect(Powers.Has(PAINTER, "BigInk")).toBe(false)
		local result = paint(PAINTER, { Position = CENTRE, Radius = 2 })
		local record = result.Record :: SplatRecord
		t.expect(record).never.toBeNil()
		t.expect(record.Radius).toBe(2)
	end)

	t.it("with BigInk the splat is twice the radius: the same cells as a plain splat of that size", function()
		local plain = paint(OTHER, { Position = CENTRE, Radius = 4 })
		local plainCells = plain.CellsClaimed
		-- a fresh session and the same seed for the big one
		TurfGridService:Init()
		PaintService:Init()
		PaintService:_SetRandomSeed(99)
		TurfGridService:RegisterMap(model)
		Powers.SetForCombatant(PAINTER, "BigInk", true)
		local spec = { Position = CENTRE, Radius = 2 }
		local big = paint(PAINTER, spec)
		local record = big.Record :: SplatRecord
		t.expect(record.Radius).toBe(4)
		t.expect(big.CellsClaimed).toBe(plainCells)
		t.expect(big.CellsClaimed).toBeGreaterThan(0)
		t.expect(spec.Radius).toBe(2) -- the caller's spec is untouched
	end)

	t.it("is capped at MaxSplatRadius so the codec still holds it", function()
		Powers.SetForCombatant(PAINTER, "BigInk", true)
		local result = paint(PAINTER, { Position = CENTRE, Radius = 40 })
		local record = result.Record :: SplatRecord
		t.expect(record.Radius).toBe(PaintConfig.MaxSplatRadius)
	end)

	t.it("widens a Stripe and keeps its Length", function()
		Powers.SetForCombatant(PAINTER, "BigInk", true)
		local result = paint(PAINTER, {
			Position = CENTRE,
			Radius = 1.5,
			Shape = "Stripe",
			Direction = Vector3.new(1, 0, 0),
			Normal = Vector3.yAxis,
			Length = 3,
		})
		local record = result.Record :: SplatRecord
		t.expect(record.Shape).toBe("Stripe")
		t.expect(record.Radius).toBe(3)
		t.expect(record.Length).toBe(3)
	end)

	t.it("only the flagged painter: another painter and a source without a combatant are unchanged", function()
		Powers.SetForCombatant(PAINTER, "BigInk", true)
		t.expect((paint(OTHER, { Position = CENTRE, Radius = 2 }).Record :: SplatRecord).Radius).toBe(2)
		t.expect((paint(nil, { Position = CENTRE, Radius = 2 }).Record :: SplatRecord).Radius).toBe(2)
		t.expect((paint(PAINTER, { Position = CENTRE, Radius = 2 }).Record :: SplatRecord).Radius).toBe(4)
	end)

	t.it("turned off, the radius is back to normal", function()
		Powers.SetForCombatant(PAINTER, "BigInk", true)
		t.expect((paint(PAINTER, { Position = CENTRE, Radius = 2 }).Record :: SplatRecord).Radius).toBe(4)
		Powers.SetForCombatant(PAINTER, "BigInk", false)
		t.expect((paint(PAINTER, { Position = CENTRE, Radius = 2 }).Record :: SplatRecord).Radius).toBe(2)
	end)

	t.it("other powers leave the radius alone", function()
		Powers.SetForCombatant(PAINTER, "InfInk", true)
		Powers.SetForCombatant(PAINTER, "Explosive", true)
		t.expect((paint(PAINTER, { Position = CENTRE, Radius = 2 }).Record :: SplatRecord).Radius).toBe(2)
	end)
end

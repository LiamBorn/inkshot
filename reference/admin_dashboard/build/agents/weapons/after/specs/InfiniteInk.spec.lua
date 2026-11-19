--!strict
--[[
	Character/InfiniteInk (2026-10-14, admin dashboard N1; reference/admin_dashboard/build/agents/weapons/CHANGES.md):
	the admin InfInk power on the ink tank. CombatantStore's InfiniteInk option, which CharacterService fills with
	CharacterService:HasInfiniteInk (= AdminService.Powers.Has(id, "InfInk")): with the power TryConsumeInk succeeds and
	takes nothing, a drain (negative AddInk, the magazines' top-up) does nothing while a refill still adds, and Tick fills
	a low tank at once. Without the power, for another combatant, after the power is turned off, and on a store built
	without the option, every rule is unchanged. Fresh stores with a fake clock; bot ids far above real CombatantIds
	(Powers is keyed by id) and every power set here is forgotten after each test.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local CombatantStore = (require :: any)(Services.CharacterService.CombatantStore)
local Powers = (require :: any)(Services.AdminService.Powers)

local INK = PlayerConfig.Ink
local FIRST_ID = 905000

return function(t: TestKit.Context)
	local now = { Value = 100 }
	local store: any = nil
	local folder: Folder? = nil
	local used: { number } = {}

	local function newStore(withOption: boolean): any
		local records = Instance.new("Folder")
		folder = records
		local created: any = CombatantStore.new({
			RecordsFolder = records,
			Clock = function(): number
				return now.Value
			end,
			ServerClock = function(): number
				return 5000
			end,
			InfiniteInk = if withOption
				then function(id: number): boolean
					return Powers.Has(id, "InfInk")
				end
				else nil,
		})
		created._nextId = FIRST_ID + math.random(0, 9000) -- far from real ids (Powers is keyed by CombatantId)
		return created
	end

	local function bot(name: string): number
		local id = store:RegisterBot(name).Id
		table.insert(used, id)
		return id
	end

	local function setPower(id: number, on: boolean)
		Powers.SetForCombatant(id, "InfInk", on)
	end

	t.beforeEach(function()
		now.Value = 100
		store = newStore(true)
	end)

	t.afterEach(function()
		for _, id in used do
			Powers.ForgetCombatant(id)
		end
		table.clear(used)
		if folder ~= nil then
			folder:Destroy()
			folder = nil
		end
		store = nil
	end)

	t.describe("without the power (nothing changes)", function()
		t.it("spends, refuses and drains exactly as before", function()
			local id = bot("PlainInk")
			t.expect(Powers.Has(id, "InfInk")).toBe(false)
			t.expect(store:TryConsumeInk(id, 70)).toBe(true)
			t.expect(store:GetInk(id)).toBeCloseTo(INK.Max - 70, 1e-9)
			t.expect(store:TryConsumeInk(id, INK.Max)).toBe(false)
			store:AddInk(id, -10)
			t.expect(store:GetInk(id)).toBeCloseTo(INK.Max - 80, 1e-9)
			store:AddInk(id, 5)
			t.expect(store:GetInk(id)).toBeCloseTo(INK.Max - 75, 1e-9)
			-- a bot without a character (state None) gets no refill from Tick
			store:Tick(1 / 60)
			t.expect(store:GetInk(id)).toBeCloseTo(INK.Max - 75, 1e-9)
		end)

		t.it("still rejects bad amounts", function()
			local id = bot("BadAmounts")
			setPower(id, true)
			t.expect(function()
				store:TryConsumeInk(id, -1)
			end).toThrow("amount must be a finite number")
			t.expect(function()
				store:AddInk(id, 0 / 0)
			end).toThrow("amount must be a finite number")
		end)
	end)

	t.describe("with InfInk", function()
		t.it("spends succeed and take nothing, even more than the tank holds", function()
			local id = bot("InfInk")
			setPower(id, true)
			t.expect(store:TryConsumeInk(id, 70)).toBe(true)
			t.expect(store:GetInk(id)).toBe(INK.Max)
			t.expect(store:TryConsumeInk(id, INK.Max * 5)).toBe(true)
			t.expect(store:GetInk(id)).toBe(INK.Max)
		end)

		t.it("drains do nothing while refills still add", function()
			local id = bot("Drains")
			store:TryConsumeInk(id, 60) -- 40 left, spent before the power
			setPower(id, true)
			store:AddInk(id, -30)
			t.expect(store:GetInk(id)).toBeCloseTo(INK.Max - 60, 1e-9)
			store:AddInk(id, 10)
			t.expect(store:GetInk(id)).toBeCloseTo(INK.Max - 50, 1e-9)
		end)

		t.it("Tick fills a low tank at once and publishes it", function()
			local id = bot("Refill")
			store:TryConsumeInk(id, 90)
			setPower(id, true)
			now.Value += 1
			store:Tick(1 / 60)
			t.expect(store:GetInk(id)).toBe(INK.Max)
			local record = store:GetCombatant(id).Record
			t.expect(record:GetAttribute(Keys.CombatantAttributes.Ink)).toBe(INK.Max)
		end)

		t.it("is per combatant: another one spends as usual", function()
			local flagged = bot("Flagged")
			local other = bot("Other")
			setPower(flagged, true)
			t.expect(store:TryConsumeInk(other, 30)).toBe(true)
			t.expect(store:GetInk(other)).toBeCloseTo(INK.Max - 30, 1e-9)
			store:AddInk(other, -20)
			t.expect(store:GetInk(other)).toBeCloseTo(INK.Max - 50, 1e-9)
			t.expect(store:GetInk(flagged)).toBe(INK.Max)
		end)

		t.it("turned off, spending and draining work again", function()
			local id = bot("Toggle")
			setPower(id, true)
			t.expect(store:TryConsumeInk(id, 50)).toBe(true)
			t.expect(store:GetInk(id)).toBe(INK.Max)
			setPower(id, false)
			t.expect(Powers.Has(id, "InfInk")).toBe(false)
			t.expect(store:TryConsumeInk(id, 50)).toBe(true)
			t.expect(store:GetInk(id)).toBeCloseTo(INK.Max - 50, 1e-9)
			t.expect(store:TryConsumeInk(id, 60)).toBe(false)
		end)

		t.it("unknown combatants still cannot spend", function()
			t.expect(store:TryConsumeInk(FIRST_ID - 1, 10)).toBe(false)
		end)
	end)

	t.describe("wiring", function()
		t.it("a store built without the option ignores the power (every other spec store)", function()
			store = newStore(false)
			local id = bot("NoOption")
			setPower(id, true)
			t.expect(store:TryConsumeInk(id, 70)).toBe(true)
			t.expect(store:GetInk(id)).toBeCloseTo(INK.Max - 70, 1e-9)
			store:AddInk(id, -10)
			t.expect(store:GetInk(id)).toBeCloseTo(INK.Max - 80, 1e-9)
		end)

		t.it("CharacterService:HasInfiniteInk reads the InfInk power", function()
			local CharacterService = (require :: any)(Services.CharacterService)
			local id = FIRST_ID - 2
			table.insert(used, id)
			t.expect(CharacterService:HasInfiniteInk(id)).toBe(false)
			setPower(id, true)
			t.expect(CharacterService:HasInfiniteInk(id)).toBe(true)
			Powers.SetForCombatant(id, "BigInk", true)
			setPower(id, false)
			t.expect(CharacterService:HasInfiniteInk(id)).toBe(false) -- another power is not InfInk
		end)

		t.it("CharacterService passes HasInfiniteInk to its store", function()
			local source = (Services.CharacterService :: ModuleScript).Source
			t.expect(string.find(source, "InfiniteInk = function(id: CombatantId): boolean", 1, true) ~= nil).toBe(true)
			t.expect(string.find(source, "return CharacterService:HasInfiniteInk(id)", 1, true) ~= nil).toBe(true)
		end)
	end)
end

--!strict
-- Aim relay (AimUpdate -> AimSnapshots packing, staleness, cap) and the client ink predictor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local AimCodec = require(ReplicatedStorage.Shared.Weapons.AimCodec)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AimRelay = (require :: any)(
	ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("CharacterService"):WaitForChild("AimRelay")
)
local InkPredictor = (require :: any)(
	StarterPlayer:WaitForChild("StarterPlayerScripts")
		:WaitForChild("Client")
		:WaitForChild("Controllers")
		:WaitForChild("WeaponController")
		:WaitForChild("InkPredictor")
)

local AIM = WeaponData.Framework.Aim

return function(t: TestKit.Context)
	t.describe("AimRelay", function()
		local function newRelay(clock: { Now: number })
			return AimRelay.new({
				GetCombatantByPlayer = function()
					return nil
				end,
				Clock = function(): number
					return clock.Now
				end,
			})
		end

		t.it("packs fresh aims (wrapped yaw, clamped pitch) and drops stale ones", function()
			local clock = { Now = 10 }
			local relay = newRelay(clock)
			t.expect(relay:BuildSnapshot()).toBeNil()
			relay:SetAim(3, 7, 0.25) -- 7 rad wraps to 7 - 2 pi
			relay:SetAim(4, -1, -3) -- pitch clamps to -pi/2
			relay:SetAim(5, 0 / 0, 0) -- ignored
			local entries = AimCodec.Decode(relay:BuildSnapshot() :: buffer)
			t.expect(entries).never.toBeNil()
			local byId = {}
			for _, entry in entries :: { AimCodec.AimEntry } do
				byId[entry.CombatantId] = entry
			end
			t.expect(byId[5]).toBeNil()
			t.expect(byId[3].Yaw).toBeCloseTo(7 - 2 * math.pi, 1e-3)
			t.expect(byId[3].Pitch).toBeCloseTo(0.25, 1e-3)
			t.expect(byId[4].Pitch).toBeCloseTo(-math.pi / 2, 1e-3)
			local yaw, pitch = relay:GetAim(3)
			t.expect(yaw).toBeCloseTo(7 - 2 * math.pi, 1e-9)
			t.expect(pitch).toBe(0.25)
			clock.Now += AIM.StaleAfter + 0.01
			t.expect(relay:BuildSnapshot()).toBeNil()
			relay:SetAim(3, 1, 0)
			relay:Remove(3)
			t.expect(relay:BuildSnapshot()).toBeNil()
		end)

		-- Chat 28 (PERFORMANCE.md §7.4): each player's snapshot leaves out its own aim.
		t.it("leaves the recipient's own aim out of its snapshot", function()
			local clock = { Now = 10 }
			local relay = newRelay(clock)
			relay:SetAim(3, 1, 0)
			relay:SetAim(4, 2, 0)
			local entries = AimCodec.Decode(relay:BuildSnapshot(3) :: buffer) :: { AimCodec.AimEntry }
			t.expect(#entries).toBe(1)
			t.expect(entries[1].CombatantId).toBe(4)
			t.expect(#(AimCodec.Decode(relay:BuildSnapshot() :: buffer) :: { AimCodec.AimEntry })).toBe(2)
			relay:Remove(4)
			t.expect(relay:BuildSnapshot(3)).toBeNil() -- only its own aim: nothing to send
		end)

		t.it("caps a snapshot at MaxEntriesPerSnapshot, freshest first", function()
			local clock = { Now = 0 }
			local relay = newRelay(clock)
			for id = 1, AIM.MaxEntriesPerSnapshot + 20 do
				clock.Now = id * 0.001
				relay:SetAim(id, 0, 0)
			end
			local data = relay:BuildSnapshot() :: buffer
			t.expect(buffer.len(data)).toBe(AIM.MaxEntriesPerSnapshot * AimCodec.EntryBytes)
			local entries = AimCodec.Decode(data) :: { AimCodec.AimEntry }
			local ids: { [number]: boolean } = {}
			for _, entry in entries do
				ids[entry.CombatantId] = true
			end
			t.expect(ids[AIM.MaxEntriesPerSnapshot + 20]).toBe(true) -- the freshest is kept
			t.expect(ids[1]).toBeNil() -- the oldest waits for the next snapshot
		end)
	end)

	t.describe("InkPredictor", function()
		t.it("subtracts only the spends the server value cannot contain yet", function()
			local clock = { Now = 0 }
			local ink = InkPredictor.new(function(): number
				return clock.Now
			end)
			ink:SetServerInk(100)
			clock.Now = 1
			ink:Spend(0.95)
			ink:Spend(0.95)
			t.expect(ink:Get(0.1)).toBeCloseTo(98.1, 1e-9)
			-- the server's update at t = 1.3 reflects spends made before 1.3 - rtt
			clock.Now = 1.3
			ink:SetServerInk(98.1)
			t.expect(ink:Get(0.1)).toBeCloseTo(98.1, 1e-9)
			-- an update sent before our spends arrived keeps them pending
			clock.Now = 1.32
			ink:Spend(0.95)
			ink:SetServerInk(98.1)
			t.expect(ink:Get(0.1)).toBeCloseTo(98.1 - 0.95, 1e-9)
			t.expect(ink:Get(0.1)).toBeGreaterThanOrEqual(0)
			ink:Reset()
			t.expect(ink:Get(0)).toBe(98.1)
		end)

		t.it("never predicts a negative tank", function()
			local ink = InkPredictor.new(function(): number
				return 5
			end)
			ink:SetServerInk(1)
			ink:Spend(0.95)
			ink:Spend(0.95)
			t.expect(ink:Get(0)).toBe(0)
		end)
	end)
end

--!strict
--[[
	Audit/Lobby/EquipSends (2026-11-12, audit fix client_ui_meta#11; reference/audit_cleanup/audit-lobby-ui/CHANGES.md):
	EquipController.EquipSender keeps a select / equip / save pending until its fire actually went out. A fire that fails
	(Net.Client.Fire raised) is tried again with the next token instead of being lost with no retry.
	Pure: EquipSender with a fake fire and a fake clock.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local EquipSender = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipSender) :: any

-- a fire that fails while `down` is true; every call is logged as "<name> ok|failed"
local function net(): any
	local n: any = { Down = false, Log = {} }
	n.Fire = function(name: string, _payload: any): boolean
		table.insert(n.Log, name .. (if n.Down then " failed" else " ok"))
		return not n.Down
	end
	return n
end

return function(t: TestKit.Context)
	t.describe("client_ui_meta#11: a failed fire stays pending and goes again", function()
		t.it("a select whose fire fails is sent again on the next Step", function()
			local n = net()
			local s = EquipSender.new(n.Fire)
			n.Down = true
			s:Select(2, 10)
			t.expect(n.Log).toEqual({ "RequestSelectLoadout failed" })
			t.expect(s:Pending()).toBe(1)
			n.Down = false
			s:Step(10.6) -- a token is back (2 per second)
			t.expect(n.Log).toEqual({ "RequestSelectLoadout failed", "RequestSelectLoadout ok" })
			t.expect(s:Pending()).toBe(0)
		end)

		t.it("an equip and a save whose fires fail are kept, then sent once the fire works", function()
			local n = net()
			local s = EquipSender.new(n.Fire)
			n.Down = true
			s:Equip({ Slots = 1 }, 10)
			s:SaveNow(1, { Index = 1 }, 10)
			s:Flush(10)
			t.expect(s:Pending()).toBe(2)
			n.Down = false
			s:Flush(12)
			t.expect(s:Pending()).toBe(0)
			local okCount = 0
			for _, line in n.Log do
				if string.sub(line, -3) == " ok" then
					okCount += 1
				end
			end
			t.expect(okCount).toBe(2)
		end)

		t.it("a working fire clears at once, as before", function()
			local n = net()
			local s = EquipSender.new(n.Fire)
			s:Select(1, 10)
			s:Equip({ Slots = 1 }, 10)
			s:SaveNow(1, { Index = 1 }, 10)
			s:Flush(10)
			t.expect(s:Pending()).toBe(0)
			t.expect(n.Log).toEqual({ "RequestSelectLoadout ok", "RequestEquipLoadout ok", "RequestSaveLoadout ok" })
		end)
	end)
end

--!strict
--[[
	Audit/Gameplay/UpdateLogFrozen (audit 2026-11-13, Round 4, shared#39; reference/audit_cleanup/audit-gameplay/CHANGES.md
	"Round 4"): Shared.Config.UpdateLog is read-only (the list and every block are frozen), and UpdateLogModel still reads
	every valid block from it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UpdateLog = require(ReplicatedStorage.Shared.Config.UpdateLog) :: any
local UpdateLogModel = require(ReplicatedStorage.Shared.UpdateLogModel) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("UpdateLog is read-only (shared#39)", function()
		t.it("freezes the list and every block", function()
			t.expect(table.isfrozen(UpdateLog)).toBe(true)
			for _, block in UpdateLog do
				if type(block) == "table" then
					t.expect(table.isfrozen(block)).toBe(true)
				end
			end
			local ok = pcall(function()
				UpdateLog[1].Name = "CHANGED"
			end)
			t.expect(ok).toBe(false)
		end)

		t.it("still gives UpdateLogModel every valid block", function()
			UpdateLogModel.reset()
			local valid = #UpdateLog - #UpdateLogModel.problems()
			t.expect(#UpdateLogModel.entries()).toBe(valid)
			t.expect(UpdateLogModel.latest() > 0).toBe(true)
		end)
	end)
end

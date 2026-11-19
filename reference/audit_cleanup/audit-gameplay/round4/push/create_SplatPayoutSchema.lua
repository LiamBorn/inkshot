-- audit-gameplay Round 4: create Tests.Audit.Gameplay["SplatPayoutSchema.spec"] (refuses if it exists)
local folder = game.ServerStorage.Tests.Audit.Gameplay
assert(folder:FindFirstChild("SplatPayoutSchema.spec") == nil, "SplatPayoutSchema.spec already exists")
local SOURCE = [=====[--!strict
--[[
	Audit/Gameplay/SplatPayoutSchema (audit 2026-11-13, Round 4, client_ui_hud #13; agreed with audit-server;
	reference/audit_cleanup/audit-gameplay/CHANGES.md "Round 4"): the SplatPayout follow-up event exists in
	Shared.Networking.Remotes as a reliable server-to-client message owned by MatchService, next to the frozen
	CombatantEliminated (unchanged). Its payload type is Types.Net.SplatPayout.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("SplatPayout (client_ui_hud #13)", function()
		t.it("is a reliable server-to-client message from MatchService with its own payload type", function()
			local entry = Remotes.SplatPayout
			t.expect(entry).never.toBeNil()
			t.expect(entry.Direction).toBe("ServerToClient")
			t.expect(entry.Reliability).toBe("Reliable")
			t.expect(entry.Owner).toBe("MatchService")
			t.expect(entry.Payload).toBe("SplatPayout")
			t.expect(entry.RateLimit).toBeNil()
		end)

		t.it("leaves the frozen CombatantEliminated as it was", function()
			local eliminated = Remotes.CombatantEliminated
			t.expect(eliminated.Direction).toBe("ServerToClient")
			t.expect(eliminated.Owner).toBe("DamageService")
			t.expect(eliminated.Payload).toBe("CombatantEliminated")
		end)

		t.it("names its payload type in Types.Net", function()
			local source = (ReplicatedStorage.Shared.Types.Net :: any).Source :: string?
			if source == nil then
				return -- Source is readable in Edit-mode runs only
			end
			t.expect(string.find(source, "export type SplatPayout = {", 1, true) ~= nil).toBe(true)
			t.expect(string.find(source, 'Role: "Killer" | "Assist",', 1, true) ~= nil).toBe(true)
		end)
	end)
end
]=====]
local m = Instance.new("ModuleScript")
m.Name = "SplatPayoutSchema.spec"
m.Parent = folder
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return SOURCE end)
local function sum(x) local h = 0 for i = 1, #x do h = (h * 31 + string.byte(x, i)) % 4294967296 end return h end
return string.format("created %s %d B %d (want %d / %d)", m:GetFullName(), #m.Source, sum(m.Source), 1863, 2712577376)

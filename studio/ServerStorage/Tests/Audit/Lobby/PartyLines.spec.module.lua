--!strict
--[[
	Audit/Lobby/PartyLines (2026-11-13, round 4 item 1; reference/audit_cleanup/audit-lobby-ui/CHANGES.md "Round 4"):
	audit-server's party refusal TargetLoading (an invite to a player whose profile is still loading) reads its own line
	through PartyModel.refusal, the path the party toast's News uses, instead of the generic fallback; unknown codes keep
	the fallback. PartyController asks IsFriendsWithAsync, with the deprecated IsFriendsWith only as its fallback.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local PartyControllerModule = StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController
local PartyModel = require(PartyControllerModule.PartyModel) :: any

return function(t: TestKit.Context)
	t.describe("party lines (round 4)", function()
		t.it("TargetLoading has its own line, with the name in it", function()
			t.expect(PartyModel.refusal("TargetLoading", "Ana")).toBe("Ana is still loading in: invite again in a moment")
			t.expect(PartyModel.refusal("NotARealCode", "Ana")).toBe("Couldn't invite Ana") -- unknown codes: the fallback
		end)
		t.it("PartyController asks IsFriendsWithAsync, the deprecated call only after it", function()
			local src = (PartyControllerModule :: ModuleScript).Source
			local async = string.find(src, ":IsFriendsWithAsync(", 1, true)
			local old = string.find(src, ":IsFriendsWith(", 1, true)
			t.expect(async ~= nil).toBe(true)
			t.expect(old == nil or (async ~= nil and old > async)).toBe(true)
		end)
	end)
end

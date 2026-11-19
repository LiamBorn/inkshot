--!strict
--[[
	StudioProfileProbe (playtest, Server datamodel, through the DevBridge) — not part of the
	"Integration" filter on purpose: run it before and after the whole live suite to prove that no
	spec grants XP/currency to the real Studio profile (Chat 09B test-reward rule):
		DevBridge:Invoke("RunTests", { Filter = "StudioProfileProbe" })
	It records the first player's profile numbers in the attribute
	ServerScriptService.Server.StudioProfileProbe ("Level=.. Xp=.. Currency=.. Matches=.. Wins=..")
	and prints them. Skipped in Edit mode.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ATTRIBUTE = "StudioProfileProbe"

return function(t: TestKit.Context)
	if not RunService:IsRunning() or not RunService:IsServer() then
		t.skip("Studio profile probe (needs a playtest: Server datamodel)", function() end)
		return
	end

	t.it("records the first player's profile numbers", function()
		local DataService = (require :: any)(ServerScriptService.Server.Services.DataService)
		local player = Players:GetPlayers()[1]
		if player == nil then
			t.fail("the probe needs the Studio player")
			return
		end
		local deadline = os.clock() + 15
		while not DataService:IsLoaded(player) and os.clock() < deadline do
			task.wait(0.1)
		end
		local view = DataService:GetView(player)
		t.expect(view).never.toBeNil()
		local text = string.format(
			"Level=%d Xp=%d Currency=%d Matches=%d Wins=%d",
			view.Level,
			view.Xp,
			view.Currency,
			view.Stats.Matches,
			view.Stats.Wins
		)
		ServerScriptService.Server:SetAttribute(ATTRIBUTE, text)
		print(string.format("[StudioProfileProbe] %s (%d): %s", player.Name, player.UserId, text))
	end)
end

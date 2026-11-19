--!strict
--[[
	(Chat 27B) Integration (playtest, Server datamodel, through the DevBridge), MANUAL only:
		game.ServerStorage:SetAttribute("Chat27BRecentMatches", true)
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Menus/Integration/RecentMatchesLive" })

	Writes one match summary into the Studio player's LIVE profile (DataService:Update with the same
	DataService/MatchHistory helpers ProgressionService uses; no XP, currency or stats) and checks the
	owner's view carries it (ProfileView.RecentMatches, schema v2) so the client's PROFILE screen lists
	it after the PlayerDataSync. It changes the Studio profile, so it only runs when the flag above is
	set, and the playtest restores the stored record afterwards. Skipped otherwise.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local FLAG = "Chat27BRecentMatches"

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
		or #Players:GetPlayers() == 0
		or ServerStorage:GetAttribute(FLAG) ~= true
	then
		t.skip("recent matches in the live profile (manual: set ServerStorage." .. FLAG .. ")", function() end)
		return
	end

	local Services = ServerScriptService.Server.Services
	local DataService = require(Services.DataService) :: any
	local MatchHistory = require(Services.DataService.MatchHistory) :: any

	t.it("a recorded match reaches the owner's ProfileView.RecentMatches", function()
		local player = Players:GetPlayers()[1]
		t.expect(DataService:IsLoaded(player)).toBe(true)
		local before = DataService:GetView(player)
		local count = if before.RecentMatches ~= nil then #before.RecentMatches else 0
		local matchId = "chat27b-live-" .. game:GetService("HttpService"):GenerateGUID(false)
		local summary = MatchHistory.sanitize({
			MatchId = matchId,
			ModeId = "TurfWar",
			MapId = "TidewaterPlaza",
			Result = "Win",
			Xp = 1612,
			Currency = 243,
			Turf = 412,
			Kills = 3,
			Deaths = 1,
			EndedAt = os.time() - 90,
		})
		t.expect(summary).never.toBeNil()
		local ok, why = DataService:Update(player, function(profile: any)
			profile.RecentMatches = MatchHistory.push(profile.RecentMatches, summary)
		end)
		t.expect(why).toBeNil()
		t.expect(ok).toBe(true)
		local after = DataService:GetView(player)
		t.expect(#after.RecentMatches).toBe(math.min(count + 1, MatchHistory.Max))
		t.expect(after.RecentMatches[1].MatchId).toBe(matchId)
		t.expect(after.Level).toBe(before.Level)
		t.expect(after.Xp).toBe(before.Xp)
		t.expect(after.Stats.Matches).toBe(before.Stats.Matches)
	end)
end

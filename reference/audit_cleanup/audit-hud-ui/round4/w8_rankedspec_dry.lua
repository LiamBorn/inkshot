local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local SRC = [==[--!strict
-- Audit/Hud/RankedOff (2026-11-13, the user: "Remove Ranked"; ROUND4.md): every ranked line in the HUD / menus area obeys
-- RankedConfig.Enabled (audit-server's switch; nil = on). The live game shows none here (the match HUD, the results /
-- match-end screens and Settings have no ranked line); the old menus (dormant in settings-only mode) do: with Enabled =
-- false the PLAY screen builds no RANKED column (RankedModel.hasPlaylists) and lists no ranked playlist
-- (PlaylistModel.list / get). Pinned for whichever value the switch has.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Menus = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus
local PlaylistModel = require(Menus.Model.PlaylistModel)
local RankedModel = require(Menus.Model.RankedModel)

return function(t: TestKit.Context)
	t.describe("ranked lines follow RankedConfig.Enabled (the user's \"Remove Ranked\")", function()
		local off = (RankedConfig :: any).Enabled == false

		t.it("the PLAY lists: no ranked playlist while ranked is off", function()
			for _, studio in { false, true } do
				for _, view in PlaylistModel.list(studio, nil) do
					t.expect(view.Id .. " " .. tostring(off and RankedModel.isRanked(view.Id))).toBe(view.Id .. " false")
				end
			end
			for id, playlist in QueueConfig.Playlists do
				if (playlist :: any).Ranked == true and off then
					t.expect(PlaylistModel.get(id, true)).toBeNil()
				end
			end
		end)

		t.it("the RANKED column: only while ranked is on", function()
			local source = {
				GetPlaylists = function(_self: any): { any }
					return { { Id = "RankedTurfWar" } }
				end,
			}
			t.expect(RankedModel.hasPlaylists(source :: any)).toBe(not off)
		end)
	end)
end
]==]
assert(sum(SRC) == 1416485337, "spec sum " .. sum(SRC))
local fn, err = loadstring(SRC)
assert(fn ~= nil, "spec does not compile: " .. tostring(err))
return "ranked spec ok " .. #SRC .. " B " .. sum(SRC)

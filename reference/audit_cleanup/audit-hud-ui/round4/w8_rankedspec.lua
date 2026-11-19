-- audit-hud-ui round 4 Remove Ranked, step A: new spec Audit/Hud/RankedOff (own spec), run on the OLD menus
-- the LIVE value: plain require can hand back a cached RankedConfig in this plugin context
local RankedConfig = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(game.ReplicatedStorage.Shared.Config.RankedConfig)
if (RankedConfig :: any).Enabled ~= false then
	return "REFUSED: RankedConfig.Enabled is not false yet (" .. tostring((RankedConfig :: any).Enabled) .. ")"
end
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
assert(loadstring(SRC) ~= nil, "spec does not compile")
local hud = game.ServerStorage.Tests.Audit.Hud
assert(hud:FindFirstChild("RankedOff.spec") == nil, "RankedOff.spec already exists")
local spec = Instance.new("ModuleScript")
spec.Name = "RankedOff.spec"
spec.Archivable = true
spec.Source = SRC
spec.Parent = hud
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR4I", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/RankedOff > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, string.match(tostring(run.Report), "^[^\n]*") or "?")
			for i, f in run.Failures do
				if i > 6 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 260))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR4I", table.concat(lines, "\n"))
end)
return string.format("SPEC %s %d B %d; run in 0.2 s", spec:GetFullName(), #spec.Source, sum(spec.Source))
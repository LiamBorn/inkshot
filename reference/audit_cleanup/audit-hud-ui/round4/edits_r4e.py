# audit-hud-ui round 4, "Remove Ranked" (the user 13:5xZ; ROUND4.md): every ranked line in this area obeys
# RankedConfig.Enabled (audit-server adds it; nil = today). Live game: none in the match HUD, the results / match-end
# screens or Settings; the old menus (dormant in settings-only mode) get the gates: the PLAY screen's RANKED column
# (RankedModel.hasPlaylists), ranked PLAY cards (PlaylistModel.list / get), the Room screen's "ranked play" clause.
# Exact unique swaps on the bases (the 14:39Z autosave; live sums gated at landing) + the new spec Audit/Hud/RankedOff.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

U = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController."
RM = U + "Menus.Model.RankedModel"
PM = U + "Menus.Model.PlaylistModel"
RO = U + "Menus.Screens.Room"
RP = "ServerStorage.Tests.Menus.RankedPanel.spec"

EDITS = {}
EDITS[RM] = (1636726417, [
("""local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
""",
"""local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: the user's "Remove Ranked"
"""),
("""function RankedModel.hasPlaylists(source: RankedSource?): boolean
	if source == nil then
		return false
	end
""",
"""function RankedModel.hasPlaylists(source: RankedSource?): boolean
	-- (2026-11-13, the user: "Remove Ranked") RankedConfig.Enabled = false: no RANKED column
	if source == nil or (RankedConfig :: any).Enabled == false then
		return false
	end
"""),
])
EDITS[PM] = (970732858, [
("""local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
""",
"""local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: the user's "Remove Ranked"
"""),
("""		if playlist.StudioOnly and not studio then
			continue
		end
		local availability: Availability""",
"""		if playlist.StudioOnly and not studio then
			continue
		end
		if (playlist :: any).Ranked == true and (RankedConfig :: any).Enabled == false then
			continue -- (2026-11-13, the user: "Remove Ranked") no ranked PLAY card
		end
		local availability: Availability"""),
("""	if playlist == nil or not playlist.Queueable or (playlist.StudioOnly and not studio) then
		return nil
	end
	return view(playlist, "Unknown")""",
"""	if playlist == nil or not playlist.Queueable or (playlist.StudioOnly and not studio) then
		return nil
	end
	if (playlist :: any).Ranked == true and (RankedConfig :: any).Enabled == false then
		return nil -- (2026-11-13, the user: "Remove Ranked")
	end
	return view(playlist, "Unknown")"""),
])
EDITS[RO] = (310201497, [
("""local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
""",
"""local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: the user's "Remove Ranked"
"""),
("""		Text = "Private rooms hold up to 8 players. Bots can fill the empty slots; rooms never count for ranked play.",""",
"""		-- (2026-11-13, the user: "Remove Ranked") no word about ranked while RankedConfig.Enabled = false
		Text = if (RankedConfig :: any).Enabled == false
			then "Private rooms hold up to 8 players. Bots can fill the empty slots."
			else "Private rooms hold up to 8 players. Bots can fill the empty slots; rooms never count for ranked play.","""),
])
EDITS[RP] = (4293137038, [
("""local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
""",
"""local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: "Remove Ranked"
"""),
("""local function rankedPlaylistId(): string
	local ids = {}
	for id, playlist in QueueConfig.Playlists do
		if (playlist :: any).Ranked == true and playlist.Queueable and not playlist.StudioOnly then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids[1]
end""",
"""local function rankedPlaylistId(): string
	local ids, anyIds = {}, {}
	for id, playlist in QueueConfig.Playlists do
		if (playlist :: any).Ranked == true then
			table.insert(anyIds, id) -- (2026-11-13) a ranked playlist even when "Remove Ranked" made it unqueueable
			if playlist.Queueable and not playlist.StudioOnly then
				table.insert(ids, id)
			end
		end
	end
	table.sort(ids)
	table.sort(anyIds)
	return ids[1] or anyIds[1]
end"""),
("""			screen:Show()
			local column = find(screen.Root, "RankedColumn")
			t.expect(column).never.toBeNil()""",
"""			screen:Show()
			-- (2026-11-13, the user: "Remove Ranked") RankedConfig.Enabled = false: no RANKED column and no ranked card
			if (RankedConfig :: any).Enabled == false then
				t.expect(find(screen.Root, "RankedColumn")).toBeNil()
				t.expect(find(screen.Root, rankedPlaylistId())).toBeNil()
				screen:Destroy()
				canvas:Destroy()
				return
			end
			local column = find(screen.Root, "RankedColumn")
			t.expect(column).never.toBeNil()"""),
])

SPEC = """--!strict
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
	t.describe("ranked lines follow RankedConfig.Enabled (the user's \\"Remove Ranked\\")", function()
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
"""

plan = []
for path, (base_sum, swaps) in EDITS.items():
    src = open(os.path.join(HERE, "before", path + ".lua"), "rb").read()
    assert h(src) == base_sum, (path, h(src))
    text = src.decode("utf8")
    for old, new in swaps:
        assert text.count(old) == 1, (path, text.count(old), old[:70])
        text = text.replace(old, new)
    out = text.encode("utf8")
    open(os.path.join(HERE, "after", path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base_sum, "After": h(out), "Swaps": [[o, n] for o, n in swaps]})
    print("%-80s %10d -> %10d  %6d -> %6d B" % (path, base_sum, h(out), len(src), len(out)))
spec = SPEC.encode("utf8")
open(os.path.join(HERE, "after", "ServerStorage.Tests.Audit.Hud.RankedOff.spec.lua"), "wb").write(spec)
print("RankedOff.spec %d B %d" % (len(spec), h(spec)))
json.dump({"plan": plan, "spec": {"Name": "RankedOff.spec", "Sum": h(spec), "Bytes": len(spec)}}, open(os.path.join(HERE, "plan_r4e.json"), "w"), indent=1)

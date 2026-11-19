-- Map Voting: FULL rollback in one run (2026-10-22, lead). Edit mode. Set DRY = true to check without changing anything.
-- Puts the game back to the map-only vote it had before the build, with no code reverted:
--   1. the template: UI.MapVotingScreen (Version InkShotVote) -> Drafts.MapVotingScreen_V2, and the parked Group 333
--      screen -> UI.MapVotingScreen (the dispatcher then binds MapVotingScreenV1, today's binder, unchanged);
--   2. RotationConfig.VoteModes = nil           (lobby rotation: map-only cards, mode picked as before)
--   3. QueueConfig.Arcade.NextMatchVote = false  (arcade servers send everyone back to a lobby after the show)
--   4. RoundEnd.HoldUnderVote = false            (the vote ends the show when it opens, as before)
--   5. LobbyFlow.PullLobbyIntoRoundEnd = true    (lobby players are pulled into the show + vote, as before)
-- Each switch is one exact line (found exactly once) and is skipped when it already reads the rollback value.
-- Redo: swap.lua, then flip the four lines back (CHANGES.md "Rollback").
-- (2026-11-17) Pick A Map replaced the InkShot vote: run reference/pick_a_map_plan/build/rollback.lua first (it puts the
-- InkShot vote back as UI.MapVotingScreen and frees Drafts.MapVotingScreen_V2); this script refuses until then.
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local SES = game:GetService("ScriptEditorService")
local RS = game:GetService("ReplicatedStorage")
local SP = game:GetService("StarterPlayer")

local client = SP.StarterPlayerScripts.Client.Controllers
local SWITCHES = {
	{ RS.Shared.Config.RotationConfig, '\tVoteModes = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" },\n\tVoteReplay = true, -- (map voting', '\tVoteModes = nil,\n\tVoteReplay = true, -- (map voting' },
	{ RS.Shared.Config.QueueConfig, "\t\tNextMatchVote = true,\n", "\t\tNextMatchVote = false,\n" },
	{ client.UIController.MatchHud.RoundEnd, "\nRoundEnd.HoldUnderVote = true\n", "\nRoundEnd.HoldUnderVote = false\n" },
	{ client.LobbyController.LobbyFlow, "\nLobbyFlow.PullLobbyIntoRoundEnd = false\n", "\nLobbyFlow.PullLobbyIntoRoundEnd = true\n" },
}

local function count(hay: string, needle: string): number
	local n, from = 0, 1
	while true do
		local i = string.find(hay, needle, from, true)
		if not i then return n end
		n += 1
		from = i + #needle
	end
end

-- check everything first
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui and ui:FindFirstChild("Drafts"), "no StarterGui.UI.Drafts")
local drafts = ui.Drafts
local outgoing = ui:FindFirstChild("MapVotingScreen")
local incoming = drafts:FindFirstChild("MapVotingScreen_Group333")
local templateDone = outgoing ~= nil and outgoing:GetAttribute("Figma") == "Group 333 (326:6290)"
if not templateDone then
	assert(outgoing and outgoing:GetAttribute("Version") == "InkShotVote", "UI.MapVotingScreen is not the InkShot vote screen (Pick A Map has been live since 2026-11-17: run reference/pick_a_map_plan/build/rollback.lua first)")
	assert(incoming and incoming:GetAttribute("Figma") == "Group 333 (326:6290)", "Drafts.MapVotingScreen_Group333 is missing")
	assert(drafts:FindFirstChild("MapVotingScreen_V2") == nil, "Drafts.MapVotingScreen_V2 already exists")
end
local todo, report = {}, {}
for _, s in SWITCHES do
	local src = s[1].Source
	if count(src, s[3]) == 1 and count(src, s[2]) == 0 then
		table.insert(report, s[1].Name .. ": already rolled back")
	else
		assert(count(src, s[2]) == 1, s[1]:GetFullName() .. ": the switch line was not found exactly once")
		table.insert(todo, s)
	end
end
if DRY then
	table.insert(report, 1, "DRY RUN ok: template " .. (templateDone and "already rolled back" or "would swap back") .. "; " .. #todo .. " switch(es) to flip")
	return table.concat(report, "\n")
end

local rec = CHS:TryBeginRecording("Map Voting full rollback")
local ok, err = pcall(function()
	if not templateDone then
		local enabled, reset, order = outgoing.Enabled, outgoing.ResetOnSpawn, outgoing.DisplayOrder
		outgoing.Name = "MapVotingScreen_V2"
		outgoing.Parent = drafts
		incoming.Enabled = enabled
		incoming.ResetOnSpawn = reset
		incoming.DisplayOrder = order
		incoming.Name = "MapVotingScreen"
		incoming.Parent = ui
		table.insert(report, "template: Group 333 back in UI.MapVotingScreen, InkShot parked in Drafts.MapVotingScreen_V2")
	end
	for _, s in todo do
		SES:UpdateSourceAsync(s[1], function(old)
			local i = string.find(old, s[2], 1, true)
			return string.sub(old, 1, i - 1) .. s[3] .. string.sub(old, i + #s[2])
		end)
		table.insert(report, s[1].Name .. ": flipped")
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return table.concat(report, "\n")

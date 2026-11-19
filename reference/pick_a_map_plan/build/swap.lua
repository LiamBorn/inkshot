-- swap.lua (Pick A Map go-live, 2026-11-17; build/CHANGES.md). Edit mode. Puts the Pick A Map template live and parks
-- today's InkShotVote template where V2's specs and the rollback look for it:
--   StarterGui.UI.MapVotingScreen (Version "InkShotVote") -> StarterGui.UI.Drafts.MapVotingScreen_V2
--   StarterGui.UI.Drafts.MapVotingScreen_V3 (Version "PickAMap") -> StarterGui.UI.MapVotingScreen
--   ScreenPolicy: MapVotingScreen Transition "Pop" -> "Fade" (added 11-17 with followup_push.lua; skipped when already "Fade")
-- Refuses unless the live and draft templates carry the expected marks and the parking spot is free. DRY = true: checks only.
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI, "StarterGui.UI missing")
local drafts = UI:FindFirstChild("Drafts")
assert(drafts, "Drafts missing")
local live = UI:FindFirstChild("MapVotingScreen")
assert(live and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotVote", "the live MapVotingScreen is not the InkShotVote template")
local new = drafts:FindFirstChild("MapVotingScreen_V3")
assert(new and new:IsA("ScreenGui") and new:GetAttribute("Version") == "PickAMap", "Drafts.MapVotingScreen_V3 (PickAMap) missing")
assert(drafts:FindFirstChild("MapVotingScreen_V2") == nil, "Drafts.MapVotingScreen_V2 is taken")
local screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
assert(screens:FindFirstChild("MapVotingScreenPickAMap"), "the V3 binder MapVotingScreenPickAMap is missing")
assert(string.find(screens.MapVotingScreen.Source, "PickAMapValue", 1, true), "the dispatcher has no PickAMap branch")

-- (follow-up, 2026-11-17) ScreenPolicy's MapVotingScreen line: Pick A Map opens with a plain "Fade" (followup_push.lua),
-- InkShotVote (V2) with its "Pop". Exact lines, each skipped when it already reads the wanted value.
local SES = game:GetService("ScriptEditorService")
local policy = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenPolicy
local FADE = '\tMapVotingScreen   = { Layer = "Results", Order = 2, Transition = "Fade", OpenSound = OPEN, CloseSound = CLOSE }, -- (2026-11-17, Pick A Map) a plain fade: the binder\'s entrance (M1) carries the open\n'
local POP = '\tMapVotingScreen   = { Layer = "Results", Order = 2, Transition = "Pop", OpenSound = OPEN, CloseSound = CLOSE },\n'
local function count(hay: string, needle: string): number
	local n, from = 0, 1
	while true do
		local i = string.find(hay, needle, from, true)
		if not i then
			return n
		end
		n += 1
		from = i + #needle
	end
end
local function flip(from: string, to: string)
	SES:UpdateSourceAsync(policy, function(old: string): string?
		local i = string.find(old, from, 1, true)
		if not i then
			return nil
		end
		return string.sub(old, 1, i - 1) .. to .. string.sub(old, i + #from)
	end)
	assert(count(policy.Source, to) == 1, "ScreenPolicy: the MapVotingScreen line did not change")
end
local policyFlip = count(policy.Source, POP) == 1
assert(policyFlip or count(policy.Source, FADE) == 1, "ScreenPolicy: no MapVotingScreen line found exactly once")
if DRY then
	return "swap dry run: all checks pass"
end
local rec = CHS:TryBeginRecording("Pick A Map swap")
local ok, err = pcall(function()
	live.Enabled = false
	live.Name = "MapVotingScreen_V2"
	live.Parent = drafts
	new.Enabled = false
	new.Name = "MapVotingScreen"
	new.Parent = UI
	if policyFlip then
		flip(POP, FADE)
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, tostring(err))
return string.format("swapped: UI.MapVotingScreen = %s; parked Drafts.MapVotingScreen_V2 = %s",
	tostring(UI.MapVotingScreen:GetAttribute("Version")), tostring(drafts.MapVotingScreen_V2:GetAttribute("Version")))

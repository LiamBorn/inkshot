-- rollback.lua (Pick A Map go-live, 2026-11-17; build/CHANGES.md). Edit mode. Puts today's InkShotVote template back;
-- no code change (the dispatcher binds V2 for "InkShotVote"):
--   StarterGui.UI.MapVotingScreen (Version "PickAMap") -> StarterGui.UI.Drafts.MapVotingScreen_V3
--   StarterGui.UI.Drafts.MapVotingScreen_V2 (Version "InkShotVote") -> StarterGui.UI.MapVotingScreen
--   ScreenPolicy: MapVotingScreen Transition "Fade" (Pick A Map, followup_push.lua) -> "Pop" (V2's)
-- (The 10-22 reference/map_voting/build/lead/rollback_all.lua goes one step further back, to Group 333: run it after this.)
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI, "StarterGui.UI missing")
local drafts = UI:FindFirstChild("Drafts")
local live = UI:FindFirstChild("MapVotingScreen")
assert(live and live:IsA("ScreenGui") and live:GetAttribute("Version") == "PickAMap", "the live MapVotingScreen is not the Pick A Map template")
local parked = drafts:FindFirstChild("MapVotingScreen_V2")
assert(parked and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == "InkShotVote", "Drafts.MapVotingScreen_V2 (InkShotVote) missing")
assert(drafts:FindFirstChild("MapVotingScreen_V3") == nil, "Drafts.MapVotingScreen_V3 is taken")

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
local policyFlip = count(policy.Source, FADE) == 1
assert(policyFlip or count(policy.Source, POP) == 1, "ScreenPolicy: no MapVotingScreen line found exactly once")
if DRY then
	return "rollback dry run: all checks pass"
end
local rec = CHS:TryBeginRecording("Pick A Map rollback")
local ok, err = pcall(function()
	live.Enabled = false
	live.Name = "MapVotingScreen_V3"
	live.Parent = drafts
	parked.Enabled = false
	parked.Name = "MapVotingScreen"
	parked.Parent = UI
	if policyFlip then
		flip(FADE, POP)
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, tostring(err))
return "rolled back: UI.MapVotingScreen = " .. tostring(UI.MapVotingScreen:GetAttribute("Version"))
	.. "; ScreenPolicy " .. (if policyFlip then "back to Pop" else "already Pop")

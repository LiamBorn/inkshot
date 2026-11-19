-- (2026-11-05, build/v2/CHANGES.md) Roll the 11-05 bottom bar + Matching Bar back to the 11-03 / 11-02 ones:
--   UI.LobbyScreen (11-05 bar, BarDesign)  -> Drafts.LobbyScreen_PolishedV2 ; Drafts.LobbyScreen_PolishedV1 -> UI.LobbyScreen
--   UI.MatchmakingScreen (BarArt)          -> Drafts.MatchmakingScreen_MatchingBarV2 ; Drafts.MatchmakingScreen_MatchingBarV1 -> UI
-- No code change needed (HudPolished's LightLift switch is unset on the old template = 24.5 as before). Edit mode only.
-- Rolls back each screen on its own: pass ONLY = "LobbyScreen" or "MatchmakingScreen" to swap just one. DRY = true only reports.
local DRY = true
local ONLY: string? = nil
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local pairsToSwap = {
	{ Live = "LobbyScreen", Old = "LobbyScreen_PolishedV1", Park = "LobbyScreen_PolishedV2", Mark = "BarDesign" },
	{ Live = "MatchmakingScreen", Old = "MatchmakingScreen_MatchingBarV1", Park = "MatchmakingScreen_MatchingBarV2", Mark = "BarArt" },
}
local todo = {}
for _, p in pairsToSwap do
	if ONLY == nil or ONLY == p.Live then
		local live = UI:FindFirstChild(p.Live)
		local old = drafts:FindFirstChild(p.Old)
		assert(live ~= nil and live:GetAttribute(p.Mark) ~= nil, "UI." .. p.Live .. " is not the 11-05 version")
		assert(old ~= nil and old:GetAttribute(p.Mark) == nil, "Drafts." .. p.Old .. " missing")
		assert(drafts:FindFirstChild(p.Park) == nil, "Drafts." .. p.Park .. " already exists")
		table.insert(todo, p)
	end
end
if DRY then
	local names = {}
	for _, p in todo do
		table.insert(names, p.Live)
	end
	return "DRY RUN ok: would roll back " .. table.concat(names, ", ")
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD v2 rollback")
for _, p in todo do
	local live = UI:FindFirstChild(p.Live) :: ScreenGui
	local old = drafts:FindFirstChild(p.Old) :: ScreenGui
	local enabled = live.Enabled
	live.Enabled = false
	live.Name = p.Park
	live.Parent = drafts
	old.Name = p.Live
	old.Enabled = enabled
	old.Parent = UI
end
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "ROLLED BACK " .. #todo .. " screen(s)"

-- LobbyHUDNewPolished rollback (2026-11-02, lead; reference/lobby_hud_polished/build/lead/CHANGES.md): undoes swap.lua.
--   UI.LobbyScreen (Version "LobbyHUDNewPolished")  -> Drafts.LobbyScreen_Polished
--   Drafts.LobbyScreen_LobbyHUDNew                  -> UI.LobbyScreen   (HudNew binds it again; no code change)
--   UI.MatchmakingScreen (Version "MatchingBar")    -> Drafts.MatchmakingScreen_V2
--   Drafts.MatchmakingScreen_Banner                 -> UI.MatchmakingScreen (Banner's old Screen.Banner path)
-- A pair whose new design is not live is skipped (e.g. after a lobby-only swap). DRY = true only checks.
local DRY = true
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "no StarterGui.UI")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")

local PAIRS = {
	{ Live = "LobbyScreen", Mark = "LobbyHUDNewPolished", Back = "LobbyScreen_Polished", Parked = "LobbyScreen_LobbyHUDNew", OldMark = "LobbyHUDNew" },
	{ Live = "MatchmakingScreen", Mark = "MatchingBar", Back = "MatchmakingScreen_V2", Parked = "MatchmakingScreen_Banner", OldMark = "MatchmakingBanner" },
}
local plan, todo = {}, {}
for _, p in PAIRS do
	local live = ui:FindFirstChild(p.Live)
	if live == nil or live:GetAttribute("Version") ~= p.Mark then
		table.insert(plan, "UI." .. p.Live .. ": not the new design, skipped")
		continue
	end
	local parked = drafts:FindFirstChild(p.Parked)
	assert(parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == p.OldMark,
		"Drafts." .. p.Parked .. " is missing or not the old design (Version " .. p.OldMark .. ")")
	assert(drafts:FindFirstChild(p.Back) == nil, "Drafts." .. p.Back .. " already exists")
	p.Live_, p.Parked_ = live, parked
	table.insert(todo, p)
	table.insert(plan, string.format("UI.%s -> Drafts.%s; Drafts.%s -> UI.%s", p.Live, p.Back, p.Parked, p.Live))
end
if DRY then
	return "DRY RUN ok:\n" .. table.concat(plan, "\n")
end
local rec = CHS:TryBeginRecording("LobbyHUDNewPolished rollback")
local ok, err = pcall(function()
	for _, p in todo do
		local live, parked = p.Live_, p.Parked_
		local enabled, reset, order = live.Enabled, live.ResetOnSpawn, live.DisplayOrder
		live.Name = p.Back
		live.Parent = drafts
		live.Enabled = false
		parked.Enabled = enabled
		parked.ResetOnSpawn = reset
		parked.DisplayOrder = order
		parked.Name = p.Live
		parked.Parent = ui
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "rolled back:\n" .. table.concat(plan, "\n")

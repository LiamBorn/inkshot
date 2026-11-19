-- (2026-11-05, build/v2/CHANGES.md) Swap the 11-05 Figma bottom bar + Matching Bar in:
--   UI.LobbyScreen (11-03 bar)          -> Drafts.LobbyScreen_PolishedV1        (parked, Enabled false)
--   Drafts.LobbyScreen_PolishedV2        -> UI.LobbyScreen
--   UI.MatchmakingScreen (11-02 bar)     -> Drafts.MatchmakingScreen_MatchingBarV1
--   Drafts.MatchmakingScreen_MatchingBarV2 -> UI.MatchmakingScreen
-- Every gui attribute the live screen has (the user's size / look switches) is copied onto the new one first, except the
-- new ones (LightLift, BarDesign, BarArt, Built). No code changes. Undo: rollback_v2.lua. DRY = true only reports.
local DRY = true
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local NEW_KEYS = { LightLift = true, BarDesign = true, BarArt = true, Built = true }

local pairsToSwap = {
	{ Live = "LobbyScreen", New = "LobbyScreen_PolishedV2", Park = "LobbyScreen_PolishedV1", Mark = "BarDesign", Version = "LobbyHUDNewPolished" },
	{ Live = "MatchmakingScreen", New = "MatchmakingScreen_MatchingBarV2", Park = "MatchmakingScreen_MatchingBarV1", Mark = "BarArt", Version = "MatchingBar" },
}
local report = {}
for _, p in pairsToSwap do
	local live = UI:FindFirstChild(p.Live)
	local new = drafts:FindFirstChild(p.New)
	assert(live ~= nil and live:IsA("ScreenGui"), "UI." .. p.Live .. " missing")
	assert(live:GetAttribute("Version") == p.Version, "UI." .. p.Live .. " is not " .. p.Version)
	assert(live:GetAttribute(p.Mark) == nil, "UI." .. p.Live .. " already carries " .. p.Mark .. " (swapped already?)")
	assert(new ~= nil and new:GetAttribute(p.Mark) ~= nil, "Drafts." .. p.New .. " missing or unmarked")
	assert(drafts:FindFirstChild(p.Park) == nil, "Drafts." .. p.Park .. " already exists")
	local synced = {}
	for key, value in live:GetAttributes() do
		if not NEW_KEYS[key] and new:GetAttribute(key) ~= value then
			table.insert(synced, key .. "=" .. tostring(value))
		end
	end
	for key in new:GetAttributes() do
		if not NEW_KEYS[key] and live:GetAttribute(key) == nil then
			table.insert(synced, key .. " (removed)")
		end
	end
	table.insert(report, p.Live .. ": attributes to copy from live: " .. (if #synced > 0 then table.concat(synced, ", ") else "none"))
end
if DRY then
	return "DRY RUN ok, every check passed\n" .. table.concat(report, "\n")
end

local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD v2: swap the 11-05 bar + Matching Bar in")
for _, p in pairsToSwap do
	local live = UI:FindFirstChild(p.Live) :: ScreenGui
	local new = drafts:FindFirstChild(p.New) :: ScreenGui
	for key, value in live:GetAttributes() do
		if not NEW_KEYS[key] then
			new:SetAttribute(key, value)
		end
	end
	for key in new:GetAttributes() do
		if not NEW_KEYS[key] and live:GetAttribute(key) == nil then
			new:SetAttribute(key, nil)
		end
	end
	local enabled = live.Enabled
	live.Enabled = false
	live.Name = p.Park
	live.Parent = drafts
	new.Name = p.Live
	new.Enabled = enabled
	new.Parent = UI
end
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "SWAPPED\n" .. table.concat(report, "\n")

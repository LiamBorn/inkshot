-- (2026-11-12, build/missions/CHANGES.md) Swap the Missions Panel in: UI.LobbyScreen (the PLAY lobby, no panel) ->
-- Drafts.LobbyScreen_PolishedNoMissions (parked, Enabled false), Drafts.LobbyScreen_PolishedMissions -> UI.LobbyScreen.
-- Every gui attribute the live screen has is copied onto the new one first, except the panel's own (MissionsSize,
-- MissionsPhoneSize, Built). Undo: rollback_missions.lua (or gui MissionsEnabled-free: delete Screen.Missions). DRY = true only reports.
local DRY = true
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local OWN = { MissionsSize = true, MissionsPhoneSize = true, Built = true }
local live = UI:FindFirstChild("LobbyScreen")
local new = drafts:FindFirstChild("LobbyScreen_PolishedMissions")
assert(live ~= nil and live:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not LobbyHUDNewPolished")
assert((live :: any).Screen:FindFirstChild("Missions") == nil, "UI.LobbyScreen already has the Missions Panel")
assert(new ~= nil and (new :: any).Screen:FindFirstChild("Missions") ~= nil, "Drafts.LobbyScreen_PolishedMissions missing")
assert(drafts:FindFirstChild("LobbyScreen_PolishedNoMissions") == nil, "Drafts.LobbyScreen_PolishedNoMissions already exists")
local synced = {}
for key, value in live:GetAttributes() do
	if not OWN[key] and new:GetAttribute(key) ~= value then
		table.insert(synced, key .. "=" .. tostring(value))
	end
end
local line = "attributes to copy from live: " .. (if #synced > 0 then table.concat(synced, ", ") else "none")
if DRY then
	return "DRY RUN ok | " .. line
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD: swap the Missions Panel in")
for key, value in live:GetAttributes() do
	if not OWN[key] then
		new:SetAttribute(key, value)
	end
end
local enabled = live.Enabled
live.Enabled = false
live.Name = "LobbyScreen_PolishedNoMissions"
live.Parent = drafts
new.Name = "LobbyScreen"
new.Enabled = enabled
new.Parent = UI
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "SWAPPED | " .. line

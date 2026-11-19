-- (2026-11-06, build/play/CHANGES.md) Swap the PLAY button in: UI.LobbyScreen (the jelly SPAWN) -> Drafts.LobbyScreen_PolishedJelly
-- (parked, Enabled false), Drafts.LobbyScreen_PolishedPlay -> UI.LobbyScreen. Every gui attribute the live screen has is copied
-- onto the new one first, except the PLAY ones (SpawnDesign, SpawnTitle, SpawningStem, SpawnSize, SpawnSizeJelly, Built).
-- Undo: rollback_play.lua. DRY = true only reports.
local DRY = true
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local OWN = { SpawnDesign = true, SpawnTitle = true, SpawningStem = true, SpawnSize = true, SpawnSizeJelly = true, Built = true }
local live = UI:FindFirstChild("LobbyScreen")
local new = drafts:FindFirstChild("LobbyScreen_PolishedPlay")
assert(live ~= nil and live:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not LobbyHUDNewPolished")
assert(live:GetAttribute("SpawnDesign") == nil, "UI.LobbyScreen already has the PLAY button")
assert(new ~= nil and new:GetAttribute("SpawnDesign") == "Play", "Drafts.LobbyScreen_PolishedPlay missing")
assert(drafts:FindFirstChild("LobbyScreen_PolishedJelly") == nil, "Drafts.LobbyScreen_PolishedJelly already exists")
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
local rec = CHS:TryBeginRecording("LobbyHUD: swap the PLAY button in")
for key, value in live:GetAttributes() do
	if not OWN[key] then
		new:SetAttribute(key, value)
	end
end
local enabled = live.Enabled
live.Enabled = false
live.Name = "LobbyScreen_PolishedJelly"
live.Parent = drafts
new.Name = "LobbyScreen"
new.Enabled = enabled
new.Parent = UI
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "SWAPPED | " .. line

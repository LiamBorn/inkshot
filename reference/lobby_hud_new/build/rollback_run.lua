-- LobbyHUDNew rollback, 2026-10-19 (reference/lobby_hud_new/build/CHANGES.md): puts the LobyHUD lobby back. No code
-- change: LobbyScreen.new picks LobbyScreen.Hud for a screen without the Version attribute, and Hud's Gamemodes / Pass
-- buttons say "coming soon" again, so the Gamemodes and Pass screens stay registered (Keys / ScreenPolicy) but unused.
-- (The 2026-10-12 reference/lobby_hud_live/rollback.lua must NOT be used: it expects Drafts.LobbyHUDScreen absent and
-- swaps in the Group 367 design.)
--   UI.LobbyScreen (Version "LobbyHUDNew")        -> UI.Drafts.LobbyScreen_LobbyHUDNew
--   UI.Drafts.LobbyScreen_LobyHUD (LobyHUD)        -> UI.LobbyScreen
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "no StarterGui.UI")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")
local outgoing = ui:FindFirstChild("LobbyScreen")
assert(outgoing ~= nil and outgoing:IsA("ScreenGui") and outgoing:GetAttribute("Version") == "LobbyHUDNew",
	"UI.LobbyScreen is not the LobbyHUDNew design")
local incoming = drafts:FindFirstChild("LobbyScreen_LobyHUD")
assert(incoming ~= nil and incoming:IsA("ScreenGui") and incoming:GetAttribute("Figma") == "708:146 LobyHUD",
	"Drafts.LobbyScreen_LobyHUD is missing or not the LobyHUD design")
assert(drafts:FindFirstChild("LobbyScreen_LobbyHUDNew") == nil, "Drafts.LobbyScreen_LobbyHUDNew already exists")
local plan = "UI.LobbyScreen -> Drafts.LobbyScreen_LobbyHUDNew; Drafts.LobbyScreen_LobyHUD -> UI.LobbyScreen"
if DRY then
	return "DRY RUN ok: would move " .. plan
end
local rec = CHS:TryBeginRecording("LobbyHUDNew rollback")
local ok, err = pcall(function()
	local enabled, reset, order = outgoing.Enabled, outgoing.ResetOnSpawn, outgoing.DisplayOrder
	outgoing.Name = "LobbyScreen_LobbyHUDNew"
	outgoing.Parent = drafts
	incoming.Enabled = enabled
	incoming.ResetOnSpawn = reset
	incoming.DisplayOrder = order
	incoming.Name = "LobbyScreen"
	incoming.Parent = ui
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "moved " .. plan

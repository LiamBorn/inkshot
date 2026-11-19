-- rollback.lua (2026-11-17, Party Invite go-live; CHANGES.md): puts the PartyUI party screen back live and parks the
-- PartyInvite one as Drafts.PartyScreen_PartyInvite. No code change: PartyController.PartyScreen sends any Version other
-- than "PartyInvite" to PartyScreenV1 (the 11-08 binder).
local UI = game:GetService("StarterGui").UI
local Drafts = UI.Drafts
local live = UI:FindFirstChild("PartyScreen")
assert(live ~= nil and live:GetAttribute("Version") == "PartyInvite", "UI.PartyScreen is not the PartyInvite design")
local old = Drafts:FindFirstChild("PartyScreen_PartyUI")
assert(old ~= nil and old:GetAttribute("Version") == "PartyUI", "Drafts.PartyScreen_PartyUI is missing")
assert(Drafts:FindFirstChild("PartyScreen_PartyInvite") == nil, "Drafts.PartyScreen_PartyInvite already exists")
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("Party Invite: rollback to PartyUI")
local ok, err = pcall(function()
	live.Name = "PartyScreen_PartyInvite"
	live.Enabled = false
	live.Parent = Drafts
	old.Name = "PartyScreen"
	old.Enabled = false
	old.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "live UI.PartyScreen = " .. tostring(UI.PartyScreen:GetAttribute("Version"))

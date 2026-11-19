-- swap.lua (2026-11-17, Party Invite go-live; CHANGES.md): the Figma PartyInvite template becomes the live UI.PartyScreen and
-- the PartyUI one is parked as Drafts.PartyScreen_PartyUI (the rollback: rollback.lua). No code changes: the dispatcher
-- PartyController.PartyScreen picks the binder by the gui's Version.
local UI = game:GetService("StarterGui").UI
local Drafts = UI.Drafts
local live = UI:FindFirstChild("PartyScreen")
assert(live ~= nil and live:GetAttribute("Version") == "PartyUI", "UI.PartyScreen is not the PartyUI design")
local new = Drafts:FindFirstChild("PartyScreen_PartyInvite")
assert(new ~= nil and new:GetAttribute("Version") == "PartyInvite", "Drafts.PartyScreen_PartyInvite is missing")
assert(Drafts:FindFirstChild("PartyScreen_PartyUI") == nil, "Drafts.PartyScreen_PartyUI already exists")
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("Party Invite: swap the live PartyScreen")
local ok, err = pcall(function()
	live.Name = "PartyScreen_PartyUI"
	live.Enabled = false
	live.Parent = Drafts
	new.Name = "PartyScreen"
	new.Enabled = false
	new.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "live UI.PartyScreen = " .. tostring(UI.PartyScreen:GetAttribute("Version")) .. "; parked Drafts.PartyScreen_PartyUI = "
	.. tostring(Drafts.PartyScreen_PartyUI:GetAttribute("Version"))

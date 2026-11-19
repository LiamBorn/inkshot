-- LobbyHUDNew swap (go live), 2026-10-19 (reference/lobby_hud_new/build/CHANGES.md; style of roblox-ui-go-live gen_swap.py)
-- One ChangeHistory recording, every precondition checked before anything moves:
--   UI.LobbyScreen (LobyHUD: Figma "708:146 LobyHUD", no Version) -> UI.Drafts.LobbyScreen_LobyHUD   (the rollback)
--   UI.Drafts.LobbyScreen_LobbyHUDNew (Version "LobbyHUDNew")      -> UI.LobbyScreen
--   UI.Drafts.GamemodesScreen_V2 (Version "InkShotGamemodes")       -> UI.GamemodesScreen   (new screen, D1)
--   UI.Drafts.PassScreen_V2 (Version "QuestsPass")                  -> UI.PassScreen        (new screen, D2)
-- Run it right after Keys / ScreenPolicy register GamemodesScreen and PassScreen (UiScreens binds #Keys.UiScreens = 23).
-- SKIP_NEW = true moves only the lobby (the new screens stay in Drafts; their buttons then answer "Soon!").
local DRY = false
local SKIP_NEW = false
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "no StarterGui.UI")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")

local outgoing = ui:FindFirstChild("LobbyScreen")
assert(outgoing ~= nil and outgoing:IsA("ScreenGui") and outgoing:GetAttribute("Figma") == "708:146 LobyHUD"
	and outgoing:GetAttribute("Version") == nil, "UI.LobbyScreen is not the LobyHUD design (Figma 708:146, no Version)")
local incoming = drafts:FindFirstChild("LobbyScreen_LobbyHUDNew")
assert(incoming ~= nil and incoming:IsA("ScreenGui") and incoming:GetAttribute("Version") == "LobbyHUDNew",
	"Drafts.LobbyScreen_LobbyHUDNew is missing or not the LobbyHUDNew template")
assert(drafts:FindFirstChild("LobbyScreen_LobyHUD") == nil, "Drafts.LobbyScreen_LobyHUD already exists")

local newScreens = {
	{ Draft = "GamemodesScreen_V2", Name = "GamemodesScreen", Version = "InkShotGamemodes" },
	{ Draft = "PassScreen_V2", Name = "PassScreen", Version = "QuestsPass" },
}
local moves = {}
if not SKIP_NEW then
	for _, item in newScreens do
		local draft = drafts:FindFirstChild(item.Draft)
		assert(draft ~= nil and draft:IsA("ScreenGui") and draft:GetAttribute("Version") == item.Version,
			"Drafts." .. item.Draft .. " is missing or not the expected template (Version " .. item.Version .. ")")
		assert(ui:FindFirstChild(item.Name) == nil, "UI." .. item.Name .. " already exists")
		assert(type(draft:GetAttribute("DesignWidth")) == "number" and type(draft:GetAttribute("DesignHeight")) == "number",
			"Drafts." .. item.Draft .. " has no design size")
		table.insert(moves, { Gui = draft, Name = item.Name })
	end
end

local plan = "UI.LobbyScreen -> Drafts.LobbyScreen_LobyHUD; Drafts.LobbyScreen_LobbyHUDNew -> UI.LobbyScreen"
for _, move in moves do
	plan ..= "; Drafts." .. move.Gui.Name .. " -> UI." .. move.Name
end
if DRY then
	return "DRY RUN ok: would move " .. plan
end
local rec = CHS:TryBeginRecording("LobbyHUDNew swap")
local ok, err = pcall(function()
	local enabled, reset, order = outgoing.Enabled, outgoing.ResetOnSpawn, outgoing.DisplayOrder
	outgoing.Name = "LobbyScreen_LobyHUD"
	outgoing.Parent = drafts
	incoming.Enabled = enabled
	incoming.ResetOnSpawn = reset
	incoming.DisplayOrder = order
	incoming.Name = "LobbyScreen"
	incoming:SetAttribute("LiveSince", "2026-10-19")
	incoming.Parent = ui
	for _, move in moves do
		move.Gui.Enabled = false
		move.Gui.ResetOnSpawn = false
		move.Gui.Name = move.Name
		move.Gui:SetAttribute("LiveSince", "2026-10-19")
		move.Gui.Parent = ui
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "moved " .. plan

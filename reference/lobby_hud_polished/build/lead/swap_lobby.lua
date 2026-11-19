-- LobbyHUDNewPolished swap (2026-11-02, lead; reference/lobby_hud_polished/build/lead/CHANGES.md)
--   UI.LobbyScreen (Version "LobbyHUDNew")          -> Drafts.LobbyScreen_LobbyHUDNew  (LobbyHudNew.spec finds it there)
--   Drafts.LobbyScreen_Polished                     -> UI.LobbyScreen
--   UI.MatchmakingScreen (Version "MatchmakingBanner") -> Drafts.MatchmakingScreen_Banner
--   Drafts.MatchmakingScreen_V2 (Version "MatchingBar") -> UI.MatchmakingScreen
-- The incoming screens take the outgoing ones' Enabled / ResetOnSpawn / DisplayOrder, the listed live switches they
-- don't set themselves (LobbyScreen: SpawnAction + its note; MatchmakingScreen: Enabled, Dock), and LiveSince. The old
-- design's own switches (GooTrail, PhoneScale 1.2, VersionStyle, …) stay with it in Drafts. Every check runs before anything moves; one
-- ChangeHistory recording. DRY = true only checks. WITH_LOBBY / WITH_MATCH pick the pairs (each can go live on its own).
-- Undo: rollback.lua.
local DRY = false
local WITH_LOBBY = true
local WITH_MATCH = false
local TODAY = "2026-11-02"
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "no StarterGui.UI")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")
local PAIRS = {}
if WITH_LOBBY then
	local lobbyScreens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen
	assert(lobbyScreens:FindFirstChild("HudPolished") ~= nil, "LobbyScreen.HudPolished is not in Studio yet")
	assert(string.find(lobbyScreens.Source, "LobbyHUDNewPolished", 1, true) ~= nil, "the LobbyScreen dispatcher has no LobbyHUDNewPolished branch")
	table.insert(PAIRS, { Live = "LobbyScreen", Mark = "LobbyHUDNew", Incoming = "LobbyScreen_Polished", NewMark = "LobbyHUDNewPolished", Park = "LobbyScreen_LobbyHUDNew", Keep = { "SpawnAction", "SpawnActionNote" } })
end
if WITH_MATCH then
	table.insert(PAIRS, { Live = "MatchmakingScreen", Mark = "MatchmakingBanner", Incoming = "MatchmakingScreen_V2", NewMark = "MatchingBar", Park = "MatchmakingScreen_Banner", Keep = { "Enabled", "Dock" } })
end

local plan = {}
for _, p in PAIRS do
	local outgoing = ui:FindFirstChild(p.Live)
	local incoming = drafts:FindFirstChild(p.Incoming)
	assert(outgoing ~= nil and outgoing:IsA("ScreenGui") and outgoing:GetAttribute("Version") == p.Mark,
		"UI." .. p.Live .. " is not the expected one (Version " .. p.Mark .. ")")
	assert(incoming ~= nil and incoming:IsA("ScreenGui") and incoming:GetAttribute("Version") == p.NewMark,
		"Drafts." .. p.Incoming .. " is missing or not the expected one (Version " .. p.NewMark .. ")")
	assert(drafts:FindFirstChild(p.Park) == nil, "Drafts." .. p.Park .. " already exists")
	p.Out, p.In = outgoing, incoming
	local copied = {}
	for _, key in p.Keep do
		if outgoing:GetAttribute(key) ~= nil and incoming:GetAttribute(key) == nil then
			table.insert(copied, key)
		end
	end
	p.Copy = copied
	table.insert(plan, string.format("UI.%s -> Drafts.%s; Drafts.%s -> UI.%s (copies %s)", p.Live, p.Park, p.Incoming, p.Live,
		if #copied > 0 then table.concat(copied, ", ") else "no attributes"))
end
if DRY then
	return "DRY RUN ok:\n" .. table.concat(plan, "\n")
end

local rec = CHS:TryBeginRecording("LobbyHUDNewPolished swap")
local ok, err = pcall(function()
	for _, p in PAIRS do
		local outgoing, incoming = p.Out, p.In
		local enabled, reset, order = outgoing.Enabled, outgoing.ResetOnSpawn, outgoing.DisplayOrder
		for _, key in p.Copy do
			incoming:SetAttribute(key, outgoing:GetAttribute(key))
		end
		incoming:SetAttribute("LiveSince", TODAY)
		outgoing.Name = p.Park
		outgoing.Parent = drafts
		incoming.Enabled = enabled
		incoming.ResetOnSpawn = reset
		incoming.DisplayOrder = order
		incoming.Name = p.Live
		incoming.Parent = ui
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "swapped:\n" .. table.concat(plan, "\n")

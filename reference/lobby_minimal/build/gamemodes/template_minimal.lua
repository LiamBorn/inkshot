-- Lobby Minimal, lm-gamemodes, 2026-10-29: builds StarterGui.UI.Drafts.LobbyMinimal.GamemodesScreen (a Folder) > Minimal
-- with GamemodesMinimal.build (MinimalKit), Desktop layout. Refuses to overwrite: an existing one is renamed
-- GamemodesScreen_old first (destroy it after checking the new one). Asserts every anchor is 0.5, 0.5.
-- Record: reference/lobby_minimal/build/gamemodes/CHANGES.md
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Binder = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesMinimal)

local ui = StarterGui:WaitForChild("UI")
local drafts = ui:FindFirstChild("Drafts")
if drafts == nil then
	return "no StarterGui.UI.Drafts"
end
local recording = ChangeHistoryService:TryBeginRecording("Lobby Minimal: Gamemodes frame (lm-gamemodes)")
local ok, result = pcall(function()
	local lm = drafts:FindFirstChild("LobbyMinimal")
	if lm == nil then
		lm = Instance.new("Folder")
		lm.Name = "LobbyMinimal"
		lm.Parent = drafts
	end
	local old = lm:FindFirstChild("GamemodesScreen")
	if old ~= nil then
		local prev = lm:FindFirstChild("GamemodesScreen_old")
		if prev ~= nil then
			error("GamemodesScreen_old already exists: check and destroy it first")
		end
		old.Name = "GamemodesScreen_old"
	end
	local folder = Instance.new("Folder")
	folder.Name = "GamemodesScreen"
	folder:SetAttribute("Note", "Lobby Minimal (lm-gamemodes, 2026-10-29): the lead's swap moves Minimal into StarterGui.UI.GamemodesScreen")
	local root = Binder.build(folder)
	local objects, bad = 0, {}
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			objects += 1
			if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				table.insert(bad, d:GetFullName())
			end
		end
	end
	if root.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(bad, root:GetFullName())
	end
	if #bad > 0 then
		folder:Destroy()
		error("anchors not 0.5: " .. table.concat(bad, ", "))
	end
	folder.Parent = lm
	local counts = {}
	for _, d in root:GetDescendants() do
		counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
	end
	local parts = {}
	for k, v in counts do
		table.insert(parts, k .. " " .. v)
	end
	table.sort(parts)
	return ("built %s: %d GuiObjects (anchors 0.5 asserted); %s"):format(folder:GetFullName(), objects, table.concat(parts, ", "))
end)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
return if ok then result else ("FAILED: " .. tostring(result))

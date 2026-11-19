-- Lobby Minimal swap (2026-10-30): the minimal frames go live. Moves each draft's Minimal frame into its live
-- ScreenGui, the CrateOpenScreen ScreenGui into StarterGui.UI, and sets MinimalStyle.LobbyStyle = "Minimal".
-- Rollback: MinimalStyle:SetAttribute("LobbyStyle", "Current") (no move needed). Idempotent: skips what is done.
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local lm = ui.Drafts.LobbyMinimal
local out = {}
local rec = CHS:TryBeginRecording("Lobby Minimal swap")
local ok, err = pcall(function()
	for _, name in { "PassScreen", "GamemodesScreen", "InventoryScreen", "WeaponsScreen" } do
		local live = ui:FindFirstChild(name)
		local folder = lm:FindFirstChild(name)
		local frame = folder and folder:FindFirstChild("Minimal")
		if live and live:FindFirstChild("Minimal") then
			table.insert(out, name .. ": already has Minimal")
		elseif live and frame then
			frame.Parent = live
			table.insert(out, name .. ": Minimal moved in (" .. #frame:GetDescendants() .. " desc)")
		else
			table.insert(out, name .. ": SKIPPED (live " .. tostring(live ~= nil) .. ", draft " .. tostring(frame ~= nil) .. ")")
		end
	end
	local crate = lm:FindFirstChild("CrateOpenScreen")
	if ui:FindFirstChild("CrateOpenScreen") then
		table.insert(out, "CrateOpenScreen: already live")
	elseif crate then
		crate.Parent = ui
		table.insert(out, "CrateOpenScreen: moved to StarterGui.UI")
	end
	game.ReplicatedStorage.Shared.Config.MinimalStyle:SetAttribute("LobbyStyle", "Minimal")
	table.insert(out, "LobbyStyle = Minimal")
	local n = 0 for _, c in ui:GetChildren() do if c:IsA("ScreenGui") then n += 1 end end
	table.insert(out, "StarterGui.UI ScreenGuis: " .. n)
end)
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
if not ok then table.insert(out, "ERROR " .. tostring(err)) end
return table.concat(out, "\n")

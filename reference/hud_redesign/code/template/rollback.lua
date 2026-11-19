--!nocheck
--[[
	rollback.lua — undoes make_live.lua (HUD redesign): the pre-redesign screen goes back live.
	NOT RUN by the template helper (2026-10-11).

	  StarterGui.UI.GameplayHUDScreen (the redesign)        -> StarterGui.UI.Drafts.GameplayHUDScreen_Redesign
	  StarterGui.UI.Drafts.GameplayHUDScreen_PreRedesign    -> StarterGui.UI.GameplayHUDScreen   (Enabled = false)

	Refuses (changes nothing) when: not in Edit mode; the live screen isn't the redesign (Redesign ~= true);
	Drafts.GameplayHUDScreen_PreRedesign is missing or carries Redesign = true; Drafts.GameplayHUDScreen_Redesign
	already exists; or StarterGui.UI holds more than one GameplayHUDScreen. Both moves happen inside one pcall'd
	ChangeHistory recording; a failure half-way puts both screens back. Code-side rollback (M2's Redesign switch) is
	separate: the old screen has no Redesign attribute, so code that reads it falls back to today's behaviour.

		local rollback = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8871/rollback.lua"))()
		print(rollback({ DryRun = true }))
		print(rollback())
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local LIVE = "GameplayHUDScreen"
local DRAFT = "GameplayHUDScreen_Redesign"
local BACKUP = "GameplayHUDScreen_PreRedesign"

local function countNamed(parent: Instance, name: string): number
	local n = 0
	for _, child in parent:GetChildren() do
		if child.Name == name then
			n += 1
		end
	end
	return n
end

return function(options: { DryRun: boolean? }?)
	local opts = options or {}
	if RunService:IsRunning() then
		return "refused: Studio is in a playtest (Edit mode only)"
	end
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	if ui == nil or drafts == nil then
		return "refused: StarterGui.UI or StarterGui.UI.Drafts is missing"
	end
	if countNamed(ui, LIVE) ~= 1 then
		return string.format("refused: StarterGui.UI holds %d children named %s (expected exactly 1)", countNamed(ui, LIVE), LIVE)
	end
	local current = ui:FindFirstChild(LIVE)
	if not current:IsA("ScreenGui") or current:GetAttribute("Redesign") ~= true then
		return "refused: the live " .. LIVE .. " is not the redesign (no Redesign = true): nothing to roll back"
	end
	if countNamed(drafts, BACKUP) ~= 1 then
		return string.format("refused: StarterGui.UI.Drafts holds %d children named %s (expected exactly 1)", countNamed(drafts, BACKUP), BACKUP)
	end
	local backup = drafts:FindFirstChild(BACKUP)
	if not backup:IsA("ScreenGui") or backup:GetAttribute("Redesign") ~= nil then
		return "refused: Drafts." .. BACKUP .. " is not the pre-redesign screen (a ScreenGui without a Redesign attribute)"
	end
	if drafts:FindFirstChild(DRAFT) ~= nil then
		return "refused: StarterGui.UI.Drafts." .. DRAFT .. " already exists"
	end
	local plan = string.format(
		"swap back: UI.%s (redesign, %d descendants) -> Drafts.%s; Drafts.%s (%d descendants) -> UI.%s (Enabled=false)",
		LIVE,
		#current:GetDescendants(),
		DRAFT,
		BACKUP,
		#backup:GetDescendants(),
		LIVE
	)
	if opts.DryRun then
		return "dry run OK, would " .. plan
	end

	local okRec, recording = pcall(function()
		return ChangeHistoryService:TryBeginRecording("HudRedesignRollback")
	end)
	recording = if okRec then recording else nil
	local currentEnabled = current.Enabled
	local ok, problem = pcall(function()
		current.Name = DRAFT
		current.Enabled = false
		current.Parent = drafts
		backup.Name = LIVE
		backup.Enabled = false
		backup.Parent = ui
	end)
	if not ok then
		pcall(function()
			backup.Name = BACKUP
			backup.Parent = drafts
			current.Name = LIVE
			current.Parent = ui
			current.Enabled = currentEnabled
		end)
	end
	if recording ~= nil then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	if not ok then
		return "FAILED and restored: " .. tostring(problem)
	end
	local now = ui:FindFirstChild(LIVE)
	return string.format(
		"done: %s; UI.%s Redesign=%s Enabled=%s; recording=%s",
		plan,
		LIVE,
		tostring(now and now:GetAttribute("Redesign")),
		tostring(now and now.Enabled),
		if recording ~= nil then tostring(recording) else "none (TryBeginRecording returned nil)"
	)
end

--!nocheck
--[[
	make_live.lua — HUD redesign step M6: swap the redesign draft in as the live Gameplay HUD template.
	NOT RUN by the template helper (2026-10-11). Run it only after the user's OK, in Edit mode, with M2's
	GameplayScreen code (reads the screen's Redesign attribute) and the spec updates listed in NOTES.md in place.

	  StarterGui.UI.GameplayHUDScreen                   -> StarterGui.UI.Drafts.GameplayHUDScreen_PreRedesign
	  StarterGui.UI.Drafts.GameplayHUDScreen_Redesign   -> StarterGui.UI.GameplayHUDScreen   (Enabled = false, like the original)

	Refuses (changes nothing) when: not in Edit mode; the draft is missing or isn't the builder's (Redesign ~= true);
	the live screen already is a redesign; StarterGui.UI.Drafts.GameplayHUDScreen_PreRedesign already exists; or
	StarterGui.UI holds more than one GameplayHUDScreen. Both moves happen inside one pcall'd ChangeHistory recording;
	a failure half-way puts both screens back where they were. Nothing else is touched (no attribute, no property
	other than Name / Parent / Enabled).

		local makeLive = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8871/make_live.lua"))()
		print(makeLive({ DryRun = true }))   -- checks only
		print(makeLive())                    -- swaps
	Undo: rollback.lua (or Studio's undo while the recording is the last one).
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
	local live = ui:FindFirstChild(LIVE)
	if not live:IsA("ScreenGui") then
		return "refused: StarterGui.UI." .. LIVE .. " is not a ScreenGui"
	end
	if live:GetAttribute("Redesign") == true then
		return "refused: the live " .. LIVE .. " already carries Redesign = true (already swapped?)"
	end
	if countNamed(drafts, DRAFT) ~= 1 then
		return string.format("refused: StarterGui.UI.Drafts holds %d children named %s (expected exactly 1)", countNamed(drafts, DRAFT), DRAFT)
	end
	local draft = drafts:FindFirstChild(DRAFT)
	if not draft:IsA("ScreenGui") or draft:GetAttribute("Redesign") ~= true then
		return "refused: Drafts." .. DRAFT .. " is not the redesign draft (a ScreenGui with Redesign = true)"
	end
	if drafts:FindFirstChild(BACKUP) ~= nil then
		return "refused: StarterGui.UI.Drafts." .. BACKUP .. " already exists"
	end
	if draft:FindFirstChild("Screen") == nil then
		return "refused: the draft has no Screen frame"
	end
	local plan = string.format(
		"swap: %s (%d descendants) -> Drafts.%s; Drafts.%s (%d descendants) -> UI.%s (Enabled=false)",
		live:GetFullName(),
		#live:GetDescendants(),
		BACKUP,
		DRAFT,
		#draft:GetDescendants(),
		LIVE
	)
	if opts.DryRun then
		return "dry run OK, would " .. plan
	end

	local okRec, recording = pcall(function()
		return ChangeHistoryService:TryBeginRecording("HudRedesignMakeLive")
	end)
	recording = if okRec then recording else nil
	local liveEnabled = live.Enabled
	local ok, problem = pcall(function()
		live.Name = BACKUP
		live.Parent = drafts
		draft.Name = LIVE
		draft.Enabled = false
		draft.Parent = ui
	end)
	if not ok then
		-- put both back exactly where they were
		pcall(function()
			draft.Name = DRAFT
			draft.Parent = drafts
			live.Name = LIVE
			live.Parent = ui
			live.Enabled = liveEnabled
		end)
	end
	if recording ~= nil then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	if not ok then
		return "FAILED and restored: " .. tostring(problem)
	end
	local now = ui:FindFirstChild(LIVE)
	local backup = drafts:FindFirstChild(BACKUP)
	return string.format(
		"done: %s; UI.%s Redesign=%s Enabled=%s; Drafts.%s Redesign=%s; recording=%s",
		plan,
		LIVE,
		tostring(now and now:GetAttribute("Redesign")),
		tostring(now and now.Enabled),
		BACKUP,
		tostring(backup and backup:GetAttribute("Redesign")),
		if recording ~= nil then tostring(recording) else "none (TryBeginRecording returned nil)"
	)
end

-- Match end build, helper D (2026-10-09): StarterGui.UI.Drafts.MVPWinnerScreen, Title and Score widened to the right
-- (left edge kept) and left-aligned, so real names and match scores keep the design's text height. The import
-- fitted the boxes to the sample texts: at 1080p "Score: 2,350" drew at 68 of 87 px and "Score: 12,450" at 64 in the
-- 329 px box; a 20-character name at 42 px in the 574 px box. Now: Score 560 px (every score up to 99,999 at
-- 87 px, and 100,000), Title 746 px (names up to about 13 characters at full size; longer ones shrink less). The samples look the
-- same (they were centred in boxes that fit them, so left alignment moves them < 7 px). The old Size / Position /
-- alignment are kept in WasSize / WasPosition / WasAlignment for a rollback. Idempotent. Run in Edit mode.
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local mvp = game.StarterGui.UI.Drafts.MVPWinnerScreen.Screen.MVP
local WIDTHS = { Title = 0.6448, Score = 0.4840 } -- of the MVP group: 746 / 560 px at 1080p
local NOTES = {
	Title = "MVP: <name> (MvpWinnerScreen sets it). Widened to the right and left-aligned for real names (helper D, 2026-10-09; was WasSize / WasPosition, centred)",
	Score = "Score: <n> counting up (MvpWinnerScreen). Widened to the right and left-aligned for real match scores, e.g. Score: 12,450 (helper D, 2026-10-09; was WasSize / WasPosition, centred)",
}

local recording = ChangeHistoryService:TryBeginRecording("MatchEndD MVP text boxes")
local out = {}
local ok, err = pcall(function()
	for name, width in WIDTHS do
		local frame = mvp[name]
		if frame:GetAttribute("WasSize") == nil then
			frame:SetAttribute("WasSize", frame.Size)
			frame:SetAttribute("WasPosition", frame.Position)
			frame:SetAttribute("WasAlignment", frame.Text.TextXAlignment.Name)
		end
		local was: UDim2 = frame:GetAttribute("WasSize")
		local wasPosition: UDim2 = frame:GetAttribute("WasPosition")
		local left = wasPosition.X.Scale - was.X.Scale / 2
		frame.Size = UDim2.new(width, 0, was.Y.Scale, was.Y.Offset)
		frame.Position = UDim2.new(left + width / 2, 0, wasPosition.Y.Scale, wasPosition.Y.Offset)
		for _, labelName in { "Shadow", "Text" } do
			frame[labelName].TextXAlignment = Enum.TextXAlignment.Left
		end
		frame:SetAttribute("Note", NOTES[name])
		frame:SetAttribute("MatchEndD", true)
		table.insert(out, string.format("%s: size %.4f -> %.4f, x %.4f -> %.4f (left edge %.4f)", name, was.X.Scale, width, wasPosition.X.Scale, left + width / 2, left))
	end
end)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
return if ok then table.concat(out, "\n") else "failed: " .. tostring(err)

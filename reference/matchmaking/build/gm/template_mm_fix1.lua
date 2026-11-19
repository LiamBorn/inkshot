-- template_mm_fix1.lua — mm-gm (2026-10-20): the SEARCHING chips were sized for TextSize 13.8, but G6's 13.8 px is the
-- CSS em; Roblox TextSize is the line height (Montserrat ~1.219 em, the ARCADE label's 15.9 px box holds Figma's 13 px).
-- Re-sizes every SearchChip for a 13.8 px em: text measured at TextSize 13.8 x 1.219, + 0.2 px letter spacing x 13,
-- + 2 x 8 px padding; the label box 16.8 / 22 of the chip. Position stays (10, 11) of the card.
local TextService = game:GetService("TextService")
local CHS = game:GetService("ChangeHistoryService")
local gui = game:GetService("StarterGui").UI.GamemodesScreen
local screen = gui.Screen
local LINE = 1.219
local params = Instance.new("GetTextBoundsParams")
params.Text = "SEARCHING 0:00"
params.Font = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
params.Size = 13.8 * LINE
params.Width = 10000
local textW = TextService:GetTextBoundsAsync(params).X + 0.2 * 13
local CHIP_W = math.ceil(textW + 16)
local LABEL_H = 13.8 * LINE / 22
local out = { string.format("text %.1f -> chip %d x 22, label height %.4f", textW, CHIP_W, LABEL_H) }
local recording = CHS:TryBeginRecording("mm-gm SEARCHING chip size")
for _, sectionName in { "Competitive", "Arcade" } do
	local section = screen[sectionName]
	for _, button in section:GetChildren() do
		local chip = button:FindFirstChild("SearchChip")
		if chip ~= nil then
			local cw = button.Size.X.Scale * section.Size.X.Scale * 1920
			local ch = button.Size.Y.Scale * section.Size.Y.Scale * 1080
			chip.Position = UDim2.fromScale((10 + CHIP_W / 2) / cw, (11 + 11) / ch)
			chip.Size = UDim2.fromScale(CHIP_W / cw, 22 / ch)
			local label = chip:FindFirstChild("Label")
			if label ~= nil then
				label.Size = UDim2.fromScale((CHIP_W - 16) / CHIP_W, LABEL_H)
			end
			table.insert(out, string.format("%s chip %.4f x %.4f at %.4f, %.4f", button.Name, chip.Size.X.Scale, chip.Size.Y.Scale, chip.Position.X.Scale, chip.Position.Y.Scale))
		end
	end
end
if recording ~= nil then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return table.concat(out, "\n")

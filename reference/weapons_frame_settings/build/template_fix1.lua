-- Weapons Frame & Settings, fix 1 (2026-11-07, after the first live playtest; CHANGES.md here). On the LIVE
-- UI.GameplayHUDScreen (Version FinalV3):
--   1. KeyBar takes back the old row's box exactly (Position / Size / aspect of the parked FinalV2's KeyBar: 601.3 x 31
--      design px, right edge x 1883): a 720 px box shrank around its centre on screens wider than 16:9 and put the row's
--      right edge ~10 px left of the old one. Each hint button is now its pill's box (31 px); the key letter and the label
--      sit at their Figma place relative to the pill (Trythis.Pills, pill heights from the centre line); wider rows run
--      past the box's left edge (nothing clips). DesignW = the old width, DesignH = 31.
--   2. Each name gradient keeps its authored keys as attribute FitBase (GameplayHUDNew.fitGradient reads them there).
local TextService = game:GetService("TextService")
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
local classic = UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV2")
assert(live ~= nil and live:GetAttribute("Version") == "FinalV3", "the live template is not FinalV3")
assert(classic ~= nil, "no parked Drafts.GameplayHUDScreen_FinalV2")
local bar = live.Screen.KeyBar
local old = classic.Screen.KeyBar
local K = 31 / 26
local P = { PillY = 23, PillH = 26, KeyY = 20.7, KeyTs = 39.6, LabelY = 24, LabelTs = 17.3, KeyGap = 4, MinW = 120, PadR = 16, Gap = 16 }
local BAR_W = old.Size.X.Scale * 1920
local BAR_H = old.Size.Y.Scale * 1080
local rec = CHS:TryBeginRecording("Weapons Frame & Settings fix 1")
bar.Position = old.Position
bar.Size = old.Size
bar:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio = old:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio
bar:SetAttribute("DesignW", BAR_W)
bar:SetAttribute("DesignH", BAR_H)
local function width(text: string, size: number): number
	return TextService:GetTextSize(text, math.ceil(size), Enum.Font.FredokaOne, Vector2.new(4096, 4096)).X
end
local ROWS = { { "SettingsBtn", "K", "Settings" }, { "BoardBtn", "TAB", "Leaderboard" }, { "GrenadeBtn", "G", "Grenade" }, { "LobbyBtn", "L", "Lobby" } }
local right = BAR_W
local layout = {}
for index = #ROWS, 1, -1 do
	local row = ROWS[index]
	local keyW, labelW = width(row[2], P.KeyTs), width(row[3], P.LabelTs)
	local labelX = keyW + P.KeyGap
	local w = math.max(P.MinW, labelX + labelW + 2 + P.PadR) * K
	layout[index] = { Centre = right - w / 2, W = w, KeyW = (keyW + 6) * K, LabelX = labelX * K, LabelW = (labelW + 2) * K }
	right -= w + P.Gap * K
end
local barLeft = (old.Position.X.Scale - old.Size.X.Scale / 2) * 1920
local barTop = (old.Position.Y.Scale - old.Size.Y.Scale / 2) * 1080
local out = {}
for index, row in ROWS do
	local button = bar:FindFirstChild(row[1])
	local L = layout[index]
	local w = L.W
	button.Position = UDim2.fromScale(L.Centre / BAR_W, 0.5)
	button.Size = UDim2.fromScale(w / BAR_W, 1)
	button:SetAttribute("DW", w)
	button:SetAttribute("DH", BAR_H)
	button:SetAttribute("DX", barLeft + L.Centre - w / 2)
	button:SetAttribute("DY", barTop)
	local pill = button.Pill
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromScale(1, 1)
	local cap = button.Keycap
	cap.Position = UDim2.fromScale(L.KeyW / 2 / w, 0.5 + (P.KeyY - P.PillY) / P.PillH)
	cap.Size = UDim2.fromScale(L.KeyW / w, P.KeyTs / P.PillH)
	local label = button.Label
	label.Position = UDim2.fromScale((L.LabelX + L.LabelW / 2) / w, 0.5 + (P.LabelY - P.PillY) / P.PillH)
	label.Size = UDim2.fromScale(L.LabelW / w, P.LabelTs / P.PillH)
	table.insert(out, string.format("%s x %.1f-%.1f", row[1], barLeft + L.Centre - w / 2, barLeft + L.Centre + w / 2))
end
local fit = 0
for _, state in live.Screen.GunSlots.WeaponName:GetChildren() do
	local g = state:FindFirstChild("Text") and state.Text:FindFirstChild("Text") and state.Text.Text:FindFirstChildOfClass("UIGradient")
	if g then
		g:SetAttribute("FitBase", g.Color)
		fit += 1
	end
end
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return string.format("KeyBar = the old box (%.1f x %.1f, right edge %.1f); %s | FitBase on %d gradients", BAR_W, BAR_H, barLeft + BAR_W, table.concat(out, "; "), fit)

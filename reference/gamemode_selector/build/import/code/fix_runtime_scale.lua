-- gs-import fix (lead's runtime-scale review, 2026-11-13 ~23:00Z) on StarterGui.UI.Drafts.GamemodesScreen_Selector:
--  * UiScreens' UiScale.Attach sets UIStroke.Thickness = BaseThickness × f (and UIShadow from BaseBlur / BaseOffset);
--    the Board's UIScale "Fit" scales its descendants by f too, so strokes / shadows under the Board would get f².
--    Remove the Base* attributes under Screen.Board (keep their 1920 × 1080 values; the UIScale scales them once).
--    STRIP_SHADOWS = whether a UIScale scales UIShadow (shadow_test.lua decides).
--  * TextSize keeps whole numbers: CTF title 45, TDM / FFA titles 37, subtitles 18, header 25, chips 16.
--  * Outside the Board (CloseX under Screen; the Backdrop has no strokes / shadows) the Base* attributes stay.
local STRIP_SHADOWS = __STRIP_SHADOWS__
local gui = game.StarterGui.UI.Drafts.GamemodesScreen_Selector
local board = gui.Screen.Board
local before = {}
local function sizesOf(frame: Instance): string
	local t = {}
	for _, l in frame:GetChildren() do
		if l:IsA("TextLabel") then table.insert(t, l.Name .. "=" .. l.TextSize) end
	end
	return table.concat(t, ",")
end
local cards = board.Content.Cards
before.CTF = sizesOf(cards.CaptureTheFlagCard:FindFirstChild("Text").Title)
before.TDM = sizesOf(cards.TeamDeathmatchCard:FindFirstChild("Text").Title)
before.Sub = sizesOf(cards.TeamDeathmatchCard:FindFirstChild("Text").Subtitle)
before.Header = sizesOf(board.Content.Header.Label)
local n = { strokes = 0, shadowsStripped = 0, shadowsKept = 0 }
for _, d in board:GetDescendants() do
	if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") ~= nil then
		d:SetAttribute("BaseThickness", nil)
		n.strokes += 1
	elseif d.ClassName == "UIShadow" then
		if STRIP_SHADOWS then
			for _, a in { "BaseBlur", "BaseOffset", "BaseSpread" } do
				d:SetAttribute(a, nil)
			end
			n.shadowsStripped += 1
		else
			n.shadowsKept += 1
		end
	end
end
local function setSize(frame: Instance, size: number)
	for _, l in frame:GetChildren() do
		if l:IsA("TextLabel") then l.TextSize = size end
	end
end
for _, c in cards:GetChildren() do
	if c:IsA("GuiButton") then
		local t = c:FindFirstChild("Text")
		setSize(t.Title, if c.Name == "CaptureTheFlagCard" then 45 else 37)
		setSize(t.Subtitle, 18)
		for _, chip in { t.ArcadeChip, t.SearchChip, t.FoundChip } do
			setSize(chip, 16)
		end
	end
end
setSize(board.Content.Header.Label, 25)
-- what still carries Base* attributes anywhere in the gui
local left = {}
for _, d in gui:GetDescendants() do
	for _, a in { "BaseThickness", "BaseBlur", "BaseOffset", "BaseSpread" } do
		if d:GetAttribute(a) ~= nil then
			table.insert(left, d.Parent.Name .. "." .. d.ClassName .. ":" .. a)
		end
	end
end
gui:SetAttribute("Built", (gui:GetAttribute("Built") or "") .. " | 23:xxZ: no Base* attrs under Board, whole TextSizes")
return string.format("strokes stripped %d, shadows stripped %d, shadows kept %d | before: CTF %s; TDM %s; Sub %s; Header %s | after: 45 / 37 / 18 / 25 / 16 | Base* left: %s | descendants %d",
	n.strokes, n.shadowsStripped, n.shadowsKept, before.CTF, before.TDM, before.Sub, before.Header, table.concat(left, ", "), #gui:GetDescendants())

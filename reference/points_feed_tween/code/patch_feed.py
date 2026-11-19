#!/usr/bin/env python3
"""Points feed entrance like the user's reference video 3 + no clipping (2026-10-08).
received/CombatTextScreen.lua -> CombatTextScreen.lua.

- the kill line decodes left to right (white letters, a few dark flickering ones ahead, the rest not drawn yet:
  MaxVisibleGraphemes on the full laid-out text, so the scaled text never changes size), a yellow flash + pop on
  the number, no slam
- the bonus rows pop in one after another (0.045 s apart) and decode too; the number counts up from the start
- labels never grow past the feed's MaxRight attribute (their text scales down instead): no clipping
"""
import pathlib
import sys

HERE = pathlib.Path(__file__).parent
src = (HERE / "received" / "CombatTextScreen.lua").read_text()


def sub(old: str, new: str, count: int = 1):
    global src
    found = src.count(old)
    if found != count:
        sys.exit(f"expected {count} x {old[:70]!r}, found {found}")
    src = src.replace(old, new)


# header
sub(
    '''KillRow "+5p  Eliminated <name>" on the slime splash, BonusRow1-2 "+3p Headshot" / "+5p
	                  Dominating!" when earned. The splash wipes in from the left, the line slams in, the bonus rows
	                  drop in one after another, then the top number counts up to the total; it holds and fades
	                  (reference video 2). A new splat starts it over.''',
    '''KillRow "+5p  Eliminated <name>" on the slime splash, BonusRow1-2 "+3p Headshot" / "+5p
	                  Dominating!" when earned. (2026-10-08, the user's reference video 3) The line decodes left to
	                  right as the splash wipes in (white letters, a few dark flickering ones ahead of them), the
	                  number flashes yellow and pops, the bonus rows pop in one after another and decode too, and
	                  the top number counts up to the total from the start; it holds and fades. A new splat starts
	                  it over. A label never reaches past the MaxRight attribute (its row's, else the feed's; feed widths
	                  from the feed's left edge; its text scales down instead), so a long name can't run into
	                  Settings, the gun list or off screen.''',
)

# types: FeedRow
sub(
    '''type FeedRow = {
	Row: GuiObject,
	Home: UDim2,
	Points: Instance?,
	Label: Instance?,
	LabelHome: UDim2?,
	LabelText: string,
	Faders: { Fader },
}''',
    '''type FeedRow = {
	Row: GuiObject,
	Home: UDim2,
	Points: Instance?,
	Label: Instance?,
	LabelHome: UDim2?,
	LabelText: string,
	Faders: { Fader },
	-- (2026-10-08) the decoding label: its plain text, split in graphemes, how many are drawn, and its widest box
	Text: string,
	Graphemes: { string },
	Drawn: string, -- what the label shows now ("" = not written yet)
	MaxWidth: number?, -- the label's widest box (its parent's widths): its right edge at the feed's MaxRight
	PointsColor: Color3?, -- the number's authored colour (it flashes yellow)
	Popped: boolean, -- this row's pop played (bonus rows pop as they come in)
}''',
)

# tunables
sub(
    '''CombatTextScreen.FeedHold = 3.4 -- s the points feed stays (from its start)
CombatTextScreen.FeedFade = 0.35
''',
    '''CombatTextScreen.FeedHold = 3.4 -- s the points feed stays (from its start)
CombatTextScreen.FeedFade = 0.35
-- (2026-10-08, the user's reference video 3) the entrance
CombatTextScreen.FeedReveal = 0.2 -- s the kill line takes to decode, left to right (the splash wipes in with it)
CombatTextScreen.FeedRowStart = 0.1 -- s before the first bonus row pops in
CombatTextScreen.FeedRowGap = 0.045 -- s between the bonus rows
CombatTextScreen.FeedRowReveal = 0.12 -- s a bonus row takes to decode
CombatTextScreen.FeedCount = 0.6 -- s the top number counts up (from the start)
CombatTextScreen.FeedMaxRight = 1.2 -- default for the feed's MaxRight attribute (feed widths from its left edge)
local REVEAL_DARK = 3 -- letters ahead of the white ones, still dark (decoding)
local DARK_INKS = { Color3.fromRGB(10, 7, 18), Color3.fromRGB(64, 58, 92) } -- they flicker between these
local FLASH_COLOR = Color3.fromRGB(255, 226, 64) -- the number's flash as the line comes in
local FLASH_TIME = 0.18
''',
)

# helpers after easeOut
sub(
    '''local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end
''',
    '''local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function escapeRich(text: string): string
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

local function graphemesOf(text: string): { string }
	local list: { string } = {}
	for first, last in utf8.graphemes(text) do
		table.insert(list, string.sub(text, first, last))
	end
	return list
end

-- `node`'s left edge and width in `root` widths (scale sizes; anchors honoured).
local function spanIn(root: Instance, node: Instance): (number, number)
	local chain: { GuiObject } = {}
	local current: Instance? = node
	while current ~= nil and current ~= root do
		if current:IsA("GuiObject") then
			table.insert(chain, 1, current)
		end
		current = current.Parent
	end
	local left, width = 0, 1
	for _, item in chain do
		local w = item.Size.X.Scale * width
		left += item.Position.X.Scale * width - w * item.AnchorPoint.X
		width = w
	end
	return left, width
end

--[[
	(2026-10-08, the user's reference video 3) Draws a row's label decoding: `shown` letters in their authored white,
	the next REVEAL_DARK dark (flickering with `tick`), the rest not drawn. The whole text stays laid out (only
	MaxVisibleGraphemes changes), so the scaled text keeps its size while it decodes. `shown` >= the length = done.
]]
local function drawLabel(row: FeedRow, shown: number, tick: number)
	local label = row.Label
	if label == nil then
		return
	end
	local count = #row.Graphemes
	local done = shown >= count
	local key = if done then "done" else string.format("%d|%d", shown, tick % 2)
	if key == row.Drawn then
		return
	end
	row.Drawn = key
	local visible = if done then -1 else math.min(shown + REVEAL_DARK, count)
	local plain = escapeRich(row.Text)
	for _, child in label:GetChildren() do
		if not child:IsA("TextLabel") then
			continue
		end
		child.RichText = true
		if child.Name == "Text" and not done then
			local parts = table.create(count)
			for index, grapheme in row.Graphemes do
				local text = escapeRich(grapheme)
				if index > shown and index <= shown + REVEAL_DARK then
					local ink = DARK_INKS[((index + tick) % 2) + 1]
					text = string.format('<font color="#%s">%s</font>', ink:ToHex(), text)
				end
				parts[index] = text
			end
			child.Text = table.concat(parts)
		else
			child.Text = plain
		end
		child.MaxVisibleGraphemes = visible
	end
end

-- Sets a row's label text (plain; drawn hidden until it decodes).
local function setRowText(row: FeedRow, text: string)
	row.Text = text
	row.Graphemes = graphemesOf(text)
	row.Drawn = ""
	drawLabel(row, 0, 0)
end
''',
)

# feedRow: new fields
sub(
    '''	local points = Ui.find(row, "Points") or Ui.find(row, "Line.Points")
	local label = Ui.gui(row, "Label") or Ui.gui(row, "Line.Label")
	return {
		Row = row,
		Home = row.Position,
		Points = points,
		Label = label,
		LabelHome = if label ~= nil then label.Size else nil,
		LabelText = Ui.getText(label),
		Faders = fadersOf(row),
	}
end''',
    '''	local points = Ui.find(row, "Points") or Ui.find(row, "Line.Points")
	local label = Ui.gui(row, "Label") or Ui.gui(row, "Line.Label")
	local text = Ui.getText(label)
	local pointsText = Ui.textLabel(points)
	-- (2026-10-08) the label's widest box: its right edge at the feed's MaxRight (feed widths from its left edge)
	local maxWidth: number? = nil
	local feedRoot = row.Parent
	if label ~= nil and feedRoot ~= nil and label.Parent ~= nil then
		-- a row's own MaxRight (a row level with something on the right) wins over the feed's
		local maxRight = row:GetAttribute("MaxRight") or feedRoot:GetAttribute("MaxRight")
		local limit = if type(maxRight) == "number" then maxRight else CombatTextScreen.FeedMaxRight
		local parentLeft, parentWidth = spanIn(feedRoot, label.Parent :: Instance)
		local labelLeft = label.Position.X.Scale - label.Size.X.Scale * label.AnchorPoint.X
		if parentWidth > 0 then
			maxWidth = math.max(label.Size.X.Scale, (limit - parentLeft) / parentWidth - labelLeft)
		end
	end
	return {
		Row = row,
		Home = row.Position,
		Points = points,
		Label = label,
		LabelHome = if label ~= nil then label.Size else nil,
		LabelText = text,
		Faders = fadersOf(row),
		Text = text,
		Graphemes = graphemesOf(text),
		Drawn = "",
		MaxWidth = maxWidth,
		PointsColor = if pointsText ~= nil then pointsText.TextColor3 else nil,
		Popped = false,
	}
end''',
)

# constructor: no slam (keep the UIScale at 1)
sub(
    '''			Line = line,
			LineScale = if line ~= nil then Ui.scaleOf(line, "FeedSlam") else nil,''',
    '''			Line = line,
			LineScale = nil, -- (2026-10-08) no slam: the line decodes in place (reference video 3)''',
)

# fitLabel: cap + decode text
sub(
    '''local function fitLabel(row: FeedRow, text: string): number
	local label = row.Label
	local home = row.LabelHome
	Ui.setText(label, text)
	if label == nil or home == nil or row.LabelText == "" then
		return 0
	end
	local ratio = math.clamp(textWidth(text) / textWidth(row.LabelText), 0.25, 2.5)
	local width = home.X.Scale * ratio''',
    '''local function fitLabel(row: FeedRow, text: string): number
	local label = row.Label
	local home = row.LabelHome
	setRowText(row, text)
	if label == nil or home == nil or row.LabelText == "" then
		return 0
	end
	local ratio = math.clamp(textWidth(text) / textWidth(row.LabelText), 0.25, 2.5)
	-- (2026-10-08) never past the feed's MaxRight: a longer text scales down in the box instead
	local width = math.min(home.X.Scale * ratio, row.MaxWidth or math.huge)''',
)

# OnKill: reset pops, flash pop
sub(
    '''	local kill = feed.Kill
	if kill ~= nil then
		Ui.setText(kill.Points, pointsText(reward.Splat))
		local grow = fitLabel(kill, KillRewards.Labels.Splat .. " " .. victimName)''',
    '''	local kill = feed.Kill
	if kill ~= nil then
		Ui.setText(kill.Points, pointsText(reward.Splat))
		kill.Popped = false
		local grow = fitLabel(kill, KillRewards.Labels.Splat .. " " .. victimName)''',
)
sub(
    '''		if line ~= nil then
			count += 1
			Ui.setText(row.Points, pointsText(line.Amount))
			fitLabel(row, line.Label)
			fade(row.Faders, 1)
		end''',
    '''		if line ~= nil then
			count += 1
			Ui.setText(row.Points, pointsText(line.Amount))
			fitLabel(row, line.Label)
			fade(row.Faders, 1)
			row.Popped = false
			row.Row.Position = row.Home
		end''',
)
# OnAssist
sub(
    '''	if kill ~= nil then
		Ui.setText(kill.Points, pointsText(reward.Total))
		local grow = fitLabel(kill, KillRewards.Labels.Assist)''',
    '''	if kill ~= nil then
		Ui.setText(kill.Points, pointsText(reward.Total))
		kill.Popped = false
		local grow = fitLabel(kill, KillRewards.Labels.Assist)''',
)

# stepFeed body: rebuild the entrance
start = src.index('''	local out = if t > outAt then (t - outAt) / CombatTextScreen.FeedFade else 0
	-- the splash wipes in from the left (0-0.16 s)''')
end = src.index('''------------------------------------------------------------------------------------------------
-- Frame loop''')
src = src[:start] + '''	local out = if t > outAt then (t - outAt) / CombatTextScreen.FeedFade else 0
	local reveal = CombatTextScreen.FeedReveal
	local tick = math.floor(t * 30) -- the decoding letters' flicker
	-- (2026-10-08, the user's reference video 3) the splash wipes in from the left while the line decodes
	local kill = feed.Kill
	local art, home = feed.Art, feed.ArtHome
	if art ~= nil and home ~= nil and t < reveal + 0.1 then
		-- a share of the splash's width, its left edge where the designer put it
		local share = if reduced then 1 else 0.08 + 0.92 * easeOut(t / reveal)
		local width = feed.ArtWidth * share
		local left = home.Position.X.Scale - home.Size.X.Scale / 2
		art.Size = UDim2.new(width, 0, home.Size.Y.Scale, home.Size.Y.Offset)
		art.Position = UDim2.new(left + width / 2, 0, home.Position.Y.Scale, home.Position.Y.Offset)
	end
	if kill ~= nil then
		-- the kill row is there at once (no slam): its label decodes left to right
		local appear = if reduced then 1 else math.clamp(t / 0.04, 0, 1)
		fade(kill.Faders, math.max(1 - appear, out))
		local u = if reduced then 1 else math.clamp(t / reveal, 0, 1)
		drawLabel(kill, if u >= 1 then math.huge else math.floor(#kill.Graphemes * u), tick)
		-- the number flashes yellow and pops as the line comes in
		local points = kill.Points
		if not kill.Popped then
			kill.Popped = true
			if points ~= nil and points:IsA("GuiObject") and not reduced then
				Ui.pop(points, 1.35, 0.25)
			end
		end
		if kill.PointsColor ~= nil then
			local flash = if reduced then 1 else math.clamp(t / FLASH_TIME, 0, 1)
			Ui.setTextColor(points, if flash >= 1 then kill.PointsColor :: Color3 else FLASH_COLOR:Lerp(kill.PointsColor :: Color3, flash))
		end
	end
	-- the bonus rows pop in one after another, decoding too
	local shownRows = 0
	for _, row in feed.Bonus do
		if not row.Row.Visible then
			continue
		end
		shownRows += 1
		local start = CombatTextScreen.FeedRowStart + CombatTextScreen.FeedRowGap * (shownRows - 1)
		local appear = if reduced then 1 elseif t >= start then math.clamp((t - start) / 0.05, 0, 1) else 0
		fade(row.Faders, math.max(1 - appear, out))
		local u = if reduced then 1 else math.clamp((t - start) / CombatTextScreen.FeedRowReveal, 0, 1)
		drawLabel(row, if u >= 1 then math.huge else math.floor(#row.Graphemes * u), tick)
		if t >= start and not row.Popped then
			row.Popped = true
			local points = row.Points
			if points ~= nil and points:IsA("GuiObject") and not reduced then
				Ui.pop(points, 1.3, 0.2)
			end
		end
	end
	-- the top number counts up to the total from the start
	if kill ~= nil and feed.Total > feed.From then
		local u = if reduced then 1 else math.clamp((t - 0.04) / CombatTextScreen.FeedCount, 0, 1)
		local eased = 1 - (1 - u) * (1 - u)
		local value = math.floor(feed.From + (feed.Total - feed.From) * eased + 0.5)
		if value ~= feed.Shown then
			feed.Shown = value
			Ui.setText(kill.Points, pointsText(value))
			if u >= 1 and kill.Points ~= nil and (kill.Points :: Instance):IsA("GuiObject") and not reduced then
				Ui.pop(kill.Points :: GuiObject, 1.25, 0.2)
			end
		end
	end
end

''' + src[end:]

# Inspect: plain texts
sub(
    '''				table.insert(bonus, Ui.getText(row.Points) .. " " .. Ui.getText(row.Label))''',
    '''				table.insert(bonus, Ui.getText(row.Points) .. " " .. row.Text)''',
)
sub(
    '''		FeedLabel = if feed ~= nil and feed.Kill ~= nil then Ui.getText((feed.Kill :: FeedRow).Label) else nil,''',
    '''		FeedLabel = if feed ~= nil and feed.Kill ~= nil then (feed.Kill :: FeedRow).Text else nil,
		-- (2026-10-08) how far the kill line has decoded (-1 = all of it) and where its label ends (feed widths)
		FeedReveal = if feed ~= nil and feed.Kill ~= nil and (feed.Kill :: FeedRow).Label ~= nil
			then (Ui.textLabel((feed.Kill :: FeedRow).Label) :: TextLabel).MaxVisibleGraphemes
			else nil,''',
)

(HERE / "CombatTextScreen.lua").write_text(src)
print("ok", len(src))

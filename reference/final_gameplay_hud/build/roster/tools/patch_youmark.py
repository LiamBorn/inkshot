"""Turns the roster's ▼ glyph into the drawn 18 x 12 triangle (two gradient-cut halves over a dark copy)."""
import sys

p = sys.argv[1]
s = open(p, encoding="utf-8").read()


def rep(old, new):
    global s
    assert s.count(old) == 1, (old[:90], s.count(old))
    s = s.replace(old, new)


rep('''local function buildYouMark(authored: boolean): TextLabel
	local you = make("TextLabel", {
		Name = "YouMark",
		AnchorPoint = HALF,
		BackgroundTransparency = 1,
		FontFace = FONT,
		Text = "▼",
		TextScaled = true,
		TextColor3 = GOLD,
		ZIndex = 21,
	})
	stroke(you, 1.2, OUTLINE)
	if not authored then
		mark(you)
	end
	return you
end''', '''-- a downward triangle filling its box: two halves cut by hard UIGradient steps (a gradient's rotation works in the
-- frame's own 0..1 space, so +-45 deg runs corner to corner on any shape)
local CUT_LEFT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 1),
	NumberSequenceKeypoint.new(0.501, 0),
	NumberSequenceKeypoint.new(1, 0),
})
local CUT_RIGHT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.499, 0),
	NumberSequenceKeypoint.new(0.5, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local function triangle(name: string, color: Color3, transparency: number, z: number): Frame
	local box = make("Frame", { Name = name, AnchorPoint = HALF, BackgroundTransparency = 1, ZIndex = z })
	for _, side in { "Left", "Right" } do
		local left = side == "Left"
		local half = make("Frame", {
			Name = side,
			AnchorPoint = HALF,
			Position = UDim2.fromScale(if left then 0.25 else 0.75, 0.5),
			Size = UDim2.fromScale(0.5, 1),
			BackgroundColor3 = color,
			BackgroundTransparency = transparency,
			BorderSizePixel = 0,
			ZIndex = z,
		}, box)
		make("UIGradient", { Rotation = if left then -45 else 45, Transparency = if left then CUT_LEFT else CUT_RIGHT }, half)
	end
	return box
end

-- (D7, preview .you) the yellow 18 x 12 triangle over your card, with its dark edge (a 0.5 px hairline and a hard shadow
-- 1.5 px down, 80 %); the YouMark box (22 x 16) holds both
local function buildYouMark(authored: boolean): Frame
	local you = make("Frame", { Name = "YouMark", AnchorPoint = HALF, BackgroundTransparency = 1, ZIndex = 21 })
	local w, h = 22, 16
	local edge = triangle("Edge", SHADOW, 0.2, 1)
	edge.Position = UDim2.fromScale(0.5, 0.5 + 1.5 / h)
	edge.Size = UDim2.fromScale(19 / w, 13 / h)
	edge.Parent = you
	local fill = triangle("Fill", GOLD, 0, 2)
	fill.Position = UDim2.fromScale(0.5, 0.5)
	fill.Size = UDim2.fromScale(18 / w, 12 / h)
	fill.Parent = you
	if not authored then
		mark(you)
	end
	return you
end''')

# the marker's box: the triangle + its edge (22 x 16 frame px)
rep('''	-- the 18 px wide marker: the ▼ glyph fills about 0.6 of its box's width (measured in Studio, 2026-10-21)
	setSize(you, 30 * Roster.Scale / r.W, 25 * Roster.Scale / r.H)''', '''	setSize(you, 22 * Roster.Scale / r.W, 16 * Roster.Scale / r.H)''')
rep('''	local label = if you:IsA("TextLabel") then you else nil
	if label ~= nil then
		local color = Roster.filter(GOLD, card.Grey)
		if label.TextColor3 ~= color then
			label.TextColor3 = color
		end
	end''', '''	-- yellow, greyed with your card when you're splatted: the triangle's fill halves (or a ▼ label's text)
	local color = Roster.filter(GOLD, card.Grey)
	local fill = you:FindFirstChild("Fill")
	if fill ~= nil then
		for _, half in fill:GetChildren() do
			if half:IsA("Frame") and half.BackgroundColor3 ~= color then
				half.BackgroundColor3 = color
			end
		end
	elseif you:IsA("TextLabel") and you.TextColor3 ~= color then
		you.TextColor3 = color
	end''')
# the baked marker's box
rep('''	place(you, Roster.slotX(Roster.Slots, Roster.Slots), Roster.CardY - Roster.CardSize / 2 - 2, 30, 25)''',
    '''	place(you, Roster.slotX(Roster.Slots, Roster.Slots), Roster.CardY - Roster.CardSize / 2 - 2, 22, 16)''')
open(p, "w", encoding="utf-8").write(s)
print("ok", len(s.encode("utf-8")))

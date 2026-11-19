import sys
p = sys.argv[1]
s = open(p).read()
def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (old[:80], s.count(old))
    s = s.replace(old, new)

rep("""	(RenderState.InspectShown = false hides it too); MobileController connects its Activated (an Inspect press).
	Owner: Chat 23 (private helper of MobileController).
]]""", """	(RenderState.InspectShown = false hides it too); MobileController connects its Activated (an Inspect press).
	(2026-10-14, GameplayNew HUD) EmoteButton and BoardButton, INSPECT's look with "EMOTE" / "BOARD", where the layout has
	them (below the live map card, TouchLayout); shown like INSPECT while RenderState.ExtrasShown is true.
	MobileController connects their Activated (an Emote press; InputController:ToggleBoard). Built only when View.new
	gets `extras` (TouchConfig.HudExtras).
	Owner: Chat 23 (private helper of MobileController).
]]""")

rep("""	-- (2026-10-10, gun inspect) false hides INSPECT even with the full controls and the map closed (MobileController:
	-- until the layout was checked again after the map closed); nil = shown
	InspectShown: boolean?,
}""", """	-- (2026-10-10, gun inspect) false hides INSPECT even with the full controls and the map closed (MobileController:
	-- until the layout was checked again after the map closed); nil = shown
	InspectShown: boolean?,
	ExtrasShown: boolean?, -- (2026-10-14, GameplayNew) EMOTE and BOARD show (with the full controls, the map closed)
}

-- (2026-10-14, GameplayNew) a word button in INSPECT's look (EMOTE, BOARD)
type WordButton = { Button: TextButton, Stroke: UIStroke, Label: TextLabel, Text: string }""")

rep("""	_inspectText: string,
	_buttons: { [string]: ButtonParts },""", """	_inspectText: string,
	EmoteButton: TextButton?, -- (2026-10-14, GameplayNew) MobileController wires them
	BoardButton: TextButton?,
	_extras: { [string]: WordButton }, -- (2026-10-14, GameplayNew) Emote / Board
	_buttons: { [string]: ButtonParts },""")

rep("""local INSPECT_TEXT = "INSPECT" -- (2026-10-10, gun inspect) the INSPECT button's text when no touch name is given
""", """local INSPECT_TEXT = "INSPECT" -- (2026-10-10, gun inspect) the INSPECT button's text when no touch name is given
local EXTRA_TEXT = { Emote = "EMOTE", Board = "BOARD" } -- (2026-10-14, GameplayNew) the defaults
""")

rep("""-- (2026-10-10, gun inspect) `inspectText`: the INSPECT button's text (the Inspect action's touch name), default INSPECT
function View.new(parent: Instance, labels: { [string]: string }, mapText: string, inspectText: string?): TouchView""", """-- (2026-10-14, GameplayNew) A real button in INSPECT's look (taps are processed by the GUI, not the router).
local function wordButton(name: string, parent: Instance, text: string): WordButton
	local button = make("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = INK,
		BackgroundTransparency = BUTTON_IDLE,
		BorderSizePixel = 0,
		Active = true,
		Selectable = false,
		Visible = false, -- Render shows it
		ZIndex = 4,
		Parent = parent,
	}) :: TextButton
	make("UICorner", { CornerRadius = UDim.new(0.25, 0), Parent = button })
	return { Button = button, Stroke = stroke(button, STROKE_IDLE), Label = label(button, text, 6), Text = text }
end

-- (2026-10-10, gun inspect) `inspectText`: the INSPECT button's text (the Inspect action's touch name), default INSPECT
-- (2026-10-14, GameplayNew) `extras`: the EMOTE / BOARD buttons' texts ("" = the default); nil = no such buttons
function View.new(
	parent: Instance,
	labels: { [string]: string },
	mapText: string,
	inspectText: string?,
	extras: { Emote: string, Board: string }?
): TouchView""")

rep("""	local inspectLabel = label(inspectButton, inspectWord, 6)

	local fields: ViewFields = {""", """	local inspectLabel = label(inspectButton, inspectWord, 6)

	-- (2026-10-14, GameplayNew) EMOTE and BOARD
	local extraButtons: { [string]: WordButton } = {}
	if extras ~= nil then
		for key, text in { Emote = extras.Emote, Board = extras.Board } do
			extraButtons[key] = wordButton(key .. "Button", root, if text ~= "" then text else EXTRA_TEXT[key])
		end
	end

	local fields: ViewFields = {""")

rep("""		_inspectText = inspectWord,
		_buttons = buttons,""", """		_inspectText = inspectWord,
		EmoteButton = if extraButtons.Emote ~= nil then extraButtons.Emote.Button else nil,
		BoardButton = if extraButtons.Board ~= nil then extraButtons.Board.Button else nil,
		_extras = extraButtons,
		_buttons = buttons,""")

rep("""	set(self, self._inspectLabel, "TextSize", fitText(self._inspectText, layout.InspectButton.Width))
	set(self, self._inspectStroke, "Thickness", strokeWidth)
end""", """	set(self, self._inspectLabel, "TextSize", fitText(self._inspectText, layout.InspectButton.Width))
	set(self, self._inspectStroke, "Thickness", strokeWidth)
	-- (2026-10-14, GameplayNew) EMOTE / BOARD where the layout has them
	for key, extra in self._extras do
		local rect = if key == "Emote" then layout.EmoteButton else layout.BoardButton
		if rect ~= nil then
			placeRect(self, extra.Button, rect)
			set(self, extra.Label, "TextSize", fitText(extra.Text, rect.Width))
			set(self, extra.Stroke, "Thickness", strokeWidth)
		end
	end
end""")

rep("""	set(self, self.InspectButton, "BackgroundTransparency", if inspectPressed then BUTTON_PRESSED else BUTTON_IDLE)
	set(self, self._inspectStroke, "Transparency", if inspectPressed then 0 else STROKE_IDLE)
end""", """	set(self, self.InspectButton, "BackgroundTransparency", if inspectPressed then BUTTON_PRESSED else BUTTON_IDLE)
	set(self, self._inspectStroke, "Transparency", if inspectPressed then 0 else STROKE_IDLE)

	-- (2026-10-14, GameplayNew) EMOTE / BOARD: like INSPECT, where the layout has them
	for key, extra in self._extras do
		local placed = (if key == "Emote" then layout.EmoteButton else layout.BoardButton) ~= nil
		local down = state.Pressed[key] == true
		set(self, extra.Button, "Visible", placed and not mapOnly and not state.MapOpen and state.ExtrasShown == true)
		set(self, extra.Button, "BackgroundTransparency", if down then BUTTON_PRESSED else BUTTON_IDLE)
		set(self, extra.Stroke, "Transparency", if down then 0 else STROKE_IDLE)
	end
end""")

rep("""	if self.InspectButton.Visible then -- (2026-10-10, gun inspect)
		local button = self.InspectButton
		rects.InspectButton = Rect.new(button.AbsolutePosition, button.AbsolutePosition + button.AbsoluteSize)
	end""", """	if self.InspectButton.Visible then -- (2026-10-10, gun inspect)
		local button = self.InspectButton
		rects.InspectButton = Rect.new(button.AbsolutePosition, button.AbsolutePosition + button.AbsoluteSize)
	end
	for key, extra in self._extras do -- (2026-10-14, GameplayNew)
		local button = extra.Button
		if button.Visible then
			rects[key .. "Button"] = Rect.new(button.AbsolutePosition, button.AbsolutePosition + button.AbsoluteSize)
		end
	end""")
open(p, "w").write(s)
print("patched")

import sys
p = sys.argv[1]
s = open(p).read()
def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (old[:80], s.count(old))
    s = s.replace(old, new)

rep("""	  * Layout (TouchLayout + Config/TouchConfig) follows the HUD's touch scale and the device safe""", """	  * (2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) MELEE and SLIDE (round buttons, right
	    cluster: presses of Melee / Slide, off while the map is open), EMOTE (a press of Emote, like INSPECT) and BOARD
	    (InputController:ToggleBoard: the leaderboard) below the HUD's live map card, shown like INSPECT. Only with
	    TouchConfig.HudExtras (InputConfig.GameplayNew).
	  * Layout (TouchLayout + Config/TouchConfig) follows the HUD's touch scale and the device safe""")

rep("""	whether the panel is open), "InspectTap" (2026-10-10, gun inspect: an INSPECT tap; returns whether the press
	went in). (2026-10-10, gun inspect) "Inspect" and "Audit" cover the INSPECT button too.""", """	whether the panel is open), "InspectTap" (2026-10-10, gun inspect: an INSPECT tap; returns whether the press
	went in). (2026-10-10, gun inspect) "Inspect" and "Audit" cover the INSPECT button too. (2026-10-14, GameplayNew)
	"EmoteTap" / "BoardTap" (what their taps do; whether it went in); "Inspect" and "Audit" cover EMOTE / BOARD.""")

rep("""local inspectBlocked = true
local inspectAfter = -math.huge
local inspectTaps = 0""", """local inspectBlocked = true
local inspectAfter = -math.huge
local inspectTaps = 0
local extraTaps = { Emote = 0, Board = 0 } -- (2026-10-14, GameplayNew) EMOTE presses / BOARD toggles sent (inspector)""")

rep("""	InspectShown = false, -- (2026-10-10, gun inspect)
}""", """	InspectShown = false, -- (2026-10-10, gun inspect)
	ExtrasShown = false, -- (2026-10-14, GameplayNew)
}""")

rep("""	pressed.Inspect = touchView.InspectButton.GuiState == Enum.GuiState.Press -- (2026-10-10, gun inspect)""", """	pressed.Inspect = touchView.InspectButton.GuiState == Enum.GuiState.Press -- (2026-10-10, gun inspect)
	local emoteButton, boardButton = touchView.EmoteButton, touchView.BoardButton -- (2026-10-14, GameplayNew)
	pressed.Emote = emoteButton ~= nil and emoteButton.GuiState == Enum.GuiState.Press
	pressed.Board = boardButton ~= nil and boardButton.GuiState == Enum.GuiState.Press""")

rep("""	renderState.InspectShown = inspectWanted and lastLayoutCheck > inspectAfter
	-- The Map context blocks fire and sub (InputConfig.Contexts.Map; a reload still runs there).
	disabled.Fire = mapOpen
	disabled.SubWeapon = mapOpen
	disabled.Zoom = mapOpen -- (2026-10-07) the map blocks aiming down the sights too""", """	renderState.InspectShown = inspectWanted and lastLayoutCheck > inspectAfter
	renderState.ExtrasShown = renderState.InspectShown -- (2026-10-14, GameplayNew) EMOTE / BOARD follow INSPECT
	-- The Map context blocks fire and sub (InputConfig.Contexts.Map; a reload still runs there).
	disabled.Fire = mapOpen
	disabled.SubWeapon = mapOpen
	disabled.Zoom = mapOpen -- (2026-10-07) the map blocks aiming down the sights too
	disabled.Melee = mapOpen -- (2026-10-14, GameplayNew) and the quick melee and the slide
	disabled.Slide = mapOpen""")

rep("""local function build(playerGui: Instance)""", """-- (2026-10-14, GameplayNew) A tap on EMOTE is a press of the Emote action (B / held d-pad down), like INSPECT's; a tap
-- on BOARD toggles the leaderboard (InputController:ToggleBoard -> MatchHud). Returns whether it went in.
local function extraTap(key: string): boolean
	if mode ~= "Full" or renderState.MapOpen then
		return false
	end
	if key == "Board" then
		if not pcall(InputController.ToggleBoard, InputController) then
			return false
		end
		extraTaps.Board += 1
		return true
	end
	local action = TouchConfig.Emote.Action
	if not pcall(InputController.SetVirtualAction, InputController, action, true) then
		return false
	end
	extraTaps.Emote += 1
	task.delay(INSPECT_RELEASE, function()
		pcall(InputController.SetVirtualAction, InputController, action, false)
	end)
	return true
end

local function build(playerGui: Instance)""")

rep("""	local touchView = TouchView.new(
		frame,
		labels,
		Glyphs.Text("Map", "Touch"),
		if namedInspect and type(inspectText) == "string" then inspectText else nil
	)""", """	-- (2026-10-14, GameplayNew) EMOTE's text: the Emote action's touch name (Glyphs), else TouchView's default
	local extras: { Emote: string, Board: string }? = nil
	if TouchConfig.HudExtras then
		local namedEmote, emoteText = pcall(function(): string
			return Glyphs.Text(TouchConfig.Emote.Action, "Touch")
		end)
		extras = { Emote = if namedEmote and type(emoteText) == "string" then emoteText else "", Board = "" }
	end
	local touchView = TouchView.new(
		frame,
		labels,
		Glyphs.Text("Map", "Touch"),
		if namedInspect and type(inspectText) == "string" then inspectText else nil,
		extras
	)""")

rep("""	maid:Add(touchView.InspectButton.Activated:Connect(function()
		inspectTap()
	end))""", """	maid:Add(touchView.InspectButton.Activated:Connect(function()
		inspectTap()
	end))
	-- (2026-10-14, GameplayNew) EMOTE and BOARD: the touch ways to B / held d-pad down and to Tab
	local emoteButton, boardButton = touchView.EmoteButton, touchView.BoardButton
	if emoteButton ~= nil then
		maid:Add(emoteButton.Activated:Connect(function()
			extraTap("Emote")
		end))
	end
	if boardButton ~= nil then
		maid:Add(boardButton.Activated:Connect(function()
			extraTap("Board")
		end))
	end""")

rep("""		InspectTaps = inspectTaps,
		StickIdle = if current ~= nil then vectorTable(current.StickIdle) else nil,""", """		InspectTaps = inspectTaps,
		-- (2026-10-14, GameplayNew) EMOTE / BOARD as drawn, and the presses / toggles their taps sent
		EmoteButton = extraInfo("Emote"),
		BoardButton = extraInfo("Board"),
		EmoteTaps = extraTaps.Emote,
		BoardTaps = extraTaps.Board,
		StickIdle = if current ~= nil then vectorTable(current.StickIdle) else nil,""")

rep("""local function inspect(): { [string]: any }""", """-- (2026-10-14, GameplayNew) the EMOTE / BOARD button ("Emote" / "Board") for the inspector (nil when there is none)
local function extraInfo(key: string): { [string]: any }?
	local current = layout
	local touchView = view
	local button = if touchView == nil then nil elseif key == "Emote" then touchView.EmoteButton else touchView.BoardButton
	local rect = if current == nil then nil elseif key == "Emote" then current.EmoteButton else current.BoardButton
	if touchView == nil or button == nil or rect == nil then
		return nil
	end
	local word = button:FindFirstChild("Label")
	return {
		X = rect.Min.X,
		Y = rect.Min.Y,
		W = rect.Width,
		H = rect.Height,
		Visible = button.Visible and touchView.Root.Visible,
		Text = if word ~= nil and word:IsA("TextLabel") then word.Text else nil,
	}
end

local function inspect(): { [string]: any }""")

rep("""	local inspectShown = view ~= nil and view.InspectButton.Visible and view.Root.Visible -- (2026-10-10, gun inspect)""", """	local inspectShown = view ~= nil and view.InspectButton.Visible and view.Root.Visible -- (2026-10-10, gun inspect)
	-- (2026-10-14, GameplayNew) EMOTE / BOARD while they show
	local extrasShown: { { Name: string, Rect: Rect } } = {}
	local touchView = view
	if touchView ~= nil and touchView.Root.Visible then
		local emoteButton, emoteRect = touchView.EmoteButton, current.EmoteButton
		if emoteButton ~= nil and emoteButton.Visible and emoteRect ~= nil then
			table.insert(extrasShown, { Name = "EmoteButton", Rect = emoteRect })
		end
		local boardButton, boardRect = touchView.BoardButton, current.BoardButton
		if boardButton ~= nil and boardButton.Visible and boardRect ~= nil then
			table.insert(extrasShown, { Name = "BoardButton", Rect = boardRect })
		end
	end""")

rep("""		if inspectShown and not inMinimap and TouchMath.rectsOverlap(current.InspectButton, rect, gap) then
			table.insert(overlaps, "InspectButton x " .. path) -- (2026-10-10, gun inspect)
		end
	end""", """		if inspectShown and not inMinimap and TouchMath.rectsOverlap(current.InspectButton, rect, gap) then
			table.insert(overlaps, "InspectButton x " .. path) -- (2026-10-10, gun inspect)
		end
		for _, extra in extrasShown do -- (2026-10-14, GameplayNew)
			if not inMinimap and TouchMath.rectsOverlap(extra.Rect, rect, gap) then
				table.insert(overlaps, extra.Name .. " x " .. path)
			end
		end
	end""")

rep("""		InspectShown = inspectShown, -- (2026-10-10, gun inspect) whether INSPECT was part of the check""", """		InspectShown = inspectShown, -- (2026-10-10, gun inspect) whether INSPECT was part of the check
		ExtrasShown = #extrasShown, -- (2026-10-14, GameplayNew) how many of EMOTE / BOARD were""")

rep("""	elseif command == "InspectTap" then
		-- (2026-10-10, gun inspect) what a tap on the INSPECT button does; returns whether the Inspect press went in
		return inspectTap()
	end""", """	elseif command == "InspectTap" then
		-- (2026-10-10, gun inspect) what a tap on the INSPECT button does; returns whether the Inspect press went in
		return inspectTap()
	elseif command == "EmoteTap" then
		return extraTap("Emote") -- (2026-10-14, GameplayNew) what a tap on EMOTE does
	elseif command == "BoardTap" then
		return extraTap("Board") -- (2026-10-14, GameplayNew) what a tap on BOARD does
	end""")
open(p, "w").write(s)
print("patched")

import sys
p = sys.argv[1]
s = open(p).read()
def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (old[:80], s.count(old))
    s = s.replace(old, new)

rep("""	Signal InspectPressed (WeaponController's gun inspect).

	Public API""", """	Signal InspectPressed (WeaponController's gun inspect).
	(2026-10-14, GameplayNew HUD; reference/gameplay_new/PLAN.md D6 / D13-D15, reference/gameplay_new_live/input) Emote
	(B / hold d-pad down 0.3 s, a tap stays Inspect / touch EMOTE), Slide (C / LB / touch SLIDE) and Melee (F / R3 /
	touch MELEE) fire EmotePressed / SlidePressed / MeleePressed (EmoteController, MovementController, WeaponController).
	The Special is 4 / Q / pad Y now (4 only in Gameplay: the held map keeps it for Super Jump pin 4, the Equip frame
	binds 1-4 above us). Holding Left Alt frees the cursor in Gameplay so the HUD's buttons can be clicked (keyboard
	only, read here outside InputConfig like L / Tab / K): one more SetCursorFree reason (UiScreens' menus are another,
	so neither undoes the other), Fire off meanwhile (InputProcessor:SetSuppressed). The touch BOARD button calls
	:ToggleBoard (MatchHud toggles the leaderboard on BoardToggled). All of it off when InputConfig.GameplayNew is false
	(InputConfig's GameplayNewInput attribute): the signals then never fire.

	Public API""")

rep("""		InspectPressed: Signal<()>                  (2026-10-10, gun inspect) V / D-pad down / touch INSPECT
""", """		InspectPressed: Signal<()>                  (2026-10-10, gun inspect) V / D-pad down / touch INSPECT
		EmotePressed, SlidePressed, MeleePressed: Signal<()>   (2026-10-14, GameplayNew) B / held d-pad down / EMOTE,
		                                             C / LB / SLIDE, F / R3 / MELEE
		CursorFreeChanged: Signal<(free: boolean)>   (2026-10-14, GameplayNew) Left Alt freed / locked the cursor
		BoardToggled: Signal<()>                     (2026-10-14, GameplayNew) the touch BOARD button (MatchHud: board)
""")

rep("""		:SetCursorFree(reason, free)                 (additive) while any reason is set, Gameplay leaves the
		                                             mouse free with the cursor shown (keyboard/mouse only;
		                                             mouse look pauses): the splatted screen's RESPAWN NOW
""", """		:SetCursorFree(reason, free)                 (additive) while any reason is set, Gameplay leaves the
		                                             mouse free with the cursor shown (keyboard/mouse only;
		                                             mouse look pauses): the splatted screen's RESPAWN NOW
		:IsCursorFree(): boolean                     (2026-10-14, GameplayNew) Left Alt holds the cursor free for
		                                             HUD clicks (keyboard/mouse; Fire is off meanwhile)
		:ToggleBoard()                               (2026-10-14, GameplayNew) fires BoardToggled (touch BOARD)
""")

rep("""	-- (2026-10-10, gun inspect, additive) the gun inspect: V, D-pad down, or the touch INSPECT button
	InspectPressed = Signal.new() :: Signal<()>,
}""", """	-- (2026-10-10, gun inspect, additive) the gun inspect: V, D-pad down, or the touch INSPECT button
	InspectPressed = Signal.new() :: Signal<()>,
	-- (2026-10-14, GameplayNew, additive) the emote wheel, the slide and the quick melee (InputConfig Emote / Slide /
	-- Melee); Left Alt's cursor (true = free); the touch BOARD button
	EmotePressed = Signal.new() :: Signal<()>,
	SlidePressed = Signal.new() :: Signal<()>,
	MeleePressed = Signal.new() :: Signal<()>,
	CursorFreeChanged = Signal.new() :: Signal<boolean>,
	BoardToggled = Signal.new() :: Signal<()>,
}""")

rep("""	elseif action == "Inspect" then
		InputController.InspectPressed:Fire() -- (2026-10-10, gun inspect)
	else""", """	elseif action == "Inspect" then
		InputController.InspectPressed:Fire() -- (2026-10-10, gun inspect)
	elseif action == "Emote" then
		InputController.EmotePressed:Fire() -- (2026-10-14, GameplayNew)
	elseif action == "Slide" then
		InputController.SlidePressed:Fire()
	elseif action == "Melee" then
		InputController.MeleePressed:Fire()
	else""")

rep("""local callbacks: InputProcessor.Callbacks = {
	OnAction = onAction,
	OnDevice = function(device: Device)
		InputController.DeviceChanged:Fire(device)
	end,""", """-- (2026-10-14, GameplayNew D13) Left Alt's cursor (defined once the processor exists)
local applyAltCursor: (() -> ())? = nil

local callbacks: InputProcessor.Callbacks = {
	OnAction = onAction,
	OnDevice = function(device: Device)
		InputController.DeviceChanged:Fire(device)
		local applyAlt = applyAltCursor
		if applyAlt ~= nil then
			applyAlt() -- (2026-10-14, GameplayNew) keyboard/mouse only
		end
	end,""")

rep("""-- SetCursorFree reasons: Gameplay keeps the mouse free while any is set (keyboard/mouse only).
local cursorReasons: { [string]: boolean } = {}
""", """-- SetCursorFree reasons: Gameplay keeps the mouse free while any is set (keyboard/mouse only).
local cursorReasons: { [string]: boolean } = {}
-- (2026-10-14, GameplayNew D13) Left Alt held frees the cursor for HUD clicks: one more cursor reason, Fire off meanwhile
local ALT_KEY = Enum.KeyCode.LeftAlt
local ALT_REASON = "HudAlt"
local altHeld = false
local altFree = false

local function refreshAltCursor()
	local free = altHeld and InputConfig.GameplayNew == true and processor:GetDevice() == "KeyboardMouse"
	cursorReasons[ALT_REASON] = if free then true else nil
	processor:SetSuppressed("Fire", free, os.clock())
	if free ~= altFree then
		altFree = free
		InputController.CursorFreeChanged:Fire(free)
	end
end
applyAltCursor = refreshAltCursor

local function setAltHeld(held: boolean)
	if held ~= altHeld then
		altHeld = held
		refreshAltCursor()
	end
end
""")

rep("""local function releaseAll()
	processor:ReleaseAll(os.clock())
end

local function connectInput()
	maid:Add(UserInputService.InputBegan:Connect(function(input: InputObject)
		if InputBindings.IsGamepad(input.UserInputType) and handleAnalog(input, false) then
			return
		end
		processor:NoteDeviceActivity(input.UserInputType, 1)
	end))""", """local function releaseAll()
	processor:ReleaseAll(os.clock())
	setAltHeld(false) -- (2026-10-14, GameplayNew) its release is not reported either
end

local function connectInput()
	maid:Add(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if InputBindings.IsGamepad(input.UserInputType) and handleAnalog(input, false) then
			return
		end
		processor:NoteDeviceActivity(input.UserInputType, 1)
		if input.KeyCode == ALT_KEY and not gameProcessed then
			setAltHeld(true) -- (2026-10-14, GameplayNew D13)
		end
	end))""")

rep("""	maid:Add(UserInputService.InputEnded:Connect(function(input: InputObject)
		if InputBindings.IsGamepad(input.UserInputType) then
			handleAnalog(input, true)
		end
	end))""", """	maid:Add(UserInputService.InputEnded:Connect(function(input: InputObject)
		if InputBindings.IsGamepad(input.UserInputType) then
			handleAnalog(input, true)
		elseif input.KeyCode == ALT_KEY then
			setAltHeld(false) -- (2026-10-14, GameplayNew D13)
		end
	end))""")

rep("""	if locked and windowFocused then
		processor:AddMouseDelta(UserInputService:GetMouseDelta())
	end
	processor:Update(dt)
end""", """	if locked and windowFocused then
		processor:AddMouseDelta(UserInputService:GetMouseDelta())
	end
	processor:Tick(os.clock()) -- (2026-10-14, GameplayNew) long presses (d-pad down held = Emote)
	processor:Update(dt)
end""")

rep("""function InputController:SetVirtualAction(action: string, down: boolean)""", """-- (2026-10-14, GameplayNew D13) Whether Left Alt holds the cursor free for HUD clicks (keyboard/mouse only; Fire is off
-- meanwhile). CursorFreeChanged fires on every change.
function InputController:IsCursorFree(): boolean
	return altFree
end

-- (2026-10-14, GameplayNew D15) The touch BOARD button: toggles the leaderboard (MatchHud listens on BoardToggled; the
-- keyboard holds Tab, which MatchHud reads itself).
function InputController:ToggleBoard()
	InputController.BoardToggled:Fire()
end

function InputController:SetVirtualAction(action: string, down: boolean)""")
open(p, "w").write(s)
print("patched")

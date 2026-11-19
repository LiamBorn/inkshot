# InputController hunks (settings-rebind), applied to the live source taken 2026-10-15 after the zoom session's edit
HUNKS = [
('''	SettingsController.Changed; WeaponController.AimSettings' attribute AimSettingsEnabled = false turns it off at once.
''', '''	SettingsController.Changed; WeaponController.AimSettings' attribute AimSettingsEnabled = false turns it off at once.
	(2026-10-15, key rebinding; reference/settings_inkshot/build/rebind/CHANGES.md) The keyboard / mouse keys in force come
	from Shared/Input/KeyBinds (KeyBindsController sets them): on KeyBinds.Changed held inputs are let go, InputBindings is
	rebuilt from KeyBinds.InputOverrides() and every Inkwave.<Action> ContextActionService binding is bound again with its
	new inputs (pads and touch keep theirs). The free cursor's key is KeyBinds' "FreeCursor" (Left Alt unless rebound).
	With KeyBinds' Enabled attribute false nothing is rebound (the shipped keys).
'''),
('''local InputProcessor = require(script.InputProcessor)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)''', '''local InputProcessor = require(script.InputProcessor)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) -- (2026-10-15, key rebinding)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)'''),
('''-- (2026-10-14, GameplayNew D13) Left Alt held frees the cursor for HUD clicks: one more cursor reason, Fire off meanwhile
local ALT_KEY = Enum.KeyCode.LeftAlt
local ALT_REASON = "HudAlt"''', '''-- (2026-10-14, GameplayNew D13) Left Alt held frees the cursor for HUD clicks: one more cursor reason, Fire off meanwhile.
-- (2026-10-15, key rebinding) its key is KeyBinds' "FreeCursor" (Left Alt unless rebound)
local ALT_ACTION = "FreeCursor"
local ALT_REASON = "HudAlt"'''),
('''local function bindAction(casName: string, inputs: { InputBindings.CasInput })
	ContextActionService:BindActionAtPriority(casName, onCasAction, false, InputConfig.ActionPriority, table.unpack(inputs))
	maid:Add(function()
		ContextActionService:UnbindAction(casName)
	end)
end''', '''-- (2026-10-15, key rebinding) the CAS names the maid unbinds at cleanup (once each, however often they are rebound)
local casCleanup: { [string]: boolean } = {}

local function bindAction(casName: string, inputs: { InputBindings.CasInput })
	ContextActionService:BindActionAtPriority(casName, onCasAction, false, InputConfig.ActionPriority, table.unpack(inputs))
	if casCleanup[casName] then
		return
	end
	casCleanup[casName] = true
	maid:Add(function()
		ContextActionService:UnbindAction(casName)
	end)
end'''),
('''local function releaseAll()
	processor:ReleaseAll(os.clock())
	setAltHeld(false) -- (2026-10-14, GameplayNew) its release is not reported either
end
''', '''local function releaseAll()
	processor:ReleaseAll(os.clock())
	setAltHeld(false) -- (2026-10-14, GameplayNew) its release is not reported either
end

--[[
	(2026-10-15, key rebinding) Puts KeyBinds' keys in force: held inputs are let go (a key that moved to another action
	would never release the old one), InputBindings is rebuilt and every action's ContextActionService binding is bound
	again with its inputs now (an action left without inputs stays unbound). Nothing happens while the shipped keys are
	in force and were never rebound (Init with nothing rebound, or KeyBinds' Enabled attribute false).
]]
local keyBindsApplied = false
local function applyKeyBinds()
	local overrides = KeyBinds.InputOverrides()
	if overrides == nil and not keyBindsApplied then
		return -- the shipped keys, as bindActions bound them
	end
	keyBindsApplied = overrides ~= nil
	releaseAll()
	local dropped = InputBindings.Rebuild(overrides)
	if #dropped > 0 then
		log:Warn("rebinding left out %s", table.concat(dropped, ", "))
	end
	for _, action in InputBindings.Actions do
		local casName = CAS_PREFIX .. action
		ContextActionService:UnbindAction(casName)
		actionByCasName[casName] = nil
		local inputs = InputBindings.GetInfo(action).CasInputs
		if #inputs > 0 then
			actionByCasName[casName] = action
			bindAction(casName, inputs)
		end
	end
end
'''),
('''		processor:NoteDeviceActivity(input.UserInputType, 1)
		if input.KeyCode == ALT_KEY and not gameProcessed then''', '''		processor:NoteDeviceActivity(input.UserInputType, 1)
		if not gameProcessed and KeyBinds.Matches(ALT_ACTION, input) then'''),
('''		elseif input.KeyCode == ALT_KEY then
			setAltHeld(false) -- (2026-10-14, GameplayNew D13)''', '''		elseif KeyBinds.Matches(ALT_ACTION, input) then
			setAltHeld(false) -- (2026-10-14, GameplayNew D13)'''),
('''	bindActions()
	connectInput()
	applyContextSideEffects()
end''', '''	bindActions()
	-- (2026-10-15, key rebinding) the keys in force now, and again whenever they change
	applyKeyBinds()
	maid:Add(KeyBinds.Changed:Connect(applyKeyBinds))
	connectInput()
	applyContextSideEffects()
end'''),
]

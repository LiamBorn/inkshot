#!/usr/bin/env python3
"""NewInkShot Settings, systems helper (2026-11-18): every exact-string hunk on the live scripts.

before/<File>.lua (checksum-verified live copies) -> after/<File>.lua, plus edits/<File>.json (the multi_edit lists).
Each hunk's old string must match exactly once (replace_all hunks: the stated count). New code is written with 4-space
indentation; T() turns each line's LEADING 4-space groups into tabs (the sources indent with tabs). RAW strings keep
their spaces (doc lines that align with spaces after a tab).
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from cks import cks  # noqa: E402


def T(s: str) -> str:
    out = []
    for line in s.split("\n"):
        n = 0
        while line.startswith("    "):
            line = line[4:]
            n += 1
        out.append("\t" * n + line)
    return "\n".join(out)


READERS_IIFE = T("""-- (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the player's settings, nil-safe:
-- SettingsController.Readers (nil off the client tree: every setting then reads as today's game)
local SettingsReaders: any = (function(): any
    local controllers = script:FindFirstAncestor("Controllers")
    local holder = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
    local module = if holder ~= nil then holder:FindFirstChild("Readers") else nil
    if module == nil or not module:IsA("ModuleScript") then
        return nil
    end
    local ok, readers = pcall(require, module)
    return if ok then readers else nil
end)()
""")

H = {}  # file -> list of (old, new, count)


def hunk(file, old, new, count=1):
    H.setdefault(file, []).append((old, new, count))


# ------------------------------------------------------------------------------------------------ SettingsConfig
hunk("SettingsConfig",
     T("""    saves it when the player presses the arrow; phones always start tucked away and never save).
]]
"""),
     T("""    saves it when the player presses the arrow; phones always start tucked away and never save).
    (2026-11-18, NewInkShot Settings, systems helper, additive; reference/settings_newinkshot/build/systems/CHANGES.md) the
    5-tab Settings screen's eight new rows (its PLAN §4a), every default = today's game: ControllerDeadzone (the look stick's
    inner dead zone, InputProcessor; 0.11 = InputConfig's LookDeadZone; the rows step 0.01), ScrollWheelEquip (the mouse
    wheel cycles the weapon slots), ToggleMatchInfo (a Match Info key press opens / closes the score-board instead of
    holding it, MatchHud), ReducedVignettes (the screen-edge vignettes at SettingsController.Readers'
    REDUCED_VIGNETTE_SCALE), ShowDeathEffects (the goo burst when someone is splatted, FXController), ShowNametags (names
    and titles over other players' heads: EnemyBars, TitleController, LobbyWalk), DamageMarkerType (Stacked = today's
    damage numbers / Static = one running total per enemy / Off; CombatTextScreen) and OverrideSpecial (every gun draws
    the default crosshair class, CrosshairRig).
]]
"""))
hunk("SettingsConfig",
     T("""        MissionsPanel = { Kind = "enum", Default = "Open", Values = { "Open", "Tucked" }, Hidden = true },
    } :: { [string]: FieldSpec },"""),
     T("""        MissionsPanel = { Kind = "enum", Default = "Open", Values = { "Open", "Tucked" }, Hidden = true },
        -- (2026-11-18, NewInkShot Settings) the 5-tab screen's new rows; every default = today's game
        ControllerDeadzone = { Kind = "number", Default = 0.11, Min = 0, Max = 0.5 }, -- the look stick's dead zone
        ScrollWheelEquip = { Kind = "boolean", Default = true }, -- the mouse wheel cycles the weapon slots
        ToggleMatchInfo = { Kind = "boolean", Default = false }, -- a Match Info key press toggles the score-board
        ReducedVignettes = { Kind = "boolean", Default = false }, -- the screen-edge vignettes weaker
        ShowDeathEffects = { Kind = "boolean", Default = true }, -- the goo burst when someone is splatted
        ShowNametags = { Kind = "boolean", Default = true }, -- names and titles over other players' heads
        DamageMarkerType = { Kind = "enum", Default = "Stacked", Values = { "Stacked", "Static", "Off" } },
        OverrideSpecial = { Kind = "boolean", Default = false }, -- every gun draws the default crosshair class
    } :: { [string]: FieldSpec },"""))

# ------------------------------------------------------------------------------------------------ Types.Player
hunk("Types.Player",
     T("""    (2026-11-12) PlayerSettings MissionsPanel (additive Hidden SettingsConfig field; reference/lobby_hud_polished/build/missions).
]]"""),
     T("""    (2026-11-12) PlayerSettings MissionsPanel (additive Hidden SettingsConfig field; reference/lobby_hud_polished/build/missions).
    (2026-11-18) PlayerSettings ControllerDeadzone / ScrollWheelEquip / ToggleMatchInfo / ReducedVignettes / ShowDeathEffects /
    ShowNametags / DamageMarkerType / OverrideSpecial (additive SettingsConfig fields; reference/settings_newinkshot/build/systems).
]]"""))
hunk("Types.Player",
     'export type PartyInvitePrivacy = "Everyone" | "Friends" | "Nobody" -- (2026-11-08, PartyUI D18) the PartyInvites setting\n',
     'export type PartyInvitePrivacy = "Everyone" | "Friends" | "Nobody" -- (2026-11-08, PartyUI D18) the PartyInvites setting\n'
     'export type DamageMarkerType = "Stacked" | "Static" | "Off" -- (2026-11-18, NewInkShot Settings) the DamageMarkerType setting\n')
hunk("Types.Player",
     T("""    MissionsPanel: "Open" | "Tucked", -- (2026-11-12, Missions Panel D42, additive) the lobby panel open or tucked away (hidden)
}"""),
     T("""    MissionsPanel: "Open" | "Tucked", -- (2026-11-12, Missions Panel D42, additive) the lobby panel open or tucked away (hidden)
    -- (2026-11-18, NewInkShot Settings, additive; ranges in SettingsConfig)
    ControllerDeadzone: number, -- 0..0.5, the look stick's inner dead zone (0.11 = InputConfig's LookDeadZone)
    ScrollWheelEquip: boolean, -- the mouse wheel cycles the weapon slots
    ToggleMatchInfo: boolean, -- a Match Info key press opens / closes the score-board (false = hold to show)
    ReducedVignettes: boolean, -- the screen-edge vignettes weaker
    ShowDeathEffects: boolean, -- the goo burst when someone is splatted
    ShowNametags: boolean, -- names and titles over other players' heads
    DamageMarkerType: DamageMarkerType, -- Stacked (today) / Static (one running total per enemy) / Off
    OverrideSpecial: boolean, -- every gun draws the default crosshair class
}"""))

# ------------------------------------------------------------------------------------------------ SettingsLayout
hunk("SettingsLayout",
     T("""    CameraView row stays unlisted while forced.
]]"""),
     T("""    CameraView row stays unlisted while forced.
    (2026-11-18, NewInkShot Settings, systems helper; reference/settings_newinkshot/build/systems) rows for the eight new
    fields (Optional: listed once SettingsConfig has them): ACCESSIBILITY Toggle match info / Scroll wheel equip (mouse) /
    Controller deadzone (pad; Format Decimal: 0.00-0.50 in 0.01 steps, "0.11") / Reduced vignettes, GRAPHICS Show death
    effects / Show nametags / Damage marker type (STACKED / STATIC / OFF) / Override special crosshairs. The Controls and
    Camera groups keep their lists (Tests/Menus/SettingsVisibility pins them).
]]"""))
hunk("SettingsLayout",
     'export type Format = "Multiplier" | "Percent" | "Degrees" | "Number" -- (2026-10-15) Number: whole steps (crosshair)\n',
     'export type Format = "Multiplier" | "Percent" | "Degrees" | "Number" | "Decimal" -- (2026-10-15) Number: whole steps (crosshair); (2026-11-18) Decimal: 0.01 steps, two places\n')
hunk("SettingsLayout",
     T("""    Number = 1,
}"""),
     T("""    Number = 1,
    Decimal = 0.01, -- (2026-11-18, NewInkShot Settings) Controller deadzone: 0.00-0.50
}"""))
hunk("SettingsLayout",
     T("""            { Key = "UiScale", Label = "UI scale", Hint = "Make menus and the HUD bigger or smaller", Format = "Percent" },
"""),
     T("""            { Key = "UiScale", Label = "UI scale", Hint = "Make menus and the HUD bigger or smaller", Format = "Percent" },
            -- (2026-11-18, NewInkShot Settings) the 5-tab screen's VISUALS rows
            { Key = "ShowDeathEffects", Label = "Show death effects", Hint = "The ink burst when a player is splatted", Optional = true },
            { Key = "ShowNametags", Label = "Show nametags", Hint = "Names and titles over other players' heads", Optional = true },
            {
                Key = "DamageMarkerType",
                Label = "Damage marker type",
                Hint = "Your damage numbers: as they are, one running total per enemy, or none",
                ValueLabels = { Stacked = "STACKED", Static = "STATIC", Off = "OFF" },
                Optional = true,
            },
"""))
hunk("SettingsLayout",
     T("""            { Key = "CrosshairOutlineT", Label = "Outline transparency", Hint = "How see-through the outline is", Format = "Percent" },
"""),
     T("""            { Key = "CrosshairOutlineT", Label = "Outline transparency", Hint = "How see-through the outline is", Format = "Percent" },
            -- (2026-11-18, NewInkShot Settings) CROSSHAIR > OVERRIDE SPECIAL
            { Key = "OverrideSpecial", Label = "Override special crosshairs", Hint = "Every gun uses the default crosshair", Optional = true },
"""))
hunk("SettingsLayout",
     T("""            { Key = "ToggleSquid", Label = "Toggle squid form", Hint = "Tap to swap forms instead of holding" },
"""),
     T("""            { Key = "ToggleSquid", Label = "Toggle squid form", Hint = "Tap to swap forms instead of holding" },
            -- (2026-11-18, NewInkShot Settings) the 5-tab screen's GENERAL rows (Controls / Camera keep their pinned lists)
            {
                Key = "ToggleMatchInfo",
                Label = "Toggle match info",
                Hint = "Press the Match Info key to open or close the score-board",
                Devices = { "KeyboardMouse" },
                Optional = true,
            },
            { Key = "ScrollWheelEquip", Label = "Scroll wheel equip", Hint = "The mouse wheel switches weapons", Devices = { "KeyboardMouse" }, Optional = true },
            {
                Key = "ControllerDeadzone",
                Label = "Controller deadzone",
                Hint = "How far the right stick moves before the camera turns",
                Format = "Decimal",
                Devices = { "Gamepad" },
                Optional = true,
            },
"""))
hunk("SettingsLayout",
     T("""            { Key = "CameraShake", Label = "Camera shake", Hint = "Shake from blasts, landings and big hits", Format = "Percent" },
"""),
     T("""            { Key = "CameraShake", Label = "Camera shake", Hint = "Shake from blasts, landings and big hits", Format = "Percent" },
            -- (2026-11-18, NewInkShot Settings) VISUALS > REDUCED VIGNETTES
            { Key = "ReducedVignettes", Label = "Reduced vignettes", Hint = "Softer darkening and colour at the screen's edges", Optional = true },
"""))
hunk("SettingsLayout",
     T("""    elseif format == "Number" then
        return string.format("%d", math.floor(number + 0.5))
    end
    return string.format("%.2fx", number)"""),
     T("""    elseif format == "Number" then
        return string.format("%d", math.floor(number + 0.5))
    elseif format == "Decimal" then
        return string.format("%.2f", number) -- (2026-11-18) Controller deadzone: "0.11"
    end
    return string.format("%.2fx", number)"""))

# ------------------------------------------------------------------------------------------------ InputProcessor
hunk("InputProcessor",
     T("""    Owner: Chat 02 (private helper of InputController).
]]"""),
     T("""    * (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems/CHANGES.md) settings.ControllerDeadzone
      (optional; nil = InputConfig's LookDeadZone) is the right stick's inner dead zone (Processor.lookDeadZone), and
      settings.ScrollWheelEquip = false stops HandleWheel: the mouse wheel no longer cycles the slots (nil / true: it does).
    Owner: Chat 02 (private helper of InputController).
]]"""))
hunk("InputProcessor",
     T("""    ToggleAim: boolean?, -- (2026-10-15, InkShot Settings) mouse / keyboard presses toggle Zoom (nil = they hold it)
}"""),
     T("""    ToggleAim: boolean?, -- (2026-10-15, InkShot Settings) mouse / keyboard presses toggle Zoom (nil = they hold it)
    ControllerDeadzone: number?, -- (2026-11-18, NewInkShot Settings) the look stick's inner dead zone (nil = LookDeadZone)
    ScrollWheelEquip: boolean?, -- (2026-11-18) false = the mouse wheel never cycles the slots (nil = it does)
}"""))
hunk("InputProcessor",
     T("""        ToggleSquid = settings.ToggleSquid,
        ToggleAim = toggleAim,
    }"""),
     T("""        ToggleSquid = settings.ToggleSquid,
        ToggleAim = toggleAim,
        ControllerDeadzone = settings.ControllerDeadzone, -- (2026-11-18, NewInkShot Settings) read by Update
        ScrollWheelEquip = settings.ScrollWheelEquip, -- (2026-11-18) read by HandleWheel
    }"""))
hunk("InputProcessor",
     T("""    if not isFiniteNumber(delta) or delta == 0 or not InputConfig.Mouse.WheelCyclesSlots then
        return nil
    end"""),
     T("""    -- (2026-11-18, NewInkShot Settings: SCROLL WHEEL EQUIP) the player's switch: off = the wheel never cycles the slots
    if not isFiniteNumber(delta) or delta == 0 or not InputConfig.Mouse.WheelCyclesSlots or self._settings.ScrollWheelEquip == false then
        return nil
    end"""))
hunk("InputProcessor",
     T("""-- Per frame: integrates the right stick (dead zone, response curve, low-pass, edge boost) into look.
function Processor.Update(self: InputProcessor, dt: number)
    if not (dt > 0) or not isFiniteNumber(dt) then
        return
    end
    local stick, magnitude = InputMath.radialDeadZone(self._rightStick, GAMEPAD.LookDeadZone, GAMEPAD.LookOuterDeadZone)"""),
     T("""--[[
    (2026-11-18, NewInkShot Settings: CONTROLLER DEADZONE; reference/settings_newinkshot/build/systems) The right stick's
    inner dead zone for `settings`: its ControllerDeadzone (SettingsConfig 0-0.5; the default 0.11 = InputConfig's
    LookDeadZone, today's), kept 0.05 under the outer edge; nil or not a number = InputConfig's LookDeadZone. The move stick
    and the menus' sticks keep their own dead zones. Pure.
]]
function Processor.lookDeadZone(settings: ProcessorSettings?): number
    local value = if settings ~= nil then settings.ControllerDeadzone else nil
    if type(value) ~= "number" or value ~= value then
        return GAMEPAD.LookDeadZone
    end
    return math.clamp(value, 0, GAMEPAD.LookOuterDeadZone - 0.05)
end

-- Per frame: integrates the right stick (dead zone, response curve, low-pass, edge boost) into look.
function Processor.Update(self: InputProcessor, dt: number)
    if not (dt > 0) or not isFiniteNumber(dt) then
        return
    end
    -- (2026-11-18) the dead zone: the player's CONTROLLER DEADZONE (Processor.lookDeadZone)
    local stick, magnitude = InputMath.radialDeadZone(self._rightStick, Processor.lookDeadZone(self._settings), GAMEPAD.LookOuterDeadZone)"""))

# ------------------------------------------------------------------------------------------------ InputController
hunk("InputController",
     T("""    SettingsController.Changed; WeaponController.AimSettings' attribute AimSettingsEnabled = false turns it off at once.
"""),
     T("""    SettingsController.Changed; WeaponController.AimSettings' attribute AimSettingsEnabled = false turns it off at once.
    (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) ControllerDeadzone (the look stick's dead
    zone) and ScrollWheelEquip (the wheel cycles the slots) reach the processor the same way, live on Changed.
"""))
hunk("InputController",
     T("""    ToggleAim = true, -- (2026-10-15, InkShot Settings) a right click toggles Zoom
}"""),
     T("""    ToggleAim = true, -- (2026-10-15, InkShot Settings) a right click toggles Zoom
    ControllerDeadzone = true, -- (2026-11-18, NewInkShot Settings) the look stick's dead zone
    ScrollWheelEquip = true, -- (2026-11-18) the mouse wheel cycles the slots
}"""))
hunk("InputController",
     T("""        end, AimSettings.IsEnabled())),
    }, os.clock())"""),
     T("""        end, AimSettings.IsEnabled())),
        -- (2026-11-18, NewInkShot Settings) nil when SettingsConfig lacks them: the processor keeps today's behaviour
        ControllerDeadzone = settings.ControllerDeadzone,
        ScrollWheelEquip = settings.ScrollWheelEquip,
    }, os.clock())"""))

# ------------------------------------------------------------------------------------------------ MatchHud
hunk("MatchHud",
     "local BOARD_SCREEN: string? = (SCREENS :: any).LeaderboardQuestsScreen\n",
     "local BOARD_SCREEN: string? = (SCREENS :: any).LeaderboardQuestsScreen\n" + READERS_IIFE)
MATCHHUD_BOARD_OLD = T("""local function boardHeld(self: MatchHud): boolean
    if self._sourceKind ~= "Live" then
        return self._previewBoard or (self :: any)._boardToggled == true
    end
    -- (2026-10-14, GameplayNew) a click on Score-Board / the touch BOARD button toggles the board open
    if (self :: any)._boardToggled then
        return true
    end
    if KeyHints.isBound("Scoreboard") then
        local input = self._options.Input
        if input ~= nil and type(input.IsDown) == "function" then
            local ok, down = pcall(input.IsDown, input, "Scoreboard")
            return ok and down == true
        end
        return false
    end
    return KeyBinds.IsHeld("Leaderboard") and UserInputService:GetFocusedTextBox() == nil
end
""")
hunk("MatchHud", MATCHHUD_BOARD_OLD,
     T("""-- (2026-11-18, NewInkShot Settings: TOGGLE MATCH INFO) The Match Info key is down: the "Scoreboard" input action once
-- InputConfig binds one, else KeyBinds' "Leaderboard" (Tab unless rebound; never while a TextBox has focus).
local function boardKeyDown(self: MatchHud): boolean
    if KeyHints.isBound("Scoreboard") then
        local input = self._options.Input
        if input ~= nil and type(input.IsDown) == "function" then
            local ok, down = pcall(input.IsDown, input, "Scoreboard")
            return ok and down == true
        end
        return false
    end
    return KeyBinds.IsHeld("Leaderboard") and UserInputService:GetFocusedTextBox() == nil
end

--[[
    (2026-11-18, NewInkShot Settings: TOGGLE MATCH INFO; reference/settings_newinkshot/build/systems/CHANGES.md) One frame
    of the board's key, pure: `toggles` = the player's ToggleMatchInfo, `down` / `wasDown` = the key now and the frame
    before, `latched` = the key's latch so far. Off (the default): no latch, the board shows while the key is held, as
    before. On: each press flips the latch and the board shows while it is set. Returns (latch, shown by the key).
]]
function MatchHud.boardKeyStep(toggles: boolean, down: boolean, wasDown: boolean, latched: boolean): (boolean, boolean)
    if not toggles then
        return false, down
    end
    if down and not wasDown then
        latched = not latched
    end
    return latched, latched
end

local function boardHeld(self: MatchHud): boolean
    if self._sourceKind ~= "Live" then
        return self._previewBoard or (self :: any)._boardToggled == true
    end
    -- (2026-11-18) the key: held (as before) or, with TOGGLE MATCH INFO on, a press latches the board open / closed. The
    -- latch is the key's own (a splat clears the click toggle below, not this one); it clears while the round HUD may not
    -- show (the last frame's _hudAllowed: results, the vote, the lobby, a menu).
    local state = self :: any
    local down = boardKeyDown(self)
    local toggles = SettingsReaders ~= nil and SettingsReaders.flag("ToggleMatchInfo", false) == true
    local carried = state._boardKeyLatch == true and self._hudAllowed == true
    local latched, keyShown = MatchHud.boardKeyStep(toggles, down, state._boardKeyWas == true, carried)
    state._boardKeyWas = down
    state._boardKeyLatch = latched
    -- (2026-10-14, GameplayNew) a click on Score-Board / the touch BOARD button toggles the board open
    if state._boardToggled then
        return true
    end
    return keyShown
end
"""))
hunk("MatchHud",
     "\t\tHudAllowed = self._hudAllowed,\n",
     "\t\tHudAllowed = self._hudAllowed,\n\t\tBoardKeyLatch = (self :: any)._boardKeyLatch == true, -- (2026-11-18, NewInkShot Settings) TOGGLE MATCH INFO's latch\n")

# ------------------------------------------------------------------------------------------------ GameplayScreen
hunk("GameplayScreen",
     "local StripFeed = require(script.StripFeed) -- (2026-10-19, Trythis K1-K6) the strip kill feed (2026-10-29: on every KillFeed)\n",
     "local StripFeed = require(script.StripFeed) -- (2026-10-19, Trythis K1-K6) the strip kill feed (2026-10-29: on every KillFeed)\n"
     + READERS_IIFE
     + T("""-- (2026-11-18, NewInkShot Settings: REDUCED VIGNETTES) the low-health edges' and the enemy-ink border's opacity x this:
-- 1 = today, SettingsController.Readers.REDUCED_VIGNETTE_SCALE while the player's ReducedVignettes is on
local function vignetteScale(): number
    return if SettingsReaders ~= nil then SettingsReaders.vignetteScale() else 1
end
"""))
hunk("GameplayScreen",
     "\t\tlocal alpha = if alive then GameplayScreen.lowHealthAlpha(fraction, now, reduced) else 0\n",
     "\t\t-- (2026-11-18, NewInkShot Settings: REDUCED VIGNETTES) x the player's vignette scale (1 = today)\n"
     "\t\tlocal alpha = if alive then GameplayScreen.lowHealthAlpha(fraction, now, reduced) * vignetteScale() else 0\n")
BORDER_LOOP = T("""    for _, look in self._enemyLooks do
        local value = 1 - (1 - look.Base) * alpha
        local object = look.Object :: any
        if math.abs(object[look.Property] - value) > 1e-3 then
            object[look.Property] = value
        end
    end
""")
BORDER_LOOP_NEW = T("""    local edge = alpha * vignetteScale() -- (2026-11-18, NewInkShot Settings: REDUCED VIGNETTES) its opacity x the setting
    for _, look in self._enemyLooks do
        local value = 1 - (1 - look.Base) * edge
        local object = look.Object :: any
        if math.abs(object[look.Property] - value) > 1e-3 then
            object[look.Property] = value
        end
    end
""")
hunk("GameplayScreen", BORDER_LOOP + "\t-- it squeezes in from just outside the screen",
     BORDER_LOOP_NEW + "\t-- it squeezes in from just outside the screen")
hunk("GameplayScreen", BORDER_LOOP + "\t-- (2026-10-16, GameplayHUDNew D26) it breathes",
     BORDER_LOOP_NEW + "\t-- (2026-10-16, GameplayHUDNew D26) it breathes")

# ------------------------------------------------------------------------------------------------ InspectVignette
hunk("InspectVignette",
     T("""        InspectVignette.get(): number   the amount on screen
    Owner: weapon inspect build (lead).
]]

local Players = game:GetService("Players")
"""),
     T("""        InspectVignette.get(): number   the amount on screen
        InspectVignette.amountFor(value): number   (2026-11-18) what set(value) draws (REDUCED VIGNETTES)
    (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the amount drawn is x the player's
    vignette scale (SettingsController.Readers: 1 = today, REDUCED_VIGNETTE_SCALE while ReducedVignettes is on); set() is
    called every frame of an inspect, so a change of the setting shows at once.
    Owner: weapon inspect build (lead).
]]

local Players = game:GetService("Players")

""") + READERS_IIFE)
hunk("InspectVignette",
     T("""-- How dark the very edge of the screen is, 0..1 (0 hides the strips).
function InspectVignette.set(value: number)
    local v = if value == value then math.clamp(value, 0, 1) else 0
    v = math.floor(v * STEP + 0.5) / STEP
"""),
     T("""-- (2026-11-18, NewInkShot Settings: REDUCED VIGNETTES) The amount drawn for `value`: clamped to 0..1, x the player's
-- vignette scale (1 = today), rounded to 1 / STEP.
function InspectVignette.amountFor(value: number): number
    local v = if value == value then math.clamp(value, 0, 1) else 0
    if SettingsReaders ~= nil then
        v *= SettingsReaders.vignetteScale()
    end
    return math.floor(v * STEP + 0.5) / STEP
end

-- How dark the very edge of the screen is, 0..1 (0 hides the strips).
function InspectVignette.set(value: number)
    local v = InspectVignette.amountFor(value)
"""))

# ------------------------------------------------------------------------------------------------ ScreenFx
hunk("ScreenFx",
     T("""    off on low quality. Visual only.
    Owner: Chat 19.
]]"""),
     T("""    off on low quality. Visual only.
    (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the kill-confirm edge flash (this
    module's vignette) is drawn x the player's vignette scale (SettingsController.Readers: 1 = today,
    REDUCED_VIGNETTE_SCALE with REDUCED VIGNETTES on); the grade, the swim tint and the blur are not vignettes.
    Owner: Chat 19.
]]"""))
hunk("ScreenFx",
     "local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)\n",
     "local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)\n" + READERS_IIFE)
hunk("ScreenFx",
     "\tlocal alpha = self._kill * flash.Peak\n",
     "\t-- (2026-11-18, NewInkShot Settings: REDUCED VIGNETTES) the edge flash x the player's vignette scale (1 = today)\n"
     "\tlocal alpha = self._kill * flash.Peak * (if SettingsReaders ~= nil then SettingsReaders.vignetteScale() else 1)\n")

# ------------------------------------------------------------------------------------------------ FXController
hunk("FXController",
     T("""local function playDeathBurst(victimId: number, position: Vector3, color: Color3, event: any?, altColor: Color3?)
    table.insert(recentBursts, { Position = position, At = os.clock() })
    local isLocal = victimId == localId()
    local surface, normal = squidSurface(position, nil, true, DEATH_FLOOR_REACH)
    playRecipe("DeathBurst", position, {
        Color = color,
        Critical = true,
        Local = isLocal,
        Normal = normal,
        GroundAt = surface,
        Airborne = surface == nil,
        AltColor = if altColor ~= nil and altColor ~= color then altColor else nil,
        CameraSafe = isLocal,
    })
"""),
     T("""-- (2026-11-18, NewInkShot Settings: SHOW DEATH EFFECTS; reference/settings_newinkshot/build/systems) the player's
-- ShowDeathEffects off: no goo burst for anyone's splat (the coins still drop); on (the default) = the burst as before.
local function playDeathBurst(victimId: number, position: Vector3, color: Color3, event: any?, altColor: Color3?)
    table.insert(recentBursts, { Position = position, At = os.clock() })
    local settings = SettingsController :: any
    local okShow, shown = pcall(settings.GetValue, settings, "ShowDeathEffects")
    if not okShow or shown ~= false then
        local isLocal = victimId == localId()
        local surface, normal = squidSurface(position, nil, true, DEATH_FLOOR_REACH)
        playRecipe("DeathBurst", position, {
            Color = color,
            Critical = true,
            Local = isLocal,
            Normal = normal,
            GroundAt = surface,
            Airborne = surface == nil,
            AltColor = if altColor ~= nil and altColor ~= color then altColor else nil,
            CameraSafe = isLocal,
        })
    else
        recordTrace("DeathBurstOff", nil) -- (2026-11-18) the DevBridge trace shows the skip
    end
"""))

# ------------------------------------------------------------------------------------------------ EnemyBars
hunk("EnemyBars",
     "\t\tEnemyBars.new(options) -> EnemyBars\n",
     T("""    (2026-11-18, NewInkShot Settings: SHOW NAMETAGS; reference/settings_newinkshot/build/systems) the player's
    ShowNametags off hides the name above every bar (enemies' and teammates'); the bars stay. Live: read each Step.
""") + "\t\tEnemyBars.new(options) -> EnemyBars\n")
hunk("EnemyBars",
     "local Store = require(script.Parent.Parent.Store)\n",
     "local Store = require(script.Parent.Parent.Store)\n" + READERS_IIFE)
hunk("EnemyBars",
     T("""function stepBars(self: EnemyBars, bars: { Bar }, wanted: { [number]: Candidate }, max: number, kind: string, now: number, dt: number)
    local store = self._store
"""),
     T("""function stepBars(self: EnemyBars, bars: { Bar }, wanted: { [number]: Candidate }, max: number, kind: string, now: number, dt: number)
    local store = self._store
    -- (2026-11-18, NewInkShot Settings: SHOW NAMETAGS) off: the bars without the names above them
    local names = SettingsReaders == nil or SettingsReaders.flag("ShowNametags", true) == true
"""))
hunk("EnemyBars",
     T("""        if shown then
            local grow = 1 - (1 - bar.Shown) ^ 3
            bar.Scale.Scale = grow
"""),
     T("""        if shown then
            local grow = 1 - (1 - bar.Shown) ^ 3
            bar.Scale.Scale = grow
            local label = bar.Name -- (2026-11-18) SHOW NAMETAGS
            if label ~= nil and label.Visible ~= names then
                label.Visible = names
            end
"""))

# ------------------------------------------------------------------------------------------------ OverheadTitles
hunk("OverheadTitles",
     T("""      * while the lobby view is up (options.Suppressed: the pedestal shows your own title, "Lobby").
"""),
     T("""      * while the lobby view is up (options.Suppressed: the pedestal shows your own title, "Lobby");
      * (2026-11-18, NewInkShot Settings) while the player's SHOW NAMETAGS is off (options.Unnamed: "Nametags").
"""))
hunk("OverheadTitles",
     "\tSuppressed: (() -> boolean)?, -- the lobby view is up\n",
     "\tSuppressed: (() -> boolean)?, -- the lobby view is up\n"
     "\tUnnamed: (() -> boolean)?, -- (2026-11-18, NewInkShot Settings) SHOW NAMETAGS is off: no titles over heads\n")
hunk("OverheadTitles",
     "\tlocal suppressed = options.Suppressed ~= nil and options.Suppressed() == true\n",
     "\tlocal suppressed = options.Suppressed ~= nil and options.Suppressed() == true\n"
     "\tlocal unnamed = options.Unnamed ~= nil and options.Unnamed() == true -- (2026-11-18) SHOW NAMETAGS off\n")
hunk("OverheadTitles",
     T("""            if suppressed then
                reason = "Lobby"
            elseif id == viewerId then"""),
     T("""            if suppressed then
                reason = "Lobby"
            elseif unnamed then
                reason = "Nametags" -- (2026-11-18, NewInkShot Settings) SHOW NAMETAGS off
            elseif id == viewerId then"""))

# ------------------------------------------------------------------------------------------------ LobbyTitle
hunk("LobbyTitle",
     T("""        :Refresh()   :Step(dt)   :Inspect()   :Destroy()
"""),
     T("""        :Refresh()   :Step(dt)   :Inspect()   :Destroy()
    (2026-11-18, NewInkShot Settings) options.Unnamed (the player's SHOW NAMETAGS is off): no title over other players'
    walkers; your own (the pedestal, your walker) stays.
"""))
hunk("LobbyTitle",
     "\tQuality: (() -> number?)?,\n}\n",
     "\tQuality: (() -> number?)?,\n\tUnnamed: (() -> boolean)?, -- (2026-11-18, NewInkShot Settings) SHOW NAMETAGS is off\n}\n")
hunk("LobbyTitle",
     T("""    for _, walker in walkers do
        if seen[walker.Key] then
            continue
        end
"""),
     T("""    local unnamed = options.Unnamed ~= nil and options.Unnamed() == true -- (2026-11-18) SHOW NAMETAGS off
    for _, walker in walkers do
        if seen[walker.Key] or (unnamed and walker.Local ~= true) then
            continue
        end
"""))

# ------------------------------------------------------------------------------------------------ TitleController
hunk("TitleController",
     T("""    Nothing yields in require, Init or Start; requiring has no side effects.
]]"""),
     T("""    (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the player's SHOW NAMETAGS off: no titles
    over other players' heads (OverheadTitles and LobbyTitle's Unnamed; SettingsController.Readers), within a refresh.
    Nothing yields in require, Init or Start; requiring has no side effects.
]]"""))
hunk("TitleController",
     "local TitleMount = require(script.TitleMount)\n",
     "local TitleMount = require(script.TitleMount)\n" + READERS_IIFE)
hunk("TitleController",
     "\toverhead = OverheadTitles.new({\n",
     T("""    -- (2026-11-18, NewInkShot Settings: SHOW NAMETAGS) the player turned names over heads off
    local function unnamed(): boolean
        return SettingsReaders ~= nil and SettingsReaders.flag("ShowNametags", true) == false
    end
""") + "\toverhead = OverheadTitles.new({\n")
hunk("TitleController",
     T("""        Suppressed = function(): boolean
            return lobbyView() ~= nil
        end,
"""),
     T("""        Suppressed = function(): boolean
            return lobbyView() ~= nil
        end,
        Unnamed = unnamed, -- (2026-11-18) SHOW NAMETAGS
"""))
hunk("TitleController",
     T("""        Quality = qualityLevel,
    })
    connection = RunService.RenderStepped"""),
     T("""        Quality = qualityLevel,
        Unnamed = unnamed, -- (2026-11-18) SHOW NAMETAGS: other walkers' titles
    })
    connection = RunService.RenderStepped"""))

# ------------------------------------------------------------------------------------------------ LobbyWalk
hunk("LobbyWalk",
     T("""    with a title (Player attribute TitleId, not nil / "") gets no name tag here: their title is their label.
"""),
     T("""    with a title (Player attribute TitleId, not nil / "") gets no name tag here: their title is their label.
    (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) nor while the player's SHOW NAMETAGS is
    off (LobbyWalk.tagShown; SettingsController.Readers): turning it on / off shows / hides every tag at once.
"""))
hunk("LobbyWalk",
     'local TITLE_ATTRIBUTE: string = (Keys.PlayerAttributes :: any).TitleId or "TitleId"\n',
     'local TITLE_ATTRIBUTE: string = (Keys.PlayerAttributes :: any).TitleId or "TitleId"\n' + READERS_IIFE)
hunk("LobbyWalk",
     T("""local function hasTitle(userId: number?): boolean
    local player = if userId ~= nil then Players:GetPlayerByUserId(userId) else nil
    local value = if player ~= nil then player:GetAttribute(TITLE_ATTRIBUTE) else nil
    return value ~= nil and value ~= ""
end
"""),
     T("""local function hasTitle(userId: number?): boolean
    local player = if userId ~= nil then Players:GetPlayerByUserId(userId) else nil
    local value = if player ~= nil then player:GetAttribute(TITLE_ATTRIBUTE) else nil
    return value ~= nil and value ~= ""
end

-- (2026-11-18, NewInkShot Settings: SHOW NAMETAGS) Whether the walker of `userId` shows its name tag: no title (above)
-- and the player's ShowNametags on (SettingsController.Readers; on when it can't be read).
function LobbyWalk.tagShown(userId: number?): boolean
    return not hasTitle(userId) and (SettingsReaders == nil or SettingsReaders.flag("ShowNametags", true) == true)
end
"""))
hunk("LobbyWalk",
     "tag.Enabled = not hasTitle(entry.UserId)",
     "tag.Enabled = LobbyWalk.tagShown(entry.UserId)", count=2)
hunk("LobbyWalk",
     T("""            for _, child in walkers:GetChildren() do
                addEntry(child)
            end
        end
    end

    local function stopMoving()"""),
     T("""            for _, child in walkers:GetChildren() do
                addEntry(child)
            end
        end
        -- (2026-11-18, NewInkShot Settings: SHOW NAMETAGS) the setting shows / hides every tag at once
        if SettingsReaders ~= nil then
            table.insert(plateConnections, SettingsReaders.changed("ShowNametags", function()
                for _, entry in entries do
                    local tag = entry.Tag
                    if tag ~= nil then
                        tag.Enabled = LobbyWalk.tagShown(entry.UserId)
                    end
                end
            end) :: any)
        end
    end

    local function stopMoving()"""))

# ------------------------------------------------------------------------------------------------ CombatTextScreen
CT_DOC_INDENT = "\t" + " " * 18
hunk("CombatTextScreen",
     CT_DOC_INDENT + "unchanged.\n\t  PointsFeed",
     CT_DOC_INDENT + "unchanged.\n"
     + CT_DOC_INDENT + "(2026-11-18, NewInkShot Settings: DAMAGE MARKER TYPE; reference/settings_newinkshot/build/systems) the\n"
     + CT_DOC_INDENT + "player's pick (SettingsController.Readers): Stacked (the default) = the numbers above, exactly as\n"
     + CT_DOC_INDENT + "the template's Look / Stack give them; Static = one running total per enemy whatever Stack says\n"
     + CT_DOC_INDENT + "(the Video look already is one); Off = no damage numbers (OnHit draws nothing).\n"
     + "\t  PointsFeed")
hunk("CombatTextScreen",
     "local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)\n",
     "local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)\n" + READERS_IIFE)
hunk("CombatTextScreen",
     T("""local function stackedOf(self: CombatTextScreen): boolean
    local holder = self._holder
"""),
     T("""-- (2026-11-18, NewInkShot Settings: DAMAGE MARKER TYPE) the player's pick: "Stacked" (today's numbers), "Static" (one
-- running total per enemy) or "Off" (none); "Stacked" when it can't be read
local function markerType(): string
    local value = if SettingsReaders ~= nil then SettingsReaders.value("DamageMarkerType", "Stacked") else "Stacked"
    return if value == "Static" or value == "Off" then value else "Stacked"
end

local function stackedOf(self: CombatTextScreen): boolean
    if markerType() == "Static" then
        return false -- (2026-11-18) DAMAGE MARKER TYPE STATIC: one running total per enemy
    end
    local holder = self._holder
"""))
hunk("CombatTextScreen",
     T("""    if blocked or damage ~= damage or damage <= 0 then
        return
    end
    self._now = now
    local look = lookOf(self)
"""),
     T("""    if blocked or damage ~= damage or damage <= 0 then
        return
    end
    if markerType() == "Off" then
        return -- (2026-11-18, NewInkShot Settings) DAMAGE MARKER TYPE OFF: no damage numbers
    end
    self._now = now
    local look = lookOf(self)
"""))
hunk("CombatTextScreen",
     '\t\tStacked = lookOf(self) ~= "Video" and stackedOf(self),\n',
     '\t\tStacked = lookOf(self) ~= "Video" and stackedOf(self),\n'
     '\t\tMarkerType = markerType(), -- (2026-11-18, NewInkShot Settings) DAMAGE MARKER TYPE\n')

# ------------------------------------------------------------------------------------------------ CrosshairRig
hunk("CrosshairRig",
     T("""    panel's CrosshairPreview). The ink gauge keeps its own look.
    Switch: attribute UseSettings = false on this module (or on the Crosshair box) = the fixed look.
"""),
     T("""    panel's CrosshairPreview). The ink gauge keeps its own look.
    Switch: attribute UseSettings = false on this module (or on the Crosshair box) = the fixed look.
    (2026-11-18, NewInkShot Settings: OVERRIDE SPECIAL; reference/settings_newinkshot/build/systems) SettingsConfig
    OverrideSpecial on: every gun draws the default class (CrosshairConfig.Default) instead of its special one (the
    sniper's brackets and charge ticks, the rocket's re-arming ring, the shotgun's ring); the Settings preview's forced
    class still wins. Followed like the look (BindSettings), off with UseSettings; on the Sim as SimState.OverrideSpecial.
"""))
hunk("CrosshairRig",
     T("""    ArmedAt: number,
    Reduced: boolean,
}

function Sim.new(style: string?): SimState"""),
     T("""    ArmedAt: number,
    Reduced: boolean,
    OverrideSpecial: boolean, -- (2026-11-18, NewInkShot Settings) the default class for every gun (ApplySettings)
}

function Sim.new(style: string?): SimState"""))
hunk("CrosshairRig",
     T("""        ArmedAt = NEVER,
        Reduced = false,
    }
end
"""),
     T("""        ArmedAt = NEVER,
        Reduced = false,
        OverrideSpecial = false,
    }
end
"""))
hunk("CrosshairRig",
     "\tlocal style = if forced ~= nil and STYLES[forced] ~= nil then forced else styleFor(weaponId)\n",
     T("""    -- (2026-11-18, NewInkShot Settings: OVERRIDE SPECIAL) the default class for every gun (a forced class still wins)
    local style = if forced ~= nil and STYLES[forced] ~= nil then forced
        elseif s.OverrideSpecial == true then CrosshairConfig.Default
        else styleFor(weaponId)
"""))
hunk("CrosshairRig",
     T("""for _, key in SETTING_KEYS do
    IS_SETTING[key] = true
end
"""),
     T("""for _, key in SETTING_KEYS do
    IS_SETTING[key] = true
end
-- (2026-11-18, NewInkShot Settings: OVERRIDE SPECIAL) not one of the look's eight SettingKeys: readSettings adds it,
-- BindSettings follows it, ApplySettings puts it on the Sim
local OVERRIDE_KEY = "OverrideSpecial"
IS_SETTING[OVERRIDE_KEY] = true
"""))
hunk("CrosshairRig",
     T("""local function readSettings(source: any): { [string]: any }
    local values = {}
    for _, key in SETTING_KEYS do
        local ok, value = pcall(source.GetValue, source, key)
        if ok then
            values[key] = value
        end
    end
    return values
end"""),
     T("""local function readSettings(source: any): { [string]: any }
    local values = {}
    for _, key in SETTING_KEYS do
        local ok, value = pcall(source.GetValue, source, key)
        if ok then
            values[key] = value
        end
    end
    local ok, override = pcall(source.GetValue, source, OVERRIDE_KEY) -- (2026-11-18) OVERRIDE SPECIAL
    if ok then
        values[OVERRIDE_KEY] = override
    end
    return values
end"""))
hunk("CrosshairRig",
     T("""function CrosshairRig.ApplySettings(self: Rig, values: { [string]: any }?)
    self._look = if settingsOn(self._crosshair) then lookFrom(values) else DEFAULT_LOOK
end"""),
     T("""function CrosshairRig.ApplySettings(self: Rig, values: { [string]: any }?)
    self._look = if settingsOn(self._crosshair) then lookFrom(values) else DEFAULT_LOOK
    -- (2026-11-18, NewInkShot Settings: OVERRIDE SPECIAL) the default class for every gun (off with UseSettings, like the look)
    self._s.OverrideSpecial = settingsOn(self._crosshair) and values ~= nil and values[OVERRIDE_KEY] == true
end"""))

hunk("CrosshairRig",
     "\tlocal style = self._s.Style\n\tself._s = Sim.new(style)\n",
     "\tlocal style = self._s.Style\n"
     "\tlocal override = self._s.OverrideSpecial -- (2026-11-18) OVERRIDE SPECIAL is the player's setting, not the round's\n"
     "\tself._s = Sim.new(style)\n"
     "\tself._s.OverrideSpecial = override\n")

# ------------------------------------------------------------------------------------------------ KeyBinds
hunk("KeyBinds",
     T("""    they are free ("Restored"), otherwise it has none ("NoKey"). A main key can't be emptied; the spare can.
"""),
     T("""    they are free ("Restored"), otherwise it has none ("NoKey"). (2026-11-18, NewInkShot Settings D24, the trash; reference/
    settings_newinkshot/build/systems) Clear(id, 1) empties the whole row: the action has no keyboard / mouse key ("—"),
    stored as {}, until a key is set or the row is reset; Clear(id, 2) empties the spare.
"""))
hunk("KeyBinds",
     "\t  KeyBinds.Clear(overrides, id, slot)      -> (newOverrides, Result)   only slot 2 (the spare)\n",
     "\t  KeyBinds.Clear(overrides, id, slot)      -> (newOverrides, Result)   slot 2 = the spare; slot 1 = the whole row (D24)\n")
hunk("KeyBinds",
     '\t    Error: "UnknownAction" | "BadSlot" | "BadKey" | "Reserved" | "MainRequired"\n',
     '\t    Error: "UnknownAction" | "BadSlot" | "BadKey" | "Reserved" ("MainRequired": never since 2026-11-18, D24)\n')
hunk("KeyBinds",
     T("""-- Empties the spare (slot 2) of `id`; the main key can't be emptied ("MainRequired").
function KeyBinds.Clear(overrides: any, id: string, slot: number?): (Binds, Result)
    if byId[id] == nil then
        return failed(overrides, "UnknownAction")
    end
    local which = slot or 2
    if which == 1 then
        return failed(overrides, "MainRequired")
    elseif which ~= 2 then
        return failed(overrides, "BadSlot")
    end
    local before = KeyBinds.Resolve(overrides)
    local binds = copy(before)
    if binds[id][2] ~= nil then
        table.remove(binds[id], 2)
    end
    return finish(before, binds, emptyResult())
end"""),
     T("""--[[
    Empties keys of `id`: slot 2 (the default) = its spare. Slot 1 = (2026-11-18, NewInkShot Settings D24: the trash) the
    whole row: the action has no keyboard / mouse key at all (stored as {}, shown "—"; its fixed pad button stays) until a
    key is set or the row is reset (Reset gives its defaults back). The freed keys stay free: nobody else takes them.
]]
function KeyBinds.Clear(overrides: any, id: string, slot: number?): (Binds, Result)
    if byId[id] == nil then
        return failed(overrides, "UnknownAction")
    end
    local which = slot or 2
    if which ~= 1 and which ~= 2 then
        return failed(overrides, "BadSlot")
    end
    local before = KeyBinds.Resolve(overrides)
    local binds = copy(before)
    if which == 1 then
        binds[id] = {}
    elseif binds[id][2] ~= nil then
        table.remove(binds[id], 2)
    end
    return finish(before, binds, emptyResult())
end"""))

# ------------------------------------------------------------------------------------------------ KeyBindsController
hunk("KeyBindsController",
     '\t\t:Clear(actionId, slot?) -> Result         empties the spare (slot 2, the default); slot 1 -> "MainRequired"\n',
     '\t\t:Clear(actionId, slot?) -> Result         empties the spare (slot 2, the default); slot 1 empties the whole row\n'
     '\t\t                                          (2026-11-18, NewInkShot Settings D24: the trash; no key, "—")\n')


def main():
    os.makedirs(os.path.join(ROOT, "after"), exist_ok=True)
    os.makedirs(os.path.join(ROOT, "edits"), exist_ok=True)
    report = []
    for name, hunks in H.items():
        src = open(os.path.join(ROOT, "before", name + ".lua"), "rb").read().decode("utf-8")
        before = src.encode("utf-8")
        edits = []
        for old, new, count in hunks:
            n = src.count(old)
            if n != count:
                raise SystemExit(f"{name}: old string matches {n} times (want {count}):\n{old[:300]}")
            src = src.replace(old, new)
            e = {"old_string": old, "new_string": new}
            if count > 1:
                e["replace_all"] = True
            edits.append(e)
        after = src.encode("utf-8")
        open(os.path.join(ROOT, "after", name + ".lua"), "wb").write(after)
        json.dump(edits, open(os.path.join(ROOT, "edits", name + ".json"), "w"), ensure_ascii=False, indent=1)
        report.append(f"{name}\t{len(before)}\t{cks(before)}\t->\t{len(after)}\t{cks(after)}\t{len(hunks)} hunks")
    print("\n".join(report))


if __name__ == "__main__":
    main()

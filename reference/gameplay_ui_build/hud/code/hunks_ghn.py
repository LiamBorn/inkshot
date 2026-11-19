"""GameplayHUDNew hunks (FinalV5 piece A, 2026-11-18): the Slant HP bar, the Quick Melee pill, the ability key badges,
WeaponName to Cards on a Showcase row, D1's re-land hold. Run: python3 code/hunks_ghn.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hunklib import Script, T, finish

s = Script("GameplayHUDNew")

# 1. header
s.add(s.L(63, 64), s.L(63, 63) + T(r"""
    (2026-11-18, FinalV5: reference/gameplay_ui_build/CONTRACT.md piece A, plan reference/gameplay_ui_plan/PLAN.md D1-D10,
    M4 / M5 / M11; record reference/gameplay_ui_build/hud/CHANGES.md) A template with Screen.HealthBar (FinalV5) draws the
    slanted bar in place of Player (hidden): Outline / Missing (red) / LastHit (white) / Fill (green) / Dots, pictures cut
    by ImageRect so the slant stays (showCrop), and one number (Value). A hit sets the number and the green edge at once;
    the white chunk (the hit, from the new edge to the old) holds LastHitHold s, then fades over LastHitFade s (Quad In); a
    rise (regen) moves the edge to each new HP over RiseTime s; no overheal (D5); the live entrance (pose + pour), the map
    rule and the <= 30 % number pulse stay (no hit kick or shake). Screen.QuickPill (D9, M11): "F Quick Melee" with the
    live Melee key (the pad's stick glyph), hidden on touch (the live MELEE button) and under the map; a swing
    (WeaponController.MeleeChanged; specs: options.Melee) pops it, flashes its panel and drains the key's shade over the
    melee cooldown. Ability keys with Badge = true (D10) are badges under their cards: their background dims with the key.
    GunSlots CardLook = "Showcase": the weapon name is the Cards binder's (showName does nothing). Screen DuelReland = false
    (D1): in Duels the respawn's re-land is held (HudMotion:SetRelandHold), so the HUD stays on between the rounds.
]]
"""))

# 2. RunService
s.add(s.L(68, 68), s.L(68, 68) + T(r"""
local RunService = game:GetService("RunService") -- (2026-11-18, FinalV5) the swing source is required only in a running game
"""))

# 3. constants
s.add(s.L(144, 144), s.L(144, 144) + T(r"""
-- (2026-11-18, FinalV5 M4 / M5) the Slant HP bar (Screen.HealthBar): a hit's white chunk holds LastHitHold s, then fades
-- over LastHitFade s (Quad In); a rise (regen's 0.1 s updates) moves the green edge to each new HP over RiseTime s,
-- linearly; a cut piece thinner than CropMin (of its picture) is hidden
GameplayHUDNew.LastHitHold = 0.3
GameplayHUDNew.LastHitFade = 0.11
GameplayHUDNew.RiseTime = 0.1
GameplayHUDNew.CropMin = 0.002
-- (2026-11-18, FinalV5 M11) the Quick Melee pill (Screen.QuickPill): a swing pops it PillPop -> 1 over PillPopTime s (Back
-- Out), flashes its panel to PillFlash (alpha) and back over PillFlashTime s (Quad Out) and drains the key's shade over the
-- melee cooldown (MeleeConfig.Cooldown; MeleeCooldown s when it can't be read)
GameplayHUDNew.PillPop = 1.1
GameplayHUDNew.PillPopTime = 0.22
GameplayHUDNew.PillFlash = 0.22
GameplayHUDNew.PillFlashTime = 0.3
GameplayHUDNew.MeleeCooldown = 0.9
"""))

# 4. Options: the swing source
s.add(s.L(195, 195), s.L(195, 195) + T(r"""
    Melee: any?, -- (2026-11-18, FinalV5) swings { Changed: signal (true per swing), Cooldown: () -> (left, total) } (specs); else WeaponController's
"""))

# 5. Fields
s.add(s.L(528, 528), s.L(528, 528) + T(r"""
    _slant: any?, -- (2026-11-18, FinalV5) the Slant HP bar (Screen.HealthBar); nil: the pill bar (Player)
    _pill: any?, -- (2026-11-18, FinalV5) the Quick Melee pill (Screen.QuickPill)
    _nameToCards: boolean, -- (2026-11-18, FinalV5) GunSlots CardLook = "Showcase": the weapon name is the Cards binder's
    _relandHold: boolean, -- (2026-11-18, FinalV5 D1) this HUD holds HudMotion's re-land in Duels
"""))

# 6. the FinalV5 binders, before new()
s.add(s.L(709, 712), s.L(709, 711) + T(r"""
-- (2026-11-18, FinalV5) a cut picture of the Slant bar: its authored box in its parent's scale (left edge, width, the centre's
-- Y, the height) and its whole picture rect in px (the template sets ImageRectSize to the picture's size)
type Crop = { Part: ImageLabel, Left: number, Width: number, Y: number, H: number, Px: Vector2 }
local function cropOf(part: Instance?): Crop?
    if part == nil or not part:IsA("ImageLabel") then
        return nil
    end
    local image = part :: ImageLabel
    local px = image.ImageRectSize
    if px.X <= 0 or px.Y <= 0 then
        return nil
    end
    return {
        Part = image,
        Left = image.Position.X.Scale - image.Size.X.Scale * image.AnchorPoint.X,
        Width = image.Size.X.Scale,
        Y = image.Position.Y.Scale,
        H = image.Size.Y.Scale,
        Px = px,
    }
end

-- (2026-11-18, FinalV5) shows [a, b] (fractions of the picture's width) of a cut picture: its box and its ImageRect take the
-- same span, so the slant stays where it was drawn; hidden when thinner than CropMin
function GameplayHUDNew.showCrop(c: Crop?, a: number, b: number)
    if c == nil then
        return
    end
    local part = c.Part
    local lo, hi = math.clamp(a, 0, 1), math.clamp(b, 0, 1)
    local on = hi - lo > GameplayHUDNew.CropMin
    if part.Visible ~= on then
        part.Visible = on
    end
    if not on then
        return
    end
    local size = UDim2.fromScale(c.Width * (hi - lo), c.H)
    if part.Size ~= size then
        part.Size = size
    end
    local position = UDim2.fromScale(c.Left + c.Width * (lo + (hi - lo) * part.AnchorPoint.X), c.Y)
    if part.Position ~= position then
        part.Position = position
    end
    local offset = Vector2.new(c.Px.X * lo, 0)
    if part.ImageRectOffset ~= offset then
        part.ImageRectOffset = offset
    end
    local rect = Vector2.new(c.Px.X * (hi - lo), c.Px.Y)
    if part.ImageRectSize ~= rect then
        part.ImageRectSize = rect
    end
end

-- (2026-11-18, FinalV5 M4 / M5) the Slant HP bar's parts (Screen.HealthBar); nil without one (FinalV4: the pill bar)
local function bindSlant(root: Instance): any
    local frame = Ui.gui(root, "HealthBar")
    if frame == nil then
        return nil
    end
    local fill, dots = cropOf(frame:FindFirstChild("Fill")), cropOf(frame:FindFirstChild("Dots"))
    local value = Ui.find(frame, "Value")
    local slant = {
        Frame = frame,
        Pose = scaleOf(frame),
        Fill = fill,
        LastHit = cropOf(frame:FindFirstChild("LastHit")),
        Dots = dots,
        -- the dots' cut for a green edge f: their right edge on the fill's (DotsA + DotsB * f of the dots' width)
        DotsA = if fill ~= nil and dots ~= nil and dots.Width > 0 then (fill.Left - dots.Left) / dots.Width else 0,
        DotsB = if fill ~= nil and dots ~= nil and dots.Width > 0 then fill.Width / dots.Width else 1,
        Value = value,
        ValuePose = scaleOf(value, "HudNewPop"),
        Hp = -1, -- the last HP fraction read (-1: none yet, so the first read is no hit)
        Shown = 1, -- the green edge
        RiseFrom = 1,
        RiseTo = 1,
        RiseAt = -math.huge,
        HitFrom = 1,
        HitTo = 1,
        HitAt = -math.huge,
    }
    if slant.LastHit ~= nil then
        (slant.LastHit :: Crop).Part.Visible = false
    end
    return slant
end

-- (2026-11-18, FinalV5 M11) the Quick Melee pill's parts (Screen.QuickPill); nil without one
local function bindPill(root: Instance): any
    local frame = Ui.gui(root, "QuickPill")
    if frame == nil then
        return nil
    end
    local shade = Ui.gui(frame, "Cooldown")
    local flash = Ui.gui(frame, "Flash")
    local pill = {
        Frame = frame,
        Pose = scaleOf(frame, "Pose"),
        Key = Ui.find(frame, "Key"),
        Flash = flash,
        Shade = shade,
        Drain = if shade ~= nil then shade:FindFirstChildOfClass("UIGradient") else nil,
        DrainAt = -1,
        SwingAt = -math.huge,
        Total = GameplayHUDNew.MeleeCooldown,
        Text = nil :: string?,
    }
    if flash ~= nil then
        flash.Visible = false
    end
    if shade ~= nil then
        shade.Visible = false
    end
    return pill
end

-- (2026-11-18, FinalV5 M11) where the swings come from: options.Melee (specs), else WeaponController's MeleeChanged and
-- GetMeleeCooldown (required only in a running game, never in Edit)
local function meleeSource(options: Options): any
    if options.Melee ~= nil then
        return options.Melee
    end
    if not RunService:IsRunning() then
        return nil
    end
    local unit = requireSibling({ "..", "..", "..", "..", "WeaponController" })
    if type(unit) ~= "table" or unit.MeleeChanged == nil then
        return nil
    end
    return {
        Changed = unit.MeleeChanged,
        Cooldown = function(): (number?, number?)
            if type(unit.GetMeleeCooldown) ~= "function" then
                return nil, nil
            end
            return unit:GetMeleeCooldown()
        end,
    }
end

-- (2026-11-18, FinalV5) the template's FinalV5 parts, each found by name (FinalV4 has none of them: it binds as before)
local function bindFinalV5(self: GameplayHUDNew, root: Instance, options: Options)
    -- the Slant HP bar takes over from the pill bar, which stays hidden (and out of the map rule)
    self._slant = bindSlant(root)
    if self._slant ~= nil and self._player ~= nil then
        (self._player :: GuiObject).Visible = false
        self._player = nil
    end
    -- the Quick Melee pill and its swings
    local pill = bindPill(root)
    self._pill = pill
    if pill ~= nil then
        local source = meleeSource(options)
        local signal = if type(source) == "table" then source.Changed else nil
        if type(signal) == "table" and type(signal.Connect) == "function" then
            local ok, connection = pcall(function()
                return signal:Connect(function(active: any)
                    if active ~= true then
                        return
                    end
                    local total: number? = nil
                    if type(source.Cooldown) == "function" then
                        local okCooldown, _, all = pcall(source.Cooldown)
                        total = if okCooldown and type(all) == "number" and all > 0 then all else nil
                    end
                    if total == nil then
                        local melee = config("MeleeConfig")
                        total = if type(melee) == "table" and type(melee.Cooldown) == "number" and melee.Cooldown > 0 then melee.Cooldown else GameplayHUDNew.MeleeCooldown
                    end
                    pill.SwingAt = self._now
                    pill.Total = total
                end)
            end)
            if ok and connection ~= nil and (typeof(connection) == "RBXScriptConnection" or (type(connection) == "table" and type(connection.Disconnect) == "function")) then
                table.insert(self._connections, connection)
            end
        end
    end
    -- (D1) in Duels the respawn's re-land is held: the HUD stays on between the rounds
    local motion = self._motion
    if root:GetAttribute("DuelReland") == false and motion ~= nil and type(motion.SetRelandHold) == "function" then
        local store = self._store
        local ok = pcall(motion.SetRelandHold, motion, function(): boolean
            local match = if store ~= nil then store.Match else nil
            return type(match) == "table" and match.ModeId == "Duel"
        end)
        self._relandHold = ok
    end
end

""") + s.L(712, 712))

# 7. the literal
s.add(s.L(782, 783), s.L(782, 782) + T(r"""
        _slant = nil,
        _pill = nil,
        _nameToCards = false,
        _relandHold = false,
""") + s.L(783, 783))

# 8. the weapon name's states (Showcase: Cards')
s.add(s.L(812, 814), T(r"""
    -- the weapon name's states. (2026-11-18, FinalV5) a GunSlots with CardLook = "Showcase" leaves the name's text and looks
    -- to the Cards binder (showName does nothing there)
    self._nameToCards = self._slotsFrame ~= nil and (self._slotsFrame :: GuiObject):GetAttribute("CardLook") == "Showcase"
    local name = if self._nameToCards then nil else self._weaponName
    if name ~= nil then
"""))

# 9. bind the FinalV5 parts
s.add(s.L(1002, 1002), T(r"""
    -- (2026-11-18, FinalV5) the Slant HP bar, the Quick Melee pill, D1 (none of them on FinalV4)
    local okV5, errV5 = pcall(bindFinalV5, self, root, options)
    if not okV5 then
        warn("[GameplayHUDNew] FinalV5 parts: " .. tostring(errV5))
    end
""") + s.L(1002, 1002))

# 10. stepSlant + the branch in stepPlayer
s.add(s.L(1039, 1040), T(r"""
-- (2026-11-18, FinalV5 M4 / M5) the Slant bar: the live entrance (pose + pour) and number; a hit cuts the green at once and
-- shows the white chunk (LastHitHold, then LastHitFade Quad In); a rise moves the edge linearly; Missing (red) is the rest
local function stepSlant(self: GameplayHUDNew, now: number, entry: any)
    local s = self._slant :: any
    setScale(s.Pose, pose(self, "Health", now).Scale)
    if entry == nil then
        return
    end
    local max = if entry.MaxHP > 0 then entry.MaxHP else 200
    local hp = if entry.Alive then math.clamp(entry.HP, 0, max) else 0 -- (D5) no overheal: the bar ends at MaxHP
    local fraction = hp / max
    local fill = pour(self, "Health", now)
    local target = fraction * fill
    if s.Hp >= 0 and fraction < s.Hp - 1e-4 then
        -- (M4) a hit: the white chunk from the new edge to the old (the edge as it was drawn)
        s.HitFrom, s.HitTo, s.HitAt = target, math.max(s.Shown, target), now
    end
    s.Hp = fraction
    if target < s.Shown or fill < 1 then
        s.Shown = target
        s.RiseTo = target
        s.RiseAt = -math.huge
    elseif target > s.Shown then
        -- (M5) a rise (regen's 0.1 s updates): to each new value over RiseTime s, linearly
        if target ~= s.RiseTo or s.RiseAt == -math.huge then
            s.RiseFrom, s.RiseTo, s.RiseAt = s.Shown, target, now
        end
        local u = math.clamp((now - s.RiseAt) / GameplayHUDNew.RiseTime, 0, 1)
        s.Shown = s.RiseFrom + (s.RiseTo - s.RiseFrom) * u
    end
    local shown = s.Shown
    GameplayHUDNew.showCrop(s.Fill, 0, shown)
    GameplayHUDNew.showCrop(s.Dots, 0, if shown > GameplayHUDNew.CropMin then s.DotsA + s.DotsB * shown else 0)
    local age = now - s.HitAt
    local hold, fade = GameplayHUDNew.LastHitHold, GameplayHUDNew.LastHitFade
    local alpha = if age < 0 then 0 elseif age < hold then 1 elseif age < hold + fade then 1 - ((age - hold) / fade) ^ 2 else 0
    local chunk = s.LastHit :: Crop?
    if chunk ~= nil then
        if alpha > 0.001 then
            GameplayHUDNew.showCrop(chunk, math.max(s.HitFrom, shown), s.HitTo)
            imageAlpha(chunk.Part, alpha)
        elseif chunk.Part.Visible then
            chunk.Part.Visible = false
        end
    end
    local shownHp = if fill < 1 then math.floor(max * shown + 0.5) else math.floor(hp + 0.5)
    setText(s.Value, tostring(shownHp))
    local low = fraction <= GameplayHUDNew.CritAt and entry.Alive
    setScale(s.ValuePose, if low then 1 + 0.06 * math.max(0, math.sin(now * 7.5)) else 1)
    self._inspect.Hp = {
        Look = "Slant",
        Fraction = fraction,
        Shown = shown,
        Low = low,
        Value = shownHp,
        LastHit = if alpha > 0.001 then { From = math.max(s.HitFrom, shown), To = s.HitTo, Alpha = alpha } else nil,
    }
end

""") + s.L(1039, 1039) + T(r"""
    if self._slant ~= nil then
        stepSlant(self, now, entry) -- (2026-11-18, FinalV5) the Slant bar instead
        return
    end
""") + s.L(1040, 1040))

# 11. showName: a Showcase row draws its own name
s.add(s.L(1218, 1222), s.L(1218, 1219) + T(r"""
    if frame == nil or self._nameToCards then
        return -- (2026-11-18, FinalV5) a Showcase row draws its own name (Cards)
    end
"""))

# 12. the key badge dims with its letter
s.add(s.L(1451, 1451), s.L(1451, 1451) + T(r"""
        -- (2026-11-18, FinalV5 D10) a key drawn as a badge under its card (Badge = true): its background dims with its letter
        local badge = ability.KeyText
        if badge ~= nil and badge:IsA("GuiObject") and badge:GetAttribute("Badge") == true then
            local base = tonumber(badge:GetAttribute("BadgeBg")) or 0.1
            local t = 1 - (1 - base) * (if locked or ability.Soon then 0.45 else 1)
            if math.abs(badge.BackgroundTransparency - t) > 1e-3 then
                badge.BackgroundTransparency = t
            end
        end
"""))

# 13. stepPill, before stepVersion
s.add(s.L(1513, 1513), T(r"""
-- (2026-11-18, FinalV5 M11) the Quick Melee pill: the live Melee key (none on touch: the live MELEE button there), shown
-- while melee is on (MeleeConfig.Enabled) and the map is shut; a swing pops it PillPop -> 1 (Back Out), flashes its panel
-- (Quad Out) and drains the key's shade top-down over the cooldown (Linear)
local function outBack(u: number): number
    local k = 1.70158
    return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end
local function stepPill(self: GameplayHUDNew, frame: FrameInfo, now: number, info: StepInfo)
    local p = self._pill :: any
    if p == nil then
        return
    end
    local device = frame.Device
    local key = if device == "Touch" then "" else keyText("Melee", device)
    local enabled = true
    local melee = config("MeleeConfig")
    if type(melee) == "table" and type(melee.Enabled) == "function" then
        local ok, on = pcall(melee.Enabled)
        enabled = not ok or on ~= false
    end
    local shown = key ~= "" and enabled and info.MapOpen ~= true
    if p.Frame.Visible ~= shown then
        p.Frame.Visible = shown
    end
    if key ~= p.Text then
        p.Text = key
        setText(p.Key, key)
    end
    local age = now - p.SwingAt
    local popTime, flashTime = GameplayHUDNew.PillPopTime, GameplayHUDNew.PillFlashTime
    local pop = if age >= 0 and age < popTime then GameplayHUDNew.PillPop + (1 - GameplayHUDNew.PillPop) * outBack(age / popTime) else 1
    setScale(p.Pose, pose(self, "Weapons", now).Scale * pop)
    local flash = if age >= 0 and age < flashTime then (1 - age / flashTime) ^ 2 else 0
    local glow = p.Flash :: GuiObject?
    if glow ~= nil then
        local on = flash > 0.001
        if glow.Visible ~= on then
            glow.Visible = on
        end
        local t = 1 - GameplayHUDNew.PillFlash * flash
        if on and math.abs(glow.BackgroundTransparency - t) > 1e-3 then
            glow.BackgroundTransparency = t
        end
    end
    local left = if age >= 0 and age < p.Total then 1 - age / p.Total else 0
    local shade = p.Shade :: GuiObject?
    if shade ~= nil then
        local on = left > 0.002
        if shade.Visible ~= on then
            shade.Visible = on
        end
        local drain = p.Drain :: UIGradient?
        if on and drain ~= nil then
            -- the shade's top edge moves down: clear above 1 - left, its 55 % black below (a hard step)
            local edge = math.floor((1 - left) * 1000 + 0.5) / 1000
            if edge ~= p.DrainAt then
                p.DrainAt = edge
                local cut = math.min(edge, 0.998)
                drain.Transparency = if edge <= 0.001
                    then NumberSequence.new(0)
                    else NumberSequence.new({
                        NumberSequenceKeypoint.new(0, 1),
                        NumberSequenceKeypoint.new(cut, 1),
                        NumberSequenceKeypoint.new(cut + 0.001, 0),
                        NumberSequenceKeypoint.new(1, 0),
                    })
            end
        end
    end
    self._inspect.Pill = { Shown = shown, Key = key, Pop = pop, Flash = flash, Cooldown = left }
end

""") + s.L(1513, 1513))

# 14. the map rule: the Slant bar steps aside too
old14 = s.L(1557, 1557)
assert old14.count("if self._status ~= nil then self._status:Frame() else nil }") == 1
s.add(old14, old14.replace("if self._status ~= nil then self._status:Frame() else nil }",
                           "if self._status ~= nil then self._status:Frame() else nil, if self._slant ~= nil then self._slant.Frame else nil }"))

# 15. the pill's stage
s.add(s.L(1584, 1584), s.L(1584, 1584) + T(r"""
        { "pill", function() stepPill(self, frame, now, info) end }, -- (2026-11-18, FinalV5)
"""))

# 16. Reset
s.add(s.L(1606, 1609), s.L(1606, 1609) + T(r"""
    local slant = self._slant
    if slant ~= nil then
        -- (2026-11-18, FinalV5) the Slant bar starts over: no chunk, no rise, the next HP read as it is
        slant.Hp, slant.Shown, slant.RiseAt, slant.HitAt = -1, 1, -math.huge, -math.huge
    end
    if self._pill ~= nil then
        self._pill.SwingAt = -math.huge
    end
"""))

# 17. Inspect
s.add(s.L(1633, 1633), s.L(1633, 1633) + T(r"""
    out.NameToCards = self._nameToCards -- (2026-11-18, FinalV5)
    out.RelandHold = self._relandHold
"""))

# 18. Destroy: the hold goes with this HUD
s.add(s.L(1655, 1656), s.L(1655, 1655) + T(r"""
    -- (2026-11-18, FinalV5 D1) the re-land hold goes with this HUD
    local motion = self._motion
    if self._relandHold and motion ~= nil and type(motion.SetRelandHold) == "function" then
        pcall(motion.SetRelandHold, motion, nil)
        self._relandHold = false
    end
""") + s.L(1656, 1656))

finish(s)

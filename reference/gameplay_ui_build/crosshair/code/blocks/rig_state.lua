
------------------------------------------------------------------------------------------------
-- (2026-11-18, FinalV5: reference/gameplay_ui_plan/PLAN.md round 3 point 2) The ammo bar's state and parts
------------------------------------------------------------------------------------------------

local function newBar(): BarState
    return {
        On = false,
        Weapon = nil,
        Mag = 0,
        Record = nil,
        Pending = {},
        Lit = 0,
        Reloading = false,
        ReloadFrom = NEVER,
        ReloadTo = NEVER,
        ReloadRecord = nil,
        LandedUntil = NEVER,
        DoneAt = NEVER,
        EmptyAt = NEVER,
        Alpha = 0,
        TickAlpha = 0,
        Fill = 0,
        Pop = 1,
        Flash = 0,
        Low = false,
        Drawn = "None",
        Ticks = 0,
    }
end

-- The switch: a Crosshair box with ArcLook = "Ticks" (the FinalV5 template) draws the ammo bar in place of the ink arc.
local function barOn(crosshair: Instance?): boolean
    return crosshair ~= nil and crosshair:GetAttribute("ArcLook") == "Ticks"
end

local function finiteNumber(value: any): number?
    return if type(value) == "number" and value == value and value > -math.huge and value < math.huge then value else nil
end

-- A gun's Magazine block (WeaponConfig: Size, ReloadTime), nil without one: the fallback for an input without MagSize or
-- ReloadEndsAt.
local function magazineOf(weaponId: string?): any
    local def = if weaponId ~= nil then (WeaponConfig.Weapons :: any)[weaponId] else nil
    local magazine = if type(def) == "table" then def.Magazine else nil
    return if type(magazine) == "table" then magazine else nil
end

-- The bar's parts, made once (hidden until drawn) in the ink arc's layers: the track, the ticks and the one-round tick,
-- the solid ring with its cut. A "Ticks" box makes them at the bind (a screen fade records them), else the first frame.
local function buildBar(self: RigData): BarParts
    local existing = self._barParts
    if existing ~= nil then
        return existing
    end
    local z = self._zBase + 6
    local white = LOOK.White
    local lit = 1 - BAR.Lit.Opacity -- a full magazine: what a screen fade records before the first frame
    local track = newImage(self, "AmmoTrack", z, white, BAR.RingImage)
    local ticks: { Part } = {}
    for index = 1, BAR.Pool do
        local frame = newFrame(self._root, "AmmoTick" .. index, z + 1, white, false)
        frame.BackgroundTransparency = lit
        local part = newPart(frame)
        table.insert(self._all, part)
        ticks[index] = part
    end
    local round = newImage(self, "AmmoRound", z + 1, white, BAR.RingImage)
    local fill = newImage(self, "AmmoFill", z + 2, white, BAR.RingImage)
    for _, part in { round, fill } do
        (part.Frame :: ImageLabel).ImageTransparency = lit
    end
    local cut = Instance.new("UIGradient")
    cut.Name = "Cut"
    cut.Parent = fill.Frame
    local parts: BarParts = { Track = track, Ticks = ticks, Round = round, Fill = fill, Cut = cut, CutShare = -1 }
    self._barParts = parts
    -- a running client warms the picture (made at runtime, so a first reload never draws it blank)
    if RunService:IsRunning() and RunService:IsClient() then
        local holders = { fill.Frame }
        task.spawn(function()
            pcall(function()
                game:GetService("ContentProvider"):PreloadAsync(holders)
            end)
        end)
    end
    return parts
end

-- The bar's state from GameplayScreen's frame input: the gun in hand; its magazine (MagSize, the record's, else the
-- gun's Magazine block; 0 = the slot fires from the tank); the record's Ammo less the shots predicted since (Shot); the
-- reload and its end (ReloadEndsAt on ServerNow's clock, else the gun's ReloadTime from when it was seen). Nothing on a
-- box without the bar.
local function stepBar(self: RigData, now: number, input: StepInput)
    local bar = self._bar
    bar.On = barOn(self._crosshair)
    if not bar.On then
        return
    end
    local weaponId = input.WeaponId
    local magazine = magazineOf(weaponId)
    local given = finiteNumber(input.MagSize)
    local size = if given ~= nil then given elseif magazine ~= nil and type(magazine.Size) == "number" then magazine.Size else 0
    local mag = math.max(0, math.floor(size + 0.5))
    local ammo = finiteNumber(input.Ammo)
    local record = if ammo ~= nil then math.max(0, math.floor(ammo + 1e-6)) else nil
    local reloading = input.Reloading == true and mag > 0
    if weaponId ~= bar.Weapon then
        -- M10: another gun (or none): the bar is rebuilt for its magazine at once; predictions, a reload (the switch
        -- cancels it: the live rule), the flash and the pop don't carry over
        bar.Weapon = weaponId
        table.clear(bar.Pending)
        bar.Reloading = false
        bar.LandedUntil = NEVER
        bar.DoneAt = NEVER
        bar.EmptyAt = NEVER
        bar.Record = record
        bar.Lit = math.clamp(if record ~= nil then record else mag, 0, mag)
    end
    -- each round the record dropped takes the oldest prediction; one it never took (a refused shot) lights again
    local before = bar.Record
    if record ~= nil and before ~= nil and record < before then
        for _ = 1, math.min(before - record, #bar.Pending) do
            table.remove(bar.Pending, 1)
        end
    end
    while #bar.Pending > 0 and now - bar.Pending[1] > BAR.Predict do
        table.remove(bar.Pending, 1)
    end
    bar.Record = record
    bar.Mag = mag
    -- M8 / M9: a reload starts (the ticks hide, the solid ring rises) and lands (every tick lit, the pop); one cut short
    -- well before its end lands nothing
    if reloading and not bar.Reloading then
        bar.ReloadFrom = now
        bar.ReloadTo = now + (if magazine ~= nil and type(magazine.ReloadTime) == "number" then magazine.ReloadTime else BAR.ReloadTime)
        bar.ReloadRecord = record
        table.clear(bar.Pending)
    elseif not reloading and bar.Reloading and now >= bar.ReloadTo - BAR.EndSlack then
        bar.DoneAt = now
        bar.LandedUntil = now + BAR.Landed
    end
    bar.Reloading = reloading
    if reloading then
        local ends, server = finiteNumber(input.ReloadEndsAt), finiteNumber(input.ServerNow)
        if ends ~= nil and server ~= nil then
            bar.ReloadTo = now + (ends - server)
        end
    end
    -- the lit ticks: the record less the predictions; a landed reload shows full until its rounds arrive
    local lit = (if record ~= nil then record else mag) - #bar.Pending
    if now < bar.LandedUntil and record == bar.ReloadRecord then
        lit = mag
    end
    lit = math.clamp(lit, 0, mag)
    -- M7: the shot that empties the magazine flashes the spent ticks pink once (a switch to an empty gun doesn't)
    if lit == 0 and bar.Lit > 0 and mag > 0 and not reloading then
        bar.EmptyAt = now
    end
    bar.Lit = lit
end


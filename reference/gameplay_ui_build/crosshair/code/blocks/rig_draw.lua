
------------------------------------------------------------------------------------------------
-- (2026-11-18, FinalV5: PLAN.md round 3 point 2, §5 M6-M9 / M14) The ammo bar
------------------------------------------------------------------------------------------------

-- The arc's low pulse (I4) on the bar's white: toward ARC.Low.Color, up to Mix of the way, at PulseRate.
local function lowPulse(color: Color3, now: number): Color3
    local low = ARC.Low
    return color:Lerp(low.Color, low.Mix * (0.5 + 0.5 * math.sin(now * low.PulseRate)))
end

-- Cuts the solid ring (the AmmoRing picture: the ring's centre on its top-left corner) to `share` of its quarter from
-- the bottom end: a hard UIGradient step along the radius at the fill's front. Measured in Studio (2026-11-18,
-- reference/gameplay_ui_build/crosshair/captures): a gradient turned by r degrees runs edge to edge through the
-- picture's centre, so a point p (0..1 of the picture from its top-left) sits at
-- t = 0.5 + ((p.X - 0.5) cos r + (p.Y - 0.5) sin r) max(|cos r|, |sin r|).
local function cutRing(parts: BarParts, share: number)
    if math.abs(parts.CutShare - share) < 1e-4 then
        return
    end
    parts.CutShare = share
    if share >= BAR.FullShare then
        parts.Cut.Rotation = 0
        parts.Cut.Transparency = NumberSequence.new(0)
        return
    end
    local turn = BAR.From - (BAR.From - BAR.To) * share + 90 -- the front's angle + 90: the step runs along the radius
    local c, s = math.cos(math.rad(turn)), math.sin(math.rad(turn))
    local m = math.max(math.abs(c), math.abs(s))
    local at = 0.5 - 0.5 * (c + s) * m -- the ring's centre (the corner): hidden before it, shown after
    parts.Cut.Rotation = turn
    parts.Cut.Transparency = cropSequence({ { at - BAR.Edge * m / BAR.RingBox, 1 }, { at, 0 } })
end

-- The ammo bar for this frame, in place of the ink arc: the ticks (Frames) on the quarter ring and the solid ring (the
-- AmmoRing picture, cut). Everything turns with the rig (d.Tilt), shakes on a refused trigger (the arc's I5) and pops
-- about the ring's centre when a reload lands (M9); transparencies only while no fade owns the screen.
local function drawBar(self: RigData, d: Draw, now: number)
    local bar = self._bar
    bar.On = true
    local parts = buildBar(self)
    local crosshair = self._crosshair
    local reduced = self._s.Reduced
    local still = d.Still
    local frameId = d.Frame
    local tilt = d.Tilt
    bar.Drawn = "None"
    bar.Ticks = 0
    bar.Fill = 0
    bar.Flash = 0
    bar.Low = false
    bar.TickAlpha = 0
    -- D24: on while a gun is held (ArcAlways); ArcAlways = false: the arc's fade (GameplayScreen's SetGaugeAlpha)
    local alpha = if bar.Weapon == nil then 0 elseif crosshair:GetAttribute("ArcAlways") == false then smooth(self._gaugeShow) else 1
    alpha *= d.Alpha
    bar.Alpha = alpha
    -- M9: the landed pop (quad out); none with reduced motion
    local P = BAR.Pop
    local popAge = (now - bar.DoneAt) / P.Time
    local pop = if not reduced and popAge >= 0 and popAge < 1 then 1 + (P.Scale - 1) * (1 - popAge) ^ 2 else 1
    bar.Pop = pop
    if alpha <= 0.002 then
        return
    end
    -- I5: a refused trigger shakes the bar along x and flashes its spent ticks red
    local R = ARC.Refused
    local since = now - self._refusedAt
    local shake = if not reduced and since >= 0 and since < R.Shake
        then R.Amplitude * (1 - since / R.Shake) * math.sin(2 * math.pi * R.Rate * since)
        else 0
    local refused = not still and since >= 0 and since < R.Flash * 2 * R.Flashes and (since // R.Flash) % 2 == 0
    local look = if crosshair:GetAttribute("AmmoBarLook") == "Video" then BAR.Looks.Video else BAR.Looks.Plan
    local centre: Vector2 = BAR.Centre
    local function place(x: number, y: number): (number, number)
        return rotate(centre.X + (x - centre.X) * pop + shake, centre.Y + (y - centre.Y) * pop, tilt)
    end
    local half = BAR.RingBox / 2
    local rx, ry = place(centre.X + half, centre.Y + half)
    local box = BAR.RingBox * pop
    local function ring(part: Part, color: Color3, opacity: number)
        putScaled(part, frameId, rx, ry, box, box, tilt, 1 - clamp(opacity, 0, 1), color, still)
    end
    local lit = BAR.Lit
    -- the solid ring from the bottom end to `share`, over the look's track (the video's dark one; none in the plan's)
    local function solid(share: number, color: Color3)
        local track = look.Track
        if track.Opacity > 0 then
            ring(parts.Track, track.Color, track.Opacity * alpha)
        end
        bar.Fill = share
        if share > BAR.MinShare then
            cutRing(parts, share)
            ring(parts.Fill, color, lit.Opacity * alpha)
        end
    end
    local mag = bar.Mag
    if mag <= 0 then
        -- the slot fires from the tank (the grenade): the solid ring is the ink tank (the live gauge: its eased share and
        -- its low pulse), white
        bar.Low = self._gaugeLow
        solid(self._gaugeFraction, if self._gaugeLow then lowPulse(lit.Color, now) else lit.Color)
        bar.Drawn = "Ink"
        return
    end
    local tickAlpha = 1
    if bar.Reloading then
        -- M8: the ticks hide (quad out) and the solid ring rises from the bottom end over the reload (linear)
        local u = clamp((now - bar.ReloadFrom) / BAR.Hide, 0, 1)
        tickAlpha = (1 - u) ^ 2
        local span = bar.ReloadTo - bar.ReloadFrom
        solid(if span > 1e-3 then clamp((now - bar.ReloadFrom) / span, 0, 1) else 1, lit.Color)
        bar.Drawn = "Reload"
    else
        bar.Drawn = "Ticks"
    end
    bar.TickAlpha = tickAlpha
    if tickAlpha <= 0.002 then
        return
    end
    -- the ticks, lit from the bottom end: the low pulse (the live rule; never a full magazine); the spent ones in the
    -- look's dim, flashing pink once when the magazine empties (M7) and red on a refused trigger
    local count = bar.Lit
    local low = not bar.Reloading and count < mag and AmmoModel.isLow(count, mag)
    bar.Low = low
    local litColor = if low then lowPulse(lit.Color, now) else lit.Color
    local E = BAR.Empty
    local flashAge = (now - bar.EmptyAt) / E.Time
    local flash = if flashAge >= 0 and flashAge < 1 then (1 - flashAge) ^ 2 else 0
    bar.Flash = flash
    local spent = look.Spent
    local spentColor = spent.Color:Lerp(E.Color, flash)
    local spentOpacity = lerp(spent.Opacity, E.Opacity, flash)
    if refused then
        spentColor = R.Color
        spentOpacity = R.Opacity
    end
    local a = alpha * tickAlpha
    if mag == 1 then
        -- a one-round magazine (the rocket): its tick is the whole ring
        local on = count >= 1
        ring(parts.Round, if on then litColor else spentColor, (if on then lit.Opacity else spentOpacity) * a)
        bar.Ticks = 1
        if bar.Drawn == "Ticks" then
            bar.Drawn = "Round"
        end
        return
    end
    if mag > #parts.Ticks then
        -- more rounds than the pool: the solid ring as their share
        if not bar.Reloading then
            solid(count / mag, litColor)
            bar.Drawn = "Share"
        end
        return
    end
    local step = (BAR.From - BAR.To) / mag
    local width = math.rad(step * (if mag > BAR.Few then BAR.Share else BAR.ShareFew))
    local mid = (BAR.Inner + BAR.Outer) / 2
    local chord = 2 * mid * math.sin(width / 2) * pop
    local depth = (BAR.Outer - BAR.Inner) * pop
    for index = 1, mag do
        local angle = BAR.From - (index - 0.5) * step
        local rad = math.rad(angle)
        local x, y = place(centre.X + mid * math.cos(rad), centre.Y + mid * math.sin(rad))
        local on = index <= count
        local opacity = if on then lit.Opacity else spentOpacity
        putScaled(parts.Ticks[index], frameId, x, y, chord, depth, angle - 90 + tilt, 1 - opacity * a, if on then litColor else spentColor, still)
    end
    bar.Ticks = mag
end


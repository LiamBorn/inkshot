--!strict
-- Hud/FinalV5Crosshair (2026-11-18, FinalV5 piece C: reference/gameplay_ui_build/crosshair/CHANGES.md; plan
-- reference/gameplay_ui_plan/PLAN.md round 3 point 2, D24 / D25, §5 M6-M9 / M14) — CrosshairRig's ammo bar, drawn in
-- place of the ink arc on a Crosshair box with ArcLook = "Ticks" (the FinalV5 template): one white tick per round of the
-- gun in hand on the board's quarter ring, lit from its bottom end; a shot (predicted); a top-up; low; empty (one pink
-- flash); the reload's rising solid ring (ReloadEndsAt); the landed pop; a switch; the grenade's ink ring; the rocket's
-- one-round ring; idle (no fade); the squid tilt; a refused trigger; the video look; a box without it (FinalV4) exactly
-- as before. Benches on DETACHED frames driven by a synthetic clock (like Hud/CrosshairNew), then GameplayScreen on a
-- detached copy of the FinalV5 template (the draft before the swap, the live template after it) and the RELOAD / NO INK
-- warning's font.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local TestKit = require(ServerStorage.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local CrosshairRig = require(MatchHudFolder.Screens.CrosshairRig)
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local InkWarning = require(MatchHudFolder.Screens.InkWarning)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local DT = 1 / 240
local BAR: any = CrosshairConfig.AmmoBar
local ARC: any = CrosshairConfig.Arc
local INK = Color3.fromHex("#a6f01a")
local WHITE = Color3.new(1, 1, 1)
local PINK = Color3.fromHex("#F43476")
local MID = (56.4 + 64.8) / 2 -- the ring's middle radius
local LIT_T = 1 - 0.95 -- a lit tick's transparency
local SPENT_T = 1 - 0.22 -- a spent tick's (the plan's look)

type Bench = {
    Rig: any,
    Host: ScreenGui,
    Crosshair: Frame,
    Now: number,
    Server: number,
    Input: { [string]: any },
    Share: number,
    Low: boolean,
    Show: number,
}

-- The magazine of a gun in WeaponConfig (0 without one).
local function magOf(weaponId: string): number
    local def = (WeaponConfig.Weapons :: any)[weaponId]
    local magazine = if type(def) == "table" then def.Magazine else nil
    return if type(magazine) == "table" then magazine.Size else 0
end

-- A rig in a 200 x 200 "Crosshair" frame of a ScreenGui that is never parented: ArcLook = "Ticks" + ArcAlways (the FinalV5
-- template's switches) unless `arc`; `weaponId` in hand with a full magazine, MagSize given (GameplayScreen's input).
local function bench(weaponId: string?, arc: boolean?): Bench
    local host = Instance.new("ScreenGui")
    host.Name = "FinalV5CrosshairSpec"
    local crosshair = Instance.new("Frame")
    crosshair.Name = "Crosshair"
    crosshair.BackgroundTransparency = 1
    crosshair.Size = UDim2.fromOffset(200, 200)
    crosshair:SetAttribute("CrosshairStyle", "New")
    crosshair:SetAttribute("GaugeStyle", "Arc")
    if arc ~= true then
        crosshair:SetAttribute("ArcLook", "Ticks")
        crosshair:SetAttribute("ArcAlways", true)
    end
    crosshair.Parent = host
    local id = weaponId or "InkAK"
    local size = magOf(id)
    return {
        Rig = CrosshairRig.new(crosshair),
        Host = host,
        Crosshair = crosshair,
        Now = 10,
        Server = 1000,
        Share = 1,
        Low = false,
        Show = 1,
        Input = {
            WeaponId = id,
            Spread = CrosshairRig.minSpread(id),
            Charge = 0,
            Zoom = 0,
            Hostile = false,
            Squid = false,
            Swim = 1,
            Lateral = 0,
            YawRate = 0,
            Reloading = false,
            Ammo = size,
            MagSize = size,
            Reduced = false,
        },
    }
end

-- Steps and renders `seconds` of frames (at least one) after applying `changes` (they stay); the gauge at the bench's
-- share / low / fade; the server's clock runs with the frames.
local function run(b: Bench, seconds: number, changes: { [string]: any }?): any
    for key, value in changes or {} do
        b.Input[key] = value
    end
    local frames = math.max(1, math.ceil(seconds / DT - 1e-6))
    for _ = 1, frames do
        b.Now += DT
        b.Server += DT
        local input = table.clone(b.Input)
        input.ServerNow = b.Server
        b.Rig:Step(b.Now, DT, input)
        b.Rig:SetGauge(b.Share, b.Low, INK)
        b.Rig:SetGaugeAlpha(b.Show)
        b.Rig:Render(b.Now, false)
    end
    return b.Rig:Inspect()
end

-- A reload of `seconds` starts on the next frame (ReloadEndsAt on the bench's server clock); returns the frame's view.
local function reload(b: Bench, seconds: number): any
    return run(b, DT, { Reloading = true, ReloadEndsAt = b.Server + DT + seconds })
end

local function close(b: Bench)
    b.Rig:Destroy()
    b.Host:Destroy()
end

local function part(b: Bench, name: string): any
    return b.Rig:Inspect().Root:FindFirstChild(name)
end

local function shown(b: Bench, name: string): boolean
    local item = part(b, name)
    return item ~= nil and item.Visible == true
end

-- A part's centre and size in design px from the rig's centre (Scale of the 200 px box).
local function spot(item: GuiObject): (Vector2, Vector2)
    local p, s = item.Position, item.Size
    return Vector2.new((p.X.Scale - 0.5) * 200 + p.X.Offset, (p.Y.Scale - 0.5) * 200 + p.Y.Offset),
        Vector2.new(s.X.Scale * 200 + s.X.Offset, s.Y.Scale * 200 + s.Y.Offset)
end

local function turn(v: Vector2, degrees: number): Vector2
    local a = math.rad(degrees)
    return Vector2.new(v.X * math.cos(a) - v.Y * math.sin(a), v.X * math.sin(a) + v.Y * math.cos(a))
end

local function sameColor(a: Color3?, b: Color3?, tolerance: number?): boolean
    if a == nil or b == nil then
        return false
    end
    local e = tolerance or 2e-3
    return math.abs(a.R - b.R) <= e and math.abs(a.G - b.G) <= e and math.abs(a.B - b.B) <= e
end

-- How many AmmoTick frames are shown.
local function ticksShown(b: Bench): number
    local count = 0
    for index = 1, BAR.Pool do
        if shown(b, "AmmoTick" .. index) then
            count += 1
        end
    end
    return count
end

-- Tick `index` (1 = the bottom end) of a `mag`-round bar as the board draws it: its centre, size (along x the chord at
-- the middle radius, along y the ring's depth) and rotation; scaled by `pop` about the ring's centre.
local function tickSpot(index: number, mag: number, pop: number?): (Vector2, Vector2, number)
    local k = pop or 1
    local step = 90 / mag
    local share = if mag > 12 then 0.7 else 0.8
    local angle = 90 - (index - 0.5) * step
    local rad = math.rad(angle)
    local ring = Vector2.new(3, 1)
    local centre = ring + Vector2.new(math.cos(rad), math.sin(rad)) * MID * k
    return centre, Vector2.new(2 * MID * math.sin(math.rad(step * share) / 2), 8.4) * k, angle - 90
end

-- The worst error of the drawn ticks against tickSpot (centre px, size px, rotation degrees), turned by `tilt`.
local function tickError(b: Bench, mag: number, pop: number?, tilt: number?): number
    local worst = 0
    for index = 1, mag do
        local item = part(b, "AmmoTick" .. index)
        local centre, size = spot(item)
        local wantCentre, wantSize, wantTurn = tickSpot(index, mag, pop)
        wantCentre = turn(wantCentre, tilt or 0)
        worst = math.max(worst, (centre - wantCentre).Magnitude, (size - wantSize).Magnitude, math.abs(item.Rotation - (wantTurn + (tilt or 0))))
    end
    return worst
end

-- The solid ring's cut for `share`: the UIGradient's Rotation and the t of the ring's centre (the picture's top-left)
-- under the model measured in Studio (a turned gradient runs edge to edge through the picture's centre).
local function cutFor(share: number): (number, number)
    local r = 90 - 90 * share + 90
    local c, s = math.cos(math.rad(r)), math.sin(math.rad(r))
    return r, 0.5 - 0.5 * (c + s) * math.max(math.abs(c), math.abs(s))
end

-- A transparency sequence's value at t.
local function valueAt(sequence: NumberSequence, t: number): number
    local keys = sequence.Keypoints
    for index = 2, #keys do
        local p, q = keys[index - 1], keys[index]
        if t <= q.Time then
            local span = q.Time - p.Time
            return if span > 1e-9 then p.Value + (q.Value - p.Value) * (t - p.Time) / span else q.Value
        end
    end
    return keys[#keys].Value
end

-- 2 v 2: the viewer is id 1 (team 1) with InkAK / InkPistol / InkGrenade, slot 1 in hand, a 30-round magazine.
local function world(): Store.Store
    local store = Store.new()
    store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
    store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
    for id = 1, 4 do
        store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
        store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
        store:ApplyAttribute(id, ATTR.HP, 200)
        store:ApplyAttribute(id, ATTR.MaxHP, 200)
        store:ApplyAttribute(id, ATTR.State, CharacterState.Id.KidGround)
    end
    store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
    store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
    for name, value in {
        [ATTR.Ink] = 100,
        [ATTR.MaxInk] = 100,
        [ATTR.ActiveSlot] = 1,
        [ATTR.Ammo] = 30,
        [ATTR.MagSize] = 30,
        [ATTR.WeaponPrimary] = "InkAK",
        [ATTR.WeaponSecondary] = "InkPistol",
        [ATTR.WeaponUtility] = "InkGrenade",
    } :: { [string]: any } do
        store:ApplyAttribute(1, name, value)
    end
    return store
end

return function(t: TestKit.Context)
    t.describe("CrosshairConfig.AmmoBar: the board's quarter ring and the plan's numbers (round 3)", function()
        t.it("keeps the ring (centre + (3, 1), r 56.4-64.8, bottom end to the right), the AmmoRing picture and every number", function()
            t.expect(BAR.Centre).toBe(Vector2.new(3, 1))
            t.expect(BAR.Inner).toBeCloseTo(56.4, 1e-6)
            t.expect(BAR.Outer).toBeCloseTo(64.8, 1e-6)
            t.expect(BAR.From).toBe(90)
            t.expect(BAR.To).toBe(0)
            t.expect(BAR.RingImage).toBe("rbxassetid://89660530223561")
            t.expect(BAR.RingBox).toBeCloseTo(64.8, 1e-6)
            t.expect(BAR.Share).toBeCloseTo(0.7, 1e-6)
            t.expect(BAR.ShareFew).toBeCloseTo(0.8, 1e-6)
            t.expect(BAR.Few).toBe(12)
            t.expect(sameColor(BAR.Lit.Color, WHITE)).toBe(true) -- white, not team ink
            t.expect(BAR.Lit.Opacity).toBeCloseTo(0.95, 1e-6)
            t.expect(sameColor(BAR.Looks.Plan.Spent.Color, WHITE)).toBe(true)
            t.expect(BAR.Looks.Plan.Spent.Opacity).toBeCloseTo(0.22, 1e-6)
            t.expect(BAR.Looks.Plan.Track.Opacity).toBe(0)
            t.expect(sameColor(BAR.Empty.Color, PINK, 1e-3)).toBe(true)
            t.expect(BAR.Empty.Opacity).toBeCloseTo(0.82, 1e-6) -- the preview: 0.22 + 0.6 at the flash's peak
            t.expect(BAR.Empty.Time).toBeCloseTo(0.45, 1e-6)
            t.expect(BAR.Hide).toBeCloseTo(0.08, 1e-6)
            t.expect(BAR.Pop.Scale).toBeCloseTo(1.06, 1e-6)
            t.expect(BAR.Pop.Time).toBeCloseTo(0.22, 1e-6)
            t.expect(BAR.Pool).toBeGreaterThanOrEqual(36) -- a Deep Mag AK (30 + 6) still draws ticks
            -- the plan's magazines (the fallback when the input has no MagSize)
            for id, size in { InkAK = 30, InkBurstRifle = 24, InkShotgun = 6, InkSniper = 5, InkPistol = 12, InkRPG = 1 } :: { [string]: number } do
                t.expect(id .. " " .. magOf(id)).toBe(id .. " " .. size)
            end
        end)
    end)

    t.describe("CrosshairRig's ammo bar on a \"Ticks\" box (FinalV5)", function()
        t.it("makes its parts at the bind: a pool of ticks, the one-round ring, the solid ring (the AmmoRing picture)", function()
            local b = bench("InkAK")
            t.expect(part(b, "AmmoTick1")).never.toBeNil()
            t.expect(part(b, "AmmoTick" .. BAR.Pool)).never.toBeNil()
            t.expect(part(b, "AmmoRound")).never.toBeNil()
            local fill = part(b, "AmmoFill")
            t.expect(fill).never.toBeNil()
            t.expect(fill.Image).toBe("rbxassetid://89660530223561")
            t.expect(fill:FindFirstChild("Cut")).never.toBeNil()
            close(b)
        end)

        t.it("draws one tick per round of the held gun on the quarter ring, lit from the bottom end (AK: 30, 25 left)", function()
            local b = bench("InkAK")
            local view = run(b, 0.2, { Ammo = 25 })
            local bar = view.AmmoBar
            t.expect(bar.On).toBe(true)
            t.expect(bar.Mag).toBe(30)
            t.expect(bar.Lit).toBe(25)
            t.expect(bar.Ticks).toBe(30)
            t.expect(bar.Drawn).toBe("Ticks")
            t.expect(bar.Alpha).toBe(1)
            t.expect(ticksShown(b)).toBe(30)
            t.expect(tickError(b, 30)).toBeLessThan(0.01)
            for index = 1, 30 do
                local item = part(b, "AmmoTick" .. index)
                local want = if index <= 25 then LIT_T else SPENT_T
                t.expect(string.format("tick %d %.3f", index, item.BackgroundTransparency)).toBe(string.format("tick %d %.3f", index, want))
                t.expect(sameColor(item.BackgroundColor3, WHITE)).toBe(true)
            end
            -- the ink arc and its bubbles are off
            t.expect(shown(b, "ArcTrack")).toBe(false)
            t.expect(shown(b, "ArcFill")).toBe(false)
            t.expect(view.Bubbles).toBe(0)
            close(b)
        end)

        t.it("a shot dims the top lit tick on its frame; the record's Ammo then takes it; one it never takes lights again", function()
            local b = bench("InkAK")
            run(b, 0.2)
            b.Rig:Shot(b.Now)
            local view = run(b, DT)
            t.expect(view.AmmoBar.Lit).toBe(29)
            t.expect(view.AmmoBar.Pending).toBe(1)
            t.expect(part(b, "AmmoTick30").BackgroundTransparency).toBeCloseTo(SPENT_T, 1e-3)
            t.expect(part(b, "AmmoTick29").BackgroundTransparency).toBeCloseTo(LIT_T, 1e-3)
            view = run(b, 0.05, { Ammo = 29 }) -- the record catches up: no second tick goes
            t.expect(view.AmmoBar.Lit).toBe(29)
            t.expect(view.AmmoBar.Pending).toBe(0)
            b.Rig:Shot(b.Now) -- a shot the server never takes
            view = run(b, 0.1)
            t.expect(view.AmmoBar.Lit).toBe(28)
            view = run(b, BAR.Predict)
            t.expect(view.AmmoBar.Lit).toBe(29)
            t.expect(view.AmmoBar.Flash).toBe(0)
            t.expect(view.AmmoBar.Pop).toBe(1)
            close(b)
        end)

        t.it("a top-up relights the ticks one by one (the record's Ammo rising), with no flash or pop", function()
            local b = bench("InkAK")
            run(b, 0.1, { Ammo = 20 })
            for ammo = 21, 24 do
                local view = run(b, 0.053, { Ammo = ammo })
                t.expect(view.AmmoBar.Lit).toBe(ammo)
                t.expect(view.AmmoBar.Pop).toBe(1)
                t.expect(view.AmmoBar.Flash).toBe(0)
                t.expect(part(b, "AmmoTick" .. ammo).BackgroundTransparency).toBeCloseTo(LIT_T, 1e-3)
                t.expect(part(b, "AmmoTick" .. (ammo + 1)).BackgroundTransparency).toBeCloseTo(SPENT_T, 1e-3)
            end
            close(b)
        end)

        t.it("empty: every tick dims with one pink #F43476 flash, 0.45 s quad out (M7); a switch to an empty gun doesn't flash", function()
            local b = bench("InkAK")
            run(b, 0.2, { Ammo = 1 })
            b.Rig:Shot(b.Now)
            local emptied = b.Now
            local view = run(b, DT)
            t.expect(view.AmmoBar.Lit).toBe(0)
            t.expect(view.AmmoBar.Flash).toBeGreaterThan(0.97)
            local tick = part(b, "AmmoTick1")
            t.expect(sameColor(tick.BackgroundColor3, PINK, 0.03)).toBe(true)
            t.expect(tick.BackgroundTransparency).toBeCloseTo(1 - 0.82, 0.02)
            view = run(b, 0.225 - (b.Now - emptied), { Ammo = 0 }) -- halfway: (1 - 0.5)^2 of the flash
            local flash = (1 - (b.Now - emptied) / 0.45) ^ 2
            t.expect(view.AmmoBar.Flash).toBeCloseTo(flash, 1e-3)
            t.expect(flash).toBeCloseTo(0.25, 0.02)
            t.expect(tick.BackgroundTransparency).toBeCloseTo(1 - (0.22 + 0.6 * flash), 1e-3)
            view = run(b, 0.25)
            t.expect(view.AmmoBar.Flash).toBe(0)
            t.expect(sameColor(tick.BackgroundColor3, WHITE)).toBe(true)
            for index = 1, 30 do -- all dim
                t.expect(part(b, "AmmoTick" .. index).BackgroundTransparency).toBeCloseTo(SPENT_T, 1e-3)
            end
            -- a switch to an empty pistol: rebuilt dim at once, no flash
            view = run(b, DT, { WeaponId = "InkPistol", MagSize = 12, Ammo = 0, Spread = CrosshairRig.minSpread("InkPistol") })
            t.expect(view.AmmoBar.Mag).toBe(12)
            t.expect(view.AmmoBar.Lit).toBe(0)
            t.expect(view.AmmoBar.Flash).toBe(0)
            close(b)
        end)

        t.it("a reload hides the ticks in 0.08 s and grows the solid ring from the bottom end over the reload, from ReloadEndsAt (M8)", function()
            local b = bench("InkAK")
            run(b, 0.6, { Ammo = 0 })
            local view = reload(b, 1.6)
            local seen = b.Now
            t.expect(view.AmmoBar.Drawn).toBe("Reload")
            t.expect(view.AmmoBar.Reloading).toBe(true)
            view = run(b, 0.04)
            t.expect(view.AmmoBar.TickAlpha).toBeCloseTo((1 - (b.Now - seen) / 0.08) ^ 2, 1e-3) -- quad out
            t.expect(view.AmmoBar.TickAlpha).toBeLessThan(0.35)
            view = run(b, 0.05)
            t.expect(view.AmmoBar.TickAlpha).toBe(0)
            t.expect(ticksShown(b)).toBe(0)
            local fill = part(b, "AmmoFill")
            local cut = fill:FindFirstChild("Cut") :: UIGradient
            for _, at in { 0.4, 0.8, 1.2 } do
                view = run(b, at - (b.Now - seen))
                local share = (b.Now - seen) / 1.6 -- linear
                t.expect(view.AmmoBar.Fill).toBeCloseTo(share, 1e-3)
                t.expect(fill.Visible).toBe(true)
                t.expect(fill.ImageTransparency).toBeCloseTo(LIT_T, 1e-3)
                t.expect(sameColor(fill.ImageColor3, WHITE)).toBe(true)
                local rotation, centreT = cutFor(share)
                t.expect(cut.Rotation).toBeCloseTo(rotation, 1e-3)
                t.expect(valueAt(cut.Transparency, centreT + 0.002)).toBeCloseTo(0, 1e-3) -- the bottom end's side shows
                t.expect(valueAt(cut.Transparency, centreT - 0.03)).toBeCloseTo(1, 1e-3) -- past the front: hidden
            end
            t.expect(cut.Rotation).toBeCloseTo(90 - 90 * 0.75 + 90, 0.5) -- 1.2 of 1.6 s: the front at 22.5 degrees
            local centre, size = spot(fill) -- the picture: its top-left corner on the ring's centre
            t.expect((centre - Vector2.new(3 + 32.4, 1 + 32.4)).Magnitude).toBeLessThan(0.01)
            t.expect(size.X).toBeCloseTo(64.8, 0.01)
            -- without ReloadEndsAt: the gun's Magazine ReloadTime (the pistol's 1.1 s) from when the bar saw it
            local c = bench("InkPistol")
            local reloadTime = (WeaponConfig.Weapons :: any).InkPistol.Magazine.ReloadTime
            t.expect(reloadTime).toBeCloseTo(1.1, 1e-6)
            run(c, 0.1, { Ammo = 0 })
            run(c, DT, { Reloading = true })
            local from = c.Now
            view = run(c, 0.55)
            t.expect(view.AmmoBar.Fill).toBeCloseTo((c.Now - from) / reloadTime, 1e-3)
            close(b)
            close(c)
        end)

        t.it("a reload that lands lights every tick and pops the bar x1.06 -> 1 in 0.22 s quad out about the ring's centre (M9)", function()
            local b = bench("InkAK")
            run(b, 0.1, { Ammo = 0 })
            reload(b, 1.6)
            run(b, 1.6)
            local view = run(b, DT, { Reloading = false, Ammo = 30 })
            local landed = b.Now
            t.expect(view.AmmoBar.Drawn).toBe("Ticks")
            t.expect(view.AmmoBar.Lit).toBe(30)
            t.expect(view.AmmoBar.Pop).toBeCloseTo(1.06, 1e-6)
            t.expect(tickError(b, 30, 1.06)).toBeLessThan(0.01)
            t.expect(shown(b, "AmmoFill")).toBe(false)
            view = run(b, 0.11)
            t.expect(view.AmmoBar.Pop).toBeCloseTo(1 + 0.06 * (1 - (b.Now - landed) / 0.22) ^ 2, 1e-6)
            view = run(b, 0.12)
            t.expect(view.AmmoBar.Pop).toBe(1)
            t.expect(tickError(b, 30)).toBeLessThan(0.01)
            -- the flag clears a moment before the rounds arrive: full at once, no dip
            local c = bench("InkAK")
            run(c, 0.1, { Ammo = 0 })
            reload(c, 1.6)
            run(c, 1.6)
            view = run(c, DT, { Reloading = false })
            t.expect(view.AmmoBar.Lit).toBe(30)
            view = run(c, 0.1)
            t.expect(view.AmmoBar.Lit).toBe(30)
            view = run(c, 0.05, { Ammo = 30 })
            t.expect(view.AmmoBar.Lit).toBe(30)
            -- a reload cut short well before its end: no pop, the record's rounds
            run(c, 0.4, { Ammo = 10 })
            reload(c, 1.6)
            run(c, 0.5)
            view = run(c, DT, { Reloading = false })
            t.expect(view.AmmoBar.Pop).toBe(1)
            t.expect(view.AmmoBar.Lit).toBe(10)
            close(b)
            close(c)
        end)

        t.it("a switch rebuilds the bar for the new magazine at once (the pistol: 12 ticks at 80 % of their step) and drops a reload", function()
            local b = bench("InkAK")
            run(b, 0.2, { Ammo = 17 })
            local view = run(b, DT, { WeaponId = "InkPistol", MagSize = 12, Ammo = 12, Spread = CrosshairRig.minSpread("InkPistol") })
            t.expect(view.AmmoBar.Mag).toBe(12)
            t.expect(view.AmmoBar.Lit).toBe(12)
            t.expect(view.AmmoBar.Ticks).toBe(12)
            t.expect(ticksShown(b)).toBe(12)
            t.expect(tickError(b, 12)).toBeLessThan(0.01)
            t.expect(view.AmmoBar.Pop).toBe(1)
            t.expect(view.AmmoBar.Flash).toBe(0)
            -- a reload, then the AK back in hand: its bar at once, no ring, no pop (the switch cancels the reload)
            run(b, 0.1, { Ammo = 3 })
            reload(b, 1.1)
            run(b, 0.3)
            view = run(b, DT, { WeaponId = "InkAK", MagSize = 30, Ammo = 17, Reloading = false, Spread = CrosshairRig.minSpread("InkAK") })
            t.expect(view.AmmoBar.Drawn).toBe("Ticks")
            t.expect(view.AmmoBar.Mag).toBe(30)
            t.expect(view.AmmoBar.Lit).toBe(17)
            t.expect(view.AmmoBar.Pop).toBe(1)
            t.expect(shown(b, "AmmoFill")).toBe(false)
            -- no MagSize in the input (before GameplayScreen passes it): the gun's Magazine block
            b.Input.MagSize = nil
            for _, id in { "InkSniper", "InkShotgun", "InkBurstRifle", "InkPistol" } do
                view = run(b, DT, { WeaponId = id, Ammo = magOf(id), Spread = CrosshairRig.minSpread(id) })
                t.expect(id .. " " .. view.AmmoBar.Mag .. " " .. view.AmmoBar.Ticks).toBe(id .. " " .. magOf(id) .. " " .. magOf(id))
            end
            close(b)
        end)

        t.it("a slot without a magazine (the grenade) shows the solid ring as the ink tank: white, the gauge's share, the live low pulse", function()
            local b = bench("InkGrenade")
            b.Share = 0.4
            local view = run(b, 0.2)
            t.expect(view.AmmoBar.Mag).toBe(0)
            t.expect(view.AmmoBar.Drawn).toBe("Ink")
            t.expect(view.AmmoBar.Fill).toBeCloseTo(0.4, 1e-6)
            t.expect(ticksShown(b)).toBe(0)
            local fill = part(b, "AmmoFill")
            t.expect(fill.Visible).toBe(true)
            t.expect(sameColor(fill.ImageColor3, WHITE)).toBe(true)
            local cut = fill:FindFirstChild("Cut") :: UIGradient
            local rotation, centreT = cutFor(0.4)
            t.expect(cut.Rotation).toBeCloseTo(rotation, 1e-3)
            t.expect(valueAt(cut.Transparency, centreT + 0.002)).toBeCloseTo(0, 1e-3)
            t.expect(valueAt(cut.Transparency, centreT - 0.03)).toBeCloseTo(1, 1e-3)
            -- low ink (GameplayScreen's flag): the ring pulses toward red
            b.Low = true
            local reddest = 1
            for _ = 1, 80 do
                run(b, 0.01)
                reddest = math.min(reddest, fill.ImageColor3.G)
            end
            t.expect(reddest).toBeLessThan(0.7)
            t.expect(b.Rig:Inspect().AmmoBar.Low).toBe(true)
            -- a full tank: the whole ring, uncut
            b.Low = false
            b.Share = 1
            run(b, 0.05)
            t.expect(valueAt(cut.Transparency, 0.001)).toBeCloseTo(0, 1e-6)
            t.expect(valueAt(cut.Transparency, 0.999)).toBeCloseTo(0, 1e-6)
            close(b)
        end)

        t.it("a one-round magazine (the rocket) is one tick, the whole ring: lit when loaded, dim when spent, never low", function()
            local b = bench("InkRPG")
            local view = run(b, 0.2)
            t.expect(view.AmmoBar.Mag).toBe(1)
            t.expect(view.AmmoBar.Drawn).toBe("Round")
            t.expect(view.AmmoBar.Low).toBe(false)
            t.expect(ticksShown(b)).toBe(0)
            local round = part(b, "AmmoRound")
            t.expect(round.Visible).toBe(true)
            t.expect(round.ImageTransparency).toBeCloseTo(LIT_T, 1e-3)
            t.expect(sameColor(round.ImageColor3, WHITE)).toBe(true)
            b.Rig:Shot(b.Now)
            view = run(b, 0.6, { Ammo = 0 })
            t.expect(view.AmmoBar.Lit).toBe(0)
            t.expect(round.ImageTransparency).toBeCloseTo(SPENT_T, 1e-3)
            close(b)
        end)

        t.it("low (a quarter or less, the live rule) pulses the lit ticks toward red; the spent ones stay; 8 of 30 is not low", function()
            local b = bench("InkAK")
            local view = run(b, 0.1, { Ammo = 8 })
            t.expect(view.AmmoBar.Low).toBe(false)
            view = run(b, 0.1, { Ammo = 7 })
            t.expect(view.AmmoBar.Low).toBe(true)
            local tick = part(b, "AmmoTick1")
            local spentTick = part(b, "AmmoTick8")
            local reddest, spentWhite = 1, true
            for _ = 1, 80 do
                run(b, 0.01)
                reddest = math.min(reddest, tick.BackgroundColor3.G)
                spentWhite = spentWhite and sameColor(spentTick.BackgroundColor3, WHITE)
            end
            t.expect(reddest).toBeLessThan(0.7)
            t.expect(spentWhite).toBe(true)
            close(b)
        end)

        t.it("stays on while a gun is held: no fade 2 s after the last shot (D24); ArcAlways = false brings the arc's fade back", function()
            local b = bench("InkAK")
            b.Show = 0 -- GameplayScreen's TankIdle fade has run out
            local view = run(b, 3)
            t.expect(view.AmmoBar.Alpha).toBe(1)
            t.expect(ticksShown(b)).toBe(30)
            t.expect(view.Gauge.Alpha).toBe(0) -- Inspect's Gauge still reports the fade it ignores
            b.Crosshair:SetAttribute("ArcAlways", false)
            view = run(b, 0.1)
            t.expect(view.AmmoBar.Alpha).toBe(0)
            t.expect(ticksShown(b)).toBe(0)
            b.Crosshair:SetAttribute("ArcAlways", true)
            b.Input.WeaponId = nil -- no gun in hand: no bar
            view = run(b, 0.1)
            t.expect(view.AmmoBar.Alpha).toBe(0)
            t.expect(ticksShown(b)).toBe(0)
            close(b)
        end)

        t.it("turns with the rig in Ink Form (the squid tilt) and keeps full strength", function()
            local b = bench("InkAK")
            run(b, 0.1, { Ammo = 20 })
            local view = run(b, 0.3, { Squid = true, Lateral = 1 })
            t.expect(view.Tilt).toBeCloseTo(20, 1e-3)
            t.expect(tickError(b, 30, 1, 20)).toBeLessThan(0.02)
            t.expect(part(b, "AmmoTick1").BackgroundTransparency).toBeCloseTo(LIT_T, 1e-3)
            t.expect(part(b, "AmmoTick30").BackgroundTransparency).toBeCloseTo(SPENT_T, 1e-3)
            close(b)
        end)

        t.it("a refused trigger shakes the bar and flashes its spent ticks red (the arc's I5)", function()
            local b = bench("InkAK")
            run(b, 0.6, { Ammo = 0 })
            b.Rig:Refused(b.Now)
            local rest = tickSpot(1, 30)
            local moved, red = false, false
            for _ = 1, 40 do
                run(b, DT)
                local item = part(b, "AmmoTick1")
                moved = moved or math.abs(spot(item).X - rest.X) > 0.5
                red = red or sameColor(item.BackgroundColor3, ARC.Refused.Color, 0.01)
            end
            t.expect(moved).toBe(true)
            t.expect(red).toBe(true)
            close(b)
        end)

        t.it("AmmoBarLook = \"Video\": the video's dark spent ticks and a dark track under the rising ring", function()
            local b = bench("InkAK")
            b.Crosshair:SetAttribute("AmmoBarLook", "Video")
            local video = BAR.Looks.Video
            local view = run(b, 0.1, { Ammo = 10 })
            t.expect(view.AmmoBar.Look).toBe("Video")
            local spentTick = part(b, "AmmoTick20")
            t.expect(sameColor(spentTick.BackgroundColor3, video.Spent.Color)).toBe(true)
            t.expect(spentTick.BackgroundTransparency).toBeCloseTo(1 - video.Spent.Opacity, 1e-3)
            t.expect(part(b, "AmmoTick5").BackgroundTransparency).toBeCloseTo(LIT_T, 1e-3)
            t.expect(shown(b, "AmmoTrack")).toBe(false) -- the track only under the solid ring
            reload(b, 1.6)
            run(b, 0.5)
            t.expect(shown(b, "AmmoTrack")).toBe(true)
            t.expect(part(b, "AmmoTrack").ImageTransparency).toBeCloseTo(1 - video.Track.Opacity, 1e-3)
            b.Crosshair:SetAttribute("AmmoBarLook", "Plan") -- the plan's look has no track
            view = run(b, 0.1)
            t.expect(view.AmmoBar.Look).toBe("Plan")
            t.expect(shown(b, "AmmoTrack")).toBe(false)
            close(b)
        end)
    end)

    t.describe("a box without ArcLook (FinalV4) draws the ink arc exactly as before", function()
        t.it("makes no ammo-bar part, draws the arc with its fade, and the bar's new inputs change nothing", function()
            local b = bench("InkAK", true)
            local view = run(b, 0.3, { Ammo = 12 })
            t.expect(view.AmmoBar.On).toBe(false)
            t.expect(part(b, "AmmoTick1")).toBeNil()
            t.expect(part(b, "AmmoFill")).toBeNil()
            t.expect(shown(b, "ArcTrack")).toBe(true)
            t.expect(shown(b, "ArcFill")).toBe(true)
            t.expect(view.Gauge.Style).toBe("Arc")
            -- the same frames without the new inputs: every arc part the same
            local c = bench("InkAK", true)
            c.Input.MagSize = nil
            run(c, 0.3, { Ammo = 12 })
            for _, name in { "ArcTrack", "ArcFill", "ArcFillEnd", "ArcHighlight", "NewRing", "NewLineTR" } do
                local x, y = part(b, name), part(c, name)
                local same = x.Visible == y.Visible and x.Position == y.Position and x.Size == y.Size and x.Rotation == y.Rotation and x.ImageTransparency == y.ImageTransparency
                t.expect(name .. " " .. tostring(same)).toBe(name .. " true")
            end
            -- a shot doesn't touch it; GameplayScreen's fade still hides it
            b.Rig:Shot(b.Now)
            view = run(b, DT)
            t.expect(view.AmmoBar.Pending).toBe(0)
            b.Show = 0
            run(b, 0.1)
            t.expect(shown(b, "ArcTrack")).toBe(false)
            close(b)
            close(c)
        end)
    end)

    t.describe("GameplayScreen on the FinalV5 template (the draft before the swap, the live template after it)", function()
        local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
        local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
        local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
        local v5: Instance? = nil
        local v4: Instance? = nil
        if live ~= nil and live:GetAttribute("Version") == "FinalV5" then
            v5 = live
            v4 = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_FinalV4") else nil
        else
            v5 = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_FinalV5") else nil
            v4 = if live ~= nil and live:GetAttribute("Version") == "FinalV4" then live else nil
        end
        local serverBase = Workspace:GetServerTimeNow()
        local function frame(now: number): GameplayScreen.FrameInfo
            return {
                Dt = 1 / 60,
                Now = now,
                ServerNow = serverBase + now, -- the server's clock runs with the frames
                Device = "KeyboardMouse",
                Camera = Workspace.CurrentCamera,
            }
        end

        if v5 == nil then
            t.skip("the FinalV5 template's ammo bar (no FinalV5 template in the place)", function() end)
            return
        end
        local template = v5 :: Instance

        t.it("its Crosshair carries the ammo bar's switches (the template builder): ArcLook Ticks, ArcAlways", function()
            local screen = template:FindFirstChild("Screen")
            local crosshair = if screen ~= nil then screen:FindFirstChild("Crosshair") else nil
            t.expect(crosshair).never.toBeNil()
            if crosshair ~= nil then
                t.expect(crosshair:GetAttribute("ArcLook")).toBe("Ticks")
                t.expect(crosshair:GetAttribute("ArcAlways")).toBe(true)
                t.expect(crosshair:GetAttribute("CrosshairStyle") ~= "Classic").toBe(true)
            end
        end)

        t.it("draws the bar from the record: 30 ticks for the AK, lit = Ammo, the reload's ring and pop, the grenade's ink ring", function()
            local host = Instance.new("Folder")
            local gui = ScreenCloner.CloneScreen(template :: any, host)
            local store = world()
            local screen = GameplayScreen.new({ Gui = gui, Store = store })
            local now = 1
            local function step(seconds: number): any
                for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
                    now += 1 / 60
                    screen:Step(frame(now))
                end
                local view = (screen:Inspect() :: any).Crosshair
                return if view ~= nil then view.AmmoBar else nil
            end
            local bar = step(0.5)
            t.expect(bar).never.toBeNil()
            if bar ~= nil then
                local view = (screen:Inspect() :: any).Crosshair
                t.expect(bar.On).toBe(true)
                t.expect(bar.Mag).toBe(30)
                t.expect(bar.Lit).toBe(30)
                t.expect(bar.Drawn).toBe("Ticks")
                t.expect(bar.Alpha).toBe(1)
                local root = view.Root :: Instance
                t.expect(root:IsDescendantOf(gui)).toBe(true)
                local tick = root:FindFirstChild("AmmoTick30") :: GuiObject
                t.expect(tick ~= nil and tick.Visible).toBe(true)
                local track = root:FindFirstChild("ArcTrack") :: GuiObject
                t.expect(track ~= nil and track.Visible).toBe(false) -- the ink arc is off
                store:ApplyAttribute(1, ATTR.Ammo, 12)
                bar = step(0.2)
                t.expect(bar.Lit).toBe(12)
                store:ApplyAttribute(1, ATTR.Ammo, 0)
                bar = step(0.1)
                t.expect(bar.Lit).toBe(0)
                store:ApplyAttribute(1, ATTR.Reloading, true)
                store:ApplyAttribute(1, ATTR.ReloadEndsAt, serverBase + now + 1 / 60 + 1.6)
                bar = step(0.8)
                t.expect(bar.Drawn).toBe("Reload")
                t.expect(bar.Fill).toBeCloseTo(0.5, 0.05)
                bar = step(0.8)
                store:ApplyAttribute(1, ATTR.Reloading, false)
                store:ApplyAttribute(1, ATTR.Ammo, 30)
                bar = step(1 / 60)
                t.expect(bar.Drawn).toBe("Ticks")
                t.expect(bar.Lit).toBe(30)
                t.expect(bar.Pop).toBeGreaterThan(1.03)
                -- the grenade in hand: the solid ring is the ink tank
                store:ApplyAttribute(1, ATTR.ActiveSlot, 3)
                store:ApplyAttribute(1, ATTR.MagSize, 0)
                store:ApplyAttribute(1, ATTR.Ammo, 0)
                bar = step(0.5)
                t.expect(bar.Mag).toBe(0)
                t.expect(bar.Drawn).toBe("Ink")
                t.expect(bar.Fill).toBeCloseTo(1, 0.02)
            end
            screen:Destroy()
            host:Destroy()
        end)

        local hunk = false
        pcall(function()
            hunk = string.find((MatchHudFolder.Screens.GameplayScreen :: any).Source, "MagSize = if entry ~= nil then entry.MagSize", 1, true) ~= nil
        end)
        if hunk then
            t.it("takes the record's MagSize from GameplayScreen (a Deep Mag AK: 36 ticks)", function()
                local host = Instance.new("Folder")
                local gui = ScreenCloner.CloneScreen(template :: any, host)
                local store = world()
                store:ApplyAttribute(1, ATTR.MagSize, 36)
                store:ApplyAttribute(1, ATTR.Ammo, 36)
                local screen = GameplayScreen.new({ Gui = gui, Store = store })
                for i = 1, 30 do
                    screen:Step(frame(1 + i / 60))
                end
                local bar = (screen:Inspect() :: any).Crosshair.AmmoBar
                t.expect(bar.Mag).toBe(36)
                t.expect(bar.Ticks).toBe(36)
                screen:Destroy()
                host:Destroy()
            end)
        else
            t.skip("takes the record's MagSize from GameplayScreen (GameplayScreen's ammo-bar inputs are not in yet: hunk C1)", function() end)
        end

        t.it("RELOAD / NO INK: Luckiest Guy on FinalV5 (the warning copies the template's own label and key cap), FredokaOne on FinalV4", function()
            for _, pair in { { v5, "LuckiestGuy" }, { v4, "FredokaOne" } } :: { { any } } do
                local source = pair[1]
                if source == nil then
                    continue
                end
                local host = Instance.new("Folder")
                local gui = ScreenCloner.CloneScreen(source, host)
                local root = gui:FindFirstChild("Screen") :: Instance
                local made = InkWarning.new(root)
                t.expect(made ~= nil).toBe(true)
                if made ~= nil then
                    local warning: any = made
                    local fonts = 0
                    for _, name in { "InkWarning", "InkWarningKey" } do
                        local item = root:FindFirstChild(name, true)
                        if item ~= nil then
                            for _, label in item:GetDescendants() do
                                if label:IsA("TextLabel") then
                                    fonts += 1
                                    local family = label.FontFace.Family
                                    t.expect(name .. "." .. label.Name .. " " .. tostring(string.find(family, pair[2], 1, true) ~= nil)).toBe(name .. "." .. label.Name .. " true")
                                end
                            end
                        end
                    end
                    t.expect(fonts).toBeGreaterThan(0)
                    warning:Show("Reload", { Now = 1, Device = "KeyboardMouse" })
                    t.expect(warning:Inspect().Text).toBe("RELOAD")
                    warning:Show("NoInk", { Now = 2, Device = "KeyboardMouse" })
                    t.expect(warning:Inspect().Text).toBe("NO INK")
                    warning:Destroy()
                end
                host:Destroy()
            end
        end)
    end)
end

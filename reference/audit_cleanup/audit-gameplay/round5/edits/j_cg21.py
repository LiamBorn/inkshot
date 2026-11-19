# client_gameplay#21 (Medium), behind a switch: rocket and fireball effects follow the quality tier like the ink of
# the same blast. Switch `FireFollowsTier` on ProjectileRenderer (unset = off = today's: full counts and the light at
# any distance). On: the tier's CountScale (ShotVfxConfig.Quality: Low 0.5 / Medium 0.75 / High 1) scales the fireball's
# fire, smoke and sparks and a rocket's flame and smoke rates; past the tier's MaxDistance from the camera (120 / 170 /
# 220 studs) the fireball draws only its flash (the ink and the camera shake as before) and a rocket's flame, smoke and
# glow go dark until it comes back in range. The tier is the one the shot VFX already use (refreshed every 2 s).
C = 'StarterPlayer.StarterPlayerScripts.Client.'
P = C + 'Rendering.ProjectileRenderer'
EDITS = [
    (P, [
        ('''local vfxTierAge = math.huge
''', '''local vfxTierAge = math.huge
local vfxTierName = "Medium" -- (audit 2026-11-13, client_gameplay#21) the tier last given to the shot VFX
'''),
        ('''<T>Light: PointLight,
<T>Trail: Trail,
}

-- Ink RPG: a pooled explosion anchor''', '''<T>Light: PointLight,
<T>Trail: Trail,
<T>Far: boolean?, -- (audit 2026-11-13, client_gameplay#21) dark past the tier's distance (FireFollowsTier)
}

-- Ink RPG: a pooled explosion anchor'''),
        # (2026-11-14 fix) the tier is kept inside graphicsTier, whose two callers both hand it to the shot VFX, so
        # `Tier = graphicsTier()` and `effects:SetTier(graphicsTier())` stay as they were (SettingsSystems/ParticleCap
        # pins the second as proof the live tier reaches the effects)
        ('''<T>if ok and type(tier) == "string" then
<T><T>return tier
<T>end
<T>if not warnedTier then
<T><T>warnedTier = true
<T><T>log:Warn("graphics tier lookup failed, using Medium: %s", tostring(tier))
<T>end
<T>return "Medium"
end
''', '''<T>if ok and type(tier) == "string" then
<T><T>vfxTierName = tier -- (audit 2026-11-13, client_gameplay#21) the tier the shot VFX get, kept for the fireball and rockets
<T><T>return tier
<T>end
<T>if not warnedTier then
<T><T>warnedTier = true
<T><T>log:Warn("graphics tier lookup failed, using Medium: %s", tostring(tier))
<T>end
<T>vfxTierName = "Medium"
<T>return "Medium"
end
'''),
        ('''-- Ink RPG: rockets and fireball explosions
------------------------------------------------------------------------------------------------
''', '''-- Ink RPG: rockets and fireball explosions
------------------------------------------------------------------------------------------------

-- (audit 2026-11-13, Round 5, client_gameplay#21) The tier numbers the fireball and rockets follow while the switch
-- FireFollowsTier is on (ShotVfxConfig.Quality: CountScale, MaxDistance from the camera); nil while it is off (unset =
-- today's: full counts at any distance). Pure: specs pass the switch and the tier.
local function fireTierFor(on: boolean, tierName: string): { CountScale: number, MaxDistance: number }?
<T>if not on then
<T><T>return nil
<T>end
<T>local tiers = ShotVfxConfig.Quality :: any
<T>return tiers[tierName] or tiers.Medium
end

local function fireTier(): { CountScale: number, MaxDistance: number }?
<T>return fireTierFor(script:GetAttribute("FireFollowsTier") == true, vfxTierName)
end

-- A particle count after the tier's scale (a scale of 1 or more = the count as before; at least one otherwise).
local function fireScaled(count: number, scale: number): number
<T>return if scale >= 1 then count else math.max(1, math.floor(count * scale + 0.5))
end

local function pastCamera(position: Vector3, maxDistance: number): boolean
<T>local camera = Workspace.CurrentCamera
<T>return camera ~= nil and (position - camera.CFrame.Position).Magnitude > maxDistance
end

ProjectileRenderer._fireTierFor = fireTierFor -- (specs)
ProjectileRenderer._fireScaled = fireScaled -- (specs)

local ROCKET_RATES: { [string]: number } = { Flame = 90, Smoke = 70 } -- newRocket's emitter rates (cg#21)
'''),
        ('''<T>taken.Trail:Clear()
<T>taken.Trail.Enabled = true
<T>for _, emitter in taken.Emitters do
<T><T>emitter.Enabled = true
<T>end
<T>taken.Light.Enabled = true
''', '''<T>taken.Trail:Clear()
<T>taken.Trail.Enabled = true
<T>local tierSpec = fireTier() -- (cg#21) nil = off: the rates as built
<T>for _, emitter in taken.Emitters do
<T><T>emitter.Enabled = true
<T><T>local base = ROCKET_RATES[emitter.Name]
<T><T>if base ~= nil then
<T><T><T>emitter.Rate = if tierSpec ~= nil then base * tierSpec.CountScale else base
<T><T>end
<T>end
<T>taken.Light.Enabled = true
<T>taken.Far = nil
'''),
        ('''<T><T><T><T>-- (all guns) an ink trail behind the rocket's exhaust, under its smoke
<T><T><T><T>visual.Drawn = true
''', '''<T><T><T><T>-- (audit 2026-11-13, client_gameplay#21) FireFollowsTier: past the tier's distance the flame, smoke and glow
<T><T><T><T>-- go dark (lit again in range); off = always lit, as before
<T><T><T><T>local tierSpec = fireTier()
<T><T><T><T>local far = tierSpec ~= nil and pastCamera(position, tierSpec.MaxDistance)
<T><T><T><T>if far ~= (rocket.Far == true) then
<T><T><T><T><T>rocket.Far = far
<T><T><T><T><T>for _, emitter in rocket.Emitters do
<T><T><T><T><T><T>emitter.Enabled = not far
<T><T><T><T><T>end
<T><T><T><T><T>rocket.Light.Enabled = not far
<T><T><T><T>end
<T><T><T><T>-- (all guns) an ink trail behind the rocket's exhaust, under its smoke
<T><T><T><T>visual.Drawn = true
'''),
        ('''<T>table.insert(bursts, flash)

<T>local fx = takeExplosionFx()
''', '''<T>table.insert(bursts, flash)

<T>-- (audit 2026-11-13, Round 5, client_gameplay#21) FireFollowsTier: nothing more past the tier's distance (the ink, the
<T>-- flash and the camera shake stay), the tier's counts within it; off = full counts at any distance, as before
<T>local tierSpec = fireTier()
<T>if tierSpec ~= nil and pastCamera(position, tierSpec.MaxDistance) then
<T><T>fireballs += 1
<T><T>ProjectileRenderer.Exploded:Fire(position, size)
<T><T>return
<T>end
<T>local scale = if tierSpec ~= nil then tierSpec.CountScale else 1
<T>local fx = takeExplosionFx()
'''),
        ('<T>fx.Fire:Emit(22)', '<T>fx.Fire:Emit(fireScaled(22, scale))'),
        ('<T>fx.Smoke:Emit(14)', '<T>fx.Smoke:Emit(fireScaled(14, scale))'),
        ('<T>fx.Sparks:Emit(26)', '<T>fx.Sparks:Emit(fireScaled(26, scale))'),
    ]),
]

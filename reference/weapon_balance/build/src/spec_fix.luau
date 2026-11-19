local DRY = ...
local EDITS = {
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[				InkBurstRifle = { 40, 70, 32 },
				InkShotgun = { 16, 24, 13 }, -- per pellet within 10 studs
				InkPistol = { 32, 56, 26 },]], new = [[				-- (2026-11-03, weapon balance: BalanceConfig) Burst 40 -> 36, Shotgun pellets 16 -> 21 (head x1.2), Pistol 32 -> 35
				InkBurstRifle = { 36, 63, 29 },
				InkShotgun = { 21, 25, 17 }, -- per pellet within 13 studs
				InkPistol = { 35, 61, 28 },]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			t.expect(hitsToSplat(burst.Damage)).toBe(5)
			local burstTime = timeToSplat(burst, 5)
			t.expect(burstTime).toBeCloseTo(0.51, 1e-6)]], new = [[			-- (2026-11-03, weapon balance) 36 a round: six rounds (two bursts) in 0.58 s; the AK stays quicker up close
			t.expect(hitsToSplat(burst.Damage)).toBe(6)
			local burstTime = timeToSplat(burst, 6)
			t.expect(burstTime).toBeCloseTo(0.58, 1e-6)]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			-- heads are quicker: four AK heads, three burst heads
			t.expect(hitsToSplat(HitZones.Apply(ak.Damage, "Head", ak))).toBe(4)
			t.expect(hitsToSplat(HitZones.Apply(burst.Damage, "Head", burst))).toBe(3)]], new = [[			-- heads are quicker: four AK heads, four burst heads (2026-11-03: no one-burst splat, 3 x 63 = 189)
			t.expect(hitsToSplat(HitZones.Apply(ak.Damage, "Head", ak))).toBe(4)
			t.expect(hitsToSplat(HitZones.Apply(burst.Damage, "Head", burst))).toBe(4)]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			t.expect(sniper.FireInterval + params.ChargeTime).toBeCloseTo(0.9, 1e-6)]], new = [[			t.expect(sniper.FireInterval + params.ChargeTime).toBeCloseTo(1.0, 1e-6) -- (2026-11-03) 0.35 + 0.65 (charge was 0.55)]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			t.expect(close).toBe(128)
]], new = [[			t.expect(close).toBe(168) -- (2026-11-03, weapon balance) 21 a pellet (was 16 = 128)
]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			t.expect(far).toBeCloseTo(51.2, 1e-6)
			t.expect(pellets * shotgun.Damage * HitZones.Falloff(shotgun, 13)).toBe(128) -- full damage to 13 studs
			t.expect(pellets * HitZones.Apply(shotgun.Damage, "Head", shotgun)).toBeLessThan(HP) -- no one-pump splat]], new = [[			t.expect(far).toBeCloseTo(67.2, 1e-6)
			t.expect(pellets * shotgun.Damage * HitZones.Falloff(shotgun, 13)).toBe(168) -- full damage to 13 studs
			-- (2026-11-03) a body pump never splats; only all eight pellets on the head do (8 x 25 = 200), 7 heads + 1 body do not
			local head = HitZones.Apply(shotgun.Damage, "Head", shotgun)
			t.expect(pellets * head).toBeGreaterThanOrEqual(HP)
			t.expect((pellets - 1) * head + shotgun.Damage).toBeLessThan(HP)]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			t.expect(rpg.Damage).toBe(150)
]], new = [[			t.expect(rpg.Damage).toBe(140) -- (2026-11-03, weapon balance; was 150)
]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			t.expect(blaster.SplashDamageNear).toBe(90)
]], new = [[			t.expect(blaster.SplashDamageNear).toBe(80) -- (2026-11-03; was 90)
]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			t.expect(fake.Spawned[1].Damage).toBe(150)
]], new = [[			t.expect(fake.Spawned[1].Damage).toBe(rpg.Damage)
]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			t.expect(spec.ZoneMultipliers).toEqual({ Head = 1.5 })]], new = [[			t.expect(spec.ZoneMultipliers).toEqual({ Head = 1.2 }) -- (2026-11-03, weapon balance; was 1.5)]] },
	{ path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = [[			t.expect(amount).toBe(24)
]], new = [[			t.expect(amount).toBe(19) -- 16 x 1.2 (the shotgun's head since 2026-11-03; was x1.5 = 24)
]] },
	{ path = { "ServerStorage", "Tests", "Weapons", "Archetypes", "Blaster.spec" }, old = [[		t.expect(spec.Damage).toBe(150) -- wave H (Chat 32): 150 direct + up to 90 splash for 200 HP]], new = [[		t.expect(spec.Damage).toBe(RPG.Damage) -- (2026-11-03, weapon balance) 140 direct + up to 80 splash (was 150 + 90)]] },
	{ path = { "ServerStorage", "Tests", "Weapons", "Archetypes", "Blaster.spec" }, old = [[		t.expect(fake.Damage[1].Amount).toBeCloseTo(57.5, 1e-6) -- lerp(90, 25, 0.5)]], new = [[		t.expect(fake.Damage[1].Amount).toBeCloseTo(((RPG :: any).Blaster.SplashDamageNear + (RPG :: any).Blaster.SplashDamageFar) / 2, 1e-6) -- lerp(Near, Far, 0.5)]] },
	{ path = { "ServerStorage", "Tests", "Weapons", "Archetypes", "ArchetypeConfig.spec" }, old = [[.ChargeTime).toBe(0.55) -- wave H (INKWAVE 1.0)]], new = [[.ChargeTime).toBe(0.65) -- (2026-11-03, weapon balance; wave H 0.55, INKWAVE 1.0)]] },
	{ path = { "ServerStorage", "Tests", "Weapons", "HitZones.spec" }, old = [[		t.it("uses a weapon's own multipliers (shotgun pellets: x1.5 head)", function()
			local shotgun = WeaponData.Require("InkShotgun")
			t.expect(HitZones.Multiplier("Head", shotgun)).toBe(1.5)]], new = [[		t.it("uses a weapon's own multipliers (shotgun pellets: x1.2 head since 2026-11-03)", function()
			local shotgun = WeaponData.Require("InkShotgun")
			t.expect(HitZones.Multiplier("Head", shotgun)).toBe(1.2)]] },
	{ path = { "ServerStorage", "Tests", "Weapons", "HitZones.spec" }, old = [[			t.expect(HitZones.Apply(shotgun.Damage, "Head", shotgun)).toBe(24)]], new = [[			t.expect(HitZones.Apply(shotgun.Damage, "Head", shotgun)).toBe(25) -- 21 x 1.2 = 25.2]] },
	{ path = { "ServerStorage", "Tests", "Weapons", "ShooterVariants.spec" }, old = [[			t.expect(#shots).toBe(2) -- 0 and 0.6 s (wave H pump)]], new = [[			t.expect(#shots).toBe(3) -- 0, 0.45 and 0.9 s (2026-11-03 pump 0.45; was 0 and 0.6)]] },
	{ path = { "ServerStorage", "Tests", "Specials", "SpecialGauge.spec" }, old = [[			t.expect(slam.Blast.Radius).toBeCloseTo(20.8, 1e-9)
			t.expect(slam.Blast.KillRadius).toBeCloseTo(12.8, 1e-9)
			t.expect(slam.ArmorMultiplier).toBeCloseTo(0.25, 1e-9)
			t.expect(slam.InvulnerableAfter).toBeCloseTo(0.3, 1e-9)]], new = [[			-- (2026-11-03, weapon balance: BalanceConfig) radius 20.8 -> 16, kill radius 12.8 -> 8, armour x0.25 -> x0.5,
			-- untouchable 0.3 -> 0.15 s; the paint below keeps INKWAVE's
			t.expect(slam.Blast.Radius).toBeCloseTo(16, 1e-9)
			t.expect(slam.Blast.KillRadius).toBeCloseTo(8, 1e-9)
			t.expect(slam.ArmorMultiplier).toBeCloseTo(0.5, 1e-9)
			t.expect(slam.InvulnerableAfter).toBeCloseTo(0.15, 1e-9)]] },
	{ path = { "ServerStorage", "Tests", "Specials", "SpecialGauge.spec" }, old = [[			t.expect(storm.Damage.PerSecond).toBe(68) -- wave H: x2 for 200 HP (INKWAVE 34)]], new = [[			t.expect(storm.Damage.PerSecond).toBe(76) -- (2026-11-03, weapon balance; wave H 68 = INKWAVE 34 x2)]] },
	{ path = { "ServerStorage", "Tests", "Specials", "SpecialTimelines.spec" }, old = [[		t.it("deals 360 inside 12.8 studs, 185 -> 110 out to 20.8, nothing beyond (wave H: x2 for 200 HP)", function()
			local blast = SLAM.Blast
			t.expect(TidalSlamSim.Damage(0, blast)).toBe(360)
			t.expect(TidalSlamSim.Damage(12.79, blast)).toBe(360)
			t.expect(TidalSlamSim.Damage(12.8, blast) :: number).toBeCloseTo(185, 1e-6)
			t.expect(TidalSlamSim.Damage(16.8, blast) :: number).toBeCloseTo(147.5, 1e-6)
			t.expect(TidalSlamSim.Damage(20.8, blast) :: number).toBeCloseTo(110, 1e-6)
			t.expect(TidalSlamSim.Damage(20.81, blast)).toBeNil()
		end)]], new = [[		-- (2026-11-03, weapon balance: BalanceConfig) 220 inside 8 studs, 140 -> 60 out to 16 (was 360 / 12.8, 185 -> 110 / 20.8)
		t.it("deals DamageMax inside KillRadius, then the OuterScale ring down to DamageMin at Radius, nothing beyond", function()
			local blast = SLAM.Blast
			local kill, radius = blast.KillRadius, blast.Radius
			local edge = blast.DamageMin + (blast.DamageMax - blast.DamageMin) * blast.OuterScale
			t.expect(TidalSlamSim.Damage(0, blast)).toBe(blast.DamageMax)
			t.expect(TidalSlamSim.Damage(kill - 0.01, blast)).toBe(blast.DamageMax)
			t.expect(TidalSlamSim.Damage(kill, blast) :: number).toBeCloseTo(edge, 1e-6)
			t.expect(TidalSlamSim.Damage((kill + radius) / 2, blast) :: number).toBeCloseTo((edge + blast.DamageMin) / 2, 1e-6)
			t.expect(TidalSlamSim.Damage(radius, blast) :: number).toBeCloseTo(blast.DamageMin, 1e-6)
			t.expect(TidalSlamSim.Damage(radius + 0.01, blast)).toBeNil()
			t.expect(blast.DamageMax).toBeGreaterThanOrEqual(200) -- the kill radius still splats (200 HP)
		end)]] },
	{ path = { "ServerStorage", "Tests", "Specials", "SpecialTimelines.spec" }, old = [[				t.expect(distance).toBeGreaterThanOrEqual(20.8 * 0.55 - 1e-3)
				t.expect(distance).toBeLessThanOrEqual(20.8 * 0.85 + 1e-3)]], new = [[				t.expect(distance).toBeGreaterThanOrEqual(SLAM.Blast.Radius * 0.55 - 1e-3) -- (2026-11-03) the ring follows the blast radius
				t.expect(distance).toBeLessThanOrEqual(SLAM.Blast.Radius * 0.85 + 1e-3)]] },
	{ path = { "ServerStorage", "Tests", "Specials", "SpecialTimelines.spec" }, old = [[		t.it("deals 6.8 per 0.1 s tick: 200 HP in 30 ticks (3.0 s; INKWAVE 2.94 s at 100 HP)", function()
			-- wave H (Chat 32): x2 for 200 HP (INKWAVE 3.4 per tick at 100 HP)
			local perTick = InkTempestSim.DamagePerTick(STORM)
			t.expect(perTick).toBeCloseTo(6.8, 1e-9)
			t.expect(math.ceil(200 / perTick)).toBe(30)]], new = [[		t.it("deals PerSecond x TickInterval per tick: 200 HP in at most 30 ticks (3.0 s)", function()
			-- wave H (Chat 32): 6.8 a tick for 200 HP; (2026-11-03, weapon balance) 76 a second = 7.6 a tick, 27 ticks
			local perTick = InkTempestSim.DamagePerTick(STORM)
			t.expect(perTick).toBeCloseTo(STORM.Damage.PerSecond * STORM.Damage.TickInterval, 1e-9)
			t.expect(math.ceil(200 / perTick)).toBeLessThanOrEqual(30)]] },
	{ path = { "ServerStorage", "Tests", "Hud", "GameplayHUDNew.spec" }, old = [[			t.expect(i.Abilities.X.Level).toBeCloseTo(0.975, 0.03)
]], new = [[			-- (2026-11-03, weapon balance) a special with its own Cooldown (BalanceConfig: the Slam's) is the X slot's total
			local slamTotal = (require(ReplicatedStorage.Shared.Config.SpecialConfig) :: any).Specials.TidalSlam.Cooldown or 10
			t.expect(i.Abilities.X.Level).toBeCloseTo(9.75 / slamTotal, 0.03)
]] },
	{ path = { "ServerStorage", "Tests", "Lobby", "WeaponsMinModel.spec" }, old = [[			t.expect(s.Rows[1].Delta).toBe("▼ 67")]], new = [[			t.expect(s.Rows[1].Delta).toBe("▼ 95") -- (2026-11-03, weapon balance) Burst Rifle 36 a round (was 40: ▼ 67)]] },
	{ path = { "ServerStorage", "Tests", "Bots", "UtilityAI.spec" }, old = [[			-- SpecialConfig.Specials.<Id>.Bots.Range: Tidal Slam 18, Ink Tempest 64.]], new = [[			-- SpecialConfig.Specials.<Id>.Bots.Range: Tidal Slam 9 (2026-11-03 balance; was 18), Ink Tempest 64.]] },
	{ path = { "ServerStorage", "Tests", "Bots", "UtilityAI.spec" }, old = [[			t.expect(UtilityAI.SpecialUseful(slam, 12)).toBe(true)]], new = [[			t.expect(UtilityAI.SpecialUseful(slam, slam - 1)).toBe(true)]] },
}
-- spec_edit: exact, unique plain-text replacements in scripts whose names contain dots (multi_edit cannot reach them).
-- EDITS = { { path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = "...", new = "..." }, ... }
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function resolve(parts)
	local node = game
	for _, p in parts do
		node = node:FindFirstChild(p)
		if node == nil then
			return nil
		end
	end
	return node
end
local function count(hay, needle)
	local n, from = 0, 1
	while true do
		local i = string.find(hay, needle, from, true)
		if i == nil then
			return n
		end
		n += 1
		from = i + #needle
	end
end
local byScript, order, report = {}, {}, {}
for _, e in EDITS do
	local key = table.concat(e.path, "/")
	if byScript[key] == nil then
		byScript[key] = {}
		table.insert(order, key)
	end
	table.insert(byScript[key], e)
end
for _, key in order do
	local edits = byScript[key]
	local inst = resolve(edits[1].path)
	assert(inst ~= nil, "missing " .. key)
	local src = inst.Source
	local before = sum(src)
	for _, e in edits do
		local n = count(src, e.old)
		assert(n == 1, key .. ": expected 1 match, found " .. n .. " for: " .. string.sub(e.old, 1, 80))
		local i = string.find(src, e.old, 1, true)
		src = string.sub(src, 1, i - 1) .. e.new .. string.sub(src, i + #e.old)
	end
	if not DRY then
		SES:UpdateSourceAsync(inst, function() return src end)
	end
	table.insert(report, key .. " " .. before .. " -> " .. sum(src) .. (DRY and " (dry)" or ""))
end
return table.concat(report, "\n")

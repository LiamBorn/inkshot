local DRY = ...
local EDITS = {
	{ path = { "ServerStorage", "Tests", "Specials", "Integration", "SpecialLive.spec" }, old = [[	local closeFeet = center + forward * 8
	local midFeet = center + forward * 16
]], new = [[	-- (2026-11-03, weapon balance) inside the kill radius and half way out the ring, from the config (BalanceConfig: kill
	-- radius 8, shockwave 16; the bots stood at 8 and 16 studs for 12.8 / 20.8)
	local closeFeet = center + forward * (SLAM.Blast.KillRadius * 0.5)
	local midFeet = center + forward * ((SLAM.Blast.KillRadius + SLAM.Blast.Radius) / 2)
]] },
	{ path = { "ServerStorage", "Tests", "Specials", "Integration", "SpecialLive.spec" }, old = [[				t.expect(math.abs((lockedUntil or 0) - (before + S.SpecialService:GetLockSeconds("Use"))) < 0.5).toBe(true)
				t.expect(S.SpecialService:GetLockSeconds("Use")).toBe((SpecialConfig.Lock :: any).UseSeconds or SpecialConfig.Lock.Seconds)]], new = [[				-- (2026-11-03, weapon balance) a special's own Cooldown (BalanceConfig: the Slam's 20 s) replaces UseSeconds
				local useLock = S.SpecialService:GetLockSeconds("Use", nil, "TidalSlam")
				t.expect(math.abs((lockedUntil or 0) - (before + useLock)) < 0.5).toBe(true)
				t.expect(useLock).toBe(SLAM.Cooldown or (SpecialConfig.Lock :: any).UseSeconds or SpecialConfig.Lock.Seconds)
				t.expect(S.SpecialService:GetLockSeconds("Use")).toBe((SpecialConfig.Lock :: any).UseSeconds or SpecialConfig.Lock.Seconds)]] },
	{ path = { "ServerStorage", "Tests", "Specials", "Integration", "SpecialLive.spec" }, old = [[			t.expect(S.CharacterService:GetModifierValue(slammer.Id, CharacterState.Modifier.Armored)).toBeCloseTo(0.25, 1e-9)]], new = [[			t.expect(S.CharacterService:GetModifierValue(slammer.Id, CharacterState.Modifier.Armored)).toBeCloseTo(SLAM.ArmorMultiplier, 1e-9) -- (2026-11-03: x0.5; was x0.25)]] },
	{ path = { "ServerStorage", "Tests", "Specials", "Integration", "SpecialLive.spec" }, old = [[			t.expect(closeHits[1].Request.Amount).toBe(SLAM.Blast.DamageMax) -- 360 (wave H, 200 HP)]], new = [[			t.expect(closeHits[1].Request.Amount).toBe(SLAM.Blast.DamageMax) -- 220 (2026-11-03 balance; wave H 360)]] },
	{ path = { "ServerStorage", "Tests", "Specials", "Integration", "SpecialLive.spec" }, old = [[			t.expect(rained[1].Request.Amount).toBeCloseTo(6.8, 1e-6) -- wave H: 68 / s in 0.1 s ticks (200 HP)]], new = [[			local tempestDamage = (SpecialConfig.Specials :: any).InkTempest.Damage
			t.expect(rained[1].Request.Amount).toBeCloseTo(tempestDamage.PerSecond * tempestDamage.TickInterval, 1e-6) -- wave H 6.8; (2026-11-03) 7.6]] },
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

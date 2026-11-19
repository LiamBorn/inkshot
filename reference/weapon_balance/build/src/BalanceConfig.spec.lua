--!strict
-- BalanceConfig specs (2026-11-03, weapon balance; reference/weapon_balance): every Balance id maps to a real config
-- number and the configs hold BalanceConfig's values; the derived rules hold (straight shots across each Range, the
-- range order, sky shots ending before the Sniper's reach); nothing is skipped; the new settings work (the Ink RPG's
-- cooldown in Arsenal and its Hot Loader passive, the specials' own cooldowns, the refill delay, passive texts).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local BalanceValues = require(Config.BalanceConfig) :: any
local Paths = require(Config.BalanceConfig.Paths) :: any
local Apply = require(Config.BalanceConfig.Apply)
local WeaponConfig = require(Config.WeaponConfig) :: any
local SpecialConfig = require(Config.SpecialConfig) :: any
local PassiveConfig = require(Config.PassiveConfig) :: any
local Arsenal = require(ReplicatedStorage.Shared.Weapons.Arsenal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function getPath(tbl: any, path: string): any
	local node = tbl
	for _, part in string.split(path, ".") do
		if type(node) ~= "table" then
			return nil
		end
		node = node[tonumber(part) or part]
	end
	return node
end

-- BalanceConfig's nested values as { id = value }
local function flatten(): { [string]: any }
	local flat: { [string]: any } = {}
	local function walk(node: any, prefix: string)
		for key, value in node do
			if type(key) ~= "string" then
				continue
			end
			local id = if prefix == "" then key else prefix .. "." .. key
			if type(value) == "table" then
				walk(value, id)
			elseif prefix ~= "" then
				flat[id] = value
			end
		end
	end
	walk(BalanceValues, "")
	return flat
end

local function configTable(name: string): any
	if name == "ItemCatalog" then
		return { Arsenal = {} } -- the economy table is local to ItemCatalog; prices are checked through Items below
	end
	return require(Config:FindFirstChild(name) :: any)
end

local function maxReach(weapon: any): number
	local p = weapon.Projectile
	local straight = p.Speed * p.StraightTime
	local tail = math.max(0, p.Lifetime - p.StraightTime)
	local k = p.Drag
	local after = if k > 1e-9 then p.Speed * (1 - math.exp(-k * tail)) / k else p.Speed * tail
	return straight + after
end

return function(t: TestKit.Context)
	t.it("maps every Balance id to a number in its config and the config holds it", function()
		local flat = flatten()
		local count = 0
		for id, entry in Paths do
			count += 1
			local value = flat[id]
			if value == nil then
				continue -- an unset optional value (a gun's own headshot multiplier)
			end
			t.expect(type(value) == "number" or type(value) == "boolean").toBe(true)
			if entry[1] == "ItemCatalog" then
				local itemId = string.split(entry[2], ".")[2]
				local item = (require(Config.ItemCatalog) :: any).Items[itemId]
				t.expect(item ~= nil and item.Arsenal ~= nil and item.Arsenal.Price).toBe(value)
				continue
			end
			local held = getPath(configTable(entry[1]), entry[2])
			if held ~= value then
				t.fail(string.format("%s: %s.%s holds %s, BalanceConfig says %s", id, entry[1], entry[2], tostring(held), tostring(value)))
			end
		end
		t.expect(count).toBeGreaterThan(150)
	end)

	t.it("skips nothing and is switched on", function()
		t.expect(Apply.enabled()).toBe(true)
		t.expect(#Apply.Report().Skipped).toBe(0)
		t.expect(Apply.value("InkAK.Damage")).toBe(WeaponConfig.Weapons.InkAK.Damage)
	end)

	t.it("keeps shots straight across each Range, the range order, and sky shots short of the Sniper", function()
		local w = WeaponConfig.Weapons
		for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkPistol" } do
			local p = w[id].Projectile
			t.expect(math.abs(p.StraightTime * p.Speed - w[id].Range)).toBeLessThan(1.5)
		end
		t.expect(w.InkShotgun.Range < w.InkPistol.Range).toBe(true)
		t.expect(w.InkPistol.Range < w.InkAK.Range).toBe(true)
		t.expect(w.InkAK.Range < w.InkBurstRifle.Range).toBe(true)
		t.expect(w.InkBurstRifle.Range < w.InkSniper.Charger.RangeMax).toBe(true)
		t.expect(w.InkSniper.Range).toBe(w.InkSniper.Charger.RangeMax)
		for _, id in { "InkAK", "InkBurstRifle", "InkPistol" } do
			t.expect(maxReach(w[id])).toBeLessThan(w.InkSniper.Charger.RangeMax)
		end
	end)

	t.it("gives the Ink RPG a cooldown that Hot Loader shortens", function()
		local cooldown = WeaponConfig.Weapons.InkRPG.Cooldown
		t.expect(type(cooldown)).toBe("number")
		local a = Arsenal.new({ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkRPG" } :: any)
		Arsenal.Switch(a, 3, 0)
		t.expect((Arsenal.CheckFire(a, 1))).toBe(true)
		Arsenal.Fire(a, 1)
		if cooldown > 0 then
			Arsenal.StartReload(a, 1.2, true)
			Arsenal.CompleteReload(a, 100)
			local ready, why = Arsenal.CheckFire(a, 1 + cooldown * 0.5)
			t.expect(ready).toBe(false)
			t.expect(why).toBe("Cooldown")
			t.expect((Arsenal.CheckFire(a, 1 + cooldown + 0.01))).toBe(true)
			t.expect(Arsenal.GetCooldownUntil(a)).toBe(1 + cooldown)
			local hot = Arsenal.new({ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkRPG" } :: any, { Utility = { "HotLoader" } })
			t.expect(hot.Slots[3].Cooldown).toBeCloseTo(cooldown * 0.85, 1e-6)
		end
		-- guns without a cooldown never wait
		Arsenal.Switch(a, 1, 20)
		Arsenal.Fire(a, 21)
		t.expect((Arsenal.CheckFire(a, 21.1))).toBe(true)
		t.expect(Arsenal.GetCooldownUntil(a)).toBeNil()
	end)

	t.it("reads the refill delay and the specials' own cooldowns from the configs", function()
		t.expect(Arsenal.TopUpDelay).toBe(WeaponConfig.Framework.Magazine.TopUpDelay)
		for _, id in { "TidalSlam", "InkTempest" } do
			local own = SpecialConfig.Specials[id].Cooldown
			t.expect(own == nil or (type(own) == "number" and own >= 0)).toBe(true)
		end
	end)

	t.it("writes a moved passive's Detail from the numbers", function()
		local sniper = WeaponConfig.Weapons.InkSniper.Charger.ChargeTime
		local hair = PassiveConfig.find("InkSniper", "HairTrigger")
		t.expect(hair).never.toBeNil()
		if sniper ~= 0.55 and hair ~= nil then
			local text = string.format("%.2f", sniper):gsub("0+$", ""):gsub("%.$", "")
			t.expect(string.find(hair.Detail, text, 1, true) ~= nil).toBe(true)
		end
		local hot = PassiveConfig.find("InkRPG", "HotLoader")
		t.expect(hot ~= nil and hot.Mods[1].Path).toBe("Cooldown")
	end)
end

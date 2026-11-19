--!strict
-- Lobby/ShopModel (Chat 33): category tabs, the Owned / For Sale / Premium grids of the shop and the
-- weapon picker, the card button (equip / buy / confirm / pending / affordability / level), the purchase
-- round trip, weapons collected, net worth; and WeaponStats (the card's numbers and spread chart).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)

local Lobby = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local LoadoutRules = require(Lobby.LoadoutRules)
local ProfileAdapter = require(Lobby.ProfileAdapter)
local ShopModel = require(Lobby.ShopModel)
local WeaponStats = require(Lobby.WeaponStats)

local WEAPONS: { [string]: any } = WeaponConfig.Weapons :: any
local CATALOG: { [string]: any } = ItemCatalog.Items :: any

-- Mock prices (Chat 35's ItemCatalog will carry the real ones). Premium: a made-up future skin "Gold"
-- (no premium items exist today: the real game passes no Premium offers).
local PRICES: { [string]: number } = { InkBurstRifle = 900, InkShotgun = 700, InkSniper = 1500, InkRPG = 2000 }
local function goldPrice(itemId: string): number?
	return if itemId == "InkGrenade" then nil else 500
end
local PRICING: ShopModel.Pricing = {
	ItemPrice = function(itemId: string): number?
		return PRICES[itemId] or 0
	end,
	SkinPrice = function(itemId: string, skinId: string): number?
		return if skinId == "Gold" then goldPrice(itemId) else nil
	end,
	UnlockLevel = function(itemId: string): number?
		local item = CATALOG[itemId]
		return if item ~= nil then item.UnlockLevel else nil
	end,
	Premium = function(itemId: string): { { SkinId: string, Price: number? } }
		return { { SkinId = "Gold", Price = goldPrice(itemId) } }
	end,
}

local function data(coins: number, items: { any }): ProfileAdapter.LobbyData
	return ProfileAdapter.fromView({
		Level = 3,
		Currency = coins,
		Loadouts = {
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
		},
		SelectedLoadout = 1,
		Inventory = { Items = items },
	}, { Weapons = WEAPONS, Catalog = ItemCatalog.Items :: any })
end

local STARTER = {
	{ ItemId = "InkAK", SkinId = "Ivory", Serial = 1 },
	{ ItemId = "InkPistol", SkinId = "Ivory", Serial = 1 },
	{ ItemId = "InkGrenade", SkinId = "Ivory", Serial = 1 },
}

local function ctx(mode: ShopModel.Mode, slot: string?): ShopModel.Context
	return { Mode = mode, Slot = slot, Weapons = WEAPONS, Pricing = PRICING, SortOrder = nil }
end

return function(t: TestKit.Context)
	t.describe("grids and tabs", function()
		t.it("(Group 364) sorts the seven items into the RIFLES / SHOTGUNS / SNIPERS / MISC tabs; SMGS has none yet", function()
			for _, rifle in { "InkAK", "InkBurstRifle" } do
				t.expect(ShopModel.categoryOf(rifle, WEAPONS)).toBe("Rifles")
			end
			t.expect(ShopModel.categoryOf("InkShotgun", WEAPONS)).toBe("Shotguns")
			t.expect(ShopModel.categoryOf("InkSniper", WEAPONS)).toBe("Snipers")
			for _, misc in { "InkPistol", "InkRPG", "InkGrenade" } do -- (the user's choice: the pistol is MISC)
				t.expect(ShopModel.categoryOf(misc, WEAPONS)).toBe("Misc")
			end
			t.expect(ShopModel.categoryOf("InkAK", { InkAK = { ShopCategory = "SMGs" } })).toBe("SMGs")
			t.expect(ShopModel.categoryOf("InkAK", { InkAK = { ShopCategory = "Pistols" } })).toBe("Rifles") -- no such tab
			-- the shop leaves SMGS out (the screen shows it as "soon")
			for _, category in ShopModel.Categories do
				t.expect(ShopModel.offered(category, WEAPONS, nil)).toBe(category ~= "SMGs")
			end
			t.expect(ShopModel.tabs(data(0, STARTER), ctx("Shop"))).toEqual({ "Rifles", "Shotguns", "Snipers", "Misc" })
			t.expect(ShopModel.RowSize).toBe(3)
		end)

		t.it("shop: owned weapons, the others for sale with prices, premium skins", function()
			local grid = ShopModel.grid(data(0, STARTER), "Rifles", ctx("Shop"))
			t.expect(#grid.Owned).toBe(1)
			t.expect(grid.Owned[1].ItemId).toBe("InkAK")
			t.expect(#grid.ForSale).toBe(1)
			t.expect(grid.ForSale[1].ItemId).toBe("InkBurstRifle")
			t.expect(grid.ForSale[1].Price).toBe(900)
			t.expect(#grid.Premium).toBe(2)
			t.expect(grid.Premium[1].SkinId).toBe("Gold")
			t.expect(grid.Premium[1].Owned).toBe(false)
			-- today's catalog has no premium offers: the Premium group stays empty (NORMAL CHEST "soon" slots)
			local plain: ShopModel.Pricing = { ItemPrice = PRICING.ItemPrice, SkinPrice = PRICING.SkinPrice }
			local today = ShopModel.grid(data(0, STARTER), "Rifles", { Mode = "Shop", Slot = nil, Weapons = WEAPONS, Pricing = plain, SortOrder = nil })
			t.expect(#today.Premium).toBe(0)
			t.expect(today.Owned[1].SkinId).toBe(LoadoutRules.DefaultSkin)
			t.expect(#ShopModel.tabs(data(0, STARTER), ctx("Shop"))).toBe(4)
		end)

		t.it("picker: only OWNED items of the slot; tabs without one are left out", function()
			local items = table.clone(STARTER)
			table.insert(items, { ItemId = "InkSniper", SkinId = "Ivory", Serial = 2 })
			local owned = data(0, items)
			local primary = ShopModel.tabs(owned, ctx("Picker", "Primary"))
			t.expect(primary).toEqual({ "Rifles", "Snipers" })
			local snipers = ShopModel.grid(owned, "Snipers", ctx("Picker", "Primary"))
			t.expect(#snipers.Owned).toBe(1)
			t.expect(snipers.Owned[1].ItemId).toBe("InkSniper")
			t.expect(#snipers.ForSale + #snipers.Premium).toBe(0)
			-- MISC holds no primary: the pistol is the Secondary, the grenade the Utility
			t.expect(#ShopModel.grid(owned, "Misc", ctx("Picker", "Primary")).Owned).toBe(0)
			t.expect(ShopModel.tabs(owned, ctx("Picker", "Secondary"))).toEqual({ "Misc" })
			t.expect(ShopModel.find(snipers, "InkSniper", nil)).never.toBeNil()
			t.expect(ShopModel.find(snipers, "InkAK", nil)).toBeNil()
		end)
	end)

	t.describe("card button", function()
		local function button(profile: ProfileAdapter.LobbyData, entry: ShopModel.Entry, purchase: ShopModel.Purchase?): ShopModel.ButtonView
			local level = PRICING.UnlockLevel :: (string) -> number?
			return ShopModel.button(entry, {
				Data = profile,
				Loadout = profile.Loadouts[1],
				Weapons = WEAPONS,
				Purchase = purchase or ShopModel.idle(),
				UnlockLevel = level(entry.ItemId),
			})
		end

		t.it("EQUIPPED for the loadout's item, EQUIP for another owned one", function()
			local items = table.clone(STARTER)
			table.insert(items, { ItemId = "InkSniper", SkinId = "Ivory", Serial = 2 })
			local profile = data(0, items)
			local grid = ShopModel.grid(profile, "Rifles", ctx("Shop"))
			t.expect(button(profile, grid.Owned[1]).Kind).toBe("Equipped")
			local snipers = ShopModel.grid(profile, "Snipers", ctx("Shop"))
			local sniper = ShopModel.find(snipers, "InkSniper", nil) :: ShopModel.Entry
			local view = button(profile, sniper)
			t.expect(view.Kind).toBe("Equip")
			t.expect(view.Enabled).toBe(true)
		end)

		t.it("BUY with the price when affordable, NEED when not, SOON without a price, LEVEL when locked", function()
			local rich = data(5000, STARTER)
			local poor = data(100, STARTER)
			local rifle = ShopModel.grid(rich, "Rifles", ctx("Shop")).ForSale[1]
			local buy = button(rich, rifle)
			t.expect(buy.Kind).toBe("Buy")
			t.expect(buy.Text).toBe("BUY  900")
			local need = button(poor, rifle)
			t.expect(need.Kind).toBe("Poor")
			t.expect(need.Enabled).toBe(false)
			local grenadeGold = ShopModel.find(ShopModel.grid(rich, "Misc", ctx("Shop")), "InkGrenade", "Gold") :: ShopModel.Entry
			t.expect(button(rich, grenadeGold).Kind).toBe("Unavailable") -- no price known
			local free: ShopModel.Entry = { ItemId = "InkSniper", SkinId = "Ivory", Group = "ForSale", Owned = false, Price = 0 }
			local locked = button(rich, free)
			t.expect(locked.Kind).toBe("Locked") -- InkSniper unlocks at level 7, the profile is level 3
			t.expect(locked.Text).toBe("LEVEL 7")
		end)

		t.it("BUY -> CONFIRM -> BUYING: one request, then the profile decides", function()
			local profile = data(5000, STARTER)
			local rifle = ShopModel.grid(profile, "Rifles", ctx("Shop")).ForSale[1]
			local purchase = ShopModel.idle()
			local send = false
			purchase, send = ShopModel.press(purchase, rifle, 10)
			t.expect(send).toBe(false)
			t.expect(button(profile, rifle, purchase).Kind).toBe("Confirm")
			purchase, send = ShopModel.press(purchase, rifle, 11)
			t.expect(send).toBe(true)
			t.expect(button(profile, rifle, purchase).Kind).toBe("Pending")
			local again
			again, send = ShopModel.press(purchase, rifle, 11.5)
			t.expect(send).toBe(false) -- never twice
			t.expect(again.Phase).toBe("Pending")
			-- the profile now owns it: Done
			local items = table.clone(STARTER)
			table.insert(items, { ItemId = "InkBurstRifle", SkinId = "Ivory", Serial = 9 })
			local after, outcome = ShopModel.resolve(purchase, data(4100, items), 12)
			t.expect(outcome).toBe("Done")
			t.expect(after.Phase).toBe("Idle")
		end)

		t.it("a confirm window expires, an unanswered purchase fails, a refusal ends it", function()
			local profile = data(5000, STARTER)
			local rifle = ShopModel.grid(profile, "Rifles", ctx("Shop")).ForSale[1]
			local purchase = ShopModel.press(ShopModel.idle(), rifle, 0)
			local _, expired = ShopModel.resolve(purchase, profile, ShopModel.ConfirmWindow + 0.1)
			t.expect(expired).toBe("Expired")
			-- a confirm press after the window starts over (confirm again)
			local late, send = ShopModel.press(purchase, rifle, ShopModel.ConfirmWindow + 0.5)
			t.expect(send).toBe(false)
			t.expect(late.Phase).toBe("Confirm")
			local pending = ShopModel.press(ShopModel.press(ShopModel.idle(), rifle, 0), rifle, 1)
			t.expect(pending.Phase).toBe("Pending")
			local _, failed = ShopModel.resolve(pending, profile, 1 + ShopModel.PurchaseTimeout + 0.1)
			t.expect(failed).toBe("Failed")
			t.expect(ShopModel.refuse(pending).Phase).toBe("Idle")
			-- confirming a different item restarts the confirmation
			local shotgun = ShopModel.grid(profile, "Shotguns", ctx("Shop")).ForSale[1]
			local switched, sent = ShopModel.press(purchase, shotgun, 1)
			t.expect(sent).toBe(false)
			t.expect(switched.ItemId).toBe("InkShotgun")
		end)
	end)

	t.describe("totals and formats", function()
		t.it("counts weapons collected and the net worth (server value first, else the prices)", function()
			local items = table.clone(STARTER)
			table.insert(items, { ItemId = "InkAK", SkinId = "Gold", Serial = 3 })
			table.insert(items, { ItemId = "InkRPG", SkinId = "Ivory", Serial = 3 })
			local profile = data(0, items)
			local owned, total = ShopModel.collected(profile, WEAPONS)
			t.expect(owned).toBe(4)
			t.expect(total).toBe(7)
			t.expect(ShopModel.netWorth(profile, PRICING)).toBe(500 + 2000)
			profile.NetWorth = 1234
			t.expect(ShopModel.netWorth(profile, PRICING)).toBe(1234)
			t.expect(ShopModel.affordable(500, 500)).toBe(true)
			t.expect(ShopModel.affordable(501, 500)).toBe(false)
			t.expect(ShopModel.affordable(nil, 500)).toBe(false)
		end)

		t.it("formats coins and counts", function()
			t.expect(ShopModel.formatCoins(0)).toBe("0")
			t.expect(ShopModel.formatCoins(950)).toBe("950")
			t.expect(ShopModel.formatCoins(1250)).toBe("1,250")
			t.expect(ShopModel.formatCoins(1250000)).toBe("1,250,000")
			t.expect(ShopModel.formatCount(999)).toBe("999")
			t.expect(ShopModel.formatCount(1234)).toBe("1.2K")
			t.expect(ShopModel.formatCount(56789)).toBe("56K")
			t.expect(ShopModel.formatCount(1500000)).toBe("1.5M")
		end)
	end)

	t.describe("WeaponStats", function()
		local configs: WeaponStats.Configs = { Weapons = WEAPONS, Subs = SubWeaponConfig.Subs :: any, HeadMultiplier = nil, MaxInk = 100 }

		local function rows(itemId: string, custom: WeaponStats.Configs?): { [string]: string }
			local map: { [string]: string } = {}
			for _, row in WeaponStats.rows(itemId, custom or configs) do
				map[row.Label] = row.Value
			end
			return map
		end

		t.it("derives the six rows from WeaponConfig for every fire mode", function()
			local ak = WEAPONS.InkAK
			local akRows = rows("InkAK")
			t.expect(akRows["Fire Mode"]).toBe("Auto")
			t.expect(akRows["Damage"]).toBe(WeaponStats.formatNumber(ak.Damage))
			t.expect(akRows["Fire Rate (RPS)"]).toBe(WeaponStats.formatNumber(1 / ak.FireInterval))
			t.expect(akRows["Damage Per Second"]).toBe(WeaponStats.formatNumber(ak.Damage / ak.FireInterval))
			t.expect(akRows["Head Damage"]).toBe(tostring(HitZones.Apply(ak.Damage, "Head", ak))) -- 60, what a headshot deals
			t.expect(rows("InkPistol")["Fire Mode"]).toBe("Semi")
			t.expect(rows("InkBurstRifle")["Fire Mode"]).toBe("Burst")
			t.expect(rows("InkShotgun")["Fire Mode"]).toBe("Pump")
			t.expect(string.sub(rows("InkShotgun")["Damage"], -2)).toBe("x8")
			t.expect(rows("InkSniper")["Fire Mode"]).toBe("Charge")
			t.expect(rows("InkRPG")["Fire Mode"]).toBe("Single")
			local grenade = rows("InkGrenade")
			t.expect(grenade["Fire Mode"]).toBe("Throw")
			t.expect(grenade["Fire Rate (RPS)"]).toBe("—")
			t.expect(rows("Nope")["Damage"]).toBe("—")
		end)

		t.it("shows the head damage the game deals (HitZones.Apply) for every zoned weapon", function()
			local multiplier = (WeaponConfig :: any).Framework.HitZones.Multipliers.Head
			local live: WeaponStats.Configs = { Weapons = WEAPONS, Subs = nil, HeadMultiplier = multiplier, MaxInk = 100 }
			for _, id in { "InkAK", "InkBurstRifle", "InkSniper", "InkPistol" } do
				local weapon = WEAPONS[id]
				t.expect(rows(id, live)["Head Damage"]).toBe(tostring(HitZones.Apply(weapon.Damage, "Head", weapon)))
			end
			local shotgun = WEAPONS.InkShotgun
			t.expect(rows("InkShotgun", live)["Head Damage"]).toBe(tostring(HitZones.Apply(shotgun.Damage, "Head", shotgun)) .. " x" .. tostring(shotgun.Pellets.Count))
			t.expect(rows("InkRPG", live)["Head Damage"]).toBe(tostring(WEAPONS.InkRPG.Damage)) -- rockets: no zones
		end)

		t.it("bursts count every round of the burst cycle", function()
			local burst = { Archetype = "Shooter", FireInterval = 0.3, Damage = 35, Burst = { Shots = 3, ShotInterval = 0.07 } }
			t.expect(WeaponStats.fireRate(burst)).toBeCloseTo(3 / 0.44, 1e-6)
			local charger = { Archetype = "Charger", FireInterval = 0.28, Charger = { ChargeTime = 1 } }
			t.expect(WeaponStats.fireRate(charger)).toBeCloseTo(1 / 1.28, 1e-6)
		end)

		t.it("shows the wave H magazine, reserve and head damage once the config has them (Chat 32)", function()
			local custom: WeaponStats.Configs = {
				Weapons = { Gun = { Archetype = "Shooter", FireInterval = 0.1, Damage = 34, HeadDamage = 60, MagSize = 30, InkPerRound = 0.5 } },
				Subs = nil,
				HeadMultiplier = 1.5,
				MaxInk = 100,
			}
			local map = rows("Gun", custom)
			t.expect(map["Head Damage"]).toBe("60")
			t.expect(map["Ammo"]).toBe("30 | 200")
			custom.Weapons = { Gun = { Archetype = "Shooter", FireInterval = 0.1, Damage = 40, InkCost = 2 } }
			local fallback = rows("Gun", custom)
			t.expect(fallback["Head Damage"]).toBe("60") -- 40 x 1.5
			t.expect(fallback["Ammo"]).toBe("50 / tank")
		end)

		t.it("reads Chat 32's shapes: Magazine = { Size, InkPerRound }, a weapon's Zones.Head, rockets without hit zones", function()
			local custom: WeaponStats.Configs = {
				Weapons = {
					Rifle = { Archetype = "Shooter", FireInterval = 0.1, Damage = 30, Magazine = { Size = 25, ReloadTime = 2, InkPerRound = 0.8 } },
					Pump = { Archetype = "Shooter", FireInterval = 0.8, Damage = 10, Pellets = { Count = 8, Cone = 6 }, Zones = { Head = 1.5 } },
					Rocket = { Archetype = "Blaster", FireInterval = 1.2, Damage = 150 },
				},
				Subs = nil,
				HeadMultiplier = 1.75,
				MaxInk = 100,
			}
			local rifle = rows("Rifle", custom)
			t.expect(rifle["Ammo"]).toBe("25 | 125")
			t.expect(rifle["Head Damage"]).toBe("53") -- 30 x 1.75 = 52.5, whole HP like HitZones.Apply
			t.expect(rows("Pump", custom)["Head Damage"]).toBe("15 x8") -- its own Zones.Head 1.5
			t.expect(rows("Rocket", custom)["Head Damage"]).toBe("150") -- the direct hit
		end)

		t.it("charts the spread of ten rounds of continuous fire", function()
			local ak = WEAPONS.InkAK.Spread
			local spread = WeaponStats.spread("InkAK", configs)
			t.expect(#spread).toBe(WeaponStats.ChartShots)
			t.expect(spread[1]).toBeCloseTo(ak.Ground * ak.FirstShotScale, 1e-6)
			t.expect(spread[10]).toBeCloseTo(ak.Ground, 1e-6)
			for shot = 2, #spread do
				t.expect(spread[shot] >= spread[shot - 1]).toBe(true)
			end
			local shotgun = WeaponStats.spread("InkShotgun", configs)
			t.expect(shotgun[1]).toBe(WEAPONS.InkShotgun.Pellets.Cone)
			t.expect(WeaponStats.barHeight(WeaponStats.ChartMax * 2)).toBe(1)
			t.expect(WeaponStats.barHeight(0)).toBe(0)
			t.expect(#WeaponStats.spread("InkGrenade", configs)).toBe(WeaponStats.ChartShots)
		end)

		t.it("formats numbers like the designer card (8.3, 40, 0.7)", function()
			t.expect(WeaponStats.formatNumber(8.333)).toBe("8.3")
			t.expect(WeaponStats.formatNumber(40)).toBe("40")
			t.expect(WeaponStats.formatNumber(39.98)).toBe("40")
			t.expect(WeaponStats.formatNumber(0.66)).toBe("0.7")
		end)
	end)

	t.it("has one default skin and never treats a model half (Ivory / Dark) as a skin", function()
		t.expect(LoadoutRules.DefaultSkin).toBe("Default")
		t.expect(LoadoutRules.Skins).toEqual({ "Default" })
		local profile = data(0, { { ItemId = "InkAK", SkinId = "Dark", Serial = 1 } })
		t.expect(ProfileAdapter.owns(profile, "InkAK", LoadoutRules.DefaultSkin)).toBe(true)
		t.expect(ShopModel.netWorth(profile, PRICING)).toBe(0) -- the Ink AK is free: no "Dark skin" value
	end)
end

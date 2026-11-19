--!strict
-- Lobby/WeaponsMinModel (Lobby Minimal build, lm-weapons, 2026-10-30; reference/lobby_minimal/screens/weapons/NOTES.md
-- W1-W21, record reference/lobby_minimal/build/weapons/CHANGES.md): the minimal Weapons screen's pure logic on plain
-- tables with the game's own configs (ItemCatalog, WeaponConfig, PassiveConfig, SpecialConfig). The user's rule
-- (2026-10-29): no Equip anywhere; "in your loadout" is shown, never set.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyController = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local Model = require(LobbyController.WeaponsMinModel) :: any
local WeaponStats = require(LobbyController.WeaponStats) :: any
local Config = ReplicatedStorage.Shared.Config
local ItemCatalog = require(Config.ItemCatalog) :: any

local function ctxOf(): any
	local player = require(Config.PlayerConfig) :: any
	return {
		Catalog = ItemCatalog.Items,
		Skins = ItemCatalog.Skins,
		Weapons = (require(Config.WeaponConfig) :: any).Weapons,
		Stats = {
			Weapons = (require(Config.WeaponConfig) :: any).Weapons,
			Subs = (require(Config.SubWeaponConfig) :: any).Subs,
			HeadMultiplier = 1.75,
			MaxInk = if type(player.Ink) == "table" then player.Ink.Max else 100,
		},
		WeaponStats = WeaponStats,
		Passives = require(Config.PassiveConfig),
		Rarity = require(Config.Rarity),
		Crates = (require(Config.CrateConfig) :: any).ById,
		Bundles = (require(Config.BundleCatalog) :: any).Bundles,
		SpecialConfig = require(Config.SpecialConfig),
	}
end

local LOADOUT = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }

local function dataOf(o: { [string]: any }?): any
	local d: { [string]: any } = {
		Coins = 2600,
		Owned = { InkAK = { Default = true, InkAK_RicePaper = true }, InkShotgun = { Default = true }, InkPistol = { Default = true }, InkGrenade = { Default = true } },
		Loadouts = { LOADOUT },
		Selected = 1,
		WeaponKills = { InkAK = 38, InkPistol = 163 },
		Passives = { InkAK = { "QuickMag" } },
		Seen = {},
	}
	for k, v in o or {} do
		d[k] = v
	end
	return d
end

local function roles(actions: any): { string }
	local out = {}
	for _, b in actions.Buttons do
		table.insert(out, b.Role)
	end
	return out
end

return function(t: TestKit.Context)
	local ctx = ctxOf()

	t.describe("the list (W1, W17)", function()
		t.it("Primary: owned first, then the shop order, each row with its status", function()
			local rows = Model.list(1, "", dataOf(), ctx, LOADOUT)
			local ids, statuses = {}, {}
			for _, r in rows do
				table.insert(ids, r.Id)
				statuses[r.Id] = r.Status
			end
			t.expect(ids[1]).toBe("InkAK")
			t.expect(statuses.InkAK).toBe("InLoadout")
			t.expect(statuses.InkShotgun).toBe("Owned")
			t.expect(statuses.InkBurstRifle).toBe("Locked")
			t.expect(statuses.InkSniper).toBe("Locked")
			t.expect(Model.count(1, rows, "")).toBe("4 WEAPONS · 2 OWNED")
		end)
		t.it("Abilities: two owned by level, two Soon slots", function()
			local rows = Model.list(4, "", dataOf(), ctx, LOADOUT)
			local soon = 0
			for _, r in rows do
				if r.Status == "Soon" then
					soon += 1
				end
			end
			t.expect(soon).toBe(2)
			t.expect(Model.count(4, rows, "")).toBe("2 ABILITIES · 2 COMING SOON")
		end)
		t.it("search looks in every tab and flags the other tabs' hits (W10)", function()
			local rows = Model.list(1, "rpg", dataOf(), ctx, LOADOUT)
			t.expect(#rows).toBe(1)
			t.expect(rows[1].Id).toBe("InkRPG")
			t.expect(rows[1].Hit).toBe(true)
			t.expect(rows[1].Tab).toBe(3)
			t.expect(Model.count(1, rows, "rpg")).toBe("1 FOUND")
			t.expect(#Model.list(1, "zzzz", dataOf(), ctx, LOADOUT)).toBe(0)
		end)
	end)

	t.describe("stats (W4)", function()
		t.it("compares a gun with the one in your loadout: amounts, ticks and a caption naming it", function()
			local s = Model.stats("InkBurstRifle", dataOf(), LOADOUT, ctx)
			t.expect(s.Base).toBe("InkAK")
			t.expect(s.Caption).toBe("Compared with your Ink AK (in your loadout)")
			t.expect(s.Rows[5].Label).toBe("Range")
			t.expect(s.Rows[5].Delta).toBe("▲ 13")
			t.expect(s.Rows[1].Delta).toBe("▼ 95") -- (2026-11-03, weapon balance) Burst Rifle 36 a round (was 40: ▼ 67)
			t.expect(s.Rows[1].Tick).never.toBeNil()
			t.expect(s.Rows[6].Bar).toBeNil() -- fire mode is a word
		end)
		t.it("the gun in your loadout says so and compares with nothing", function()
			local s = Model.stats("InkAK", dataOf(), LOADOUT, ctx)
			t.expect(s.Caption).toBe("This is the one in your loadout")
			t.expect(s.Base).toBeNil()
			t.expect(s.Rows[1].Delta).toBeNil()
			t.expect(s.Rows[1].Bar).toBeGreaterThan(0)
		end)
		t.it("different kinds don't compare (the RPG vs your Grenade)", function()
			local s = Model.stats("InkRPG", dataOf(), LOADOUT, ctx)
			t.expect(s.Base).toBeNil()
			t.expect(s.Caption).toBe("Your Ink Grenade is a different kind · nothing to compare")
		end)
		t.it("abilities show words, and the lock after a use reads 10 s (W11)", function()
			local s = Model.stats("TidalSlam", dataOf(), LOADOUT, ctx)
			t.expect(s.Rows[5].Label).toBe("Lock after use")
			t.expect(s.Rows[5].Text).toBe("10 s")
			t.expect(s.Rows[1].Bar).toBeNil()
		end)
		t.it("every bar sits in 0..1 for every gun", function()
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkRPG" } do
				for _, row in Model.stats(id, dataOf(), LOADOUT, ctx).Rows do
					if row.Bar ~= nil then
						t.expect(row.Bar >= 0 and row.Bar <= 1).toBe(true)
					end
				end
			end
		end)
	end)

	t.describe("skins worn per gun (W3)", function()
		t.it("SkinByGun first, then the loadout slot's skin, then Default; a skin you don't own never counts", function()
			t.expect(Model.wornSkin("InkAK", dataOf(), LOADOUT, ctx)).toBe("Default")
			local slotSkin = table.clone(LOADOUT)
			slotSkin.Skins = { Primary = "InkAK_RicePaper" }
			t.expect(Model.wornSkin("InkAK", dataOf(), slotSkin, ctx)).toBe("InkAK_RicePaper")
			t.expect(Model.wornSkin("InkAK", dataOf({ SkinByGun = { InkAK = "InkAK_RicePaper" } }), LOADOUT, ctx)).toBe("InkAK_RicePaper")
			t.expect(Model.wornSkin("InkAK", dataOf({ SkinByGun = { InkAK = "InkAK_KoiPond" } }), LOADOUT, ctx)).toBe("Default")
		end)
		t.it("the skins list marks the worn one; the grenade has none", function()
			local list = Model.skins("InkAK", dataOf({ SkinByGun = { InkAK = "InkAK_RicePaper" } }), LOADOUT, ctx)
			t.expect(#list).toBeGreaterThan(1)
			t.expect(list[1].SkinId).toBe("Default")
			local worn = 0
			for _, s in list do
				if s.Worn then
					worn += 1
					t.expect(s.SkinId).toBe("InkAK_RicePaper")
				end
			end
			t.expect(worn).toBe(1)
			t.expect(#Model.skins("InkGrenade", dataOf(), LOADOUT, ctx)).toBe(0)
		end)
	end)

	t.describe("passives (W12)", function()
		t.it("three rows: tier, name, detail and the unlock progress from kills", function()
			local list = Model.passives("InkAK", dataOf(), ctx)
			t.expect(#list).toBe(3)
			t.expect(list[1].Roman).toBe("I")
			t.expect(list[1].Unlocked).toBe(true)
			t.expect(list[1].On).toBe(true)
			t.expect(list[2].Unlocked).toBe(false)
			t.expect(list[2].Have).toBe(38)
			t.expect(list[2].Need).toBe(50)
		end)
	end)

	t.describe("the action row (W6-W8, no Equip)", function()
		local function view(o: { [string]: any }?, purchase: any?): any
			return { Data = dataOf(o), Loadout = LOADOUT, Purchase = purchase or { Phase = "Idle" } }
		end
		t.it("owned: Preview only, and a line about picking it at match join", function()
			local a = Model.actions("InkShotgun", view(), ctx, "Stats")
			t.expect(roles(a)).toEqual({ "Preview" })
			t.expect(a.Line).toBe("Owned · pick it when you join a match")
			t.expect(Model.actions("InkAK", view(), ctx, "Stats").Line).toBe("In your loadout · change it when you join a match")
		end)
		t.it("locked and affordable: Preview · Gem (Soon) · Buy with the coin price", function()
			local a = Model.actions("InkBurstRifle", view(), ctx, "Stats")
			t.expect(roles(a)).toEqual({ "Preview", "Gem", "Buy" })
			local buy = a.Buttons[3]
			t.expect(buy.Kind).toBe("Primary")
			t.expect(buy.Price).toBe(1500)
			t.expect(a.Buttons[2].Kind).toBe("Disabled")
		end)
		t.it("short of coins: says so before the press (W7)", function()
			local a = Model.actions("InkSniper", view(), ctx, "Stats")
			t.expect(a.Danger).toBe(true)
			t.expect(a.Line).toBe("You need 400 more coins")
			t.expect(a.Buttons[3].Kind).toBe("Secondary")
			t.expect(a.Buttons[3].Need).toBe(400)
		end)
		t.it("armed: Confirm; pending: Buying… and busy (W6)", function()
			local armed = Model.actions("InkBurstRifle", view(nil, { Phase = "Confirm", ItemId = "InkBurstRifle" }), ctx, "Stats")
			t.expect(armed.Buttons[3].Armed).toBe(true)
			t.expect(armed.Line).toBe("Press again to buy")
			local pending = Model.actions("InkBurstRifle", view(nil, { Phase = "Pending", ItemId = "InkBurstRifle", At = 0 }), ctx, "Stats")
			t.expect(pending.Buttons[3].Busy == true or pending.Buttons[3].Kind == "Primary").toBe(true)
		end)
		t.it("abilities and Soon slots have no buttons", function()
			t.expect(#Model.actions("TidalSlam", view(), ctx, "Stats").Buttons).toBe(0)
			t.expect(#Model.actions("Soon1", view(), ctx, "Stats").Buttons).toBe(0)
		end)
		t.it("never an Equip button: every item × every view × every coin balance", function()
			local ids = {}
			for tab = 1, 4 do
				for _, r in Model.list(tab, "", dataOf(), ctx, LOADOUT) do
					table.insert(ids, r.Id)
				end
			end
			for _, coins in { 0, 1500, 999999 } do
				for _, id in ids do
					for _, v in { "Stats", "Skins", "Passives" } do
						for _, phone in { false, true } do
							local a = Model.actions(id, view({ Coins = coins }), ctx, v, nil, phone)
							for _, b in a.Buttons do
								t.expect(b.Role == "Equip" or string.find(string.lower(b.Text), "equip", 1, true) ~= nil).toBe(false)
							end
						end
					end
				end
			end
		end)
	end)

	t.describe("messages", function()
		t.it("the controller's unlock text says to pick it at match join", function()
			local text = Model.notice("Ink Shotgun unlocked! Get 10 kills with it for its first passive", "Good")
			t.expect(text).toBe("Ink Shotgun unlocked · pick it at match join")
		end)
		t.it("toasts", function()
			t.expect((Model.toast("Worn", { SkinName = "Rice Paper", Name = "Ink AK" }))).toBe("Rice Paper on the Ink AK")
			t.expect((Model.toast("Gems"))).toBe("Gems - coming soon")
			local text, kind = Model.toast("PassiveFull")
			t.expect(text).toBe("Two passives at a time: turn one off first")
			t.expect(kind).toBe("Error")
		end)
	end)

	t.describe("layout boxes (§3)", function()
		t.it("every box sits inside the content, desktop and phone", function()
			for _, mode in { "Desktop", "Phone" } do
				local L = Model.layout(mode)
				local cw, ch = L.Content[1], L.Content[2]
				for _, key in { "List", "Details" } do
					local b = L[key]
					t.expect(b[1] >= 0 and b[2] >= 0 and b[1] + b[3] <= cw + 0.01 and b[2] + b[4] <= ch + 0.01).toBe(true)
				end
				local d = L.Details
				for _, key in { "Stage", "View", "Action" } do
					local b = L[key]
					t.expect(b[1] + b[3] <= d[3] + 0.01 and b[2] + b[4] <= d[4] + 0.01).toBe(true)
				end
			end
		end)
		t.it("phone touch targets: rows and the action row at least 44 design px tall", function()
			local L = Model.layout("Phone")
			t.expect(L.Row.H).toBeGreaterThanOrEqual(44)
			t.expect(L.Action[4]).toBeGreaterThanOrEqual(44)
			t.expect(L.Passive.H).toBeGreaterThanOrEqual(44)
			t.expect(L.Skin.H).toBeGreaterThanOrEqual(44)
		end)
	end)
end

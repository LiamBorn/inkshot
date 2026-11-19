"""Group 364 live: edits to Tests/Lobby/LobbyScreens.spec, LobbyLayout.spec and ShopModel.spec.

Usage: python3 patch_specs.py <dir with *.before.lua> <out dir>
Every old text must match exactly once (re-applying after an InkSync / Rojo overwrite is safe).
"""
import os
import sys


def apply(text: str, edits, name: str) -> str:
    for old, new in edits:
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name}: edit anchor found {count} times: {old[:80]!r}")
        text = text.replace(old, new)
    return text


# ---------------------------------------------------------------------------------------------- LobbyScreens

NEW_SHOP_TESTS = '''	t.describe("WeaponShopScreen", function()
		local ctx: WeaponShopScreen.Context = {
			Weapons = WEAPONS,
			Catalog = CATALOG,
			Pricing = PRICING,
			SortOrder = nil,
			Stats = { Weapons = WEAPONS, Subs = SubWeaponConfig.Subs :: any, HeadMultiplier = nil, MaxInk = 100 },
		}

		local function newShop(gui: ScreenGui, log: { string }, context: WeaponShopScreen.Context?)
			return WeaponShopScreen.new(gui, context or ctx, {
				Equip = function(itemId: string, skinId: string)
					table.insert(log, "Equip " .. itemId .. "/" .. skinId)
				end,
				Buy = function(entry: ShopModel.Entry)
					table.insert(log, "Buy " .. entry.ItemId .. "/" .. entry.SkinId)
				end,
				Soon = function(_button: GuiObject, what: string)
					table.insert(log, "Soon " .. what)
				end,
				Back = function()
					table.insert(log, "Back")
				end,
			})
		end

		t.it("(Group 364) shop: the list per tab, selected / equipped / locked slots, stats card, coins, BUY / EQUIP, tabs, skins", function()
			local gui = clone("WeaponShopScreen") :: ScreenGui
			local log: { string } = {}
			local binder = newShop(gui, log)
			local data = mockData()
			binder:Open({ Mode = "Shop", Slot = nil, Data = data, Loadout = data.Loadouts[2], Purchase = ShopModel.idle() })
			local info = binder:Inspect()
			t.expect(info.Design).toBe("Group364")
			t.expect(info.Tab).toBe("Snipers") -- the equipped loadout's primary (Ink Sniper)
			t.expect(info.Grid.Owned).toEqual({ "InkSniper/Default" })
			t.expect(info.Grid.ForSale).toEqual({})
			t.expect(info.Grid.Premium).toEqual({ "InkSniper/Gold" }) -- the made-up premium skin: NORMAL CHEST
			t.expect(info.Headers).toEqual({ Owned = "OWNED", ForSale = false, Premium = "NORMAL CHEST" })
			t.expect(info.Item).toBe("InkSniper")
			t.expect(info.Selected).toBe("Owned1Btn")
			t.expect(info.Checks).toEqual({ "Owned1Btn" }) -- loadout 2's primary
			t.expect(info.Locks).toEqual({ "NormalChest1Btn" })
			t.expect(info.Title).toBe("INK SNIPER")
			t.expect(info.ButtonKind).toBe("Equipped")
			t.expect(#info.Stats).toBe(6)
			t.expect(info.Stats[6]).toBe("Charge")
			t.expect(info.Coins).toBe("2,000")
			t.expect(info.Gems).toBe("0")
			t.expect(info.SoonTabs).toEqual({ "SMGs" }) -- the game has no SMG yet
			t.expect(info.DesignedRenderHidden).toBe(true)
			-- the slots show 3D renders in place of the designer's pictures
			local render = Common.find(gui, "Screen.WeaponList.Content.Owned.Owned1Btn.Render") :: ImageLabel
			t.expect(render.Image).toBe("")
			if WeaponModels.source("InkSniper") ~= nil then
				t.expect(render:FindFirstChild(WeaponModels.IconName)).never.toBeNil()
			end
			binder:SelectTab("Rifles")
			info = binder:Inspect()
			t.expect(info.Grid.Owned).toEqual({ "InkAK/Default" })
			t.expect(info.Grid.ForSale).toEqual({ "InkBurstRifle/Default" })
			t.expect(info.Chip).toBe("#11 OF 1.2K")
			binder:Select("InkBurstRifle", nil)
			info = binder:Inspect()
			t.expect(info.Selected).toBe("ForSale1Btn")
			t.expect(info.ButtonKind).toBe("Buy")
			t.expect(info.Button).toBe("BUY  900")
			t.expect(table.find(info.Locks, "ForSale1Btn") ~= nil).toBe(true)
			UiFx.Activate(Common.find(gui, "Screen.StatsCard.Panel.EquipBtn") :: Instance)
			t.expect(log[#log]).toBe("Buy InkBurstRifle/Default")
			-- skins: the Ink AK's owned (made-up) Gold skin is its premium entry
			binder:Select("InkAK", nil)
			t.expect(binder:CycleSkin()).toBe(true)
			info = binder:Inspect()
			t.expect(info.Skin).toBe("Gold")
			t.expect(info.Preview.SkinId).toBe("Gold")
			t.expect(info.ButtonKind).toBe("Equip") -- loadout 2 has the Sniper
			UiFx.Activate(Common.find(gui, "Screen.StatsCard.Panel.EquipBtn") :: Instance)
			t.expect(log[#log]).toBe("Equip InkAK/Gold")
			-- tabs: Q / E skip SMGS, which is "soon"
			binder:CycleTab(1)
			t.expect(binder:Inspect().Tab).toBe("Shotguns")
			binder:SelectTab("SMGs")
			t.expect(binder:Inspect().Tab).toBe("Shotguns")
			UiFx.Activate(Common.find(gui, "Screen.Tabs.SmgsBtn") :: Instance)
			t.expect(log[#log]).toBe("Soon SMGs")
			for _, path in { "Categories.ContractsBtn", "Currency.Gems.AddBtn", "Currency.Coins.AddBtn", "BackBtn" } do
				UiFx.Activate(Common.find(gui, "Screen." .. path) :: Instance)
			end
			t.expect({ log[#log - 3], log[#log - 2], log[#log - 1], log[#log] }).toEqual({ "Soon Contracts", "Soon Gems", "Soon Buying coins", "Back" })
			local panels = { "WeaponList", "StatsCard", "Tabs", "Categories", "BackBtn", "Currency" }
			checkLayout(t, gui, (binder.Preview :: any).Frame, panels)
			checkLayout(t, gui, Common.find(gui, "Screen.LobbyNotice") :: GuiObject, panels)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("(Group 364) today's catalog: NORMAL CHEST is two locked soon slots; MISC lists the pistol, grenade and RPG", function()
			local gui = clone("WeaponShopScreen") :: ScreenGui
			local log: { string } = {}
			local plain = table.clone(ctx)
			plain.Pricing = { ItemPrice = PRICING.ItemPrice, SkinPrice = PRICING.SkinPrice, UnlockLevel = PRICING.UnlockLevel }
			local binder = newShop(gui, log, plain)
			local data = mockData()
			binder:Open({ Mode = "Shop", Slot = nil, Data = data, Loadout = data.Loadouts[1], Purchase = ShopModel.idle() })
			local info = binder:Inspect()
			t.expect(info.Tab).toBe("Rifles") -- loadout 1's primary (Ink AK)
			t.expect(info.Grid.Premium).toEqual({})
			t.expect(info.ChestSoon).toBe(2)
			t.expect(info.Headers.Premium).toBe("NORMAL CHEST")
			t.expect(table.find(info.Locks, "NormalChest2Btn") ~= nil).toBe(true)
			UiFx.Activate(Common.find(gui, "Screen.WeaponList.Content.NormalChest.NormalChest1Btn") :: Instance)
			t.expect(log[#log]).toBe("Soon Chests")
			binder:SelectTab("Misc")
			info = binder:Inspect()
			t.expect(info.Grid.Owned).toEqual({ "InkPistol/Default", "InkGrenade/Default", "InkRPG/Default" })
			t.expect(info.Headers.ForSale).toBe(false) -- nothing left to buy here
			-- three owned: a third slot is copied from the designer's, and the row stays centred
			local content = Common.find(gui, "Screen.WeaponList.Content") :: Instance
			local first = Common.find(content, "Owned.Owned1Btn") :: GuiObject
			local third = Common.find(content, "Owned.Owned3Btn") :: GuiObject
			t.expect(third).never.toBeNil()
			t.expect(third:GetAttribute(Common.RuntimeAttribute)).toBe(true)
			t.expect(math.abs(first.Position.X.Scale + third.Position.X.Scale - 1) < 1e-6).toBe(true)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("(Group 364) picker: only the slot's owned items under its name, FOR SALE / NORMAL CHEST hidden, EQUIP the pick", function()
			local gui = clone("WeaponShopScreen") :: ScreenGui
			local log: { string } = {}
			local binder = newShop(gui, log)
			local data = mockData()
			binder:Open({ Mode = "Picker", Slot = "Utility", Data = data, Loadout = data.Loadouts[1], Purchase = ShopModel.idle() })
			local info = binder:Inspect()
			t.expect(info.Mode).toBe("Picker")
			t.expect(info.Tab).toBe("Misc")
			t.expect(info.Grid.Owned).toEqual({ "InkGrenade/Default", "InkRPG/Default" })
			t.expect(info.Headers).toEqual({ Owned = "UTILITY", ForSale = false, Premium = false })
			t.expect(info.Item).toBe("InkGrenade") -- the slot's equipped item
			t.expect(info.ButtonKind).toBe("Equipped")
			t.expect(info.DisabledTabs).toEqual({ "Rifles", "Shotguns", "Snipers" }) -- no owned utility item there
			binder:Select("InkRPG", nil)
			t.expect(binder:Inspect().ButtonKind).toBe("Equip")
			UiFx.Activate(Common.find(gui, "Screen.StatsCard.Panel.EquipBtn") :: Instance)
			t.expect(log[#log]).toBe("Equip InkRPG/Default")
			-- the picker cycles owned skins only: the RPG has just its default
			t.expect(binder:CycleSkin()).toBe(false)
			t.expect(binder:Inspect().Skin).toBe("Default")
			binder:Destroy()
			gui:Destroy()
		end)
	end)

'''

LOBBY_SCREENS = [
("""			local gui = clone("LobbyScreen") :: ScreenGui
			local close = clone("WeaponShopScreen") :: ScreenGui -- (Group 357) the close art now comes from the shop
			local opened: { string } = {}""", """			local gui = clone("LobbyScreen") :: ScreenGui
			-- (Group 364) the shop has a BACK button as well now: the lobby template carries its own settings button
			local opened: { string } = {}"""),
("""			}, Common.find(close, "Screen.CloseBtn") :: GuiButton)
			local info = binder:Inspect()""", """			}, nil)
			local info = binder:Inspect()"""),
("""			t.expect(info.Settings).toBe(true)
""", """			t.expect(info.Settings).toBe(true)
			-- (Group 364) the designer's settings button (its own art), not a runtime copy
			t.expect((Common.find(gui, "Screen.LobbySettingsBtn") :: Instance):GetAttribute(Common.RuntimeAttribute)).toBeNil()
"""),
("""			checkLayout(t, gui, Common.find(gui, "Screen.LobbySettingsBtn") :: GuiObject, { "SideButtons", "BottomPlates", "Currency" })
			binder:Destroy()
			gui:Destroy()
			close:Destroy()
		end)""", """			checkLayout(t, gui, Common.find(gui, "Screen.LobbySettingsBtn") :: GuiObject, { "SideButtons", "BottomPlates", "Currency" })
			binder:Destroy()
			gui:Destroy()
		end)"""),
]


def lobby_screens(text: str) -> str:
    text = apply(text, LOBBY_SCREENS, "LobbyScreens.spec")
    start_anchor = '\tt.describe("WeaponShopScreen", function()\n'
    end_anchor = '\tt.it("never leaves anything in the designer templates", function()\n'
    if text.count(start_anchor) != 1 or text.count(end_anchor) != 1:
        sys.exit("LobbyScreens.spec: shop block anchors not unique")
    start, end = text.index(start_anchor), text.index(end_anchor)
    if not start < end:
        sys.exit("LobbyScreens.spec: shop block anchors out of order")
    return text[:start] + NEW_SHOP_TESTS + text[end:]


# ---------------------------------------------------------------------------------------------- LobbyLayout

LOBBY_LAYOUT = [
("""			local gui = clone("LobbyScreen") :: ScreenGui
			local close = clone("WeaponShopScreen") :: ScreenGui -- (Group 357) the close art now comes from the shop
			local binder = LobbyScreen.new(gui, {""", """			local gui = clone("LobbyScreen") :: ScreenGui
			-- (Group 364) the lobby template carries its own settings button (the shop has a BACK button now)
			local binder = LobbyScreen.new(gui, {"""),
("""			}, Common.find(close, "Screen.CloseBtn") :: GuiButton)
			local problems: { Problem } = {}""", """			}, nil)
			local problems: { Problem } = {}"""),
("""			binder:Destroy()
			gui:Destroy()
			close:Destroy()
		end)""", """			binder:Destroy()
			gui:Destroy()
		end)"""),
("""		t.it("(Group 357) the loadout screen's whole content moves below the top bar; its bottom edge stays", function()
			-- its title and coin rows sit under the bar in Figma, the cards right below them: the content moves
			-- (a centre-anchored Screen root: the position moves by the part of the shrink above the anchor)
			local gui = clone("LoadoutScreen") :: ScreenGui
			local root = gui:FindFirstChild("Screen") :: GuiObject
			local authoredPos, authoredSize = root.Position, root.Size
			for _, size in { Vector2.new(1920, 1080), Vector2.new(750, 369) } do
				root.Position, root.Size = authoredPos, authoredSize
				local beforePos, beforeSize = Layout.rect(root, Vector2.zero, size)
				local stop = Common.fitTopbar(fakeGui(Vector2.zero, size, TOPBAR), root, {}, function(): number
					return TOPBAR
				end)
				local pos, extent = Layout.rect(root, Vector2.zero, size)
				t.expect(pos.Y >= TOPBAR + Layout.TopbarMargin - 0.5).toBe(true)
				t.expect(math.abs(pos.Y + extent.Y - (beforePos.Y + beforeSize.Y)) <= 0.5).toBe(true)
				stop()
			end
			gui:Destroy()
		end)""", """		t.it("(Group 357 / 364) the loadout screen's and the shop's whole content moves below the top bar; the bottom edge stays", function()
			-- their titles / tabs and coin rows sit under the bar in Figma, the cards / lists right below them: the
			-- content moves (a centre-anchored Screen root: the position moves by the part of the shrink above the anchor)
			for _, name in { "LoadoutScreen", "WeaponShopScreen" } do
				local gui = clone(name) :: ScreenGui
				local root = gui:FindFirstChild("Screen") :: GuiObject
				local authoredPos, authoredSize = root.Position, root.Size
				for _, size in { Vector2.new(1920, 1080), Vector2.new(750, 369) } do
					root.Position, root.Size = authoredPos, authoredSize
					local beforePos, beforeSize = Layout.rect(root, Vector2.zero, size)
					local stop = Common.fitTopbar(fakeGui(Vector2.zero, size, TOPBAR), root, {}, function(): number
						return TOPBAR
					end)
					local pos, extent = Layout.rect(root, Vector2.zero, size)
					t.expect(pos.Y >= TOPBAR + Layout.TopbarMargin - 0.5).toBe(true)
					t.expect(math.abs(pos.Y + extent.Y - (beforePos.Y + beforeSize.Y)) <= 0.5).toBe(true)
					stop()
				end
				gui:Destroy()
			end
		end)"""),
]

# ---------------------------------------------------------------------------------------------- ShopModel

SHOP_MODEL = [
("""		t.it("sorts the seven items into the four designer tabs", function()
			t.expect(ShopModel.categoryOf("InkPistol", WEAPONS)).toBe("Pistols")
			t.expect(ShopModel.categoryOf("InkAK", WEAPONS)).toBe("Automatics")
			t.expect(ShopModel.categoryOf("InkBurstRifle", WEAPONS)).toBe("Automatics")
			t.expect(ShopModel.categoryOf("InkShotgun", WEAPONS)).toBe("Shotguns")
			for _, misc in { "InkSniper", "InkRPG", "InkGrenade" } do
				t.expect(ShopModel.categoryOf(misc, WEAPONS)).toBe("Misc")
			end
			t.expect(ShopModel.categoryOf("InkAK", { InkAK = { ShopCategory = "Pistols" } })).toBe("Pistols")
			-- no tab holds more items than the designer's three slots per group
			for _, category in ShopModel.Categories do
				local grid = ShopModel.grid(data(0, STARTER), category, ctx("Shop"))
				t.expect(#grid.Owned + #grid.ForSale <= ShopModel.GroupSize).toBe(true)
				t.expect(#grid.Premium <= ShopModel.GroupSize).toBe(true)
			end
		end)""", """		t.it("(Group 364) sorts the seven items into the RIFLES / SHOTGUNS / SNIPERS / MISC tabs; SMGS has none yet", function()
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
		end)"""),
("""			local grid = ShopModel.grid(data(0, STARTER), "Automatics", ctx("Shop"))
			t.expect(#grid.Owned).toBe(1)""", """			local grid = ShopModel.grid(data(0, STARTER), "Rifles", ctx("Shop"))
			t.expect(#grid.Owned).toBe(1)"""),
("""			-- today's catalog has no premium offers: the Premium group stays empty (designer "?" slots)
			local plain: ShopModel.Pricing = { ItemPrice = PRICING.ItemPrice, SkinPrice = PRICING.SkinPrice }
			local today = ShopModel.grid(data(0, STARTER), "Automatics", { Mode = "Shop", Slot = nil, Weapons = WEAPONS, Pricing = plain, SortOrder = nil })""",
 """			-- today's catalog has no premium offers: the Premium group stays empty (NORMAL CHEST "soon" slots)
			local plain: ShopModel.Pricing = { ItemPrice = PRICING.ItemPrice, SkinPrice = PRICING.SkinPrice }
			local today = ShopModel.grid(data(0, STARTER), "Rifles", { Mode = "Shop", Slot = nil, Weapons = WEAPONS, Pricing = plain, SortOrder = nil })"""),
("""			local primary = ShopModel.tabs(owned, ctx("Picker", "Primary"))
			t.expect(primary).toEqual({ "Automatics", "Misc" })
			local misc = ShopModel.grid(owned, "Misc", ctx("Picker", "Primary"))
			t.expect(#misc.Owned).toBe(1)
			t.expect(misc.Owned[1].ItemId).toBe("InkSniper") -- not the grenade (Utility)
			t.expect(#misc.ForSale + #misc.Premium).toBe(0)
			t.expect(ShopModel.tabs(owned, ctx("Picker", "Secondary"))).toEqual({ "Pistols" })
			t.expect(ShopModel.find(misc, "InkSniper", nil)).never.toBeNil()
			t.expect(ShopModel.find(misc, "InkAK", nil)).toBeNil()""", """			local primary = ShopModel.tabs(owned, ctx("Picker", "Primary"))
			t.expect(primary).toEqual({ "Rifles", "Snipers" })
			local snipers = ShopModel.grid(owned, "Snipers", ctx("Picker", "Primary"))
			t.expect(#snipers.Owned).toBe(1)
			t.expect(snipers.Owned[1].ItemId).toBe("InkSniper")
			t.expect(#snipers.ForSale + #snipers.Premium).toBe(0)
			-- MISC holds no primary: the pistol is the Secondary, the grenade the Utility
			t.expect(#ShopModel.grid(owned, "Misc", ctx("Picker", "Primary")).Owned).toBe(0)
			t.expect(ShopModel.tabs(owned, ctx("Picker", "Secondary"))).toEqual({ "Misc" })
			t.expect(ShopModel.find(snipers, "InkSniper", nil)).never.toBeNil()
			t.expect(ShopModel.find(snipers, "InkAK", nil)).toBeNil()"""),
("""			local grid = ShopModel.grid(profile, "Automatics", ctx("Shop"))
			t.expect(button(profile, grid.Owned[1]).Kind).toBe("Equipped")
			local misc = ShopModel.grid(profile, "Misc", ctx("Shop"))
			local sniper = ShopModel.find(misc, "InkSniper", nil) :: ShopModel.Entry""", """			local grid = ShopModel.grid(profile, "Rifles", ctx("Shop"))
			t.expect(button(profile, grid.Owned[1]).Kind).toBe("Equipped")
			local snipers = ShopModel.grid(profile, "Snipers", ctx("Shop"))
			local sniper = ShopModel.find(snipers, "InkSniper", nil) :: ShopModel.Entry"""),
("""			local rifle = ShopModel.grid(rich, "Automatics", ctx("Shop")).ForSale[1]
			local buy = button(rich, rifle)""", """			local rifle = ShopModel.grid(rich, "Rifles", ctx("Shop")).ForSale[1]
			local buy = button(rich, rifle)"""),
("""			local profile = data(5000, STARTER)
			local rifle = ShopModel.grid(profile, "Automatics", ctx("Shop")).ForSale[1]
			local purchase = ShopModel.idle()""", """			local profile = data(5000, STARTER)
			local rifle = ShopModel.grid(profile, "Rifles", ctx("Shop")).ForSale[1]
			local purchase = ShopModel.idle()"""),
("""			local rifle = ShopModel.grid(profile, "Automatics", ctx("Shop")).ForSale[1]
			local purchase = ShopModel.press(ShopModel.idle(), rifle, 0)""", """			local rifle = ShopModel.grid(profile, "Rifles", ctx("Shop")).ForSale[1]
			local purchase = ShopModel.press(ShopModel.idle(), rifle, 0)"""),
]


if __name__ == "__main__":
    src, out = sys.argv[1], sys.argv[2]
    jobs = [
        ("LobbyScreens.spec", lobby_screens),
        ("LobbyLayout.spec", lambda t: apply(t, LOBBY_LAYOUT, "LobbyLayout.spec")),
        ("ShopModel.spec", lambda t: apply(t, SHOP_MODEL, "ShopModel.spec")),
    ]
    for name, job in jobs:
        text = open(os.path.join(src, name + ".before.lua")).read()
        result = job(text)
        if "Automatics" in result and name == "ShopModel.spec":
            sys.exit("ShopModel.spec still mentions Automatics")
        open(os.path.join(out, name + ".lua"), "w").write(result)
        print("wrote", name)

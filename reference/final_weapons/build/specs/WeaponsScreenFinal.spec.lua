--!strict
-- Lobby/WeaponsScreenFinal (FinalWeapons build, wf-specs, 2026-11-04; reference/final_weapons/build/specs/CHANGES.md):
-- the FinalWeapons binder (LobbyController.Screens.WeaponsScreenFinal, wf-screen; API build/screen/API.md) through the
-- dispatcher on a non-Archivable copy of the template (StarterGui.UI.WeaponsScreen.Final after the swap, else
-- StarterGui.UI.Drafts.WeaponsScreen_Import.Final; CONTRACT "The template"). Covers the dispatcher's Final route (gui
-- attribute Design == "Final" + a Final frame; Minimal and Screen hidden; Design = "Minimal" = the rollback; a frame the
-- binder can't bind falls back), the template's names, the four tabs and their cards in order (PLAN §4, D2), the rarity
-- tints (§5e), the Selected look following a pick (M5), side buttons only when usable (M6, D12), one-press BUY (D8) through
-- the controller's real two-step buy (ShopModel.press: one press = one purchase), the deny path (M7), TEST =
-- actions.Preview(item, skin) for any item (D17) with TEST's splat only while selected (D13), the SKINS view + wear (M9,
-- D9), PASSIVES (2 on, D10), HandleBack (PASSIVES -> SKINS -> the M12 close, one Back), "+" Soon!, no idle motion, Destroy.
-- Edit mode; the binder's motion runs on its own clock (binder:Step), so nothing here needs Studio to draw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyController = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local Dispatcher = require(LobbyController.Screens.WeaponsScreen) :: any
local ShopModel = require(LobbyController.ShopModel) :: any
local Config = ReplicatedStorage.Shared.Config
local MinimalStyle = Config.MinimalStyle

local HEX: { [string]: { string } } = {
	Common = { "4D4D4D", "E9E9E9" },
	Uncommon = { "44BE5A", "01F511" },
	Rare = { "4467BE", "0192F5" },
	Epic = { "7844BE", "BC01F5" },
	Legendary = { "C58C3C", "F58F01" },
	Soon = { "3A3A3A", "5B5B5B" },
}

local function templateFinal(): Instance?
	local ui = StarterGui:FindFirstChild("UI")
	local live = ui and ui:FindFirstChild("WeaponsScreen")
	if live and live:FindFirstChild("Final") then
		return live:FindFirstChild("Final")
	end
	local drafts = ui and ui:FindFirstChild("Drafts")
	local import = drafts and drafts:FindFirstChild("WeaponsScreen_Import")
	return import and import:FindFirstChild("Final")
end

local function templateMinimal(): Instance?
	local ui = StarterGui:FindFirstChild("UI")
	local live = ui and ui:FindFirstChild("WeaponsScreen")
	if live and live:FindFirstChild("Minimal") then
		return live:FindFirstChild("Minimal")
	end
	local drafts = ui and ui:FindFirstChild("Drafts")
	local lm = drafts and drafts:FindFirstChild("LobbyMinimal")
	local folder = lm and lm:FindFirstChild("WeaponsScreen")
	return folder and folder:FindFirstChild("Minimal")
end

local function binderScript(): ModuleScript?
	local m = LobbyController.Screens:FindFirstChild("WeaponsScreenFinal")
	return if m ~= nil and m:IsA("ModuleScript") then m else nil
end

local function ctxOf(): any
	local weapons = (require(Config.WeaponConfig) :: any).Weapons
	return {
		Catalog = (require(Config.ItemCatalog) :: any).Items,
		Skins = (require(Config.ItemCatalog) :: any).Skins,
		Weapons = weapons,
		Stats = { Weapons = weapons, Subs = (require(Config.SubWeaponConfig) :: any).Subs, HeadMultiplier = 1.75, MaxInk = 100 },
		WeaponStats = require(LobbyController.WeaponStats),
		Passives = require(Config.PassiveConfig),
		Rarity = require(Config.Rarity),
		Crates = (require(Config.CrateConfig) :: any).ById,
		Bundles = (require(Config.BundleCatalog) :: any).Bundles,
		SpecialConfig = require(Config.SpecialConfig),
	}
end

local folders: { Instance } = {}
local binders: { any } = {}

-- a non-Archivable ScreenGui like StarterGui.UI.WeaponsScreen: Screen (old frame), Minimal, and Final when asked
local function newGui(o: { [string]: any }): ScreenGui
	local folder = Instance.new("Folder")
	folder.Name = "WeaponsScreenFinalSpec"
	folder.Archivable = false
	table.insert(folders, folder)
	local gui = Instance.new("ScreenGui")
	gui.Name = "WeaponsScreen"
	gui.Parent = folder
	local old = Instance.new("Frame")
	old.Name = "Screen"
	old.Parent = gui
	if o.RealMinimal then
		(templateMinimal() :: Instance):Clone().Parent = gui
	else
		local mini = Instance.new("Frame")
		mini.Name = "Minimal"
		mini.Parent = gui
	end
	if o.Final == "Empty" then
		local f = Instance.new("Frame")
		f.Name = "Final"
		f.Parent = gui
	elseif o.Final then
		(templateFinal() :: Instance):Clone().Parent = gui
	end
	if o.Design ~= nil then
		gui:SetAttribute("Design", o.Design)
	end
	return gui
end

type Rig = { B: any, Calls: { { any } }, Sent: { any }, Gui: ScreenGui, View: any, Data: any, Ctx: any }

-- the binder's clock: one Step moves it at most 0.25 s, so time goes forward in 0.05 s steps (as a frame loop would)
local function advance(b: any, seconds: number)
	local n = math.max(1, math.ceil(seconds / 0.05 - 1e-6))
	for _ = 1, n do
		b:Step(seconds / n)
	end
end

-- the binder bound through the dispatcher, opened on a profile: the Ink AK (+ Rice Paper), Ink Shotgun, Ink Pistol, Ink
-- Grenade owned, 2,600 coins, 38 AK / 163 Pistol kills, Quick Mag on the AK. Buy runs the controller's two-step machine.
local function rig(o: { [string]: any }?): Rig
	local opts = o or {}
	local calls: { { any } } = {}
	local sent: { any } = {}
	local purchase = ShopModel.idle()
	local loadout = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	local data = {
		Coins = opts.Coins or 2600,
		Owned = { InkAK = { Default = true, InkAK_RicePaper = true }, InkShotgun = { Default = true }, InkPistol = { Default = true }, InkGrenade = { Default = true } },
		Loadouts = { loadout },
		Selected = 1,
		WeaponKills = { InkAK = 38, InkPistol = 163 },
		Passives = { InkAK = { "QuickMag" } },
		Seen = {},
		SkinByGun = {},
	}
	local view = { Data = data, Loadout = loadout, Purchase = { Phase = "Idle" } }
	local r: any = { Calls = calls, Sent = sent, View = view, Data = data }
	local actions: { [string]: any } = {}
	for _, name in { "Equip", "MarkSeen", "Bundle", "Soon", "Preview", "Back", "SelectLoadout" } do
		actions[name] = function(...)
			table.insert(calls, { name, ... })
		end
	end
	-- LobbyController's buy(entry): ShopModel.press decides when a request goes out (one per purchase)
	actions.Buy = function(entry: any)
		table.insert(calls, { "Buy", entry })
		local nextState, send = ShopModel.press(purchase, entry, os.clock())
		purchase = nextState
		if send then
			table.insert(sent, entry)
		end
	end
	-- as the controller: the passives list / the worn skin show at once (its overlay, then the profile agrees)
	actions.SetPassives = function(itemId: string, list: { string })
		table.insert(calls, { "SetPassives", itemId, table.clone(list) })
		data.Passives[itemId] = table.clone(list)
		if r.B ~= nil then
			r.B:Refresh(view)
		end
	end
	actions.WearSkin = function(itemId: string, skinId: string)
		table.insert(calls, { "WearSkin", itemId, skinId })
		data.SkinByGun[itemId] = if skinId == "Default" then nil else skinId
		if r.B ~= nil then
			r.B:Refresh(view)
		end
	end
	local gui = newGui({ Final = true, Design = "Final" })
	local ctx = ctxOf()
	local b = Dispatcher.new(gui, ctx, actions)
	table.insert(binders, b)
	if type(b._mode) == "function" then
		b:_mode("Desktop")
	end
	b:Refresh(view)
	b:SetCurrency(data.Coins, nil)
	b:PlayIntro()
	advance(b, 2.5)
	r.B, r.Gui, r.Ctx = b, gui, ctx
	return r :: Rig
end

local function callsOf(r: Rig, name: string): { { any } }
	local out = {}
	for _, c in r.Calls do
		if c[1] == name then
			table.insert(out, c)
		end
	end
	return out
end

local function ids(list: { any }, field: string?): { any }
	local out = {}
	for i, e in list do
		out[i] = e[field or "Id"]
	end
	return out
end

local function card(s: any, id: string): any?
	for _, c in s.Cards do
		if c.Id == id then
			return c
		end
	end
	return nil
end

local function selectedIds(s: any): { string }
	local out = {}
	for _, c in s.Cards do
		if c.Selected then
			table.insert(out, c.Id)
		end
	end
	return out
end

local function hex(c: any): string
	return if typeof(c) == "Color3" then string.upper((c :: Color3):ToHex()) else tostring(c)
end

-- a click (or tap) and the motion it starts (every control tween is <= 0.3 s; SKINS / tabs land within ~0.7 s)
local function pick(r: Rig, id: string): boolean
	local ok = r.B:_pick(id)
	advance(r.B, 1.5)
	return ok
end

local function press(r: Rig, name: string): boolean
	local ok = r.B:_press(name)
	advance(r.B, 1.5)
	return ok
end

-- the card frames drawn in the grid (named Card*, visible), wherever the binder keeps them under Grid
local function cardFrames(gui: ScreenGui): { GuiObject }
	local final = gui:FindFirstChild("Final") :: Instance
	local grid = final:FindFirstChild("Grid", true)
	local out: { GuiObject } = {}
	if grid == nil then
		return out
	end
	for _, d in grid:GetDescendants() do
		if d:IsA("GuiObject") and string.match(d.Name, "^Card") ~= nil and d:FindFirstChild("Plate") ~= nil then
			local node: Instance? = d
			local visible = true
			while node ~= nil and node ~= final do
				if node:IsA("GuiObject") and not (node :: GuiObject).Visible then
					visible = false
					break
				end
				node = node.Parent
			end
			if visible then
				table.insert(out, d)
			end
		end
	end
	return out
end

local function width(o: GuiObject): number
	return if o.Size.X.Scale ~= 0 then o.Size.X.Scale else o.Size.X.Offset
end

return function(t: TestKit.Context)
	t.afterEach(function()
		for _, b in binders do
			pcall(function()
				b:Destroy()
			end)
		end
		table.clear(binders)
		for _, f in folders do
			f:Destroy()
		end
		table.clear(folders)
		MinimalStyle:SetAttribute("LobbyStyle", nil)
	end)

	t.describe("the dispatcher's Final route", function()
		t.it("isFinal: the gui attribute Design == 'Final' and a Final frame, nothing else", function()
			t.expect(Dispatcher.FinalFrame).toBe("Final")
			t.expect(Dispatcher.FinalDesign).toBe("Final")
			t.expect(Dispatcher.isFinal(newGui({ Final = "Empty", Design = "Final" }))).toBe(true)
			t.expect(Dispatcher.isFinal(newGui({ Final = "Empty" }))).toBe(false)
			t.expect(Dispatcher.isFinal(newGui({ Final = "Empty", Design = "Minimal" }))).toBe(false)
			t.expect(Dispatcher.isFinal(newGui({ Design = "Final" }))).toBe(false)
		end)
		if templateMinimal() == nil then
			t.skip("the minimal Weapons template is missing (the rollback route)", function() end)
		else
			t.it("Design = 'Minimal' is the rollback: the minimal binder binds and the Final frame stays hidden", function()
				local gui = newGui({ Final = "Empty", Design = "Minimal", RealMinimal = true })
				local b = Dispatcher.new(gui, ctxOf(), {})
				table.insert(binders, b)
				t.expect(b.Design).toBe("Minimal")
				t.expect(((gui :: any).Final :: GuiObject).Visible).toBe(false)
				t.expect(((gui :: any).Minimal :: GuiObject).Visible).toBe(true)
			end)
			t.it("a Final frame the binder can't bind falls back to the minimal route, Final hidden (one warning)", function()
				local gui = newGui({ Final = "Empty", Design = "Final", RealMinimal = true })
				local b = Dispatcher.new(gui, ctxOf(), {})
				table.insert(binders, b)
				t.expect(b.Design).toBe("Minimal")
				t.expect(((gui :: any).Final :: GuiObject).Visible).toBe(false)
			end)
		end
	end)

	if templateFinal() == nil then
		t.skip("the Final template is not built yet (wf-import: StarterGui.UI.Drafts.WeaponsScreen_Import.Final)", function() end)
		return
	end

	t.describe("the template (CONTRACT)", function()
		t.it("every GuiObject is anchored 0.5, 0.5 (the importer's rule)", function()
			local off = {}
			for _, d in (templateFinal() :: Instance):GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(off, d:GetFullName())
				end
			end
			t.expect(off).toEqual({})
		end)
		t.it("has the contract's parts (the binder, layout and specs code against these names)", function()
			local final = templateFinal() :: Instance
			local missing = {}
			local paths = {
				"Background", "Board", "Board.Title", "Board.Tabs", "Board.Grid", "Board.ItemName", "Board.Kills", "Board.Kills.Count",
				"Board.Stage", "Board.TestBtn", "Board.TestBtn.Splat", "Board.TestBtn.Label", "Board.Side", "Board.Side.SkinsBtn",
				"Board.Side.PassivesBtn", "Board.Side.BuyBtn", "Board.Side.Message", "Board.Stats", "Board.Stats.PanelLeft",
				"Board.Stats.PanelRight", "Board.Coins", "Board.Coins.Amount", "Board.Gems", "Board.Gems.Amount", "Board.BackBtn",
				"Board.BackBtn.Label",
			}
			for _, tab in { "PrimaryTab", "SecondaryTab", "UtilityTab", "AbilityTab" } do
				table.insert(paths, "Board.Tabs." .. tab)
				table.insert(paths, "Board.Tabs." .. tab .. ".Label")
			end
			for i = 1, 4 do
				for _, part in { "", ".Plate", ".Face", ".Shade", ".Render", ".Tag", ".Tag.Label" } do
					table.insert(paths, "Board.Grid.Card" .. i .. part)
				end
			end
			for _, p in { "Board.Grid.Card1.Edge", "Board.Grid.Card1.NameTag", "Board.Grid.Card1.NameTag.Label", "Board.Grid.Card3.Lock", "Board.Grid.Card4.Lock" } do
				table.insert(paths, p)
			end
			for i = 1, 6 do
				for _, part in { "", ".Ribbon", ".Label", ".Value" } do
					table.insert(paths, "Board.Stats.Stat" .. i .. part)
				end
			end
			for _, path in paths do
				local node: Instance? = final
				for _, part in string.split(path, ".") do
					node = if node ~= nil then node:FindFirstChild(part) else nil
				end
				if node == nil then
					table.insert(missing, path)
				end
			end
			t.expect(missing).toEqual({})
		end)
		t.it("BUY, the coins line and TEST's splat are hidden at rest (D12, D13)", function()
			local board = (templateFinal() :: any).Board
			t.expect(board.Side.BuyBtn.Visible).toBe(false)
			t.expect(board.Side.Message.Visible).toBe(false)
			t.expect(board.TestBtn.Splat.Visible).toBe(false)
		end)
		t.it("no button is named or labelled Equip (the user's rule, 2026-10-29)", function()
			for _, d in (templateFinal() :: Instance):GetDescendants() do
				t.expect(string.find(string.lower(d.Name), "equip", 1, true)).toBeNil()
				if d:IsA("TextLabel") or d:IsA("TextButton") then
					t.expect(string.find(string.lower((d :: any).Text), "equip", 1, true)).toBeNil()
				end
			end
		end)
	end)

	if binderScript() == nil then
		t.skip("LobbyController.Screens.WeaponsScreenFinal is not built yet (wf-screen)", function() end)
		return
	end
	local Final = require(binderScript() :: ModuleScript) :: any
	local M = require(LobbyController.WeaponsFinalModel) :: any

	t.describe("binding", function()
		t.it("refs finds every role the API lists", function()
			local r = Final.refs((templateFinal() :: Instance):Clone())
			for _, key in { "Final", "Background", "Board", "Title", "Tabs", "Grid", "ItemName", "Kills", "KillsCount", "Stage", "Test",
				"TestLabel", "Side", "Skins", "SkinsLabel", "Passives", "PassivesLabel", "Buy", "BuyLabel", "Message", "Stats",
				"PanelLeft", "PanelRight", "Back", "BackLabel" } do
				t.expect(r[key]).never.toBeNil()
			end
			for i = 1, 4 do
				t.expect(r.Tab[i].Button).never.toBeNil()
				t.expect(r.Tab[i].Label).never.toBeNil()
				t.expect(r.Cards[i]).never.toBeNil()
			end
			for i = 1, 6 do
				for _, part in { "Frame", "Ribbon", "Label", "Value" } do
					t.expect(r.Stat[i][part]).never.toBeNil()
				end
			end
			t.expect(r.Coins.Amount).never.toBeNil()
			t.expect(r.Gems.Amount).never.toBeNil()
		end)
		t.it("the dispatcher binds it: Design Final, Minimal and Screen hidden, Final shown", function()
			local r = rig()
			t.expect(r.B.Design).toBe("Final")
			t.expect(Final.Design).toBe("Final")
			t.expect(((r.Gui :: any).Final :: GuiObject).Visible).toBe(true)
			t.expect(((r.Gui :: any).Minimal :: GuiObject).Visible).toBe(false)
			t.expect(((r.Gui :: any).Screen :: GuiObject).Visible).toBe(false)
			t.expect(r.B:Inspect().Design).toBe("Final")
		end)
	end)

	t.describe("opening (M1)", function()
		t.it("opens on PRIMARY with your loadout's Ink AK, CUSTOMIZATION, its name, kills and stats", function()
			local r = rig()
			advance(r.B, 3) -- the ink's drops run at a quarter speed: let them land before asking Busy
			local s = r.B:Inspect()
			t.expect(s.Tab).toBe("Primary")
			t.expect(s.View).toBe("Guns")
			t.expect(s.Item).toBe("InkAK")
			t.expect(s.Title).toBe("CUSTOMIZATION")
			t.expect(s.Name).toBe("INK AK")
			t.expect(s.Kills).toBe("38")
			t.expect(s.Open).toBe(true)
			t.expect(s.Busy).toBe(false)
			local want = M.stats("InkAK", r.Data, r.Ctx)
			t.expect(#s.Stats).toBe(6)
			for i = 1, 6 do
				t.expect(s.Stats[i].Label).toBe(want[i].Label)
				t.expect(s.Stats[i].Value).toBe(want[i].Value)
			end
		end)
		t.it("the PRIMARY cards: owned first, then by price, in their rarity colours, with Lvl tags and locks", function()
			local r = rig()
			local s = r.B:Inspect()
			t.expect(ids(s.Cards)).toEqual({ "InkAK", "InkShotgun", "InkBurstRifle", "InkSniper" })
			for _, c in s.Cards do
				local pair = HEX[c.Rarity]
				t.expect(pair).never.toBeNil()
				t.expect(hex(c.Plate)).toBe(pair[1])
				t.expect(hex(c.Face)).toBe(pair[2])
			end
			t.expect(card(s, "InkAK").Lvl).toBe("Lvl: 8")
			t.expect(card(s, "InkShotgun").Lvl).toBe("Lvl: 1")
			t.expect(card(s, "InkAK").Locked).toBe(false)
			t.expect(card(s, "InkShotgun").Locked).toBe(false)
			t.expect(card(s, "InkBurstRifle").Locked).toBe(true)
			t.expect(card(s, "InkBurstRifle").Price).toBe("1,500")
			t.expect(card(s, "InkSniper").Locked).toBe(true)
			t.expect(card(s, "InkSniper").Price).toBe("3,000")
		end)
		t.it("the drawn cards wear those colours (each Plate tinted by ImageColor3)", function()
			local r = rig()
			local got = {}
			for _, f in cardFrames(r.Gui) do
				table.insert(got, hex(((f :: any).Plate :: ImageLabel).ImageColor3))
			end
			table.sort(got)
			local want = { HEX.Common[1], HEX.Rare[1], HEX.Uncommon[1], HEX.Epic[1] }
			table.sort(want)
			t.expect(got).toEqual(want)
		end)
		t.it("the coins, and gems 0 (the game has none)", function()
			local r = rig()
			r.B:SetCurrency(3620, nil)
			advance(r.B, 5)
			local s = r.B:Inspect()
			t.expect(s.Coins).toBe("3,620")
			t.expect(s.Gems).toBe("0")
		end)
	end)

	t.describe("tabs (M2)", function()
		t.it("CycleTab walks PRIMARY -> SECONDARY -> UTILITY -> ABILITY and wraps both ways", function()
			local r = rig()
			local seen = {}
			for _ = 1, 4 do
				r.B:CycleTab(1)
				advance(r.B, 5)
				table.insert(seen, r.B:Inspect().Tab)
			end
			t.expect(seen).toEqual({ "Secondary", "Utility", "Ability", "Primary" })
			r.B:CycleTab(-1)
			advance(r.B, 5)
			t.expect(r.B:Inspect().Tab).toBe("Ability")
		end)
		t.it("each tab shows its own items in order and its first card takes the Selected look", function()
			local r = rig()
			local want = {
				Secondary = { "InkPistol" },
				Utility = { "InkGrenade", "InkRPG" },
				Ability = { "TidalSlam", "InkTempest", "Soon1", "Soon2" },
				Primary = { "InkAK", "InkShotgun", "InkBurstRifle", "InkSniper" },
			}
			for _, tab in { "Secondary", "Utility", "Ability", "Primary" } do
				t.expect(press(r, tab)).toBe(true)
				local s = r.B:Inspect()
				t.expect(s.Tab).toBe(tab)
				t.expect(ids(s.Cards)).toEqual(want[tab])
				t.expect(selectedIds(s)).toEqual({ want[tab][1] })
				t.expect(s.Item).toBe(want[tab][1])
			end
		end)
		t.it("UTILITY: the Ink RPG is Legendary and locked at 3,500; ABILITY: the SOON cards are dark", function()
			local r = rig()
			press(r, "Utility")
			local rpg = card(r.B:Inspect(), "InkRPG")
			t.expect(rpg.Rarity).toBe("Legendary")
			t.expect(hex(rpg.Plate)).toBe(HEX.Legendary[1])
			t.expect(rpg.Locked).toBe(true)
			t.expect(rpg.Price).toBe("3,500")
			press(r, "Ability")
			local s = r.B:Inspect()
			for _, id in { "Soon1", "Soon2" } do
				local c = card(s, id)
				t.expect(c.Soon).toBe(true)
				t.expect(c.Lvl).toBe("SOON")
				t.expect(hex(c.Plate)).toBe(HEX.Soon[1])
				t.expect(hex(c.Face)).toBe(HEX.Soon[2])
			end
			t.expect(hex(card(s, "TidalSlam").Plate)).toBe(HEX.Rare[1])
			t.expect(hex(card(s, "InkTempest").Plate)).toBe(HEX.Epic[1])
		end)
		t.it("SECONDARY: the Ink Pistol at Lvl 33 (163 kills)", function()
			local r = rig()
			press(r, "Secondary")
			t.expect(card(r.B:Inspect(), "InkPistol").Lvl).toBe("Lvl: 33")
		end)
	end)

	t.describe("select (M5)", function()
		t.it("a pick moves the Selected look: one selected card, the name, kills and stats follow", function()
			local r = rig()
			t.expect(selectedIds(r.B:Inspect())).toEqual({ "InkAK" })
			t.expect(pick(r, "InkShotgun")).toBe(true)
			local s = r.B:Inspect()
			t.expect(s.Item).toBe("InkShotgun")
			t.expect(selectedIds(s)).toEqual({ "InkShotgun" })
			t.expect(s.Name).toBe("INK SHOTGUN")
			t.expect(s.Kills).toBe("0")
			local want = M.stats("InkShotgun", r.Data, r.Ctx)
			for i = 1, 6 do
				t.expect(s.Stats[i].Value).toBe(want[i].Value)
			end
			t.expect(select(2, r.B:GetSelection()) == nil or select(2, r.B:GetSelection()) == "Default").toBe(true)
			t.expect((r.B:GetSelection())).toBe("InkShotgun")
		end)
		t.it("the drawn Selected look (the plate grown to 200 x 217, others 175 x 198) moves with the pick", function()
			local r = rig()
			-- every card frame keeps the slot's size; the Selected look grows the parts inside it (Plate, Face, Edge ...)
			-- from the rest box to the Selected box, so the plates are compared (their frames share one parent)
			local function plateWidth(f: GuiObject): number
				local plate = f:FindFirstChild("Plate") :: GuiObject
				return width(plate) * width(f)
			end
			local function grown(): { GuiObject }
				local frames = cardFrames(r.Gui)
				local smallest = math.huge
				for _, f in frames do
					smallest = math.min(smallest, plateWidth(f))
				end
				local out = {}
				for _, f in frames do
					if plateWidth(f) > smallest * 1.1 then
						table.insert(out, f)
					end
				end
				return out
			end
			local before = grown()
			t.expect(#before).toBe(1)
			pick(r, "InkSniper")
			local after = grown()
			t.expect(#after).toBe(1)
			t.expect(after[1] ~= before[1]).toBe(true)
		end)
		t.it("Select(id) from the controller opens that item's tab", function()
			local r = rig()
			r.B:Select("InkRPG")
			advance(r.B, 5)
			local s = r.B:Inspect()
			t.expect(s.Tab).toBe("Utility")
			t.expect(s.Item).toBe("InkRPG")
		end)
		t.it("a SOON card says they're on their way (D28)", function()
			local r = rig()
			press(r, "Ability")
			r.B:_pick("Soon1")
			advance(r.B, 0.3)
			t.expect(r.B:Inspect().Toast).toBe(M.toast("Soon"))
		end)
	end)

	t.describe("side buttons (M6, D12)", function()
		t.it("an owned gun with skins and passives: SKINS + PASSIVES, no BUY", function()
			local r = rig()
			local s = r.B:Inspect()
			t.expect(s.Side).toEqual({ Buy = false, Skins = true, Passives = true })
			t.expect(s.SkinsLabel).toBe("SKINS")
			t.expect(r.B:_press("Buy")).toBe(false)
		end)
		t.it("a locked gun: BUY with its price only; SKINS / PASSIVES can't be pressed", function()
			local r = rig()
			pick(r, "InkBurstRifle")
			local s = r.B:Inspect()
			t.expect(s.Side).toEqual({ Buy = true, Skins = false, Passives = false })
			t.expect(s.BuyText).toBe("1,500")
			t.expect(r.B:_press("Skins")).toBe(false)
			t.expect(r.B:_press("Passives")).toBe(false)
		end)
		t.it("the grenade (no skins): no SKINS, no BUY; abilities and SOON: none", function()
			local r = rig()
			press(r, "Utility")
			local grenade = r.B:Inspect().Side
			t.expect(grenade.Skins).toBe(false)
			t.expect(grenade.Buy).toBe(false)
			press(r, "Ability")
			t.expect(r.B:Inspect().Side).toEqual({ Buy = false, Skins = false, Passives = false })
			pick(r, "InkTempest")
			t.expect(r.B:Inspect().Side).toEqual({ Buy = false, Skins = false, Passives = false })
		end)
	end)

	t.describe("BUY (M7, D8)", function()
		t.it("one press buys: exactly one purchase goes out, with the item and its price", function()
			local r = rig()
			pick(r, "InkBurstRifle")
			t.expect(r.B:_press("Buy")).toBe(true)
			advance(r.B, 0.2)
			t.expect(#r.Sent).toBe(1)
			t.expect(r.Sent[1].ItemId).toBe("InkBurstRifle")
			t.expect(r.Sent[1].Price).toBe(M.price("InkBurstRifle", r.Ctx))
			r.B:_press("Buy") -- a second press while it is on its way sends nothing more
			advance(r.B, 0.2)
			t.expect(#r.Sent).toBe(1)
		end)
		t.it("short of coins: nothing is sent, 'Not enough coins' shows under BUY", function()
			local r = rig()
			pick(r, "InkSniper")
			t.expect(r.B:Inspect().Side.Buy).toBe(true)
			t.expect(r.B:_press("Buy")).toBe(true)
			advance(r.B, 0.2)
			t.expect(#callsOf(r, "Buy")).toBe(0)
			t.expect(#r.Sent).toBe(0)
			t.expect(r.B:Inspect().Message).toBe("Not enough coins")
		end)
		t.it("the bought gun unlocks: no lock, SKINS + PASSIVES instead of BUY, the plan's toast", function()
			local r = rig()
			pick(r, "InkBurstRifle")
			r.B:_press("Buy")
			r.Data.Owned.InkBurstRifle = { Default = true }
			r.B:Refresh(r.View)
			r.B:Notice("Ink Burst Rifle unlocked! Get 10 kills with it for its first passive", "Good")
			advance(r.B, 0.5)
			local s = r.B:Inspect()
			t.expect(card(s, "InkBurstRifle").Locked).toBe(false)
			t.expect(s.Side.Buy).toBe(false)
			t.expect(s.Side.Passives).toBe(true)
			t.expect(s.Toast).toBe("INK BURST RIFLE IS YOURS · pick it in your loadout when you join a match")
		end)
	end)

	t.describe("TEST (M11, D13, D17)", function()
		t.it("TEST hands the item to actions.Preview, locked guns too", function()
			local r = rig()
			pick(r, "InkBurstRifle")
			t.expect(r.B:_press("Test")).toBe(true)
			advance(r.B, 5)
			local c = callsOf(r, "Preview")
			t.expect(#c).toBe(1)
			t.expect(c[1][2]).toBe("InkBurstRifle")
			t.expect(c[1][3] == nil or c[1][3] == "Default").toBe(true)
		end)
		t.it("the grenade and the abilities can be tested too", function()
			local r = rig()
			press(r, "Utility")
			r.B:_press("Test")
			advance(r.B, 5)
			press(r, "Ability")
			r.B:_press("Test")
			advance(r.B, 5)
			local c = callsOf(r, "Preview")
			t.expect(ids(c, 2 :: any)).toEqual({ "InkGrenade", "TidalSlam" })
		end)
		t.it("TEST's splat shows only while TEST is selected (hover / focus), none at rest", function()
			local r = rig()
			t.expect(r.B:Inspect().TestSplat).toBe(false)
			r.B:_hover("Test", true)
			advance(r.B, 0.4)
			t.expect(r.B:Inspect().TestSplat).toBe(true)
			r.B:_hover("Test", false)
			advance(r.B, 5)
			t.expect(r.B:Inspect().TestSplat).toBe(false)
		end)
	end)

	t.describe("SKINS (M9, D9)", function()
		t.it("SKINS shows the gun's looks in the grid: the title rolls, ALL GUNS, the worn one selected", function()
			local r = rig()
			t.expect(press(r, "Skins")).toBe(true)
			local s = r.B:Inspect()
			t.expect(s.View).toBe("Skins")
			t.expect(s.Title).toBe("INK AK SKINS")
			t.expect(s.SkinsLabel).toBe("ALL GUNS")
			t.expect(s.Side).toEqual({ Buy = false, Skins = true, Passives = false })
			local want = M.skins("InkAK", r.Data, r.Ctx)
			t.expect(ids(s.Cards)).toEqual(ids(want, "SkinId"))
			t.expect(#s.Cards).toBe(14)
			t.expect(selectedIds(s)).toEqual({ "Default" })
			for i, c in s.Cards do
				t.expect(c.Stars).toBe(want[i].Stars)
			end
		end)
		t.it("a press on a skin you own wears it (per gun, RequestWearSkin) and never equips", function()
			local r = rig()
			press(r, "Skins")
			t.expect(pick(r, "InkAK_RicePaper")).toBe(true)
			local wear = callsOf(r, "WearSkin")
			t.expect(#wear).toBe(1)
			t.expect(wear[1][2]).toBe("InkAK")
			t.expect(wear[1][3]).toBe("InkAK_RicePaper")
			t.expect(#callsOf(r, "Equip")).toBe(0)
			local s = r.B:Inspect()
			t.expect(s.Skin).toBe("InkAK_RicePaper")
		end)
		t.it("a locked skin shows on the gun with where it comes from, and is not worn", function()
			local r = rig()
			press(r, "Skins")
			t.expect(pick(r, "InkAK_KoiPond")).toBe(true)
			t.expect(#callsOf(r, "WearSkin")).toBe(0)
			local s = r.B:Inspect()
			t.expect(s.Skin).toBe("InkAK_KoiPond")
			t.expect(card(s, "InkAK_KoiPond").Price).toBe("KOI CRATE")
		end)
		t.it("TEST in SKINS tries the skin you're looking at", function()
			local r = rig()
			press(r, "Skins")
			pick(r, "InkAK_KoiPond")
			r.B:_press("Test")
			advance(r.B, 5)
			local c = callsOf(r, "Preview")
			t.expect(#c).toBe(1)
			t.expect(c[1][2]).toBe("InkAK")
			t.expect(c[1][3]).toBe("InkAK_KoiPond")
		end)
		t.it("ALL GUNS goes back to the guns; a press on the selected owned gun opens SKINS", function()
			local r = rig()
			press(r, "Skins")
			press(r, "Skins")
			local s = r.B:Inspect()
			t.expect(s.View).toBe("Guns")
			t.expect(s.Title).toBe("CUSTOMIZATION")
			t.expect(s.Item).toBe("InkAK")
			pick(r, "InkAK")
			t.expect(r.B:Inspect().View).toBe("Skins")
		end)
	end)

	t.describe("PASSIVES (M8, D10)", function()
		t.it("the pop-up: 3 passives, the unlocked ones toggle, never more than 2 on", function()
			local r = rig()
			press(r, "Secondary")
			t.expect(press(r, "Passives")).toBe(true)
			local s = r.B:Inspect()
			t.expect(s.PassivesOpen).toBe(true)
			t.expect(#s.Passives).toBe(3)
			for _, p in s.Passives do
				t.expect(p.Unlocked).toBe(true)
			end
			press(r, "Passive1")
			press(r, "Passive2")
			press(r, "Passive3")
			local sets = callsOf(r, "SetPassives")
			t.expect(#sets >= 2).toBe(true)
			for _, c in sets do
				t.expect(c[2]).toBe("InkPistol")
				t.expect(#c[3] <= 2).toBe(true)
			end
			local on = 0
			for _, p in r.B:Inspect().Passives do
				if p.On then
					on += 1
				end
			end
			t.expect(on).toBe(2)
		end)
		t.it("a locked passive says when it unlocks and changes nothing", function()
			local r = rig()
			press(r, "Passives")
			r.B:_press("Passive2") -- the Ink AK's tier II needs 50 kills (it has 38)
			advance(r.B, 0.3)
			t.expect(#callsOf(r, "SetPassives")).toBe(0)
			t.expect(string.find(r.B:Inspect().Toast, "50", 1, true)).never.toBeNil()
		end)
		t.it("turning one off sends the list without it", function()
			local r = rig()
			press(r, "Passives")
			press(r, "Passive1") -- Quick Mag is on: off
			local sets = callsOf(r, "SetPassives")
			t.expect(#sets).toBe(1)
			t.expect(table.find(sets[1][3], "QuickMag")).toBeNil()
		end)
	end)

	t.describe("Back (HandleBack: PASSIVES -> SKINS -> the M12 close)", function()
		-- CONTRACT (lead, 2026-11-04): at the guns view HandleBack returns true, plays the M12 fold and calls actions.Back
		-- exactly once when the cards have folded; once closed it returns false (no second Back); if nothing hides the
		-- screen within 0.6 s it comes back as it was. LobbyController's actions.Back dispatches Back directly (no loop).
		local function stepUntil(r: Rig, done: () -> boolean, limit: number): boolean
			local elapsed = 0
			while not done() and elapsed < limit do
				r.B:Step(1 / 30)
				elapsed += 1 / 30
			end
			return done()
		end
		local function closesOnce(r: Rig)
			t.expect(r.B:HandleBack()).toBe(true) -- the fold starts
			t.expect(#callsOf(r, "Back")).toBe(0) -- not before the cards have folded
			t.expect(r.B:HandleBack()).toBe(true) -- B again during the fold: nothing more
			t.expect(stepUntil(r, function(): boolean
				return #callsOf(r, "Back") >= 1
			end, 2)).toBe(true)
			t.expect(r.B:HandleBack()).toBe(false) -- closed: the controller's turn, no second Back
			advance(r.B, 0.1)
			t.expect(#callsOf(r, "Back")).toBe(1)
			advance(r.B, 1) -- nothing hid the screen: it comes back as it was
			local s = r.B:Inspect()
			t.expect(s.State).toBe("Shown")
			t.expect(s.Open).toBe(true)
			t.expect(#callsOf(r, "Back")).toBe(1)
		end
		t.it("at the guns view: true, the M12 fold, one Back when folded, then false; back as it was if nothing hides it", function()
			closesOnce(rig())
		end)
		t.it("PASSIVES open: Back closes it first (no Back), then the close", function()
			local r = rig()
			press(r, "Passives")
			t.expect(r.B:HandleBack()).toBe(true)
			advance(r.B, 1.5)
			t.expect(r.B:Inspect().PassivesOpen).toBe(false)
			t.expect(#callsOf(r, "Back")).toBe(0)
			closesOnce(r)
		end)
		t.it("SKINS: Back goes to the guns first (no Back), then the close", function()
			local r = rig()
			press(r, "Skins")
			t.expect(r.B:HandleBack()).toBe(true)
			advance(r.B, 1.5)
			t.expect(r.B:Inspect().View).toBe("Guns")
			t.expect(#callsOf(r, "Back")).toBe(0)
			closesOnce(r)
		end)
		t.it("the BACK button: the same fold and exactly one Back", function()
			local r = rig()
			t.expect(r.B:_press("Back")).toBe(true)
			t.expect(#callsOf(r, "Back")).toBe(0)
			advance(r.B, 2)
			t.expect(#callsOf(r, "Back")).toBe(1)
		end)
	end)

	t.describe("the + buttons (Shop D11)", function()
		t.it("coins + and gems + say Soon! (a bubble that goes again) and buy nothing", function()
			local r = rig()
			local final = (r.Gui :: any).Final :: Instance
			local function soonShown(): boolean
				for _, d in final:GetDescendants() do
					if d:IsA("TextLabel") and d.Text == "Soon!" and d.TextTransparency < 0.99 then
						local node: Instance? = d
						local visible = true
						while node ~= nil and node ~= r.Gui do
							if node:IsA("GuiObject") and not (node :: GuiObject).Visible then
								visible = false
								break
							end
							node = node.Parent
						end
						if visible then
							return true
						end
					end
				end
				return false
			end
			t.expect(soonShown()).toBe(false)
			t.expect(r.B:_press("CoinsPlus")).toBe(true)
			advance(r.B, 0.3)
			t.expect(soonShown()).toBe(true)
			advance(r.B, 5)
			t.expect(soonShown()).toBe(false)
			t.expect(r.B:_press("GemsPlus")).toBe(true)
			advance(r.B, 0.3)
			t.expect(soonShown()).toBe(true)
			t.expect(#callsOf(r, "Buy")).toBe(0)
		end)
	end)

	t.describe("calm + lifecycle", function()
		t.it("nothing moves once the motion is done (no idle loops)", function()
			local r = rig()
			advance(r.B, 5)
			local root = (r.Gui :: any).Final :: Instance
			local snap: { [GuiObject]: { any } } = {}
			for _, d in root:GetDescendants() do
				if d:IsA("GuiObject") then
					snap[d] = { d.Position, d.Size, d.Rotation, d.Visible, d.BackgroundTransparency }
				end
			end
			for _ = 1, 60 do
				advance(r.B, 1 / 30)
			end
			local moved = {}
			for d, s in snap do
				if d.Parent ~= nil and (d.Position ~= s[1] or d.Size ~= s[2] or d.Rotation ~= s[3] or d.Visible ~= s[4] or d.BackgroundTransparency ~= s[5]) then
					table.insert(moved, d:GetFullName())
				end
			end
			t.expect(moved).toEqual({})
		end)
		t.it("Destroy is idempotent and shows Minimal and Screen again", function()
			local r = rig()
			r.B:Destroy()
			r.B:Destroy()
			t.expect(((r.Gui :: any).Minimal :: GuiObject).Visible).toBe(true)
			t.expect(((r.Gui :: any).Screen :: GuiObject).Visible).toBe(true)
		end)
	end)
end

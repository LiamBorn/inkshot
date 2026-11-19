--!strict
-- Lobby/WeaponsScreenMin (Lobby Minimal build, lm-weapons, 2026-10-30; reference/lobby_minimal/screens/weapons/NOTES.md
-- W1-W21, record reference/lobby_minimal/build/weapons/CHANGES.md): the minimal Weapons binder on a non-Archivable
-- copy of the real template (StarterGui.UI.WeaponsScreen.Minimal after the swap, else the draft
-- StarterGui.UI.Drafts.LobbyMinimal.WeaponsScreen.Minimal; skipped when neither exists). Edit mode: the binder's clock
-- only moves with Step(dt). The user's rule (2026-10-29): no Equip button anywhere.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyController = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local Dispatcher = require(LobbyController.Screens.WeaponsScreen) :: any
local Min = require(LobbyController.Screens.WeaponsScreenMin) :: any
local Model = require(LobbyController.WeaponsMinModel) :: any
local WeaponStats = require(LobbyController.WeaponStats) :: any
local Config = ReplicatedStorage.Shared.Config
local ItemCatalog = require(Config.ItemCatalog) :: any
local MinimalStyle = Config.MinimalStyle

local function templateMinimal(): Instance?
	local ui = StarterGui:FindFirstChild("UI")
	local live = ui and ui:FindFirstChild("WeaponsScreen")
	if live and live:FindFirstChild("Minimal") then
		return live.Minimal
	end
	local drafts = ui and ui:FindFirstChild("Drafts")
	-- (2026-11-17, Weapon Loadout build; reference/weapon_loadout_plan/build/CHANGES.md) the FinalWeapons screen is parked as
	-- Drafts.WeaponsScreen_FinalV3 (the rollback) since UI.WeaponsScreen became the Weapon Loadout frame
	local parked = drafts and drafts:FindFirstChild("WeaponsScreen_FinalV3")
	if parked and parked:FindFirstChild("Minimal") then
		return parked:FindFirstChild("Minimal")
	end
	local lm = drafts and drafts:FindFirstChild("LobbyMinimal")
	local folder = lm and lm:FindFirstChild("WeaponsScreen")
	return folder and folder:FindFirstChild("Minimal")
end

local function ctxOf(): any
	local player = require(Config.PlayerConfig) :: any
	return {
		Catalog = ItemCatalog.Items, Skins = ItemCatalog.Skins, Weapons = (require(Config.WeaponConfig) :: any).Weapons,
		Stats = { Weapons = (require(Config.WeaponConfig) :: any).Weapons, Subs = (require(Config.SubWeaponConfig) :: any).Subs,
			HeadMultiplier = 1.75, MaxInk = if type(player.Ink) == "table" then player.Ink.Max else 100 },
		WeaponStats = WeaponStats, Passives = require(Config.PassiveConfig), Rarity = require(Config.Rarity),
		Crates = (require(Config.CrateConfig) :: any).ById, Bundles = (require(Config.BundleCatalog) :: any).Bundles,
		SpecialConfig = require(Config.SpecialConfig),
	}
end

local folders: { Instance } = {}
local binders: { any } = {}

-- a non-Archivable ScreenGui holding a copy of the minimal frame (+ an empty old Screen to hide)
local function newGui(withMinimal: boolean): ScreenGui
	local folder = Instance.new("Folder")
	folder.Name = "WeaponsScreenMinSpec"
	folder.Archivable = false
	table.insert(folders, folder)
	local gui = Instance.new("ScreenGui")
	gui.Name = "WeaponsScreen"
	gui.Parent = folder
	local old = Instance.new("Frame")
	old.Name = "Screen"
	old.Parent = gui
	if withMinimal then
		local src = templateMinimal() :: Instance
		local copy = src:Clone()
		copy.Parent = gui
	end
	return gui
end

local function rig(o: { [string]: any }?)
	local opts = o or {}
	local calls: { { any } } = {}
	local actions: { [string]: any } = {}
	for _, name in { "Equip", "Buy", "SetPassives", "MarkSeen", "Bundle", "Soon", "Preview", "Back" } do
		actions[name] = function(...)
			table.insert(calls, { name, ... })
		end
	end
	if opts.WearSkin then
		actions.WearSkin = function(...)
			table.insert(calls, { "WearSkin", ... })
		end
	end
	local loadout = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	local data = {
		Coins = opts.Coins or 2600,
		Owned = { InkAK = { Default = true, InkAK_RicePaper = true }, InkShotgun = { Default = true }, InkPistol = { Default = true }, InkGrenade = { Default = true } },
		Loadouts = { loadout }, Selected = 1, WeaponKills = { InkAK = 38, InkPistol = 163 }, Passives = { InkAK = { "QuickMag" } }, Seen = {},
	}
	local view = { Data = data, Loadout = loadout, Purchase = { Phase = "Idle" } }
	local gui = newGui(true)
	local b = Dispatcher.new(gui, ctxOf(), actions)
	table.insert(binders, b)
	b:Refresh(view)
	b:SetCurrency(data.Coins, 0)
	b:PlayIntro()
	for _ = 1, 20 do
		b:Step(1 / 30)
	end
	return b, calls, gui, view
end

local function step(b: any, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 30 + 0.5)) do
		b:Step(1 / 30)
	end
end

local function count(calls: { { any } }, name: string): number
	local n = 0
	for _, c in calls do
		if c[1] == name then
			n += 1
		end
	end
	return n
end

return function(t: TestKit.Context)
	if templateMinimal() == nil then
		t.skip("the minimal Weapons template is not in this place (Drafts.WeaponsScreen_FinalV3 was deleted 2026-11-18)", function() end)
		return
	end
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

	t.describe("the dispatcher (the LobbyStyle switch)", function()
		t.it("binds the minimal binder when the style is Minimal and the gui has its frame, and hides Screen", function()
			local b, _, gui = rig()
			t.expect(b.Design).toBe("Minimal")
			t.expect((gui :: any).Screen.Visible).toBe(false)
			t.expect((gui :: any).Minimal.Visible).toBe(true)
		end)
		t.it("LobbyStyle = Current or no Minimal frame: the old route, with the Minimal frame hidden", function()
			MinimalStyle:SetAttribute("LobbyStyle", "Current")
			t.expect(Dispatcher.isMinimal(newGui(true))).toBe(false)
			MinimalStyle:SetAttribute("LobbyStyle", nil)
			t.expect(Dispatcher.isMinimal(newGui(false))).toBe(false)
			t.expect(Dispatcher.isMinimal(newGui(true))).toBe(true)
		end)
	end)

	t.describe("the template", function()
		t.it("every GuiObject is anchored 0.5, 0.5 and nothing in it is runtime-marked", function()
			local src = templateMinimal() :: Instance
			for _, d in src:GetDescendants() do
				if d:IsA("GuiObject") then
					t.expect(d.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
				end
				t.expect(d:GetAttribute(Min.RuntimeAttribute)).toBeNil()
			end
		end)
		t.it("no button is named or labelled Equip (the user's rule, 2026-10-29)", function()
			local src = templateMinimal() :: Instance
			for _, d in src:GetDescendants() do
				t.expect(string.find(string.lower(d.Name), "equip", 1, true)).toBeNil()
				if d:IsA("TextLabel") or d:IsA("TextButton") then
					t.expect(string.find(string.lower((d :: any).Text), "equip", 1, true)).toBeNil()
				end
			end
		end)
		t.it("refs find every part (Min.refs) and the Layout runs for both modes", function()
			local gui = newGui(true)
			local r = Min.refs((gui :: any).Minimal)
			Min.Layout(r, "Phone")
			Min.Layout(r, "Desktop")
			t.expect(r.Stat[6]).never.toBeNil()
			t.expect(r.Passive[3]).never.toBeNil()
		end)
	end)

	t.describe("opening (W16)", function()
		t.it("opens on Primary with your loadout's gun, Stats, and says it's in your loadout", function()
			local b = rig()
			local s = b:Inspect()
			t.expect(s.Tab).toBe("Primary")
			t.expect(s.Item).toBe("InkAK")
			t.expect(s.View).toBe("Stats")
			t.expect(s.Chip).toBe("IN YOUR LOADOUT")
			t.expect(s.Statuses.InkAK).toBe("InLoadout")
			t.expect(s.Statuses.InkBurstRifle).toBe("Locked")
			t.expect(s.Count).toBe("4 WEAPONS · 2 OWNED")
		end)
	end)

	t.describe("compare + buy (W4, W6, W7)", function()
		t.it("a locked gun compares with your Ink AK and shows Preview · Soon · Buy", function()
			local b = rig()
			t.expect(b:_pick("InkBurstRifle")).toBe(true)
			step(b, 0.6)
			local s = b:Inspect()
			t.expect(s.Caption).toBe("Compared with your Ink AK (in your loadout)")
			t.expect(s.Stats[5].Delta).toBe("▲ 13")
			t.expect(#s.Buttons).toBe(3)
			t.expect(s.Buttons[3].Role).toBe("Buy")
		end)
		t.it("Buy sends the purchase; short of coins it shakes and sends nothing", function()
			local b, calls = rig()
			b:_pick("InkBurstRifle")
			t.expect(b:_press("Buy")).toBe(true)
			t.expect(count(calls, "Buy")).toBe(1)
			b:_pick("InkSniper")
			step(b, 0.3)
			t.expect(b:Inspect().Line).toBe("You need 400 more coins")
			t.expect(b:_press("Buy")).toBe(true)
			t.expect(count(calls, "Buy")).toBe(1)
			step(b, 0.1)
			t.expect(b:Inspect().Toast).toBe("Not enough coins · you need 400 more")
		end)
		t.it("Gem says coming soon; Preview sends the gun", function()
			local b, calls = rig()
			b:_pick("InkBurstRifle")
			b:_press("Gem")
			t.expect(b:Inspect().Toast).toBe("Gems - coming soon")
			b:_press("Preview")
			t.expect(count(calls, "Preview")).toBe(1)
		end)
	end)

	t.describe("skins (W3, W5)", function()
		t.it("with WearSkin: a press on an owned skin wears it per gun and never equips", function()
			local b, calls = rig({ WearSkin = true })
			b:_press("View2")
			step(b, 0.3)
			t.expect(b:_pick("InkAK_RicePaper")).toBe(true)
			t.expect(count(calls, "WearSkin")).toBe(1)
			t.expect(count(calls, "Equip")).toBe(0)
			t.expect(b:Inspect().Worn).toBe("InkAK_RicePaper")
		end)
		t.it("without WearSkin (W3 B): the loadout gun's skin goes through the loadout save, the gun never changes", function()
			local b, calls = rig()
			b:_press("View2")
			step(b, 0.3)
			b:_pick("InkAK_RicePaper")
			t.expect(count(calls, "Equip")).toBe(1)
			local c = calls[#calls]
			t.expect(c[2]).toBe("InkAK")
			t.expect(c[3]).toBe("InkAK_RicePaper")
			-- another gun: nothing is saved, it says to pick it at match join
			b:_pick("InkShotgun")
			step(b, 0.2)
			b:_press("View2")
			step(b, 0.3)
			b:_pick("Default")
			t.expect(count(calls, "Equip")).toBe(1)
		end)
		t.it("a locked skin shows on the gun and says where it comes from", function()
			local b = rig()
			b:_press("View2")
			step(b, 0.3)
			t.expect(b:_pick("InkAK_KoiPond")).toBe(true)
			local s = b:Inspect()
			t.expect(s.ShownSkin).toBe("InkAK_KoiPond")
			t.expect(string.find(s.Line, "Koi Crate", 1, true)).never.toBeNil()
		end)
	end)

	t.describe("passives (W12)", function()
		t.it("an unlocked one toggles through SetPassives; a locked one shakes and says when it unlocks", function()
			local b, calls = rig()
			b:_press("View3")
			step(b, 0.3)
			b:_press("Passive1")
			t.expect(count(calls, "SetPassives")).toBe(1)
			b:_press("Passive2")
			t.expect(count(calls, "SetPassives")).toBe(1)
			t.expect(b:Inspect().Toast).toBe("Steady Grip unlocks at 50 kills with this gun")
		end)
	end)

	t.describe("tabs, search, Back", function()
		t.it("CycleTab walks Primary → Secondary → Utility → Abilities and wraps", function()
			local b = rig()
			local seen = {}
			for _ = 1, 4 do
				b:CycleTab(1)
				step(b, 0.2)
				table.insert(seen, b:Inspect().Tab)
			end
			t.expect(seen).toEqual({ "Secondary", "Utility", "Ability", "Primary" })
		end)
		t.it("abilities have no view switch and no buttons", function()
			local b = rig()
			b:SetCategory("Abilities")
			step(b, 0.2)
			local s = b:Inspect()
			t.expect(s.Item).toBe("TidalSlam")
			t.expect(#s.Buttons).toBe(0)
		end)
		t.it("search finds other tabs; Back clears it first, then lets the controller close", function()
			local b = rig()
			b:_search("rpg")
			task.wait()
			step(b, 0.1)
			t.expect(b:Inspect().Rows).toEqual({ "InkRPG" })
			t.expect(b:HandleBack()).toBe(true)
			task.wait()
			t.expect(b:HandleBack()).toBe(false)
		end)
		t.it("the Back button asks the controller to close", function()
			local b, calls = rig()
			b:_press("Back")
			t.expect(count(calls, "Back")).toBe(1)
		end)
	end)

	t.describe("calm + lifecycle", function()
		t.it("nothing moves once the motion is done (no idle loops)", function()
			local b, _, gui = rig()
			step(b, 1.2)
			local root = (gui :: any).Minimal
			local function shown(d: Instance): boolean
				local node: Instance? = d
				while node ~= nil and node ~= root do
					if node:IsA("GuiObject") and not (node :: GuiObject).Visible then
						return false
					end
					node = node.Parent
				end
				return true
			end
			local snap = {}
			for _, d in root:GetDescendants() do
				if d:IsA("GuiObject") and shown(d) then
					snap[d] = { d.Position, d.Size, d.Rotation }
				end
			end
			step(b, 2)
			local moved = 0
			for d, s in snap do
				if d.Parent ~= nil and (d.Position ~= s[1] or d.Size ~= s[2] or d.Rotation ~= s[3]) then
					moved += 1
				end
			end
			t.expect(moved).toBe(0)
		end)
		t.it("Destroy removes every runtime part and is idempotent", function()
			local b, _, gui = rig()
			b:Destroy()
			b:Destroy()
			local left = 0
			for _, d in (gui :: any).Minimal:GetDescendants() do
				if d:GetAttribute(Min.RuntimeAttribute) == true then
					left += 1
				end
			end
			t.expect(left).toBe(0)
		end)
	end)
end

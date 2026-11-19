--!strict
--[[
	Lobby/WeaponsScreenV2 (2026-10-15, InkShot Loadout build; reference/loadout_inkshot/build/CHANGES.md, PLAN.md): the
	InkShot Loadout binder (LobbyController.Screens.WeaponsScreenV2, picked by the WeaponsScreen dispatcher when the
	ScreenGui's Version is "LoadoutV2") on a non-Archivable clone of the template (StarterGui.UI.WeaponsScreen once live,
	else Drafts.WeaponsScreen_V2), parked in a non-Archivable ServerStorage folder, with the ctx LobbyController builds
	(the real configs) and fake action recorders. The binder's clock only moves with Step(dt).
	Covers: the dispatcher, the template contract (anchors 0.5 / 0.5, the parts the binder needs, text outlines), the
	opening dropdown, Home (cards, abilities, SOON slots), each slot's list, the buttons by state (EQUIPPED / EQUIP /
	price / not enough coins / PREVIEW / SKINS / bundle skins), search across slots and abilities, Back order, the
	coins, a purchase landing, toasts, Destroy.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Config = ReplicatedStorage.Shared.Config
local ItemCatalog = require(Config.ItemCatalog)
local WeaponConfig = require(Config.WeaponConfig)
local SubWeaponConfig = require(Config.SubWeaponConfig)
local PlayerConfig = require(Config.PlayerConfig)

local Lobby = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local Dispatcher = require(Lobby.Screens.WeaponsScreen) :: any
local V2 = require(Lobby.Screens.WeaponsScreenV2) :: any
local LoadoutModel = require(Lobby.LoadoutModel) :: any
local WeaponsModel = require(Lobby.WeaponsModel) :: any
local WeaponStats = require(Lobby.WeaponStats)
local WeaponModels = require(Lobby.WeaponModels) :: any
local WeaponPreview = require(Lobby.WeaponPreview) :: any
local SpinMath = require(Lobby.SpinMath) :: any

local FOLDER = "WeaponsScreenV2Spec"
local ACTIONS = { "Equip", "Buy", "Preview", "Soon", "Back", "Bundle", "SetPassives", "MarkSeen", "SelectLoadout" }

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("WeaponsScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "LoadoutV2" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	-- (2026-11-17, Weapon Loadout build; reference/weapon_loadout_plan/build/CHANGES.md) the FinalWeapons screen is parked as
	-- Drafts.WeaponsScreen_FinalV3 (the rollback) since UI.WeaponsScreen became the Weapon Loadout frame
	local parked = if drafts ~= nil then drafts:FindFirstChild("WeaponsScreen_FinalV3") else nil
	if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == "LoadoutV2" then
		return parked
	end
	local draft = if drafts ~= nil then drafts:FindFirstChild("WeaponsScreen_V2") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function find(root: Instance, path: string): Instance?
	local current: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

-- a text the import's way: Frame{Shadow, Text}
local function textOf(root: Instance?): string
	if root == nil then
		return ""
	end
	local label = if root:IsA("TextLabel") then root else root:FindFirstChild("Text")
	return if label ~= nil and label:IsA("TextLabel") then label.Text else ""
end

local function head(): number
	local framework = (WeaponConfig :: any).Framework
	local zones = if type(framework) == "table" then framework.HitZones else nil
	local m = if type(zones) == "table" then zones.Multipliers else nil
	return if type(m) == "table" and type(m.Head) == "number" then m.Head else 1.75
end

-- the ctx LobbyController builds (binders[Keys.UiScreens.WeaponsScreen])
local function makeCtx(): any
	return {
		Catalog = ItemCatalog.Items,
		Skins = (ItemCatalog :: any).Skins,
		Weapons = WeaponConfig.Weapons,
		Stats = {
			Weapons = WeaponConfig.Weapons,
			Subs = (SubWeaponConfig :: any).Subs,
			HeadMultiplier = head(),
			MaxInk = if type((PlayerConfig :: any).Ink) == "table" then (PlayerConfig :: any).Ink.Max else nil,
		},
		WeaponStats = WeaponStats,
		Passives = require(Config.PassiveConfig),
		Rarity = require(Config.Rarity),
		Crates = (require(Config.CrateConfig) :: any).ById,
		Bundles = (require(Config.BundleCatalog) :: any).Bundles,
		SpecialConfig = require(Config.SpecialConfig),
	}
end

type Rig = { Binder: any, Gui: ScreenGui, Calls: { string }, Folder: Folder, Data: any, Loadout: any, View: () -> any, Ctx: any }

local function rig(coins: number?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Enabled = true
	-- (2026-10-29, Lobby Minimal) these specs test the InkShot Loadout (V2): the minimal frame (Lobby/WeaponsScreenMin.spec)
	-- is dropped from the clone so the dispatcher binds V2
	local minimal = gui:FindFirstChild("Minimal")
	if minimal ~= nil then
		minimal:Destroy()
	end
	-- (2026-11-04, FinalWeapons) and the Final frame (Lobby/WeaponsScreenFinal.spec), so the dispatcher still binds V2
	local final = gui:FindFirstChild("Final")
	if final ~= nil then
		final:Destroy()
	end
	local scaler = gui:FindFirstChild("Scaler")
	if scaler ~= nil then
		scaler:Destroy()
	end
	gui.Parent = folder
	local owned = {}
	for _, id in (ItemCatalog :: any).StarterItems do
		owned[id] = { Default = true }
	end
	local loadout = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	local data = {
		Coins = coins or 2500,
		Owned = owned,
		WeaponKills = { InkAK = 12 },
		Passives = {},
		Seen = {},
		Loadouts = { loadout, loadout, loadout, loadout },
		Selected = 1,
	}
	local calls: { string } = {}
	local actions = {}
	for _, name in ACTIONS do
		actions[name] = function(...)
			local parts = { name }
			for i = 1, select("#", ...) do
				local v = select(i, ...)
				if type(v) == "table" then
					table.insert(parts, string.format("{%s,%s}", tostring(v.ItemId), tostring(v.Price)))
				elseif typeof(v) == "Instance" then
					table.insert(parts, (v :: Instance).Name)
				else
					table.insert(parts, tostring(v))
				end
			end
			table.insert(calls, table.concat(parts, " "))
		end
	end
	local ctx = makeCtx()
	local function view(): any
		return { Data = data, Loadout = data.Loadouts[data.Selected], Purchase = { Phase = "Idle" } }
	end
	local binder = Dispatcher.new(gui, ctx, actions)
	binder:Refresh(view())
	binder:SetCurrency(data.Coins, nil)
	return { Binder = binder, Gui = gui, Calls = calls, Folder = folder, Data = data, Loadout = loadout, View = view, Ctx = ctx }
end

local function done(r: Rig)
	r.Binder:Destroy()
	r.Folder:Destroy()
end

local function steps(binder: any, seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		binder:Step(1 / 60)
	end
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function buttons(info: any): { string }
	local out = {}
	for _, b in info.Buttons do
		table.insert(out, string.format("%s %s %s%s", b.Role, b.Face, b.Text, if b.Enabled == false then " off" else ""))
	end
	return out
end

local function toastText(kind: string, info: any?): string
	local text = LoadoutModel.toast(kind, info)
	return text
end

-- what LobbyController passes to search: the TextBox's Text (its Changed signal is deferred: yield once)
local function search(r: Rig, text: string)
	local input = find(r.Gui, "Screen.Board.Select.SearchBar.Input") :: TextBox
	input.Text = text
	task.wait()
	steps(r.Binder, 0.5)
end

local PATHS = {
	"Screen.Board.Title", "Screen.Board.KillsPill.Count", "Screen.Board.Currency.CoinCounter", "Screen.Board.Currency.GemCounter",
	"Screen.Board.Currency.CoinAddBtn", "Screen.Board.Currency.GemAddBtn", "Screen.Board.WeaponCard.Picture.Face",
	"Screen.Board.WeaponCard.Picture.ItemName", "Screen.Board.WeaponCard.Picture.Icon", "Screen.Board.WeaponCard.Picture.Passives",
	"Screen.Board.Render", "Screen.Board.BigLock", "Screen.Board.Home.Cards.PrimaryCard", "Screen.Board.Home.Cards.SecondaryCard",
	"Screen.Board.Home.Cards.UtilityCard", "Screen.Board.Home.Abilities.Ability1", "Screen.Board.Home.Abilities.Ability2",
	"Screen.Board.Home.Abilities.Ability3", "Screen.Board.Select.Buttons.EquipBtn", "Screen.Board.Select.Buttons.GreyBtn",
	"Screen.Board.Select.Buttons.BuyBtn", "Screen.Board.Select.Buttons.PreviewBtn", "Screen.Board.Select.Buttons.SkinsBtn",
	"Screen.Board.Select.SearchBar.Input", "Screen.Board.Select.SearchBar.Placeholder", "Screen.Board.Select.SearchBar.Count",
	"Screen.Board.Select.SearchBar.Ring", "Screen.Board.Select.List.Scroll", "Screen.Board.Select.List.Empty",
	"Screen.Board.BackBtn", "Screen.Board.Version", "Screen.Board.Toasts", "Screen.Board.Templates.Tile",
	"Screen.Board.Templates.Toast", "Screen.Board.Templates.Passive",
}

-- a part's box in board px (1920 x 1080) through its chain of scale sizes (every anchor is 0.5, 0.5)
local function boardBox(gui: ScreenGui, path: string): { number }
	local board = find(gui, "Screen.Board") :: GuiObject
	local target = find(gui, "Screen.Board." .. path) :: GuiObject
	local chain = {}
	local cur: Instance = target
	while cur ~= board do
		table.insert(chain, 1, cur)
		cur = cur.Parent :: Instance
	end
	local cx, cy, cw, ch = 960, 540, 1920, 1080
	for _, g in chain do
		local o = g :: GuiObject
		cx, cy = cx - cw / 2 + o.Position.X.Scale * cw, cy - ch / 2 + o.Position.Y.Scale * ch
		cw, ch = o.Size.X.Scale * cw, o.Size.Y.Scale * ch
	end
	return { cx - cw / 2, cx + cw / 2, cy - ch / 2, cy + ch / 2 }
end

local function overlaps(a: { number }, b: { number }): boolean
	return a[1] < b[2] - 0.5 and b[1] < a[2] - 0.5 and a[3] < b[4] - 0.5 and b[3] < a[4] - 0.5
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("InkShot Loadout (the V2 template is not in this place)", function() end)
		return
	end
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("dispatcher", function()
		t.it("binds the InkShot Loadout with V2 and the parked temp frame with V1", function()
			local v2 = template() :: ScreenGui
			t.expect(Dispatcher.isV2(v2)).toBe(true)
			t.expect(Dispatcher.V2Version).toBe("LoadoutV2")
			local drafts = StarterGui.UI:FindFirstChild("Drafts")
			local parked = if drafts ~= nil then drafts:FindFirstChild("WeaponsScreen_Temp") else nil
			if parked == nil then
				local live = StarterGui.UI:FindFirstChild("WeaponsScreen")
				parked = if live ~= nil and live:GetAttribute("Version") ~= "LoadoutV2" then live else nil
			end
			if parked ~= nil then
				t.expect(Dispatcher.isV2(parked :: ScreenGui)).toBe(false)
			end
			local r = rig()
			t.expect(r.Binder:Inspect().Design).toBe("V2")
			t.expect(V2.RuntimeAttribute).toBe("LoadoutRuntime")
			done(r)
		end)
	end)

	t.describe("template", function()
		t.it("has every part the binder needs, hidden helpers, and every anchor at 0.5, 0.5", function()
			local source = template() :: ScreenGui
			for _, path in PATHS do
				if find(source, path) == nil then
					t.fail("missing " .. path)
				end
			end
			t.expect(source:GetAttribute("Version")).toBe("LoadoutV2")
			t.expect((find(source, "Screen.Board.Templates") :: GuiObject).Visible).toBe(false)
			t.expect((find(source, "Screen.Board.Select") :: GuiObject).Visible).toBe(false)
			t.expect((find(source, "Screen.Board.BigLock") :: GuiObject).Visible).toBe(false)
			t.expect(find(source, "Screen.Board.Select.SearchBar.Input"):IsA("TextBox")).toBe(true)
			t.expect(find(source, "Screen.Board.Select.List.Scroll"):IsA("ScrollingFrame")).toBe(true)
			for _, d in source:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail("anchor not 0.5, 0.5: " .. d:GetFullName())
				end
				if d:GetAttribute(V2.RuntimeAttribute) ~= nil then
					t.fail("runtime instance in the template: " .. d:GetFullName())
				end
				-- a Border outline on a text draws a box around it (the search count did)
				if d:IsA("UIStroke") and d.ApplyStrokeMode == Enum.ApplyStrokeMode.Border and d.Parent ~= nil and d.Parent:IsA("TextLabel") then
					t.fail("box outline on a text: " .. d:GetFullName())
				end
			end
			t.expect(source.Enabled).toBe(false)
		end)
	end)

	t.describe("sizes (2026-10-15, the RIVALS reference)", function()
		t.it("slot cards 455 x 150, ability tiles 120, a 1000 x 500 gun frame that covers no button", function()
			local source = template() :: ScreenGui
			for _, name in { "PrimaryCard", "SecondaryCard", "UtilityCard" } do
				local b = boardBox(source, "Home.Cards." .. name)
				t.expect(b[2] - b[1]).toBeCloseTo(455, 0.5)
				t.expect(b[4] - b[3]).toBeCloseTo(150, 0.5)
			end
			local p, q = boardBox(source, "Home.Cards.PrimaryCard"), boardBox(source, "Home.Cards.SecondaryCard")
			t.expect(q[1] - p[2]).toBeCloseTo(22, 0.5)
			for i = 1, 3 do
				local a = boardBox(source, "Home.Abilities.Ability" .. i)
				t.expect(a[2] - a[1]).toBeCloseTo(120, 0.5)
				t.expect(a[4] - a[3]).toBeCloseTo(120, 0.5)
			end
			local render = boardBox(source, "Render")
			t.expect(render[2] - render[1]).toBeCloseTo(1000, 0.5)
			t.expect(render[4] - render[3]).toBeCloseTo(500, 0.5)
			-- the preview frame is Active (it eats clicks): nothing pressable may sit under it
			for _, path in { "Home.Abilities", "Home.Cards", "Select.Buttons", "WeaponCard", "BackBtn", "KillsPill", "Currency" } do
				if overlaps(render, boardBox(source, path)) then
					t.fail("the gun frame covers " .. path)
				end
			end
			local back = boardBox(source, "BackBtn")
			for _, name in { "PrimaryCard", "SecondaryCard", "UtilityCard" } do
				if overlaps(back, boardBox(source, "Home.Cards." .. name)) then
					t.fail("BACK overlaps " .. name)
				end
			end
		end)

		t.it("the side fit: through its whole idle sway every item fits the 1000 x 500 frame; long guns fill its width", function()
			local tanV = math.tan(math.rad(WeaponPreview.Fov) / 2)
			local aspect = 1000 / 500
			local tanH = tanV * aspect
			local rest, sway = math.rad(-12), math.rad(6) -- the Loadout's Layout (WeaponsScreenV2): Heading, Sway
			local poses = {}
			for _, k in { -1, -0.5, 0, 0.5, 1 } do
				table.insert(poses, SpinMath.upright(rest + k * sway))
			end
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkGrenade", "InkRPG" } do
				local render = WeaponModels.clone(id, nil)
				if render == nil then
					continue
				end
				local center = SpinMath.upright(rest)
				render:Place(center)
				local d, pan = WeaponPreview.sideFrame(render, center, poses, WeaponPreview.Fov, aspect, WeaponPreview.Lift)
				local camera = WeaponModels.sideView(d, WeaponPreview.Lift) + pan
				local worst, restSpan = 0, 0
				for i, pose in poses do
					local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
					for _, part in render.Model:GetDescendants() do
						if part:IsA("BasePart") then
							local cf = pose * center:ToObjectSpace(part.CFrame)
							local h = part.Size / 2
							for _, sx in { -1, 1 } do
								for _, sy in { -1, 1 } do
									for _, sz in { -1, 1 } do
										local q = camera:PointToObjectSpace(cf:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)))
										local xn, yn = (q.X / -q.Z) / tanH, (q.Y / -q.Z) / tanV
										x0, x1, y0, y1 = math.min(x0, xn), math.max(x1, xn), math.min(y0, yn), math.max(y1, yn)
									end
								end
							end
						end
					end
					worst = math.max(worst, -x0, x1, -y0, y1)
					if i == 3 then
						restSpan = (x1 - x0) / 2
					end
				end
				render:Destroy()
				if worst > 1.001 then
					t.fail(string.format("%s pokes out of the frame during the sway (%.3f)", id, worst))
				end
				-- the long guns run nearly edge to edge (AK ~90 %, Sniper / RPG ~94 %); the chunky ones by their height
				local need = if id == "InkAK" or id == "InkSniper" or id == "InkRPG" then 0.85 elseif id == "InkBurstRifle" or id == "InkShotgun" then 0.65 else 0.25
				if restSpan < need then
					t.fail(string.format("%s spans only %.0f%% of the frame's width at rest", id, restSpan * 100))
				end
			end
		end)
	end)

	t.describe("opening", function()
		t.it("drops the card's rows down one by one, then the cards rise in", function()
			local r = rig()
			local b = r.Binder
			local source = template() :: ScreenGui
			b:PlayIntro()
			steps(b, 0.1)
			local row1 = find(r.Gui, "Screen.Board.WeaponCard.Row1") :: GuiObject
			local row6 = find(r.Gui, "Screen.Board.WeaponCard.Row6") :: GuiObject
			local card = find(r.Gui, "Screen.Board.Home.Cards.UtilityCard") :: GuiObject
			t.expect(row6.Visible).toBe(false)
			t.expect(card.Visible).toBe(false)
			steps(b, 0.35) -- 0.45 s: the first rows are opening, the last not yet
			t.expect(row1.Visible).toBe(true)
			t.expect(row6.Visible).toBe(false)
			steps(b, 2)
			t.expect(row6.Visible).toBe(true)
			t.expect(card.Visible).toBe(true)
			local designed = (find(source, "Screen.Board.WeaponCard.Row6") :: GuiObject).Size
			t.expect(row6.Size.Y.Scale).toBeCloseTo(designed.Y.Scale, 1e-4)
			t.expect(row6.Size.X.Scale).toBeCloseTo(designed.X.Scale, 1e-4)
			done(r)
		end)
	end)

	t.describe("home", function()
		t.it("shows the equipped gun's card, the coins, the three slot cards and the ability tiles", function()
			local r = rig()
			local b = r.Binder
			steps(b, 1)
			local info = b:Inspect()
			t.expect(info.Page).toBe("Home")
			t.expect(info.Item).toBe("InkAK")
			t.expect(info.Title).toBe(WeaponsModel.name("InkAK", r.Ctx))
			t.expect(info.Kills).toBe("12")
			t.expect(info.Coins).toBe("2,500")
			t.expect(info.Rows[1].Label).toBe("DAMAGE PER SECOND")
			t.expect(#info.Buttons).toBe(0) -- no action buttons on Home
			t.expect(textOf(find(r.Gui, "Screen.Board.Home.Cards.PrimaryCard.ItemName"))).toBe(WeaponsModel.name("InkAK", r.Ctx))
			t.expect(textOf(find(r.Gui, "Screen.Board.Home.Cards.SecondaryCard.ItemName"))).toBe(WeaponsModel.name("InkPistol", r.Ctx))
			t.expect(textOf(find(r.Gui, "Screen.Board.Home.Cards.UtilityCard.ItemName"))).toBe(WeaponsModel.name("InkGrenade", r.Ctx))
			t.expect(textOf(find(r.Gui, "Screen.Board.Home.Abilities.Ability1.ItemName"))).toBe(WeaponsModel.name("TidalSlam", r.Ctx))
			t.expect(textOf(find(r.Gui, "Screen.Board.Home.Abilities.Ability2.ItemName"))).toBe("SOON")
			t.expect(textOf(find(r.Gui, "Screen.Board.Home.Abilities.Ability3.ItemName"))).toBe("SOON")
			t.expect(info.Version).toContain("(BETA)")
			done(r)
		end)

		t.it("each card opens its slot's list; ability slots 2 and 3 say they're coming", function()
			local r = rig()
			local b = r.Binder
			steps(b, 1)
			for _, case in {
				{ "Primary", "Primary", { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" } },
				{ "Secondary", "Secondary", { "InkPistol" } },
				{ "Utility", "Utility", { "InkGrenade", "InkRPG" } },
				{ "Ability1", "Ability1", { "InkTempest", "TidalSlam", "Soon1", "Soon2" } },
			} do
				t.expect(b:_press(case[1])).toBe(true)
				steps(b, 0.8)
				local info = b:Inspect()
				t.expect(info.Page).toBe("Select")
				t.expect(info.Slot).toBe(case[2])
				local expected = {}
				for _, e in LoadoutModel.list(case[2], "", r.Data, r.Ctx, r.Loadout) do
					table.insert(expected, e.Id)
				end
				t.expect(info.Tiles).toEqual(expected)
				for _, id in case[3] do
					t.expect(has(info.Tiles, id)).toBe(true)
				end
				t.expect(b:HandleBack()).toBe(true)
				steps(b, 0.8)
				t.expect(b:Inspect().Page).toBe("Home")
			end
			for _, key in { "Ability2", "Ability3" } do
				b:_press(key)
				steps(b, 0.1)
				t.expect(b:Inspect().Page).toBe("Home")
				t.expect(has(b:Inspect().Toasts, toastText("SoonSlot"))).toBe(true)
			end
			done(r)
		end)
	end)

	t.describe("buttons", function()
		t.it("equipped: EQUIPPED (off) + PREVIEW + SKINS; another owned gun: EQUIP equips it into its slot", function()
			local r = rig()
			local b = r.Binder
			b:_press("Primary")
			steps(b, 0.8)
			t.expect(buttons(b:Inspect())).toEqual({ "Equip Grey EQUIPPED off", "Preview Purple PREVIEW", "Skins Blue SKINS" })
			b:_press("Equip") -- disabled: nothing
			t.expect(#r.Calls).toBe(0)
			r.Data.Owned.InkBurstRifle = { Default = true }
			b:Refresh(r.View())
			b:_pick("InkBurstRifle")
			steps(b, 0.5)
			t.expect(buttons(b:Inspect())[1]).toBe("Equip Green EQUIP")
			b:_press("Equip")
			steps(b, 0.1)
			t.expect(has(r.Calls, "Equip InkBurstRifle nil")).toBe(true)
			t.expect(has(b:Inspect().Toasts, toastText("Equipped", { Slot = "Primary" }))).toBe(true)
			done(r)
		end)

		t.it("locked: the gold price buys it; short of coins it shakes and says how many are missing", function()
			local r = rig(2500)
			local b = r.Binder
			b:_press("Primary")
			steps(b, 0.8)
			b:_pick("InkBurstRifle") -- 1,500
			steps(b, 0.5)
			local info = b:Inspect()
			t.expect(buttons(info)).toEqual({ "Buy Gold 1,500", "Preview Purple PREVIEW" })
			t.expect(info.Kills).toBeNil()
			t.expect(info.Stage.Locked).toBe(true)
			b:_press("Buy")
			t.expect(has(r.Calls, "Buy {InkBurstRifle,1500}")).toBe(true)
			b:_pick("InkSniper") -- 3,000 > 2,500
			steps(b, 0.5)
			t.expect(buttons(b:Inspect())[1]).toBe("Buy Gold 3,000")
			local before = #r.Calls
			b:_press("Buy")
			steps(b, 0.1)
			t.expect(#r.Calls).toBe(before) -- no round trip
			t.expect(has(b:Inspect().Toasts, toastText("Poor", { Need = 500 }))).toBe(true)
			done(r)
		end)

		t.it("PREVIEW asks for the try-out of what is shown, for guns and abilities", function()
			local r = rig()
			local b = r.Binder
			b:_press("Primary")
			steps(b, 0.8)
			b:_pick("InkShotgun")
			steps(b, 0.3)
			b:_press("Preview")
			t.expect(has(r.Calls, "Preview InkShotgun nil")).toBe(true)
			b:HandleBack()
			steps(b, 0.8)
			b:_press("Ability1")
			steps(b, 0.8)
			b:_pick("InkTempest")
			steps(b, 0.3)
			b:_press("Preview")
			t.expect(has(r.Calls, "Preview InkTempest nil")).toBe(true)
			done(r)
		end)

		t.it("no dead buttons: every enabled button on every item does something", function()
			local r = rig()
			local b = r.Binder
			for _, slot in { "Primary", "Secondary", "Utility", "Ability1" } do
				b:HandleBack()
				steps(b, 0.6)
				b:_press(slot)
				steps(b, 0.8)
				for _, id in b:Inspect().Tiles do
					b:_pick(id)
					steps(b, 0.4)
					local info = b:Inspect()
					t.expect(#info.Buttons).toBeGreaterThan(0)
					for _, btn in info.Buttons do
						if btn.Enabled == false then
							continue
						end
						local face = if btn.Role == "Preview" then "Preview"
							elseif btn.Role == "Skins" then "Skins"
							elseif btn.Role == "Buy" and btn.Face ~= "Grey" then "Buy"
							elseif btn.Face == "Grey" then "Grey"
							else "Equip"
						if #b:Inspect().Toasts > 0 then
							steps(b, 3.5) -- let the toasts expire, so a new one always shows
						end
						local calls, mode = #r.Calls, b:Inspect().ListMode
						b:_press(face)
						steps(b, 0.05)
						local after = b:Inspect()
						local acted = #r.Calls > calls or #after.Toasts > 0 or after.ListMode ~= mode
						if not acted then
							t.fail(string.format("%s: %s %s did nothing", id, btn.Role, btn.Text))
						end
						if after.ListMode ~= mode then
							b:HandleBack() -- back to the items list
							steps(b, 0.3)
						end
						b:_pick(id)
						steps(b, 0.1)
					end
				end
			end
			done(r)
		end)
	end)

	t.describe("skins", function()
		t.it("SKINS lists the gun's skins; a bundle skin's button opens the bundle; WEAPONS goes back", function()
			local r = rig()
			local b = r.Binder
			b:_press("Primary")
			steps(b, 0.8)
			b:_press("Skins")
			steps(b, 0.6)
			local info = b:Inspect()
			t.expect(info.ListMode).toBe("Skins")
			t.expect(info.Skin).toBe("Default")
			t.expect(#info.Tiles).toBe(#LoadoutModel.skinList("InkAK", "", r.Data, r.Loadout, r.Ctx))
			t.expect(info.Tiles[1]).toBe("Default")
			t.expect(buttons(info)).toEqual({ "Equip Grey EQUIPPED off", "Skins Blue WEAPONS" })
			t.expect(textOf(find(r.Gui, "Screen.Board.Select.SearchBar.Placeholder"))).toContain("skins")
			b:_pick("InkAK_Koi") -- a bundle skin
			steps(b, 0.4)
			t.expect(b:Inspect().Title).toContain("Koi")
			t.expect(b:Inspect().Stage.Locked).toBe(true)
			local grey = b:Inspect().Buttons[1]
			t.expect(grey.Kind).toBe("Bundle")
			b:_press("Grey")
			t.expect(has(r.Calls, "Bundle InkAK")).toBe(true)
			b:_press("Equip") -- hidden: a click can't reach it
			t.expect(has(r.Calls, "Equip InkAK InkAK_Koi")).toBe(false)
			b:_press("Skins") -- WEAPONS
			steps(b, 0.4)
			t.expect(b:Inspect().ListMode).toBe("Items")
			done(r)
		end)
	end)

	t.describe("search", function()
		t.it("finds weapons of other slots and abilities, with their slot chip; picking one moves to its slot", function()
			local r = rig()
			local b = r.Binder
			b:_press("Primary")
			steps(b, 0.8)
			search(r, "rpg")
			local info = b:Inspect()
			t.expect(info.Search).toBe("rpg")
			t.expect(info.Tiles).toEqual({ "InkRPG" })
			local tile = find(r.Gui, "Screen.Board.Select.List.Scroll.Tile_InkRPG") :: GuiObject
			t.expect(tile).never.toBeNil()
			t.expect(tile.Visible).toBe(true)
			t.expect((find(tile, "Chip") :: GuiObject).Visible).toBe(true)
			t.expect(textOf(find(tile, "Chip.Label"))).toBe("UTILITY")
			t.expect(textOf(find(r.Gui, "Screen.Board.Select.SearchBar.Count"))).toBe("1 found")
			t.expect(b:_pick("InkBurstRifle")).toBe(false) -- hidden by the search
			b:_pick("InkRPG")
			steps(b, 0.4)
			t.expect(b:Inspect().Slot).toBe("Utility")
			t.expect(b:Inspect().Item).toBe("InkRPG")
			search(r, "tempest")
			t.expect(b:Inspect().Tiles).toEqual({ "InkTempest" })
			search(r, "zzz")
			t.expect(#b:Inspect().Tiles).toBe(0)
			t.expect((find(r.Gui, "Screen.Board.Select.List.Empty") :: GuiObject).Visible).toBe(true)
			t.expect(textOf(find(r.Gui, "Screen.Board.Select.List.Empty"))).toContain("zzz")
			done(r)
		end)

		t.it("Back clears the search first, then leaves the skins, then the list, then hands over", function()
			local r = rig()
			local b = r.Binder
			b:_press("Primary")
			steps(b, 0.8)
			b:_press("Skins")
			steps(b, 0.4)
			search(r, "koi")
			t.expect(b:HandleBack()).toBe(true)
			task.wait()
			steps(b, 0.2)
			t.expect(b:Inspect().Search).toBe("")
			t.expect(b:Inspect().ListMode).toBe("Skins")
			t.expect(b:HandleBack()).toBe(true)
			steps(b, 0.2)
			t.expect(b:Inspect().ListMode).toBe("Items")
			t.expect(b:HandleBack()).toBe(true)
			steps(b, 0.8)
			t.expect(b:Inspect().Page).toBe("Home")
			t.expect(b:HandleBack()).toBe(false)
			t.expect(has(r.Calls, "Back")).toBe(false)
			b:_press("Back") -- the BACK button on Home leaves the screen
			t.expect(has(r.Calls, "Back")).toBe(true)
			done(r)
		end)
	end)

	t.describe("reopening", function()
		t.it("a fresh open (PlayIntro) starts on Home with no search; without it (back from PREVIEW) the list stays", function()
			local r = rig()
			local b = r.Binder
			b:_press("Primary")
			steps(b, 0.8)
			search(r, "rpg")
			b:_pick("InkRPG")
			steps(b, 0.3)
			b:Refresh(r.View()) -- what showing it again without the intro does
			steps(b, 0.3)
			t.expect(b:Inspect().Page).toBe("Select")
			t.expect(b:Inspect().Search).toBe("rpg")
			b:PlayIntro() -- a fresh open
			task.wait()
			steps(b, 1.5)
			local info = b:Inspect()
			t.expect(info.Page).toBe("Home")
			t.expect(info.Search).toBe("")
			t.expect(info.ListMode).toBe("Items")
			t.expect(info.Slot).toBe("Primary")
			t.expect(info.Item).toBe("InkAK") -- the equipped Primary
			t.expect((find(r.Gui, "Screen.Board.Select.SearchBar.Input") :: TextBox).Text).toBe("")
			done(r)
		end)
	end)

	t.describe("coins and purchases", function()
		t.it("the coins count up, the + buttons say what's coming, a purchase landing unlocks the gun", function()
			local r = rig(2500)
			local b = r.Binder
			steps(b, 1)
			b:SetCurrency(4000, nil)
			steps(b, 0.2)
			local mid = tonumber((string.gsub(b:Inspect().Coins, ",", ""))) or 0
			t.expect(mid).toBeGreaterThan(2500)
			t.expect(mid).toBeLessThan(4000)
			steps(b, 1)
			t.expect(b:Inspect().Coins).toBe("4,000")
			b:_press("CoinAdd")
			b:_press("GemAdd")
			t.expect(has(r.Calls, "Soon CoinAddBtn Buying coins")).toBe(true)
			t.expect(has(r.Calls, "Soon GemAddBtn Gems")).toBe(true)
			b:_press("Primary")
			steps(b, 0.8)
			b:_pick("InkShotgun")
			steps(b, 0.5)
			t.expect(b:Inspect().Stage.Locked).toBe(true)
			r.Data.Owned.InkShotgun = { Default = true }
			r.Data.Coins = 2000
			b:Refresh(r.View())
			b:SetCurrency(2000, nil)
			b:Notice("Ink Shotgun unlocked! Get 10 kills with it for its first passive", "Good")
			steps(b, 0.8)
			local info = b:Inspect()
			t.expect(info.Stage.Locked).toBe(false)
			t.expect(buttons(info)[1]).toBe("Equip Green EQUIP")
			t.expect(info.Toasts[1]).toContain("unlocked!")
			done(r)
		end)
	end)

	t.describe("lifecycle", function()
		t.it("Destroy leaves no runtime instance in the clone and never touches the template", function()
			local r = rig()
			local b = r.Binder
			b:PlayIntro()
			b:_press("Primary")
			steps(b, 1)
			b:_press("Skins")
			steps(b, 0.5)
			b:Notice("hello", nil)
			b:Destroy()
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute(V2.RuntimeAttribute) == true then
					t.fail("runtime instance left: " .. d:GetFullName())
				end
			end
			b:Step(1 / 60) -- a late Step after Destroy is harmless
			r.Folder:Destroy()
			for _, d in (template() :: ScreenGui):GetDescendants() do
				if d:GetAttribute(V2.RuntimeAttribute) ~= nil then
					t.fail("runtime instance in the template: " .. d:GetFullName())
				end
			end
		end)
	end)
end

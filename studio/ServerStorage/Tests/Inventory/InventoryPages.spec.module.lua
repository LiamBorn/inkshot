--!strict
--[[
	Inventory/InventoryPages (FinalInventory pages build, inv2-binder, 2026-11-11; reference/final_inventory_v2/build/
	CONTRACT.md §3 / §4.1 / §7, PLAN.md §3-§6 with every ★ pick and the user's 11-11 rounds): the Pages binder
	(InventoryController.InventoryScreenPages, picked by the InventoryScreen dispatcher for Look = "Pages") on a
	non-Archivable ScreenGui in ServerStorage holding stand-in Screen / Minimal / Final looks plus a clone of the Pages
	frame: StarterGui.UI.InventoryScreen.Pages once swapped in, else StarterGui.UI.Drafts.InventoryScreen_Pages, else the
	code-built InventoryController.InventoryPagesStandIn (ServerStorage.DevTools attribute InventoryPagesSource =
	"StandIn" | "Draft" forces one). The binder only moves with its own Step(dt) and its test hooks (_press / _hover /
	_wheel / _drag / _release: what a click, hover, wheel notch or finger does; false for a hidden or unusable part), so
	every check is deterministic and nothing is drawn.
	Covers on real cards: pages per device (15 / 10 / 5), the wrap, the wheel gate, the swipe's threshold / flick /
	spring-back, CycleTab, the arrows hidden on one page and popping in at two, the count roll, the strip's edge fade (no
	card outside the fade zone), every pop-up kind (a crate's amounts centred with no CONTENTS, a boost's Desc + USE chain,
	a skin's INSPECT / EQUIP / EQUIPPED, a title's PREVIEW / EQUIP), the EQUIP refusal's rollback, the return after the
	crate frame's Done (PlayEntrance + PunchCount), a stack running out on a page boundary, a new card opening page 2, the
	empty state, tap-outside, B / Backspace through IsCardOpen / CloseCard / HandleBack, and no dead buttons.
	The 2026-11-12 review fixes: the pad's card stays Visible through a turn, the return after a wrap + a page added while
	away, cards moving between 2 pages slide in from the right edge, a second finger, a refilled stack, card connections.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local IC = StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController

local NOW = 1_800_000_000
local FOLDER = "InventoryPagesSpec"
local DT = 1 / 60
local COINS = 143879

local Dispatcher: any, Binder: any, Model: any, Layout: any, Motion: any, StandIn: any = nil, nil, nil, nil, nil, nil
local SKINS: { any } = {} -- { Id, ItemId } crate skins from ItemCatalog, sorted by id
local TITLES: { string } = {} -- TitleConfig ids (not Developer), plan order

-- the plan's profiles: "big" = 4 crates + 3 consumables + 20 skins + 6 titles = 33 things (3 PC pages), "small" = the
-- 7 stacks + 6 skins = 13 (one page). Skins carry AcquiredAt NOW - i (skin 1 the newest); skin 2 is worn on its gun,
-- title 1 is the worn title; nothing is NEW unless asked (every Seen key set).
local function profile(kind: string?, overrides: { [string]: any }?): any
	local nSkins = if kind == "small" then 6 elseif kind == "stacks" then 0 else 20
	local nTitles = if kind == "big" or kind == nil then 6 else 0
	local skins, seen, worn = {}, {}, {}
	for i = 1, nSkins do
		local s = SKINS[i]
		skins[s.Id] = { SkinId = s.Id, ItemId = s.ItemId, AcquiredAt = NOW - i }
		seen["Skin:" .. s.Id] = true
	end
	if nSkins >= 2 then
		worn[SKINS[2].ItemId] = SKINS[2].Id
	end
	local titles = {}
	for i = 1, nTitles do
		titles[TITLES[i]] = true
		seen["Title:" .. TITLES[i]] = true
	end
	local s: any = {
		Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3, StreetPaint = 1 },
		Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 1 },
		Boosts = {},
		Now = NOW,
		Coins = COINS,
		Gems = 0,
		OwnedSkins = {},
		New = {},
		Busy = false,
		Skins = skins,
		SkinByGun = worn,
		Titles = titles,
		EquippedTitle = if nTitles > 0 then TITLES[1] else nil,
		Seen = seen,
	}
	for k, v in overrides or {} do
		s[k] = v
	end
	return s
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

-- the Pages frame to clone: the live one once swapped in, else the runtime template, else the stand-in
local function source(): (Instance?, string)
	local tools = ServerStorage:FindFirstChild("DevTools")
	local force = if tools ~= nil then tools:GetAttribute("InventoryPagesSource") else nil
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("InventoryScreen") else nil
	if force == nil and live ~= nil and live:GetAttribute("Look") == "Pages" and live:FindFirstChild("Pages") ~= nil then
		return live:FindFirstChild("Pages"), "Live"
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	-- (2026-11-17, INVENTORY tabs build) Look = "Tabs" parks the Pages frame whole as Drafts.InventoryScreen_PagesParked
	-- (the rollback look, reference/inventory_v3/build/lead/rollback.lua): test the real frame there
	local parked = if drafts ~= nil then drafts:FindFirstChild("InventoryScreen_PagesParked") else nil
	if force == nil and parked ~= nil and parked:FindFirstChild("Pages") ~= nil then
		return parked:FindFirstChild("Pages"), "Parked"
	end
	local draft = if drafts ~= nil then drafts:FindFirstChild("InventoryScreen_Pages") else nil
	if force ~= "StandIn" and draft ~= nil and draft:FindFirstChild("Pages") ~= nil then
		return draft:FindFirstChild("Pages"), "Draft"
	end
	if IC:FindFirstChild("InventoryPagesStandIn") ~= nil then
		return nil, "StandIn"
	end
	return nil, "None"
end

local function pagesClone(): Instance
	local frame, kind = source()
	if frame ~= nil then
		return frame:Clone()
	end
	assert(kind == "StandIn", "no Pages frame to clone")
	local built = StandIn.build()
	local pages = built:FindFirstChild("Pages")
	assert(pages ~= nil, "InventoryPagesStandIn.build() gave no Pages frame")
	pages.Parent = nil
	built:Destroy()
	return pages :: Instance
end

type Rig = { Binder: any, Gui: ScreenGui, Pages: Frame, Calls: { string }, Uses: { { At: number, Text: string } }, Folder: Folder, Clock: { T: number }, Actions: any }

local function rig(actionsOverride: { [string]: any }?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = Instance.new("ScreenGui")
	gui.Name = "InventoryScreen"
	gui.Archivable = false
	gui.Enabled = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Look", "Pages")
	for _, name in { "Screen", "Minimal", "Final" } do
		local stand = Instance.new("Frame")
		stand.Name = name
		stand.Visible = true
		stand.Parent = gui
	end
	local pages = pagesClone()
	pages.Archivable = false
	pages.Parent = gui
	gui.Parent = folder
	local calls: { string } = {}
	local uses: { { At: number, Text: string } } = {}
	local clock = { T = 0 }
	local actions: any = {
		Back = function()
			table.insert(calls, "Back")
		end,
		Open = function(id: string, n: number)
			table.insert(calls, "Open " .. id .. " " .. n)
		end,
		Use = function(id: string, slot: number?)
			local text = "Use " .. id .. " " .. tostring(slot)
			table.insert(calls, text)
			table.insert(uses, { At = clock.T, Text = text })
		end,
		Seen = function(id: string)
			table.insert(calls, "Seen " .. id)
		end,
		Equip = function(kind: string, id: string)
			table.insert(calls, "Equip " .. kind .. " " .. id)
		end,
		Inspect = function(kind: string, id: string)
			table.insert(calls, "Inspect " .. kind .. " " .. id)
		end,
		Shop = function(where: string)
			table.insert(calls, "Shop " .. where)
		end,
		MarkNew = function(keys: { string })
			table.insert(calls, "MarkNew " .. table.concat(keys, ","))
		end,
	}
	for k, v in actionsOverride or {} do
		actions[k] = if v == false then nil else v
	end
	local binder = Dispatcher.bind(gui, actions)
	binder:SetViewport(Vector2.new(1920, 1080))
	binder:SetDevice("Mouse")
	return { Binder = binder, Gui = gui, Pages = pages :: Frame, Calls = calls, Uses = uses, Folder = folder, Clock = clock, Actions = actions }
end

local function done(r: Rig)
	r.Binder:Destroy()
	r.Folder:Destroy()
end

local function steps(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.ceil(seconds / DT - 1e-6)) do
		r.Binder:Step(DT)
		r.Clock.T += DT
	end
end

local function stepUntil(r: Rig, limit: number, check: () -> boolean): boolean
	local left = limit
	while left > 0 do
		if check() then
			return true
		end
		steps(r, DT)
		left -= DT
	end
	return check()
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function count(list: { string }, prefix: string): number
	local n = 0
	for _, value in list do
		if string.sub(value, 1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end

local function I(r: Rig): any
	return r.Binder:Inspect()
end

local function press(r: Rig, name: string): boolean
	return r.Binder:_press(name) == true
end

local function cardOf(r: Rig, key: string): any
	for _, card in I(r).Cards do
		if card.Key == key then
			return card
		end
	end
	return nil
end

local function keys(r: Rig): { string }
	local out = {}
	for _, card in I(r).Cards do
		table.insert(out, card.Key)
	end
	return out
end

local function buttonOf(r: Rig, name: string): any
	for _, b in I(r).Popup.Buttons do
		if b.Name == name then
			return b
		end
	end
	return nil
end

local function amounts(r: Rig): { string }
	local out = {}
	for _, a in I(r).Popup.Amounts do
		table.insert(out, a.Text)
	end
	return out
end

local function near(a: number, b: number, tol: number): boolean
	return math.abs(a - b) <= tol
end

-- On screen, as InventoryController does it: the state, then the entrance (M1) once the screen shows
local function ready(r: Rig, kind: string?, overrides: { [string]: any }?)
	r.Binder:SetState(profile(kind, overrides))
	r.Binder:PlayEntrance()
	steps(r, 1)
end

local function openOn(r: Rig, key: string): boolean
	local ok = r.Binder:OpenCard(key)
	steps(r, 0.6)
	return ok == true
end

-- the visible cards' keys (the shown page, at rest)
local function visibleKeys(r: Rig): { string }
	local out = {}
	for _, card in I(r).Cards do
		if card.Visible then
			table.insert(out, card.Key)
		end
	end
	return out
end

return function(t: TestKit.Context)
	local _, kind = source()
	if IC:FindFirstChild("InventoryScreenPages") == nil or IC:FindFirstChild("InventoryMotion") == nil or kind == "None" then
		t.skip("InventoryPages (the binder or its template / stand-in is not in this place yet)", function() end)
		return
	end
	Dispatcher = require(IC.InventoryScreen)
	Binder = require(IC.InventoryScreenPages)
	Model = require(IC.InventoryModel)
	Motion = require(IC.InventoryMotion)
	Layout = if IC:FindFirstChild("InventoryLayout") ~= nil then require(IC.InventoryLayout) else nil
	StandIn = if IC:FindFirstChild("InventoryPagesStandIn") ~= nil then require(IC.InventoryPagesStandIn) else nil
	local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
	local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig) :: any
	table.clear(SKINS)
	for id, s in ItemCatalog.Skins do
		if s.Crate ~= nil and type(s.ItemId) == "string" then
			table.insert(SKINS, { Id = id, ItemId = s.ItemId })
		end
	end
	table.sort(SKINS, function(a: any, b: any): boolean
		return a.Id < b.Id
	end)
	-- skin 2 must share its gun with no skin before it in the list so the worn one is unambiguous; any order works
	table.clear(TITLES)
	for _, entry in TitleConfig.List do
		if not entry.DevOnly then
			table.insert(TITLES, entry.Id)
		end
	end
	local Pages = Motion.Pages

	-- (2026-11-12, audit D5) the tests below were written for the 11-11 look (no CONTENTS on a crate): they run it
	-- through its switch; the D5 test turns CONTENTS on itself
	t.beforeEach(function()
		if Pages ~= nil then
			Pages.Contents = false
		end
	end)

	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
		if Pages ~= nil then
			Pages.Wrap = true
			Pages.CountOnAll = true
			Pages.SelectPop = true
			Pages.Contents = true -- (2026-11-12, audit D5) the shipped value (was false, 11-11)
		end
	end)

	t.describe("dispatcher and binding", function()
		t.it("binds Look = Pages with a Pages frame to InventoryScreenPages and hides the other three looks", function()
			local r = rig()
			t.expect(Dispatcher.designOf(r.Gui)).toBe("Pages")
			t.expect(Dispatcher.moduleFor(r.Gui).Name).toBe("InventoryScreenPages")
			t.expect(I(r).Design).toBe("Pages")
			t.expect(I(r).ScreenHidden).toBe(true)
			t.expect(r.Pages.Visible).toBe(true)
			t.expect(Dispatcher.RuntimeAttribute).toBe(Binder.RuntimeAttribute)
			-- the rollback: Look = "Final" never binds Pages (the frame stays)
			r.Gui:SetAttribute("Look", "Final")
			t.expect(Dispatcher.designOf(r.Gui)).never.toBe("Pages")
			r.Gui:SetAttribute("Look", "Pages")
			done(r)
		end)
	end)

	t.describe("cards and pages per device (D2-D5, D15)", function()
		t.it("lists the big profile in the model's order, one rarity card each, a count splat on EVERY card (x1 on skins / titles)", function()
			local r = rig()
			ready(r, "big")
			local i = I(r)
			t.expect(#i.Cards).toBe(33)
			t.expect(i.Pages).toBe(3)
			t.expect(i.PerPage).toBe(15)
			t.expect(i.Page).toBe(1)
			t.expect(i.Cards[1].Key).toBe("Crate:CosmicVault")
			t.expect(i.Cards[2].Key).toBe("Crate:KoiCrate")
			t.expect(i.Cards[2].Rarity).toBe("Legendary")
			t.expect(i.Cards[1].Rarity).toBe("Epic")
			t.expect(i.Cards[2].Count).toBe("x7")
			local skin = cardOf(r, "Skin:" .. SKINS[1].Id)
			t.expect(skin).never.toBeNil()
			t.expect(skin.Count).toBe("x1")
			t.expect(skin.CountShown).toBe(true)
			-- skins newest first right after the stacks
			t.expect(i.Cards[8].Key).toBe("Skin:" .. SKINS[1].Id)
			-- CountOnAll = false: only stacks show the splat
			Pages.CountOnAll = false
			r.Binder:SetState(profile("big", { Coins = COINS + 1 }))
			steps(r, 0.1)
			t.expect(cardOf(r, "Skin:" .. SKINS[1].Id).CountShown).toBe(false)
			t.expect(cardOf(r, "Crate:KoiCrate").CountShown).toBe(true)
			done(r)
		end)

		t.it("holds 15 a page on PC, Wide and Console, 10 on a tablet, 5 on a phone; touch hides subtitles", function()
			local r = rig()
			ready(r, "big")
			t.expect(I(r).Mode).toBe("PC")
			t.expect(I(r).PerPage).toBe(15)
			r.Binder:SetViewport(Vector2.new(2560, 1080))
			t.expect(I(r).Mode).toBe("Wide")
			t.expect(I(r).PerPage).toBe(15)
			r.Binder:SetViewport(Vector2.new(1920, 1080))
			r.Binder:SetDevice("Gamepad")
			t.expect(I(r).Mode).toBe("Console")
			t.expect(I(r).PerPage).toBe(15)
			r.Binder:SetDevice("Touch")
			r.Binder:SetViewport(Vector2.new(1024, 768))
			t.expect(I(r).Mode).toBe("Tablet")
			t.expect(I(r).PerPage).toBe(10)
			t.expect(I(r).Pages).toBe(4)
			t.expect(cardOf(r, "Crate:KoiCrate").SubtitleShown).toBe(false)
			r.Binder:SetViewport(Vector2.new(844, 390))
			t.expect(I(r).Mode).toBe("Phone")
			t.expect(I(r).PerPage).toBe(5)
			t.expect(I(r).Pages).toBe(7)
			r.Binder:SetDevice("Mouse")
			r.Binder:SetViewport(Vector2.new(1920, 1080))
			t.expect(cardOf(r, "Crate:KoiCrate").SubtitleShown).toBe(true)
			done(r)
		end)

		t.it("at rest only the shown page's cards are visible, each fully inside the fade zone", function()
			local r = rig()
			ready(r, "big")
			local i = I(r)
			local shown = 0
			for _, c in i.Cards do
				if c.Visible then
					shown += 1
					t.expect(c.Page).toBe(1)
					t.expect(c.Fade).toBe(1)
				end
			end
			t.expect(shown).toBe(15)
			done(r)
		end)
	end)

	t.describe("turning pages (M16-M18, D10-D13)", function()
		t.it("Next / Prev turn with the count rolling up / down; wrap from the last page to page 1 and back", function()
			local r = rig()
			ready(r, "big")
			t.expect(I(r).Pager.Text).toBe("1/3")
			t.expect(I(r).Pager.Arrows).toBe(true)
			t.expect(press(r, "Next")).toBe(true)
			steps(r, 0.05)
			t.expect(I(r).Pager.Rolling).toBe(true)
			t.expect(I(r).Strip.Moving).toBe(true)
			steps(r, 0.4)
			t.expect(I(r).Page).toBe(2)
			t.expect(I(r).Pager.Text).toBe("2/3")
			t.expect(I(r).Strip.Moving).toBe(false)
			t.expect(press(r, "Next")).toBe(true)
			steps(r, 0.4)
			t.expect(I(r).Page).toBe(3)
			-- D11: past the last page -> page 1
			t.expect(press(r, "Next")).toBe(true)
			steps(r, 0.4)
			t.expect(I(r).Page).toBe(1)
			t.expect(I(r).Pager.Text).toBe("1/3")
			t.expect(press(r, "Prev")).toBe(true)
			steps(r, 0.4)
			t.expect(I(r).Page).toBe(3)
			-- the shown page's cards are the third page's three
			local vis = visibleKeys(r)
			t.expect(#vis).toBe(3)
			-- Wrap = false: the ends stop
			Pages.Wrap = false
			t.expect(press(r, "Next")).toBe(false)
			Pages.Wrap = true
			done(r)
		end)

		t.it("mid-slide no card shows outside the fade zone and every visible card's alpha follows its centre", function()
			local r = rig()
			ready(r, "big")
			press(r, "Next")
			steps(r, 0.12)
			local i = I(r)
			local edge = 0
			for _, c in i.Cards do
				local cx = c.Box.X + c.Box.W / 2
				if c.Visible then
					t.expect(cx > i.Fade.L0 and cx < i.Fade.R0).toBe(true)
					if c.Fade < 1 then
						edge += 1
					end
				else
					t.expect(c.Fade < 0.01 or c.Alpha < 0.01).toBe(true)
				end
			end
			t.expect(edge > 0).toBe(true)
			done(r)
		end)

		t.it("CycleTab turns a page (Q / E, LB / RB) and retargets mid-slide without a queue", function()
			local r = rig()
			ready(r, "big")
			r.Binder:CycleTab(1)
			steps(r, 0.1)
			r.Binder:CycleTab(1)
			steps(r, 0.5)
			t.expect(I(r).Page).toBe(3)
			r.Binder:CycleTab(-1)
			steps(r, 0.5)
			t.expect(I(r).Page).toBe(2)
			t.expect(r.Binder:Page()).toBe(2)
			t.expect(r.Binder:PageCount()).toBe(3)
			done(r)
		end)

		t.it("the wheel turns one page per notch (down = next), at most one per 0.18 s, never under a pop-up", function()
			local r = rig()
			ready(r, "big")
			t.expect(r.Binder:_wheel(-1)).toBe(true)
			t.expect(r.Binder:_wheel(-1)).toBe(false) -- the gate
			steps(r, 0.1)
			t.expect(r.Binder:_wheel(-1)).toBe(false)
			steps(r, 0.1)
			t.expect(r.Binder:_wheel(1)).toBe(true) -- up = previous
			steps(r, 0.5)
			t.expect(I(r).Page).toBe(1)
			openOn(r, "Crate:KoiCrate")
			steps(r, 0.3)
			t.expect(r.Binder:_wheel(-1)).toBe(false)
			done(r)
		end)

		t.it("a swipe follows the finger; under 18 % springs back, past it turns, a flick turns from a short drag", function()
			local r = rig()
			ready(r, "big")
			local pitch = I(r).Pitch
			t.expect(r.Binder:_drag(-0.10 * pitch)).toBe(true)
			steps(r, 0.02)
			t.expect(I(r).Strip.Drag).toBe(-0.10 * pitch)
			t.expect(r.Binder:_release(0)).toBe(0)
			steps(r, 0.4)
			t.expect(I(r).Page).toBe(1)
			t.expect(near(I(r).Strip.Pos, 0, 1e-3)).toBe(true)
			r.Binder:_drag(-0.25 * pitch)
			t.expect(r.Binder:_release(0)).toBe(1)
			steps(r, 0.4)
			t.expect(I(r).Page).toBe(2)
			r.Binder:_drag(0.05 * pitch)
			t.expect(r.Binder:_release(800)).toBe(-1) -- a flick to the right = the previous page
			steps(r, 0.4)
			t.expect(I(r).Page).toBe(1)
			done(r)
		end)
	end)

	t.describe("the pager (D7-D9, M20)", function()
		t.it("one page shows 1/1 with the arrows hidden; a 16th thing opens page 2 and the arrows pop in", function()
			local r = rig()
			ready(r, "small")
			t.expect(I(r).Pages).toBe(1)
			t.expect(I(r).Pager.Text).toBe("1/1")
			t.expect(I(r).Pager.Arrows).toBe(false)
			t.expect(I(r).Pager.ArrowList[1].Visible).toBe(false)
			t.expect(press(r, "Next")).toBe(false)
			t.expect(r.Binder:_wheel(-1)).toBe(false)
			t.expect(r.Binder:_drag(-300)).toBe(false)
			-- three more skins arrive while it is open (13 -> 16): page 2 opens (M12 / M20)
			local k13 = I(r).Cards[13].Key
			local x13 = cardOf(r, k13).Box.X
			local conns = #r.Binder._conns
			local s = profile("small")
			for i = 7, 9 do
				local sk = SKINS[i]
				s.Skins[sk.Id] = { SkinId = sk.Id, ItemId = sk.ItemId, AcquiredAt = NOW + i }
				s.Seen["Skin:" .. sk.Id] = true
			end
			r.Binder:SetState(s)
			steps(r, 0.25)
			t.expect(I(r).Pages).toBe(2)
			steps(r, 0.6)
			t.expect(I(r).Pager.Text).toBe("1/2")
			t.expect(I(r).Pager.Arrows).toBe(true)
			t.expect(I(r).Pager.ArrowList[2].Visible).toBe(true)
			-- the newest skin sits right after the stacks
			t.expect(I(r).Cards[8].Key).toBe("Skin:" .. SKINS[9].Id)
			-- the old 13th card went on to page 2 to the RIGHT, out by the band's right edge, never across the rows
			-- (review 3: with 2 pages the other page sat to the left)
			t.expect(cardOf(r, k13).Page).toBe(2)
			t.expect(cardOf(r, k13).Box.X > x13).toBe(true)
			-- new cards keep their connections on themselves, not in the binder's list (review 7c)
			t.expect(#r.Binder._conns).toBe(conns)
			t.expect(press(r, "Next")).toBe(true)
			done(r)
		end)

		t.it("a hover lights an arrow to full and grows it; a key turn lights its arrow for a moment; a click splats it", function()
			local r = rig()
			ready(r, "big")
			t.expect(r.Binder:_hover("Next", true)).toBe(true)
			steps(r, 0.2)
			t.expect(I(r).Pager.ArrowList[2].Light > 0.99).toBe(true)
			r.Binder:_hover("Next", false)
			steps(r, 0.3)
			r.Binder:CycleTab(-1)
			steps(r, 0.1)
			t.expect(I(r).Pager.ArrowList[1].Light > 0.9).toBe(true)
			steps(r, 0.5)
			t.expect(I(r).Pager.ArrowList[1].Light < 0.01).toBe(true)
			local splat = find(r.Pages, "Board.Pager.NextBtn.Splat") :: GuiObject?
			press(r, "Next")
			steps(r, 0.05)
			if splat ~= nil then
				t.expect(splat.Visible).toBe(true)
				steps(r, 1.2)
				t.expect(splat.Visible).toBe(false)
			end
			done(r)
		end)
	end)

	t.describe("cards: hover and shine (M2, M21, M22)", function()
		t.it("hovering a card grows it and pops its Selected picture up from 0.85 (Back Out), no ink; leaving shrinks it to 0.95", function()
			local r = rig()
			ready(r, "big")
			local key = "Crate:KoiCrate"
			t.expect(r.Binder:_hover("Card_" .. key, true)).toBe(true)
			steps(r, DT)
			local c = cardOf(r, key)
			t.expect(c.Selected).toBe(true)
			t.expect(c.SelectScale < 0.9).toBe(true)
			-- Roblox's Back Out overshoots past 1 on its way (~+0.12 s)
			steps(r, 0.11)
			t.expect(cardOf(r, key).SelectScale > 1).toBe(true)
			steps(r, 0.2)
			c = cardOf(r, key)
			t.expect(near(c.SelectScale, 1, 1e-3)).toBe(true)
			t.expect(near(c.SelectAlpha, 1, 1e-3)).toBe(true)
			t.expect(c.Scale > 1.03).toBe(true)
			-- no ink on hover (I4): the card's own splats are untouched
			local splat = find(r.Pages, "Board.Popup.Open1.Splat") :: GuiObject?
			if splat ~= nil then
				t.expect(splat.Visible).toBe(false)
			end
			r.Binder:_hover("Card_" .. key, false)
			steps(r, 0.2)
			c = cardOf(r, key)
			t.expect(c.Selected).toBe(false)
			t.expect(near(c.SelectScale, 0.95, 1e-3)).toBe(true)
			t.expect(c.SelectAlpha < 0.01).toBe(true)
			done(r)
		end)

		t.it("a NEW skin shines once on the shown page and is marked seen (MarkNew); a page it is not on waits", function()
			local r = rig()
			local s = profile("big")
			s.Seen["Skin:" .. SKINS[1].Id] = nil -- on page 1
			s.Seen["Title:" .. TITLES[1]] = nil -- on page 3
			r.Binder:SetState(s)
			r.Binder:PlayEntrance()
			steps(r, 1.2)
			t.expect(count(r.Calls, "MarkNew")).toBe(1)
			t.expect(has(r.Calls, "MarkNew Skin:" .. SKINS[1].Id)).toBe(true)
			r.Binder:GoPage(3)
			steps(r, 0.6)
			t.expect(has(r.Calls, "MarkNew Title:" .. TITLES[1])).toBe(true)
			-- once: back to page 1, no second MarkNew
			r.Binder:GoPage(1)
			steps(r, 0.6)
			t.expect(count(r.Calls, "MarkNew")).toBe(2)
			done(r)
		end)
	end)

	t.describe("the pop-ups (D17, D26, D29, M5-M9)", function()
		t.it("a crate shows only the amounts you can open, centred on the Box, and no CONTENTS (the user, 11-11)", function()
			local r = rig()
			ready(r, "big")
			t.expect(press(r, "Card_Crate:KoiCrate")).toBe(true)
			steps(r, 0.6)
			local p = I(r).Popup
			t.expect(p.Open).toBe(true)
			t.expect(p.Kind).toBe("Crate")
			t.expect(p.Title).toBe("Koi Crate")
			t.expect(p.Owned).toBe("x7")
			t.expect(p.ContentsShown).toBe(false)
			t.expect(table.concat(amounts(r), " ")).toBe("x1 x5 x7")
			-- centred on Box x 304, 24 px apart (the row's middle button's centre = 304)
			local xs = {}
			for _, a in p.Amounts do
				table.insert(xs, a.X)
			end
			t.expect(near(xs[2] + 37.5, 304, 0.6)).toBe(true)
			t.expect(near(xs[2] - xs[1], 99, 0.6)).toBe(true)
			t.expect(press(r, "Contents")).toBe(false)
			-- x1 asks for one
			t.expect(press(r, "Open1")).toBe(true)
			t.expect(has(r.Calls, "Open KoiCrate 1")).toBe(true)
			done(r)
		end)

		t.it("D5 (11-12): with CONTENTS on, a crate's CONTENTS lists the roll's odds per tier (finalTiers) and goes back", function()
			Pages.Contents = true
			local r = rig()
			ready(r, "big")
			t.expect(press(r, "Card_Crate:KoiCrate")).toBe(true)
			steps(r, 0.6)
			t.expect(I(r).Popup.ContentsShown).toBe(true)
			t.expect(press(r, "Contents")).toBe(true)
			steps(r, 0.8)
			local p = I(r).Popup
			t.expect(p.Contents).toBe(true)
			local tiers = Model.finalTiers("KoiCrate", {})
			t.expect(#p.Rows).toBe(#tiers)
			for j, row in tiers do
				t.expect(p.Rows[j].Tier).toBe(row.Label)
				t.expect(p.Rows[j].Chance).toBe(row.Text)
			end
			t.expect(press(r, "Contents")).toBe(true)
			steps(r, 0.6)
			t.expect(I(r).Popup.Contents).toBe(false)
			t.expect(I(r).Popup.Open).toBe(true)
			done(r)
		end)

		t.it("a boost shows its Desc first and USE x5 is five Uses, one per answer, paced after the 3rd", function()
			local r = rig()
			ready(r, "big")
			openOn(r, "Use:CoinBoost")
			local p = I(r).Popup
			t.expect(p.Kind).toBe("Use")
			t.expect(p.Desc).never.toBeNil()
			t.expect(p.Desc[1]).toBe("Doubles coins")
			t.expect(p.DescBox).never.toBeNil()
			t.expect(p.DescBox.X < p.Amounts[1].X).toBe(true)
			t.expect(table.concat(amounts(r), " ")).toBe("x1 x5")
			t.expect(press(r, "Open2")).toBe(true)
			t.expect(count(r.Calls, "Use CoinBoost")).toBe(1)
			for _ = 1, 4 do
				r.Binder:Feedback("Used", "CoinBoost")
				steps(r, 1.2)
			end
			t.expect(count(r.Calls, "Use CoinBoost")).toBe(5)
			r.Binder:Feedback("Used", "CoinBoost")
			steps(r, 0.1)
			t.expect(I(r).Sending).toBeNil()
			done(r)
		end)

		t.it("a skin shows INSPECT + EQUIP (its rarity line, no amounts); INSPECT asks for the try-out room", function()
			local r = rig()
			ready(r, "big")
			local key = "Skin:" .. SKINS[1].Id
			openOn(r, key)
			local p = I(r).Popup
			t.expect(p.Kind).toBe("Skin")
			t.expect(#p.Amounts).toBe(0)
			t.expect(p.Owned).toBeNil()
			t.expect(p.Rarity).never.toBeNil()
			t.expect(string.find(p.Rarity, "\u{00B7}", 1, true) ~= nil).toBe(true)
			t.expect(buttonOf(r, "InspectBtn").Text).toBe("INSPECT")
			t.expect(buttonOf(r, "EquipBtn").Text).toBe("EQUIP")
			t.expect(near(buttonOf(r, "InspectBtn").X, 113, 0.6)).toBe(true)
			t.expect(near(buttonOf(r, "EquipBtn").X, 336, 0.6)).toBe(true)
			t.expect(press(r, "Open1")).toBe(false) -- never a USE for a skin
			t.expect(press(r, "Inspect")).toBe(true)
			t.expect(has(r.Calls, "Inspect Skin " .. SKINS[1].Id)).toBe(true)
			done(r)
		end)

		t.it("the worn skin reads EQUIPPED (dark, no press); EQUIP on another flips both cards at once (optimistic)", function()
			local r = rig()
			ready(r, "big")
			local worn = "Skin:" .. SKINS[2].Id
			openOn(r, worn)
			t.expect(buttonOf(r, "EquipBtn").Text).toBe("EQUIPPED")
			t.expect(buttonOf(r, "EquipBtn").Dark).toBe(true)
			t.expect(press(r, "Equip")).toBe(false)
			r.Binder:CloseCard()
			steps(r, 0.5)
			t.expect(cardOf(r, worn).Subtitle).toBe("Equipped")
			-- a skin of the same gun
			local other = nil
			for i = 1, 20 do
				if i ~= 2 and SKINS[i].ItemId == SKINS[2].ItemId then
					other = SKINS[i]
					break
				end
			end
			if other == nil then
				done(r)
				return
			end
			local key = "Skin:" .. other.Id
			if cardOf(r, key).Page ~= 1 then
				r.Binder:GoPage(cardOf(r, key).Page, true)
			end
			openOn(r, key)
			t.expect(press(r, "Equip")).toBe(true)
			t.expect(has(r.Calls, "Equip Skin " .. other.Id)).toBe(true)
			steps(r, 0.4)
			t.expect(buttonOf(r, "EquipBtn").Text).toBe("EQUIPPED")
			t.expect(cardOf(r, key).Subtitle).toBe("Equipped")
			t.expect(cardOf(r, worn).Subtitle).never.toBe("Equipped")
			-- a state tick before the answer keeps the optimistic look
			r.Binder:SetState(profile("big"))
			steps(r, 0.1)
			t.expect(cardOf(r, key).Subtitle).toBe("Equipped")
			-- EquipRefused rolls it back with a deny + the notice line
			r.Binder:Feedback("EquipRefused", key, "Not owned")
			steps(r, 0.4)
			t.expect(buttonOf(r, "EquipBtn").Text).toBe("EQUIP")
			t.expect(cardOf(r, key).Subtitle).never.toBe("Equipped")
			t.expect(cardOf(r, worn).Subtitle).toBe("Equipped")
			t.expect(I(r).Popup.Notice).toBe("Not owned")
			done(r)
		end)

		t.it("a title shows PREVIEW (client only, 3 s, again restarts) + EQUIP", function()
			local r = rig()
			ready(r, "big")
			local key = "Title:" .. TITLES[2]
			r.Binder:GoPage(cardOf(r, key).Page, true)
			openOn(r, key)
			local p = I(r).Popup
			t.expect(p.Kind).toBe("Title")
			t.expect(buttonOf(r, "InspectBtn").Text).toBe("PREVIEW")
			t.expect(buttonOf(r, "EquipBtn").Text).toBe("EQUIP")
			t.expect(press(r, "Inspect")).toBe(true)
			t.expect(count(r.Calls, "Inspect")).toBe(0)
			t.expect(I(r).Popup.Preview).toBe(true)
			steps(r, 2)
			press(r, "Inspect")
			steps(r, 2)
			t.expect(I(r).Popup.Preview).toBe(true)
			steps(r, 1.2)
			t.expect(I(r).Popup.Preview).toBe(false)
			t.expect(press(r, "Equip")).toBe(true)
			t.expect(has(r.Calls, "Equip Title " .. TITLES[2])).toBe(true)
			r.Binder:Feedback("Equipped", key)
			steps(r, 0.3)
			t.expect(buttonOf(r, "EquipBtn").Text).toBe("EQUIPPED")
			done(r)
		end)

		t.it("closes with X, a tap outside and CloseCard; IsCardOpen is false at once; HandleBack folds then goes Back", function()
			local r = rig()
			ready(r, "big")
			openOn(r, "Crate:KoiCrate")
			t.expect(r.Binder:IsCardOpen()).toBe(true)
			t.expect(r.Binder:CardItem()).toBe("Crate:KoiCrate")
			t.expect(press(r, "Back")).toBe(false) -- the catcher covers it
			t.expect(press(r, "Outside")).toBe(true)
			t.expect(r.Binder:IsCardOpen()).toBe(false)
			steps(r, 0.5)
			openOn(r, "KoiCrate") -- a stack id works too
			t.expect(press(r, "Close")).toBe(true)
			steps(r, 0.5)
			openOn(r, "Crate:CosmicVault")
			r.Binder:CloseCard()
			t.expect(r.Binder:IsCardOpen()).toBe(false)
			steps(r, 0.5)
			t.expect(I(r).Popup.Visible).toBe(false)
			t.expect(r.Binder:HandleBack()).toBe(true)
			t.expect(r.Binder:HandleBack()).toBe(true) -- the fold is running
			steps(r, 1)
			t.expect(count(r.Calls, "Back")).toBe(1)
			done(r)
		end)
	end)

	t.describe("back from the crate frame and the re-flow (D18, D19, M10-M12)", function()
		t.it("comes back with the pop-up still on that crate (PlayEntrance + PunchCount), its count rolled and re-laid", function()
			local r = rig()
			ready(r, "big")
			openOn(r, "Crate:KoiCrate")
			press(r, "Open2")
			r.Binder:Throw("KoiCrate")
			r.Binder:Reset()
			steps(r, 0.2)
			-- while away: 5 opened, 2 left
			r.Binder:SetState(profile("big", { Crates = { CosmicVault = 12, KoiCrate = 2, NeonArcade = 3, StreetPaint = 1 } }))
			r.Binder:PlayEntrance()
			r.Binder:PunchCount("KoiCrate")
			steps(r, DT)
			t.expect(I(r).Moment).toBe("Return")
			t.expect(I(r).Popup.Open).toBe(true)
			t.expect(I(r).Popup.Key).toBe("Crate:KoiCrate")
			t.expect(I(r).Popup.Owned).toBe("x7")
			steps(r, 0.5)
			t.expect(I(r).Popup.Owned).toBe("x2")
			t.expect(table.concat(amounts(r), " ")).toBe("x1 x2")
			done(r)
		end)

		t.it("a stack running out on a page boundary: the pop-up closes, the card leaves, the next page's first card slides in, page 2 closes", function()
			local r = rig()
			-- 16 things: 7 stacks + 9 skins = 15 on page 1 + 1 on page 2
			local s = profile("small")
			for i = 7, 9 do
				local sk = SKINS[i]
				s.Skins[sk.Id] = { SkinId = sk.Id, ItemId = sk.ItemId, AcquiredAt = NOW - i }
				s.Seen["Skin:" .. sk.Id] = true
			end
			r.Binder:SetState(s)
			r.Binder:PlayEntrance()
			steps(r, 1)
			t.expect(I(r).Pages).toBe(2)
			local last = I(r).Cards[16].Key
			t.expect(cardOf(r, last).Page).toBe(2)
			openOn(r, "Crate:StreetPaint")
			press(r, "Open1")
			r.Binder:Throw("StreetPaint")
			r.Binder:Reset()
			steps(r, 0.2)
			local s2 = table.clone(s)
			s2.Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3 }
			r.Binder:SetState(s2)
			r.Binder:PlayEntrance()
			r.Binder:PunchCount("StreetPaint")
			-- page 2's card comes in from the band's RIGHT edge, never across the rows (review 3)
			t.expect(stepUntil(r, 2, function()
				local c = cardOf(r, last)
				return c ~= nil and c.Page == 1
			end)).toBe(true)
			local startX = cardOf(r, last).Box.X
			steps(r, 2)
			t.expect(startX > cardOf(r, last).Box.X + 100).toBe(true)
			t.expect(I(r).Popup.Open).toBe(false)
			t.expect(cardOf(r, "Crate:StreetPaint")).toBeNil()
			t.expect(#I(r).Cards).toBe(15)
			t.expect(cardOf(r, last).Page).toBe(1)
			t.expect(cardOf(r, last).Slot).toBe(14)
			t.expect(I(r).Pages).toBe(1)
			t.expect(I(r).Pager.Text).toBe("1/1")
			t.expect(I(r).Pager.Arrows).toBe(false)
			done(r)
		end)

		t.it("on the last page when it closes, the strip moves back to the new last page", function()
			local r = rig()
			local s = profile("small")
			for i = 7, 9 do
				local sk = SKINS[i]
				s.Skins[sk.Id] = { SkinId = sk.Id, ItemId = sk.ItemId, AcquiredAt = NOW - i }
				s.Seen["Skin:" .. sk.Id] = true
			end
			r.Binder:SetState(s)
			r.Binder:PlayEntrance()
			steps(r, 1)
			press(r, "Next")
			steps(r, 0.5)
			t.expect(I(r).Page).toBe(2)
			local s2 = table.clone(s)
			s2.Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3 }
			r.Binder:SetState(s2) -- on screen: M11
			steps(r, 1.5)
			t.expect(I(r).Pages).toBe(1)
			t.expect(I(r).Page).toBe(1)
			t.expect(I(r).Strip.Moving).toBe(false)
			done(r)
		end)
	end)

	t.describe("the empty state and the shop buttons (D21, D22)", function()
		t.it("shows the one line + SHOP (no title) on page 1/1 with its wells; SHOP and the gem + open the Shop at Gems, the coin + at Coins", function()
			local r = rig()
			r.Binder:SetState(profile("stacks", { Crates = {}, Consumables = {} }))
			r.Binder:PlayEntrance()
			steps(r, 1)
			local i = I(r)
			t.expect(#i.Cards).toBe(0)
			t.expect(i.Empty).never.toBeNil()
			t.expect(i.Empty.Title).toBeNil()
			t.expect(i.Empty.Sub).toBe("Open crates and play Missions to fill it")
			t.expect(i.Pager.Text).toBe("1/1")
			t.expect(i.Wells.Shown).toBe(i.PerPage)
			t.expect(press(r, "Shop")).toBe(true)
			t.expect(has(r.Calls, "Shop Gems")).toBe(true)
			t.expect(press(r, "CoinsPlus")).toBe(true)
			t.expect(has(r.Calls, "Shop Coins")).toBe(true)
			t.expect(press(r, "GemsPlus")).toBe(true)
			t.expect(count(r.Calls, "Shop Gems")).toBe(2)
			done(r)
		end)

		t.it("without the new actions, EQUIP / INSPECT / + / SHOP say Soon! and call nothing", function()
			local r = rig({ Equip = false, Inspect = false, Shop = false })
			ready(r, "big")
			t.expect(press(r, "CoinsPlus")).toBe(true)
			openOn(r, "Skin:" .. SKINS[1].Id)
			t.expect(press(r, "Inspect")).toBe(true)
			t.expect(press(r, "Equip")).toBe(true)
			t.expect(count(r.Calls, "Shop")).toBe(0)
			t.expect(count(r.Calls, "Equip")).toBe(0)
			t.expect(count(r.Calls, "Inspect")).toBe(0)
			done(r)
		end)
	end)

	t.describe("gamepad (D27)", function()
		t.it("the default is page 1's first card; a pop-up's is x1 (a stack) or EQUIP (a skin)", function()
			local r = rig()
			r.Binder:SetDevice("Gamepad")
			ready(r, "big")
			local d = r.Binder:GetDefault()
			t.expect(d ~= nil and d.Name).toBe("Card_Crate:CosmicVault")
			openOn(r, "Crate:KoiCrate")
			t.expect(r.Binder:GetDefault().Name).toBe("Open1")
			r.Binder:CloseCard()
			steps(r, 0.5)
			openOn(r, "Skin:" .. SKINS[1].Id)
			t.expect(r.Binder:GetDefault().Name).toBe("EquipBtn")
			done(r)
		end)
	end)

	t.describe("no dead buttons", function()
		t.it("every button that shows does something (a call, the pop-up, a page turn, a notice or Soon!)", function()
			local r = rig()
			ready(r, "big")
			-- the board
			for _, name in { "Next", "Prev", "CoinsPlus", "GemsPlus" } do
				steps(r, 0.5)
				t.expect(press(r, name)).toBe(true)
			end
			steps(r, 0.5)
			r.Binder:GoPage(1, true)
			steps(r, 0.1)
			for _, key in visibleKeys(r) do
				t.expect(press(r, "Card_" .. key)).toBe(true)
				steps(r, 0.4)
				local p = I(r).Popup
				for _, b in p.Buttons do
					if not b.Dark then
						local name = if b.Kind == "Open" then b.Name elseif b.Kind == "Inspect" then "Inspect" elseif b.Kind == "Equip" then "Equip" else b.Name
						local before = #r.Calls
						local ok = press(r, name)
						t.expect(ok or #r.Calls > before).toBe(true)
						-- free any request it started
						r.Binder:Feedback("OpenRefused", "x")
						r.Binder:Feedback("UseRefused", "x")
						steps(r, 0.1)
					end
				end
				if r.Binder:IsCardOpen() then
					press(r, "Close")
				end
				steps(r, 0.5)
			end
			t.expect(press(r, "Back")).toBe(true)
			done(r)
		end)
	end)

	t.describe("lifecycle", function()
		t.it("Reset keeps the pop-up on its card for the return; a fresh entrance starts closed on page 1; Destroy cleans up", function()
			local r = rig()
			ready(r, "big")
			press(r, "Next")
			steps(r, 0.5)
			openOn(r, I(r).Cards[16].Key)
			r.Binder:Reset()
			steps(r, 0.1)
			t.expect(I(r).Popup.Open).toBe(true)
			r.Binder:PlayEntrance()
			steps(r, 0.5)
			t.expect(I(r).Popup.Open).toBe(false)
			t.expect(I(r).Page).toBe(1) -- D14
			r.Binder:Destroy()
			local runtime = 0
			for _, d in r.Pages:GetDescendants() do
				if d:GetAttribute(Binder.RuntimeAttribute) == true then
					runtime += 1
				end
			end
			t.expect(runtime).toBe(0)
			t.expect(r.Pages.Visible).toBe(false)
			t.expect((r.Gui:FindFirstChild("Screen") :: GuiObject).Visible).toBe(true)
			r.Folder:Destroy()
		end)
	end)

	t.describe("review fixes (2026-11-12)", function()
		t.it("a pad turn keeps the card the pad lands on Visible (transparent, not pressable) so the selection moves at once (1)", function()
			local r = rig()
			r.Binder:SetDevice("Gamepad")
			ready(r, "big")
			-- LB / RB: the pad goes to the next page's card at the same place, Visible from the turn's first frame
			r.Binder:CycleTab(1)
			local pad = I(r).Pad
			t.expect(pad).never.toBeNil()
			local focus = pad.FocusObject
			t.expect(focus ~= nil and focus.Name).toBe("Card_" .. I(r).Cards[16].Key)
			t.expect(focus.Visible).toBe(true)
			local key = string.sub(focus.Name, 6)
			t.expect(cardOf(r, key).Alpha < 0.01).toBe(true)
			t.expect(press(r, "Card_" .. key)).toBe(false)
			steps(r, 0.5)
			t.expect(I(r).Page).toBe(2)
			t.expect(focus.Visible).toBe(true)
			-- past a row's last card: the page turns and the pad lands on that row's first card, Visible at once
			local btn = r.Binder:_padEdge(1, 0)
			t.expect(btn ~= nil and btn.Visible).toBe(true)
			steps(r, 0.5)
			t.expect(I(r).Page).toBe(3)
			done(r)
		end)

		t.it("after a wrap, a page added while away keeps the return on the crate's page under its pop-up (2)", function()
			local r = rig()
			local s = profile("big")
			for i = 4, 6 do
				s.Titles[TITLES[i]] = nil
			end
			r.Binder:SetState(s)
			r.Binder:PlayEntrance()
			steps(r, 1)
			t.expect(I(r).Pages).toBe(2)
			r.Binder:CycleTab(1)
			steps(r, 0.5)
			r.Binder:CycleTab(1) -- wraps back to page 1
			steps(r, 0.5)
			t.expect(I(r).Page).toBe(1)
			openOn(r, "Crate:KoiCrate")
			press(r, "Open1")
			r.Binder:Throw("KoiCrate")
			r.Binder:Reset()
			steps(r, 0.2)
			-- the crate gave a skin: 31 things = 3 pages while away
			local s2 = profile("big", { Crates = { CosmicVault = 12, KoiCrate = 6, NeonArcade = 3, StreetPaint = 1 } })
			for i = 4, 6 do
				s2.Titles[TITLES[i]] = nil
			end
			local sk = SKINS[21]
			s2.Skins[sk.Id] = { SkinId = sk.Id, ItemId = sk.ItemId, AcquiredAt = NOW + 1 }
			s2.Seen["Skin:" .. sk.Id] = true
			r.Binder:SetState(s2)
			r.Binder:PlayEntrance()
			r.Binder:PunchCount("KoiCrate")
			steps(r, 1)
			local i = I(r)
			t.expect(i.Pages).toBe(3)
			t.expect(i.Page).toBe(1)
			t.expect(i.Popup.Open).toBe(true)
			t.expect(i.Popup.Key).toBe("Crate:KoiCrate")
			t.expect(i.Pager.Text).toBe("1/3")
			t.expect(i.Strip.Moving).toBe(false)
			t.expect(cardOf(r, "Crate:KoiCrate").Visible).toBe(true)
			done(r)
		end)

		t.it("a second finger never takes the strip over: the first finger's release still lets go (4)", function()
			local r = rig()
			ready(r, "big")
			local function touch(x: number, y: number): any
				return { Position = Vector3.new(x, y, 0), UserInputState = Enum.UserInputState.Begin, UserInputType = Enum.UserInputType.Touch }
			end
			local f1 = touch(900, 500)
			r.Binder:_touchBegan(f1)
			f1.UserInputState = Enum.UserInputState.Change
			f1.Position = Vector3.new(860, 500, 0) -- past the slop: the strip follows from here
			r.Binder:_touchMoved(f1)
			f1.Position = Vector3.new(700, 500, 0)
			r.Binder:_touchMoved(f1)
			steps(r, DT)
			t.expect(I(r).Strip.Drag < -100).toBe(true)
			local f2 = touch(1200, 600)
			r.Binder:_touchBegan(f2)
			f2.UserInputState = Enum.UserInputState.End
			r.Binder:_touchEnded(f2)
			t.expect(I(r).Strip.Drag < -100).toBe(true) -- still the first finger's
			f1.UserInputState = Enum.UserInputState.End
			r.Binder:_touchEnded(f1)
			t.expect(I(r).Strip.Drag).toBe(0)
			steps(r, 0.6)
			t.expect(I(r).Strip.Moving).toBe(false)
			done(r)
		end)

		t.it("a stack refilled before it leaves stays, and running out again leaves again (7a)", function()
			local r = rig()
			ready(r, "big")
			local out = profile("big", { Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3 } }) -- Street Paint ran out
			r.Binder:SetState(out)
			steps(r, DT)
			t.expect(cardOf(r, "Crate:StreetPaint")).never.toBeNil() -- x0, its leave pending
			r.Binder:SetState(profile("big")) -- refilled before it left
			steps(r, 1)
			local c = cardOf(r, "Crate:StreetPaint")
			t.expect(c).never.toBeNil()
			t.expect(c and c.Count).toBe("x1")
			r.Binder:SetState(out)
			steps(r, 1.5)
			t.expect(cardOf(r, "Crate:StreetPaint")).toBeNil()
			done(r)
		end)

		t.it("every title is measured once in the background as soon as the state has it, so its font is loaded before it shows", function()
			local r = rig()
			ready(r, "big")
			local n = 0
			for _ in r.Binder._warmed do
				n += 1
			end
			t.expect(n).toBe(6)
			r.Binder:SetState(profile("big", { Coins = COINS + 1 }))
			local m = 0
			for _ in r.Binder._warmed do
				m += 1
			end
			t.expect(m).toBe(6) -- once each
			done(r)
		end)

		t.it("a wheel notch turns from either path even with the action bound, and one notch through both turns once (live playtest)", function()
			local r = rig()
			ready(r, "big")
			-- live, the ContextActionService action is bound; over a card only UserInputService.InputChanged sees the notch
			r.Binder._wheelBound = true
			t.expect(r.Binder:_wheelInput(-1)).toBe(true)
			t.expect(r.Binder:_wheelInput(-1)).toBe(false) -- the same notch through the other path
			steps(r, 0.5)
			t.expect(I(r).Page).toBe(2)
			-- never while a pop-up is open, and nothing once the screen has gone (Reset)
			openOn(r, "Crate:KoiCrate")
			t.expect(r.Binder:_wheelInput(-1)).toBe(false)
			r.Binder:CloseCard()
			steps(r, 0.5)
			r.Binder:Reset()
			t.expect(r.Binder:_wheelInput(-1)).toBe(false)
			r.Binder._wheelBound = false
			done(r)
		end)
	end)

	t.describe("the template (CONTRACT §3)", function()
		local frame, where = source()
		t.it("holds the §3 names the binder touches (" .. where .. ")", function()
			local root = frame or pagesClone()
			for _, path in {
				"Background",
				"Board.Band",
				"Board.Pager.PrevBtn",
				"Board.Pager.NextBtn",
				"Board.Pager.Count.Clip.LabelA",
				"Board.Left.BackBtn",
				"Board.Right.Coins.Amount",
				"Board.Right.Gems.Amount",
				"Board.Popup.Box",
				"Board.Popup.CloseBtn",
				"Board.Popup.Title",
				"Board.Popup.Art",
				"Board.Popup.ArtView",
				"Board.Popup.Owned",
				"Board.Popup.Rarity",
				"Board.Popup.Desc",
				"Board.Popup.InspectBtn",
				"Board.Popup.EquipBtn",
				"Board.Popup.Open1",
				"Board.Empty.Sub",
				"Board.Empty.ShopBtn",
				"Templates.Card.Body",
				"Templates.Card.Count.Clip.LabelA",
				"Templates.Well",
			} do
				t.expect(find(root, path) ~= nil and path or ("missing " .. path)).toBe(path)
			end
			t.expect(find(root, "Board.Empty.Title")).toBeNil()
			-- the card's selected picture: SelectedArt (CONTRACT §9 00:3xZ; "Selected" until the template is renamed)
			t.expect((find(root, "Templates.Card.SelectedArt") or find(root, "Templates.Card.Selected")) ~= nil).toBe(true)
			if frame == nil then
				root:Destroy()
			end
		end)
	end)
end

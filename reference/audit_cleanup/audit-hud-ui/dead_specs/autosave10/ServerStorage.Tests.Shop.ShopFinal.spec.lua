--!strict
--[[
	Shop/ShopFinal (Shop build 2026-11-04, session shop-screen; reference/shop/build/CONTRACT.md §4.2, PLAN.md §5 / §6):
	the FinalShop binder LobbyController.Screens.ShopFinal on a non-Archivable clone of the template
	(StarterGui.UI.Drafts.WeaponShopScreen_Final; until shop-import's template exists, ShopFinal.StandIn's code-built
	CONTRACT §3 tree), parked in a non-Archivable ServerStorage folder (Edit mode: nothing is drawn, nothing stays), with
	the real ShopLayout (viewport forced to 1920 x 1080: the Board mode) and ShopInk (seeded), and a fake ShopController
	(no remotes, no LobbyController). The binder's clock only moves with Step(dt), so every check is deterministic.
	Covers: the V1 API + the binder's own; M1 open values (the Featured slide, the 3,600 tag's tip and strike, the cards'
	stagger, the end at rest); the click rule D7 (turn, SelectedFace, dimmed label, the stamp) -> Prompt -> Cancelled /
	Granted (✓ OWNED) / Failed / timeout; a pack's gems (fifths, held total, "+N"); SOON's shake (M5); hover / press
	(M2 / M3); the timers' roll (M6); the daily flip (M7); PointAtPacks (M8); HandleBack -> M9 -> actions.Back once; the
	gamepad graph and ring (M12); counters (E7) and the Toast; the no-wipe open; Destroy; the template untouched.
	Run: Filter = "Shop/ShopFinal". Owner: shop-screen (reference/shop/build/screen/CHANGES.md).
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Screens = Controllers.LobbyController.Screens
local ShopFinal = require(Screens.ShopFinal) :: any
local StandIn = require(Screens.ShopFinal.StandIn) :: any
local ShopMotion = require(Screens.ShopFinal.ShopMotion) :: any
local Dispatcher = require(Screens.WeaponShopScreen) :: any
local T = ShopMotion.T
local O = T.Open

local FOLDER = "ShopFinalSpec"
local START = O.Start

type Rig = { B: any, Gui: ScreenGui, Folder: Folder, Calls: { string }, Ctl: any, Backs: { number } }

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

-- the template: the live UI.WeaponShopScreen once it is the Final design (the lead's swap), else the draft
-- Drafts.WeaponShopScreen_Final, else nil (the specs then bind ShopFinal.StandIn's code-built tree)
local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("WeaponShopScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "ShopFinal" then
		return live
	end
	return StandIn.template()
end

local function freshGui(standIn: boolean?): ScreenGui
	local source = if standIn then nil else template()
	if source ~= nil then
		local copy = source:Clone()
		copy.Archivable = false
		return copy
	end
	return StandIn.build()
end

-- one design px in the Scale of `part`'s parent on `axis`, as the binder converts it: Studio lays this ServerStorage
-- clone out too (against the Edit viewport, not the forced 1920 x 1080), so a drawn parent converts over its drawn
-- size at ShopLayout's Px; an undrawn one over its authored design size (`design` px)
local function perPx(b: any, part: GuiObject, axis: string, design: number): number
	local drawn = (part.Parent :: GuiObject).AbsoluteSize
	if drawn.X > 1 and drawn.Y > 1 then
		return b:_px() / (if axis == "X" then drawn.X else drawn.Y)
	end
	return 1 / design
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function count(list: { string }, value: string): number
	local n = 0
	for _, v in list do
		if v == value then
			n += 1
		end
	end
	return n
end

-- a PriceView as the controller builds it: "✓ OWNED" / "SOON" texts for those states
local function pv(text: string, state: string?): { [string]: any }
	local s = state or "Buy"
	return { Text = if s == "Owned" then "✓ OWNED" elseif s == "Soon" then "SOON" else text, State = s }
end

-- the ShopView of CONTRACT §5.2 (overrides: Day, Refresh, Ends, DealNames, FeaturedState, DealStates)
local function view(o: { [string]: any }?): { [string]: any }
	local x = o or {}
	local states = x.DealStates or {}
	local names = x.DealNames or { "KOI AK", "BUB. GUM BOB", "INK PISTOL" }
	return {
		Day = x.Day or 20000,
		Featured = {
			Key = "Featured",
			Title = "TEST BUNDLE",
			Subtitle = "KOI AK + INK PISTOL",
			Rarity = "LIMITED",
			Includes = "INCLUDES 2 WEAPON SKINS",
			EndsText = x.Ends or "ENDS IN 99D 23H",
			OldPrice = "R$ 1,149",
			Discount = "-30%",
			Price = pv("R$ 799", x.FeaturedState),
		},
		Deals = {
			{ Key = "Deal1", Id = "D1", Name = names[1], Sub = "WEAPON SKIN", Tag = "EPIC", Price = pv("R$ 149", states.Deal1) },
			{ Key = "Deal2", Id = "D2", Name = names[2], Sub = "BUNDLE", Tag = nil, Price = pv("R$ 199", states.Deal2 or "Soon") },
			{ Key = "Deal3", Id = "D3", Name = names[3], Sub = "WEAPON SKIN", Tag = "NEW", Price = pv("R$ 249", states.Deal3) },
		},
		Packs = {
			{ Key = "Pack1", Id = "Gems500", Name = "500 Gems", Sub = "Currency", Tag = nil, Gems = 500, Price = pv("R$ 99") },
			{ Key = "Pack2", Id = "Gems1200", Name = "1,200 Gems", Sub = "+20% BONUS", Tag = "POPULAR", Gems = 1200, Price = pv("R$ 219") },
			{ Key = "Pack3", Id = "Gems3000", Name = "3,000 Gems", Sub = "+50% BONUS", Tag = "BEST VALUE", Gems = 3000, Price = pv("R$ 479") },
		},
		RefreshText = x.Refresh or "REFRESH IN 5H 12M",
		Coins = 143879,
		Gems = 0,
		Badge = 0,
	}
end

-- a fake ShopController: Bind returns the actions and feeds the view at once (as the real one); OnBuy answers like it
local function controller(calls: { string }): any
	local ctl: any = { Prompt = false, States = { Deal2 = "Soon" }, AutoPrompt = true }
	function ctl.Bind(_self: any, binder: any)
		ctl.Binder = binder
		local actions = {
			OnBuy = function(key: string)
				table.insert(calls, "OnBuy " .. key)
				local state = ctl.States[key] or "Buy"
				if state == "Soon" then
					binder:Purchase(key, "Soon", { Text = "Coming soon" })
				elseif state == "Owned" then
					binder:Notice("You own this already", nil)
				elseif ctl.AutoPrompt then
					binder:Purchase(key, "Prompt", { Kind = "Deal", Studio = true })
				end
			end,
			OnInspect = function(key: string)
				table.insert(calls, "OnInspect " .. key)
			end,
			OnPlus = function(which: string?)
				table.insert(calls, "OnPlus " .. tostring(which))
				binder:PointAtPacks()
			end,
			OnBack = function(): boolean
				table.insert(calls, "OnBack")
				return ctl.Prompt == true
			end,
		}
		binder:SetActions(actions)
		binder:SetShop(view())
		binder:SetCounters(143879, 0)
		return actions
	end
	return ctl
end

local function rig(options: { [string]: any }?): Rig
	local o = options or {}
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = freshGui(o.StandIn)
	gui.Archivable = false
	gui.Parent = folder
	local calls: { string } = {}
	local backs = { 0 }
	local ctl = if o.NoController then false else controller(calls)
	local binder = ShopFinal.new(gui, {
		ShopController = ctl,
		Device = o.Device or "MouseKeyboard",
		Viewport = Vector2.new(1920, 1080),
		Seed = 7,
		NoWipe = o.NoWipe,
	}, {
		Back = function()
			backs[1] += 1
		end,
	})
	return { B = binder, Gui = gui, Folder = folder, Calls = calls, Ctl = ctl, Backs = backs }
end

local function done(r: Rig)
	r.B:Destroy()
	r.Folder:Destroy()
end

-- steps the clock by exactly `seconds` (in equal steps of at most 0.05 s)
local function step(b: any, seconds: number)
	if seconds <= 0 then
		return
	end
	local n = math.max(1, math.ceil(seconds / 0.05 - 1e-9))
	for _ = 1, n do
		b:Step(seconds / n)
	end
end

-- the shown Shop: Open + PlayIntro, then the whole open played
local function opened(options: { [string]: any }?): Rig
	local r = rig(options)
	r.B:Open({ Data = { Coins = 143879, Gems = 0 } })
	r.B:PlayIntro()
	step(r.B, START + O.FocusRing.Delay + 1)
	return r
end

local function look(r: Rig, key: string): any
	return r.B:Inspect().Looks[key]
end

local function price(r: Rig, key: string): any
	if key == "Featured" then
		return find(r.Gui, "Screen.Board.Featured.Price.BuyBtn")
	end
	local row = if string.sub(key, 1, 4) == "Deal" then "DailyDeals" else "CurrencyPacks"
	return find(r.Gui, "Screen.Board." .. row .. ".Card" .. string.sub(key, -1) .. ".BuyBtn")
end

-- how often the binder called ShopInk:<name> (its own count: ShopInk's log is capped)
local function inkCalls(r: Rig, name: string): number
	return r.B:Inspect().Calls["Ink" .. name] or 0
end

return function(t: TestKit.Context)
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("binding", function()
		t.it("binds the template with the whole V1 API and its own, the controller bound", function()
			local r = rig()
			local b = r.B
			local info = b:Inspect()
			t.expect(info.Design).toBe("Final")
			t.expect(info.Version).toBe("ShopFinal")
			t.expect(b.Gui).toBe(r.Gui)
			t.expect(b.Preview).toBeNil()
			for _, name in { "Open", "Refresh", "SelectTab", "CycleTab", "CycleSkin", "Select", "GetSelection", "Step", "Notice", "SetInkColor", "GetDefault", "Inspect", "Destroy", "PlayIntro", "PlayClose", "HandleBack", "SetShop", "SetCounters", "Purchase", "PointAtPacks", "SetDevice", "Refit", "SetActions" } do
				t.expect(type(b[name])).toBe("function")
			end
			t.expect(b:CycleSkin()).toBe(false)
			t.expect(b:GetSelection()).toBeNil()
			b:SelectTab("Rifles")
			b:CycleTab(1)
			b:Select("InkAK", nil)
			b:SetInkColor(Color3.new(1, 0, 0))
			t.expect(b:GetDefault()).toBe(price(r, "Featured"))
			t.expect(info.Controller).toBe(true)
			t.expect(info.Actions).toEqual({ "OnBack", "OnBuy", "OnInspect", "OnPlus" })
			t.expect(info.LayoutReal).toBe(true)
			t.expect(info.InkReal).toBe(true)
			t.expect(info.Layout.Mode).toBe("Board")
			done(r)
		end)

		t.it("SetShop at bind fills every text and price at once (hidden: no motion)", function()
			local r = rig()
			local info = r.B:Inspect()
			t.expect(info.Featured.Title).toBe("TEST BUNDLE")
			t.expect(info.Featured.OldPrice).toBe("R$ 1,149")
			t.expect(info.Featured.Ends).toBe("ENDS IN 99D 23H")
			t.expect(info.Deals[1].Name).toBe("KOI AK")
			t.expect(info.Deals[1].Tag).toBe("EPIC")
			t.expect(info.Deals[2].Tag).toBeNil()
			t.expect(info.Packs[3].Tag).toBe("BEST VALUE")
			t.expect(info.Looks.Deal1.Text).toBe("R$ 149")
			t.expect(info.Prices.Deal2).toBe("Soon")
			t.expect(info.Looks.Deal2.Dark).toBe(1)
			t.expect(info.Looks.Deal2.StateText).toBe("SOON")
			t.expect(info.Refresh).toBe("REFRESH IN 5H 12M")
			t.expect(info.Coins).toBe("143,879")
			t.expect(info.Gems).toBe("0")
			t.expect(info.Rolling.Refresh).toBe(false)
			done(r)
		end)

		t.it("the dispatcher picks ShopFinal for the template; the StandIn binds too", function()
			local r = rig()
			t.expect(Dispatcher.designOf(r.Gui)).toBe("Final")
			done(r)
			local s = rig({ StandIn = true })
			t.expect(s.B:Inspect().Design).toBe("Final")
			s.B:Open({})
			s.B:PlayIntro()
			step(s.B, 1.2)
			t.expect(s.B:Inspect().Phase).toBe("Shown")
			done(s)
		end)
	end)

	t.describe("M1 open", function()
		t.it("Open alone leaves the rest look; PlayIntro hides everything at once (no frame of the rest look)", function()
			local r = rig()
			local b = r.B
			b:Open({ Data = { Coins = 1, Gems = 2 } })
			local rest = b:Inspect()
			t.expect(rest.Phase).toBe("Shown")
			t.expect(rest.Alphas.Featured).toBe(1)
			t.expect(rest.Alphas.Board).toBe(1)
			b:PlayIntro()
			local closed = b:Inspect()
			t.expect(closed.Phase).toBe("Opening")
			t.expect(closed.Alphas.Featured).toBe(0)
			t.expect(closed.Deals[1].Alpha).toBe(0)
			t.expect(closed.Packs[3].Alpha).toBe(0)
			t.expect(closed.Featured.OldRotation).toBeCloseTo(0, 1e-3)
			t.expect(closed.Featured.StrikeScale).toBeCloseTo(0, 1e-6)
			t.expect(closed.Intro.NoWipe).toBe(false)
			t.expect(closed.Alphas.Background).toBe(1) -- the wipe covered the open: the background is up already
			done(r)
		end)

		t.it("the Featured card slides in from -70 px (0.22 s Cubic Out) and fades in 0.16 s", function()
			local r = rig()
			local b = r.B
			b:Open({})
			b:PlayIntro()
			local featured = find(r.Gui, "Screen.Board.Featured")
			local restX = b:_rest(featured).X.Scale
			local perX = perPx(b, featured, "X", 1920)
			t.expect(featured.Position.X.Scale).toBeCloseTo(restX - 70 * perX, 1e-5)
			step(b, START + O.FeaturedSlide.Time / 2)
			local half = ShopMotion.ease(O.FeaturedSlide, 0.5)
			t.expect(featured.Position.X.Scale).toBeCloseTo(restX - 70 * (1 - half) * perX, 1e-4)
			step(b, O.FeaturedSlide.Time / 2 + 0.01)
			t.expect(featured.Position.X.Scale).toBeCloseTo(restX, 1e-6)
			t.expect(b:Inspect().Alphas.Featured).toBeCloseTo(1, 1e-4)
			done(r)
		end)

		t.it("the 3,600 tag tips 0 -> -8 (0.22 s Back Out, past -8 on the way) and its strike draws across from +0.33", function()
			local r = rig()
			local b = r.B
			b:Open({})
			b:PlayIntro()
			local strike = find(r.Gui, "Screen.Board.Featured.Price.OldPrice.Strike")
			local _, strikeSize = b:_rest(strike)
			local restW = strikeSize.X.Scale -- the rest Size: the strike draws across (Size.X 0 -> 1)
			step(b, START + O.OldTilt.Delay)
			t.expect(b:Inspect().Featured.OldRotation).toBeCloseTo(0, 0.05)
			step(b, O.OldTilt.Time * 0.6)
			t.expect(b:Inspect().Featured.OldRotation).toBeLessThan(-8) -- Back Out overshoots the corner a little
			step(b, O.OldTilt.Time * 0.4 + 0.01)
			t.expect(b:Inspect().Featured.OldRotation).toBeCloseTo(-8, 1e-3)
			t.expect(b:Inspect().Featured.StrikeScale).toBeGreaterThan(0)
			step(b, O.Strike.Delay + O.Strike.Time - O.OldTilt.Delay - O.OldTilt.Time)
			t.expect(b:Inspect().Featured.StrikeScale).toBeCloseTo(restW, 1e-6)
			done(r)
		end)

		t.it("the deals drop in 35 ms apart (Y -14 px), each face settles (-4, -4) and its item pops 0.8 -> 1", function()
			local r = rig()
			local b = r.B
			b:Open({})
			b:PlayIntro()
			local card1 = find(r.Gui, "Screen.Board.DailyDeals.Card1")
			local face1 = card1.Face
			local item1 = face1.Item
			local restY = b:_rest(card1).Y.Scale
			step(b, START + O.CardDelays.DailyDeals)
			local parentH = card1.Parent.Size.Y.Scale * 1080 -- DailyDeals' design height
			t.expect(card1.Position.Y.Scale).toBeCloseTo(restY - 14 * perPx(b, card1, "Y", parentH), 1e-4)
			t.expect(item1.Pose.Scale).toBeCloseTo(0.8, 1e-3)
			step(b, 0.05)
			local info = b:Inspect()
			t.expect(info.Deals[1].Alpha).toBeGreaterThan(info.Deals[2].Alpha)
			t.expect(info.Deals[2].Alpha).toBeGreaterThan(info.Deals[3].Alpha)
			t.expect(info.Packs[1].Alpha).toBe(0) -- the packs start at +0.24
			local faceRest = b:_rest(face1)
			t.expect(face1.Position.X.Scale).toBeLessThan(faceRest.X.Scale) -- still settling from (-4, -4)
			step(b, 1)
			t.expect(card1.Position.Y.Scale).toBeCloseTo(restY, 1e-6)
			t.expect(face1.Position).toBe(faceRest)
			t.expect(item1.Pose.Scale).toBeCloseTo(1, 1e-4)
			done(r)
		end)

		t.it("the open ends at rest: every branch at alpha 1, offsets gone, the price flat, the old price at -8", function()
			local r = opened()
			local info = r.B:Inspect()
			t.expect(info.Phase).toBe("Shown")
			t.expect(info.Intro.Playing).toBe(false)
			t.expect(info.Intro.End).toBeCloseTo(0.61, 0.02)
			t.expect(info.Alphas.Board).toBe(1)
			t.expect(info.Alphas.Featured).toBe(1)
			for i = 1, 3 do
				t.expect(info.Deals[i].Alpha).toBe(1)
				t.expect(info.Packs[i].Alpha).toBe(1)
			end
			t.expect(info.Featured.OldRotation).toBeCloseTo(-8, 1e-3)
			local source = template() or r.Gui
			local authored = find(source, "Screen.Board.Featured")
			t.expect(find(r.Gui, "Screen.Board.Featured").Position).toBe(authored.Position)
			for _, key in { "Featured", "Deal1", "Deal3", "Pack1", "Pack2", "Pack3" } do
				t.expect(look(r, key).Turn).toBeCloseTo(0, 1e-4)
				t.expect(look(r, key).Scale).toBeCloseTo(1, 1e-4)
				t.expect(look(r, key).SelectedFace).toBeCloseTo(1, 1e-4)
			end
			t.expect(inkCalls(r, "Open")).toBe(1)
			t.expect(inkCalls(r, "Sticker")).toBe(1)
			t.expect(info.Ring.Visible).toBe(false) -- mouse: no ring
			done(r)
		end)

		t.it("without a wipe (UiScreens' Pop still running) PlayIntro stops the Pop and fades the background in", function()
			local Transitions = require(Controllers.UiScreens.Transitions) :: any
			local r = rig()
			local b = r.B
			b:Open({})
			Transitions.Play(r.Gui, "Pop", "In", 0.3)
			t.expect(Transitions.IsRunning(r.Gui)).toBe(true)
			b:PlayIntro()
			t.expect(Transitions.IsRunning(r.Gui)).toBe(false)
			t.expect(Transitions.GetVisibility(r.Gui)).toBe(1)
			local info = b:Inspect()
			t.expect(info.Intro.NoWipe).toBe(true)
			t.expect(info.Alphas.Background).toBe(0)
			step(b, START + O.Background.Time)
			t.expect(b:Inspect().Alphas.Background).toBeCloseTo(1, 1e-4)
			done(r)
		end)
	end)

	t.describe("click rule (D7) and purchases (M4)", function()
		t.it("a click turns the price into SelectedBuy (-2.15), dims its label to 45 %, stamps its splat, asks to buy", function()
			local r = opened()
			local b = r.B
			local stamps = inkCalls(r, "Stamp")
			b:_activate("Deal1")
			t.expect(has(r.Calls, "OnBuy Deal1")).toBe(true)
			local info = b:Inspect()
			t.expect(info.Purchase.Key).toBe("Deal1")
			t.expect(info.Purchase.Phase).toBe("Prompt")
			t.expect(info.Selected).toBe("Deal1")
			t.expect(inkCalls(r, "Stamp")).toBe(stamps + 1)
			t.expect(inkCalls(r, "Press")).toBeGreaterThan(0)
			step(b, T.Select.Turn.Time)
			t.expect(look(r, "Deal1").Turn).toBeCloseTo(T.Select.Turn.To, 1e-3)
			t.expect(look(r, "Deal1").SelectedFace).toBeCloseTo(0, 1e-3)
			t.expect(look(r, "Deal1").LabelTransparency).toBeCloseTo(1 - T.Buy.Dim.To, 1e-3)
			t.expect(look(r, "Deal3").Turn).toBeCloseTo(0, 1e-4) -- only the clicked price
			done(r)
		end)

		t.it("the Featured price turns -2", function()
			local r = opened()
			r.B:_activate("Featured")
			step(r.B, T.Select.Turn.Time)
			t.expect(look(r, "Featured").Turn).toBeCloseTo(T.Select.Turn.FeaturedTo, 1e-3)
			done(r)
		end)

		t.it("Cancelled: flat again (0.10 s), the label back (0.15 s after 0.15 s), the splat dries", function()
			local r = opened()
			local b = r.B
			b:_activate("Deal1")
			step(b, 0.3)
			local dries = inkCalls(r, "Dry")
			b:Purchase("Deal1", "Cancelled", { Reason = "Cancelled" })
			t.expect(b:Inspect().Purchase).toBeNil()
			t.expect(inkCalls(r, "Dry")).toBe(dries + 1)
			step(b, T.Select.Unturn.Time)
			t.expect(look(r, "Deal1").Turn).toBeCloseTo(0, 1e-3)
			t.expect(look(r, "Deal1").Selected).toBe(false)
			t.expect(look(r, "Deal1").LabelTransparency).toBeGreaterThan(0.3) -- the undim waits 0.15 s
			step(b, T.Buy.Undim.Delay + T.Buy.Undim.Time)
			t.expect(look(r, "Deal1").LabelTransparency).toBeCloseTo(0, 1e-3)
			done(r)
		end)

		t.it("Granted on a deal: the I5 burst, then (+0.08 s) ✓ OWNED, flat, the splat dries", function()
			local r = opened()
			local b = r.B
			b:_activate("Deal3")
			step(b, 0.3)
			b:Purchase("Deal3", "Granted", { Kind = "Deal", Owned = true })
			t.expect(inkCalls(r, "Grant")).toBe(1)
			step(b, T.Buy.After + T.Buy.Owned.Time + 0.06)
			local l = look(r, "Deal3")
			t.expect(l.State).toBe("Owned")
			t.expect(l.Dark).toBeCloseTo(1, 1e-3)
			t.expect(l.StateText).toBe("✓ OWNED")
			t.expect(l.Turn).toBeCloseTo(0, 1e-3)
			t.expect(l.Stamped).toBe(false)
			-- the controller's next view says Owned too: nothing moves twice
			b:SetShop(view({ DealStates = { Deal3 = "Owned" } }))
			step(b, 0.2)
			t.expect(look(r, "Deal3").Dark).toBeCloseTo(1, 1e-3)
			done(r)
		end)

		t.it("an owned card never lifts and a click on it only tells the controller", function()
			local r = opened()
			local b = r.B
			r.Ctl.States.Deal1 = "Owned"
			b:SetShop(view({ DealStates = { Deal1 = "Owned" } }))
			step(b, 0.3)
			b:_hover("Deal1", true)
			step(b, 0.2)
			t.expect(b:Inspect().Deals[1].Lift).toBe(0)
			local stamps = inkCalls(r, "Stamp")
			b:_activate("Deal1")
			t.expect(has(r.Calls, "OnBuy Deal1")).toBe(true)
			t.expect(b:Inspect().Purchase).toBeNil()
			t.expect(inkCalls(r, "Stamp")).toBe(stamps)
			t.expect(b:Inspect().Toast).toBe("You own this already")
			done(r)
		end)

		t.it("a pack's gems fly: each adds a fifth, the first floats +500, the held total lands with the last", function()
			local r = opened()
			local b = r.B
			b:_activate("Pack1")
			step(b, 0.3)
			b:Purchase("Pack1", "Granted", { Kind = "Pack", Gems = 500 })
			b:SetCounters(143879, 500) -- the controller's gem hold arrives at once: it waits for the flight
			local info = b:Inspect()
			t.expect(info.Counters.Gems.Flying).toBe(true)
			t.expect(info.Counters.Gems.Hold).toBe(500)
			t.expect(info.Gems).toBe("0")
			local spec = T.Buy.Gems
			step(b, T.Buy.After + spec.Time + 0.05) -- the first gems land
			info = b:Inspect()
			t.expect(info.Counters.Gems.Gain).toBe("+500")
			t.expect(info.Counters.Gems.Target).toBeGreaterThanOrEqual(100)
			t.expect(info.Counters.Gems.Target).toBeLessThan(500)
			t.expect(info.Counters.Gems.Flying).toBe(true)
			step(b, spec.Stagger * (spec.Count - 1) + T.Buy.CountStep.Time + 0.05)
			info = b:Inspect()
			t.expect(info.Counters.Gems.Flying).toBe(false)
			t.expect(info.Gems).toBe("500")
			t.expect(info.Prices.Pack1).toBe("Buy") -- packs sell again
			t.expect(info.Looks.Pack1.Selected).toBe(false)
			done(r)
		end)

		t.it("with ShopController bound, LobbyController's Refresh leaves the counters to the controller", function()
			-- (lead, 2026-11-05 live playtest) LobbyController calls Refresh on every profile change while the Shop shows: a
			-- pack's gems reached the counter before the store's answer, then the landing gems counted them again
			local r = opened()
			local b = r.B
			t.expect(b:Inspect().Gems).toBe("0")
			b:Refresh({ Data = { Coins = 150000, Gems = 500 } })
			step(b, 1)
			t.expect(b:Inspect().Gems).toBe("0")
			t.expect(b:Inspect().Coins).toBe("143,879")
			b:SetCounters(143879, 500) -- the controller's numbers still count
			step(b, 1)
			t.expect(b:Inspect().Gems).toBe("500")
			done(r)
		end)

		t.it("a SOON price shakes +-7 px (3 swings, 0.25 s) with the grey flick and never opens a purchase", function()
			local r = opened()
			local b = r.B
			local button = price(r, "Deal2")
			local restX = b:_rest(button).X.Scale
			local denies = inkCalls(r, "Deny")
			b:_activate("Deal2")
			t.expect(has(r.Calls, "OnBuy Deal2")).toBe(true)
			t.expect(b:Inspect().Purchase).toBeNil()
			t.expect(inkCalls(r, "Deny")).toBe(denies + 1)
			t.expect(look(r, "Deal2").Shaking).toBe(true)
			step(b, T.Soon.Time / (4 * T.Soon.Swings)) -- a quarter swing: the far right
			t.expect(button.Position.X.Scale).toBeGreaterThan(restX)
			step(b, T.Soon.Time)
			t.expect(button.Position.X.Scale).toBeCloseTo(restX, 1e-6)
			done(r)
		end)

		t.it("Failed puts the reason in the Toast; one purchase at a time; no answer for PromptTimeout = flat", function()
			local r = opened()
			local b = r.B
			b:_activate("Deal1")
			b:_activate("Deal3")
			t.expect(count(r.Calls, "OnBuy Deal1")).toBe(1)
			t.expect(has(r.Calls, "OnBuy Deal3")).toBe(false)
			b:Purchase("Deal1", "Failed", { Reason = "Busy", Text = "One purchase at a time" })
			t.expect(b:Inspect().Toast).toBe("One purchase at a time")
			t.expect(b:Inspect().Purchase).toBeNil()
			r.Ctl.AutoPrompt = false -- no prompt ever comes
			b:_activate("Deal3")
			t.expect(b:Inspect().Purchase.Key).toBe("Deal3")
			step(b, T.Buy.PromptTimeout + 0.5)
			t.expect(b:Inspect().Purchase).toBeNil()
			t.expect(look(r, "Deal3").Selected).toBe(false)
			done(r)
		end)

		t.it("without a controller a click shows the look, then goes flat after the prompt delay", function()
			local r = rig({ NoController = true })
			local b = r.B
			b:Open({})
			b:PlayIntro()
			step(b, 1.2)
			b:_activate("Deal1")
			t.expect(b:Inspect().Purchase.Key).toBe("Deal1")
			step(b, T.Select.PromptDelay + 0.02)
			t.expect(b:Inspect().Purchase).toBeNil()
			done(r)
		end)
	end)

	t.describe("hover and press (M2, M3)", function()
		t.it("hovering a card lifts its face (-3, -3), raises its item 6 px x1.04 and grows its price 6 %", function()
			local r = opened()
			local b = r.B
			local face = find(r.Gui, "Screen.Board.DailyDeals.Card1.Face")
			local restX = b:_rest(face).X.Scale
			b:_hover("Deal1", true)
			step(b, T.Hover.Face.Time)
			local info = b:Inspect()
			t.expect(info.Deals[1].Lift).toBeCloseTo(1, 1e-3)
			t.expect(info.Looks.Deal1.Scale).toBeCloseTo(T.Hover.Price.Peak, 1e-3)
			t.expect(face.Position.X.Scale).toBeCloseTo(restX - 3 * perPx(b, face, "X", 258.39), 2e-4)
			t.expect(face.Item.Pose.Scale).toBeCloseTo(T.Hover.Item.Peak, 1e-3)
			b:_hover("Deal1", false)
			step(b, T.Hover.Leave.Time)
			t.expect(b:Inspect().Deals[1].Lift).toBeCloseTo(0, 1e-3)
			t.expect(face.Position.X.Scale).toBeCloseTo(restX, 1e-6)
			done(r)
		end)

		t.it("a press squashes the price to 0.94 in 0.06 s and springs back (Back Out) in 0.14 s", function()
			local r = opened()
			local b = r.B
			r.Ctl.AutoPrompt = false
			b:_activate("Pack2")
			step(b, T.Press.Down.Time)
			t.expect(look(r, "Pack2").Scale).toBeCloseTo(T.Press.Down.To, 1e-3)
			step(b, T.Press.Up.Time * 0.5)
			t.expect(look(r, "Pack2").Scale).toBeGreaterThan(T.Press.Down.To)
			step(b, T.Press.Up.Time * 0.5 + 0.01)
			t.expect(look(r, "Pack2").Scale).toBeCloseTo(1, 1e-3)
			done(r)
		end)
	end)

	t.describe("timers, the daily flip, the packs (M6, M7, M8)", function()
		t.it("a new REFRESH IN / ENDS IN text rolls in 0.18 s", function()
			local r = opened()
			local b = r.B
			b:SetShop(view({ Refresh = "REFRESH IN 5H 11M", Ends = "ENDS IN 99D 22H" }))
			local info = b:Inspect()
			t.expect(info.Rolling.Refresh).toBe(true)
			t.expect(info.Rolling.Ends).toBe(true)
			step(b, T.Timer.Time + 0.01)
			info = b:Inspect()
			t.expect(info.Rolling.Refresh).toBe(false)
			t.expect(info.Refresh).toBe("REFRESH IN 5H 11M")
			t.expect(find(r.Gui, "Screen.Board.DailyDeals.Refresh").Text).toBe("REFRESH IN 5H 11M")
			t.expect(find(r.Gui, "Screen.Board.Featured.Timer.Label").Text).toBe("ENDS IN 99D 22H")
			done(r)
		end)

		t.it("a new Day flips the deals 60 ms apart: squash, the new content at the midpoint, a green dot each", function()
			local r = opened()
			local b = r.B
			local card1 = find(r.Gui, "Screen.Board.DailyDeals.Card1")
			local _, cardSize = b:_rest(card1)
			local restW = cardSize.X.Scale -- the rest Size: the flip squashes Size.X
			b:SetShop(view({ Day = 20001, DealNames = { "SANDINO", "BUB. GUM BOB", "INK AK · KOI" } }))
			t.expect(b:Inspect().Deals[1].Flipping).toBe(true)
			step(b, T.Refresh.FlipOut.Time / 2)
			t.expect(card1.Size.X.Scale).toBeLessThan(restW)
			t.expect(b:Inspect().Deals[1].Name).toBe("KOI AK") -- the old face until the midpoint
			step(b, T.Refresh.FlipOut.Time / 2 + 0.005)
			t.expect(b:Inspect().Deals[1].Name).toBe("SANDINO")
			t.expect(b:Inspect().Deals[3].Name).toBe("INK PISTOL") -- 120 ms later
			step(b, 2 * T.Refresh.FlipOut.Stagger + T.Refresh.FlipIn.Time + 0.02)
			local info = b:Inspect()
			t.expect(info.Deals[3].Name).toBe("INK AK · KOI")
			for i = 1, 3 do
				t.expect(info.Deals[i].Flipping).toBe(false)
			end
			t.expect(card1.Size.X.Scale).toBeCloseTo(restW, 1e-6)
			t.expect(inkCalls(r, "Dot")).toBe(3)
			done(r)
		end)

		t.it("PointAtPacks: the header pops with its splat after 0.12 s, the pack prices bump 50 ms apart", function()
			local r = opened()
			local b = r.B
			local header = find(r.Gui, "Screen.Board.CurrencyPacks.Header")
			b:PointAtPacks()
			step(b, T.Point.Lead + 0.001)
			t.expect(inkCalls(r, "Point")).toBe(1)
			step(b, T.Point.Header.Time / 2)
			t.expect(header.Pose.Scale).toBeGreaterThan(1)
			local before = T.Point.Prices.Delay + T.Point.Prices.Time / 2 - T.Point.Header.Time / 2
			step(b, before)
			local s1, s3 = look(r, "Pack1").Scale, look(r, "Pack3").Scale
			t.expect(s1).toBeGreaterThan(1)
			t.expect(s1).toBeGreaterThan(s3)
			step(b, 1)
			t.expect(header.Pose.Scale).toBeCloseTo(1, 1e-6)
			t.expect(look(r, "Pack3").Scale).toBeCloseTo(1, 1e-6)
			done(r)
		end)

		t.it("PointAtPacks during the open waits for its end; '+' asks the controller (OnPlus)", function()
			local r = rig()
			local b = r.B
			b:Open({})
			b:PlayIntro()
			b:PointAtPacks()
			t.expect(b:Inspect().PointPending).toBe(true)
			step(b, START + 1)
			t.expect(b:Inspect().PointPending).toBe(false)
			t.expect(inkCalls(r, "Point")).toBe(1)
			b:_activate("Gems")
			t.expect(has(r.Calls, "OnPlus Gems")).toBe(true)
			done(r)
		end)
	end)

	t.describe("close (M9) and back", function()
		t.it("HandleBack asks the controller first: its Studio prompt closes and the Shop stays", function()
			local r = opened()
			r.Ctl.Prompt = true
			t.expect(r.B:HandleBack()).toBe(true)
			t.expect(has(r.Calls, "OnBack")).toBe(true)
			t.expect(r.B:Inspect().Phase).toBe("Shown")
			done(r)
		end)

		t.it("else the cards fold bottom-first, the screen fades and shrinks to 0.985, then Back runs once", function()
			local r = opened()
			local b = r.B
			t.expect(b:HandleBack()).toBe(true)
			t.expect(b:Inspect().Phase).toBe("Closing")
			t.expect(inkCalls(r, "Close")).toBe(1)
			step(b, T.Close.Fold.Time * 0.6)
			local info = b:Inspect()
			t.expect(info.Packs[3].Alpha).toBeLessThan(1) -- the bottom-right card folds first
			t.expect(info.Packs[3].Alpha).toBeLessThan(info.Deals[1].Alpha)
			t.expect(info.Alphas.Featured).toBe(1) -- the Featured card last
			t.expect(b:HandleBack()).toBe(true) -- a second Back while closing does nothing
			step(b, 0.2)
			info = b:Inspect()
			t.expect(info.Alphas.Board).toBeLessThan(1)
			t.expect(info.BoardScale).toBeLessThan(1)
			step(b, T.Close.Total)
			info = b:Inspect()
			t.expect(info.Phase).toBe("Closed")
			t.expect(info.Alphas.Board).toBe(0)
			t.expect(info.BoardScale).toBeCloseTo(T.Close.Screen.To, 1e-4)
			task.wait()
			t.expect(r.Backs[1]).toBe(1)
			-- the next open starts from rest
			b:Open({})
			info = b:Inspect()
			t.expect(info.Phase).toBe("Shown")
			t.expect(info.Alphas.Board).toBe(1)
			t.expect(info.BoardScale).toBe(1)
			task.wait()
			t.expect(r.Backs[1]).toBe(1)
			done(r)
		end)

		t.it("the BACK button goes the same way; before any open HandleBack leaves it to the lobby", function()
			local r = rig()
			t.expect(r.B:HandleBack()).toBe(false)
			done(r)
			local s = opened()
			s.B:_activate("Back")
			t.expect(s.B:Inspect().Phase).toBe("Closing")
			step(s.B, T.Close.Total + 0.05)
			task.wait()
			t.expect(s.Backs[1]).toBe(1)
			done(s)
		end)
	end)

	t.describe("gamepad (M12, D14)", function()
		t.it("the PLAN §6 graph", function()
			local r = opened({ Device = "Gamepad" })
			local b = r.B
			b:_focus("Featured")
			t.expect(b:_move("Right")).toBe("Deal1")
			t.expect(b:_move("Right")).toBe("Deal2")
			t.expect(b:_move("Down")).toBe("Pack2")
			t.expect(b:_move("Left")).toBe("Pack1")
			t.expect(b:_move("Left")).toBe("Featured")
			t.expect(b:_move("Down")).toBe("Back")
			t.expect(b:_move("Up")).toBe("Featured")
			b:_focus("Deal3")
			t.expect(b:_move("Up")).toBe("Gems")
			t.expect(b:_move("Left")).toBe("Coins")
			t.expect(b:_move("Down")).toBe("Deal2")
			t.expect(b:_move("Up")).toBe("Gems")
			t.expect(b:_move("Down")).toBe("Deal3")
			t.expect(b:_move("Down")).toBe("Pack3")
			t.expect(b:_move("Up")).toBe("Deal3")
			done(r)
		end)

		t.it("the focused card wears the hover look and the ring shows (gamepad only)", function()
			local r = opened({ Device = "Gamepad" })
			local b = r.B
			b:_focus("Deal1")
			step(b, T.Focus.Time + 0.01)
			local info = b:Inspect()
			t.expect(info.Focus).toBe("Deal1")
			t.expect(info.Deals[1].Lift).toBeGreaterThan(0.9)
			t.expect(info.Ring.Visible).toBe(true)
			t.expect(info.Ring.Alpha).toBeCloseTo(1, 1e-3)
			b:SetDevice("MouseKeyboard")
			step(b, T.Focus.Time + 0.01)
			t.expect(b:Inspect().Ring.Visible).toBe(false)
			done(r)
		end)
	end)

	t.describe("counters (E7) and the Toast", function()
		t.it("SetCounters counts up over T.Counter with a bump and +N", function()
			local r = opened()
			local b = r.B
			b:SetCounters(144379, 0)
			step(b, T.Counter.Time / 2)
			local info = b:Inspect()
			t.expect(info.Counters.Coins.Gain).toBe("+500")
			t.expect(info.Coins).never.toBe("143,879")
			t.expect(info.Coins).never.toBe("144,379")
			step(b, T.Counter.Time / 2 + 0.01)
			t.expect(b:Inspect().Coins).toBe("144,379")
			step(b, T.Buy.Gain.Time)
			t.expect(b:Inspect().Counters.Coins.Gain).toBeNil()
			done(r)
		end)

		t.it("Notice shows the Toast, holds, then fades; an empty Notice hides it", function()
			local r = opened()
			local b = r.B
			b:Notice("Your profile is still loading", "Error")
			t.expect(b:Inspect().Toast).toBe("Your profile is still loading")
			local spec = T.Toast
			step(b, spec.In.Time + spec.Hold + spec.Out.Time + 0.01)
			t.expect(b:Inspect().Toast).toBeNil()
			b:Notice("Hello", nil)
			b:Notice(nil, nil)
			step(b, spec.Out.Time + 0.01)
			t.expect(b:Inspect().Toast).toBeNil()
			done(r)
		end)
	end)

	t.describe("lifecycle", function()
		t.it("Destroy mid-open leaves no runtime part and the authored rest", function()
			local r = rig()
			local b = r.B
			b:Open({})
			b:PlayIntro()
			b:_activate("Deal1")
			step(b, START + 0.2)
			b:Destroy()
			task.wait()
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute(ShopFinal.RuntimeAttribute) == true and not d:IsA("UIScale") then
					t.fail("runtime part left: " .. d:GetFullName())
				end
			end
			local source = template()
			if source ~= nil then
				local authored = find(source, "Screen.Board.Featured")
				t.expect(find(r.Gui, "Screen.Board.Featured").Position).toBe(authored.Position)
				t.expect(find(r.Gui, "Screen.Board.Featured.Price.OldPrice").Rotation).toBe(find(source, "Screen.Board.Featured.Price.OldPrice").Rotation)
			end
			r.Folder:Destroy()
		end)

		t.it("never touches the template (no runtime parts, Enabled false)", function()
			local source = template()
			if source == nil then
				return
			end
			for _, d in source:GetDescendants() do
				if d:GetAttribute(ShopFinal.RuntimeAttribute) ~= nil then
					t.fail("runtime part in the template: " .. d:GetFullName())
				end
			end
			t.expect(source.Enabled).toBe(false)
			t.expect(ServerStorage:FindFirstChild(FOLDER)).toBeNil()
		end)
	end)
end

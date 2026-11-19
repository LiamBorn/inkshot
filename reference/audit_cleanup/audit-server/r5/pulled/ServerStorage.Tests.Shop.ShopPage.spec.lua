--!strict
--[[
	Shop/ShopPage (Shop v2 build 2026-11-11, session shop2-page; reference/shop_v2/build/CONTRACT.md §4.2, §5.2;
	reference/shop_v2/PLAN.md §5 M1-M17, §6 D43): the page binder LobbyController.Screens.ShopPage on a non-Archivable clone of
	the template (StarterGui.UI.Drafts.WeaponShopScreen_Page; until shop2-import's template exists, ShopPage.StandIn's
	code-built CONTRACT §3 tree), parked in a non-Archivable ServerStorage folder (Edit mode: nothing stays), with ShopInk
	(seeded), a fake ShopController (no remotes) and a fake ShopLayout that records the page scroll (CONTRACT §4.4: ScrollTo,
	Follow, SectionAt, InView, Adopt, Release), so the binder's own rules are checked whatever the layout's progress. The
	binder's clock only moves with Step(dt), so every check is deterministic.
	Covers: every section from a PageView (3 deals, 3 offers, 5 + 5 packs, fewer cards than slots), the click rule, gift
	squares hidden / shown, the gem confirm -> OnConfirm, NotEnough -> bubble + PointAt, the gift picker (OWNED not
	selectable, search, pick, cancel), toasts and their action, coin and gem flights and the spend, the pad graph and
	section jumps, M14 once per open, Inspect, the clock, Destroy.
	Run: Filter = "Shop/ShopPage". Owner: shop2-page (reference/shop_v2/build/page/CHANGES.md).
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Screens = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens
local ShopPage = require(Screens.ShopPage) :: any
local StandIn = require(Screens.ShopPage.StandIn) :: any
local ShopMotion = require(Screens.ShopPage.ShopMotion) :: any
local T = ShopMotion.T
local O = T.Open

local FOLDER = "ShopPageSpec"
local ACTIONS = { "OnBack", "OnBuy", "OnConfirm", "OnGift", "OnGiftCancel", "OnGiftPick", "OnGiftSearch", "OnInspect", "OnPlus", "OnToastAction" }
local ODDS = { { Rarity = "Common", Percent = 35 }, { Rarity = "Uncommon", Percent = 30 }, { Rarity = "Rare", Percent = 18 }, { Rarity = "Epic", Percent = 11 }, { Rarity = "Legendary", Percent = 6 } }

type Rig = { B: any, Gui: ScreenGui, Folder: Folder, Calls: { string }, Ctl: any, Backs: { number }, L: any }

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

local function price(text: string, gems: number?): { [string]: any }
	return if gems ~= nil then { Text = text, State = "Buy", Currency = "Gems", Gems = gems } else { Text = text, State = "Buy", Currency = "Robux" }
end

-- the PageView of CONTRACT §5.2 with the frame's copy (overrides: Restricted, Gifts, Day, Deal2Gift, Weapon)
local function pageView(o: { [string]: any }?): { [string]: any }
	local x = o or {}
	local gifts = x.Gifts or {}
	local function gift(key: string, default: string): { [string]: any }
		return { State = gifts[key] or default }
	end
	local deals = {
		{ Key = "Deal1", Kind = "Deal", Id = "InkSniper_GoldenCarp", Name = "Golden Carp", Sub = "Ink Sniper skin", Tag = "EPIC", Rarity = "Epic", Wide = false, Shine = false,
			Item = if x.Weapon then { WeaponId = "InkSniper", SkinId = "GoldenCarp" } else {}, Price = price("R$ 349"), Gift = gift("Deal1", "Ready") },
		{ Key = "Deal2", Kind = "Deal", Id = "InkShotgun_Lotus", Name = "Lotus", Sub = "Ink Shotgun skin", Rarity = "Rare", Wide = false, Shine = false, Item = {}, Price = price("R$ 279"), Gift = gift("Deal2", "Hidden") },
		{ Key = "Deal3", Kind = "Deal", Id = "InkPistol_Stencil", Name = "Stencil", Sub = "Ink Pistol skin", Tag = "NEW", Rarity = "Uncommon", Wide = false, Shine = false, Item = {}, Price = price("R$ 199"), Gift = gift("Deal3", "Hidden") },
	}
	local reroll = { Kind = "Offer", Id = "QuestReroll5", Name = "Quest Reroll", Sub = "Swaps a weekly quest", Tag = "BEST VALUE", Rarity = "Rare", Wide = false, Shine = false, Count = "x5",
		Item = { Template = "QuestReroll" }, Price = price("250", 250), Gift = { State = "Hidden" } }
	local offers: { any }
	if x.Restricted then
		offers = { table.clone(reroll) }
		offers[1].Key = "Offer1"
	else
		offers = {
			{ Key = "Offer1", Kind = "Offer", Id = "NeonArcade", Name = "Neon Arcade Crate", Sub = "Weapon Skin Crate", Rarity = "Uncommon", Wide = false, Shine = false, Item = { Template = "NeonArcade" }, Price = price("300", 300), Gift = { State = "Hidden" } },
			{ Key = "Offer2", Kind = "Offer", Id = "CosmicVault", Name = "Cosmic Vault Crate", Sub = "Weapon Skin Crate", Tag = "POPULAR", Rarity = "Epic", Wide = false, Shine = false, Item = { Template = "CosmicVault" }, Price = price("600", 600), Gift = { State = "Hidden" } },
			table.clone(reroll),
		}
		offers[3].Key = "Offer3"
	end
	local function packs(kind: string, prefix: string, unit: string, amounts: { number }, rarity: string, pile: string): { any }
		local list = {}
		local subs = { unit .. " Pack", "+8% Bonus", "+24% Bonus", "+43% Bonus", "+65% Bonus" }
		local texts = { "R$ 99", "R$ 219", "R$ 479", "R$ 899", "R$ 1,799" }
		for i, amount in amounts do
			table.insert(list, {
				Key = prefix .. i,
				Kind = kind,
				Id = unit .. amount,
				Name = tostring(amount) .. " " .. unit .. "s",
				Sub = subs[i],
				Tag = if i == 3 then "POPULAR" elseif i == 5 then "BEST VALUE" else nil,
				Rarity = rarity,
				Wide = i == 5,
				Shine = kind == "CoinPack",
				Amount = amount,
				Item = { Pile = pile .. i },
				Price = price(texts[i]),
				Gift = gift(prefix .. i, "Hidden"),
			})
		end
		return list
	end
	return {
		Version = 2,
		Day = x.Day or 20403,
		RefreshText = "REFRESH IN 5H 12M",
		Coins = 143879,
		Gems = x.Gems or 900,
		Badge = 0,
		Restricted = x.Restricted == true,
		Featured = {
			Key = "Featured",
			Title = "KOI",
			Subtitle = "SKIN BUNDLE",
			Rarity = "LEGENDARY",
			Includes = "INCLUDES INK AK • INK PISTOL SKINS",
			EndsText = "ENDS IN 2D 14H",
			OldPrice = "1,149",
			Discount = "-30%",
			Price = price("R$ 799"),
			Gift = gift("Featured", "Ready"),
		},
		Sections = {
			{ Id = "Deals", Title = "DAILY DEALS", Refresh = "REFRESH IN 5H 12M", Cards = deals },
			{ Id = "Offers", Title = "CRATES & BOOSTS", Cards = offers },
			{ Id = "GemPacks", Title = "GEM PACKS", Cards = packs("GemPack", "GemPack", "Gem", { 500, 1200, 3000, 6500, 15000 }, "Rare", "Gem") },
			{ Id = "CoinPacks", Title = "COIN PACKS", Cards = packs("CoinPack", "CoinPack", "Coin", { 5000, 12000, 30000, 65000, 150000 }, "Legendary", "Coin") },
		},
	}
end

local PICKER = {
	Rows = {
		{ UserId = 101, Name = "splatqueen", DisplayName = "SplatQueen", Headshot = "", Owned = false },
		{ UserId = 102, Name = "ink_master", DisplayName = "InkMaster", Headshot = "", Owned = false },
		{ UserId = 103, Name = "mochi_42", DisplayName = "Mochi", Headshot = "", Owned = false },
		{ UserId = 104, Name = "rexroller", DisplayName = "RexTheRoller", Headshot = "", Owned = true },
	},
}

-- a fake ShopController: Bind returns the ten actions and feeds the view at once (as the real one); OnBuy answers like
-- it (gem offers: ConfirmGems when the gems are there, else NotEnough; Robux: the prompt)
local function controller(calls: { string }, o: { [string]: any }): any
	local ctl: any = { Gems = o.Gems or 900, Prices = { Offer1 = 300, Offer2 = 600, Offer3 = 250 } }
	function ctl.Bind(_self: any, binder: any)
		ctl.Binder = binder
		local function log(line: string)
			table.insert(calls, line)
		end
		local actions = {
			OnBuy = function(key: string)
				log("OnBuy " .. key)
				local cost = ctl.Prices[key]
				if o.Restricted and key == "Offer1" then
					cost = 250
				end
				if cost ~= nil then
					if ctl.Gems >= cost then
						local crate = key ~= "Offer3" and not (o.Restricted and key == "Offer1")
						binder:ConfirmGems(key, {
							Name = if crate then (if key == "Offer1" then "Neon Arcade Crate" else "Cosmic Vault Crate") else "Quest Reroll",
							Rarity = if key == "Offer2" then "Epic" elseif key == "Offer1" and crate then "Uncommon" else "Rare",
							Price = cost,
							Balance = ctl.Gems,
							Template = if key == "Offer2" then "CosmicVault" elseif crate then "NeonArcade" else "QuestReroll",
							Count = if crate then nil else "x5",
							Odds = if crate then ODDS else nil,
						})
					else
						binder:NotEnough(key, cost - ctl.Gems)
					end
				else
					binder:Purchase(key, "Prompt", { Studio = true })
				end
			end,
			OnGift = function(key: string)
				log("OnGift " .. key)
				binder:OpenGiftPicker(key, ctl.Picker or PICKER)
			end,
			OnInspect = function(key: string)
				log("OnInspect " .. key)
			end,
			OnPlus = function(which: string?)
				log("OnPlus " .. tostring(which))
				binder:PointAt(if which == "Coins" then "CoinPacks" else "GemPacks")
			end,
			OnBack = function(): boolean
				log("OnBack")
				return false
			end,
			OnConfirm = function(key: string, ok: boolean)
				log("OnConfirm " .. key .. " " .. tostring(ok))
			end,
			OnGiftSearch = function(key: string, text: string)
				log("OnGiftSearch " .. key .. " " .. text)
			end,
			OnGiftPick = function(key: string, userId: any)
				log("OnGiftPick " .. key .. " " .. tostring(userId))
			end,
			OnGiftCancel = function(key: string)
				log("OnGiftCancel " .. key)
			end,
			OnToastAction = function(actionKey: any)
				log("OnToastAction " .. tostring(actionKey))
			end,
		}
		binder:SetActions(actions)
		binder:SetShop(pageView(o))
		binder:SetCounters(143879, ctl.Gems)
		return actions
	end
	return ctl
end

-- a fake ShopLayout (CONTRACT §4.4): authored rests, Px 1, ScrollTo answers the frame's scroll per target, InView from a
-- table the spec sets, every call logged
local SCROLL_Y = { Top = 0, Featured = 0, Deals = 45, Offers = 467, GemPacks = 1080, CoinPacks = 1080, End = 1080 }
local function fakeLayout(log: { string }): any
	local L = {}
	L.__index = L
	function L.new(screen: Instance, _opts: any): any
		local rest = {}
		for _, d in screen:GetDescendants() do
			if d:IsA("GuiObject") then
				rest[d] = { d.Position, d.Size }
			end
		end
		local self = setmetatable({ _rest = rest, Y = 0, InViewOf = {}, Section = "Featured", Adopted = {}, Released = {}, ModeName = "Board" }, L)
		L.Last = self
		return self
	end
	function L.Apply(self: any, _mode: any): string
		return self.ModeName
	end
	function L.Mode(self: any): string
		return self.ModeName
	end
	function L.Rest(self: any, part: Instance): (UDim2, UDim2)
		local r = self._rest[part]
		if r ~= nil then
			return r[1], r[2]
		end
		return (part :: any).Position, (part :: any).Size
	end
	function L.Px(_self: any): number
		return 1
	end
	function L.ScrollTo(self: any, target: any, time: any): number?
		local name = if typeof(target) == "Instance" then target.Name else tostring(target)
		table.insert(log, "ScrollTo " .. name .. " " .. tostring(time))
		local y = SCROLL_Y[name]
		if y ~= nil then
			self.Y = y
		end
		return y
	end
	function L.Follow(self: any, gui: Instance, time: any): any
		table.insert(log, "Follow " .. gui.Name .. " " .. tostring(time))
		return nil
	end
	function L.SectionAt(self: any): string
		return self.Section
	end
	function L.InView(self: any, gui: Instance, _margin: any): boolean?
		return self.InViewOf[gui] -- nil = unknown (the binder then reads the drawn boxes)
	end
	function L.Adopt(self: any, card: Instance)
		self.Adopted[card] = true
		for _, d in card:GetDescendants() do
			if d:IsA("GuiObject") then
				self._rest[d] = { d.Position, d.Size }
			end
		end
		self._rest[card] = { (card :: any).Position, (card :: any).Size }
	end
	function L.Release(self: any, card: Instance)
		self.Released[card] = true
	end
	function L.Step(_self: any, _dt: any) end
	function L.SetDevice(self: any, device: any)
		self.Device = device
	end
	function L.Inspect(self: any): { [string]: any }
		return { Mode = self.ModeName, Scroll = { Y = self.Y, Max = 1080 } }
	end
	function L.Destroy(self: any)
		self.Destroyed = true
	end
	return L
end

local function rig(options: { [string]: any }?): Rig
	local o = options or {}
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = if o.StandIn then StandIn.build() else StandIn.clone()
	gui.Archivable = false
	for name, value in o.Attributes or {} do
		gui:SetAttribute(name, value)
	end
	gui.Parent = folder
	local calls: { string } = {}
	local backs = { 0 }
	local ctl = controller(calls, o)
	local Layout = if o.RealLayout then nil else fakeLayout(calls)
	local binder = ShopPage.new(gui, {
		ShopController = ctl,
		Device = o.Device or "MouseKeyboard",
		Viewport = Vector2.new(1920, 1080),
		Seed = 7,
		NoWipe = o.NoWipe,
		Layout = Layout,
	}, {
		Back = function()
			backs[1] += 1
		end,
	})
	return { B = binder, Gui = gui, Folder = folder, Calls = calls, Ctl = ctl, Backs = backs, L = if Layout ~= nil then Layout.Last else nil }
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
	r.B:Open({ Data = { Coins = 143879, Gems = 900 } })
	r.B:PlayIntro()
	step(r.B, O.Start + ShopPage.IntroEnd.All + 0.1)
	return r
end

local function info(r: Rig): any
	return r.B:Inspect()
end

local function calls(r: Rig, name: string): number
	return info(r).Calls[name] or 0
end

return function(t: TestKit.Context)
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("binding and the sections", function()
		t.it("binds with the whole ShopFinal API and the page's own, Design Page, the ten actions bound", function()
			local r = rig()
			local b = r.B
			local i = info(r)
			t.expect(i.Design).toBe("Page")
			t.expect(i.Version).toBe("ShopPage")
			t.expect(b.Gui).toBe(r.Gui)
			t.expect(b.Preview).toBeNil()
			for _, name in { "Open", "Refresh", "SelectTab", "CycleTab", "CycleSkin", "Select", "GetSelection", "Step", "Notice", "SetInkColor", "GetDefault", "Inspect", "Destroy", "PlayIntro", "PlayClose", "HandleBack", "SetShop", "SetCounters", "Purchase", "PointAtPacks", "SetDevice", "Refit", "SetActions", "ConfirmGems", "NotEnough", "PointAt", "OpenGiftPicker", "UpdateGiftPicker", "CloseGiftPicker", "GiftSent", "Toast", "ScrollTo" } do
				t.expect(type(b[name])).toBe("function")
			end
			t.expect(b:CycleSkin()).toBe(false)
			t.expect(b:GetSelection()).toBeNil()
			b:SelectTab("Rifles")
			b:Select("InkAK", nil)
			b:SetInkColor(Color3.new(1, 0, 0))
			t.expect(b:GetDefault().Name).toBe("BuyBtn")
			t.expect(b:GetDefault():FindFirstAncestor("Featured") ~= nil).toBe(true)
			t.expect(i.Controller).toBe(true)
			t.expect(i.Actions).toEqual(ACTIONS)
			t.expect(i.InkReal).toBe(true)
			t.expect(i.Featured.Title).toBe("KOI")
			t.expect(i.Featured.Ends).toBe("ENDS IN 2D 14H")
			t.expect(i.Refresh).toBe("REFRESH IN 5H 12M")
			t.expect(i.Coins).toBe("143,879")
			t.expect(i.Gems).toBe("900")
			done(r)
		end)

		t.it("every section from the PageView: clones in the slots from the left, keys, rarity, tags, count, gem prices", function()
			local r = rig()
			local i = info(r)
			t.expect(i.Sections.Deals.Cards).toBe(3)
			t.expect(i.Sections.Offers.Cards).toBe(3)
			t.expect(i.Sections.GemPacks.Cards).toBe(5)
			t.expect(i.Sections.CoinPacks.Cards).toBe(5)
			t.expect(i.Sections.GemPacks.Keys).toEqual({ "GemPack1", "GemPack2", "GemPack3", "GemPack4", "GemPack5" })
			t.expect(i.Sections.Offers.Title).toBe("CRATES & BOOSTS")
			local deal = i.Cards.Deal1
			t.expect(deal.Name).toBe("Golden Carp")
			t.expect(deal.Sub).toBe("Ink Sniper skin")
			t.expect(deal.Tag).toBe("EPIC")
			t.expect(deal.Rarity).toBe("Epic")
			t.expect(deal.Slot).toBe(1)
			t.expect(deal.Frame.Name).toBe("Card_Deal1")
			t.expect(deal.Frame.Parent.Name).toBe("Slot1")
			t.expect(deal.Frame:GetAttribute("Key")).toBe("Deal1")
			t.expect(i.Cards.Deal2.Tag).toBeNil()
			t.expect(i.Cards.Deal3.Tag).toBe("NEW")
			t.expect(i.Cards.Offer3.Count).toBe("x5")
			t.expect(i.Cards.Offer1.Count).toBeNil()
			if type(find(r.Gui, "Screen.Templates.Card.Tag") and find(r.Gui, "Screen.Templates.Card.Tag"):GetAttribute("LeftWithCount")) == "number" then
				t.expect(i.Cards.Offer3.TagShifted).toBe(true) -- BEST VALUE moves clear of the x5 splat
				t.expect(i.Cards.Offer2.TagShifted).toBe(false)
			end
			t.expect(i.Cards.Offer2.Item).toBe("Template:CosmicVault")
			t.expect(i.Cards.GemPack3.Item).toBe("Pile:Gem3")
			t.expect(i.Cards.GemPack3.Tag).toBe("POPULAR")
			t.expect(i.Cards.GemPack5.Wide).toBe(true)
			t.expect(i.Cards.GemPack5.Tag).toBe("BEST VALUE")
			t.expect(i.Cards.CoinPack1.Rarity).toBe("Legendary")
			t.expect(i.Cards.CoinPack1.Shine).toBe(true)
			t.expect(i.Cards.GemPack1.Shine).toBe(false)
			-- prices: Robux as text, gems with the GemIcon and the number
			t.expect(i.Looks.Deal1.Currency).toBe("Robux")
			t.expect(i.Looks.Deal1.GemIcon).toBe(false)
			t.expect(i.Looks.Deal1.Text).toBe("R$ 349")
			t.expect(i.Looks.Offer2.Currency).toBe("Gems")
			t.expect(i.Looks.Offer2.GemIcon).toBe(true)
			t.expect(i.Looks.Offer2.Text).toBe("600")
			t.expect(i.Looks.CoinPack5.Text).toBe("R$ 1,799")
			-- 17 prices, the 11-05 click rule's rest: flat, no splat
			local n = 0
			for _, look in i.Looks do
				n += 1
				t.expect(look.Selected).toBe(false)
				t.expect(look.Stamped).toBe(false)
			end
			t.expect(n).toBe(17)
			done(r)
		end)

		t.it("fewer cards than slots: left-packed, no gaps, the rest hidden; a key that changes item refills (Key .. Id)", function()
			local r = rig()
			local b = r.B
			local old = info(r).Cards.Offer2.Frame
			b:SetShop(pageView({ Restricted = true }))
			local i = info(r)
			t.expect(i.Restricted).toBe(true)
			t.expect(i.Sections.Offers.Cards).toBe(1)
			t.expect(i.Sections.Offers.SlotsShown).toBe(1)
			t.expect(i.Cards.Offer2).toBeNil()
			t.expect(i.Cards.Offer3).toBeNil()
			t.expect(old.Parent).toBeNil()
			t.expect(i.Cards.Offer1.Id).toBe("QuestReroll5")
			t.expect(i.Cards.Offer1.Count).toBe("x5")
			t.expect(i.Cards.Offer1.Item).toBe("Template:QuestReroll")
			t.expect(i.Prices.Offer2).toBeNil()
			-- the layout adopted every clone and released the dropped ones
			t.expect(r.L.Released[old]).toBe(true)
			t.expect(r.L.Adopted[i.Cards.Offer1.Frame]).toBe(true)
			-- back to three
			b:SetShop(pageView())
			t.expect(info(r).Sections.Offers.Cards).toBe(3)
			t.expect(info(r).Sections.Offers.SlotsShown).toBe(3)
			done(r)
		end)

		t.it("a deal's skin renders in a ViewportFrame holder on the card's item; no item keeps the placeholder", function()
			local r = rig({ Weapon = true })
			local i = info(r)
			t.expect(i.Cards.Deal1.Item).toBe("Weapon:InkSniper/GoldenCarp")
			t.expect(i.Cards.Deal1.Render).toBe(true)
			t.expect(i.Cards.Deal2.Item).toBe("None:")
			t.expect(i.Cards.Deal2.Render).toBe(false)
			done(r)
		end)

		t.it("the clock moves only with Step(dt): nothing changes between steps; a long dt is capped at 0.25 s", function()
			local r = rig()
			local b = r.B
			b:Open({})
			b:PlayIntro()
			local before = info(r)
			task.wait(0.1)
			local after = info(r)
			t.expect(after.Clock).toBe(before.Clock)
			t.expect(after.Alphas.Featured).toBe(before.Alphas.Featured)
			t.expect(after.Cards.Deal1.Alpha).toBe(before.Cards.Deal1.Alpha)
			b:Step(0.05)
			t.expect(info(r).Clock).toBeCloseTo(before.Clock + 0.05, 1e-9)
			b:Step(3)
			t.expect(info(r).Clock).toBeCloseTo(before.Clock + 0.3, 1e-9)
			b:Step(0 / 0)
			t.expect(info(r).Clock).toBeCloseTo(before.Clock + 0.3, 1e-9)
			done(r)
		end)
	end)

	t.describe("M1 open and M14", function()
		t.it("PlayIntro hides the page at once; the first screen drops in; GEM / COIN PACKS wait for the scroll", function()
			local r = rig()
			local b = r.B
			b:Open({})
			b:PlayIntro()
			local closed = info(r)
			t.expect(closed.Phase).toBe("Opening")
			t.expect(closed.Alphas.Featured).toBe(0)
			t.expect(closed.Cards.Deal1.Alpha).toBe(0)
			t.expect(closed.Cards.GemPack1.Alpha).toBe(0)
			t.expect(closed.Reveal.Armed).toBe(true)
			t.expect(closed.Intro.Lower).toBe(false)
			t.expect(closed.Intro.End).toBeCloseTo(ShopPage.IntroEnd.First, 1e-9)
			t.expect(has(r.Calls, "ScrollTo Top 0")).toBe(true)
			-- deals start at +0.12, 35 ms apart; offers at +0.24
			step(b, O.Start + 0.12 + 0.035 + T.Open.CardFade.Time / 2)
			local mid = info(r)
			t.expect(mid.Cards.Deal1.Alpha).toBeGreaterThan(mid.Cards.Deal2.Alpha)
			t.expect(mid.Cards.Offer1.Alpha).toBe(0)
			step(b, ShopPage.IntroEnd.First)
			local i = info(r)
			t.expect(i.Phase).toBe("Shown")
			t.expect(i.Cards.Deal3.Alpha).toBe(1)
			t.expect(i.Cards.Offer3.Alpha).toBe(1)
			t.expect(i.Alphas.Featured).toBe(1)
			t.expect(i.Cards.GemPack1.Alpha).toBe(0)
			t.expect(i.Cards.CoinPack5.Alpha).toBe(0)
			t.expect(i.Sections.GemPacks.Revealed).toBe(false)
			t.expect(i.Sections.GemPacks.HeaderAlpha).toBe(0)
			done(r)
		end)

		t.it("M14: a lower section drops in the first time its header comes into view, once per open", function()
			local r = opened()
			local b = r.B
			local gems = find(r.Gui, "Screen.Board.Page.Content.GemPacks.Header")
			t.expect(gems ~= nil).toBe(true)
			r.L.InViewOf[gems] = true
			b:Step(0.02)
			t.expect(info(r).Sections.GemPacks.Revealed).toBe(true)
			t.expect(info(r).Sections.CoinPacks.Revealed).toBe(false)
			t.expect(calls(r, "Reveal:GemPacks")).toBe(1)
			step(b, T.Reveal.CardDelay + 0.035 * 4 + 0.6)
			t.expect(info(r).Cards.GemPack5.Alpha).toBe(1)
			t.expect(info(r).Sections.GemPacks.HeaderAlpha).toBe(1)
			-- out of view and back: no second drop
			r.L.InViewOf[gems] = false
			b:Step(0.1)
			r.L.InViewOf[gems] = true
			b:Step(0.1)
			t.expect(calls(r, "Reveal:GemPacks")).toBe(1)
			-- a new open: hidden again, once more
			b:PlayClose(nil)
			step(b, 0.8)
			b:Open({})
			b:PlayIntro()
			t.expect(info(r).Sections.GemPacks.Revealed).toBe(false)
			step(b, 0.1)
			t.expect(calls(r, "Reveal:GemPacks")).toBe(2)
			done(r)
		end)

		t.it("RevealOnView off (and touch rows) play every section with the open", function()
			local r = rig({ Attributes = { RevealOnView = false } })
			local b = r.B
			b:Open({})
			b:PlayIntro()
			t.expect(info(r).Intro.Lower).toBe(true)
			t.expect(info(r).Intro.End).toBeCloseTo(ShopPage.IntroEnd.All, 1e-9)
			step(b, O.Start + ShopPage.IntroEnd.All + 0.05)
			t.expect(info(r).Cards.CoinPack5.Alpha).toBe(1)
			t.expect(info(r).Sections.CoinPacks.Revealed).toBe(true)
			done(r)
		end)
	end)

	t.describe("the click rule and Robux buys (D7, M4)", function()
		t.it("a click turns the price into SelectedBuy, stamps its splat, asks to buy; Cancelled = flat again", function()
			local r = opened()
			local b = r.B
			b:_activate("Deal1")
			t.expect(has(r.Calls, "OnBuy Deal1")).toBe(true)
			local look = info(r).Looks.Deal1
			t.expect(look.Selected).toBe(true)
			t.expect(look.Stamped).toBe(true)
			t.expect(calls(r, "InkPress")).toBe(1)
			t.expect(info(r).Purchase.Phase).toBe("Prompt")
			step(b, 0.2)
			t.expect(info(r).Looks.Deal1.Turn).toBeCloseTo(T.Select.Turn.To, 0.05)
			b:Purchase("Deal1", "Cancelled", nil)
			step(b, 0.3)
			t.expect(info(r).Looks.Deal1.Selected).toBe(false)
			t.expect(info(r).Looks.Deal1.Turn).toBeCloseTo(0, 1e-3)
			t.expect(info(r).Purchase).toBeNil()
			done(r)
		end)

		t.it("prices rest flat: a hover grows the price 6 % and lifts its card, no splat, no turn", function()
			local r = opened()
			local b = r.B
			-- a card on the first screen (GEM / COIN PACKS still wait for their scroll-in, M14: their prices sit at 0.8)
			b:_hover("Deal2", true)
			step(b, 0.2)
			local look = info(r).Looks.Deal2
			t.expect(look.Selected).toBe(false)
			t.expect(look.Stamped).toBe(false)
			t.expect(look.Scale).toBeCloseTo(1.06, 1e-3)
			t.expect(info(r).Cards.Deal2.Lift).toBeCloseTo(1, 1e-3)
			b:_hover("Deal2", false)
			step(b, 0.2)
			t.expect(info(r).Looks.Deal2.Scale).toBeCloseTo(1, 1e-3)
			done(r)
		end)

		t.it("Granted: a skin turns ✓ OWNED; a gem pack's gems and a coin pack's coins fly into their counters", function()
			local r = opened()
			local b = r.B
			b:_activate("Deal1")
			b:Purchase("Deal1", "Granted", {})
			step(b, 0.3)
			t.expect(info(r).Prices.Deal1).toBe("Owned")
			t.expect(info(r).Looks.Deal1.StateText).toBe("✓ OWNED")
			-- E6
			b:_activate("GemPack3")
			b:Purchase("GemPack3", "Granted", { Gems = 3000, Balance = 3900 })
			b:SetCounters(143879, 3900) -- the profile arrives meanwhile: held until the gems land
			t.expect(info(r).Counters.Gems.Flying).toBe(true)
			t.expect(info(r).Gems).toBe("900")
			step(b, 1.2)
			t.expect(info(r).Counters.Gems.Flying).toBe(false)
			t.expect(info(r).Gems).toBe("3,900")
			t.expect(info(r).Looks.GemPack3.Selected).toBe(false)
			t.expect(calls(r, "InkGems")).toBe(1)
			-- E15
			b:_activate("CoinPack2")
			b:Purchase("CoinPack2", "Granted", { Coins = 12000, CoinBalance = 155879 })
			t.expect(info(r).Counters.Coins.Flying).toBe(true)
			step(b, 0.1)
			t.expect(info(r).Ink.Flights.Coin).toBe(5)
			step(b, 1.2)
			t.expect(info(r).Coins).toBe("155,879")
			t.expect(info(r).Counters.Coins.Flying).toBe(false)
			t.expect(calls(r, "InkCoins")).toBe(1)
			done(r)
		end)
	end)

	t.describe("gems (M16, M17)", function()
		t.it("a gem price: our confirm with the odds; BUY -> OnConfirm(key, true); the spend; the toast on the spend's beat", function()
			local r = opened()
			local b = r.B
			b:_activate("Offer2")
			t.expect(has(r.Calls, "OnBuy Offer2")).toBe(true)
			local i = info(r)
			t.expect(i.Pop).toBe("GemConfirm")
			t.expect(i.PopView.Name).toBe("Cosmic Vault Crate")
			t.expect(i.PopView.Price).toBe("600")
			-- the stand-in's "BUY 600" or the template's number beside its GemIcon (Figma 2037:83)
			t.expect(i.PopView.Buy == "BUY 600" or i.PopView.Buy == "600").toBe(true)
			if find(r.Gui, "Screen.Board.Pop.GemConfirm.Sub") ~= nil then
				t.expect(i.PopView.Sub).toBe("Epic · Weapon Skin Crate")
			end
			t.expect(i.PopView.Odds).toBe(true)
			t.expect(#i.PopView.Rows).toBe(5)
			t.expect(i.PopView.Rows[5].Rarity).toBe("Legendary")
			t.expect(i.PopView.Compact).toBe(false)
			t.expect(i.Looks.Offer2.Selected).toBe(true)
			-- the pop-up has the input: the page's prices don't buy meanwhile
			b:_activate("Deal1")
			t.expect(has(r.Calls, "OnBuy Deal1")).toBe(false)
			step(b, 0.3)
			t.expect(info(r).PopView.Alpha).toBe(1)
			b:_confirm(true)
			t.expect(has(r.Calls, "OnConfirm Offer2 true")).toBe(true)
			t.expect(info(r).Pop).toBeNil()
			t.expect(info(r).Purchase.Phase).toBe("Sent")
			step(b, 0.2)
			t.expect(info(r).PopView).toBeNil()
			-- the server answers: the spend (E16), and the controller's toast right away
			b:Purchase("Offer2", "Granted", { Gems = -600, Balance = 300 })
			b:Toast({ Template = "CosmicVault", Line1 = "+1 Cosmic Vault Crate", Line2 = "added to your Inventory", Action = "OPEN", ActionKey = "Inventory" })
			t.expect(info(r).Toast).toBeNil()
			t.expect(info(r).Counters.Gems.Gain).toBe("−600")
			t.expect(calls(r, "InkSpend")).toBe(1)
			step(b, T.GemSpend.CountDown.Time + 0.01)
			t.expect(info(r).Gems).toBe("300")
			step(b, T.GemSpend.Fly.Time + 0.04 * 4)
			t.expect(calls(r, "InkLand")).toBe(1)
			step(b, T.GemSpend.ToastDelay - (T.GemSpend.CountDown.Time + 0.01 + T.GemSpend.Fly.Time + 0.16) + 0.02)
			t.expect(info(r).Toast).toBe("+1 Cosmic Vault Crate")
			t.expect(info(r).ToastView.Action).toBe("OPEN")
			step(b, 0.1)
			t.expect(info(r).Looks.Offer2.Selected).toBe(false)
			done(r)
		end)

		t.it("CANCEL, B and the dim answer OnConfirm(key, false) and leave the price flat", function()
			local r = opened()
			local b = r.B
			b:_activate("Offer1")
			t.expect(info(r).Pop).toBe("GemConfirm")
			t.expect(b:HandleBack()).toBe(true)
			t.expect(has(r.Calls, "OnConfirm Offer1 false")).toBe(true)
			t.expect(info(r).Phase).toBe("Shown")
			step(b, 0.3)
			t.expect(info(r).Looks.Offer1.Selected).toBe(false)
			t.expect(info(r).Purchase).toBeNil()
			b:_activate("Offer1")
			b:_dimClicked()
			t.expect(count(r.Calls, "OnConfirm Offer1 false")).toBe(2)
			done(r)
		end)

		t.it("a boost (no odds) opens the shorter confirm, 5 × Quest Reroll", function()
			local r = opened()
			r.B:_activate("Offer3")
			local i = info(r)
			t.expect(i.PopView.Name).toBe("5 × Quest Reroll")
			t.expect(i.PopView.Odds).toBe(false)
			t.expect(i.PopView.Compact).toBe(true)
			t.expect(#i.PopView.Rows).toBe(0)
			done(r)
		end)

		t.it("NotEnough: no SelectedBuy, a shake + grey flick, 'Need 300 more gems', then the page points at GEM PACKS", function()
			local r = opened({ Gems = 300 })
			local b = r.B
			b:_activate("Offer2")
			local i = info(r)
			t.expect(i.Pop).toBeNil()
			t.expect(i.Looks.Offer2.Selected).toBe(false)
			t.expect(i.Looks.Offer2.Stamped).toBe(false)
			t.expect(i.Looks.Offer2.Shaking).toBe(true)
			t.expect(calls(r, "InkFlick")).toBe(1)
			t.expect(calls(r, "InkPress")).toBe(0)
			t.expect(i.Bubble.Text).toBe("Need 300 more gems")
			step(b, T.Deny.BubbleDelay + 0.3)
			t.expect(info(r).Bubble.Shown).toBe(true)
			step(b, T.Deny.PointDelay)
			t.expect(calls(r, "Point:GemPacks")).toBe(1)
			t.expect(has(r.Calls, "ScrollTo GemPacks " .. tostring(T.PageScroll.Point.Time))).toBe(true)
			step(b, T.Point.PageLead + 0.05)
			t.expect(calls(r, "InkPoint")).toBe(1)
			-- the scroll brings both lower sections: they drop in (+0.24, +0.36)
			t.expect(info(r).Sections.GemPacks.Revealed).toBe(true)
			t.expect(info(r).Sections.CoinPacks.Revealed).toBe(true)
			step(b, 1.2)
			t.expect(info(r).Bubble).toBeNil()
			done(r)
		end)
	end)

	t.describe("gifts (M15)", function()
		t.it("gift squares show only while the item can be gifted and pop in when it becomes giftable", function()
			local r = opened()
			local b = r.B
			local i = info(r)
			t.expect(i.Gifts.Featured).toBe(true)
			t.expect(i.Gifts.Deal1).toBe(true)
			t.expect(i.Gifts.Deal2).toBe(false)
			t.expect(i.Gifts.GemPack1).toBe(false)
			t.expect(i.Gifts.Offer1).toBe(false)
			b:SetShop(pageView({ Gifts = { Deal2 = "Ready" } }))
			t.expect(info(r).Gifts.Deal2).toBe(true)
			local pose = find(info(r).Cards.Deal2.Frame, "GiftBtn.Pose")
			b:Step(0.02)
			t.expect(pose.Scale).toBeLessThan(0.5)
			step(b, T.Gift.Appear.Time)
			t.expect(pose.Scale).toBeCloseTo(1, 1e-3)
			b:SetShop(pageView({ Gifts = { Deal1 = "Hidden" } }))
			t.expect(info(r).Gifts.Deal1).toBe(false)
			done(r)
		end)

		t.it("the gift square -> OnGift -> our picker: OWNED rows dimmed and not selectable; pick, search, cancel", function()
			local r = opened()
			local b = r.B
			b:_activate("Gift:Deal1")
			t.expect(has(r.Calls, "OnGift Deal1")).toBe(true)
			t.expect(calls(r, "InkGift")).toBe(1)
			step(b, 0.3)
			local i = info(r)
			t.expect(i.Pop).toBe("GiftPicker")
			t.expect(#i.PopView.Rows).toBe(4)
			t.expect(i.PopView.Rows[1].Display).toBe("SplatQueen")
			t.expect(i.PopView.Rows[4].Owned).toBe(true)
			t.expect(i.PopView.Rows[4].Selectable).toBe(false)
			t.expect(i.PopView.Rows[4].Alpha).toBeCloseTo(0.5, 1e-3)
			t.expect(i.PopView.Rows[1].Selectable).toBe(true)
			if i.PopView.Rows[1].Pill ~= nil then
				t.expect(i.PopView.Rows[1].Pill).toBe(true) -- the template's GIFT pill only where the row can be picked
				t.expect(i.PopView.Rows[4].Pill).toBe(false)
			end
			if find(r.Gui, "Screen.Board.Pop.GiftPicker.Sub") ~= nil then
				t.expect(i.PopView.Sub).toBe("Golden Carp · R$ 349")
			end
			b:_pick(4)
			t.expect(has(r.Calls, "OnGiftPick Deal1 104")).toBe(false)
			t.expect(info(r).Pop).toBe("GiftPicker")
			-- search: 0.4 s of quiet, 3 letters
			b:_search("ab")
			step(b, 0.5)
			t.expect(has(r.Calls, "OnGiftSearch Deal1 ab")).toBe(false)
			b:_search("abc")
			step(b, 0.3)
			t.expect(has(r.Calls, "OnGiftSearch Deal1 abc")).toBe(false)
			step(b, 0.15)
			t.expect(has(r.Calls, "OnGiftSearch Deal1 abc")).toBe(true)
			b:UpdateGiftPicker({ Rows = { { UserId = 555, Name = "abcd", DisplayName = "Abcd", Headshot = "", Owned = false } }, Status = "1 player found" })
			t.expect(#info(r).PopView.Rows).toBe(1)
			t.expect(info(r).PopView.Status).toBe("1 player found")
			b:_pick(1)
			t.expect(has(r.Calls, "OnGiftPick Deal1 555")).toBe(true)
			t.expect(info(r).Pop).toBeNil()
			step(b, 0.2)
			-- again, and cancel with B
			b:_activate("Gift:Featured")
			t.expect(info(r).Pop).toBe("GiftPicker")
			t.expect(b:HandleBack()).toBe(true)
			t.expect(has(r.Calls, "OnGiftCancel Featured")).toBe(true)
			done(r)
		end)

		t.it("GiftSent: the square pops with I16, then the toast 'Gift sent to …!'", function()
			local r = opened()
			local b = r.B
			b:GiftSent("Deal1", { Name = "SplatQueen" })
			t.expect(calls(r, "InkGiftSent")).toBe(1)
			step(b, T.Gift.ToastDelay + 0.05)
			local i = info(r)
			t.expect(i.Toast).toBe("Gift sent to SplatQueen!")
			t.expect(i.ToastView.Line2).toBe("if they're offline, it waits in their gift inbox")
			t.expect(i.ToastView.Action).toBeNil()
			done(r)
		end)
	end)

	t.describe("toasts", function()
		t.it("a toast rises in, holds, leaves; its action answers OnToastAction(ActionKey); Notice is a toast line", function()
			local r = opened()
			local b = r.B
			b:Toast({ Template = "NeonArcade", Line1 = "+1 Neon Arcade Crate", Line2 = "added to your Inventory", Action = "OPEN", ActionKey = "Crate:NeonArcade" })
			b:Step(0)
			t.expect(info(r).ToastView.Alpha).toBe(0)
			step(b, T.Toast.Rise.Time)
			t.expect(info(r).ToastView.Alpha).toBe(1)
			t.expect(info(r).ToastView.Action).toBe("OPEN")
			b:_toastAction()
			t.expect(has(r.Calls, "OnToastAction Crate:NeonArcade")).toBe(true)
			step(b, T.Toast.Leave.Time + 0.05)
			t.expect(info(r).Toast).toBeNil()
			b:Notice("Coming soon", "Error")
			t.expect(info(r).Toast).toBe("Coming soon")
			step(b, T.Toast.Hold + T.Toast.Leave.Time + 0.05)
			t.expect(info(r).Toast).toBeNil()
			done(r)
		end)
	end)

	t.describe("the page: pointing, the pad, section jumps (M8, M12, M13, D43, D44)", function()
		t.it("'+' asks the controller (D44); PointAt scrolls 0.52 s after 0.08, the header pops with its splat, prices bump", function()
			local r = opened()
			local b = r.B
			b:_activate("Coins")
			t.expect(has(r.Calls, "OnPlus Coins")).toBe(true)
			t.expect(has(r.Calls, "ScrollTo CoinPacks " .. tostring(T.PageScroll.Point.Time))).toBe(false)
			step(b, T.Point.PlusDelay + 0.01)
			t.expect(has(r.Calls, "ScrollTo CoinPacks " .. tostring(T.PageScroll.Point.Time))).toBe(true)
			step(b, T.Point.PageLead + 0.02)
			t.expect(calls(r, "InkPoint")).toBe(1)
			local pose = find(r.Gui, "Screen.Board.Page.Content.CoinPacks.Header.Pose")
			step(b, 0.1)
			t.expect(pose.Scale).toBeGreaterThan(1)
			t.expect(info(r).Point.Section).toBe("CoinPacks")
			t.expect(info(r).Looks.CoinPack1.Scale).toBeGreaterThan(1) -- the prices bump 0.10 s after the header, 50 ms apart
			b:_activate("Gems")
			t.expect(has(r.Calls, "OnPlus Gems")).toBe(true)
			done(r)
		end)

		t.it("the pad graph (D43): rows by column, the wide card catches columns 5-6, the Featured holds 1-3", function()
			local r = opened({ Device = "Gamepad" })
			local b = r.B
			b:_focus("Featured")
			t.expect(b:_move("Right")).toBe("Deal1")
			t.expect(b:_move("Down")).toBe("Offer1")
			t.expect(b:_move("Down")).toBe("GemPack4")
			t.expect(b:_move("Down")).toBe("CoinPack4")
			t.expect(b:_move("Down")).toBe("Back")
			b:_focus("Offer3")
			t.expect(b:_move("Down")).toBe("GemPack5")
			b:_focus("Offer2")
			t.expect(b:_move("Down")).toBe("GemPack5")
			t.expect(b:_move("Up")).toBe("Offer2")
			b:_focus("GemPack2")
			t.expect(b:_move("Up")).toBe("Featured")
			b:_focus("Deal3")
			t.expect(b:_move("Up")).toBe("Gems")
			b:_focus("Deal1")
			t.expect(b:_move("Left")).toBe("Featured")
			b:_focus("GemPack5")
			t.expect(b:_move("Left")).toBe("GemPack4")
			t.expect(info(r).Focus).toBe("GemPack4")
			step(b, 0.2)
			t.expect(info(r).Ring.Alpha).toBeGreaterThan(0.9)
			local glyphs = info(r).Ring.Glyphs
			if glyphs.A ~= nil then
				-- a gem pack: A only; a deal that gifts and inspects: A, X, Y
				t.expect(glyphs.A).toBe(true)
				t.expect(glyphs.X).toBe(false)
				t.expect(glyphs.Y).toBe(false)
				b:_focus("Deal1")
				step(b, 0.05)
				glyphs = info(r).Ring.Glyphs
				t.expect(glyphs.X).toBe(true)
				t.expect(glyphs.Y).toBe(true)
				b:_focus("GemPack4")
				step(b, 0.05)
			end
			t.expect(has(r.Calls, "Follow Card_GemPack4 " .. tostring(T.PageScroll.Section.Time))).toBe(true)
			done(r)
		end)

		t.it("RB / LB jump sections and move the ring to the first price; PageDown / PageUp jump on a keyboard", function()
			local r = opened({ Device = "Gamepad" })
			local b = r.B
			b:_focus("Featured")
			t.expect(b:CycleTab(1)).toBe(true)
			t.expect(info(r).Focus).toBe("Deal1")
			t.expect(has(r.Calls, "ScrollTo Deals " .. tostring(T.PageScroll.Section.Time))).toBe(true)
			b:CycleTab(1)
			t.expect(info(r).Focus).toBe("Offer1")
			b:CycleTab(1)
			t.expect(info(r).Focus).toBe("GemPack1")
			step(b, (T.Reveal.SectionDelay or 0.10) + 0.02)
			t.expect(info(r).Sections.GemPacks.Revealed).toBe(true)
			b:CycleTab(1)
			t.expect(info(r).Focus).toBe("CoinPack1")
			t.expect(b:CycleTab(1)).toBe(false)
			b:CycleTab(-1)
			t.expect(info(r).Focus).toBe("GemPack1")
			done(r)
			local k = opened()
			k.L.Section = "Featured"
			t.expect(k.B:_key(Enum.KeyCode.PageDown)).toBe(true)
			t.expect(has(k.Calls, "ScrollTo Deals " .. tostring(T.PageScroll.Section.Time))).toBe(true)
			k.L.Section = "GemPacks"
			t.expect(k.B:_key(Enum.KeyCode.PageUp)).toBe(true)
			t.expect(has(k.Calls, "ScrollTo Offers " .. tostring(T.PageScroll.Section.Time))).toBe(true)
			done(k)
		end)

		t.it("X gifts the focused card (when giftable), Y inspects the Featured and the deals", function()
			local r = opened({ Device = "Gamepad" })
			local b = r.B
			b:_focus("Deal1")
			t.expect(b:_key(Enum.KeyCode.ButtonX)).toBe(true)
			t.expect(has(r.Calls, "OnGift Deal1")).toBe(true)
			b:HandleBack()
			step(b, 0.2)
			b:_focus("Deal2")
			t.expect(b:_key(Enum.KeyCode.ButtonX)).toBe(false)
			t.expect(b:_key(Enum.KeyCode.ButtonY)).toBe(true)
			t.expect(has(r.Calls, "OnInspect Deal2")).toBe(true)
			b:_focus("Offer1")
			t.expect(b:_key(Enum.KeyCode.ButtonY)).toBe(false)
			b:_focus("Featured")
			t.expect(b:_key(Enum.KeyCode.ButtonY)).toBe(true)
			t.expect(has(r.Calls, "OnInspect Featured")).toBe(true)
			done(r)
		end)
	end)

	t.describe("close and lifecycle", function()
		t.it("HandleBack: a pop-up first, then M9 folds the cards on screen, then Back runs once", function()
			local r = opened()
			local b = r.B
			b:_activate("Offer2")
			t.expect(b:HandleBack()).toBe(true)
			t.expect(info(r).Phase).toBe("Shown")
			step(b, 0.2)
			t.expect(b:HandleBack()).toBe(true)
			t.expect(has(r.Calls, "OnBack")).toBe(true)
			t.expect(info(r).Phase).toBe("Closing")
			t.expect(info(r).Close.Folds).toBeGreaterThan(0)
			local total = info(r).Close.Total
			step(b, total + 0.05)
			t.expect(info(r).Phase).toBe("Closed")
			task.wait()
			task.wait()
			t.expect(r.Backs[1]).toBe(1)
			t.expect(b:HandleBack()).toBe(false)
			done(r)
		end)

		t.it("Destroy mid-open leaves no runtime part, no card clone, the slots shown and the authored rest", function()
			local r = rig()
			local b = r.B
			b:Open({})
			b:PlayIntro()
			b:_activate("Deal1")
			step(b, O.Start + 0.2)
			b:Destroy()
			task.wait()
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute(ShopPage.RuntimeAttribute) == true and not d:IsA("UIScale") then
					t.fail("runtime part left: " .. d:GetFullName())
				end
				if string.sub(d.Name, 1, 5) == "Card_" then
					t.fail("card clone left: " .. d:GetFullName())
				end
			end
			t.expect(find(r.Gui, "Screen.Board.Page.Content.GemPacks.Cards.Slot5").Visible).toBe(true)
			local source = StandIn.template()
			if source ~= nil then
				local authored = find(source, "Screen.Board.Page.Content.Featured")
				t.expect(find(r.Gui, "Screen.Board.Page.Content.Featured").Position).toBe(authored.Position)
			end
			r.Folder:Destroy()
		end)

		t.it("binds the StandIn and the real template alike (when it exists) and never touches the template", function()
			local s = rig({ StandIn = true })
			t.expect(info(s).StandIn).toBe(true)
			s.B:Open({})
			s.B:PlayIntro()
			step(s.B, O.Start + ShopPage.IntroEnd.First + 0.1)
			t.expect(info(s).Phase).toBe("Shown")
			done(s)
			local source = StandIn.template()
			if source == nil then
				return
			end
			for _, d in source:GetDescendants() do
				if d:GetAttribute(ShopPage.RuntimeAttribute) ~= nil then
					t.fail("runtime part in the template: " .. d:GetFullName())
				end
			end
			t.expect(ServerStorage:FindFirstChild(FOLDER)).toBeNil()
		end)

		t.it("with the real ShopLayout (whatever it is today) the page binds, opens and closes", function()
			local r = rig({ RealLayout = true })
			local b = r.B
			b:Open({})
			b:PlayIntro()
			step(b, O.Start + ShopPage.IntroEnd.All + 0.1)
			t.expect(info(r).Phase).toBe("Shown")
			t.expect(info(r).Sections.CoinPacks.Cards).toBe(5)
			b:PlayClose(nil)
			step(b, 1)
			t.expect(info(r).Phase).toBe("Closed")
			done(r)
		end)

		-- (lead, 2026-11-12) the live playtest found cards lifted 8-15 px and the waiting pack cards ~88,000 px off the
		-- page: the real layout's Adopt snapshots a card's parts, not the card, so Rest(card) was its live box and the
		-- card's rise added up every frame (this spec's fake layout records the card too, so it never showed)
		t.it("with the real ShopLayout a card's rise never adds up: shown cards rest in their slots, waiting cards hold still", function()
			local r = rig({ RealLayout = true })
			local b = r.B
			b:Open({})
			b:PlayIntro()
			step(b, O.Start + ShopPage.IntroEnd.All + 0.1)
			local function card(key: string): GuiObject
				local c = r.Gui:FindFirstChild("Card_" .. key, true)
				assert(c ~= nil and c:IsA("GuiObject"), "no Card_" .. key)
				return c :: GuiObject
			end
			for _, key in { "Deal1", "Deal2", "Deal3", "Offer1", "Offer2", "Offer3" } do
				local p = card(key).Position
				t.expect(p.Y.Scale).toBeCloseTo(0.5, 1e-6)
				t.expect(p.Y.Offset).toBe(0)
			end
			local before = { card("GemPack1").Position, card("CoinPack5").Position }
			step(b, 1)
			for i, key in { "GemPack1", "CoinPack5" } do
				local p = card(key).Position
				t.expect(p.Y.Scale).toBeCloseTo(before[i].Y.Scale, 1e-9)
				t.expect(math.abs(p.Y.Scale - 0.5) < 0.25).toBe(true) -- at most the rise's 14 px above its rest
			end
			done(r)
		end)
	end)
end

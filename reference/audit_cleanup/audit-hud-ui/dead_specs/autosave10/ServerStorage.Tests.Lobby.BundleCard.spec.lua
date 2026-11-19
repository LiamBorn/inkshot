--!strict
-- Lobby/BundleCard (weapon showroom, 2026-10-08; stream C): the bundle card MonetizationPackScreen on detached,
-- script-free clones of the live template (never edited): its part contract (PLAN §2 names, S14 Robux icon, S15
-- close button, all anchors 0.5), the countdown's format and once-a-second writes, the join popup's rule (S6), the
-- bundle pick, the binder's fill and buttons, and the shared StoreButtons on the card.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local ScreenPolicy = require(Controllers.UiScreens.ScreenPolicy)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local Common = require(Lobby.Common)
local MonetizationPackScreen = require(Lobby.Screens.MonetizationPackScreen)

local DAY = 86400

local function templates(): Instance?
	return (ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui))
end

local function clone(): ScreenGui?
	local folder = templates()
	local template = if folder ~= nil then folder:FindFirstChild(Keys.UiScreens.MonetizationPackScreen) else nil
	if template == nil or not template:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(template, nil, 46)
end

local function bundle(): BundleCatalog.Bundle
	return BundleCatalog.get("TestBundle") :: BundleCatalog.Bundle
end

local function newCard(gui: ScreenGui, log: { string }, buyResult: boolean?)
	return MonetizationPackScreen.new(gui, {
		Inspect = function()
			table.insert(log, "Inspect")
		end,
		Close = function()
			table.insert(log, "Close")
		end,
		Buy = function(): boolean
			table.insert(log, "Buy")
			return buyResult ~= false
		end,
		Gift = function()
			table.insert(log, "Gift")
		end,
		Expired = function()
			table.insert(log, "Expired")
		end,
	})
end

return function(t: TestKit.Context)
	t.describe("rules (pure)", function()
		t.it("formats the countdown like the design and counts down from EndsAt", function()
			t.expect(BundleCatalog.formatCountdown(100 * DAY + 43 * 60 + 23)).toBe("100D 00H 43M 23S")
			local b = bundle()
			t.expect(MonetizationPackScreen.countdownText(b, b.EndsAt - (100 * DAY + 43 * 60 + 23))).toBe("100D 00H 43M 23S")
			t.expect(MonetizationPackScreen.countdownText(b, b.EndsAt - 59.4)).toBe("0D 00H 00M 59S")
			t.expect(MonetizationPackScreen.countdownText(b, b.EndsAt + 10)).toBe("0D 00H 00M 00S")
		end)

		t.it("pops once per join after the lobby intro, waits while busy, skips owned / nothing on sale (S6)", function()
			local b = bundle()
			local base: MonetizationPackScreen.PopContext = {
				Pending = true,
				InLobby = true,
				LobbyScreen = true,
				Busy = false,
				IntroDone = true,
				Known = true,
				Waited = 0,
				Bundle = b,
			}
			local function decide(changes: { [string]: any }): string
				local ctx = table.clone(base) :: any
				for key, value in changes do
					ctx[key] = value
				end
				return MonetizationPackScreen.popDecision(ctx)
			end
			t.expect(decide({})).toBe("Show")
			t.expect(decide({ Pending = false })).toBe("Skip") -- this join's popup already happened
			t.expect(decide({ InLobby = false })).toBe("Wait") -- in a round
			t.expect(decide({ LobbyScreen = false })).toBe("Wait") -- the shop / loadouts are open
			t.expect(decide({ Busy = true })).toBe("Wait") -- deploying, the vote, the settings panel
			t.expect(decide({ IntroDone = false })).toBe("Wait") -- the lobby's entrance intro still plays
			t.expect(decide({ Known = false, Waited = 2 })).toBe("Wait") -- ownership unknown yet
			t.expect(decide({ Known = false, Waited = MonetizationPackScreen.KnownWait })).toBe("Show")
			local none = table.clone(base)
			none.Bundle = nil -- owned, or nothing on sale
			t.expect(MonetizationPackScreen.popDecision(none)).toBe("Skip")
		end)

		-- (2026-11-06, live audit #3: reference/live_audit_2026-11-06/fixes/ui_join) live, every match -> lobby trip is a
		-- new client session, so "once per join" popped the card after every match, with an unbuyable SOON price
		t.it("(2026-11-06) skips a trip back from a match server and, live, a bundle whose product isn't made", function()
			local base: MonetizationPackScreen.PopContext = {
				Pending = true,
				InLobby = true,
				LobbyScreen = true,
				Busy = false,
				IntroDone = true,
				Known = true,
				Waited = 0,
				Bundle = bundle(),
			}
			local function with(changes: { [string]: any }): MonetizationPackScreen.PopContext
				local ctx = table.clone(base) :: any
				for key, value in changes do
					ctx[key] = value
				end
				return ctx
			end
			-- nil (an older caller) keeps the old rule
			t.expect(MonetizationPackScreen.popReason(base)).toBe("Show")
			t.expect(MonetizationPackScreen.popDecision(with({ TripBack = false, Buyable = true }))).toBe("Show")
			-- a trip back: skipped for the session at once, even before the intro or while busy
			t.expect(MonetizationPackScreen.popDecision(with({ TripBack = true }))).toBe("Skip")
			t.expect(MonetizationPackScreen.popReason(with({ TripBack = true, IntroDone = false, Busy = true }))).toBe("TripBack")
			t.expect(MonetizationPackScreen.popDecision(with({ TripBack = true, IntroDone = false }))).toBe("Skip")
			-- an unbuyable bundle: skipped when the card would show (the waits still come first)
			t.expect(MonetizationPackScreen.popDecision(with({ Buyable = false }))).toBe("Skip")
			t.expect(MonetizationPackScreen.popReason(with({ Buyable = false }))).toBe("Unbuyable")
			t.expect(MonetizationPackScreen.popDecision(with({ Buyable = false, Busy = true }))).toBe("Wait")
			-- every other reason
			t.expect(MonetizationPackScreen.popReason(with({ Pending = false, TripBack = true }))).toBe("Done")
			t.expect(MonetizationPackScreen.popReason(with({ LobbyScreen = false }))).toBe("Away")
			t.expect(MonetizationPackScreen.popReason(with({ Known = false, Waited = 1 }))).toBe("Unknown")
			local none = with({ Buyable = false }) :: any
			none.Bundle = nil
			t.expect(MonetizationPackScreen.popReason(none)).toBe("NoBundle")
		end)

		-- (2026-11-11, Update List build D14; reference/update_list/build/ul-lobby/CHANGES.md) the Update List opens by itself
		-- once per new update through this card's gate, before the card; the card waits while it is open or still owed
		t.it("(2026-11-11) the Update List's join pop: the card's gate, first, once per new update (D14)", function()
			local base: MonetizationPackScreen.UpdateListContext = {
				Pending = true,
				InLobby = true,
				LobbyScreen = true,
				Busy = false,
				IntroDone = true,
				Known = true,
				Waited = 0,
				TripBack = false,
				Controller = true,
				Bound = true,
				Latest = 5,
				Wanted = true,
			}
			local function with(changes: { [string]: any }): MonetizationPackScreen.UpdateListContext
				local ctx = table.clone(base) :: any
				for key, value in changes do
					ctx[key] = value
				end
				return ctx
			end
			local function reason(changes: { [string]: any }): string
				return MonetizationPackScreen.updateListReason(with(changes))
			end
			local function decide(changes: { [string]: any }): string
				return MonetizationPackScreen.updateListDecision(with(changes))
			end
			t.expect(reason({})).toBe("Show")
			t.expect(decide({})).toBe("Show")
			t.expect(reason({ Pending = false })).toBe("Done")
			t.expect(decide({ Pending = false })).toBe("Skip")
			-- never after a match (a trip back), even before the intro or while busy
			t.expect(reason({ TripBack = true, IntroDone = false, Busy = true })).toBe("TripBack")
			t.expect(decide({ TripBack = true })).toBe("Skip")
			-- switched off (no controller / Enabled = false) or an empty log (D23): skipped at once
			t.expect(reason({ Controller = false, Busy = true })).toBe("Off")
			t.expect(decide({ Controller = false })).toBe("Skip")
			t.expect(reason({ Latest = 0, IntroDone = false })).toBe("Empty")
			t.expect(decide({ Latest = 0 })).toBe("Skip")
			-- the card's waits: in a round, another menu up, busy (settings / deploy / vote / results / the loading
			-- screen), the lobby's intro still playing
			for _, change in { { InLobby = false }, { LobbyScreen = false }, { Busy = true }, { IntroDone = false } } do
				t.expect(reason(change)).toBe("Away")
				t.expect(decide(change)).toBe("Wait")
			end
			-- the profile (LastSeenUpdate) or the screen not there yet: up to KnownWait, then the screen rule
			t.expect(decide({ Known = false, Waited = 2 })).toBe("Wait")
			t.expect(decide({ Known = false, Waited = MonetizationPackScreen.KnownWait })).toBe("Show")
			t.expect(decide({ Bound = false, Waited = 2 })).toBe("Wait")
			t.expect(reason({ Bound = false, Waited = MonetizationPackScreen.KnownWait })).toBe("Unbound")
			t.expect(decide({ Bound = false, Waited = MonetizationPackScreen.KnownWait })).toBe("Skip")
			-- nothing new for this player (LastSeenUpdate), AutoOpen off or shown already: ShouldAutoOpen() says no
			t.expect(reason({ Wanted = false })).toBe("Seen")
			t.expect(decide({ Wanted = false })).toBe("Skip")
			local unasked = with({}) :: any
			unasked.Wanted = nil
			t.expect(MonetizationPackScreen.updateListReason(unasked)).toBe("Seen")
		end)

		t.it("(2026-11-11) the bundle card waits while the Update List is open or still owed, then pops (D14)", function()
			local base: MonetizationPackScreen.PopContext = {
				Pending = true,
				InLobby = true,
				LobbyScreen = true,
				Busy = false,
				IntroDone = true,
				Known = true,
				Waited = 0,
				Bundle = bundle(),
			}
			local function with(changes: { [string]: any }): MonetizationPackScreen.PopContext
				local ctx = table.clone(base) :: any
				for key, value in changes do
					ctx[key] = value
				end
				return ctx
			end
			t.expect(MonetizationPackScreen.popReason(with({ UpdateList = true }))).toBe("UpdateList")
			t.expect(MonetizationPackScreen.popDecision(with({ UpdateList = true }))).toBe("Wait")
			-- closed (or never owed): the card pops as before; nil (an older caller) keeps the old rule
			t.expect(MonetizationPackScreen.popDecision(with({ UpdateList = false }))).toBe("Show")
			t.expect(MonetizationPackScreen.popDecision(base)).toBe("Show")
			-- the card's own skips and its other waits come first
			t.expect(MonetizationPackScreen.popReason(with({ UpdateList = true, TripBack = true }))).toBe("TripBack")
			t.expect(MonetizationPackScreen.popReason(with({ UpdateList = true, Pending = false }))).toBe("Done")
			t.expect(MonetizationPackScreen.popReason(with({ UpdateList = true, LobbyScreen = false }))).toBe("Away")
		end)

		t.it("(2026-11-06) reads a trip back from the TeleportData as the server does, and the product rule", function()
			local MatchReconnect = require(
				game:GetService("ServerScriptService").Server.Services.MatchmakingService.MatchReconnect
			) :: any
			for _, data in { { Kind = "Return", Reason = "MatchEnded" }, { Kind = "Match" }, {}, "Return", false } do
				t.expect(MonetizationPackScreen.isTripBack(data)).toBe(MatchReconnect.isTripBack({ TeleportData = data }))
			end
			t.expect(MonetizationPackScreen.isTripBack({ Kind = "Return", FromMatchId = "M1", Reason = "Quit" })).toBe(true)
			t.expect(MonetizationPackScreen.isTripBack({ Kind = "Match" })).toBe(false)
			t.expect(MonetizationPackScreen.isTripBack(nil)).toBe(false)
			-- the product rule: live needs a created product; Studio's test purchases take an unmade one
			local b = bundle()
			t.expect(MonetizationPackScreen.productReady({ ProductId = 123456 } :: any, false)).toBe(true)
			t.expect(MonetizationPackScreen.productReady({ ProductId = 0 } :: any, false)).toBe(false)
			t.expect(MonetizationPackScreen.productReady({ ProductId = 0 } :: any, true)).toBe(true)
			t.expect(MonetizationPackScreen.productReady(b, false)).toBe(b.ProductId > 0)
			t.expect(MonetizationPackScreen.productReady(nil, true)).toBe(false)
			-- here (Studio, no LocalPlayer, no TeleportData): buyable, not a trip back
			t.expect(MonetizationPackScreen.buyable(b)).toBe(true)
			t.expect(MonetizationPackScreen.tripBack()).toBe(false)
			-- the controller hands both to the popup (LobbyController.popupContext), when its source can be read
			local ok, source = pcall(function(): any
				return (Lobby :: any).Source
			end)
			if ok and type(source) == "string" then
				t.expect(string.find(source, "TripBack = MonetizationPackScreen.tripBack(),", 1, true) ~= nil).toBe(true)
				t.expect(string.find(source, "Buyable = MonetizationPackScreen.buyable(bundle),", 1, true) ~= nil).toBe(true)
			end
		end)

		t.it("picks the first bundle on sale; owned ones only when asked (the shop's entry)", function()
			local b = bundle()
			local bundles = { TestBundle = b }
			local yes = function(_x: BundleCatalog.Bundle): boolean
				return true
			end
			local no = function(_x: BundleCatalog.Bundle): boolean
				return false
			end
			t.expect(MonetizationPackScreen.pickBundle({ "TestBundle" }, bundles, yes, no, false)).toBe(b)
			t.expect(MonetizationPackScreen.pickBundle({ "TestBundle" }, bundles, yes, yes, false)).toBeNil()
			t.expect(MonetizationPackScreen.pickBundle({ "TestBundle" }, bundles, yes, yes, true)).toBe(b)
			t.expect(MonetizationPackScreen.pickBundle({ "TestBundle" }, bundles, no, no, true)).toBeNil()
			t.expect(MonetizationPackScreen.pickBundle({ "Missing" }, bundles, yes, no, true)).toBeNil()
		end)

		t.it("is a non-exclusive modal popup over the menus, below the results", function()
			local rule = ScreenPolicy.rule(Keys.UiScreens.MonetizationPackScreen)
			t.expect(rule.Layer).toBe("Popup")
			local layer = ScreenPolicy.layer(Keys.UiScreens.MonetizationPackScreen)
			t.expect(layer.Exclusive).toBe(false)
			t.expect(layer.Modal).toBe(true)
			t.expect(ScreenPolicy.freesCursor(Keys.UiScreens.MonetizationPackScreen)).toBe(true)
			local order = ScreenPolicy.displayOrder(Keys.UiScreens.MonetizationPackScreen)
			t.expect(order).toBe(46)
			t.expect(order).toBeGreaterThan(ScreenPolicy.displayOrder(Keys.UiScreens.WeaponShopScreen))
			t.expect(order).toBeLessThan(ScreenPolicy.displayOrder(Keys.UiScreens.JudgingScreen))
		end)
	end)

	local folder = templates()
	if folder == nil or folder:FindFirstChild(Keys.UiScreens.MonetizationPackScreen) == nil then
		t.skip("the card's template (needs StarterGui.UI.MonetizationPackScreen)", function() end)
		return
	end

	t.describe("template", function()
		t.it("has the card's parts, anchored 0.5, disabled, with a design size", function()
			local template = (templates() :: Instance):FindFirstChild(Keys.UiScreens.MonetizationPackScreen) :: ScreenGui
			t.expect(template.Enabled).toBe(false)
			t.expect(type(template:GetAttribute(Keys.UiAttributes.DesignWidth))).toBe("number")
			for _, path in MonetizationPackScreen.Parts do
				if Common.find(template, path) == nil then
					t.fail("missing " .. path)
				end
			end
			for _, item in template:GetDescendants() do
				if item:IsA("GuiObject") and item.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail("not anchored 0.5, 0.5: " .. item:GetFullName())
				end
			end
			local price = Common.find(template, "Screen.Bundle.ChestSingle.PriceBtn") :: Instance
			local close = Common.find(template, "Screen.Bundle.CloseBtn") :: Instance
			t.expect(price:IsA("GuiButton")).toBe(true)
			t.expect(close:IsA("GuiButton")).toBe(true)
			t.expect((Common.find(template, "Screen.Bundle.InspectBtn") :: Instance):IsA("GuiButton")).toBe(true)
			t.expect((Common.find(template, "Screen.Backdrop") :: GuiObject).Active).toBe(true)
		end)
	end)

	t.describe("binder (detached clone)", function()
		t.it("fills the card from BundleCatalog: title, chest, value, NEW!, the countdown once a second", function()
			local gui = clone() :: ScreenGui
			local log: { string } = {}
			local card = newCard(gui, log)
			local b = bundle()
			local now = b.StartsAt + 2 * DAY + 3600 + 5.5 -- mid-second: the shown second changes 0.5 s later
			card:SetBundle(b, now)
			local info = card:Inspect()
			t.expect(info.Missing).toEqual({})
			t.expect(info.Title).toBe(b.DisplayName)
			t.expect(info.Value).toBe(b.ValueText)
			t.expect(info.Image).toBe(b.CardImage)
			t.expect(info.New).toBe(true)
			t.expect(info.Timer).toBe(MonetizationPackScreen.countdownText(b, now))
			-- written per second, not per frame
			card:Tick(now + 0.4)
			t.expect(card:Inspect().Timer).toBe(MonetizationPackScreen.countdownText(b, now))
			card:Tick(now + 0.6)
			t.expect(card:Inspect().Timer).never.toBe(MonetizationPackScreen.countdownText(b, now))
			t.expect(card:Inspect().Timer).toBe(MonetizationPackScreen.countdownText(b, now + 0.6))
			-- NEW! is gone after NewUntil (StartsAt + 7 days by default)
			card:SetBundle(b, b.StartsAt + 8 * DAY)
			t.expect(card:Inspect().New).toBe(false)
			-- at 0 the card closes (once)
			card:Tick(b.EndsAt + 1)
			card:Tick(b.EndsAt + 2.5)
			task.wait()
			local expired = 0
			for _, entry in log do
				if entry == "Expired" then
					expired += 1
				end
			end
			t.expect(expired).toBe(1)
			card:Destroy()
			gui:Destroy()
		end)

		t.it("routes Inspect (button and card body), Close, Gift and Buy; gamepad starts on Inspect", function()
			local gui = clone() :: ScreenGui
			local log: { string } = {}
			local card = newCard(gui, log)
			card:SetBundle(bundle(), bundle().StartsAt + 60)
			card.Buttons:Sync({ PriceRobux = 160, OnSale = true, Owned = false, Purchasable = true }, true)
			UiFx.Activate(Common.find(gui, "Screen.Bundle.InspectBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Bundle.ChestSingle.LobbyBodyHit") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Bundle.CloseBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Bundle.ChestSingle.GiftBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Bundle.ChestSingle.PriceBtn") :: Instance)
			t.expect(log).toEqual({ "Inspect", "Inspect", "Close", "Gift", "Buy" })
			t.expect(card:GetDefault()).toBe(Common.find(gui, "Screen.Bundle.InspectBtn"))
			card:Destroy()
			gui:Destroy()
		end)

		t.it("shows the store's states on the price button: price + Robux, waiting, cancelled, owned, soon", function()
			local gui = clone() :: ScreenGui
			local log: { string } = {}
			local card = newCard(gui, log)
			card:SetBundle(bundle(), bundle().StartsAt + 60)
			local price = Common.find(gui, "Screen.Bundle.ChestSingle.PriceBtn") :: Instance
			-- no store yet (the request's remote is missing): SOON, a press sends nothing
			card.Buttons:Sync(nil, false)
			t.expect(card:Inspect().Store.Price).toBe("SOON")
			UiFx.Activate(price)
			t.expect(#log).toBe(0)
			-- the store is there but the product isn't (ids still 0): no price, still SOON
			card.Buttons:Sync({ OnSale = true, Owned = false, Purchasable = false, Giftable = false }, true)
			t.expect(card:Inspect().Store.Price).toBe("SOON")
			t.expect(card:Inspect().Store.State).toBe("Unavailable")
			-- the store's price, with the Robux icon
			card.Buttons:Sync({ PriceRobux = 1200, OnSale = true, Owned = false, Purchasable = true }, true)
			local store = card:Inspect().Store
			t.expect(store.State).toBe("Idle")
			t.expect(store.Price).toBe("1,200")
			t.expect(store.RobuxShown).toBe(true)
			-- press: waiting ("···"), more presses are ignored; the prompt closed: back to the price
			UiFx.Activate(price)
			UiFx.Activate(price)
			t.expect(log).toEqual({ "Buy" })
			t.expect(card:Inspect().Store.Price).toBe("···")
			card.Buttons:Sync({ PriceRobux = 1200, OnSale = true, Owned = false, Purchasable = true }, true)
			t.expect(card:Inspect().Store.State).toBe("Waiting") -- a catalog never interrupts the prompt
			card.Buttons:Result(false, "Cancelled")
			t.expect(card:Inspect().Store.State).toBe("Idle")
			-- bought: OWNED
			UiFx.Activate(price)
			card.Buttons:Result(true, nil)
			store = card:Inspect().Store
			t.expect(store.State).toBe("Owned")
			t.expect(store.Price).toBe("OWNED ✓")
			t.expect(store.RobuxShown).toBe(false)
			card:Destroy()
			gui:Destroy()
		end)

		t.it("never leaves anything in the card's template", function()
			local template = (templates() :: Instance):FindFirstChild(Keys.UiScreens.MonetizationPackScreen) :: Instance
			for _, descendant in template:GetDescendants() do
				if descendant:GetAttribute(Common.RuntimeAttribute) ~= nil then
					t.fail("runtime instance in the template: " .. descendant:GetFullName())
				end
			end
		end)
	end)
end

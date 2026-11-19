--!strict
--[[
	Inventory/InventoryController (InkShot Inventory build, helper C2, 2026-10-13; build/CONTRACT.md "C2", PLAN.md §3,
	§6): the pure rules in InventoryController.Flow (the view read, the show-end maths, the wipe / return times, the held
	count, the NEW baseline, the badge, Quest Reroll's slot, refusal notices) and the controller's flows on a stand-in
	environment and binder (:UseEnv / :UseBinder): OPEN ×N -> throw -> wipe-away -> return wipe -> entrance + count
	punch, refusals, timeouts, a deploy or a screen change mid-show, USE, the badge. Edit mode: no Studio state touched.
	(2026-10-13, user request: walk around while the crates open) WalkDuringShow on a stand-in lobby flow: Back to the
	lobby under the cover, the return through OpenScreen, none over a pop-up or after a mid-show reopen; off = as built.
	HideLobbyHud: the lobby buttons away under the same cover, back when the show ends on the plain lobby.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InventoryController = require(Controllers.InventoryController) :: any
local Flow = require(Controllers.InventoryController.Flow) :: any
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath) :: any

local ME = 4242
local CRATE = "StreetPaint"

-- A stand-in binder: records every call (SetState keeps the states).
local function fakeBinder(): any
	local b = { Calls = {} :: { { any } }, States = {} :: { any } }
	local function record(name: string)
		return function(self: any, ...: any)
			table.insert(self.Calls, { name, ... })
		end
	end
	b.SetState = function(self: any, s: any)
		table.insert(self.States, s)
	end
	b.Throw = function(self: any, id: string): number
		table.insert(self.Calls, { "Throw", id })
		return 0.42
	end
	b.Feedback = record("Feedback")
	b.PlayEntrance = record("PlayEntrance")
	b.PunchCount = record("PunchCount")
	b.Reset = record("Reset")
	b.Step = function(_self: any, _dt: number) end
	b.GetDefault = function(_self: any): any
		return nil
	end
	b.Inspect = function(_self: any): any
		return {}
	end
	function b.names(self: any): { string }
		local out = {}
		for _, entry in self.Calls do
			table.insert(out, entry[1])
		end
		return out
	end
	function b.last(self: any, name: string): { any }?
		for i = #self.Calls, 1, -1 do
			if self.Calls[i][1] == name then
				return self.Calls[i]
			end
		end
		return nil
	end
	function b.count(self: any, name: string): number
		local n = 0
		for _, entry in self.Calls do
			if entry[1] == name then
				n += 1
			end
		end
		return n
	end
	return b
end

local function world(): (any, any)
	local w = {
		Now = 1000,
		Unix = 1700000000,
		InLobby = true,
		Shown = false,
		Revealed = true,
		FireOk = true,
		WipeOk = true,
		LobbyScreen = "InventoryScreen" :: string?,
		Lobby = nil :: any,
		Overlaid = false, -- a pop-up (the Equip frame, Settings) over the lobby
		LobbyHudShown = false, -- the lobby HUD (LobbyScreen): under the Inventory at the start
		HudCalls = {} :: { boolean },
		Fired = {} :: { { any } },
		Shows = {} :: { any },
		Hides = {} :: { any },
		Wipes = {} :: { { any } },
	}
	local env = {
		UserId = function(): number
			return ME
		end,
		Clock = function(): number
			return w.Now
		end,
		Unix = function(): number
			return w.Unix
		end,
		InLobby = function(): boolean
			return w.InLobby
		end,
		Fire = function(name: string, payload: any): (boolean, string?)
			table.insert(w.Fired, { name, payload })
			return w.FireOk, if w.FireOk then nil else "unknown message"
		end,
		Show = function(options: any): boolean
			table.insert(w.Shows, options)
			w.Shown = true
			InventoryController:SetShown(true)
			return true
		end,
		Hide = function(options: any): boolean
			table.insert(w.Hides, options or {})
			w.Shown = false
			InventoryController:SetShown(false)
			return true
		end,
		IsShown = function(): boolean
			return w.Shown
		end,
		Revealed = function(): boolean
			return w.Revealed
		end,
		Wipe = function(onCovered: () -> (), onReveal: (() -> ())?): boolean
			table.insert(w.Wipes, { onCovered, onReveal })
			return w.WipeOk
		end,
		CoverTime = function(): number
			return 1.2
		end,
		LobbyScreen = function(): string?
			return w.LobbyScreen
		end,
		Lobby = function(): any
			return w.Lobby
		end,
		Overlaid = function(): boolean
			return w.Overlaid
		end,
		LobbyHud = function(visible: boolean): boolean
			if w.LobbyHudShown == visible then
				return false
			end
			w.LobbyHudShown = visible
			table.insert(w.HudCalls, visible)
			return true
		end,
	}
	return w, env
end

local function view(crates: any, consumables: any, extra: any?): any
	local v: any = {
		Currency = 1000,
		Inventory = { Coins = 1000, Items = { { Id = "1", ItemId = "InkAK", SkinId = "Wildstyle", Serial = 1 } } },
		Crates = crates,
		Consumables = consumables,
		Boosts = {},
	}
	for key, value in (extra or {}) :: any do
		v[key] = value
	end
	return v
end

-- A CrateShow payload of the local player's: n crates of CRATE, every one Common unless `rarities` says otherwise.
local function showData(sessionId: string, n: number, startAt: number, rarities: { string }?, crateId: string?): any
	local items = {}
	for k = 1, n do
		items[k] = { Slot = k, SkinId = "S" .. k, ItemId = "InkAK", Rarity = if rarities ~= nil then rarities[k] or "Common" else "Common" }
	end
	return {
		SessionId = sessionId,
		UserId = ME,
		CrateId = crateId or CRATE,
		StartAt = startAt,
		Place = "Plate",
		Origin = Vector3.zero,
		Best = 1,
		Items = items,
	}
end

return function(t: TestKit.Context)
	t.describe("InventoryController.Flow", function()
		t.it("reads the profile view and tolerates missing fields", function()
			local none = Flow.readView(nil)
			t.expect(none.Known).toBe(false)
			t.expect(none.Crates).toBeNil()
			t.expect(none.Consumables).toBeNil()
			local s = Flow.readView({
				Currency = 10,
				Inventory = { Coins = 500, Items = { { SkinId = "Wildstyle" }, { ItemId = "InkAK" }, { SkinId = "" } } },
				Crates = { StreetPaint = 3, NotACrate = 2, KoiCrate = 0 },
				Consumables = { XpBoost = 2, Nope = 1, CoinBoost = 1.7 },
				Boosts = { Xp = 1700000600 },
				Quests = { Slots = {} },
			})
			t.expect(s.Known).toBe(true)
			t.expect(s.Crates).toEqual({ StreetPaint = 3 })
			t.expect(s.Consumables).toEqual({ XpBoost = 2, CoinBoost = 1 })
			t.expect(s.Boosts.Xp).toBe(1700000600)
			t.expect(s.Boosts.Coins).toBeNil()
			t.expect(s.Coins).toBe(500)
			t.expect(s.Gems).toBe(0)
			t.expect(s.OwnedSkins).toEqual({ Wildstyle = true })
			t.expect(s.Quests).never.toBeNil()
			-- schema < 10, Items as a map, the older Boosts names, coins from Currency
			local old = Flow.readView({ Currency = 42, Items = { a = { SkinId = "Koi" } }, Boosts = { CoinsUntil = 99 } })
			t.expect(old.Crates).toBeNil()
			t.expect(old.Consumables).toBeNil()
			t.expect(old.Coins).toBe(42)
			t.expect(old.OwnedSkins).toEqual({ Koi = true })
			t.expect(old.Boosts.Coins).toBe(99)
		end)

		t.it("works out a show's end: StartAt + CrateMath End + 2 s (2+ crates) or + 0.5 s", function()
			local one = showData("A", 1, 100)
			t.expect(Flow.showEnd(one)).toBeCloseTo(100 + CrateMath.times(1, 1, CRATE).End + 0.5, 1e-6)
			local five = showData("B", 5, 100, { "Common", "Legendary" })
			t.expect(Flow.bestOf(five)).toBe(5)
			t.expect(Flow.showEnd(five)).toBeCloseTo(100 + CrateMath.times(5, 5, CRATE).End + 2, 1e-6)
			local koi = showData("K", 3, 100, nil, "KoiCrate")
			t.expect(Flow.showEnd(koi)).toBeCloseTo(100 + CrateMath.times(3, 1, "KoiCrate").End + 2, 1e-6)
			t.expect(Flow.showEnd({ StartAt = 1, Items = {} })).toBeNil()
			t.expect(Flow.showEnd(nil)).toBeNil()
			t.expect(Flow.endFromResult({ Ok = true, End = 50, Count = 1 })).toBe(50.5)
			t.expect(Flow.endFromResult({ Ok = true, End = 50, Count = 10 })).toBe(52)
			t.expect(Flow.endFromResult({ Ok = true })).toBeNil()
		end)

		t.it("matches an opening to its own show by session id, else by crate and count close in time", function()
			local shows = {
				{ SessionId = "A", CrateId = CRATE, Count = 5, End = 20, At = 1 },
				{ SessionId = "B", CrateId = "KoiCrate", Count = 1, End = 30, At = 2 },
			}
			t.expect(Flow.matchShow(shows, "B", CRATE, 5, 3)).toBe(30)
			t.expect(Flow.matchShow(shows, "Z", CRATE, 5, 3)).toBeNil()
			t.expect(Flow.matchShow(shows, nil, CRATE, 5, 3)).toBe(20)
			t.expect(Flow.matchShow(shows, nil, CRATE, 5, 1 + Flow.MatchWindow + 1)).toBeNil()
			t.expect(Flow.matchShow(shows, nil, CRATE, 4, 3)).toBeNil()
		end)

		t.it("times the wipe-away to cover as the crates start, and the return wipe to cover at the show's end", function()
			-- MenuLead 1.6: the answer comes 0.05 s after the server's now -> covered at StartAt
			t.expect(Flow.wipeDelay(1001.6, 1000.05, 1.2)).toBeCloseTo(0.35, 1e-6)
			t.expect(Flow.wipeDelay(1000.5, 1000, 1.2)).toBe(Flow.WipeDelayMin) -- late: the leap still shows first
			t.expect(Flow.wipeDelay(1005, 1000, 1.2)).toBe(Flow.WipeDelayMax)
			t.expect(Flow.wipeDelay(nil, 1000, 1.2)).toBe(Flow.WipeDelayMin)
			t.expect(Flow.returnAt(20, 1.2)).toBeCloseTo(18.8, 1e-6)
		end)

		t.it("marks NEW what rose since the join, clears it when seen, and lowers the baseline when spent", function()
			local tracker = Flow.newTracker()
			t.expect(Flow.observe(tracker, "Crate", { StreetPaint = 3 })).toBe(false) -- the join: the baseline
			t.expect(tracker.New).toEqual({})
			t.expect(Flow.observe(tracker, "Crate", nil)).toBe(false)
			t.expect(Flow.observe(tracker, "Crate", { StreetPaint = 4, KoiCrate = 1 })).toBe(true)
			t.expect(tracker.New).toEqual({ StreetPaint = true, KoiCrate = true })
			t.expect(Flow.markSeen(tracker, "StreetPaint", 4)).toBe(true)
			t.expect(Flow.markSeen(tracker, "StreetPaint", 4)).toBe(false)
			t.expect(Flow.observe(tracker, "Crate", { StreetPaint = 4, KoiCrate = 1 })).toBe(false)
			-- spent: the baseline follows down, the next rise is NEW again
			Flow.observe(tracker, "Crate", { StreetPaint = 1, KoiCrate = 1 })
			t.expect(tracker.New.StreetPaint).toBeNil()
			Flow.observe(tracker, "Crate", { StreetPaint = 2, KoiCrate = 1 })
			t.expect(tracker.New.StreetPaint).toBe(true)
			-- all of one spent: not NEW any more
			Flow.observe(tracker, "Crate", { StreetPaint = 2 })
			t.expect(tracker.New.KoiCrate).toBeNil()
			-- a kind the view only gets later (schema < 10 -> 10): its first counts are the baseline
			t.expect(Flow.observe(tracker, "Consumable", { XpBoost = 2 })).toBe(false)
			t.expect(tracker.New.XpBoost).toBeNil()
			t.expect(Flow.observe(tracker, "Consumable", { XpBoost = 3 })).toBe(true)
			t.expect(tracker.New.XpBoost).toBe(true)
		end)

		t.it("builds the binder's state with the held count and coins, and counts the badge", function()
			local synced = Flow.readView(view({ StreetPaint = 2, KoiCrate = 1 }, { XpBoost = 1, QuestReroll = 1 }))
			local plain = Flow.buildState(synced, { Now = 77, New = { XpBoost = true, CoinBoost = true } })
			t.expect(plain.Crates).toEqual({ StreetPaint = 2, KoiCrate = 1 })
			t.expect(plain.Coins).toBe(1000)
			t.expect(plain.Now).toBe(77)
			t.expect(plain.Busy).toBe(false)
			t.expect(plain.New).toEqual({ XpBoost = true }) -- nothing owned of CoinBoost: no sticker
			t.expect(Flow.badge(plain)).toBe(3 + 1)
			local held = Flow.buildState(synced, { Now = 77, Busy = true, Hold = { CrateId = CRATE, Count = 7, Coins = 400 } })
			t.expect(held.Crates.StreetPaint).toBe(7)
			t.expect(held.Coins).toBe(400)
			t.expect(held.Busy).toBe(true)
			t.expect(Flow.badge(held)).toBe(8)
		end)

		t.it("picks Quest Reroll's slot: the first unfinished quest", function()
			t.expect(select(2, Flow.rerollSlot(nil))).toBe("NoQuests")
			t.expect(select(2, Flow.rerollSlot({ Enabled = false, Slots = { { Done = false } } }))).toBe("NoQuests")
			t.expect((Flow.rerollSlot({ Enabled = true, Slots = { { Done = true }, { Done = false }, { Done = false } } }))).toBe(2)
			local slot, why = Flow.rerollSlot({ Enabled = true, Slots = { { Done = true }, { Done = true } } })
			t.expect(slot).toBeNil()
			t.expect(why).toBe("AllDone")
		end)

		t.it("turns refusal codes into notice lines", function()
			t.expect(Flow.notice("Open", "Busy")).toBe("Your crates are still opening")
			t.expect(Flow.notice("Open", "NotInLobby")).toBe("Crates open only in the lobby")
			t.expect(Flow.notice("Use", "QuestDone")).toBe("That quest is already done")
			t.expect(Flow.notice("Use", "Capped")).toBe("That boost is at its 10 hour limit")
			t.expect(Flow.notice("Open", "Brand new", "The server's words")).toBe("The server's words")
			t.expect(Flow.notice("Open", nil, "")).toBe(Flow.notice("Open", "Error"))
			for _, code in { "NotEnough", "BadCount", "Unknown", "Error", "Unavailable", "Timeout" } do
				t.expect(type(Flow.notice("Open", code))).toBe("string")
			end
			for _, code in { "NotEnough", "NoSlot", "AllDone", "NoQuests", "NotLoaded", "Unknown", "Error", "Unavailable", "Timeout" } do
				t.expect(Flow.notice("Use", code) ~= Flow.notice("Use", "Error") or code == "Error").toBe(true)
			end
			t.expect(Flow.payloadData({ Kind = "CrateResult", Data = { Ok = true } })).toEqual({ Ok = true })
			t.expect(Flow.payloadData({ Ok = false }).Ok).toBe(false)
		end)
	end)

	t.describe("InventoryController", function()
		local w: any, env: any, binder: any

		t.beforeEach(function()
			w, env = world()
			binder = fakeBinder()
			InventoryController:UseEnv(env)
			InventoryController:UseBinder(binder)
		end)

		t.afterEach(function()
			InventoryController:Stop()
			InventoryController.WalkDuringShow = true
			InventoryController.HideLobbyHud = true
		end)

		-- the screen up, the profile in (StreetPaint ×7, 1000 coins), no calls recorded yet
		local function ready(crates: any?, consumables: any?, extra: any?)
			InventoryController:HandleProfile(view(crates or { StreetPaint = 7 }, consumables or {}, extra))
			w.Shown = true
			InventoryController:SetShown(true)
			InventoryController:Step(0, w.Now) -- the screen's own entrance (in view at once)
			table.clear(binder.Calls)
		end

		-- OPEN ×n sent and answered Ok, its own show seen first (StartAt = now + 1.6); returns the show's end
		local function openAway(n: number): number
			t.expect((InventoryController:RequestOpen(CRATE, n))).toBe(true)
			local data = showData("S1", n, w.Now + 1.6)
			InventoryController:HandleNotify({ Kind = "CrateShow", Data = data })
			InventoryController:HandleNotify({
				Kind = "CrateResult",
				Text = "",
				Data = { Ok = true, CrateId = CRATE, Count = n, SessionId = "S1", StartAt = data.StartAt, End = data.StartAt + 8 },
			})
			return Flow.showEnd(data)
		end

		t.it("is a client Loader unit after UiScreens that never yields on require", function()
			t.expect(InventoryController.Name).toBe("InventoryController")
			t.expect(table.find(InventoryController.Dependencies, "UiScreens")).never.toBeNil()
			for _, name in { "Init", "Start", "Open", "Back", "GetBadge", "GetState", "Inspect", "RequestOpen", "RequestUse", "MarkSeen", "Step" } do
				t.expect(type(InventoryController[name])).toBe("function")
			end
			t.expect(InventoryController.BadgeChanged).never.toBeNil()
			t.expect(InventoryController.ScreenName).toBe("InventoryScreen")
		end)

		t.it("feeds the binder the synced state", function()
			ready({ StreetPaint = 7 }, { XpBoost = 2 }, { Boosts = { Xp = 1700000900 } })
			local s = binder.States[#binder.States]
			t.expect(s.Crates).toEqual({ StreetPaint = 7 })
			t.expect(s.Consumables).toEqual({ XpBoost = 2 })
			t.expect(s.Boosts.Xp).toBe(1700000900)
			t.expect(s.Now).toBe(1700000000)
			t.expect(s.Coins).toBe(1000)
			t.expect(s.OwnedSkins).toEqual({ Wildstyle = true })
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(7)
		end)

		t.it("plays the whole OPEN hand-off: throw, wipe-away, show, return wipe, entrance and count punch", function()
			ready()
			t.expect((InventoryController:RequestOpen(CRATE, 5))).toBe(true)
			t.expect(w.Fired[1][1]).toBe("RequestOpenCrate")
			t.expect(w.Fired[1][2]).toEqual({ CrateId = CRATE, Count = 5 })
			t.expect(InventoryController:GetState().Busy).toBe(true)
			-- a second press while it runs: refused at once, nothing sent
			t.expect(select(2, InventoryController:RequestOpen(CRATE, 1))).toBe("Busy")
			t.expect(#w.Fired).toBe(1)
			t.expect(binder:last("Feedback")).toEqual({ "Feedback", "OpenRefused", CRATE, "Your crates are still opening" })
			-- the save's sync comes before the show: the count and coins stay as shown
			InventoryController:HandleProfile(view({ StreetPaint = 2 }, {}, { Inventory = { Coins = 1750, Items = {} } }))
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(7)
			t.expect(InventoryController:GetState().Coins).toBe(1000)
			-- the server's answers (the show broadcast goes out first)
			local startAt = w.Now + 1.6
			local data = showData("S1", 5, startAt)
			t.expect(select(2, InventoryController:HandleCrateShow(data))).toBe("Matched")
			w.Now += 0.05
			t.expect(select(2, InventoryController:HandleCrateResult({ Ok = true, CrateId = CRATE, Count = 5, SessionId = "S1", StartAt = startAt, End = startAt + 7.96 }, ""))).toBe("Away")
			t.expect(binder:count("Throw")).toBe(1)
			local opening = InventoryController:Inspect().Opening
			t.expect(opening.Phase).toBe("Away")
			t.expect(opening.WipeIn).toBeCloseTo(0.35, 1e-6)
			-- the wipe-away starts so its cover lands as the crates start
			InventoryController:Step(1 / 60, w.Now + 0.3)
			t.expect(#w.Wipes).toBe(0)
			w.Now += 0.36
			InventoryController:Step(1 / 60, w.Now)
			t.expect(#w.Wipes).toBe(1)
			t.expect(w.Wipes[1][2]).toBeNil()
			-- covered: the screen goes without a transition (the lobby flow keeps it as its screen)
			w.Wipes[1][1]()
			t.expect(w.Hides[1]).toEqual({ Transition = "None", Sound = false })
			t.expect(w.Shown).toBe(false)
			t.expect(binder:count("Reset")).toBe(1)
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(7) -- still held under the show
			-- the show runs; the return wipe starts coverTime before its end (covered right at the end)
			local showEnd = Flow.showEnd(data)
			t.expect(showEnd).toBeCloseTo(startAt + CrateMath.times(5, 1, CRATE).End + 2, 1e-6)
			InventoryController:Step(1 / 60, showEnd - 1.25)
			t.expect(#w.Shows).toBe(0)
			w.Now = showEnd - 1.2
			InventoryController:Step(1 / 60, w.Now)
			t.expect(#w.Shows).toBe(1)
			local options = w.Shows[1]
			t.expect(options.Wipe).toBe(true)
			-- shown under the cover: no entrance of its own, the held count is released
			InventoryController:Step(1 / 60, w.Now + 0.1)
			t.expect(binder:count("PlayEntrance")).toBe(0)
			options.OnPresent()
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(2)
			t.expect(InventoryController:GetState().Coins).toBe(1750)
			-- the hole opens: the screen lands and the count punches
			options.OnReveal()
			local names = binder:names()
			local entrance = table.find(names, "PlayEntrance")
			t.expect(entrance).never.toBeNil()
			t.expect(names[(entrance :: number) + 1]).toBe("PunchCount")
			t.expect(binder:last("PunchCount")).toEqual({ "PunchCount", CRATE })
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			t.expect(InventoryController:GetState().Busy).toBe(false)
			-- nothing more happens later
			InventoryController:Step(1 / 60, w.Now + 30)
			t.expect(#w.Shows).toBe(1)
			t.expect(binder:count("PlayEntrance")).toBe(1)
		end)

		t.it("takes the show's end from the CrateResult when no CrateShow was seen", function()
			ready()
			InventoryController:RequestOpen(CRATE, 1)
			local startAt = w.Now + 1.6
			InventoryController:HandleCrateResult({ Ok = true, CrateId = CRATE, Count = 1, SessionId = "X", StartAt = startAt, End = startAt + 7.6 }, "")
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			InventoryController:Step(1 / 60, startAt + 7.6 + 0.5 - 1.21)
			t.expect(#w.Shows).toBe(0)
			InventoryController:Step(1 / 60, startAt + 7.6 + 0.5 - 1.19)
			t.expect(#w.Shows).toBe(1)
		end)

		t.it("refuses OPEN locally: not enough, deployed, no remote yet (nothing held)", function()
			ready({ StreetPaint = 2 })
			t.expect(select(2, InventoryController:RequestOpen(CRATE, 5))).toBe("NotEnough")
			t.expect(#w.Fired).toBe(0)
			t.expect(binder:last("Feedback")[2]).toBe("OpenRefused")
			w.InLobby = false
			t.expect(select(2, InventoryController:RequestOpen(CRATE, 1))).toBe("NotInLobby")
			w.InLobby = true
			w.FireOk = false
			t.expect(select(2, InventoryController:RequestOpen(CRATE, 1))).toBe("Unavailable")
			t.expect(binder:last("Feedback")).toEqual({ "Feedback", "OpenRefused", CRATE, Flow.notice("Open", "Unavailable") })
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			t.expect(InventoryController:GetState().Busy).toBe(false)
			t.expect(select(2, InventoryController:RequestOpen("NotACrate", 1))).toBe("Unknown")
		end)

		t.it("shows the server's refusal and lets go of the held count", function()
			ready()
			InventoryController:RequestOpen(CRATE, 1)
			InventoryController:HandleProfile(view({ StreetPaint = 6 }, {}))
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(7)
			InventoryController:HandleNotify({ Kind = "CrateResult", Text = "Your crates are still opening", Data = { Ok = false, Reason = "Busy", CrateId = CRATE, Count = 1 } })
			t.expect(binder:last("Feedback")).toEqual({ "Feedback", "OpenRefused", CRATE, "Your crates are still opening" })
			t.expect(binder:count("Throw")).toBe(0)
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(6)
			-- a late answer to nothing is ignored
			t.expect(select(2, InventoryController:HandleCrateResult({ Ok = true, CrateId = CRATE }, ""))).toBe("Stale")
		end)

		t.it("gives up on a missing answer after ResultTimeout", function()
			ready()
			InventoryController:RequestOpen(CRATE, 1)
			InventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout - 0.1)
			t.expect(InventoryController:Inspect().Opening).never.toBeNil()
			InventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			t.expect(binder:last("Feedback")).toEqual({ "Feedback", "OpenRefused", CRATE, Flow.notice("Open", "Timeout") })
		end)

		t.it("doesn't come back when the player deployed during the show", function()
			ready()
			local showEnd = openAway(5)
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			w.InLobby = false
			InventoryController:Step(1 / 60, w.Now + 2)
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			InventoryController:Step(1 / 60, showEnd + 5)
			t.expect(#w.Shows).toBe(0)
		end)

		t.it("doesn't come back when the lobby moved to another screen meanwhile", function()
			ready()
			local showEnd = openAway(1)
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			w.LobbyScreen = "LobbyScreen" -- e.g. Esc during the show
			InventoryController:Step(1 / 60, showEnd)
			t.expect(#w.Shows).toBe(0)
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(7) -- the server's count again (no sync came)
		end)

		t.it("plays no wipe and no return when the Inventory wasn't on screen at the answer", function()
			InventoryController:HandleProfile(view({ StreetPaint = 7 }, {}))
			local showEnd = openAway(1)
			t.expect(binder:count("Throw")).toBe(0)
			InventoryController:Step(1 / 60, w.Now + 1)
			t.expect(#w.Wipes).toBe(0)
			InventoryController:Step(1 / 60, showEnd)
			t.expect(#w.Shows).toBe(0)
			t.expect(InventoryController:Inspect().Opening).toBeNil()
		end)

		t.it("fades the screen away when the open wipe can't play", function()
			ready()
			w.WipeOk = false
			openAway(1)
			InventoryController:Step(1 / 60, w.Now + 1)
			t.expect(#w.Wipes).toBe(1)
			t.expect(w.Hides[1]).toEqual({ Sound = false })
		end)

		t.it("plays the entrance once the open wipe's hole opens (or after EntranceTimeout)", function()
			InventoryController:HandleProfile(view({ StreetPaint = 1 }, {}))
			w.Revealed = false
			InventoryController:SetShown(true)
			InventoryController:Step(1 / 60, w.Now + 0.5)
			t.expect(binder:count("PlayEntrance")).toBe(0)
			w.Revealed = true
			InventoryController:Step(1 / 60, w.Now + 0.6)
			InventoryController:Step(1 / 60, w.Now + 0.7)
			t.expect(binder:count("PlayEntrance")).toBe(1)
			InventoryController:SetShown(false)
			t.expect(binder:count("Reset")).toBe(1)
			w.Revealed = false
			InventoryController:SetShown(true)
			InventoryController:Step(1 / 60, w.Now + InventoryController.EntranceTimeout + 0.1)
			t.expect(binder:count("PlayEntrance")).toBe(2)
		end)

		t.it("uses consumables: the boost as is, Quest Reroll on the first unfinished quest", function()
			ready({}, { XpBoost = 2, QuestReroll = 1 }, { Quests = { Enabled = true, Slots = { { Done = true }, { Done = false }, { Done = false } } } })
			t.expect((InventoryController:RequestUse("XpBoost", nil))).toBe(true)
			t.expect(w.Fired[1]).toEqual({ "RequestUseItem", { ItemId = "XpBoost" } })
			t.expect(select(2, InventoryController:RequestUse("QuestReroll", nil))).toBe("Busy") -- one at a time
			InventoryController:HandleNotify({ Kind = "UseItemResult", Text = "", Data = { Ok = true, ItemId = "XpBoost", Until = 1700001800 } })
			t.expect(binder:last("Feedback")).toEqual({ "Feedback", "Used", "XpBoost" })
			t.expect((InventoryController:RequestUse("QuestReroll", nil))).toBe(true)
			t.expect(w.Fired[2]).toEqual({ "RequestUseItem", { ItemId = "QuestReroll", Slot = 2 } })
			InventoryController:HandleNotify({ Kind = "UseItemResult", Text = "That quest is already done", Data = { Ok = false, Reason = "QuestDone", ItemId = "QuestReroll" } })
			t.expect(binder:last("Feedback")).toEqual({ "Feedback", "UseRefused", "QuestReroll", "That quest is already done" })
		end)

		t.it("refuses USE locally: none owned, no quest to swap, no remote yet, and times out", function()
			ready({}, { XpBoost = 1, QuestReroll = 1 }, { Quests = { Enabled = true, Slots = { { Done = true } } } })
			t.expect(select(2, InventoryController:RequestUse("CoinBoost", nil))).toBe("NotEnough")
			t.expect(select(2, InventoryController:RequestUse("QuestReroll", nil))).toBe("AllDone")
			t.expect(binder:last("Feedback")).toEqual({ "Feedback", "UseRefused", "QuestReroll", Flow.notice("Use", "AllDone") })
			t.expect(#w.Fired).toBe(0)
			w.FireOk = false
			t.expect(select(2, InventoryController:RequestUse("XpBoost", nil))).toBe("Unavailable")
			w.FireOk = true
			t.expect((InventoryController:RequestUse("XpBoost", nil))).toBe(true)
			InventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)
			t.expect(binder:last("Feedback")).toEqual({ "Feedback", "UseRefused", "XpBoost", Flow.notice("Use", "Timeout") })
			t.expect(InventoryController:Inspect().PendingUse).toBeNil()
		end)

		t.it("keeps the badge (crates + NEW consumables) and fires BadgeChanged", function()
			local seen: { number } = {}
			local connection = InventoryController.BadgeChanged:Connect(function(value: number)
				table.insert(seen, value)
			end)
			InventoryController:HandleProfile(view({ StreetPaint = 2 }, { XpBoost = 1 }))
			t.expect(InventoryController:GetBadge()).toBe(2)
			InventoryController:HandleProfile(view({ StreetPaint = 2 }, { XpBoost = 2 }))
			t.expect(InventoryController:GetState().New).toEqual({ XpBoost = true })
			t.expect(InventoryController:GetBadge()).toBe(3)
			InventoryController:MarkSeen("XpBoost")
			t.expect(InventoryController:GetBadge()).toBe(2)
			InventoryController:HandleProfile(view({ StreetPaint = 3 }, { XpBoost = 2 }))
			t.expect(InventoryController:GetState().New).toEqual({ StreetPaint = true })
			t.expect(InventoryController:GetBadge()).toBe(3)
			-- pressing OPEN clears its NEW too
			InventoryController:RequestOpen(CRATE, 1)
			t.expect(InventoryController:GetState().New).toEqual({})
			task.wait() -- Signal handlers run on their own thread
			connection:Disconnect()
			t.expect(seen).toEqual({ 2, 3, 2, 3 })
		end)

		t.it("closes the open card before going Back, and cycles the tabs, only while shown", function()
			local open = true
			binder.IsCardOpen = function(_self: any): boolean
				return open
			end
			binder.CloseCard = function(self: any)
				table.insert(self.Calls, { "CloseCard" })
				open = false
			end
			binder.CycleTab = function(self: any, direction: number)
				table.insert(self.Calls, { "CycleTab", direction })
			end
			t.expect(InventoryController:CloseCard()).toBe(false) -- not shown
			t.expect(InventoryController:CycleTab(1)).toBe(false)
			ready()
			t.expect(InventoryController:CloseCard()).toBe(true)
			t.expect(binder:count("CloseCard")).toBe(1)
			t.expect(InventoryController:CloseCard()).toBe(false) -- closed: the caller goes Back
			t.expect(#w.Hides).toBe(0)
			t.expect(InventoryController:CycleTab(-3)).toBe(true)
			t.expect(binder:last("CycleTab")).toEqual({ "CycleTab", -1 })
		end)

		t.it("goes Back / Open through LobbyController when it has them, else straight to the screen", function()
			t.expect(InventoryController:Back()).toBe(true)
			t.expect(#w.Hides).toBe(1)
			local calls: { any } = {}
			w.Lobby = {
				Back = function(_self: any)
					table.insert(calls, "Back")
				end,
				OpenScreen = function(_self: any, id: string)
					table.insert(calls, "Open:" .. id)
				end,
			}
			InventoryController:Back()
			InventoryController:Open()
			t.expect(calls).toEqual({ "Back", "Open:Inventory" })
			t.expect(#w.Hides).toBe(1)
			t.expect(#w.Shows).toBe(0)
			w.Lobby = { GetScreen = function() end } -- no Back / OpenScreen yet
			InventoryController:Open()
			t.expect(#w.Shows).toBe(1)
		end)

		-- (2026-10-13, user request: walk around while the crates open) a stand-in lobby flow: Back goes to the lobby's
		-- own screen (hiding the Inventory if it's up), OpenScreen("Inventory") shows it, as the flow does
		local function lobbyFlow(): { string }
			local calls: { string } = {}
			w.Lobby = {
				Back = function(_self: any): boolean
					table.insert(calls, "Back")
					w.LobbyScreen = "LobbyScreen"
					w.LobbyHudShown = true
					if w.Shown then
						w.Shown = false
						InventoryController:SetShown(false)
					end
					return true
				end,
				OpenScreen = function(_self: any, id: string): boolean
					table.insert(calls, "Open:" .. id)
					w.LobbyScreen = "InventoryScreen"
					w.LobbyHudShown = false
					w.Shown = true
					InventoryController:SetShown(true)
					return true
				end,
			}
			return calls
		end

		t.it("lets the player walk during the show: the flow goes to the lobby under the cover, the Inventory returns through it", function()
			ready()
			local calls = lobbyFlow()
			local showEnd = openAway(5)
			InventoryController:HandleProfile(view({ StreetPaint = 2 }, {}))
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			t.expect(#w.Wipes).toBe(1)
			t.expect(#calls).toBe(0) -- nothing before the ink covers
			w.Wipes[1][1]()
			t.expect(w.Hides[1]).toEqual({ Transition = "None", Sound = false })
			t.expect(calls).toEqual({ "Back" }) -- the lobby's own screen: the player walks the plate
			t.expect(w.HudCalls).toEqual({ false }) -- the lobby buttons go too, under the same cover
			t.expect(w.LobbyHudShown).toBe(false)
			local opening = InventoryController:Inspect().Opening
			t.expect(opening.LeftFlow).toBe(true)
			t.expect(opening.HudHidden).toBe(true)
			t.expect(opening.ScreenAtOpen).toBe("LobbyScreen")
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(7) -- still held while the crates open
			-- the return: through the flow (its open wipe), not straight to the screen
			w.Revealed = false
			InventoryController:Step(1 / 60, showEnd - 1.25)
			t.expect(#calls).toBe(1)
			w.Now = showEnd - 1.2
			InventoryController:Step(1 / 60, w.Now)
			t.expect(calls).toEqual({ "Back", "Open:Inventory" })
			t.expect(#w.Shows).toBe(0)
			-- shown under the cover: the server's count, no entrance yet
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(2)
			InventoryController:Step(1 / 60, w.Now + 0.1)
			t.expect(binder:count("PlayEntrance")).toBe(0)
			-- the hole opens: the entrance, then the count punch; the opening is over
			w.Revealed = true
			InventoryController:Step(1 / 60, w.Now + 0.2)
			local names = binder:names()
			local entrance = table.find(names, "PlayEntrance")
			t.expect(entrance).never.toBeNil()
			t.expect(names[(entrance :: number) + 1]).toBe("PunchCount")
			t.expect(binder:last("PunchCount")).toEqual({ "PunchCount", CRATE })
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			t.expect(InventoryController:GetState().Busy).toBe(false)
			InventoryController:Step(1 / 60, w.Now + 30)
			t.expect(#calls).toBe(2)
			t.expect(binder:count("PlayEntrance")).toBe(1)
			t.expect(w.HudCalls).toEqual({ false }) -- under the Inventory: the flow shows it on the next Back
		end)

		t.it("after a walked show, doesn't come back over a pop-up on the lobby (the Equip frame, Settings)", function()
			ready()
			local calls = lobbyFlow()
			local showEnd = openAway(1)
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			w.Overlaid = true -- e.g. SPAWN opened the Equip frame during the show
			InventoryController:Step(1 / 60, showEnd)
			t.expect(calls).toEqual({ "Back" })
			t.expect(#w.Shows).toBe(0)
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			t.expect(table.find(InventoryController:Inspect().History, "opening:noReturn:overlaid")).never.toBeNil()
			t.expect(w.HudCalls).toEqual({ false, true }) -- the show ended on the lobby: its buttons come back
			t.expect(w.LobbyHudShown).toBe(true)
		end)

		t.it("walked show, then a deploy: the lobby buttons stay away (the flow shows them on the next lobby visit)", function()
			ready()
			lobbyFlow()
			openAway(5)
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			t.expect(w.HudCalls).toEqual({ false })
			w.InLobby = false
			InventoryController:Step(1 / 60, w.Now + 2)
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			t.expect(w.HudCalls).toEqual({ false })
		end)

		t.it("HideLobbyHud off: the player walks with the lobby buttons up", function()
			InventoryController.HideLobbyHud = false
			ready()
			local calls = lobbyFlow()
			openAway(1)
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			t.expect(calls).toEqual({ "Back" })
			t.expect(#w.HudCalls).toBe(0)
			t.expect(w.LobbyHudShown).toBe(true)
			t.expect(InventoryController:Inspect().Opening.HudHidden).toBe(false)
		end)

		t.it("reopened from the lobby mid-show: the real count at once, OPEN still locked, no return after", function()
			ready()
			local calls = lobbyFlow()
			local showEnd = openAway(1)
			InventoryController:HandleProfile(view({ StreetPaint = 6 }, {}))
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(7)
			w.Lobby:OpenScreen("Inventory") -- the lobby's Inventory button
			t.expect(InventoryController:GetState().Crates.StreetPaint).toBe(6)
			t.expect(InventoryController:GetState().Busy).toBe(true)
			t.expect(InventoryController:Inspect().Opening.Reopened).toBe(true)
			w.Lobby:Back() -- closed again before the show ends
			InventoryController:Step(1 / 60, showEnd)
			t.expect(calls).toEqual({ "Back", "Open:Inventory", "Back" })
			t.expect(InventoryController:Inspect().Opening).toBeNil()
		end)

		t.it("WalkDuringShow off: the Inventory stays the flow's screen under the show, as first built", function()
			InventoryController.WalkDuringShow = false
			ready()
			local calls = lobbyFlow()
			local showEnd = openAway(1)
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			t.expect(#calls).toBe(0)
			InventoryController:Step(1 / 60, showEnd - 1.2)
			t.expect(#calls).toBe(0)
			t.expect(#w.Shows).toBe(1)
			t.expect(w.Shows[1].Wipe).toBe(true)
			t.expect(#w.HudCalls).toBe(0)
		end)
	end)
end

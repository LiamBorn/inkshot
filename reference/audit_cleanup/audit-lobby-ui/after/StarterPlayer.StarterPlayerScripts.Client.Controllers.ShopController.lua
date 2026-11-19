--!strict
--[[
	ShopController — the FinalShop on the client (Shop build, session shop-controller, 2026-11-04;
	reference/shop/build/CONTRACT.md §4.6, §5, §6; PLAN.md §4, §5 M4-M8, §6, D1, D7-D11, D14, D18). User request
	2026-11-04: "Look at the entire plan and implement it into Studio ... Make sure all the features that are from the plan
	are working with Studio". The look and motion are the binder's (LobbyController.Screens.ShopFinal, session shop-screen);
	this controller feeds it, sends the purchases and turns the answers into its Purchase phases. The pure rules live in the
	child ShopView.

	  * Data: ShopCatalog (ReplicatedStorage.Shared.Config.ShopCatalog, shop-systems; looked up lazily, so the controller
	    boots without it: ShopView.Fallback until it is there), BundleCatalog, the server's Notify "StoreCatalog" (prices,
	    owned) and the profile (LobbyController:GetData(): Coins, Gems, owned skins; re-read the frame after each
	    PlayerDataSync, once LobbyController has handled it). ShopView.build -> binder:SetShop(view) (only when something it
	    draws changed) and binder:SetCounters(coins, gems).
	  * Binder: ShopFinal.new calls ShopController:Bind(binder) as its last step. Bind returns the binder's actions
	    { OnBuy(key), OnInspect(key), OnPlus(which), OnBack() -> boolean } (and calls binder:SetActions(actions) when it has
	    one), then feeds SetShop + SetCounters at once. Every binder call is pcall'd. LobbyController steps the binder; this
	    controller never calls binder:Step.
	  * Buy (OnBuy / :Buy(key)): SOON -> binder:Purchase(key, "Soon"); owned -> a notice; another purchase open or the last
	    request under Spacing (1 s, the lobby's STORE_SPACING) ago -> Purchase(key, "Failed", { Reason = "Busy" }); else
	    Purchase(key, "Prompt") and RequestStorePurchase { Kind = "Buy", BundleId } (the Featured) / { Kind = "Deal",
	    DealId } / { Kind = "Pack", PackId }. Studio with ShopCatalog.StudioTestPurchases and product id 0: PromptDelay
	    (0.12 s, ShopMotion.T.Select.PromptDelay) after the press a code-built, non-Archivable STUDIO STAND-IN for Roblox's
	    prompt (item, price, BUY / CANCEL; Enter / Backspace / gamepad B too): BUY fires the request (the server's
	    StoreSimulate path grants it, CONTRACT §6), CANCEL never reaches the server.
	  * Answers: Notify "StoreResult" (ShopView.readResult / matches / phaseOf) -> Purchase(key, "Granted" | "Cancelled" |
	    "Failed" | "Soon", info); MarketplaceService.PromptProductPurchaseFinished (the local player's, the key's product)
	    -> "Cancelled" at once when not purchased, else the grant is awaited GrantWait more; no answer within PromptTimeout
	    (60 s, ShopMotion.T.Buy.PromptTimeout) -> "Cancelled" { Reason = "Timeout" }. An item granted reads ✓ OWNED at
	    once (a local mark until the StoreCatalog covers it); a pack's gems show on the counter until the profile catches
	    up (GemsHold s at most).
	  * Timers: every Tick (1 s) the view is rebuilt: REFRESH IN (ShopCatalog.secondsToReset + shortTime), ENDS IN (the
	    Featured's EndsAt), the deal flip at 00:00 UTC (a new Day: the binder plays M7 while shown), the counters.
	  * D18 badge: today's buyable deals not seen at the last visit and not owned (ShopView.badge); the Shop in view = a
	    visit. The last visit is the profile's Seen key "Shop:<UTC day>" (the newest one; the server keeps one): the first
	    view of the Shop each day fires RequestMarkSeen { Keys = { "Shop:<day>" } } (never under a FakeDay); without one in
	    the profile (a server without Shop keys) the session's own visit counts. .BadgeChanged(count) ->
	    LobbyController.WireShopBadge.
	  * :OpenAtPacks() (D11; the lobby HUD's "+", the Inventory's "+"): the Shop opens (LobbyController:OpenScreen("Shop"))
	    and binder:PointAtPacks() runs PointDelay after it comes into view (the open wipe's reveal), at once when it is
	    already up; false when the live Shop isn't the Final design (the caller keeps its "Soon!").
	  * Inspect (D8; OnInspect / :InspectItem(key)): LobbyController:OpenShowroom({ BundleId } | { ItemId, SkinId, Name })
	    (a bundle room or a Showroom.tryOutBundle try-out); leaving the room comes back to the Shop (LobbyController's
	    closeRoom). Packs have nothing to inspect.
	Public: :Bind(binder) -> Actions   :Open(options?) -> boolean   :OpenAtPacks() -> boolean   :PointAtPacks() -> boolean
	        :Buy(key) -> (boolean, string?)   :InspectItem(key) -> boolean   :HandleBack() -> boolean (true = it cancelled
	        the Studio stand-in prompt)   :IsLive() -> boolean   :GetBadge() -> number   .BadgeChanged: Signal<(number)>
	        :GetState()   :Inspect()   :Step(dt, now?)
	        Specs: :HandleNotify(payload) / :HandlePromptFinished(userId, productId, purchased) / :HandleProfile()
	        :UseEnv(partial?) / :UseBinder(binder?) / :SetShown(on) / :Stop()
	Studio only (a running client): ShopController.DevBridge (BindableFunction): "State", "Open", "OpenAtPacks",
	"Press" { Path } (a button under the Shop's gui, e.g. "Screen.Board.Featured.Price.BuyBtn"), "Buy" { Key },
	"FakeResult" { Key, Ok, Reason? } (as if the server answered; opens the key's purchase first when none is open),
	"FakeDay" { Offset (days) | Seconds | BeforeReset (seconds left) }, "Device" { Name }, "Prompt" { Choice = "Buy" |
	"Cancel" } (the stand-in's buttons), "Inspect" { Key }, "Reset" (fakes off).

	Shop v2 page (lead, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.6, §5; PLAN.md D30-D49; user: "Build it"). When
	the bound binder says Design = "Page" (LobbyController.Screens.ShopPage, the template Version "ShopPage") the view is
	ShopView.buildPage (sections Deals / Offers / GemPacks / CoinPacks, keys Deal1-3, Offer1-3, GemPack1-5, CoinPack1-5) and:
	  * Gem offers (D31, D36, D39, D40): OnBuy -> enough gems? binder:ConfirmGems(key, ShopView.confirmOf) :
	    binder:NotEnough(key, need); OnConfirm(key, true) -> RequestStorePurchase { Kind = "Offer", OfferId } -> StoreResult
	    -> Purchase(key, "Granted", { Gems = -n, Balance }) + binder:Toast(ShopView.toastOf) (OPEN / USE -> the Inventory);
	    a "NotEnough" answer -> NotEnough(key, Need). The gem counter holds its old total until the spend lands.
	  * Coin packs (D45): the Pack path; Granted { Coins = n } (E15) and a coin counter hold like the gems' (CoinsHold s).
	  * Gifts (D34, D37, D41): OnGift -> RequestGiftCheck { Kind, Id } (who here owns it) + binder:OpenGiftPicker(key,
	    { Rows = the players in this server + a username search's result, Owned from Notify "GiftCheck" }) -> OnGiftPick ->
	    RequestStorePurchase { Kind = "Gift", RecipientUserId, BundleId | DealId | PackId } -> Roblox's prompt for the gift
	    product (Studio: the stand-in) -> StoreResult Kind "Gift" -> binder:GiftSent(key, { Name }).
	  * "+" (D44): OnPlus("Coins") -> PointAt("CoinPacks"), "Gems" -> PointAt("GemPacks"); :OpenAtPacks(which?) too.
	  * D48 NEW: ShopView.seenDays(the profile's Seen) feeds buildPage.
	The 11-05 path (ShopFinal, the rollback) is unchanged: every page branch checks pageMode().
	DevBridge (page): "Confirm" { Key, Ok }, "Gift" { Key }, "GiftSearch" { Key, Text }, "GiftPick" { Key, UserId },
	"Point" { Section }, "ToastAction" { ActionKey }.
	Nothing yields in require, Init or Start.
	Owner: Shop build, shop-controller (reference/shop/build/controller/CHANGES.md).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local Workspace = game:GetService("Workspace")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local UiScreens = require(script.Parent.UiScreens)
local OpenWipe = require(script.Parent.UiScreens.OpenWipe)

local ShopView = require(script.ShopView)

type Callback = () -> ()

export type Actions = {
	OnBuy: (key: string) -> (),
	OnInspect: (key: string) -> (),
	OnPlus: (which: string?) -> (),
	OnBack: () -> boolean,
}

export type StandInArgs = {
	Key: string,
	Name: string,
	PriceText: string,
	OnBuy: Callback,
	OnCancel: Callback,
}

export type StandInHandle = {
	Close: (self: any) -> (),
	Press: (self: any, choice: string) -> boolean,
}

export type Env = {
	Unix: () -> number, -- server-synced unix seconds (Workspace:GetServerTimeNow())
	Clock: () -> number, -- os.clock(): timeouts and spacing
	IsStudio: () -> boolean,
	UserId: () -> number?,
	Catalog: () -> any, -- ShopCatalog, nil until it is in the place
	Bundles: () -> any, -- BundleCatalog
	Data: () -> any, -- LobbyController:GetData() (LobbyData), nil without the lobby
	StoreReady: () -> boolean, -- RequestStorePurchase exists
	Fire: (name: string, payload: any) -> (boolean, string?), -- Net.Client.Fire, never an error
	Lobby: () -> any, -- the LobbyController module (nil when it can't be required)
	IsLive: () -> boolean, -- the live WeaponShopScreen template is the Final design
	Revealed: () -> boolean, -- the Shop's gui is up and no open wipe still covers it
	Gui: () -> ScreenGui?, -- the Shop's ScreenGui (DevBridge Press)
	StandIn: (args: StandInArgs) -> StandInHandle?, -- the Studio stand-in for Roblox's prompt
	Motion: () -> any, -- ShopFinal.ShopMotion (nil without it)
	-- Shop v2 page (2026-11-11)
	Config: (name: string) -> any, -- ReplicatedStorage.Shared.Config.<name> (ItemCatalog, CrateConfig, ConsumableConfig)
	CrateIcons: () -> any, -- InventoryController.InventoryModel.CrateIcons
	Others: () -> { { [string]: any } }, -- the other players in this server { UserId, Name, DisplayName }
	FindUser: (text: string) -> (number?, string?), -- a username search (YIELDS: called from env.Spawn)
	Spawn: (fn: () -> ()) -> (),
	GiftCheckReady: () -> boolean, -- RequestGiftCheck exists
	OpenInventory: () -> boolean, -- the toast's OPEN / USE
}

type Pending = {
	Key: string,
	Target: ShopView.Target,
	Studio: boolean,
	-- "Delay": the stand-in waits PromptDelay; "StandIn": it is up; "Sent": the request went out (Roblox's prompt);
	-- "Paid": Roblox's prompt said purchased, the grant is on its way
	Phase: string,
	StartedAt: number,
	ShowAt: number,
	Deadline: number,
	ProductId: number,
	GemsBefore: number,
	-- Shop v2 page (2026-11-11)
	CoinsBefore: number?,
	Gift: boolean?, -- a gift purchase (StoreResult Kind "Gift")
	Request: { [string]: any }?, -- the payload sent instead of Target.Request (a gift's)
	Recipient: { UserId: number, Name: string }?,
}

type Point = { Deadline: number, Section: string? }

type GiftState = {
	Key: string,
	Target: any,
	Search: string?,
	Found: { { [string]: any } },
	Status: string?,
	Seq: number,
}

local ShopController = {
	Name = "ShopController",
	Dependencies = { "UiScreens" } :: { string },
	BadgeChanged = Signal.new() :: Signal.Signal<number>,
}

ShopController.ScreenName = ((Keys.UiScreens :: any).WeaponShopScreen or "WeaponShopScreen") :: string -- the Final template takes WeaponShopScreen's slot
ShopController.FlowScreen = "Shop" -- LobbyFlow's screen id (LobbyController:OpenScreen)
ShopController.FinalVersion = "ShopFinal" -- the template's Version attribute
ShopController.Tick = 1 -- s between view rebuilds (timers, the flip, the badge, the counters)
ShopController.Spacing = 1.0 -- s between two RequestStorePurchase (LobbyController's STORE_SPACING)
ShopController.PromptDelay = 0.12 -- s from the press to the Studio stand-in (ShopMotion.T.Select.PromptDelay when it exists)
ShopController.PromptTimeout = 60 -- s without an answer: cancelled (ShopMotion.T.Buy.PromptTimeout when it exists)
-- (2026-11-13, audit Modular client_ui_lobby#46) the number's owner is the server's StoreConfig.PromptTimeout (server-only
-- by design, D4): this client copy and ShopMotion's must follow it
ShopController.GrantWait = 30 -- s Roblox's "purchased" waits for the grant's StoreResult
ShopController.GemsHold = 10 -- s a granted pack's gems show before the profile has them
ShopController.PointDelay = 0.7 -- s after the Shop comes into view: "+" points at CURRENCY PACKS (M1 is done by ~0.65 s)
ShopController.PointTimeout = 8 -- s OpenAtPacks waits for the Shop to come into view
ShopController.StandInOrder = 95 -- the Studio stand-in's DisplayOrder (over every lobby screen)
ShopController.StandInPriority = 3200 -- its keys' CAS priority (above the lobby 3050 and the settings Back 3100)
ShopController.PersistVisit = true -- (D18) the Shop visit goes to the profile's Seen ("Shop:<day>"); false = this session only
-- Shop v2 page (2026-11-11)
ShopController.PageVersion = "ShopPage" -- the page template's Version attribute
ShopController.CoinsHold = 10 -- s a granted coin pack's coins show before the profile has them
ShopController.SpendTimeout = 12 -- s a gem purchase waits for the server's answer
ShopController.GiftSearchMin = 3 -- characters before a username search
ShopController.Gifts = true -- false: every gift button hidden (D34's switch)

local log = Log.new("ShopController")

local connections: { any } = {}
local bridge: BindableFunction? = nil
local listening = false
local started = false
local warned: { [string]: boolean } = {}
local history: { string } = {}

local binder: any = nil
local shown = false
local revealedSince: number? = nil
local dirty = false
local nextTick = 0

local store: ShopView.Store = ShopView.emptyStore()
local ownedMarks: { [string]: boolean } = {} -- OwnKeys granted since the last StoreCatalog covering them (+ fakes)
local view: { [string]: any }? = nil
local targets: { [string]: ShopView.Target } = {}
local lastSignature: string? = nil
local lastCoins: number? = nil
local lastGems: number? = nil
local badge = 0
local lastVisit: ShopView.Visit? = nil -- this session's last visit (D18's fallback)
local markedDay: number? = nil -- the day RequestMarkSeen "Shop:<day>" went out this session
local dayOffset = 0 -- s (DevBridge FakeDay)

local pending: Pending? = nil
local lastSendAt = -1e9
local lastResult: { [string]: any }? = nil
local gemsHold: { Base: number, Add: number, Until: number }? = nil
local pendingPoint: Point? = nil
local standIn: StandInHandle? = nil
-- Shop v2 page (2026-11-11)
local coinsHold: { Base: number, Add: number, Until: number }? = nil
local confirm: { Key: string, Id: string }? = nil -- the BUY WITH GEMS confirm that is open
local gift: GiftState? = nil -- the gift picker that is open
local giftOwned: { [string]: { [string]: boolean } } = {} -- "Kind:Id" -> { ["<userId>"] = true } (Notify GiftCheck, D41)

local envOverride: { [string]: any } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		log:Warn("%s", message)
	end
end

local function note(entry: string)
	table.insert(history, entry)
	if #history > 40 then
		table.remove(history, 1)
	end
end

local lastError: string? = nil

-- The live entry points (the frame loop, UiScreens' and Net's signals, ShopFinal.new's Bind) go through this: one bad
-- call warns once and never breaks the caller (specs call the public functions directly and see the error).
local function guard(label: string, fn: (...any) -> ...any, ...: any): (boolean, any)
	local ok, result = pcall(fn, ...)
	if not ok then
		lastError = label .. ": " .. tostring(result)
		warnOnce("Guard" .. label, "ShopController " .. label .. " failed: " .. tostring(result))
	end
	return ok, result
end

------------------------------------------------------------------------------------------------
-- Environment (the real one; specs swap parts with :UseEnv)
------------------------------------------------------------------------------------------------

local function serverNow(): number
	local ok, now = pcall(function(): number
		return Workspace:GetServerTimeNow()
	end)
	return if ok and type(now) == "number" and now > 0 then now else os.time()
end

local lobbyModule: any = nil
local lobbyLooked = false
local function lobby(): any
	if lobbyLooked then
		return lobbyModule
	end
	lobbyLooked = true
	local module = script.Parent:FindFirstChild("LobbyController")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		lobbyModule = if ok then result else nil
	end
	return lobbyModule
end

-- ShopCatalog arrives while the build runs: looked up again until it is there (a failed require is not retried).
local catalogModule: any = nil
local catalogFailed: Instance? = nil
local function shopCatalog(): any
	if catalogModule ~= nil then
		return catalogModule
	end
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
	local module = if config ~= nil then config:FindFirstChild("ShopCatalog") else nil
	if module == nil or not module:IsA("ModuleScript") or module == catalogFailed then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		catalogModule = result
		return result
	end
	catalogFailed = module
	warnOnce("Catalog", "ShopCatalog failed to load (the Shop shows its fallback): " .. tostring(result))
	return nil
end

local motionModule: any = nil
local motionLooked = false
local function shopMotion(): any
	if motionLooked then
		return motionModule
	end
	motionLooked = true
	local ok, result = pcall(function(): any
		local lobbyUnit = script.Parent:FindFirstChild("LobbyController")
		local screens = if lobbyUnit ~= nil then lobbyUnit:FindFirstChild("Screens") else nil
		local final = if screens ~= nil then screens:FindFirstChild("ShopFinal") else nil
		local module = if final ~= nil then final:FindFirstChild("ShopMotion") else nil
		return if module ~= nil and module:IsA("ModuleScript") then require(module) else nil
	end)
	motionModule = if ok then result else nil
	return motionModule
end

-- (Shop v2 page) ReplicatedStorage.Shared.Config.<name>, required once (nil when it can't be).
local configModules: { [string]: any } = {}
local function configModule(name: string): any
	local cached = configModules[name]
	if cached ~= nil then
		return if cached == false then nil else cached
	end
	local ok, result = pcall(function(): any
		local module = ReplicatedStorage.Shared.Config:FindFirstChild(name)
		return if module ~= nil and module:IsA("ModuleScript") then require(module) else nil
	end)
	configModules[name] = if ok and result ~= nil then result else false
	return if ok then result else nil
end

local function shopGui(): ScreenGui?
	return UiScreens:Get(ShopController.ScreenName)
end

local buildStandIn: (args: StandInArgs) -> StandInHandle? -- the Studio stand-in prompt (defined below)

local DEFAULT_ENV: Env = {
	Unix = serverNow,
	Clock = os.clock,
	IsStudio = function(): boolean
		return RunService:IsStudio()
	end,
	UserId = function(): number?
		local player = Players.LocalPlayer
		return if player ~= nil then player.UserId else nil
	end,
	Catalog = shopCatalog,
	Bundles = function(): any
		return BundleCatalog
	end,
	Data = function(): any
		local controller = lobby()
		if controller == nil or type(controller.GetData) ~= "function" then
			return nil
		end
		local ok, data = pcall(controller.GetData, controller)
		return if ok then data else nil
	end,
	StoreReady = function(): boolean
		return (Remotes :: any).RequestStorePurchase ~= nil
	end,
	Fire = function(name: string, payload: any): (boolean, string?)
		local ok, result = pcall(Net.Client.Fire, name, payload)
		if not ok then
			return false, tostring(result)
		end
		return result ~= false, nil
	end,
	Lobby = lobby,
	IsLive = function(): boolean
		if not RunService:IsRunning() then
			return false -- Edit mode (specs, previews): no lobby flow to open the Shop in
		end
		local controller = lobby()
		if controller ~= nil and type(controller.shopFinal) == "function" then
			local ok, final = pcall(controller.shopFinal)
			if ok then
				return final == true
			end
		end
		local gui = shopGui()
		local version = if gui ~= nil then gui:GetAttribute("Version") else nil
		return version == ShopController.FinalVersion or version == ShopController.PageVersion
	end,
	Revealed = function(): boolean
		local gui = shopGui()
		if gui == nil or not gui.Enabled then
			return false
		end
		local handle = OpenWipe.GetHandle()
		if handle ~= nil then
			local phase = handle:GetPhase()
			return phase == "Clearing" or phase == "Done"
		end
		return true
	end,
	Gui = shopGui,
	StandIn = function(args: StandInArgs): StandInHandle?
		return buildStandIn(args)
	end,
	Motion = shopMotion,
	-- Shop v2 page (2026-11-11)
	Config = function(name: string): any
		return configModule(name)
	end,
	CrateIcons = function(): any
		local ok, icons = pcall(function(): any
			local inventory = script.Parent:FindFirstChild("InventoryController")
			local model = if inventory ~= nil then inventory:FindFirstChild("InventoryModel") else nil
			return if model ~= nil and model:IsA("ModuleScript") then (require(model) :: any).CrateIcons else nil
		end)
		return if ok then icons else nil
	end,
	Others = function(): { { [string]: any } }
		local out = {}
		local me = Players.LocalPlayer
		for _, player in Players:GetPlayers() do
			if player ~= me and player.UserId ~= 0 then
				table.insert(out, { UserId = player.UserId, Name = player.Name, DisplayName = player.DisplayName })
			end
		end
		table.sort(out, function(a: any, b: any): boolean
			return string.lower(a.Name) < string.lower(b.Name)
		end)
		return out
	end,
	FindUser = function(text: string): (number?, string?)
		local ok, userId = pcall(function(): number
			return Players:GetUserIdFromNameAsync(text)
		end)
		if not ok or type(userId) ~= "number" or userId <= 0 then
			return nil, nil
		end
		local named, name = pcall(function(): string
			return Players:GetNameFromUserIdAsync(userId)
		end)
		return userId, if named and type(name) == "string" then name else text
	end,
	Spawn = function(fn: () -> ())
		task.spawn(fn)
	end,
	GiftCheckReady = function(): boolean
		return (Remotes :: any).RequestGiftCheck ~= nil
	end,
	OpenInventory = function(): boolean
		local ok, opened = pcall(function(): any
			local module = script.Parent:FindFirstChild("InventoryController")
			local controller = if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
			return if controller ~= nil and type(controller.Open) == "function" then controller:Open() else false
		end)
		return ok and opened ~= false
	end,
}

local env: Env = DEFAULT_ENV

local function rebuildEnv()
	local merged = table.clone(DEFAULT_ENV) :: any
	for key, value in envOverride do
		merged[key] = value
	end
	env = merged :: Env
end

-- ShopMotion's number for a moment's part, else the controller's own default.
local function motionNumber(moment: string, part: string, fallback: number): number
	local ok, value = pcall(function(): any
		local motion = env.Motion()
		return if motion ~= nil then motion.T[moment][part] else nil
	end)
	return if ok and type(value) == "number" and value >= 0 then value else fallback
end

------------------------------------------------------------------------------------------------
-- The binder (shop-screen's ShopFinal) through pcalls: one bad call never stops the controller
------------------------------------------------------------------------------------------------

local function call(method: string, ...: any): any
	local target = binder
	if target == nil then
		return nil
	end
	local fn = target[method]
	if type(fn) ~= "function" then
		warnOnce("Missing" .. method, "the Shop binder has no :" .. method .. "()")
		return nil
	end
	local ok, result = pcall(fn, target, ...)
	if not ok then
		warnOnce("Call" .. method, "binder:" .. method .. " failed: " .. tostring(result))
		return nil
	end
	return result
end

local function notice(text: string, kind: string?)
	note("Notice:" .. text)
	call("Notice", text, kind)
end

------------------------------------------------------------------------------------------------
-- The view
------------------------------------------------------------------------------------------------

local function readGems(data: any): number
	local value = if type(data) == "table" then data.Gems else nil
	return if type(value) == "number" and value == value then math.max(0, math.floor(value)) else 0
end

-- The gem counter: the profile's, or a just-granted pack's total until the profile has it (GemsHold s at most).
-- (lead, 2026-11-05 live playtest) While a purchase is pending the counter keeps its old total, even when the profile
-- already has the new gems: the profile reached the client ~1.2 s before the store's answer, so the counter counted up
-- at once and the landing gems (E6 / E7) counted again (570 -> 1,070 -> 1,385 -> 1,070). The binder counts them in.
-- (Shop v2 page) the bound binder draws the two-screen page (ShopPage, Design "Page").
local function pageMode(): boolean
	local target = binder
	return target ~= nil and type(target) == "table" and target.Design == "Page"
end

local function gemsShown(data: any, clock: number): number?
	local p = pending
	if p ~= nil and (readGems(data) > p.GemsBefore or (pageMode() and readGems(data) ~= p.GemsBefore)) then
		return p.GemsBefore -- (page) a spend too: the counter counts down when the gems fly, not before
	end
	local hold = gemsHold
	if hold == nil then
		return nil
	end
	local total = hold.Base + hold.Add
	local gems = readGems(data)
	if (hold.Add >= 0 and gems >= total) or (hold.Add < 0 and gems <= total) or clock > hold.Until then
		gemsHold = nil
		return nil
	end
	return total
end

local function readCoins(data: any): number
	local value = if type(data) == "table" then data.Coins else nil
	return if type(value) == "number" and value == value then math.max(0, math.floor(value)) else 0
end

-- (Shop v2 page, E15) the coin counter: the 11-05 gem rule for coins (held while a coin pack is pending, then the
-- granted total until the profile has it, CoinsHold s at most).
local function coinsShown(data: any, clock: number): number?
	local p = pending
	local before = if p ~= nil then p.CoinsBefore else nil
	if before ~= nil and readCoins(data) ~= before then
		return before
	end
	local hold = coinsHold
	if hold == nil then
		return nil
	end
	local total = hold.Base + hold.Add
	if readCoins(data) >= total or clock > hold.Until then
		coinsHold = nil
		return nil
	end
	return total
end

-- (D18) the visit to the profile: RequestMarkSeen "Shop:<day>" once a day, when the profile doesn't have it yet. Never
-- under a FakeDay (a fake day must not reach the profile) and never before the profile is loaded.
local function markVisit(day: number, seenDay: number?, data: any)
	if not ShopController.PersistVisit or dayOffset ~= 0 or markedDay == day then
		return
	end
	if (seenDay ~= nil and seenDay >= day) or type(data) ~= "table" or data.Source == "None" then
		return
	end
	markedDay = day
	local ok, why = env.Fire("RequestMarkSeen", { Keys = { ShopView.seenKey(day) } })
	note("MarkSeen:" .. tostring(day) .. (if ok then "" else ":" .. tostring(why)))
end

local function rebuild(force: boolean?, now: number?)
	local clock = now or env.Clock()
	local data = env.Data()
	local input: ShopView.Input = {
		Catalog = env.Catalog(),
		Bundles = env.Bundles(),
		Store = store,
		Data = data,
		Now = env.Unix() + dayOffset,
		Studio = env.IsStudio(),
		Ready = env.StoreReady(),
		Pending = if pending ~= nil then (pending :: Pending).Key else nil,
		Owned = ownedMarks,
		Badge = badge,
		GemsShown = gemsShown(data, clock),
	}
	local page = pageMode()
	local built, keyed
	if page then
		local pageInput = input :: any
		pageInput.Items = env.Config("ItemCatalog")
		pageInput.Crates = env.Config("CrateConfig")
		pageInput.Consumables = env.Config("ConsumableConfig")
		pageInput.CrateIcons = env.CrateIcons()
		pageInput.SeenDays = ShopView.seenDays(if type(data) == "table" then data.Seen else nil)
		pageInput.CoinsShown = coinsShown(data, clock)
		pageInput.Gifts = ShopController.Gifts
		built, keyed = ShopView.buildPage(pageInput)
	else
		built, keyed = ShopView.build(input)
	end
	targets = keyed
	-- D18: the Shop in view is a visit; the badge counts today's deals new since the last one (the profile's or this
	-- session's, the newer)
	local deals = ShopView.dealsOf(keyed)
	local seenDay = ShopView.seenDay(if type(data) == "table" then data.Seen else nil)
	if shown then
		local ids = {}
		for _, deal in deals do
			table.insert(ids, deal.Id)
		end
		lastVisit = { Day = built.Day, Ids = ids }
		markVisit(built.Day, seenDay, data)
	end
	local value = ShopView.badge(deals, built.Day, ShopView.lastVisit(input.Catalog, seenDay, lastVisit))
	built.Badge = value
	view = built
	if value ~= badge then
		badge = value
		ShopController.BadgeChanged:Fire(value)
	end
	if binder == nil then
		return
	end
	local signature = if page then ShopView.pageSignature(built) else ShopView.signature(built)
	if force or signature ~= lastSignature then
		lastSignature = signature
		call("SetShop", built)
	end
	if force or built.Coins ~= lastCoins or built.Gems ~= lastGems then
		lastCoins, lastGems = built.Coins, built.Gems
		call("SetCounters", built.Coins, built.Gems)
	end
end

------------------------------------------------------------------------------------------------
-- Purchases
------------------------------------------------------------------------------------------------

local function closeStandIn()
	local handle = standIn
	standIn = nil
	if handle ~= nil then
		pcall(function()
			handle:Close()
		end)
	end
end

-- (Shop v2 page, M15) a gift purchase ends: sent -> the binder's GiftSent (its own toast, E18); a refusal -> a notice;
-- a cancel says nothing. The price button never took part, so no Purchase phases.
local function resolveGift(p: Pending, phase: ShopView.Phase, info: { [string]: any })
	pending = nil
	closeStandIn()
	local recipient = p.Recipient
	lastResult = { Key = p.Key, Phase = phase, Reason = info.Reason, Studio = p.Studio, Gift = true }
	note("Gift" .. phase .. ":" .. p.Key .. (if info.Reason ~= nil then ":" .. tostring(info.Reason) else ""))
	if phase == "Granted" then
		call("GiftSent", p.Key, { Name = info.Name or (if recipient ~= nil then recipient.Name else "them") })
	elseif phase ~= "Cancelled" then
		local text = info.Text or ShopView.giftReasonText(info.Reason)
		if text ~= nil then
			notice(text, "Error")
		end
	end
	rebuild(false)
end

local function resolve(p: Pending, phase: ShopView.Phase, info: { [string]: any })
	if pending ~= p then
		return
	end
	if p.Gift then
		resolveGift(p, phase, info)
		return
	end
	pending = nil
	closeStandIn()
	info.Kind = info.Kind or p.Target.Kind
	lastResult = { Key = p.Key, Phase = phase, Reason = info.Reason, Studio = p.Studio }
	note(phase .. ":" .. p.Key .. (if info.Reason ~= nil then ":" .. tostring(info.Reason) else ""))
	call("Purchase", p.Key, phase, info)
	rebuild(false) -- the price leaves "Wait" (and reads ✓ OWNED, or the gems count in)
end

-- (Shop v2 page) a StoreResult that answers `p`: gem offers, coin packs and gifts; everything else as 11-05.
local function finishPage(p: Pending, result: ShopView.Result): boolean
	local target = p.Target :: any
	local phase = ShopView.phaseOf(result)
	if p.Gift then
		resolve(p, phase, {
			Reason = result.Reason,
			Name = result.RecipientName or (if p.Recipient ~= nil then p.Recipient.Name else nil),
			Text = if phase ~= "Granted" then ShopView.giftReasonText(result.Reason) else nil,
		})
		return true
	end
	if target.Kind == "Offer" then
		if phase == "Granted" then
			local spent = math.floor(math.abs(result.Gems or target.Gems or 0))
			local balance = if result.Balance ~= nil then math.floor(result.Balance) else math.max(0, p.GemsBefore - spent)
			gemsHold = { Base = p.GemsBefore, Add = balance - p.GemsBefore, Until = env.Clock() + ShopController.GemsHold }
			resolve(p, "Granted", { Kind = "Offer", Currency = "Gems", Gems = -spent, Balance = balance, Granted = result.Granted })
			call("Toast", ShopView.toastOf(target, result)) -- the binder holds it until the gems have landed (M16)
		elseif result.Reason == "NotEnough" then
			-- (D40) the server's count wins: shake + "Need N more gems" + the page scrolls to GEM PACKS
			pending = nil
			lastResult = { Key = p.Key, Phase = "Failed", Reason = "NotEnough" }
			note("NotEnough:" .. p.Key)
			call("NotEnough", p.Key, math.max(1, math.floor(result.Need or (target.Gems or 0) - p.GemsBefore)))
			rebuild(false)
		else
			resolve(p, phase, { Kind = "Offer", Currency = "Gems", Reason = result.Reason, Text = ShopView.pageReasonText(result.Reason) })
		end
		return true
	end
	if target.Kind == "Pack" and target.Currency == "Coins" then
		if phase == "Granted" then
			local added = math.max(0, math.floor(result.Coins or target.Coins or 0))
			local before = p.CoinsBefore or 0
			local total = if result.CoinBalance ~= nil then math.floor(result.CoinBalance) else before + added
			if total > before then
				coinsHold = { Base = before, Add = total - before, Until = env.Clock() + ShopController.CoinsHold }
			end
			resolve(p, "Granted", { Kind = "Pack", Currency = "Coins", Coins = added, Simulated = result.Simulated })
		else
			resolve(p, phase, {
				Kind = "Pack",
				Currency = "Coins",
				Reason = result.Reason,
				Text = if phase == "Failed" then ShopView.pageReasonText(result.Reason) elseif phase == "Soon" then ShopView.reasonText("NoProduct") else nil,
			})
		end
		return true
	end
	return false
end

-- A StoreResult that answers `p`.
local function finish(p: Pending, result: ShopView.Result)
	if pageMode() and finishPage(p, result) then
		return
	end
	local phase = ShopView.phaseOf(result)
	local info: { [string]: any } = { Kind = p.Target.Kind, Reason = result.Reason }
	if phase == "Granted" then
		local added = 0
		if p.Target.Kind == "Pack" then
			added = math.max(0, math.floor(result.Gems or p.Target.Gems or 0))
			info.Gems = added
		else
			ownedMarks[p.Target.OwnKey] = true
			info.Owned = true
			if result.Reason == "Refunded" then
				-- owned meanwhile: the server gave the price back in gems (shop-systems)
				added = math.max(0, math.floor(result.Gems or 0))
				info.Refunded = true
				info.Gems = added
				info.Text = ShopView.reasonText("Refunded")
			end
		end
		-- the gem counter shows the new total until the profile has it (the server's Balance when it says)
		local total = if result.Balance ~= nil then math.floor(result.Balance) else p.GemsBefore + added
		if total > p.GemsBefore then
			gemsHold = { Base = p.GemsBefore, Add = total - p.GemsBefore, Until = env.Clock() + ShopController.GemsHold }
		end
		info.Simulated = result.Simulated
	elseif phase == "Failed" then
		info.Text = ShopView.reasonText(result.Reason)
		if result.Reason == "AlreadyOwned" then
			ownedMarks[p.Target.OwnKey] = true
		end
	elseif phase == "Soon" then
		info.Text = ShopView.reasonText("NoProduct")
	end
	resolve(p, phase, info)
end

local function send(p: Pending): boolean
	lastSendAt = env.Clock()
	local ok, why = env.Fire("RequestStorePurchase", table.clone(p.Request or p.Target.Request))
	note("Sent:" .. p.Key .. (if p.Gift then ":Gift" else ""))
	if not ok then
		warnOnce("Fire", "RequestStorePurchase failed: " .. tostring(why))
		resolve(p, "Failed", { Reason = "Unavailable", Text = ShopView.reasonText("Unavailable") })
		return false
	end
	return true
end

local function showStandIn(p: Pending)
	p.Phase = "StandIn"
	local recipient = p.Recipient
	local handle = env.StandIn({
		Key = p.Key,
		Name = if p.Gift and recipient ~= nil then "GIFT: " .. p.Target.Name .. " to @" .. recipient.Name else p.Target.Name,
		PriceText = p.Target.Price.Text,
		OnBuy = function()
			if pending ~= p or p.Phase ~= "StandIn" then
				return
			end
			closeStandIn()
			p.Phase = "Sent"
			p.Deadline = env.Clock() + motionNumber("Buy", "PromptTimeout", ShopController.PromptTimeout)
			note("StandIn:Buy:" .. p.Key)
			send(p)
		end,
		OnCancel = function()
			if pending ~= p or p.Phase ~= "StandIn" then
				return
			end
			note("StandIn:Cancel:" .. p.Key)
			resolve(p, "Cancelled", { Reason = "Cancelled", Studio = true })
		end,
	})
	if handle == nil then
		resolve(p, "Failed", { Reason = "PromptFailed", Text = ShopView.reasonText("PromptFailed") })
		return
	end
	standIn = handle
end

local function timeout(p: Pending)
	if p.Phase == "Paid" then
		resolve(p, "Failed", { Reason = "Processing", Text = ShopView.reasonText("Processing") })
	else
		resolve(p, "Cancelled", { Reason = "Timeout", Text = ShopView.reasonText("Timeout") })
	end
end

local function ensureView()
	if view == nil then
		rebuild(false)
	end
end

-- (Shop v2 page) the gems the counter shows now (the view's, else the profile's).
local function gemsNow(data: any): number
	local shown = if view ~= nil then (view :: any).Gems else nil
	return if type(shown) == "number" then shown else readGems(data)
end

local function coinsNow(data: any): number
	local shown = if view ~= nil then (view :: any).Coins else nil
	return if type(shown) == "number" then shown else readCoins(data)
end

-- (Shop v2 page, M16 / M17) a gem price pressed: our BUY WITH GEMS confirm (D36, odds for crates), or "Need N more gems"
-- and the page scrolls to GEM PACKS (D40). Nothing reaches the server until BUY (ShopController:Confirm).
local function buyWithGems(key: string, target: any): (boolean, string?)
	if pending ~= nil then
		call("Purchase", key, "Failed", { Kind = "Offer", Reason = "Busy", Text = ShopView.reasonText("Open") })
		note("Busy:" .. key)
		return false, "Busy"
	end
	if target.Price.State == "Soon" or target.Placeholder then
		note("Soon:" .. key)
		call("Purchase", key, "Soon", { Kind = "Offer", Text = ShopView.reasonText("NoProduct") })
		return false, "Soon"
	end
	local data = env.Data()
	if type(data) ~= "table" or data.Source == "None" then
		call("Purchase", key, "Failed", { Kind = "Offer", Reason = "NotLoaded", Text = ShopView.reasonText("NotLoaded") })
		return false, "NotLoaded"
	end
	local gems = gemsNow(data)
	local price = math.max(0, math.floor(target.Gems or 0))
	if gems < price then
		note("NotEnough:" .. key)
		confirm = nil
		call("NotEnough", key, price - gems)
		return false, "NotEnough"
	end
	confirm = { Key = key, Id = target.Id }
	note("Confirm:" .. key)
	call("ConfirmGems", key, ShopView.confirmOf(target, gems, env.Config("CrateConfig")))
	return true, nil
end

-- (Shop v2 page) the confirm's answer (binder actions.OnConfirm): BUY spends (RequestStorePurchase Kind "Offer"),
-- CANCEL lets the price go flat. Returns whether the request went out.
function ShopController:Confirm(key: string, ok: boolean): boolean
	local open = confirm
	if open == nil or open.Key ~= key then
		return false
	end
	confirm = nil
	local target = targets[key] :: any
	if target == nil or target.Id ~= open.Id then
		call("Purchase", key, "Cancelled", { Kind = "Offer", Reason = "Cancelled" })
		return false
	end
	if not ok then
		note("ConfirmCancel:" .. key)
		call("Purchase", key, "Cancelled", { Kind = "Offer", Reason = "Cancelled" })
		return false
	end
	if pending ~= nil then
		call("Purchase", key, "Failed", { Kind = "Offer", Reason = "Busy", Text = ShopView.reasonText("Open") })
		return false
	end
	local data = env.Data()
	local gems = gemsNow(data)
	local price = math.max(0, math.floor(target.Gems or 0))
	if gems < price then
		note("NotEnough:" .. key)
		call("NotEnough", key, price - gems)
		return false
	end
	local clock = env.Clock()
	if clock - lastSendAt < ShopController.Spacing then
		call("Purchase", key, "Failed", { Kind = "Offer", Reason = "Busy", Text = ShopView.reasonText("Busy") })
		note("Spacing:" .. key)
		return false
	end
	local p: Pending = {
		Key = key,
		Target = target,
		Studio = false,
		Phase = "Sent",
		StartedAt = clock,
		ShowAt = clock,
		Deadline = clock + ShopController.SpendTimeout,
		ProductId = 0,
		GemsBefore = gems,
		CoinsBefore = coinsNow(data),
	}
	pending = p
	note("Spend:" .. key)
	call("Purchase", key, "Prompt", { Kind = "Offer", Currency = "Gems" })
	rebuild(false) -- the price reads "Wait"
	send(p)
	return true
end

-- binder actions.OnBuy / DevBridge "Buy". Returns (sent or opened, why not).
function ShopController:Buy(key: string): (boolean, string?)
	ensureView()
	local target = targets[key]
	if target == nil then
		return false, "Unknown"
	end
	if pageMode() and (target :: any).Kind == "Offer" then
		return buyWithGems(key, target)
	end
	local open = pending
	if open ~= nil then
		if open.Key == key then
			return false, "Waiting" -- the press on the price that is already waiting: its prompt decides
		end
		call("Purchase", key, "Failed", { Kind = target.Kind, Reason = "Busy", Text = ShopView.reasonText("Open") })
		note("Busy:" .. key)
		return false, "Busy"
	end
	local price = target.Price
	if price.State == "Owned" then
		notice(ShopView.reasonText("AlreadyOwned") :: string, nil)
		return false, "Owned"
	end
	if price.State == "Soon" or target.Placeholder then
		note("Soon:" .. key)
		call("Purchase", key, "Soon", { Kind = target.Kind, Text = ShopView.reasonText("NoProduct") })
		return false, "Soon"
	end
	local data = env.Data()
	if type(data) ~= "table" or data.Source == "None" then
		call("Purchase", key, "Failed", { Kind = target.Kind, Reason = "NotLoaded", Text = ShopView.reasonText("NotLoaded") })
		return false, "NotLoaded"
	end
	local clock = env.Clock()
	if clock - lastSendAt < ShopController.Spacing then
		call("Purchase", key, "Failed", { Kind = target.Kind, Reason = "Busy", Text = ShopView.reasonText("Busy") })
		note("Spacing:" .. key)
		return false, "Busy"
	end
	local studio = price.Test == true
	local p: Pending = {
		Key = key,
		Target = target,
		Studio = studio,
		Phase = if studio then "Delay" else "Sent",
		StartedAt = clock,
		ShowAt = clock + motionNumber("Select", "PromptDelay", ShopController.PromptDelay),
		Deadline = clock + motionNumber("Buy", "PromptTimeout", ShopController.PromptTimeout),
		ProductId = target.ProductId,
		GemsBefore = if view ~= nil then (view :: any).Gems else readGems(data),
		CoinsBefore = if pageMode() and (target :: any).Currency == "Coins" then coinsNow(data) else nil,
	}
	pending = p
	note("Prompt:" .. key .. (if studio then ":Studio" else ""))
	call("Purchase", key, "Prompt", { Kind = target.Kind, Studio = studio })
	rebuild(false) -- the price reads "Wait"
	if not studio then
		send(p)
	end
	return true, nil
end

function ShopController:HandleNotify(payload: any)
	if type(payload) ~= "table" or type(payload.Kind) ~= "string" then
		return
	end
	local data = if type(payload.Data) == "table" then payload.Data else {}
	if payload.Kind == "StoreCatalog" then
		store = ShopView.readStore(data)
		-- the server's word replaces the local marks it covers
		for mark in table.clone(ownedMarks) do
			local kind, id = string.match(mark, "^(%a+):(.+)$")
			if (kind == "Bundle" and id ~= nil and store.Bundles[id] ~= nil) or (kind == "Deal" and id ~= nil and store.Deals[id] ~= nil) then
				ownedMarks[mark] = nil
			end
		end
		rebuild(false)
	elseif payload.Kind == "GiftCheck" then
		-- (Shop v2 page, D41) who in this server owns the item: their picker rows read OWNED
		local kind = if type(data.Kind) == "string" then data.Kind else nil
		local id = if type(data.Id) == "string" then data.Id else nil
		if kind ~= nil and id ~= nil then
			local set: { [string]: boolean } = {}
			if type(data.Owned) == "table" then
				for userId, owns in data.Owned do
					if owns == true then
						set[tostring(userId)] = true
					elseif type(owns) == "number" or type(owns) == "string" then
						set[tostring(owns)] = true -- a list of user ids
					end
				end
			end
			giftOwned[kind .. ":" .. id] = set
			local open = gift
			if open ~= nil and open.Target.GiftKind == kind and open.Target.Id == id then
				call("UpdateGiftPicker", ShopController:GiftPicker())
			end
		end
	elseif payload.Kind == "StoreResult" then
		local result = ShopView.readResult(data)
		local p = pending
		if p ~= nil and (p.Phase == "Sent" or p.Phase == "Paid") then
			local answers = if pageMode() then ShopView.matchesPage(p.Target, result, p.Gift == true) else ShopView.matches(p.Target, result)
			if answers then
				finish(p, result)
				return
			end
		end
		if result.Ok and result.Action ~= "Gift" and result.Kind ~= "Gift" and result.Kind ~= "Offer" then
			-- bought elsewhere (the bundle card, the room's HUD) or after a timeout: owned at once, gems from the sync
			for _, target in targets do
				if target.Kind ~= "Pack" and ShopView.matches(target, result) and (result.BundleId ~= nil or result.DealId ~= nil) then
					ownedMarks[target.OwnKey] = true
				end
			end
			rebuild(false)
		end
	end
end

-- MarketplaceService.PromptProductPurchaseFinished (the client sees its own prompts).
function ShopController:HandlePromptFinished(userId: number, productId: number, purchased: boolean)
	local p = pending
	if p == nil or p.Phase ~= "Sent" or productId == 0 or productId ~= p.ProductId then
		return
	end
	local me = env.UserId()
	if me ~= nil and userId ~= me then
		return
	end
	if purchased then
		p.Phase = "Paid"
		p.Deadline = env.Clock() + ShopController.GrantWait
		note("Paid:" .. p.Key)
	else
		resolve(p, "Cancelled", { Reason = "Cancelled" })
	end
end

-- The profile changed (PlayerDataSync): rebuilt next frame, once LobbyController has handled the same sync.
function ShopController:HandleProfile()
	dirty = true
end

-- Esc / B / Backspace / BACK on the Shop (the binder's OnBack, before its own close): true = the Studio stand-in prompt
-- was up (or about to come up) and is cancelled; stop there.
function ShopController:HandleBack(): boolean
	local p = pending
	if p ~= nil and (p.Phase == "StandIn" or p.Phase == "Delay") then
		resolve(p, "Cancelled", { Reason = "Cancelled", Studio = true })
		return true
	end
	return false
end

------------------------------------------------------------------------------------------------
-- Opening, "+" and Inspect
------------------------------------------------------------------------------------------------

function ShopController:IsLive(): boolean
	local ok, live = pcall(env.IsLive)
	return ok and live == true
end

-- LobbyController:OpenScreen("Shop") (the flow owns the screen stack and its open wipe). true = open or opening.
-- options.AtPacks = true: as :OpenAtPacks().
function ShopController:Open(options: { [string]: any }?): boolean
	if options ~= nil and options.AtPacks == true then
		return ShopController:OpenAtPacks()
	end
	if shown then
		return true
	end
	local controller = env.Lobby()
	if controller == nil or type(controller.OpenScreen) ~= "function" then
		return false
	end
	local ok, result = pcall(controller.OpenScreen, controller, ShopController.FlowScreen)
	if not ok then
		warnOnce("OpenScreen", "LobbyController:OpenScreen failed: " .. tostring(result))
		return false
	end
	note("Open")
	return result ~= false
end

-- M8 now (the Shop is up): the header pops, the pack prices bump, the touch row scrolls to them.
function ShopController:PointAtPacks(): boolean
	if binder == nil then
		return false
	end
	pendingPoint = nil
	note("Point")
	call("PointAtPacks")
	return true
end

-- D11: the lobby's (and the Inventory's) "+": the Shop at CURRENCY PACKS. false = the live Shop isn't the Final design.
-- (Shop v2 page, D44) `which` = "Coins" points at COIN PACKS, anything else at GEM PACKS.
function ShopController:OpenAtPacks(which: string?): boolean
	if not ShopController:IsLive() then
		return false
	end
	if not shown and not ShopController:Open() then
		return false
	end
	pendingPoint = {
		Deadline = env.Clock() + ShopController.PointTimeout,
		Section = if which == "Coins" then "CoinPacks" else "GemPacks",
	}
	ShopController:Step(0) -- at once when the Shop has been in view long enough
	return true
end

local function stepPoint(clock: number)
	local point = pendingPoint
	if point == nil then
		return
	end
	if clock > point.Deadline then
		pendingPoint = nil
		note("PointTimeout")
		return
	end
	local since = revealedSince
	if binder ~= nil and shown and since ~= nil and clock - since >= ShopController.PointDelay then
		if pageMode() then
			ShopController:PointAt(point.Section or "GemPacks")
		else
			ShopController:PointAtPacks()
		end
	end
end

-- D8: the card art / Y -> the showroom (a bundle room or a try-out), back to the Shop when it closes.
function ShopController:InspectItem(key: string): boolean
	ensureView()
	local target = targets[key]
	local request = if target ~= nil then target.Inspect else nil
	if request == nil then
		return false
	end
	if pending ~= nil then
		notice(ShopView.reasonText("Open") :: string, "Error")
		return false
	end
	local controller = env.Lobby()
	if controller == nil or type(controller.OpenShowroom) ~= "function" then
		notice("Inspect opens soon", nil)
		return false
	end
	local ok, opened = pcall(controller.OpenShowroom, controller, table.clone(request))
	if not ok then
		warnOnce("OpenShowroom", "LobbyController:OpenShowroom failed: " .. tostring(opened))
	end
	if ok and opened == true then
		note("Inspect:" .. key)
		return true
	end
	notice("The preview room isn't ready yet", "Error")
	return false
end

------------------------------------------------------------------------------------------------
-- Shop v2 page: gifts (D34, D37, D41; M15), the "+" rows (D44) and the toast's button (D39)
------------------------------------------------------------------------------------------------

local function headshot(userId: number): string
	return string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", userId)
end

-- The open picker's rows: the players in this server (OWNED when the server said they own it), then a username
-- search's result (owned unknown: the server refuses it on send).
function ShopController:GiftPicker(): { [string]: any }
	local open = gift
	if open == nil then
		return { Rows = {}, Status = nil }
	end
	local owned = giftOwned[tostring(open.Target.GiftKind) .. ":" .. tostring(open.Target.Id)] or {}
	local rows = {}
	local listed: { [number]: boolean } = {}
	for _, other in env.Others() do
		local userId = other.UserId
		if type(userId) == "number" and not listed[userId] then
			listed[userId] = true
			table.insert(rows, {
				UserId = userId,
				Name = other.Name,
				DisplayName = other.DisplayName or other.Name,
				Headshot = headshot(userId),
				Owned = owned[tostring(userId)] == true,
			})
		end
	end
	for _, found in open.Found do
		local userId = found.UserId
		if type(userId) == "number" and not listed[userId] then
			listed[userId] = true
			table.insert(rows, {
				UserId = userId,
				Name = found.Name,
				DisplayName = found.DisplayName or found.Name,
				Headshot = headshot(userId),
				Owned = owned[tostring(userId)] == true,
				Searched = true,
			})
		end
	end
	local status = open.Status
	if status == nil and #rows == 0 then
		status = "Nobody else is here - search any username"
	end
	return { Rows = rows, Status = status, Key = open.Key, Name = open.Target.Name }
end

-- (binder actions.OnGift) the gift button: who here owns it (RequestGiftCheck), then our picker (D37).
function ShopController:Gift(key: string): boolean
	ensureView()
	local target = targets[key] :: any
	if not pageMode() or target == nil or target.GiftRequest == nil then
		return false
	end
	if pending ~= nil then
		notice(ShopView.reasonText("Open") :: string, "Error")
		return false
	end
	confirm = nil
	gift = { Key = key, Target = target, Search = nil, Found = {}, Status = nil, Seq = 0 }
	note("Gift:" .. key)
	if env.GiftCheckReady() then
		local ok, why = env.Fire("RequestGiftCheck", { Kind = target.GiftKind, Id = target.Id })
		if not ok then
			note("GiftCheck:" .. tostring(why))
		end
	end
	call("OpenGiftPicker", key, ShopController:GiftPicker())
	return true
end

-- (binder actions.OnGiftSearch) a username typed in the picker (the binder debounces; >= GiftSearchMin characters).
function ShopController:GiftSearch(key: string, text: string): boolean
	local open = gift
	if open == nil or open.Key ~= key then
		return false
	end
	local query = string.gsub(tostring(text or ""), "^%s*@?", "")
	query = string.gsub(query, "%s+$", "")
	open.Seq += 1
	local seq = open.Seq
	open.Search = query
	if #query < ShopController.GiftSearchMin then
		open.Found = {}
		open.Status = nil
		call("UpdateGiftPicker", ShopController:GiftPicker())
		return false
	end
	open.Status = "Searching..."
	call("UpdateGiftPicker", ShopController:GiftPicker())
	env.Spawn(function()
		local userId, name = env.FindUser(query)
		if gift ~= open or open.Seq ~= seq then
			return -- the picker closed or the text changed meanwhile
		end
		if userId == nil then
			open.Found = {}
			open.Status = "No player called " .. query
		elseif userId == env.UserId() then
			open.Found = {}
			open.Status = ShopView.pageReasonText("SelfGift")
		else
			open.Found = { { UserId = userId, Name = name or query, DisplayName = name or query } }
			open.Status = nil
		end
		note("GiftSearch:" .. query .. ":" .. tostring(userId))
		call("UpdateGiftPicker", ShopController:GiftPicker())
	end)
	return true
end

-- (binder actions.OnGiftPick) a player picked: the picker closes and the gift's purchase starts (Roblox's prompt for
-- the gift product; Studio test purchases: the stand-in prompt first).
function ShopController:GiftPick(key: string, userId: number): boolean
	local open = gift
	if open == nil or open.Key ~= key then
		return false
	end
	local picked: { [string]: any }? = nil
	for _, row in ShopController:GiftPicker().Rows do
		if row.UserId == userId then
			picked = row
			break
		end
	end
	if picked == nil or picked.Owned == true then
		return false -- (D41) an owner can't be picked
	end
	gift = nil
	call("CloseGiftPicker")
	if pending ~= nil then
		notice(ShopView.reasonText("Open") :: string, "Error")
		return false
	end
	local clock = env.Clock()
	if clock - lastSendAt < ShopController.Spacing then
		notice(ShopView.reasonText("Busy") :: string, "Error")
		return false
	end
	local target = open.Target
	local request = table.clone(target.GiftRequest)
	request.RecipientUserId = userId
	local data = env.Data()
	local studio = (target.GiftProductId or 0) == 0 and env.IsStudio()
	local p: Pending = {
		Key = key,
		Target = target,
		Studio = studio,
		Phase = if studio then "Delay" else "Sent",
		StartedAt = clock,
		ShowAt = clock + motionNumber("Select", "PromptDelay", ShopController.PromptDelay),
		Deadline = clock + motionNumber("Buy", "PromptTimeout", ShopController.PromptTimeout),
		ProductId = target.GiftProductId or 0,
		GemsBefore = gemsNow(data),
		CoinsBefore = nil,
		Gift = true,
		Request = request,
		Recipient = { UserId = userId, Name = tostring(picked.Name) },
	}
	pending = p
	note("GiftPick:" .. key .. ":" .. tostring(userId) .. (if studio then ":Studio" else ""))
	if not studio then
		send(p)
	end
	return true
end

-- (binder actions.OnGiftCancel) CANCEL / B / Esc on the picker.
function ShopController:GiftCancel(key: string): boolean
	local open = gift
	if open == nil or open.Key ~= key then
		return false
	end
	gift = nil
	note("GiftCancel:" .. key)
	return true
end

-- (binder actions.OnToastAction, D39) the toast's OPEN (a crate) / USE (a reroll): the Inventory, where both live.
function ShopController:ToastAction(actionKey: string): boolean
	local kind = string.match(tostring(actionKey), "^(%a+):")
	note("ToastAction:" .. tostring(actionKey))
	if kind == "OpenCrate" or kind == "UseItem" then
		return env.OpenInventory()
	end
	return false
end

-- (D44) M8 at a section: "GemPacks" (the gem "+"), "CoinPacks" (the coin "+"), "Deals", "Offers". The 11-05 binder only
-- knows PointAtPacks.
function ShopController:PointAt(section: string): boolean
	if binder == nil then
		return false
	end
	pendingPoint = nil
	note("Point:" .. tostring(section))
	if pageMode() then
		call("PointAt", section)
	else
		call("PointAtPacks")
	end
	return true
end

------------------------------------------------------------------------------------------------
-- The screen
------------------------------------------------------------------------------------------------

local function onShown()
	if shown then
		return
	end
	shown = true
	revealedSince = nil
	note("Shown")
	rebuild(true) -- a visit (D18) + everything to the binder
end

local function onHidden()
	if not shown then
		return
	end
	shown = false
	revealedSince = nil
	note("Hidden")
	confirm = nil -- (page) the binder's pop-ups go with the Shop
	gift = nil
	local p = pending
	if p ~= nil and (p.Phase == "Delay" or p.Phase == "StandIn") then
		resolve(p, "Cancelled", { Reason = "Cancelled", Studio = true }) -- the stand-in goes with the Shop
	end
end

local function makeActions(): Actions
	return {
		OnBuy = function(key: string)
			ShopController:Buy(key)
		end,
		OnInspect = function(key: string)
			ShopController:InspectItem(key)
		end,
		OnPlus = function(which: string?)
			if pageMode() then
				ShopController:PointAt(if which == "Coins" then "CoinPacks" else "GemPacks") -- D44
			else
				ShopController:PointAtPacks()
			end
		end,
		OnBack = function(): boolean
			return ShopController:HandleBack()
		end,
		-- Shop v2 page (2026-11-11)
		OnGift = function(key: string)
			ShopController:Gift(key)
		end,
		OnConfirm = function(key: string, ok: boolean)
			ShopController:Confirm(key, ok == true)
		end,
		OnGiftSearch = function(key: string, text: string)
			ShopController:GiftSearch(key, text)
		end,
		OnGiftPick = function(key: string, userId: number)
			ShopController:GiftPick(key, userId)
		end,
		OnGiftCancel = function(key: string)
			ShopController:GiftCancel(key)
		end,
		OnToastAction = function(actionKey: string)
			ShopController:ToastAction(actionKey)
		end,
	} :: any
end

-- ShopFinal.new's last step: the actions back, then the data at once.
function ShopController:Bind(target: any): Actions
	local actions = makeActions()
	if type(target) ~= "table" then
		return actions
	end
	binder = target
	if type(target.SetActions) == "function" then
		local ok, problem = pcall(target.SetActions, target, actions)
		if not ok then
			warnOnce("SetActions", "binder:SetActions failed: " .. tostring(problem))
		end
	end
	lastSignature, lastCoins, lastGems = nil, nil, nil
	note("Bind")
	guard("Bind", rebuild, true)
	return actions
end

function ShopController:Step(_dt: number, now: number?)
	local clock = now or env.Clock()
	if shown then
		if env.Revealed() then
			revealedSince = revealedSince or clock
		else
			revealedSince = nil
		end
	end
	local p = pending
	if p ~= nil then
		if p.Phase == "Delay" and clock >= p.ShowAt then
			showStandIn(p)
		end
		local still = pending
		if still ~= nil and still == p and clock >= still.Deadline then
			timeout(still)
		end
	end
	stepPoint(clock)
	if dirty or clock >= nextTick then
		dirty = false
		nextTick = clock + ShopController.Tick
		rebuild(false, clock)
	end
end

------------------------------------------------------------------------------------------------
-- The Studio stand-in for Roblox's purchase prompt (product id 0 + ShopCatalog.StudioTestPurchases)
------------------------------------------------------------------------------------------------

local STAND_IN_ACTION = "Inkwave.ShopTestPrompt"

local function label(parent: Instance, name: string, text: string, size: number, color: Color3, y: number, height: number): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = UDim2.new(0.5, 0, 0, y)
	item.Size = UDim2.new(1, -40, 0, height)
	item.BackgroundTransparency = 1
	item.Font = Enum.Font.FredokaOne
	item.Text = text
	item.TextSize = size
	item.TextColor3 = color
	item.TextTruncate = Enum.TextTruncate.AtEnd
	item.Parent = parent
	return item
end

local function button(parent: Instance, name: string, text: string, background: Color3, color: Color3, side: number): TextButton
	local item = Instance.new("TextButton")
	item.Name = name
	item.AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0.5)
	item.Position = UDim2.new(0.5, side * 8, 1, -44)
	item.Size = UDim2.new(0.5, -28, 0, 52)
	item.BackgroundColor3 = background
	item.AutoButtonColor = true
	item.Font = Enum.Font.FredokaOne
	item.Text = text
	item.TextSize = 26
	item.TextColor3 = color
	item.Selectable = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = item
	item.Parent = parent
	return item
end

buildStandIn = function(args: StandInArgs): StandInHandle?
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	if playerGui == nil then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ShopTestPrompt"
	gui.Archivable = false
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = ShopController.StandInOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Key", args.Key)

	local dim = Instance.new("TextButton") -- swallows clicks meant for the Shop under it (Roblox's prompt is modal)
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.AutoButtonColor = false
	dim.Selectable = false
	dim.Text = ""
	dim.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(440, 236)
	panel.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
	panel.SelectionGroup = true
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.75
	stroke.Thickness = 2
	stroke.Parent = panel
	local scale = Instance.new("UIScale")
	local camera = Workspace.CurrentCamera
	local viewport = if camera ~= nil then camera.ViewportSize else Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(viewport.X / 1280, viewport.Y / 720) * 1.15, 0.85, 1.6)
	scale.Parent = panel

	label(panel, "Title", "Studio test purchase", 18, Color3.fromRGB(154, 154, 154), 24, 22)
	label(panel, "Item", args.Name, 30, Color3.new(1, 1, 1), 64, 36)
	label(panel, "Price", args.PriceText .. "  ·  nothing is charged", 22, Color3.fromHex("ffc25a"), 104, 28)
	label(panel, "Hint", "Enter = Buy   ·   Backspace / B = Cancel", 14, Color3.fromRGB(120, 120, 120), 136, 18)
	local buy = button(panel, "BuyBtn", "BUY", Color3.fromHex("ffc25a"), Color3.fromHex("1b1b1b"), 1)
	local cancel = button(panel, "CancelBtn", "CANCEL", Color3.fromRGB(74, 74, 74), Color3.new(1, 1, 1), -1)
	buy.NextSelectionLeft = cancel
	cancel.NextSelectionRight = buy

	local closed = false
	local previous = GuiService.SelectedObject
	local function close()
		if closed then
			return
		end
		closed = true
		pcall(function()
			ContextActionService:UnbindAction(STAND_IN_ACTION)
		end)
		if GuiService.SelectedObject ~= nil and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = if previous ~= nil and previous.Parent ~= nil then previous else nil
		end
		gui:Destroy()
	end
	local function choose(choice: string): boolean
		if closed then
			return false
		end
		if choice == "Buy" then
			task.spawn(args.OnBuy)
		else
			task.spawn(args.OnCancel)
		end
		return true
	end
	buy.Activated:Connect(function()
		choose("Buy")
	end)
	cancel.Activated:Connect(function()
		choose("Cancel")
	end)
	pcall(function()
		ContextActionService:BindActionAtPriority(STAND_IN_ACTION, function(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Sink
			end
			local code = input.KeyCode
			choose(if code == Enum.KeyCode.Return or code == Enum.KeyCode.KeypadEnter then "Buy" else "Cancel")
			return Enum.ContextActionResult.Sink
		end, false, ShopController.StandInPriority, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
	end)
	gui.Parent = playerGui
	if previous ~= nil then
		GuiService.SelectedObject = buy -- a pad was navigating: the stand-in takes the selection, BUY first
	end
	return {
		Close = function(_self: any)
			close()
		end,
		Press = function(_self: any, choice: string): boolean
			return choose(choice)
		end,
	}
end

------------------------------------------------------------------------------------------------
-- Studio DevBridge
------------------------------------------------------------------------------------------------

local function findPath(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

-- As if the server answered `args.Key`'s purchase (one is opened first, without a request, when none is).
local function fakeResult(args: any): { [string]: any }
	ensureView()
	local key = if type(args) == "table" then args.Key else nil
	local target = if type(key) == "string" then targets[key] else nil
	if target == nil then
		return { Ok = false, Reason = "UnknownKey" }
	end
	local ok = args.Ok == true
	local p = pending
	if p == nil or p.Key ~= key then
		if p ~= nil then
			resolve(p, "Cancelled", { Reason = "Cancelled" })
		end
		local clock = env.Clock()
		p = {
			Key = key,
			Target = target,
			Studio = true,
			Phase = "Sent",
			StartedAt = clock,
			ShowAt = clock,
			Deadline = clock + ShopController.PromptTimeout,
			ProductId = target.ProductId,
			GemsBefore = if view ~= nil then (view :: any).Gems else 0,
		}
		pending = p
		call("Purchase", key, "Prompt", { Kind = target.Kind, Studio = true, Fake = true })
	end
	local open = p :: Pending
	if open.Phase == "Delay" or open.Phase == "StandIn" then
		closeStandIn()
		open.Phase = "Sent"
	end
	finish(open, {
		Ok = ok,
		Reason = if type(args.Reason) == "string" then args.Reason elseif ok then nil else "Failed",
		Kind = target.Request.Kind,
		Action = "Buy",
		BundleId = target.Request.BundleId,
		DealId = target.Request.DealId,
		PackId = target.Request.PackId,
		Gems = if ok then target.Gems else nil,
	})
	return { Ok = true, State = ShopController:Inspect() }
end

local function fakeDay(args: any)
	local options = if type(args) == "table" then args else { Offset = args }
	if type(options.BeforeReset) == "number" then
		local now = env.Unix()
		dayOffset = ShopView.secondsToReset(env.Catalog(), now) - options.BeforeReset
	elseif type(options.Seconds) == "number" then
		dayOffset = options.Seconds
	else
		dayOffset = (tonumber(options.Offset) or 0) * 86400
	end
	note("FakeDay:" .. tostring(dayOffset))
	rebuild(false)
end

local function installDevBridge()
	if not RunService:IsStudio() or not RunService:IsRunning() then
		return
	end
	local existing = script:FindFirstChild("DevBridge")
	if existing ~= nil then
		existing:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevBridge"
	bindable.Archivable = false
	bindable.OnInvoke = function(command: any, argument: any): any
		if command == "Open" then
			return { Ok = ShopController:Open(), State = ShopController:Inspect() }
		elseif command == "OpenAtPacks" then
			local which = if type(argument) == "table" then argument.Which else argument
			return { Ok = ShopController:OpenAtPacks(if type(which) == "string" then which else nil), State = ShopController:Inspect() }
		elseif command == "Confirm" then
			local args = if type(argument) == "table" then argument else {}
			return { Ok = ShopController:Confirm(tostring(args.Key), args.Ok ~= false), State = ShopController:Inspect() }
		elseif command == "Gift" then
			local key = if type(argument) == "table" then argument.Key else argument
			return { Ok = ShopController:Gift(tostring(key)), Picker = ShopController:GiftPicker() }
		elseif command == "GiftSearch" then
			local args = if type(argument) == "table" then argument else {}
			return { Ok = ShopController:GiftSearch(tostring(args.Key), tostring(args.Text or "")) }
		elseif command == "GiftPick" then
			local args = if type(argument) == "table" then argument else {}
			return { Ok = ShopController:GiftPick(tostring(args.Key), tonumber(args.UserId) or 0), State = ShopController:Inspect() }
		elseif command == "Point" then
			local section = if type(argument) == "table" then argument.Section else argument
			return { Ok = ShopController:PointAt(tostring(section)) }
		elseif command == "ToastAction" then
			local actionKey = if type(argument) == "table" then argument.ActionKey else argument
			return { Ok = ShopController:ToastAction(tostring(actionKey)) }
		elseif command == "Press" then
			local gui = env.Gui()
			local path = if type(argument) == "table" then argument.Path else argument
			local target = if gui ~= nil and type(path) == "string" then findPath(gui, path) else nil
			if target == nil then
				return { Ok = false, Reason = "NotFound" }
			end
			UiScreens.Fx.Activate(target)
			return { Ok = true }
		elseif command == "Buy" then
			local key = if type(argument) == "table" then argument.Key else argument
			local ok, why = ShopController:Buy(tostring(key))
			return { Ok = ok, Reason = why, State = ShopController:Inspect() }
		elseif command == "FakeResult" then
			return fakeResult(argument)
		elseif command == "FakeDay" then
			fakeDay(argument)
		elseif command == "Device" then
			local name = if type(argument) == "table" then argument.Name else argument
			call("SetDevice", name)
			call("Refit")
		elseif command == "Prompt" then
			local choice = if type(argument) == "table" then argument.Choice else argument
			local handle = standIn
			if handle == nil then
				return { Ok = false, Reason = "NoPrompt" }
			end
			return { Ok = handle:Press(if choice == "Buy" then "Buy" else "Cancel") }
		elseif command == "Inspect" then
			local key = if type(argument) == "table" then argument.Key else argument
			return { Ok = ShopController:InspectItem(tostring(key)) }
		elseif command == "Reset" then
			table.clear(ownedMarks)
			dayOffset = 0
			lastVisit = nil
			gemsHold = nil
			coinsHold = nil
			confirm = nil
			gift = nil
			rebuild(true)
		elseif command ~= "State" then
			error("ShopController DevBridge: unknown command " .. tostring(command), 0)
		end
		return ShopController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle and public API
------------------------------------------------------------------------------------------------

function ShopController:Init()
	if listening then
		return
	end
	listening = true
	local function listen(name: string, handler: (any) -> ())
		local ok, connection = pcall(Net.Client.On, name, handler)
		if ok then
			table.insert(connections, connection)
		else
			log:Warn("cannot listen to %s: %s", name, tostring(connection))
		end
	end
	listen("Notify", function(payload: any)
		guard("Notify", ShopController.HandleNotify, ShopController, payload)
	end)
	listen("PlayerDataSync", function(_view: any)
		ShopController:HandleProfile()
	end)
	if RunService:IsRunning() and Players.LocalPlayer ~= nil then
		local ok, connection = pcall(function()
			return MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, purchased: boolean)
				guard("PromptFinished", ShopController.HandlePromptFinished, ShopController, userId, productId, purchased == true)
			end)
		end)
		if ok and connection ~= nil then
			table.insert(connections, connection)
		end
	end
end

function ShopController:Start()
	if started then
		return
	end
	started = true
	local name = ShopController.ScreenName
	table.insert(connections, UiScreens.Shown:Connect(function(shownName: string)
		if shownName == name then
			guard("Shown", onShown)
		end
	end))
	table.insert(connections, UiScreens.Hidden:Connect(function(hiddenName: string)
		if hiddenName == name then
			guard("Hidden", onHidden)
		end
	end))
	if Players.LocalPlayer ~= nil and RunService:IsRunning() then
		-- Heartbeat, not RenderStepped: the timers and timeouts keep going while Studio doesn't draw
		table.insert(connections, RunService.Heartbeat:Connect(PerfProbe.Wrap("ShopController", function(dt: number)
			guard("Step", ShopController.Step, ShopController, dt)
		end)))
	end
	if UiScreens:IsShown(name) then
		guard("Shown", onShown)
	end
	guard("DevBridge", installDevBridge)
end

function ShopController:GetBadge(): number
	return badge
end

function ShopController:GetState(): { [string]: any }
	return {
		View = view,
		Badge = badge,
		Pending = if pending ~= nil then (pending :: Pending).Key else nil,
		Shown = shown,
		Day = if view ~= nil then (view :: any).Day else nil,
	}
end

function ShopController:GetBinder(): any
	return binder
end

function ShopController:Inspect(): { [string]: any }
	local clock = env.Clock()
	local p = pending
	local keyed = {}
	for key, target in targets do
		keyed[key] = {
			Kind = target.Kind,
			Id = target.Id,
			Request = target.Request,
			ProductId = target.ProductId,
			State = target.Price.State,
			Text = target.Price.Text,
			Test = target.Price.Test,
			Inspect = target.Inspect,
		}
	end
	local function count(map: { [string]: any }): number
		local n = 0
		for _ in map do
			n += 1
		end
		return n
	end
	local catalog = env.Catalog()
	local marks = {}
	for mark in ownedMarks do
		table.insert(marks, mark)
	end
	table.sort(marks)
	return {
		Started = started,
		Live = ShopController:IsLive(),
		Bound = binder ~= nil,
		Shown = shown,
		Revealed = revealedSince ~= nil,
		Catalog = if catalog ~= nil then "ShopCatalog" else "Fallback",
		Day = if view ~= nil then (view :: any).Day else nil,
		DayOffset = dayOffset,
		Badge = badge,
		LastVisit = lastVisit,
		MarkedDay = markedDay,
		SeenDay = ShopView.seenDay((function(): any
			local data = env.Data()
			return if type(data) == "table" then data.Seen else nil
		end)()),
		Pending = if p ~= nil
			then { Key = p.Key, Phase = p.Phase, Studio = p.Studio, Age = clock - p.StartedAt, Left = p.Deadline - clock }
			else nil,
		StandIn = standIn ~= nil,
		PointPending = pendingPoint ~= nil,
		LastResult = lastResult,
		Store = { Known = store.Known, Bundles = count(store.Bundles), Deals = count(store.Deals), Packs = count(store.Packs) },
		Owned = marks,
		GemsHold = gemsHold,
		-- Shop v2 page (2026-11-11)
		Page = pageMode(),
		CoinsHold = coinsHold,
		Confirm = confirm,
		Gift = if gift ~= nil
			then { Key = (gift :: GiftState).Key, Search = (gift :: GiftState).Search, Status = (gift :: GiftState).Status, Rows = #ShopController:GiftPicker().Rows }
			else nil,
		GiftOwned = giftOwned,
		Policy = store.Policy,
		LastError = lastError,
		View = view,
		Targets = keyed,
		History = table.clone(history),
		Binder = if binder ~= nil then call("Inspect") else nil,
	}
end

-- Specs / previews: replace parts of the environment (nil = the real one again).
function ShopController:UseEnv(partial: { [string]: any }?)
	envOverride = if partial ~= nil then table.clone(partial) else {}
	rebuildEnv()
end

-- Specs: a stand-in binder (nil = none until ShopFinal binds), bound and fed at once.
function ShopController:UseBinder(stand: any)
	binder = stand
	lastSignature, lastCoins, lastGems = nil, nil, nil
	if stand ~= nil then
		rebuild(true)
	end
end

-- Specs: the Shop came into view / went away (what UiScreens.Shown / Hidden do live).
function ShopController:SetShown(value: boolean)
	if value then
		onShown()
	else
		onHidden()
	end
end

-- Specs: everything back to the start.
function ShopController:Stop()
	for _, connection in connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	if bridge ~= nil then
		(bridge :: BindableFunction):Destroy()
		bridge = nil
	end
	closeStandIn()
	binder = nil
	shown = false
	revealedSince = nil
	dirty = false
	nextTick = 0
	store = ShopView.emptyStore()
	table.clear(ownedMarks)
	view = nil
	targets = {}
	lastSignature, lastCoins, lastGems = nil, nil, nil
	badge = 0
	lastVisit = nil
	markedDay = nil
	dayOffset = 0
	pending = nil
	lastSendAt = -1e9
	lastResult = nil
	gemsHold = nil
	pendingPoint = nil
	coinsHold = nil
	confirm = nil
	gift = nil
	table.clear(giftOwned)
	table.clear(configModules)
	table.clear(history)
	table.clear(warned)
	lastError = nil
	lobbyModule, lobbyLooked = nil, false
	motionModule, motionLooked = nil, false
	listening = false
	started = false
	envOverride = {}
	rebuildEnv()
end

return ShopController

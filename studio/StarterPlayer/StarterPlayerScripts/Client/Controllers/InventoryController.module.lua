--!strict
--[[
	InventoryController — the InkShot Inventory on the client (InkShot Inventory build, helper C2, 2026-10-13;
	reference/inventory/build/CONTRACT.md "C2", PLAN.md §3, §6). The screen's look and motion are helper C1's binder
	(child InventoryScreen, with InventoryModel / Motion); this controller feeds it, sends the requests and runs the
	hand-off to the live crate show. The pure rules live in the child Flow.

	  * Data: Net PlayerDataSync (listened in Init, so the first view is not missed): view.Crates, view.Consumables,
	    view.Boosts (unix until), view.Inventory.Coins (else Currency), skins owned from view.Inventory.Items[].SkinId,
	    view.Quests (Quest Reroll's slot). Missing fields are tolerated (schema < 10: no consumables yet).
	  * Notify: "CrateResult" / "UseItemResult" (helper S: { Kind, Text, Data = { Ok, Reason?, ... } }) and "CrateShow"
	    (the local player's own: that opening's end = StartAt + CrateMath.times(#Items, best, CrateId).End + 2 s with
	    2+ crates (the results strip) or + 0.5 s; clock = workspace:GetServerTimeNow()).
	  * Screen: UiScreens' "InventoryScreen" (Keys.UiScreens names it once registered), bound when UiScreens binds it
	    (at Start or later: UiScreens.Bound / Ready), never an error when it never comes; until it is registered the
	    Studio DevBridge "Mount" clones StarterGui.UI.Drafts.InventoryScreen into PlayerGui. The binder is required
	    lazily (script:FindFirstChild("InventoryScreen")), so the controller boots without it.
	  * Shown -> binder:PlayEntrance once the screen is in view (the open wipe's hole opens: its hold is over; at once
	    without a wipe); Hidden -> binder:Reset; every frame while shown binder:Step(dt), and SetState once a second (the
	    boost timers' Now).
	  * OPEN ×N (actions.Open): RequestOpenCrate { CrateId, Count } (pcall: before the remote exists -> "OpenRefused");
	    the crate's count (and the coins) stay on what was shown until the return (Flow hold). CrateResult refused ->
	    binder:Feedback("OpenRefused", id, notice). CrateResult Ok -> binder:Throw(id); Flow.wipeDelay later (covered
	    as the crates start) UiScreens.OpenWipe covers and, under the cover, UiScreens:Hide(InventoryScreen, None) (the
	    lobby flow still thinks the Inventory is the screen); the show plays on the plate. At showEnd - coverTime
	    UiScreens:Show(InventoryScreen, { Wipe = true }): OnPresent (under the cover) releases the held count,
	    OnReveal plays binder:PlayEntrance() + binder:PunchCount(id). No return when the player deployed meanwhile, the
	    lobby moved to another screen, or the Inventory was not on screen at the CrateResult.
	    (2026-10-13, user request: "When someone is opening a chest make it so that they are able to walk around")
	    WalkDuringShow: under that cover the lobby flow goes Back too (LobbyController:Back()), so the show plays on the
	    plain lobby and the player walks the plate (LobbyController only walks on its lobby screen). The return is then
	    LobbyController:OpenScreen("Inventory") (the flow's own open wipe; the held count goes at Shown, still under
	    the cover; the entrance + count punch at the reveal), only while the lobby is on its own screen with no pop-up
	    over it (ReturnBlockers: the Equip frame, Settings, the bundle card). Reopened from the lobby mid-show: the real
	    count at once, OPEN stays locked until the show's end, no return after.
	    (2026-10-13, user request: "Hide the lobby buttons during the crate show") HideLobbyHud: right after that Back,
	    still under the cover, the lobby HUD (LobbyScreen) hides without the flow (it keeps LobbyScreen as its screen,
	    so walking stays on). The Inventory's return covers it; when the show ends on the plain lobby with no return
	    (a pop-up, a timeout) the HUD fades back; after a deploy the flow shows it on the next lobby visit.
	  * USE (actions.Use): RequestUseItem { ItemId, Slot? } (Quest Reroll without a slot: the first unfinished quest);
	    UseItemResult Ok -> binder:Feedback("Used", id), refused -> binder:Feedback("UseRefused", id, notice).
	  * NEW = items whose count rose since the join (Flow tracker), cleared by actions.Seen and by OPEN / USE.
	  * actions.Back -> LobbyController:Back() when it exists, else UiScreens:Hide(InventoryScreen).
	Public: :Open() (LobbyController:OpenScreen("Inventory") when it exists, else UiScreens:Show)   :Back()
	        :CloseCard() -> boolean (Esc / B: true = the open card is closing, stop there; false = go Back)
	        :CycleTab(+1 / -1) (Q / E, LB / RB)
	        :GetBadge() -> number   .BadgeChanged: Signal<(number)>   :GetState() -> State   :Inspect()
	        :RequestOpen(id, n) / :RequestUse(id, slot?) / :MarkSeen(id) (the binder's actions)
	        :HandleProfile(view) / :HandleNotify(payload) / :Step(dt, now?) (specs; the live ones come from Net and
	        RenderStepped)   :UseEnv(partial?) / :UseBinder(binder?) / :Stop() (specs)
	Studio only (a running client): InventoryController.DevBridge (BindableFunction): "State", "Mount" (clone the Drafts
	template into PlayerGui when the screen isn't registered yet), "Unmount", "Open", "Close" (the card first, else Back),
	"Press" { Path } (a button
	under the screen, e.g. "Screen.Stage.BackBtn"), "FakeData" { Crates?, Consumables?, Boosts? } (nil = the server's
	again), "Notify" <payload> (as if the server sent it), "FakeOpen" { CrateId, Count } (the whole OPEN hand-off on a
	local preview show: no server, nothing spent).
	Nothing yields in require, Init or Start.
	Owner: InkShot Inventory build, helper C2, 2026-10-13.

	(Lobby Minimal, lm-crates 2026-10-29; reference/lobby_minimal/screens/crates/NOTES.md C3 / C4 / C9 / C10 / C16, build
	record reference/lobby_minimal/build/crates/CHANGES.md) CrateHandoff: "Auto" (default) = "Frame" when CrateController
	can show its crate frame (MinimalStyle Minimal + the registered CrateOpenScreen), else "Wipe"; "Frame" / "Wipe" force
	one ("Wipe" = everything above, unchanged: the rollback). Frame: on CrateResult Ok (opened from the shown Inventory,
	or "Open again" from the frame) CrateController:OpenFrame shows the results over the blurred lobby (the Menu layer
	is exclusive: the Inventory steps aside, the lobby flow keeps it as its screen) and the opening ends at once (no
	throw, no wipe, no automatic return: C3 reverses the 10-14 D3 pick; C4: no walking while the frame is up). The
	frame's Done brings the Inventory back (UiScreens:Show, no wipe) with the count punch; its "Open ×N" is
	:RequestOpen again (a refusal shows in the frame: CrateController:FrameDeny). Esc / B: :CloseCard asks the frame
	first (skip, then Done), so the lobby's Back never fires under it.

	(2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/CONTRACT.md §4.2, record
	build/data/CHANGES.md) the Pages look's actions (the other looks never call them; State carries Skins, SkinByGun,
	Titles, EquippedTitle and Seen from Flow):
	  * Equip(kind, id) -> :RequestEquip: a skin -> RequestWearSkin { ItemId = its gun, SkinId } (InventoryService), a
	    title -> RequestEquipTitle { TitleId } (TitleService); one press per card at a time. Notify WearSkinResult /
	    EquipTitleResult (only answers to our own requests) -> binder:Feedback("Equipped", key) (State flips at once:
	    the PlayerDataSync with the server's truth follows) or Feedback("EquipRefused", key, notice); no answer in
	    ResultTimeout -> EquipRefused. key = the card key ("Skin:<SkinId>" / "Title:<id>", Flow.cardKey). Already worn
	    -> "Equipped" at once, nothing sent. With the Studio FakeData on, a thing only the fake owns is worn locally
	    (no server write).
	  * Inspect(kind, id) -> :InspectItem: a skin -> LobbyController:OpenShowroom { ItemId, SkinId, Name } (the try-out
	    room over the Inventory; closing it shows the lobby flow's screen, the Inventory, again). On that return the
	    entrance plays and binder:OpenCard(key) puts the pop-up back on that skin (InspectReturnWindow). Refused ->
	    Feedback("InspectRefused", key, notice). Titles PREVIEW is the binder's own (client only).
	  * Shop(where) -> :OpenShop: ShopController:OpenAtPacks("Coins") for "Coins", else :OpenAtPacks() (GEM PACKS); the
	    controller is required at the press, never at bind. Not opened (the live Shop isn't the Final / Page design)
	    -> Feedback("ShopRefused", where): the binder says "Soon!".
	  * MarkNew(keys) -> :MarkNew: the "Skin:" / "Title:" keys not seen yet go into State.Seen at once and to the
	    server as RequestMarkSeen (Flow.SeenPerRequest a request, MarkGap s apart: its rate limit); FakeData on = local
	    only.
	  * Skins and titles are never used: :RequestUse refuses them before anything is sent (Flow.notUsable).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local UiScreens = require(script.Parent.UiScreens)
local OpenWipe = require(script.Parent.UiScreens.OpenWipe)

local Flow = require(script.Flow)

type Callback = () -> ()

export type Env = {
	UserId: () -> number?,
	Clock: () -> number, -- server time (workspace:GetServerTimeNow())
	Unix: () -> number, -- State.Now: unix seconds, server-synced (the boosts' until)
	InLobby: () -> boolean, -- the player's Deployed attribute is not true
	Fire: (name: string, payload: any) -> (boolean, string?), -- Net.Client.Fire, never an error
	Show: (options: { [string]: any }) -> boolean, -- the Inventory screen (UiScreens, or the Studio mount)
	Hide: (options: { [string]: any }?) -> boolean,
	IsShown: () -> boolean,
	Revealed: () -> boolean, -- the shown screen is in view (no open wipe still covering it)
	Wipe: (onCovered: Callback, onReveal: Callback?) -> boolean, -- UiScreens.OpenWipe over the InkSplatterScreen
	CoverTime: () -> number, -- OpenWipe.coverTime() (2026-11-06: the open wipe's own pace)
	LobbyScreen: () -> string?, -- LobbyController:GetScreen()
	Lobby: () -> any, -- the LobbyController module (nil when it can't be required)
	Overlaid: () -> boolean, -- a ReturnBlockers pop-up is up over the lobby
	LobbyHud: (visible: boolean) -> boolean, -- the lobby HUD (LobbyScreen) up / away, the flow untouched; true = changed
	Crates: () -> any, -- (Lobby Minimal) the CrateController module (its crate frame), nil when it can't be required
	Shop: () -> any, -- (2026-11-11, pages build) the ShopController module (required at the press), nil when it can't be
}

type Opening = {
	CrateId: string,
	Count: number,
	SentAt: number,
	Phase: string, -- "Sent" | "Away" | "Returning"
	Hold: Flow.Hold?,
	SessionId: string?,
	StartAt: number?,
	ShowEnd: number?,
	WipeAt: number?, -- the wipe-away starts (nil: the Inventory was not on screen)
	WipeStarted: boolean,
	Covered: boolean,
	WasShown: boolean,
	ScreenAtOpen: string?,
	FinishBy: number?,
	Throw: number?,
	LeftFlow: boolean, -- (WalkDuringShow) the cover sent the lobby flow back to the lobby: the return goes through it
	Reopened: boolean, -- (WalkDuringShow) opened again from the lobby mid-show: no return
	HudHidden: boolean, -- (HideLobbyHud) the lobby HUD went away for the show
	Balance: number?, -- (audit 2026-11-14, round 6, client_ui_meta#32) the server's coins after the open (CrateResult Balance)
}

type PendingUse = { ItemId: string, Slot: number?, SentAt: number }

-- (2026-11-11, FinalInventory pages build) an EQUIP waiting for its answer
type PendingEquip = { Kind: string, Id: string, Key: string, Gun: string?, SentAt: number, CardKey: string?, Unequip: boolean? }

local InventoryController = {
	Name = "InventoryController",
	Dependencies = { "UiScreens" } :: { string },
	BadgeChanged = Signal.new() :: Signal.Signal<number>,
}

-- The screen's name in UiScreens (= its template's name in StarterGui.UI; Keys.UiScreens names it once registered).
InventoryController.ScreenName = ((Keys.UiScreens :: any).InventoryScreen or "InventoryScreen") :: string
InventoryController.FlowScreen = "Inventory" -- LobbyFlow's screen id (LobbyController:OpenScreen)
InventoryController.ResultTimeout = 10 -- s without a CrateResult / UseItemResult: refused "Timeout"
-- (2026-11-12, audit client_ui_meta#4) an open or a use (they spend) waits ResultTimeout x this before "Try again": a
-- slow server's late Ok still plays, and a second press can't spend again meanwhile
InventoryController.PaidWaitFactor = 3
InventoryController.ShowFallback = 40 -- s after StartAt (or the send) when no show end is known at all
InventoryController.ReturnGrace = 3 -- s after the return wipe's cover time: the opening ends anyway
InventoryController.EntranceTimeout = 3 -- s after Shown: the entrance plays even if no reveal was seen
InventoryController.Tick = 1 -- s between SetStates while shown (the boost timers)
InventoryController.MaxShows = 6 -- own CrateShows remembered (matching a CrateResult that came second)
-- (2026-10-13, user request) the crate show plays on the lobby and the player walks the plate meanwhile (false = the
-- Inventory stays the lobby flow's screen under the show and the player stands still, as first built)
InventoryController.WalkDuringShow = true
-- pop-ups over the lobby that stop the Inventory's return after a walked show (the player is busy with them)
InventoryController.ReturnBlockers = { "EquipScreen", "SettingsScreen", "MonetizationPackScreen" } :: { string }
-- (2026-10-13, user request) with WalkDuringShow the lobby buttons (LobbyScreen) stay hidden while the crates open
-- (false = they come back with the lobby, as on the first walk build)
InventoryController.HideLobbyHud = true
-- (Lobby Minimal, 2026-10-29) "Auto" | "Frame" | "Wipe": who shows an opening's results (header). Rollback: "Wipe".
InventoryController.CrateHandoff = "Auto"
-- (2026-11-11, FinalInventory pages build) s after INSPECT within which the Inventory's next show is the showroom's
-- return (the pop-up comes back on that skin); a later show is a plain open
InventoryController.InspectReturnWindow = 900
-- (pages build) s between RequestMarkSeen sends (its rate limit: 4 at once, then 1 a second); (2026-11-13, audit Modular
-- client_ui_meta#35) from that limit in Shared.Networking.Remotes: 1 / PerSecond + 0.05 (1.05 s today)
InventoryController.MarkGap = 1 / (require(ReplicatedStorage.Shared.Networking.Remotes) :: any).RequestMarkSeen.RateLimit.PerSecond + 0.05

local log = Log.new("InventoryController")

local connections: { any } = {}
local bridge: BindableFunction? = nil
local listening = false
local started = false
local warned: { [string]: boolean } = {}

local synced: Flow.Synced = Flow.readView(nil)
local fake: any = nil
local tracker: Flow.Tracker = Flow.newTracker()
local state: Flow.State = Flow.buildState(synced, { Now = 0 })
local badge = 0
local opening: Opening? = nil
local pendingUse: PendingUse? = nil
local shows: { Flow.ShowRecord } = {}
local lastResult: any = nil
local lastUse: any = nil
local history: { string } = {}

-- (2026-11-11, FinalInventory pages build) the Pages actions' state, one table (header)
local pages = {
	Equips = {} :: { [string]: PendingEquip }, -- by card key
	InspectReturn = nil :: { Key: string, At: number }?,
	Marked = {} :: { [string]: boolean }, -- Seen keys this session marked (State.Seen has them at once)
	MarkQueue = {} :: { string }, -- marked keys still to send
	NextMarkAt = 0,
	LastEquip = nil :: any,
	LastShop = nil :: any,
	ShopModule = nil :: any,
}

local binder: any = nil
local binderOverride: any = nil
local boundGui: ScreenGui? = nil
local shown = false
-- Punch: a walked show's return (its crate); Card: (pages build) the showroom's return (that skin's pop-up)
local pendingEntrance: { Deadline: number, Punch: string?, Card: string? }? = nil
local framePunch: string? = nil -- (Lobby Minimal) the crate whose frame's Done brings the Inventory back
local frameReturns = 0
local nextTick = 0

-- the Studio mount (DevBridge "Mount": the Drafts template before the screen is registered)
type Mount = { Gui: ScreenGui, Unbind: Callback, Shown: boolean }
local mount: Mount? = nil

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

------------------------------------------------------------------------------------------------
-- Environment (the real one; specs swap parts with :UseEnv)
------------------------------------------------------------------------------------------------

local function serverNow(): number
	local ok, now = pcall(function(): number
		return Workspace:GetServerTimeNow()
	end)
	return if ok and type(now) == "number" then now else os.time()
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

local cratesModule: any = nil
local cratesLooked = false
local function crates(): any
	if cratesLooked then
		return cratesModule
	end
	cratesLooked = true
	local module = script.Parent:FindFirstChild("CrateController")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		cratesModule = if ok then result else nil
	end
	return cratesModule
end

-- (2026-11-11, FinalInventory pages build) the ShopController, required at the first "+" / SHOP press (never at bind);
-- a failed require is tried again at the next press
local function shopModule(): any
	if pages.ShopModule ~= nil then
		return pages.ShopModule
	end
	local module = script.Parent:FindFirstChild("ShopController")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		pages.ShopModule = if ok and type(result) == "table" then result else nil
	end
	return pages.ShopModule
end

local function registeredGui(): ScreenGui?
	return UiScreens:Get(InventoryController.ScreenName)
end

local function currentGui(): ScreenGui?
	local m = mount
	if m ~= nil then
		return m.Gui
	end
	return registeredGui()
end

local onShown: () -> ()
local onHidden: () -> ()
local frameController: () -> any -- (Lobby Minimal) defined with the frame hand-off
local openFrame: (current: Opening) -> boolean

local function inkSplatterScreen(): ScreenGui?
	return UiScreens:Get(Keys.UiScreens.InkSplatterScreen)
end

local function wipe(onCovered: Callback, onReveal: Callback?): boolean
	local ok, result = pcall(OpenWipe.Open, inkSplatterScreen(), onCovered, onReveal)
	if not ok then
		warnOnce("Wipe", "the open wipe failed: " .. tostring(result))
		return false
	end
	return result == true
end

local function mountShow(m: Mount, options: { [string]: any }): boolean
	if m.Shown then
		return true
	end
	m.Shown = true
	local present = function()
		if mount == m and m.Shown then
			m.Gui.Enabled = true
			local onPresent = options.OnPresent
			if type(onPresent) == "function" then
				task.spawn(onPresent)
			end
		end
	end
	local reveal: Callback? = nil
	if type(options.OnReveal) == "function" then
		local given = options.OnReveal
		reveal = function()
			if mount == m and m.Shown then
				given()
			end
		end
	end
	local wiped = options.Wipe ~= false and wipe(present, reveal)
	if not wiped then
		present()
		if reveal ~= nil then
			task.spawn(reveal)
		end
	end
	onShown()
	return true
end

local function mountHide(m: Mount): boolean
	if not m.Shown then
		return false
	end
	m.Shown = false
	m.Gui.Enabled = false
	onHidden()
	return true
end

local DEFAULT_ENV: Env = {
	UserId = function(): number?
		local player = Players.LocalPlayer
		return if player ~= nil then player.UserId else nil
	end,
	Clock = serverNow,
	Unix = function(): number
		return math.floor(serverNow())
	end,
	InLobby = function(): boolean
		local player = Players.LocalPlayer
		return player ~= nil and player:GetAttribute(Keys.PlayerAttributes.Deployed) ~= true
	end,
	Fire = function(name: string, payload: any): (boolean, string?)
		local ok, result = pcall(Net.Client.Fire, name, payload)
		if not ok then
			return false, tostring(result)
		end
		return result ~= false, nil
	end,
	Show = function(options: { [string]: any }): boolean
		local m = mount
		if m ~= nil then
			return mountShow(m, options)
		end
		return UiScreens:Show(InventoryController.ScreenName, options :: any)
	end,
	Hide = function(options: { [string]: any }?): boolean
		local m = mount
		if m ~= nil then
			return mountHide(m)
		end
		return UiScreens:Hide(InventoryController.ScreenName, options :: any)
	end,
	IsShown = function(): boolean
		local m = mount
		if m ~= nil then
			return m.Shown
		end
		return UiScreens:IsShown(InventoryController.ScreenName)
	end,
	Revealed = function(): boolean
		local gui = currentGui()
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
	Wipe = wipe,
	CoverTime = function(): number
		local ok, seconds = pcall(function(): number
			-- (2026-11-06, reference/wipe_speed) the open wipe plays at its Speed attribute: its cover time, not SPAWN's
			return OpenWipe.coverTime()
		end)
		return if ok and type(seconds) == "number" and seconds > 0 then seconds else Flow.CoverTime
	end,
	LobbyScreen = function(): string?
		local controller = lobby()
		if controller == nil or type(controller.GetScreen) ~= "function" then
			return nil
		end
		local ok, screen = pcall(controller.GetScreen, controller)
		return if ok and type(screen) == "string" then screen else nil
	end,
	Lobby = lobby,
	Overlaid = function(): boolean
		for _, name in InventoryController.ReturnBlockers do
			local ok, up = pcall(UiScreens.IsShown, UiScreens, name)
			if ok and up == true then
				return true
			end
		end
		return false
	end,
	Crates = crates,
	Shop = shopModule, -- (2026-11-11, pages build)
	LobbyHud = function(visible: boolean): boolean
		local name = Keys.UiScreens.LobbyScreen
		if UiScreens:IsShown(name) == visible then
			return false
		end
		if visible then
			return UiScreens:Show(name, { Wipe = false, Sound = false })
		end
		return UiScreens:Hide(name, { Transition = "None", Sound = false })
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

------------------------------------------------------------------------------------------------
-- The binder (helper C1's InventoryScreen) through pcalls: it may not exist yet, and one bad call never stops the
-- controller
------------------------------------------------------------------------------------------------

local function call(method: string, ...: any): any
	local target = binder
	if target == nil then
		return nil
	end
	local fn = target[method]
	if type(fn) ~= "function" then
		warnOnce("Missing" .. method, "the Inventory binder has no :" .. method .. "()")
		return nil
	end
	local ok, result = pcall(fn, target, ...)
	if not ok then
		warnOnce("Call" .. method, "binder:" .. method .. " failed: " .. tostring(result))
		return nil
	end
	return result
end

local function holdOf(): Flow.Hold?
	local current = opening
	return if current ~= nil then current.Hold else nil
end

local function refresh()
	local merged = Flow.merge(synced, fake)
	state = Flow.buildState(merged, {
		Hold = holdOf(),
		New = tracker.New,
		Busy = opening ~= nil,
		Now = env.Unix(),
		Seen = pages.Marked, -- (2026-11-11, pages build) the shine's marks, before the server's sync carries them
	})
	if binder ~= nil then
		call("SetState", state)
		if mount == nil then
			local default = call("GetDefault")
			pcall(function()
				UiScreens:SetDefaultSelection(InventoryController.ScreenName, default)
			end)
		end
	end
	local value = Flow.badge(state)
	if value ~= badge then
		badge = value
		InventoryController.BadgeChanged:Fire(value)
	end
end

local function feedback(kind: string, itemId: string, reason: string?)
	note(kind .. ":" .. itemId .. (if reason ~= nil then ":" .. reason else ""))
	call("Feedback", kind, itemId, reason)
end

local function rawCount(id: string): number
	local merged = Flow.merge(synced, fake)
	local crates = merged.Crates or {}
	local consumables = merged.Consumables or {}
	return (crates :: any)[id] or (consumables :: any)[id] or 0
end

local function clearNew(id: string)
	if Flow.markSeen(tracker, id, rawCount(id)) then
		refresh()
	end
end

------------------------------------------------------------------------------------------------
-- Data
------------------------------------------------------------------------------------------------

local function observeAll()
	local merged = Flow.merge(synced, fake)
	Flow.observe(tracker, "Crate", merged.Crates)
	Flow.observe(tracker, "Consumable", merged.Consumables)
end

function InventoryController:HandleProfile(view: any)
	if type(view) ~= "table" then
		return
	end
	synced = Flow.readView(view)
	observeAll()
	refresh()
end

------------------------------------------------------------------------------------------------
-- OPEN ×N and the hand-off to the crate show (PLAN §6)
------------------------------------------------------------------------------------------------

function InventoryController:RequestOpen(itemId: any, n: any): (boolean, string)
	if type(itemId) ~= "string" or not Flow.isCrate(itemId) then
		return false, "Unknown"
	end
	local id = itemId :: string
	local wanted = math.clamp(math.floor(tonumber(n) or 1), 1, CrateConfig.MaxOpen)
	clearNew(id)
	local function refuse(reason: string): (boolean, string)
		feedback("OpenRefused", id, Flow.notice("Open", reason))
		return false, reason
	end
	if opening ~= nil then
		return refuse("Busy")
	end
	if not env.InLobby() then
		return refuse("NotInLobby")
	end
	local have = state.Crates[id] or 0
	if have < wanted then
		return refuse("NotEnough")
	end
	local sent, problem = env.Fire("RequestOpenCrate", { CrateId = id, Count = wanted })
	if not sent then
		warnOnce("FireOpen", "RequestOpenCrate could not be sent: " .. tostring(problem))
		return refuse("Unavailable")
	end
	opening = {
		CrateId = id,
		Count = wanted,
		SentAt = env.Clock(),
		Phase = "Sent",
		Hold = { CrateId = id, Count = have, Coins = state.Coins },
		SessionId = nil,
		StartAt = nil,
		ShowEnd = nil,
		WipeAt = nil,
		WipeStarted = false,
		Covered = false,
		WasShown = false,
		ScreenAtOpen = nil,
		FinishBy = nil,
		Throw = nil,
		LeftFlow = false,
		Reopened = false,
		HudHidden = false,
	}
	note(string.format("open:%s x%d", id, wanted))
	refresh()
	return true, "Sent"
end

local function finish(current: Opening, why: string)
	if opening ~= current then
		return
	end
	opening = nil
	note("opening:" .. why)
	-- (HideLobbyHud) the show ended on the plain lobby (no return: a pop-up, a timeout): the lobby HUD comes back. After
	-- the Inventory's return or a deploy the lobby flow shows it again on its next visit.
	if current.HudHidden and env.InLobby() and env.LobbyScreen() == Keys.UiScreens.LobbyScreen then
		current.HudHidden = false
		if env.LobbyHud(true) then
			note("hudBack")
		end
	end
	refresh()
end

------------------------------------------------------------------------------------------------
-- (Lobby Minimal, lm-crates 2026-10-29) the crate frame hand-off (CrateHandoff "Frame")
------------------------------------------------------------------------------------------------

-- CrateController when its frame can show the results now, else nil (the Wipe hand-off runs)
frameController = function(): any
	local handoff = InventoryController.CrateHandoff
	if handoff == "Wipe" or mount ~= nil then
		return nil
	end
	local host = env.Crates()
	if host == nil or type(host.FrameAvailable) ~= "function" then
		return nil
	end
	local ok, available = pcall(host.FrameAvailable, host)
	return if ok and available == true then host else nil
end

-- the frame's Done: the Inventory comes back (no wipe) with the count punch; nothing when the lobby moved on
local function frameDone(crateId: string)
	if not env.InLobby() or env.LobbyScreen() ~= InventoryController.ScreenName then
		note("frameDone:noReturn")
		return
	end
	framePunch = crateId
	frameReturns += 1
	note("frameDone")
	if not env.Show({ Wipe = false }) then
		framePunch = nil
	end
end

openFrame = function(current: Opening): boolean
	local host = frameController()
	if host == nil then
		return false
	end
	local fromFrame = host:IsFrameShown() == true
	if not current.WasShown and not fromFrame then
		return false -- not opened from the Inventory (or the frame): the old path (no return)
	end
	local hold = current.Hold
	local before = if hold ~= nil then hold.Count else (state.Crates[current.CrateId] or 0)
	local crateId = current.CrateId
	local ok, opened = pcall(host.OpenFrame, host, {
		SessionId = current.SessionId,
		CrateId = crateId,
		Count = current.Count,
		Left = math.max(0, before - current.Count),
		Coins = if hold ~= nil and hold.Coins ~= nil then hold.Coins else state.Coins,
		Gems = state.Gems,
		Balance = current.Balance, -- (audit 2026-11-14, round 6, client_ui_meta#32) nil = not in the answer
		Actions = {
			Done = function()
				frameDone(crateId)
			end,
			Again = function(n: number): (boolean, string?)
				local sent, reason = InventoryController:RequestOpen(crateId, n)
				return sent, if sent then nil else Flow.notice("Open", reason)
			end,
		},
	})
	if not ok or opened ~= true then
		if not ok then
			warnOnce("OpenFrame", "CrateController:OpenFrame failed: " .. tostring(opened))
		end
		return false
	end
	current.Phase = "Frame"
	finish(current, "frame") -- the results are on screen; the next Open may go at once (the plate show queues)
	return true
end

function InventoryController:HandleCrateResult(data: any, text: any): (boolean, string)
	local current = opening
	if current == nil or current.Phase ~= "Sent" then
		return false, "Stale"
	end
	if type(data) ~= "table" then
		return false, "Invalid"
	end
	if data.CrateId ~= nil and data.CrateId ~= current.CrateId then
		return false, "Other"
	end
	lastResult = data
	if data.Ok ~= true then
		opening = nil
		local notice = Flow.notice("Open", data.Reason, text)
		feedback("OpenRefused", current.CrateId, notice)
		local frameHost = frameController()
		if frameHost ~= nil and frameHost:IsFrameShown() then
			frameHost:FrameDeny(notice) -- (Lobby Minimal) an "Open again" from the frame: the reason shows there
		end
		refresh()
		return true, "Refused"
	end
	local now = env.Clock()
	current.Phase = "Away"
	current.SessionId = if type(data.SessionId) == "string" then data.SessionId else nil
	current.StartAt = if type(data.StartAt) == "number" then data.StartAt else nil
	current.ShowEnd = Flow.matchShow(shows, current.SessionId, current.CrateId, current.Count, now) or Flow.endFromResult(data)
	current.ScreenAtOpen = env.LobbyScreen()
	current.WasShown = env.IsShown()
	local balance = data.Balance -- (audit 2026-11-14, round 6, client_ui_meta#32)
	current.Balance = if type(balance) == "number" and balance == balance then balance else nil
	if openFrame(current) then
		return true, "Frame"
	end
	if current.WasShown then
		local seconds = call("Throw", current.CrateId)
		current.Throw = if type(seconds) == "number" then seconds else nil
		current.WipeAt = now + Flow.wipeDelay(current.StartAt, now, env.CoverTime())
	end
	note("away:" .. tostring(current.SessionId))
	refresh()
	return true, "Away"
end

-- The local player's own CrateShow (any opening, also admin ones): remembered; the opening it belongs to learns
-- its end.
function InventoryController:HandleCrateShow(data: any): (boolean, string)
	if type(data) ~= "table" or type(data.SessionId) ~= "string" then
		return false, "Invalid"
	end
	local userId = env.UserId()
	if userId == nil or data.UserId ~= userId then
		return false, "Other"
	end
	local endAt = Flow.showEnd(data)
	if endAt == nil then
		return false, "Invalid"
	end
	local n = if type(data.Items) == "table" then #data.Items else 1
	local crateId = if type(data.CrateId) == "string" then data.CrateId else nil
	table.insert(shows, { SessionId = data.SessionId, CrateId = crateId, Count = n, End = endAt :: number, At = env.Clock() })
	while #shows > InventoryController.MaxShows do
		table.remove(shows, 1)
	end
	local current = opening
	if current ~= nil then
		local same = if current.SessionId ~= nil
			then current.SessionId == data.SessionId
			else current.CrateId == crateId and current.Count == n
		if same then
			current.SessionId = data.SessionId
			current.ShowEnd = endAt
			return true, "Matched"
		end
	end
	return true, "Seen"
end

-- The wipe-away: the ink covers, and under the cover the Inventory goes (no transition: the lobby flow keeps it as
-- its screen, so the lobby HUD stays away while the show runs).
-- (WalkDuringShow) under the away cover the lobby flow goes back to the lobby as well: the show plays on the plain
-- lobby, where the player walks (LobbyController only walks on its lobby screen). Only when the flow has the
-- Inventory on top (not the Studio mount); the return then reopens it through the flow.
local function leaveFlow(current: Opening)
	if not InventoryController.WalkDuringShow or mount ~= nil then
		return
	end
	local controller = env.Lobby()
	if controller == nil or type(controller.Back) ~= "function" or type(controller.OpenScreen) ~= "function" then
		return
	end
	if env.LobbyScreen() ~= InventoryController.ScreenName then
		return
	end
	local ok, result = pcall(controller.Back, controller)
	if not ok then
		warnOnce("BackShow", "LobbyController:Back failed under the show: " .. tostring(result))
		return
	end
	if result == false then
		return
	end
	current.LeftFlow = true
	current.ScreenAtOpen = env.LobbyScreen() -- the lobby's own screen: the return needs it still there
	note("walk")
	-- (HideLobbyHud) the lobby buttons go too, still under the cover: only the plate, the walker and the crates
	if InventoryController.HideLobbyHud and current.ScreenAtOpen == Keys.UiScreens.LobbyScreen then
		current.HudHidden = env.LobbyHud(false)
		if current.HudHidden then
			note("hudAway")
		end
	end
end

local function startAwayWipe(current: Opening)
	current.WipeStarted = true
	local function covered(fade: boolean)
		if opening ~= current or current.Covered then
			return
		end
		current.Covered = true
		note("covered")
		env.Hide(if fade then { Sound = false } else { Transition = "None", Sound = false })
		leaveFlow(current)
	end
	local wiped = env.Wipe(function()
		covered(false)
	end, nil)
	if not wiped then
		covered(true) -- no wipe (switched off / another transition): the screen fades away instead
	end
end

local function screenUnchanged(current: Opening): boolean
	return env.LobbyScreen() == current.ScreenAtOpen
end

local function beginReturn(current: Opening, now: number)
	current.Phase = "Returning"
	current.FinishBy = now + env.CoverTime() + InventoryController.ReturnGrace
	if not current.WasShown then
		finish(current, "noReturn:notShown")
		return
	end
	if current.Reopened then
		finish(current, "noReturn:reopened") -- opened again from the lobby mid-show: seen already
		return
	end
	if not env.InLobby() then
		finish(current, "noReturn:deployed")
		return
	end
	if not screenUnchanged(current) then
		finish(current, "noReturn:screen")
		return
	end
	if env.IsShown() then
		finish(current, "noReturn:shown") -- back already (e.g. opened again): nothing to return to
		return
	end
	if current.LeftFlow then
		-- (WalkDuringShow) the player walked the lobby meanwhile: back through the flow (its open wipe), not over a
		-- pop-up; Shown releases the count, Step plays the entrance + punch at the reveal
		if env.Overlaid() then
			finish(current, "noReturn:overlaid")
			return
		end
		local controller = env.Lobby()
		local opened = false
		if controller ~= nil and type(controller.OpenScreen) == "function" then
			local ok, result = pcall(controller.OpenScreen, controller, InventoryController.FlowScreen)
			opened = ok and result ~= false
			if not ok then
				warnOnce("OpenShow", "LobbyController:OpenScreen failed after the show: " .. tostring(result))
			end
		end
		if not opened then
			finish(current, "noReturn:show")
			return
		end
		note("return")
		return
	end
	local crateId = current.CrateId
	note("return")
	local showing = env.Show({
		Wipe = true,
		OnPresent = function()
			-- under the cover: the count is the server's again (the punch shows the drop)
			if opening == current and current.Hold ~= nil then
				current.Hold = nil
				refresh()
			end
		end,
		OnReveal = function()
			if opening == current then
				current.Hold = nil
				refresh()
				call("PlayEntrance")
				call("PunchCount", crateId)
				finish(current, "returned")
			end
		end,
	})
	if not showing then
		finish(current, "noReturn:show")
	end
end

local function stepOpening(current: Opening, now: number)
	if not env.InLobby() then
		finish(current, "deployed") -- deployed meanwhile: no return (CrateController already cut the show)
		return
	end
	if current.Phase == "Sent" then
		if now > current.SentAt + InventoryController.ResultTimeout * InventoryController.PaidWaitFactor then -- (meta#4)
			opening = nil
			feedback("OpenRefused", current.CrateId, Flow.notice("Open", "Timeout"))
			refresh()
		end
		return
	end
	if current.Phase == "Away" then
		local wipeAt = current.WipeAt
		if wipeAt ~= nil and not current.WipeStarted and now >= wipeAt then
			startAwayWipe(current)
		end
		local endAt = current.ShowEnd
			or (if current.StartAt ~= nil then (current.StartAt :: number) + InventoryController.ShowFallback else nil)
			or current.SentAt + InventoryController.ShowFallback
		if (wipeAt == nil or current.WipeStarted) and now >= Flow.returnAt(endAt, env.CoverTime()) then
			beginReturn(current, now)
		end
	elseif current.Phase == "Returning" then
		if current.FinishBy ~= nil and now > (current.FinishBy :: number) then
			finish(current, "returnTimeout")
		end
	end
end

------------------------------------------------------------------------------------------------
-- USE
------------------------------------------------------------------------------------------------

function InventoryController:RequestUse(itemId: any, slot: any): (boolean, string)
	if type(itemId) ~= "string" then
		return false, "Unknown"
	end
	-- (2026-11-11, FinalInventory pages build) a skin or a title is never used (its card EQUIPs): nothing is sent
	if Flow.notUsable(itemId) then
		warnOnce("UseNotUsable", "a skin / title reached USE (never sent): " .. tostring(itemId))
		return false, "NotUsable"
	end
	local id = itemId :: string
	clearNew(id)
	local function refuse(reason: string): (boolean, string)
		feedback("UseRefused", id, Flow.notice("Use", reason))
		return false, reason
	end
	if pendingUse ~= nil then
		return false, "Busy" -- one at a time (a double press): no notice
	end
	local item = Flow.consumableItems()[id]
	if item == nil then
		return refuse("Unknown")
	end
	if (state.Consumables[id] or 0) <= 0 then
		return refuse("NotEnough")
	end
	local chosen: number? = if type(slot) == "number" then math.floor(slot) else nil
	if item.Kind == "QuestReroll" and chosen == nil then
		local pick, why = Flow.rerollSlot(synced.Quests)
		if pick == nil then
			return refuse(why or "NoQuests")
		end
		chosen = pick
	end
	local sent, problem = env.Fire("RequestUseItem", { ItemId = id, Slot = chosen })
	if not sent then
		warnOnce("FireUse", "RequestUseItem could not be sent: " .. tostring(problem))
		return refuse("Unavailable")
	end
	pendingUse = { ItemId = id, Slot = chosen, SentAt = env.Clock() }
	note("use:" .. id .. (if chosen ~= nil then "@" .. chosen else ""))
	return true, "Sent"
end

function InventoryController:HandleUseResult(data: any, text: any): (boolean, string)
	local current = pendingUse
	if current == nil then
		return false, "Stale"
	end
	if type(data) ~= "table" then
		return false, "Invalid"
	end
	if data.ItemId ~= nil and data.ItemId ~= current.ItemId then
		return false, "Other"
	end
	pendingUse = nil
	lastUse = data
	if data.Ok == true then
		feedback("Used", current.ItemId, nil)
		return true, "Used"
	end
	feedback("UseRefused", current.ItemId, Flow.notice("Use", data.Reason, text))
	return true, "Refused"
end

function InventoryController:MarkSeen(itemId: any)
	if type(itemId) == "string" then
		clearNew(itemId)
	end
end

------------------------------------------------------------------------------------------------
-- (2026-11-11, FinalInventory pages build, inv2-data; CONTRACT §4.2) EQUIP, INSPECT, "+" / SHOP and the shine's marks
------------------------------------------------------------------------------------------------

-- Wears it in the client's copy at once: the synced view (and the FakeData when it carries that field), until the next
-- PlayerDataSync brings the server's truth. inFakeOnly: only in the FakeData (a thing the real profile doesn't own).
local function wearLocally(kind: string, id: string, gun: string?, inFakeOnly: boolean?)
	if inFakeOnly and fake ~= nil then
		local copy = table.clone(fake)
		if kind == "Skin" and gun ~= nil then
			local worn = table.clone(Flow.merge(synced, fake).SkinByGun)
			worn[gun] = id
			copy.SkinByGun = worn
		elseif kind == "Title" then
			copy.EquippedTitle = id
		end
		fake = copy
		refresh()
		return
	end
	if kind == "Skin" and gun ~= nil then
		local worn = table.clone(synced.SkinByGun or {})
		worn[gun] = id
		synced.SkinByGun = worn
		if fake ~= nil and type(fake.SkinByGun) == "table" then
			local copy = table.clone(fake)
			local fakeWorn = table.clone(fake.SkinByGun)
			fakeWorn[gun] = id
			copy.SkinByGun = fakeWorn
			fake = copy
		end
	elseif kind == "Title" then
		synced.EquippedTitle = id
		if fake ~= nil and fake.EquippedTitle ~= nil then
			local copy = table.clone(fake)
			copy.EquippedTitle = id
			fake = copy
		end
	end
	refresh()
end

-- FakeData only: a thing the fake lists but the real profile doesn't own (EQUIP answers locally, no server write).
local function fakeOnly(plan: Flow.EquipPlan): boolean
	if fake == nil then
		return false
	end
	if plan.Kind == "Skin" then
		return (synced.Skins or {})[plan.Id] == nil
	end
	return (synced.Titles or {})[plan.Id] ~= true
end

function InventoryController:RequestEquip(kind: any, id: any): (boolean, string)
	local plan, reason = Flow.equipPlan(state, kind, id)
	if plan == nil then
		local key = if type(kind) == "string" and type(id) == "string" then Flow.cardKey(kind, id) else nil
		if key ~= nil then
			if reason == "Worn" then
				feedback("Equipped", key, nil) -- already worn: nothing to send
				return true, "Worn"
			end
			feedback("EquipRefused", key, Flow.equipNotice(kind, reason))
		end
		return false, reason or "Unknown"
	end
	local current = plan :: Flow.EquipPlan
	if pages.Equips[current.Key] ~= nil then
		return false, "Busy" -- a double press: no notice
	end
	if fakeOnly(current) then
		note("equip:" .. current.Key .. ":fake")
		wearLocally(current.Kind, current.Id, current.Gun, true)
		feedback("Equipped", current.Key, nil)
		return true, "Fake"
	end
	local sent, problem = env.Fire(current.Remote, current.Payload)
	if not sent then
		warnOnce("Fire" .. current.Remote, current.Remote .. " could not be sent: " .. tostring(problem))
		feedback("EquipRefused", current.Key, Flow.equipNotice(current.Kind, "Unavailable"))
		return false, "Unavailable"
	end
	pages.Equips[current.Key] =
		{ Kind = current.Kind, Id = current.Id, Key = current.Key, Gun = current.Gun, SentAt = env.Clock() }
	note("equip:" .. current.Key)
	return true, "Sent"
end

-- (2026-11-17, INVENTORY tabs build, reference/inventory_v3/build/CHANGES.md) UNEQUIP (the Tabs look's button): a worn
-- skin goes back to its gun's default look (RequestWearSkin { ItemId, SkinId = "Default" }), a worn title comes off
-- (RequestEquipTitle { TitleId = "" }). Answers -> binder:Feedback("Unequipped" | "UnequipRefused", the card's key, notice?).
-- Already off -> "Unequipped" at once, nothing sent. FakeData: a thing only the fake owns comes off locally.
function InventoryController:RequestUnequip(kind: any, id: any): (boolean, string)
	local plan, reason = Flow.unequipPlan(state, kind, id)
	local key = if type(kind) == "string" and type(id) == "string" then Flow.cardKey(kind, id) else nil
	if plan == nil then
		if key ~= nil then
			if reason == "NotWorn" then
				feedback("Unequipped", key, nil)
				return true, "NotWorn"
			end
			feedback("UnequipRefused", key, Flow.equipNotice(kind, reason))
		end
		return false, reason or "Unknown"
	end
	local current = plan :: any
	if pages.Equips[current.PendingKey] ~= nil then
		return false, "Busy" -- a double press: no notice
	end
	if fake ~= nil then
		local fakeOnlyThing = if current.Kind == "Skin" then (synced.Skins or {})[id] == nil else (synced.Titles or {})[id] ~= true
		if fakeOnlyThing then
			note("unequip:" .. current.Key .. ":fake")
			wearLocally(current.Kind, current.Id, current.Gun, true)
			feedback("Unequipped", current.Key, nil)
			return true, "Fake"
		end
	end
	local sent, problem = env.Fire(current.Remote, current.Payload)
	if not sent then
		warnOnce("Fire" .. current.Remote, current.Remote .. " could not be sent: " .. tostring(problem))
		feedback("UnequipRefused", current.Key, Flow.equipNotice(current.Kind, "Unavailable"))
		return false, "Unavailable"
	end
	pages.Equips[current.PendingKey] = {
		Kind = current.Kind,
		Id = current.Id,
		Key = current.PendingKey,
		Gun = current.Gun,
		SentAt = env.Clock(),
		CardKey = current.Key,
		Unequip = true,
	}
	note("unequip:" .. current.Key)
	return true, "Sent"
end

-- Notify WearSkinResult { ItemId, SkinId, Ok, Reason? } / EquipTitleResult { TitleId, Ok, Reason? }: only answers to
-- our own requests (the Weapons screen wears skins too).
function InventoryController:HandleEquipResult(kind: string, data: any, text: any): (boolean, string)
	if type(data) ~= "table" then
		return false, "Invalid"
	end
	-- (2026-11-17, INVENTORY tabs build) an UNEQUIP's answer: TitleId "" / SkinId "Default" (with its gun)
	if (kind == "Title" and data.TitleId == "") or (kind == "Skin" and data.SkinId == "Default") then
		local pk = if kind == "Title" then "Unequip:Title" else "Unequip:Skin:" .. tostring(data.ItemId)
		local waiting = pages.Equips[pk]
		if waiting == nil then
			return false, "Stale"
		end
		pages.Equips[pk] = nil
		pages.LastEquip = data
		if data.Ok == true then
			wearLocally(waiting.Kind, waiting.Id, waiting.Gun)
			feedback("Unequipped", waiting.CardKey or pk, nil)
			return true, "Unequipped"
		end
		feedback("UnequipRefused", waiting.CardKey or pk, Flow.equipNotice(kind, data.Reason, text))
		return true, "Refused"
	end
	local id = if kind == "Skin" then data.SkinId else data.TitleId
	local key = if type(id) == "string" then Flow.cardKey(kind, id) else nil
	local pending = if key ~= nil then pages.Equips[key] else nil
	if key == nil or pending == nil then
		return false, "Stale"
	end
	pages.Equips[key] = nil
	pages.LastEquip = data
	if data.Ok == true then
		wearLocally(pending.Kind, pending.Id, pending.Gun)
		feedback("Equipped", key, nil)
		return true, "Equipped"
	end
	feedback("EquipRefused", key, Flow.equipNotice(kind, data.Reason, text))
	return true, "Refused"
end

function InventoryController:InspectItem(kind: any, id: any): (boolean, string)
	if kind ~= "Skin" or type(id) ~= "string" then
		return false, "Unknown" -- (a title's PREVIEW is the binder's own)
	end
	local key = Flow.cardKey("Skin", id)
	local catalog = (Flow.skinCatalog(id) :: any)
	if catalog == nil then
		feedback("InspectRefused", key, Flow.inspectNotice("Unknown"))
		return false, "Unknown"
	end
	local controller = env.Lobby()
	if mount ~= nil or controller == nil or type(controller.OpenShowroom) ~= "function" then
		feedback("InspectRefused", key, Flow.inspectNotice("Unavailable"))
		return false, "Unavailable"
	end
	local request = { ItemId = catalog.ItemId, SkinId = id, Name = catalog.DisplayName }
	local ok, opened = pcall(controller.OpenShowroom, controller, request)
	if not ok then
		warnOnce("OpenShowroom", "LobbyController:OpenShowroom failed: " .. tostring(opened))
	end
	if ok and opened == true then
		pages.InspectReturn = { Key = key, At = env.Clock() }
		note("inspect:" .. id)
		return true, "Opened"
	end
	feedback("InspectRefused", key, Flow.inspectNotice("Refused"))
	return false, "Refused"
end

function InventoryController:OpenShop(where: any): boolean
	local coins = where == "Coins"
	local shop = env.Shop()
	local opened = false
	if shop ~= nil and type(shop.OpenAtPacks) == "function" then
		local ok: boolean, result: any
		if coins then
			ok, result = pcall(shop.OpenAtPacks, shop, "Coins")
		else
			ok, result = pcall(shop.OpenAtPacks, shop)
		end
		if not ok then
			warnOnce("OpenAtPacks", "ShopController:OpenAtPacks failed: " .. tostring(result))
		end
		opened = ok and result == true
	end
	local label = if coins then "Coins" else "Gems"
	pages.LastShop = { Where = label, Opened = opened }
	note("shop:" .. label .. (if opened then "" else ":refused"))
	if not opened then
		feedback("ShopRefused", if type(where) == "string" then where else label, nil)
	end
	return opened
end

-- One RequestMarkSeen of the queued keys (Flow.SeenPerRequest at most), MarkGap s after the last one.
local function flushMarks(now: number)
	local queue = pages.MarkQueue
	if #queue == 0 or now < pages.NextMarkAt then
		return
	end
	local batch: { string } = {}
	while #queue > 0 and #batch < Flow.SeenPerRequest do
		table.insert(batch, table.remove(queue, 1) :: string)
	end
	pages.NextMarkAt = now + InventoryController.MarkGap
	local sent, problem = env.Fire("RequestMarkSeen", { Keys = batch })
	if not sent then
		warnOnce("FireMarkSeen", "RequestMarkSeen could not be sent: " .. tostring(problem))
		-- (2026-11-12, audit client_ui_meta#11) the batch goes back to the front of the queue (it was lost, no retry)
		for i = #batch, 1, -1 do
			table.insert(queue, 1, batch[i])
		end
	end
end

function InventoryController:MarkNew(keys: any): number
	local fresh = Flow.freshSeen(keys, state.Seen, pages.Marked)
	if #fresh == 0 then
		return 0
	end
	for _, key in fresh do
		pages.Marked[key] = true
		if fake == nil then
			table.insert(pages.MarkQueue, key) -- FakeData on: the marks stay local (no server write)
		end
	end
	note("marknew:" .. #fresh .. (if fake ~= nil then ":fake" else ""))
	refresh()
	flushMarks(env.Clock())
	return #fresh
end

function InventoryController:HandleNotify(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local kind = payload.Kind
	if kind == "CrateResult" then
		InventoryController:HandleCrateResult(Flow.payloadData(payload), payload.Text)
	elseif kind == "UseItemResult" then
		InventoryController:HandleUseResult(Flow.payloadData(payload), payload.Text)
	elseif kind == "CrateShow" then
		InventoryController:HandleCrateShow(payload.Data)
	elseif kind == "WearSkinResult" then -- (2026-11-11, pages build) EQUIP's answers
		InventoryController:HandleEquipResult("Skin", Flow.payloadData(payload), payload.Text)
	elseif kind == "EquipTitleResult" then
		InventoryController:HandleEquipResult("Title", Flow.payloadData(payload), payload.Text)
	end
end

------------------------------------------------------------------------------------------------
-- Screen
------------------------------------------------------------------------------------------------

local ACTIONS = {
	Back = function()
		InventoryController:Back()
	end,
	Open = function(itemId: string, n: number)
		InventoryController:RequestOpen(itemId, n)
	end,
	Use = function(itemId: string, slot: number?)
		InventoryController:RequestUse(itemId, slot)
	end,
	Seen = function(itemId: string)
		InventoryController:MarkSeen(itemId)
	end,
	-- (2026-11-11, FinalInventory pages build, inv2-data; CONTRACT §4.2) the Pages look's skins and titles, its "+" / SHOP
	-- buttons and the one-time shine's marks (the other looks never call them)
	Equip = function(kind: string, id: string)
		InventoryController:RequestEquip(kind, id)
	end,
	-- (2026-11-17, INVENTORY tabs build) the Tabs look's UNEQUIP (skins back to the gun's default look, titles off)
	Unequip = function(kind: string, id: string)
		InventoryController:RequestUnequip(kind, id)
	end,
	Inspect = function(kind: string, id: string)
		InventoryController:InspectItem(kind, id)
	end,
	Shop = function(where: string?)
		InventoryController:OpenShop(where)
	end,
	MarkNew = function(keys: { string })
		InventoryController:MarkNew(keys)
	end,
}

local function unbind()
	if binder ~= nil and binderOverride == nil then
		call("Destroy")
	end
	binder = binderOverride
	boundGui = nil
	shown = false
	pendingEntrance = nil
end

local function bind(gui: ScreenGui?)
	if gui == nil or (gui == boundGui and binder ~= nil) then
		return
	end
	if binderOverride ~= nil then
		binder = binderOverride
		boundGui = gui
		refresh()
		return
	end
	local module = script:FindFirstChild("InventoryScreen")
	if module == nil or not module:IsA("ModuleScript") then
		warnOnce("NoBinder", "InventoryController.InventoryScreen (the binder) is missing: the Inventory stays empty")
		return
	end
	local okRequire, Screen = pcall(require, module)
	if not okRequire or type(Screen) ~= "table" or type((Screen :: any).bind) ~= "function" then
		warnOnce("BadBinder", "InventoryController.InventoryScreen did not load: " .. tostring(Screen))
		return
	end
	if binder ~= nil then
		unbind()
	end
	local ok, result = pcall((Screen :: any).bind, gui, ACTIONS)
	if not ok or result == nil then
		warnOnce("Bind", "could not bind the Inventory screen: " .. tostring(result))
		return
	end
	binder = result
	boundGui = gui
	note("bound:" .. gui.Name)
	refresh()
	if env.IsShown() then
		onShown()
	end
end

onShown = function()
	shown = true
	-- (2026-11-11, FinalInventory pages build) back from the showroom (INSPECT) within the window: the pop-up comes back on
	-- that skin after the entrance; any show uses the return up
	local back = pages.InspectReturn
	pages.InspectReturn = nil
	local inspectCard: string? = if back ~= nil and env.Clock() - back.At <= InventoryController.InspectReturnWindow
		then back.Key
		else nil
	local punch = framePunch
	if punch ~= nil then
		-- (Lobby Minimal) back from the crate frame's Done: the entrance, then the count punch
		framePunch = nil
		refresh()
		pendingEntrance = { Deadline = env.Clock() + InventoryController.EntranceTimeout, Punch = punch }
		return
	end
	local current = opening
	if current ~= nil and current.LeftFlow then
		-- (WalkDuringShow) shown again through the lobby flow: the server's count (the return: still under its open
		-- wipe's cover; reopened from the lobby mid-show: at once, and no return after)
		current.Hold = nil
		if current.Phase == "Away" then
			current.Reopened = true
		end
	end
	refresh()
	if current ~= nil and current.Phase == "Returning" then
		pendingEntrance = if current.LeftFlow
			then { Deadline = env.Clock() + InventoryController.EntranceTimeout, Punch = current.CrateId }
			else nil -- the return plays its own entrance at the reveal (+ the count punch)
		return
	end
	pendingEntrance = { Deadline = env.Clock() + InventoryController.EntranceTimeout, Card = inspectCard }
end

onHidden = function()
	shown = false
	pendingEntrance = nil
	call("Reset")
end

------------------------------------------------------------------------------------------------
-- The frame step
------------------------------------------------------------------------------------------------

function InventoryController:Step(dt: number, now: number?)
	local t = if now ~= nil then now else env.Clock()
	local current = opening
	if current ~= nil then
		stepOpening(current, t)
	end
	local use = pendingUse
	if use ~= nil and t > use.SentAt + InventoryController.ResultTimeout * InventoryController.PaidWaitFactor then -- (meta#4)
		pendingUse = nil
		feedback("UseRefused", use.ItemId, Flow.notice("Use", "Timeout"))
	end
	-- (2026-11-11, FinalInventory pages build) EQUIP answers that never came; the shine's queued marks
	for key, equip in pages.Equips do
		if t > equip.SentAt + InventoryController.ResultTimeout then
			pages.Equips[key] = nil
			feedback(if equip.Unequip then "UnequipRefused" else "EquipRefused", equip.CardKey or key, Flow.equipNotice(equip.Kind, "Timeout"))
		end
	end
	flushMarks(t)
	local waiting = pendingEntrance
	if waiting ~= nil and binder ~= nil and shown then
		if env.Revealed() or t >= waiting.Deadline then
			pendingEntrance = nil
			call("PlayEntrance")
			if waiting.Card ~= nil then
				call("OpenCard", waiting.Card) -- (pages build) back from the showroom: that skin's pop-up
			end
			local punch = waiting.Punch
			if punch ~= nil then
				-- (WalkDuringShow) a walked show's return lands: the count punches, the opening is over
				call("PunchCount", punch)
				local current = opening
				if current ~= nil and current.Phase == "Returning" then
					finish(current, "returned")
				end
			end
		end
	end
	if shown and binder ~= nil then
		call("Step", dt)
		if t >= nextTick then
			nextTick = t + InventoryController.Tick
			refresh() -- the boost timers' Now
		end
	end
end

------------------------------------------------------------------------------------------------
-- Studio DevBridge
------------------------------------------------------------------------------------------------

local function findTemplate(): ScreenGui?
	local name = InventoryController.ScreenName
	local instances = Keys.Instances :: any
	local roots = {
		ReplicatedStorage:FindFirstChild(instances.UiTemplates or "UITemplates"),
		StarterGui:FindFirstChild(instances.StarterUi or "UI"),
	}
	for _, root in roots do
		if root ~= nil then
			local drafts = root:FindFirstChild("Drafts")
			local found = (if drafts ~= nil then drafts:FindFirstChild(name) else nil) or root:FindFirstChild(name)
			if found ~= nil and found:IsA("ScreenGui") then
				return found
			end
		end
	end
	return nil
end

local function doMount(): (boolean, string)
	if registeredGui() ~= nil then
		bind(registeredGui())
		return true, "Registered"
	end
	if mount ~= nil then
		return true, "Mounted"
	end
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local template = findTemplate()
	if playerGui == nil or template == nil then
		return false, if template == nil then "NoTemplate" else "NoPlayerGui"
	end
	local CloneScreen = require(script.Parent.UiScreens.ScreenCloner) :: any
	local order = 30
	pcall(function()
		local policy = UiScreens.Policy :: any
		local rule = policy.Screens[InventoryController.ScreenName]
		order = if rule ~= nil then policy.displayOrder(InventoryController.ScreenName) else policy.Layers.Menu.DisplayOrder + 8
	end)
	local gui = CloneScreen.CloneScreen(template, nil, order) :: ScreenGui
	gui.Name = InventoryController.ScreenName .. "Mount"
	gui.Parent = playerGui
	local attachment = (UiScreens.Scale :: any).Attach(gui)
	local unbindText = (UiScreens.BigText :: any).Bind(gui)
	UiScreens.Fx.BindAll(gui)
	mount = {
		Gui = gui,
		Shown = false,
		Unbind = function()
			pcall(function()
				attachment:Destroy()
			end)
			pcall(unbindText)
			gui:Destroy()
		end,
	}
	bind(gui)
	return true, "Mounted"
end

local function doUnmount()
	local m = mount
	if m == nil then
		return
	end
	if m.Shown then
		mountHide(m)
	end
	if boundGui == m.Gui then
		unbind()
	end
	mount = nil
	m.Unbind()
	bind(registeredGui())
end

local function findPath(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

-- The whole OPEN hand-off on a local preview show (CrateController.previewPayload, StartAt = now + MenuLead): the
-- held count, the throw, both wipes, the return and the punch, without the server (nothing is spent).
local function fakeOpen(args: any): { [string]: any }
	local options = if type(args) == "table" then args else {}
	local crateId = if type(options.CrateId) == "string" then options.CrateId else "StreetPaint"
	local n = math.clamp(math.floor(tonumber(options.Count) or 1), 1, CrateConfig.MaxOpen)
	local savedFire = envOverride.Fire
	envOverride.Fire = function(): (boolean, string?)
		return true, nil
	end
	rebuildEnv()
	local sent, why = InventoryController:RequestOpen(crateId, n)
	envOverride.Fire = savedFire
	rebuildEnv()
	if not sent then
		return { Ok = false, Reason = why }
	end
	local okShow, data = pcall(function(): any
		local CrateController = require(script.Parent.CrateController) :: any
		local payload = CrateController.previewPayload({ CrateId = crateId, Count = n })
		if payload == nil then
			return nil
		end
		payload.StartAt = env.Clock() + ((CrateConfig :: any).MenuLead or 1.6)
		CrateController:HandleShow(payload)
		return payload
	end)
	local show = if okShow then data else nil
	if show ~= nil then
		InventoryController:HandleCrateShow(show)
	end
	local startAt = if show ~= nil then show.StartAt else env.Clock() + 1.6
	InventoryController:HandleCrateResult({
		Ok = true,
		CrateId = crateId,
		Count = n,
		SessionId = if show ~= nil then show.SessionId else nil,
		StartAt = startAt,
		End = if show ~= nil then nil else startAt + 8,
	}, "")
	return { Ok = true, Show = show ~= nil, State = InventoryController:Inspect() }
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
	bindable.OnInvoke = function(command: any, argument: any): any
		if command == "Mount" then
			local ok, how = doMount()
			return { Ok = ok, How = how, State = InventoryController:Inspect() }
		elseif command == "Unmount" then
			doUnmount()
		elseif command == "Open" then
			InventoryController:Open()
		elseif command == "Close" then
			if not InventoryController:CloseCard() then
				InventoryController:Back()
			end
		elseif command == "Press" then
			local gui = currentGui()
			local path = if type(argument) == "table" then argument.Path else argument
			local target = if gui ~= nil and type(path) == "string" then findPath(gui, path) else nil
			if target == nil then
				return { Ok = false, Reason = "NotFound" }
			end
			UiScreens.Fx.Activate(target)
			return { Ok = true }
		elseif command == "FakeData" then
			InventoryController:SetFakeData(argument) -- (2026-11-11, pages build: the same three steps, now a method)
		elseif command == "Notify" then
			InventoryController:HandleNotify(argument)
		elseif command == "FakeOpen" then
			return fakeOpen(argument)
		elseif command ~= "State" then
			error("InventoryController DevBridge: unknown command " .. tostring(command), 0)
		end
		return InventoryController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle and public API
------------------------------------------------------------------------------------------------

function InventoryController:Init()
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
	listen("PlayerDataSync", function(view: any)
		InventoryController:HandleProfile(view)
	end)
	listen("Notify", function(payload: any)
		InventoryController:HandleNotify(payload)
	end)
end

function InventoryController:Start()
	if started then
		return
	end
	started = true
	local name = InventoryController.ScreenName
	bind(registeredGui())
	table.insert(connections, UiScreens.Bound:Connect(function(boundName: string)
		if boundName == name and mount == nil then
			bind(registeredGui())
		end
	end))
	table.insert(connections, UiScreens.Ready:Connect(function()
		if mount == nil then
			bind(registeredGui())
		end
	end))
	table.insert(connections, UiScreens.Shown:Connect(function(shownName: string)
		if shownName == name and mount == nil then
			onShown()
		end
	end))
	table.insert(connections, UiScreens.Hidden:Connect(function(hiddenName: string)
		if hiddenName == name and mount == nil then
			onHidden()
		end
	end))
	if Players.LocalPlayer ~= nil and RunService:IsRunning() then
		table.insert(connections, RunService.RenderStepped:Connect(PerfProbe.Wrap("InventoryController", function(dt: number)
			InventoryController:Step(dt)
		end)))
		-- (CONTRACT "C2") the screen exists only once the coordinator registers it: a late bind, never an error
		task.spawn(function()
			local gui = UiScreens:WaitFor(name, 60)
			if gui ~= nil and mount == nil then
				bind(gui)
			end
		end)
	end
	installDevBridge()
end

-- LobbyController:OpenScreen("Inventory") when the lobby has it (the flow owns the screen stack), else UiScreens.
function InventoryController:Open(): boolean
	local controller = env.Lobby()
	if mount == nil and controller ~= nil and type(controller.OpenScreen) == "function" then
		local ok, result = pcall(controller.OpenScreen, controller, InventoryController.FlowScreen)
		if ok then
			return result ~= false
		end
		warnOnce("OpenScreen", "LobbyController:OpenScreen failed: " .. tostring(result))
	end
	return env.Show({})
end

-- actions.Back: LobbyController:Back() when it exists (the flow pops its stack), else the screen just hides.
function InventoryController:Back(): boolean
	local controller = env.Lobby()
	if mount == nil and controller ~= nil and type(controller.Back) == "function" then
		local ok, result = pcall(controller.Back, controller)
		if ok then
			return result ~= false
		end
		warnOnce("Back", "LobbyController:Back failed: " .. tostring(result))
	end
	return env.Hide(nil)
end

-- (C1's note, 2026-10-13) Esc / gamepad B on the Inventory: the open card closes first. Returns true when a card was
-- open (and is now closing): the caller stops there; false = nothing to close, go Back. Never calls Back itself, so
-- LobbyController's back handling can call it first without a loop.
function InventoryController:CloseCard(): boolean
	-- (Lobby Minimal) the crate frame over the Inventory takes Esc / B first (skip, then Done)
	local host = if InventoryController.CrateHandoff ~= "Wipe" then env.Crates() else nil
	if host ~= nil and type(host.IsFrameShown) == "function" and host:IsFrameShown() then
		local ok, handled = pcall(host.FrameBack, host)
		return not ok or handled ~= false
	end
	if binder == nil or not shown then
		return false
	end
	if call("IsCardOpen") == true then
		call("CloseCard")
		return true
	end
	return false
end

-- (C1's note) Q / E or LB / RB on the Inventory: the next / previous tab (direction +1 / -1).
-- (2026-11-05, FinalInventory lead) Esc / B / Backspace once CloseCard found nothing to close: a binder with HandleBack
-- (the Final look) plays its close (M13) and goes Back itself when the fold ends (true = handled). The V2 / Lobby
-- Minimal binders have none: false, and LobbyController goes Back at once as before.
function InventoryController:HandleBack(): boolean
	local target = binder
	if target == nil or not shown or mount ~= nil or type(target.HandleBack) ~= "function" then
		return false
	end
	return call("HandleBack") == true
end

function InventoryController:CycleTab(direction: number): boolean
	if binder == nil or not shown then
		return false
	end
	call("CycleTab", if direction < 0 then -1 else 1)
	return true
end

function InventoryController:GetBadge(): number
	return badge
end

function InventoryController:GetState(): Flow.State
	return table.clone(state)
end

function InventoryController:GetBinder(): any
	return binder
end

function InventoryController:Inspect(): { [string]: any }
	local current = opening
	local now = env.Clock()
	return {
		Started = started,
		Screen = InventoryController.ScreenName,
		Bound = binder ~= nil,
		Gui = if boundGui ~= nil then (boundGui :: ScreenGui).Name else nil,
		Mounted = mount ~= nil,
		Shown = shown,
		EntrancePending = pendingEntrance ~= nil,
		Badge = badge,
		State = state,
		Known = synced.Known,
		Fake = fake ~= nil,
		Opening = if current ~= nil
			then {
				CrateId = current.CrateId,
				Count = current.Count,
				Phase = current.Phase,
				Held = current.Hold ~= nil,
				SessionId = current.SessionId,
				WasShown = current.WasShown,
				Covered = current.Covered,
				WipeIn = if current.WipeAt ~= nil then (current.WipeAt :: number) - now else nil,
				ReturnIn = if current.ShowEnd ~= nil then Flow.returnAt(current.ShowEnd :: number, env.CoverTime()) - now else nil,
				ScreenAtOpen = current.ScreenAtOpen,
				LeftFlow = current.LeftFlow,
				Reopened = current.Reopened,
				HudHidden = current.HudHidden,
			}
			else nil,
		PendingUse = if pendingUse ~= nil then (pendingUse :: PendingUse).ItemId else nil,
		LastResult = lastResult,
		LastUse = lastUse,
		Shows = #shows,
		CrateHandoff = InventoryController.CrateHandoff,
		FrameMode = frameController() ~= nil,
		FrameReturns = frameReturns,
		History = table.clone(history),
		Binder = if binder ~= nil then call("Inspect") else nil,
		-- (2026-11-11, FinalInventory pages build) EQUIP / INSPECT / SHOP / the shine's marks (State has Skins, SkinByGun,
		-- Titles, EquippedTitle, Seen)
		Pages = (function(): { [string]: any }
			local equips: { string } = {}
			for key in pages.Equips do
				table.insert(equips, key)
			end
			table.sort(equips)
			local marked = 0
			for _ in pages.Marked do
				marked += 1
			end
			local back = pages.InspectReturn
			return {
				Equips = equips,
				LastEquip = pages.LastEquip,
				InspectReturn = if back ~= nil then back.Key else nil,
				LastShop = pages.LastShop,
				Marked = marked,
				MarkQueue = #pages.MarkQueue,
				EntranceCard = if pendingEntrance ~= nil then (pendingEntrance :: any).Card else nil,
			}
		end)(),
	}
end

-- (2026-11-11, FinalInventory pages build) the DevBridge "FakeData" (Studio) and specs: laid over the synced view, each
-- given field replacing the synced one (Flow.merge; nil = the server's view again).
function InventoryController:SetFakeData(data: any)
	fake = if type(data) == "table" then data else nil
	observeAll()
	refresh()
end

-- (2026-11-11, FinalInventory pages build) specs: a copy of the actions the binder gets.
function InventoryController:GetActions(): { [string]: any }
	return table.clone(ACTIONS)
end

-- Specs / previews: replace parts of the environment (nil = the real one again).
function InventoryController:UseEnv(partial: { [string]: any }?)
	envOverride = if partial ~= nil then table.clone(partial) else {}
	rebuildEnv()
end

-- Specs: a stand-in binder (nil = C1's InventoryScreen again). Bound at once to a placeholder gui.
function InventoryController:UseBinder(stand: any)
	binderOverride = stand
	binder = stand
	boundGui = nil
	if stand ~= nil then
		refresh()
	end
end

-- Specs: the screen came into view / went away (what UiScreens.Shown / Hidden do live).
function InventoryController:SetShown(value: boolean)
	if value then
		onShown()
	else
		onHidden()
	end
end

-- Specs: everything back to the start.
function InventoryController:Stop()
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
	if mount ~= nil then
		local m = mount :: Mount
		mount = nil
		m.Unbind()
	end
	if binder ~= nil and binderOverride == nil then
		call("Destroy")
	end
	binder = nil
	binderOverride = nil
	boundGui = nil
	shown = false
	pendingEntrance = nil
	framePunch = nil
	frameReturns = 0
	cratesModule = nil
	cratesLooked = false
	nextTick = 0
	synced = Flow.readView(nil)
	fake = nil
	tracker = Flow.newTracker()
	opening = nil
	pendingUse = nil
	table.clear(shows)
	table.clear(history)
	table.clear(warned)
	lastResult = nil
	lastUse = nil
	-- (2026-11-11, FinalInventory pages build)
	table.clear(pages.Equips)
	table.clear(pages.Marked)
	table.clear(pages.MarkQueue)
	pages.InspectReturn = nil
	pages.NextMarkAt = 0
	pages.LastEquip = nil
	pages.LastShop = nil
	pages.ShopModule = nil
	listening = false
	started = false
	envOverride = {}
	rebuildEnv()
	state = Flow.buildState(synced, { Now = 0 })
	badge = 0
end

return InventoryController

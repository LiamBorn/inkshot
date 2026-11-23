--!strict
--[[
	LobbyController — the wave H lobby (Documentation/WAVE_H.md §1, §3, §4.2, §4.5, §4.8; Chat 33).

	While the player is not deployed (Player attribute `Deployed` / RotationStateChanged.Deployed, Chat 31)
	the client is in the lobby: the designer's LobbyScreen over a lobby shot of the player's own avatar
	(LobbyView), no gameplay HUD, Menu input context. From there:
	  Loadout  LoadoutScreen (4 loadouts: click = equip, RequestSelectLoadout) -> LoadoutEditScreen (Figma Group
	           362 since 2026-10-05: Primary / Secondary / Utility cards (the design's MELEE card is Utility), the
	           Special on the first ability button, coin counters; the other buttons are "soon"; slots,
	           special, skins, big spinnable preview; every change is saved with RequestSaveLoadout) -> the
	           weapon picker (WeaponShopScreen in picker mode: owned items of the slot, stats, EQUIP)
	  Shop     WeaponShopScreen (Figma Group 364 since 2026-10-05): RIFLES / SMGS / SHOTGUNS / SNIPERS / MISC tabs
	           (SMGS "soon": no SMG yet), OWNED / FOR SALE / NORMAL CHEST ("soon" until premium items exist), stats,
	           exists count, coins, BUY -> CONFIRM -> RequestPurchaseItem (result from the profile), EQUIP into
	           the equipped loadout
	  SPAWN    F / gamepad X / tap -> RequestDeploy { LoadoutIndex } -> once deployed the InkSplatter covers
	           the screen (team ink), the lobby leaves, the camera cuts into the round, the splatter clears
	  Coins    (Figma Group 367 lobby, 2026-10-05) the lobby's coin counter follows the profile
	           (LobbyScreen:SetCurrency; gems show 0, the game has none); GAMEMODES, PASS and the + buttons
	           are "soon" like Inventory
	  Loadouts (Figma Group 357, 2026-10-05) the LOADOUTS screen's big render shows the equipped loadout's
	           primary, so the avatar steps out there as in the editor and the shop (LoadoutScreen HasPreview);
	           its + buttons and emote wheel are "soon" (notices on that screen)
	Settings: K / gamepad Start (and the lobby's settings button) open the existing settings panel
	(UIController:OpenMenu("Settings"); the old menus run in their settings-only mode). Escape is never
	bound (Roblox's menu only). The flow is the pure LobbyFlow; data comes through ProfileAdapter (profile
	v4 from Chat 35, v3 until then). Active only when RotationConfig.Enabled.

	Public API (additive):
	  LobbyController.StateChanged: Signal<()>   (presentation changed)
	  :IsInLobby(): boolean   :GetScreen(): string?   :GetData(): ProfileAdapter.LobbyData
	  :OpenSettings()         (toggle; K / Start / the settings buttons)
	Studio only: LobbyController.DevBridge (BindableFunction child of this module), see devCommand.
	(2026-10-08, weapon showroom: reference/weapon_showroom/PLAN.md §§2, 6, 9, 10; WORKPLAN stream C)
	  Bundle card  MonetizationPackScreen (ScreenPolicy layer Popup: over the lobby, never hiding it). It pops once
	               per join and rejoin (client memory) after the lobby's entrance intro, on the lobby's main screen;
	               never while deploying, in a round, under the results or the map vote; skipped for the join when
	               the player owns the bundle or nothing is on sale (S6). The shop's NORMAL CHEST and SKINS buttons
	               and the lobby's chest button (LobbyBundleBtn, a runtime addition) open it again.
	  Room         the card's Inspect opens LobbyController.Showroom (TV-on): the card hides and the showcase HUD
	               GunPreviewScreen shows under the dark cover; BACK / the room's Esc / B close it (TV-off) and the
	               card comes back. The HUD's tiles, view tile and touch buttons drive the room.
	  Store        PriceBtn / GiftBtn on both screens (StoreButtons) -> RequestStorePurchase { Kind = "Buy" |
	               "Gift", BundleId, RecipientUserId? } (feature-detected: "SOON" until the remote exists); Notify
	               StoreCatalog / StoreResult / GiftReceived answer; GiftPicker picks the gift's recipient.
	  Input        while the card or the room is open the lobby's keys are off and the avatar doesn't turn, except
	               F / gamepad X over the card: the card closes and the deploy goes on, as the SPAWN plate's "Press F"
	               says (not while its gift picker is open). Escape / Backspace / gamepad B close the card (or its gift
	               picker).
	(2026-10-08, reference/lobby_bootrace) Late screens: a slow client boot can bind the designer screens after the
	lobby's 30 s waits ran out (one boot took ~55 s). Such a screen is no longer skipped for the session: LateScreens
	binds it once UiScreens has it (UiScreens.Bound / Ready) and catchUp gives it what it missed (the lobby's chest
	button and key hints, the profile's numbers, the store's buttons); the screen the flow already shows comes up
	filled, with its entrance. Only a UiScreens that is ready without the screen turns that part off. The join popup
	waits for the card.
	(2026-10-10, reference/loading_screen/PLAN.md §5) Loading screen: while the join's loading screen
	(ReplicatedFirst.LoadingScreen, feature-detected at Start) covers the lobby, the lobby's entrance (PlayIntro) and
	the bundle card wait for its Revealing (the entrance plays during its crossfade, the card times from then); SPAWN
	(F / gamepad X / the plate) waits until the screen is gone (Done: no deploy wipe under its fade). Without the module,
	or once it is gone, everything is as before.
	(2026-10-12, reference/lobby_plate) The lobby view is LobbyWalk: while the server's lobby plate exists
	(LobbyPlateService) the player walks their own avatar around it with the other lobby players, the camera following
	(WASD / stick / touch stick + jump; drag or right stick to look), the menu staying on screen; without the plate it is
	LobbyView's pedestal shot as before. Same View calls (SetTurnEnabled = walking allowed).
	(2026-10-13, user request: opening a UI frame plays the SPAWN effect; reference/ui_frame_open) Opening the loadouts,
	the editor, the shop / picker, or the bundle card from a button plays SPAWN's splat wipe (UiScreens.OpenWipe, by
	ScreenPolicy's OpenWipe); going back (Back, the room's TV-off) and the join's card popup don't. The avatar steps out
	of the shot under the wipe's cover, and the card's pop plays as the hole opens.
	(2026-10-13, Weapons screen; reference/weapons_redesign/PLAN.md, the user's decisions: all recommendations) The
	WEAPONS screen (Screens/WeaponsScreen, a temporary template) replaces the loadout cards and the loadout editor: the
	"Loadouts" screen id (the hotbar's Loadout button, renamed Weapons) shows it. Its categories Primary / Secondary /
	Utility / Abilities, the 4 loadouts (pips), equips (RequestSaveLoadout), buys (RequestPurchaseItem, BUY -> CONFIRM),
	skins, and the per-weapon passives (RequestSetPassives, profile v9) with NEW badges (RequestMarkSeen) live there.
	Its state is the `weaponsUi` table below (this top level is at Luau's local limit).
	Owner: Chat 33.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local TweenService = game:GetService("TweenService") -- (weapon showroom) the lobby's chest button bobs
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog) -- (weapon showroom)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes) -- (weapon showroom) is the store's request there yet?

local CameraController = require(script.Parent.CameraController)
local CharacterVisualController = require(script.Parent.CharacterVisualController)
local InputController = require(script.Parent.InputController)
local UIController = require(script.Parent.UIController)
local UiScreens = require(script.Parent.UiScreens)
local WeaponCatalog = require(script.Parent.UIController.Catalog) -- (weapon showroom) weapon descriptions

local Common = require(script.Common)
local InputRouting = require(script.InputRouting)
local LoadoutRules = require(script.LoadoutRules)
local LobbyFlow = require(script.LobbyFlow)
local LobbyView = require(script.LobbyView)
local ProfileAdapter = require(script.ProfileAdapter)
local ShopModel = require(script.ShopModel)
local UiFx = require(script.Parent.Parent.UI.UiFx)
local WeaponStats = require(script.WeaponStats)
local GiftPicker = require(script.GiftPicker) -- (weapon showroom)
local Showroom = require(script.Showroom)
local StoreButtons = require(script.StoreButtons)
local LateScreens = require(script.LateScreens) -- (2026-10-08) screens UiScreens binds after their wait ran out

local LobbyScreen = require(script.Screens.LobbyScreen)
local WeaponsScreen = require(script.Screens.WeaponsScreen) -- (2026-10-13) replaces LoadoutScreen + LoadoutEditScreen
local WeaponShopScreen = require(script.Screens.WeaponShopScreen)
local GunPreviewScreen = require(script.Screens.GunPreviewScreen) -- (weapon showroom)
local MonetizationPackScreen = require(script.Screens.MonetizationPackScreen)

type Signal<T...> = Signal.Signal<T...>
type LobbyData = ProfileAdapter.LobbyData
type Loadout = LoadoutRules.Loadout
type Presentation = LobbyFlow.Presentation

local log = Log.new("LobbyController")

local ACTION_NAME = "Inkwave.Lobby"
local ACTION_PRIORITY = 3050 -- above InputController (3000), below the settings panel's Back (3100)
local SAVE_DELAY = 0.35 -- seconds a loadout edit waits (coalesces quick edits)
local SAVE_SPACING = 1.0 -- RequestSaveLoadout: burst 4, 1 per second
local SELECT_SPACING = 0.5 -- RequestSelectLoadout: burst 5, 2 per second
local PURCHASE_SPACING = 1.0 -- RequestPurchaseItem: burst 3, 1 per second
local OVERLAY_TIME = 4 -- seconds an unconfirmed edit is shown before the profile wins again
local CHARACTER_WAIT = 1.5 -- seconds the covered splatter waits for the spawned character
local CAMERA_SETTLE = 0.35 -- seconds of camera blend under the cover before it clears
local LEGACY_POLL = 0.25
-- (weapon showroom)
local CARD_ACTION = "Inkwave.BundleCard"
local CARD_PRIORITY = 3060 -- above the lobby's keys (3050) while the bundle card is open
local STORE_SPACING = 1.0 -- RequestStorePurchase: one request a second at most
local INTRO_TIME = 0.9 -- seconds the lobby's entrance intro (LobbyScreen:PlayIntro) plays before the card may pop
local POPUP_POLL = 0.25
local LOBBY_ENTRY = true -- the lobby's chest button that reopens the card (runtime, in the lobby clone)
local HUD_INTRO_DELAY = 0.21 -- seconds after the room's OnCovered: its slit starts opening (stream D's timeline)


local LobbyController = {
	Name = "LobbyController",
	Dependencies = {
		"UiScreens",
		"InputController",
		"CameraController",
		"CharacterVisualController",
		"UIController",
	},
	StateChanged = Signal.new() :: Signal<()>,
	-- (2026-10-10, loading screen) fields, not locals (this top level is at Luau's 200-local limit)
	Loading = nil :: any, -- the LoadingScreen module while the join's loading screen is up
	IntroOwed = false, -- the lobby showed under that screen: its entrance plays at the reveal
	ShownDepth = 0, -- (2026-10-13) the lobby stack's depth at the screen on display: a shallower one is a Back (no open wipe)
	-- (2026-10-19, LobbyHUDNew build) the gamepad default of the lobby's newer screens, by ScreenGui name: their own
	-- controllers register a function here (GamemodesController, PassController); see defaultFor
	Defaults = {} :: { [string]: () -> GuiObject? },
}

-- (2026-10-10, loading screen) the join's loading screen still covers the lobby (it hasn't started revealing it)
function LobbyController.LoadingHeld(): boolean
	local loading = LobbyController.Loading
	if loading == nil then
		return false
	end
	local ok, holding = pcall(loading.IsHolding)
	return ok and holding == true
end

-- (2026-11-23, first-time tutorial; reference/tutorial/build/CHANGES.md) TutorialController sets TutorialHold (a function:
-- true while the tutorial runs in this lobby); the join's Update List pop and bundle card wait while it answers true
function LobbyController.TutorialHeld(): boolean
	local hold = (LobbyController :: any).TutorialHold
	if type(hold) ~= "function" then
		return false
	end
	local ok, held = pcall(hold)
	return ok and held == true
end

-- (2026-10-10, loading screen) the join's loading screen is still up (revealing or not): SPAWN waits for it to go
function LobbyController.LoadingUp(): boolean
	local loading = LobbyController.Loading
	if loading == nil then
		return false
	end
	local ok, active = pcall(loading.IsActive)
	return ok and active == true
end

type Overlay = { Loadout: Loadout, Until: number }
type Binders = { [string]: (gui: ScreenGui) -> () } -- (2026-10-08) each screen's binder by name (bindScreens)

-- (2026-10-20, matchmaking build; reference/matchmaking/build/CONTRACT.md) a match server (ReplicatedStorage ServerRole
-- "Match", set by Server.Bootstrap before any remote exists) has no lobby: LobbyFlow never shows it there (same local)
local enabled = RotationConfig.Enabled == true and ReplicatedStorage:GetAttribute(Keys.MatchmakingAttributes.ServerRole) ~= "Match"
local flow = LobbyFlow.new(enabled, os.clock())
local presented: Presentation? = nil
local synced: LobbyData = ProfileAdapter.empty() -- the profile as the server sent it
local data: LobbyData = ProfileAdapter.empty() -- synced + pending local edits
local overlays: { [number]: Overlay } = {}
local pendingSaves: { [number]: { Loadout: Loadout, At: number } } = {}
local pendingSelect: { Index: number, Until: number }? = nil
local lastSaveAt = -math.huge
local lastSelectAt = -math.huge
local lastPurchaseAt = -math.huge
local purchase = ShopModel.idle()
local rotationSeen = false
local rotationDeployed = false
local legacyDeployed = false
local legacyPollAt = 0
local settingsOpen = false
local shownScreen: string? = nil
local splatter: any = nil
local started = false
local device: InputRouting.Device = "KeyboardMouse"
local padStyle: Glyphs.PadStyle = "Xbox"
local connections: { any } = {}

local lobbyBinder: LobbyScreen.Binder? = nil
-- (2026-10-13, Weapons screen) its binder, context, and the passive / seen requests waiting for the server
local weaponsUi = {
	Binder = nil :: WeaponsScreen.Binder?,
	Ctx = nil :: any,
	Passives = {} :: { [string]: { List: { string }, Until: number } }, -- unconfirmed passive edits per weapon
	PassiveSends = {} :: { [string]: { string } }, -- passive lists still to send (1 request a second)
	LastPassiveAt = -math.huge,
	Seen = {} :: { [string]: boolean }, -- keys seen here, shown as seen at once
	SeenQueue = {} :: { string }, -- keys still to send
	LastSeenAt = -math.huge,
	View = nil :: any, -- () -> WeaponsScreen.View (defined below)
	Call = nil :: any, -- (method, ...) -> () a contained call into the binder (defined below)
	Refresh = nil :: any, -- () -> () Refresh with the current view, contained
	Failed = {} :: { [string]: boolean }, -- binder methods that raised (logged once each)
	-- (2026-11-12, audit client_ui_lobby#13) skin wears and favorites: latest value wins, one request a second each
	SkinSends = {} :: { [string]: string }, -- gun -> the skin still to send
	SkinSent = {} :: { [string]: string }, -- gun -> the skin last sent (a click on it again sends nothing)
	LastSkinAt = -math.huge,
	FavoriteSends = {} :: { [string]: boolean }, -- gun -> the favorite flag still to send
	LastFavoriteAt = -math.huge,
}
local shopBinder: WeaponShopScreen.Binder? = nil
local view: LobbyView.View? = nil
-- (2026-10-08) the screens' waits (bindScreens) and the late ones. NOTE: with it this top level holds 199 of Luau's 200
-- locals ("Out of local registers"): new state belongs in a table or inside a function
local lateScreens: LateScreens.Tracker? = nil

-- (weapon showroom) the bundle card, the room, the store
local cardBinder: MonetizationPackScreen.Binder? = nil
local hudBinder: GunPreviewScreen.Binder? = nil
local showroom: Showroom.Showroom? = nil
local giftPicker: GiftPicker.Picker? = nil
local store: { Bundles: { [string]: StoreButtons.StoreEntry }, Known: boolean } = { Bundles = {}, Known = false }
local cardOpen = false
local roomOpen = false
local cardBundle: BundleCatalog.Bundle? = nil -- the bundle the card shows (leaving the room comes back to it)
local roomBundle: BundleCatalog.Bundle? = nil
local joinPending = true -- this join's card popup hasn't happened yet (client memory: every rejoin pops again; not a trip back: popupContext)
local lobbyIntroAt: number? = nil -- os.clock() of the lobby's last entrance intro
local popupPollAt = 0
local lastStoreAt = -math.huge
local giftsWaiting: { { BundleId: string, FromName: string, AsToken: boolean? } } = {}
local lobbyEntry: GuiButton? = nil
local roomToken = 0 -- bumps per room opening (a late HUD intro never plays into the next one)

local catalog: { [string]: any } = ItemCatalog.Items :: any
local weapons: { [string]: any } = WeaponConfig.Weapons :: any
local subs: { [string]: any } = SubWeaponConfig.Subs :: any

------------------------------------------------------------------------------------------------
-- Config readers (feature-detected: Chat 32 / 35 add fields)
------------------------------------------------------------------------------------------------

local function sortOrder(itemId: string): number?
	local item = catalog[itemId]
	return if type(item) == "table" and type(item.SortOrder) == "number" then item.SortOrder else nil
end

-- Coins: ItemCatalog.Items[id].Arsenal.Price (Chat 35's wave H prices), else the legacy Price.
local function itemPrice(itemId: string): number?
	local item = catalog[itemId]
	if type(item) ~= "table" then
		return nil
	end
	local arsenal = item.Arsenal
	if type(arsenal) == "table" and type(arsenal.Price) == "number" then
		return arsenal.Price
	end
	local price = item.Price
	return if type(price) == "number" then price else nil
end

-- Skin prices: ItemCatalog.Items[id].Skins[skin] (number or { Price }), else ItemCatalog.Skins[skin].Price.
local function skinPrice(itemId: string, skinId: string): number?
	local item = catalog[itemId]
	local perItem = if type(item) == "table" and type(item.Skins) == "table" then item.Skins[skinId] else nil
	if type(perItem) == "number" then
		return perItem
	elseif type(perItem) == "table" and type(perItem.Price) == "number" then
		return perItem.Price
	end
	local skins = (ItemCatalog :: any).Skins
	local shared = if type(skins) == "table" then skins[skinId] else nil
	if type(shared) == "table" and type(shared.Price) == "number" then
		return shared.Price
	elseif type(shared) == "number" then
		return shared
	end
	return nil
end

local function unlockLevel(itemId: string): number?
	local item = catalog[itemId]
	return if type(item) == "table" and type(item.UnlockLevel) == "number" then item.UnlockLevel else nil
end

local PRICING: ShopModel.Pricing = { ItemPrice = itemPrice, SkinPrice = skinPrice, UnlockLevel = unlockLevel }

-- The head multiplier: WeaponConfig.Framework.HitZones.Multipliers.Head (Chat 32), else older shapes.
local function headMultiplier(): number?
	local framework = (WeaponConfig :: any).Framework
	local candidates = {
		if type(framework) == "table" then framework.HitZones else nil,
		(PlayerConfig :: any).HitZones,
	}
	for _, zones in candidates do
		if type(zones) == "table" then
			local multipliers = zones.Multipliers
			local head = if type(multipliers) == "table" then multipliers.Head else zones.Head
			if type(head) == "number" then
				return head
			elseif type(head) == "table" and type(head.Multiplier) == "number" then
				return head.Multiplier
			end
		end
	end
	return nil
end

local STATS: WeaponStats.Configs = {
	Weapons = weapons,
	Subs = subs,
	HeadMultiplier = headMultiplier(),
	MaxInk = if type((PlayerConfig :: any).Ink) == "table" then (PlayerConfig :: any).Ink.Max else nil,
}

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function localPlayer(): Player?
	return Players.LocalPlayer
end

local function combatantRecord(): Instance?
	local player = localPlayer()
	local id = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if folder == nil or id == nil then
		return nil
	end
	return folder:FindFirstChild(tostring(id))
end

local function inkColor(): Color3
	local record = combatantRecord()
	if record ~= nil then
		local teamId = record:GetAttribute(Keys.CombatantAttributes.TeamId)
		if type(teamId) == "number" and teamId > 0 then
			local color = UiFx.TeamColor(teamId)
			if color ~= nil then
				return color
			end
		end
		local owner = record:GetAttribute(Keys.CombatantAttributes.PaintOwnerId)
		if type(owner) == "number" and owner > 0 then
			local color = UiFx.PaintOwnerColor(owner)
			if color ~= nil then
				return color
			end
		end
	end
	return Common.LobbyInk
end

local function selectedLoadout(): Loadout
	return data.Loadouts[data.Selected] or LoadoutRules.Default
end

local function rebuildData()
	local merged = table.clone(synced)
	merged.Loadouts = table.clone(synced.Loadouts)
	local now = os.clock()
	for index, overlay in overlays do
		if now <= overlay.Until then
			merged.Loadouts[index] = LoadoutRules.copy(overlay.Loadout)
		end
	end
	-- (2026-10-13, Weapons screen) unconfirmed passive edits and the keys seen here
	merged.Passives = table.clone(synced.Passives or {})
	for itemId, pending in weaponsUi.Passives do
		if now <= pending.Until then
			merged.Passives[itemId] = table.clone(pending.List)
		end
	end
	merged.Seen = table.clone(synced.Seen or {})
	for key in weaponsUi.Seen do
		merged.Seen[key] = true
	end
	local selection = pendingSelect
	if selection ~= nil and now <= selection.Until then
		merged.Selected = selection.Index
	else
		local player = localPlayer()
		local attribute = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.LoadoutIndex) else nil
		if type(attribute) == "number" and attribute >= 1 and attribute <= LoadoutRules.LoadoutCount and synced.Source ~= "v4" then
			merged.Selected = math.floor(attribute)
		end
	end
	data = merged
end

local function fire(name: string, payload: any): boolean
	local ok, problem = pcall(Net.Client.Fire, name, payload)
	if not ok then
		log:Warn("%s failed: %s", name, tostring(problem))
	end
	return ok
end

-- (weapon showroom) a shop / editor entry ("Chests", "Skins") opens the bundle card; defined below
local showroomEntry: ((what: string) -> boolean)? = nil

local function soon(button: GuiObject, what: string)
	-- (weapon showroom) the shop's NORMAL CHEST slots and the SKINS buttons open the bundle card while one is on sale
	local entry = showroomEntry
	if (what == WeaponShopScreen.SoonChests or what == "Skins") and entry ~= nil and entry(what) then
		return
	end
	Common.wobble(button)
	local text = what .. " - coming soon"
	if shownScreen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Notice(text, nil)
	end
end

------------------------------------------------------------------------------------------------
-- Presentation
------------------------------------------------------------------------------------------------

local apply: (force: boolean?) -> ()
local syncOverlays: (p: Presentation) -> () -- (weapon showroom) the card / room leave when the lobby screen goes
local onStoreNotify: (kind: string, info: any, ok: boolean, reason: string?) -> () -- (weapon showroom) defined below
local syncStore: () -> () -- (weapon showroom) the buy / gift buttons follow the store and the profile

-- (Chat 43) The map vote's seconds for the VOTE plate ("7s"), nil without a vote.
local function voteText(): string?
	local endsAt = flow.VoteEndsAt
	if endsAt == nil then
		return nil
	end
	return tostring(math.max(0, math.ceil(endsAt - Workspace:GetServerTimeNow()))) .. "s"
end

-- (Chat 43) The VOTE plate: the map vote panel comes back (UIController:ReopenVote).
local function reopenVote()
	local ok, reopened = pcall(function(): any
		return (UIController :: any):ReopenVote()
	end)
	if not (ok and reopened == true) and lobbyBinder ~= nil then
		lobbyBinder:Notice("The vote is over", "Error")
	end
end

local function dispatch(event: LobbyFlow.Event): boolean
	local changed = LobbyFlow.handle(flow, event)
	if changed then
		apply(false)
	end
	return changed
end

local function shopView(): WeaponShopScreen.View
	local p = LobbyFlow.present(flow)
	local loadout = if p.ShopMode == "Picker" then (data.Loadouts[p.EditIndex] or LoadoutRules.Default) else selectedLoadout()
	return {
		Mode = p.ShopMode,
		Slot = if p.ShopMode == "Picker" then p.PickSlot else nil,
		Data = data,
		Loadout = loadout,
		Purchase = purchase,
	}
end

-- (2026-10-13) what the Weapons screen shows: the profile (with unconfirmed edits), the selected loadout, the purchase
weaponsUi.View = function(): WeaponsScreen.View
	return { Data = data, Loadout = selectedLoadout(), Purchase = purchase }
end

-- (2026-10-13, review) every call into the Weapons binder is contained: the frame is temporary and will be replaced, and
-- a broken frame must never stop the lobby (SPAWN, menus, input). Each failing method is logged once.
-- (2026-11-23, first-time tutorial; reference/tutorial/build/CHANGES.md) TutorialController reads the Loadout's binder
-- (Inspect: rows, open slot, action button) to point at the Assault Rifle / Pistol / Grenade; nil while it isn't bound
function LobbyController.TutorialWeapons(): any
	return weaponsUi.Binder
end

weaponsUi.Call = function(method: string, ...: any)
	local binder = weaponsUi.Binder :: any
	if binder == nil then
		return
	end
	local ok, problem = pcall(binder[method], binder, ...)
	if not ok and not weaponsUi.Failed[method] then
		weaponsUi.Failed[method] = true
		log:Warn("WeaponsScreen:%s failed: %s", method, tostring(problem))
	end
end
weaponsUi.Refresh = function()
	weaponsUi.Call("Refresh", weaponsUi.View())
end

local function refreshScreens()
	local p = presented
	if lobbyBinder ~= nil then
		lobbyBinder:SetCurrency(data.Coins, (data :: any).Gems) -- (Group 367) counts up while the lobby shows; (2026-11-04, Shop build) gems from the profile (nil = 0)
		if (lobbyBinder :: any).SetOwned ~= nil then
			(lobbyBinder :: any):SetOwned(data.Owned) -- (Lobby HUD, 2026-10-12) the Loadout badge: new items
		end
	end
	if weaponsUi.Binder ~= nil then
		weaponsUi.Refresh()
		weaponsUi.Call("SetCurrency", data.Coins, (data :: any).Gems) -- (2026-11-08) the profile's gems
	end
	if lobbyBinder ~= nil and (lobbyBinder :: any).SetAlert ~= nil and weaponsUi.Ctx ~= nil then
		-- (2026-10-13) the Weapons button's red "!": an affordable gun, a new skin or passive
		local WeaponsModel = require(script.WeaponsModel) :: any
		local alert = false
		for _, name in WeaponsModel.Categories do
			alert = alert or WeaponsModel.alert(name, data, weaponsUi.Ctx)
		end
		(lobbyBinder :: any):SetAlert("Loadout", alert)
	end
	local _ = p
	if shopBinder ~= nil and shownScreen == Keys.UiScreens.WeaponShopScreen then
		shopBinder:Refresh(shopView())
	end
	if hudBinder ~= nil and roomOpen then
		hudBinder:SetKills(data.WeaponKills) -- (weapon showroom) the kills chip
	end
	if cardBinder ~= nil or hudBinder ~= nil then
		syncStore() -- (weapon showroom) owned bundles read OWNED even before the store's catalog
	end
	if view ~= nil and view:IsActive() and not roomOpen then
		local loadout = selectedLoadout()
		local player = localPlayer()
		view:SetLook({
			UserId = if player ~= nil then player.UserId else nil,
			CombatantId = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.CombatantId) :: number? else nil,
			WeaponId = loadout.Primary,
			SkinId = LoadoutRules.skinIn(loadout, "Primary"),
			Color = Common.LobbyInk,
		})
	end
end

local function defaultFor(screen: string): GuiObject?
	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		return lobbyBinder:GetDefault()
	elseif screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		return (weaponsUi.Binder :: WeaponsScreen.Binder):GetDefault()
	elseif screen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		return shopBinder:GetDefault()
	end
	-- (2026-10-19, LobbyHUDNew build) the Gamemodes / Pass screens name their own (LobbyController.Defaults)
	local custom = LobbyController.Defaults[screen]
	if custom ~= nil then
		local ok, result = pcall(custom)
		if ok and typeof(result) == "Instance" and result:IsA("GuiObject") then
			return result
		end
	end
	return nil
end

-- (2026-10-13) the Weapons screen shows its own big spinnable gun: no avatar to show or turn there
local function ownsPreview(screen: string?): boolean
	return screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil
end

local function showScreen(screen: string?)
	if screen == shownScreen then
		return
	end
	local previous = shownScreen
	shownScreen = screen
	-- (2026-10-13, user request) opening a menu plays SPAWN's splat wipe (UiScreens, ScreenPolicy OpenWipe); going back to
	-- a screen (a shallower stack) doesn't
	local depth = if screen ~= nil then #flow.Stack else 0
	local back = depth < LobbyController.ShownDepth
	LobbyController.ShownDepth = depth
	-- the editor and the shop show their own big weapon: the avatar steps out of the shot meanwhile; so does
	-- the loadout screen when its design has a render of its own (Group 357). (2026-10-13) Under the open wipe's
	-- cover (UiScreens' OnPresent), not before its ink has landed.
	local avatar = screen ~= Keys.UiScreens.WeaponShopScreen and not ownsPreview(screen)
	local function placeAvatar()
		if view ~= nil and shownScreen == screen then
			view:SetAvatarVisible(avatar)
		end
	end
	if screen == nil then
		placeAvatar()
		if previous ~= nil then
			UiScreens:Hide(previous)
		end
		return
	end
	-- fill the screen before it shows
	local p = presented or LobbyFlow.present(flow)
	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:SetCurrency(data.Coins, (data :: any).Gems) -- (2026-11-04, Shop build) the profile's gems
	elseif screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		purchase = ShopModel.idle()
		weaponsUi.Refresh()
		weaponsUi.Call("SetCurrency", data.Coins, (data :: any).Gems)
	elseif screen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		purchase = ShopModel.idle()
		shopBinder:Open(shopView())
	end
	local default = defaultFor(screen)
	UiScreens:SetDefaultSelection(screen, default)
	local wasShown = UiScreens:IsShown(screen)
	local showing = UiScreens:Show(screen, {
		Select = if device == "Gamepad" then default else nil,
		-- (2026-11-11, Update List D14 / M14) OpenScreen(screen, { Wipe = false }): this open plays no wipe (the join's pop)
		Wipe = if back or LobbyController.NoWipeOpen == screen then false else nil,
		OnPresent = placeAvatar,
		-- (2026-10-13) the Weapons screen's entrance lands as the open wipe's hole opens
		OnReveal = if screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil and not back
			then function()
				if shownScreen == screen then
					weaponsUi.Call("PlayIntro")
				end
			end
			-- (2026-11-04, Shop build; reference/shop/build/CONTRACT.md §4.2) the Final Shop's M1 open lands as the open wipe's
			-- hole opens (at once without a wipe); the Group 364 binder has no PlayIntro
			elseif screen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil and (shopBinder :: any).PlayIntro ~= nil
			then function()
				local shop = shopBinder :: any
				if shownScreen == screen and shop ~= nil then
					local ok, problem = pcall(shop.PlayIntro, shop)
					if not ok then
						log:Warn("ShopFinal:PlayIntro failed: %s", tostring(problem))
					end
				end
			end
			else nil,
	})
	if not showing or wasShown then
		placeAvatar() -- not shown by this call: the avatar follows at once, as before
	end
	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		if LobbyController.LoadingHeld() then
			LobbyController.IntroOwed = true -- (loading screen) the entrance plays at its reveal, not unseen under it
		else
			lobbyBinder:PlayIntro()
			lobbyIntroAt = os.clock() -- (weapon showroom) the bundle card may pop once it has played
		end
	end
end

local function lobbyLook(): LobbyView.Look
	local loadout = selectedLoadout()
	local player = localPlayer()
	local combatant = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	return {
		UserId = if player ~= nil then player.UserId else nil,
		CombatantId = if type(combatant) == "number" then combatant else nil,
		WeaponId = loadout.Primary,
		SkinId = LoadoutRules.skinIn(loadout, "Primary"),
		Color = Common.LobbyInk,
	}
end

-- Cut the camera behind the spawned character (under the splatter) before it follows again.
local function cutToCharacter()
	local player = localPlayer()
	local character = if player ~= nil then player.Character else nil
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	local camera = Workspace.CurrentCamera
	if root ~= nil and root:IsA("BasePart") and camera ~= nil then
		local position = root.Position - root.CFrame.LookVector * 12 + Vector3.new(0, 5, 0)
		camera.CFrame = CFrame.lookAt(position, root.Position + Vector3.new(0, 2, 0))
	end
end

local function waitForCharacter(timeout: number)
	local deadline = os.clock() + timeout
	while os.clock() < deadline do
		local player = localPlayer()
		local character = if player ~= nil then player.Character else nil
		if character ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil then
			return
		end
		task.wait(0.05)
	end
end

local function startSplatter()
	if splatter ~= nil then
		-- (2026-11-12, audit client_ui_lobby#40) a splatter whose Done never came (a wipe that could not finish) is
		-- dropped after the flow's EnterTimeout: every later spawn used to skip its wipe and wait out the timeout
		if os.clock() - ((LobbyController :: any).SplatterAt or -math.huge) <= LobbyFlow.EnterTimeout then
			return
		end
		local stale = splatter
		splatter = nil
		pcall(function()
			stale:Cancel()
		end)
	end
	if lobbyBinder ~= nil then
		lobbyBinder:PlayExit()
	end
	local ok, handle = pcall(function(): any
		-- (2026-10-10, user request) the respawn's splat wipe (Client/UI/SplatWipe: the player's ink lands, a
		-- splat-shaped hole blasts open) when the transition screen has Screen.SplatWipe; without it, the ink
		-- splatter as before. Required here: the top level is at Luau's local limit. reference/spawn_in
		local SplatWipe = require(script.Parent.Parent.UI.SplatWipe) :: any
		local screen = UiScreens:Get(Keys.UiScreens.InkSplatterScreen)
		if SplatWipe.Supports(screen) then
			-- (2026-11-06, user: speed up spawning into a match) SplatWipe.spawnSpeed(): reference/wipe_speed
			return SplatWipe.Play({ Color = inkColor(), Screen = screen, Speed = SplatWipe.spawnSpeed() })
		end
		return UiScreens:PlaySplatter({ Color = inkColor(), WaitForRelease = true, Hold = 0.2 })
	end)
	if not ok or handle == nil then
		log:Warn("splatter failed: %s", tostring(handle))
		dispatch({ Kind = "Covered" })
		dispatch({ Kind = "Entered" })
		return
	end
	splatter = handle
	;(LobbyController :: any).SplatterAt = os.clock() -- (audit client_ui_lobby#40) a module field, not a local
	handle.Covered:Connect(function()
		cutToCharacter()
		dispatch({ Kind = "Covered" })
		task.spawn(function()
			waitForCharacter(CHARACTER_WAIT)
			cutToCharacter()
			task.wait(CAMERA_SETTLE)
			handle:Release()
		end)
	end)
	handle.Done:Connect(function()
		if splatter == handle then
			splatter = nil
		end
		dispatch({ Kind = "Entered" })
	end)
end

apply = function(force: boolean?)
	if not started then
		return
	end
	local p = LobbyFlow.present(flow)
	local previous = presented
	if not force and LobbyFlow.same(previous, p) then
		return
	end
	presented = p
	-- (weapon showroom) the bundle card and the room leave when their lobby screen goes (results, a vote, a deploy)
	syncOverlays(p)
	-- the lobby shot (the room suspends it while open)
	local lobbyView = view
	if lobbyView ~= nil and not roomOpen then
		if p.Lobby and not lobbyView:IsActive() then
			lobbyView:Start(lobbyLook())
		elseif not p.Lobby and lobbyView:IsActive() then
			lobbyView:Stop()
		end
	end
	-- input context and HUD (the settings panel keeps Menu while it is open)
	if p.Context ~= nil then
		local wanted = if settingsOpen then "Menu" else p.Context
		pcall(function()
			if InputController:GetContext() ~= wanted then
				InputController:SetContext(wanted :: any)
			end
		end)
	end
	if p.HudVisible ~= nil and (previous == nil or previous.HudVisible ~= p.HudVisible or force) then
		pcall(function()
			UIController:SetHudVisible(p.HudVisible :: boolean)
		end)
	end
	-- screens
	showScreen(p.Screen)
	-- (Chat 38) turning the avatar: on the lobby and loadout screens (the avatar shows there; not on a loadout
	-- screen with its own render, Group 357), not under the settings panel, not while deploying; LB / RB do
	-- nothing else on those two screens
	if lobbyView ~= nil then
		local shown = shownScreen
		local onAvatar = shown == Keys.UiScreens.LobbyScreen
		lobbyView:SetTurnEnabled(p.Lobby and onAvatar and not settingsOpen and flow.Deploy == "Idle" and not cardOpen and not roomOpen, onAvatar)
	end
	if lobbyBinder ~= nil and shownScreen == Keys.UiScreens.LobbyScreen and flow.Deploy == "Idle" then
		lobbyBinder:EnsureRest() -- (Chat 38) never left slid out after a deploy that was taken back
	end
	if lobbyBinder ~= nil then
		lobbyBinder:SetSpawn(p.Spawn, p.SpawnEnabled, InputRouting.spawnPrompt(device, padStyle))
		-- (Chat 43) the VOTE plate while a map vote runs under the lobby (its panel closed): it reopens it;
		-- gamepad selection comes back to it when the panel closes again
		lobbyBinder:SetVote(p.Vote, voteText())
		if previous == nil or previous.Vote ~= p.Vote then
			UiScreens:SetDefaultSelection(Keys.UiScreens.LobbyScreen, lobbyBinder:GetDefault())
		end
		if p.Notice ~= (if previous ~= nil then previous.Notice else nil) then
			lobbyBinder:Notice(p.Notice, "Error")
		end
	end
	if p.Splatter then
		startSplatter()
	end
	if previous == nil or previous.EditIndex ~= p.EditIndex or previous.ShopMode ~= p.ShopMode or previous.PickSlot ~= p.PickSlot then
		refreshScreens()
	end
	LobbyController.StateChanged:Fire()
end

------------------------------------------------------------------------------------------------
-- Requests
------------------------------------------------------------------------------------------------

local function deploy()
	if LobbyController.LoadingUp() then
		return -- (loading screen) no deploying blind under the join's loading screen
	end
	-- (2026-10-13, Equip frame; reference/equip_frame/PLAN.md §3.2) SPAWN / F / gamepad X open the Equip frame first:
	-- its SPAWN (or F again) deploys with its picks. The state is a field (this top level is at Luau's 200-local
	-- limit). Without the frame (EquipController missing, Enabled / Join = false, not bound yet) SPAWN deploys at once.
	local equipLink: any = LobbyController
	if equipLink.EquipPassed ~= true then
		local okHook, handled = pcall(function(): boolean
			if script.Parent:FindFirstChild("EquipController") == nil then
				return false
			end
			local equip: any = require(script.Parent.EquipController) :: any
			if equip:IsOpen() then
				equip:Confirm() -- F / the lobby's SPAWN while the frame is open: deploy with its picks
				return true
			end
			if flow.Deploy ~= "Idle" or not LobbyFlow.canSpawn(flow) then
				return false
			end
			return equip:OpenJoin({
				Spawn = function()
					-- the frame's loadout (a QUICK LOADOUT changes it; data.Selected follows the server a round trip later)
					local okState, state = pcall(function(): any
						return equip:Inspect()
					end)
					local model = if okState and type(state) == "table" then state.Model else nil
					equipLink.EquipIndex = if type(model) == "table" and type(model.Selected) == "number" then model.Selected else nil
					equipLink.EquipPassed = true
					local okDeploy, problem = pcall(deploy)
					equipLink.EquipPassed = false
					equipLink.EquipIndex = nil
					if not okDeploy then
						log:Warn("deploy after the Equip frame failed: %s", tostring(problem))
					end
				end,
			}) == true
		end)
		if not okHook then
			log:Warn("Equip frame hook: %s", tostring(handled))
		elseif handled then
			return
		end
	end
	if not LobbyFlow.handle(flow, { Kind = "DeployPressed" }) then
		return
	end
	local deployIndex = if type(equipLink.EquipIndex) == "number" then equipLink.EquipIndex else data.Selected -- (2026-10-13, Equip frame)
	if not fire("RequestDeploy", { LoadoutIndex = deployIndex }) then
		LobbyFlow.handle(flow, { Kind = "DeployRefused", Reason = "SendFailed" })
	end
	apply(false)
end

-- InventoryService ignores requests sent before the profile has loaded (no answer): wait for the first view.
local function profileReady(): boolean
	if synced.Source ~= "None" then
		return true
	end
	UiFx.PlaySound(UiFx.Sounds.Error)
	local text = "Your profile is still loading"
	if shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Notice(text, "Error")
	elseif shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Notice(text, "Error")
	elseif lobbyBinder ~= nil then
		lobbyBinder:Notice(text, "Error")
	end
	return false
end

local function selectLoadout(index: number)
	if not profileReady() then
		return
	end
	if index == data.Selected then
		UiFx.PlaySound(UiFx.Sounds.Click)
		return
	end
	local now = os.clock()
	pendingSelect = { Index = index, Until = now + OVERLAY_TIME }
	rebuildData()
	refreshScreens()
	if now - lastSelectAt >= SELECT_SPACING then
		lastSelectAt = now
		fire("RequestSelectLoadout", { Index = index })
	else
		-- (2026-11-12, audit client_ui_lobby#39) only the latest click's timer sends (each click inside the spacing used
		-- to schedule its own, so A, B, A sent A twice)
		local mine = pendingSelect
		task.delay(SELECT_SPACING - (now - lastSelectAt), function()
			local selection = pendingSelect
			if selection ~= nil and selection == mine and selection.Index == index then
				lastSelectAt = os.clock()
				fire("RequestSelectLoadout", { Index = index })
			end
		end)
	end
end

-- A local edit of loadout `index`: shown at once, saved after SAVE_DELAY (coalesced).
local function editLoadout(index: number, loadout: Loadout)
	if not profileReady() then
		return
	end
	local now = os.clock()
	overlays[index] = { Loadout = LoadoutRules.copy(loadout), Until = now + OVERLAY_TIME + SAVE_DELAY + SAVE_SPACING }
	pendingSaves[index] = { Loadout = LoadoutRules.copy(loadout), At = now + SAVE_DELAY }
	rebuildData()
	refreshScreens()
end

local function flushSaves(now: number)
	if now - lastSaveAt < SAVE_SPACING then
		return
	end
	for index, pending in pendingSaves do
		if now >= pending.At then
			pendingSaves[index] = nil
			lastSaveAt = now
			local overlay = overlays[index]
			if overlay ~= nil then
				overlay.Until = now + OVERLAY_TIME
			end
			fire("RequestSaveLoadout", LoadoutRules.payload(index, pending.Loadout))
			return
		end
	end
end

local function equip(itemId: string, skinId: string)
	local p = LobbyFlow.present(flow)
	local index = if p.ShopMode == "Picker" then p.EditIndex else data.Selected
	local slot = if p.ShopMode == "Picker" and p.PickSlot ~= nil then p.PickSlot else LoadoutRules.slotOf(itemId, weapons)
	if slot == nil then
		return
	end
	local base = data.Loadouts[index] or LoadoutRules.Default
	editLoadout(index, LoadoutRules.withItem(base, slot, itemId, skinId))
	if p.ShopMode == "Picker" then
		dispatch({ Kind = "Back" }) -- back to the editor with the pick
	elseif shopBinder ~= nil then
		shopBinder:Notice("Equipped in loadout " .. tostring(index), "Good")
	end
end

local function buy(entry: ShopModel.BuyRef) -- (2026-11-13, audit Modular client_ui_lobby#37) the item and skin only
	if not profileReady() then
		return
	end
	local now = os.clock()
	local nextState, send = ShopModel.press(purchase, entry, now)
	purchase = nextState
	if send then
		if now - lastPurchaseAt < PURCHASE_SPACING then
			purchase = ShopModel.idle()
			if shopBinder ~= nil then
				shopBinder:Notice("Please wait a moment", "Error")
			end
			if weaponsUi.Binder ~= nil then
				(weaponsUi.Binder :: WeaponsScreen.Binder):Notice("Please wait a moment", "Error")
			end
		else
			lastPurchaseAt = now
			local payload: { [string]: any } = { ItemId = entry.ItemId }
			if entry.SkinId ~= LoadoutRules.DefaultSkin then
				payload.SkinId = entry.SkinId
			end
			if not fire("RequestPurchaseItem", payload) then
				purchase = ShopModel.refuse(purchase)
			end
		end
	end
	if shopBinder ~= nil then
		shopBinder:Refresh(shopView())
	end
	if weaponsUi.Binder ~= nil and shownScreen == Keys.UiScreens.WeaponsScreen then
		weaponsUi.Refresh()
	end
end

local function openSettings(toggle: boolean)
	local ok, open = pcall(function(): boolean
		return UIController:IsMenuOpen()
	end)
	if ok and open then
		if toggle then
			pcall(function()
				UIController:CloseMenu()
			end)
		end
		return
	end
	pcall(function()
		UIController:OpenMenu("Settings")
	end)
end

------------------------------------------------------------------------------------------------
-- Profile, rotation, legacy match fallback
------------------------------------------------------------------------------------------------

local function onProfile(payload: any)
	synced = ProfileAdapter.fromView(payload, { Weapons = weapons, Catalog = catalog })
	-- confirmed edits leave the overlay
	for index, overlay in overlays do
		local server = synced.Loadouts[index]
		if server ~= nil and LoadoutRules.equal(server, overlay.Loadout) and pendingSaves[index] == nil then
			overlays[index] = nil
		end
	end
	local selection = pendingSelect
	if selection ~= nil and synced.Source == "v4" and synced.Selected == selection.Index then
		pendingSelect = nil
	end
	-- (2026-10-13, Weapons screen) confirmed passive edits and seen keys leave their overlays
	for itemId, pending in weaponsUi.Passives do
		local server = (synced.Passives or {})[itemId] or {}
		if weaponsUi.PassiveSends[itemId] == nil and table.concat(server, ",") == table.concat(pending.List, ",") then
			weaponsUi.Passives[itemId] = nil
		end
	end
	for key in weaponsUi.Seen do
		if (synced.Seen or {})[key] then
			weaponsUi.Seen[key] = nil
		end
	end
	rebuildData()
	local outcome: ShopModel.Outcome? = nil
	purchase, outcome = ShopModel.resolve(purchase, data, os.clock())
	if outcome == "Done" and shopBinder ~= nil then
		UiFx.PlaySound(UiFx.Sounds.Confirm)
		shopBinder:Notice("Purchased!", "Good")
	end
	refreshScreens()
end

local function computeDeployed(): boolean
	local player = localPlayer()
	-- (2026-10-21, DeathScreenFinal D10; reference/deathscreen_final/build/hud/CHANGES.md) the death screen's LOBBY: while
	-- MatchHud's leave cover is still covering (LocalPlayer attribute LeaveCover = the os.clock() time the hold lapses),
	-- the round stays on screen; the lobby swaps in under the cover (LeaveCover's change dispatches again, see Start)
	local hold = if player ~= nil then player:GetAttribute("LeaveCover") else nil
	if type(hold) == "number" and os.clock() < hold then
		return true
	end
	local attribute = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.Deployed) else nil
	if type(attribute) == "boolean" then
		return attribute
	end
	if rotationSeen then
		return rotationDeployed
	end
	return legacyDeployed
end

-- Without a RotationService (no rotation state, no Deployed attribute): a participant of a running
-- legacy match counts as deployed, so the old match flow stays playable.
local function pollLegacy()
	if rotationSeen then
		return
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	local record = combatantRecord()
	local team = if record ~= nil then record:GetAttribute(Keys.CombatantAttributes.TeamId) else nil
	local participant = MatchPhases.IsInMatch(if type(phase) == "string" then phase else nil)
		and type(team) == "number"
		and team > 0
	if participant ~= legacyDeployed then
		legacyDeployed = participant
		dispatch({ Kind = "Deployed", Value = computeDeployed() })
	end
end

local function onRotation(payload: any)
	if type(payload) ~= "table" then
		return
	end
	rotationSeen = true
	rotationDeployed = payload.Deployed == true
	-- (Chat 43) the map vote for the VOTE plate; a player who closed the panel hears the outcome here
	local vote: any = if type(payload.Vote) == "table" then payload.Vote else nil
	local open = payload.Phase == "Voting" and vote ~= nil and vote.WinnerMapId == nil and vote.WinnerOptionId == nil
	local wasOpen = flow.VoteOpen
	dispatch({ Kind = "Vote", Value = { Open = open, EndsAt = if vote ~= nil then vote.EndsAt else nil } })
	if wasOpen and not open and vote ~= nil and (type(vote.WinnerMapId) == "string" or type(vote.WinnerOptionId) == "string") and shownScreen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		-- (2026-10-22, map voting B10) "Next: TDM · Tidewater Plaza": the winner's mode short name (ModeCatalog) and map; a
		-- vote without modes keeps "Next map: <Map>" (LobbyFlow.nextNotice)
		local text = LobbyFlow.nextNotice(vote, function(modeId: string): string?
			local ok, entry = pcall(function(): any
				return (require(ReplicatedStorage.Shared.Modes.ModeCatalog) :: any).Get(modeId)
			end)
			return if ok and type(entry) == "table" and type(entry.ShortName) == "string" then entry.ShortName else nil
		end)
		if text ~= nil then
			lobbyBinder:Notice(text, "Good")
		end
	end
	dispatch({ Kind = "Phase", Value = if type(payload.Phase) == "string" then payload.Phase else nil })
	dispatch({ Kind = "Deployed", Value = computeDeployed() })
end

local PURCHASE_REASONS: { [string]: string } = {
	InsufficientFunds = "Not enough coins",
	AlreadyOwned = "You already own it",
	NotForSale = "Not for sale",
	Busy = "Please wait a moment",
	PriceChanged = "The price changed - try again",
	NotLoaded = "Your profile is still loading",
}

local function loadoutNotice(text: string)
	if shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Notice(text, "Error")
	elseif lobbyBinder ~= nil then
		lobbyBinder:Notice(text, "Error")
	end
end

-- Notify answers: RotationService { Kind = "Deploy", Data = { Ok, Reason? } } (Chat 31); InventoryService
-- { Kind = "LoadoutResult", Data = { Action = "Save" | "Select", Index, Ok, Reason? } } and { Kind =
-- "PurchaseResult", Data = { ItemId, SkinId?, Ok, Reason?, ... } } (Chat 35); PlayerDataSync follows a success.
-- (2026-10-30, Lobby Minimal W3) { Kind = "WearSkinResult", Data = { ItemId, SkinId, Ok, Reason? } }.
local function onNotify(payload: any)
	if type(payload) ~= "table" or type(payload.Kind) ~= "string" then
		return
	end
	local kind = payload.Kind :: string
	local info = if type(payload.Data) == "table" then payload.Data else {}
	local ok = info.Ok == true
	local reason = if type(info.Reason) == "string" then info.Reason elseif type(payload.Text) == "string" then payload.Text else nil
	if kind == "Deploy" then
		if not ok then
			dispatch({ Kind = "DeployRefused", Reason = reason })
		end
	elseif kind == "PurchaseResult" then
		if ok then
			purchase = ShopModel.idle()
			UiFx.PlaySound(UiFx.Sounds.Confirm)
			if shopBinder ~= nil then
				shopBinder:Notice("Purchased!", "Good")
			end
			if weaponsUi.Binder ~= nil and shownScreen == Keys.UiScreens.WeaponsScreen then
				local name = Common.itemName(if type(info.ItemId) == "string" then info.ItemId else nil, catalog);
				(weaponsUi.Binder :: WeaponsScreen.Binder):Notice(name .. " unlocked! Get 10 kills with it for its first passive", "Good")
			end
		else
			purchase = ShopModel.refuse(purchase)
			if shopBinder ~= nil then
				shopBinder:Notice((if reason ~= nil then PURCHASE_REASONS[reason] else nil) or "Purchase failed", "Error")
			end
			if weaponsUi.Binder ~= nil then
				(weaponsUi.Binder :: WeaponsScreen.Binder):Notice((if reason ~= nil then PURCHASE_REASONS[reason] else nil) or "Purchase failed", "Error")
			end
		end
		if weaponsUi.Binder ~= nil and shownScreen == Keys.UiScreens.WeaponsScreen then
			weaponsUi.Refresh()
		end
		if shopBinder ~= nil and shownScreen == Keys.UiScreens.WeaponShopScreen then
			shopBinder:Refresh(shopView())
		end
	elseif kind == "PassiveResult" then
		-- (2026-10-13, Weapons screen) a refused passive edit: the profile's list wins again
		if not ok then
			local itemId = if type(info.ItemId) == "string" then info.ItemId else nil
			if itemId ~= nil then
				weaponsUi.Passives[itemId] = nil
				weaponsUi.PassiveSends[itemId] = nil
			else
				table.clear(weaponsUi.Passives)
				table.clear(weaponsUi.PassiveSends)
			end
			rebuildData()
			refreshScreens()
			loadoutNotice("Passive not saved" .. (if reason ~= nil then " (" .. reason .. ")" else ""))
		end
	elseif kind == "WearSkinResult" then
		-- (2026-10-30, Lobby Minimal W3) a refused wear: the server re-syncs the profile's skin; the frame says why
		if not ok then
			if type(info.ItemId) == "string" then
				weaponsUi.SkinSent[info.ItemId] = nil -- (audit client_ui_lobby#13) that skin may be picked again
			end
			local text = ({
				SkinNotOwned = "You don't own that skin",
				NotOwned = "Buy the gun first",
				UpdateFailed = "Skin not saved - try again",
			} :: { [string]: string })[reason or ""]
			loadoutNotice(text or "Skin not saved")
		end
	elseif kind == "StoreCatalog" or kind == "StoreResult" or kind == "GiftReceived" then
		onStoreNotify(kind, info, ok, reason) -- (weapon showroom)
	elseif kind == "LoadoutResult" then
		if not ok then
			local index = if type(info.Index) == "number" then info.Index else nil
			if info.Action == "Select" then
				pendingSelect = nil
			elseif index ~= nil then
				overlays[index] = nil
				pendingSaves[index] = nil
			else
				table.clear(overlays)
			end
			rebuildData()
			refreshScreens()
			loadoutNotice("Loadout not saved" .. (if reason ~= nil then " (" .. reason .. ")" else ""))
		end
	end
end

------------------------------------------------------------------------------------------------
-- Weapon showroom (2026-10-08): the bundle card, the room, the store, gifts
------------------------------------------------------------------------------------------------

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- The store's request exists once StoreService (stream B) is in the place: until then the buttons read SOON.
local function storeReady(): boolean
	return (Remotes :: any).RequestStorePurchase ~= nil
end

-- Owned: the store says so, else the profile owns every skin of the bundle.
local function bundleOwned(bundle: BundleCatalog.Bundle): boolean
	local entry = store.Bundles[bundle.Id]
	if entry ~= nil and entry.Owned ~= nil then
		return entry.Owned == true
	end
	if synced.Source == "None" or #bundle.Items == 0 then
		return false
	end
	for _, item in bundle.Items do
		if not ProfileAdapter.owns(data, item.ItemId, item.SkinId) then
			return false
		end
	end
	return true
end

-- On sale: the store says so, else the bundle's window holds the server's time.
local function bundleOnSale(bundle: BundleCatalog.Bundle): boolean
	local entry = store.Bundles[bundle.Id]
	if entry ~= nil and entry.OnSale ~= nil then
		return entry.OnSale == true
	end
	return BundleCatalog.isOnSale(bundle, serverNow())
end

local function pickBundle(includeOwned: boolean): BundleCatalog.Bundle?
	return MonetizationPackScreen.pickBundle(BundleCatalog.Order, BundleCatalog.Bundles, bundleOnSale, bundleOwned, includeOwned)
end

-- The store's entry for a bundle, or what the client knows without one (ownership from the profile).
local function storeEntry(bundle: BundleCatalog.Bundle?): StoreButtons.StoreEntry?
	if bundle == nil then
		return nil
	end
	local entry = store.Bundles[bundle.Id]
	if entry ~= nil then
		return entry
	end
	if bundleOwned(bundle) then
		return { Owned = true }
	end
	return nil
end

local function refreshLobbyEntry()
	-- (Lobby HUD, 2026-10-12) the Shop badge: bundles on sale that are new and not owned yet
	local lobby = lobbyBinder :: any
	if lobby ~= nil and lobby.SetBadge ~= nil then
		local fresh = 0
		for _, key in BundleCatalog.Order do
			local bundle = BundleCatalog.get(key)
			if bundle ~= nil and bundleOnSale(bundle) and BundleCatalog.isNew(bundle, serverNow()) and not bundleOwned(bundle) then
				fresh += 1
			end
		end
		-- (2026-10-29, Lobby Minimal D9) no badge on a Shop that is coming soon. (2026-11-04, Shop build D18) the Final Shop's
		-- badge is ShopController's count of deals new since the last visit (LobbyController.WireShopBadge)
		if LobbyController.shopFinal() then
			fresh = tonumber((LobbyController :: any).ShopBadge) or 0
		elseif LobbyController.minimalSoon() then
			fresh = 0
		end
		lobby:SetBadge("Shop", fresh)
	end
	local entry = lobbyEntry
	if entry == nil then
		return
	end
	local bundle = pickBundle(true)
	entry.Visible = bundle ~= nil
	local render = entry:FindFirstChild("Render")
	if bundle ~= nil and render ~= nil and render:IsA("ImageLabel") and bundle.CardImage ~= "" then
		render.Image = bundle.CardImage
	end
	local tag = entry:FindFirstChild("Tag")
	if tag ~= nil and tag:IsA("TextLabel") then
		tag.Visible = bundle ~= nil and BundleCatalog.isNew(bundle, serverNow()) and not bundleOwned(bundle)
	end
end

syncStore = function()
	local ready = storeReady()
	if cardBinder ~= nil then
		cardBinder.Buttons:Sync(storeEntry(cardBundle), ready)
	end
	if hudBinder ~= nil then
		hudBinder.Buttons:Sync(storeEntry(roomBundle or cardBundle), ready)
	end
	refreshLobbyEntry()
end

-- The notice line of what the player looks at: the room's HUD, the card, else the lobby's screens.
local function overlayNotice(text: string, kind: string?)
	if roomOpen and hudBinder ~= nil then
		hudBinder:Notice(text, kind)
	elseif cardOpen and cardBinder ~= nil then
		cardBinder:Notice(text, kind)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Notice(text, kind)
	elseif shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Notice(text, kind)
	elseif lobbyBinder ~= nil then
		lobbyBinder:Notice(text, kind)
	end
end

-- RequestStorePurchase { Kind, BundleId, RecipientUserId? }: false when it was not sent (no store yet, too soon).
local function requestStore(kind: string, bundle: BundleCatalog.Bundle?, recipient: number?): boolean
	if bundle == nil then
		return false
	end
	if not storeReady() then
		UiFx.PlaySound(UiFx.Sounds.Error)
		overlayNotice(if kind == "Gift" then "Gifting opens soon" else "The store opens soon", "Error")
		return false
	end
	local now = os.clock()
	if now - lastStoreAt < STORE_SPACING then
		overlayNotice("Please wait a moment", "Error")
		return false
	end
	lastStoreAt = now
	local payload: { [string]: any } = { Kind = kind, BundleId = bundle.Id }
	if recipient ~= nil then
		payload.RecipientUserId = recipient
	end
	return fire("RequestStorePurchase", payload)
end

local closeCard: (animate: boolean, quiet: boolean?) -> ()

-- Escape / Backspace / gamepad B while the card is open: its gift picker first, then the card.
local function onCardKey(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() ~= nil then
		return Enum.ContextActionResult.Pass
	end
	local picker = giftPicker
	if picker ~= nil and picker:IsOpen() then
		picker:Close()
		return Enum.ContextActionResult.Sink
	end
	if cardOpen and not roomOpen then
		UiFx.PlaySound(UiFx.Sounds.Back)
		closeCard(true)
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

-- (2026-10-13) wipe: the player opened it (a button): SPAWN's splat wipe plays (not the join's popup or back from the room)
local function openCard(bundle: BundleCatalog.Bundle?, wipe: boolean?): boolean
	local binder = cardBinder
	if binder == nil or bundle == nil then
		return false
	end
	cardBundle = bundle
	binder:SetBundle(bundle, serverNow())
	syncStore()
	if cardOpen then
		return true
	end
	cardOpen = true
	local default = binder:GetDefault()
	UiScreens:SetDefaultSelection(Keys.UiScreens.MonetizationPackScreen, default)
	UiScreens:Show(Keys.UiScreens.MonetizationPackScreen, {
		Select = if device == "Gamepad" then default else nil,
		Wipe = wipe == true,
		OnReveal = function()
			binder:PlayOpen() -- (2026-10-13) at once, or as the open wipe's hole opens on the card
		end,
	})
	local bound = pcall(function()
		ContextActionService:BindActionAtPriority(CARD_ACTION, onCardKey, false, CARD_PRIORITY, Enum.KeyCode.Escape, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
	end)
	if not bound then
		pcall(function()
			ContextActionService:BindActionAtPriority(CARD_ACTION, onCardKey, false, CARD_PRIORITY, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
		end)
	end
	-- the room may start loading the skins' textures now (PLAN §3: no pop-in when the TV opens)
	local room: any = showroom
	if room ~= nil and type(room.Preload) == "function" then
		task.spawn(function()
			pcall(room.Preload, room, { BundleId = bundle.Id, Items = bundle.Items })
		end)
	end
	apply(true)
	return true
end

closeCard = function(animate: boolean, quiet: boolean?)
	if not cardOpen then
		return
	end
	cardOpen = false
	ContextActionService:UnbindAction(CARD_ACTION)
	local picker = giftPicker
	if picker ~= nil and picker:IsOpen() then
		picker:Close()
	end
	if cardBinder ~= nil then
		cardBinder:PlayClose()
	end
	UiScreens:Hide(Keys.UiScreens.MonetizationPackScreen, if animate then nil else { Transition = "None", Sound = false })
	if not quiet then
		apply(true)
	end
	if device == "Gamepad" and shownScreen ~= nil and not roomOpen then
		UiFx.Select(defaultFor(shownScreen))
	end
end

local function openGift()
	local picker = giftPicker
	local bundle = if roomOpen then roomBundle else cardBundle
	local gui = if roomOpen and hudBinder ~= nil then hudBinder.Gui elseif cardBinder ~= nil then cardBinder.Gui else nil
	local host = if gui ~= nil then gui:FindFirstChild("Screen") else nil
	if picker == nil or bundle == nil or host == nil or not host:IsA("GuiObject") then
		return
	end
	local entry = store.Bundles[bundle.Id]
	if entry ~= nil and entry.Giftable == false then
		UiFx.PlaySound(UiFx.Sounds.Error)
		overlayNotice("This bundle can't be gifted right now", "Error")
		return
	end
	picker:Open(host, { Id = bundle.Id, DisplayName = bundle.DisplayName })
end

-- (weapon showroom) Item Only fits the gun into the HUD's free area: left of the stats card, above the offer group
-- (gift / price / tiles), clear of Roblox's top-left buttons; viewport pixels. nil = the whole view.
local function hudItemArea(hud: any): Showroom.Area?
	local gui = hud.Gui
	local camera = workspace.CurrentCamera
	if gui == nil or camera == nil then
		return nil
	end
	local card = Common.find(gui, "Screen.StatsCard")
	local offer = Common.find(gui, "Screen.Offer")
	if card == nil or offer == nil or not card:IsA("GuiObject") or not offer:IsA("GuiObject") then
		return nil
	end
	local left = (card :: GuiObject).AbsolutePosition.X
	local bottom = (offer :: GuiObject).AbsolutePosition.Y
	local inset = if gui:IsA("ScreenGui") and not gui.IgnoreGuiInset then GuiService:GetGuiInset() else Vector2.zero
	local size = camera.ViewportSize
	return {
		Min = Vector2.new(size.X * 0.03, size.Y * 0.07),
		Max = Vector2.new(left + inset.X - size.X * 0.03, bottom + inset.Y - size.Y * 0.02),
	}
end

-- Opens the room on `bundle` (TV-on): the card goes and the HUD comes while the screen is dark.
-- (2026-10-15, InkShot Loadout D13) `bundle` may be a try-out request (Showroom.tryOutBundle, the Weapons screen's
-- PREVIEW: one item, no bundle): no store, no card to come back to; the HUD's try-out mode buys the gun through buy(entry)
-- (the Weapons screen's path) and reads OWNED once the profile has it. Its state lives in the room (State.TryOut).
local function openRoom(bundle: BundleCatalog.Bundle?, index: number?, mode: string?): boolean
	local room = showroom
	local hud = hudBinder
	if room == nil or hud == nil or bundle == nil or roomOpen then
		return false
	end
	local tryOut = (bundle :: any).TryOut == true
	local cardBefore = cardBundle
	roomOpen = true
	roomBundle = if tryOut then nil else bundle
	cardBundle = if tryOut then cardBundle else cardBundle or bundle
	local picker = giftPicker
	if picker ~= nil and picker:IsOpen() then
		picker:Close()
	end
	local start = math.clamp(index or 1, 1, math.max(1, #bundle.Items))
	local first = bundle.Items[1]
	-- (2026-11-04, FinalWeapons Test Range) the try-out hooks go to the HUD and to the room (BUY inside the range)
	local tryHooks: GunPreviewScreen.TryOutHooks? = if tryOut and first ~= nil
			then {
				State = function(): GunPreviewScreen.TryOutState
					return {
						Ready = profileReady(),
						Owned = ProfileAdapter.owns(data, first.ItemId, nil),
						SkinOwned = ProfileAdapter.owns(data, first.ItemId, first.SkinId),
						Price = itemPrice(first.ItemId),
						Coins = data.Coins,
						Phase = if purchase.ItemId == first.ItemId then purchase.Phase else "Idle",
						Favorite = type(data.Favorites) == "table" and data.Favorites[first.ItemId] == true, -- (2026-11-08, FiringRangeUI)
						Gems = (data :: any).Gems,
					}
				end,
				Buy = function()
					buy({ ItemId = first.ItemId, SkinId = LoadoutRules.DefaultSkin }) -- (audit Modular client_ui_lobby#37)
				end,
				-- (2026-11-08, FiringRangeUI) FAVORITE in the range; EDIT comes back on this gun's skins
				Favorite = function(on: boolean)
					if profileReady() then
						weaponsUi.FavoriteSends[first.ItemId] = on -- (audit client_ui_lobby#13) queued, 1 a second
					end
				end,
				Edit = function()
					local binder = weaponsUi.Binder :: any
					if binder ~= nil and binder.ShowSkins ~= nil then
						binder:ShowSkins(first.ItemId)
					end
				end,
				Celebrate = function()
					room:Celebrate()
				end,
				Results = function(handler: (ok: boolean, text: string?, itemId: string?) -> ()): () -> ()
					local listening, connection = pcall(Net.Client.On, "Notify", function(payload: any)
						local info = if type(payload) == "table" and payload.Kind == "PurchaseResult" then payload.Data else nil
						if type(info) == "table" then
							local reason = if type(info.Reason) == "string" then info.Reason else nil
							handler(info.Ok == true, if reason ~= nil then PURCHASE_REASONS[reason] or reason else nil, if type(info.ItemId) == "string" then info.ItemId else nil)
						end
					end)
					return function()
						if listening and connection ~= nil then
							pcall(function()
								(connection :: any):Disconnect()
							end)
						end
					end
				end,
			}
			else nil
	-- (2026-11-12, audit client_ui_lobby#12) one error opening the HUD or the room used to leave roomOpen set (the lobby
	-- keys, PREVIEW and the bundle card blocked until rejoin): it is undone and the caller hears false
	local opened, problem = pcall(function()
		hud:Open({
			Bundle = bundle,
			Index = start,
			View = Showroom.OpenView,
			Kills = data.WeaponKills,
			TryOut = tryHooks,
		})
		hud:SetDevice(device)
		syncStore()
		apply(true)
		room:Open({
			BundleId = if tryOut then nil else bundle.Id,
			TryOut = tryOut,
			TryOutHooks = tryHooks, -- (2026-11-04, Test Range R11) BUY in the range
			Loadout = if tryOut then selectedLoadout() else nil, -- (Test Range) 1 / 2 / G / X
			Items = bundle.Items,
			Index = start,
			InkColor = inkColor(),
			ItemArea = function(): Showroom.Area?
				return hudItemArea(hud)
			end,
			OnCovered = function()
				-- dark: the card (and, the HUD being a menu screen, the lobby screen) leave; the HUD comes
				closeCard(false, true)
				UiScreens:SetDefaultSelection(Keys.UiScreens.GunPreviewScreen, nil)
				UiScreens:Show(Keys.UiScreens.GunPreviewScreen, { Transition = "None", Sound = false })
				-- no gamepad selection in the room: its own keys drive it (D-pad up is its View key, sunk by the room)
				local selected = GuiService.SelectedObject
				if selected ~= nil and not (giftPicker ~= nil and (giftPicker :: GiftPicker.Picker):IsOpen()) then
					GuiService.SelectedObject = nil
				end
				-- the HUD's intro starts as the slit opens (stream D: covered at 0.12 s, the reveal from 0.33 s)
				roomToken += 1
				local token = roomToken
				task.delay(HUD_INTRO_DELAY, function()
					if roomOpen and roomToken == token then
						hud:PlayIntro()
					end
				end)
			end,
			OnOpened = function()
				if roomOpen and (mode == "Shoulder" or mode == "Front" or mode == "Item") then
					room:SetView(mode)
				end
			end,
		})
	end)
	if not opened then
		log:Warn("opening the room failed: %s", tostring(problem))
		roomOpen = false
		roomBundle = nil
		cardBundle = cardBefore
		;(LobbyController :: any).RoomFromShop = nil
		apply(true)
		return false
	end
	return true
end

-- The card can come back after the room when its lobby screen still shows and nothing else took over.
local function cardAllowed(): boolean
	local p = presented
	return p ~= nil and p.Lobby and p.Screen ~= nil and flow.Deploy == "Idle"
end

-- Closes the room (TV-off): the HUD goes and the lobby screen (and the card) come back while the screen is dark.
local function closeRoom(backToCard: boolean)
	local room = showroom
	if room == nil or not roomOpen then
		return
	end
	-- (2026-10-15) a try-out room goes back to the Weapons screen as it was (no open wipe), never to a bundle card.
	-- (2026-11-04, Shop build D8) a room the Shop opened (LobbyController:OpenShowroom), a bundle room too, goes back to
	-- the Shop the same way: no bundle card (a module field, not a local: 194 / 200 top-level locals)
	local fromShop = (LobbyController :: any).RoomFromShop == true
	local tryOut = room:GetState().TryOut == true or fromShop
	local picker = giftPicker
	if picker ~= nil and picker:IsOpen() then
		picker:Close()
	end
	room:SetFiring(false)
	if hudBinder ~= nil then
		hudBinder:PlayOutro()
	end
	room:Close({
		OnCovered = function()
			roomOpen = false
			roomBundle = nil
			UiScreens:Hide(Keys.UiScreens.GunPreviewScreen, { Transition = "None", Sound = false })
			local screen = shownScreen
			if screen ~= nil then
				UiScreens:Show(screen, {
					Transition = "None",
					Sound = false,
					Select = if tryOut and device == "Gamepad" then defaultFor(screen) else nil,
				})
			end
			if backToCard and not tryOut and cardBundle ~= nil and cardAllowed() then
				openCard(cardBundle)
			end
			if fromShop then
				(LobbyController :: any).RoomFromShop = nil
			end
			task.defer(apply, true)
		end,
		OnClosed = function()
			task.defer(apply, true)
		end,
	})
end

syncOverlays = function(p: Presentation)
	local allowed = p.Lobby and p.Screen ~= nil and flow.Deploy == "Idle"
	if roomOpen and not allowed then
		closeRoom(false)
	end
	if cardOpen and not allowed then
		closeCard(true, true)
	end
end

-- The bundle on sale with a skin for `itemId` (the SKINS buttons' entry).
local function bundleWithItem(itemId: string): BundleCatalog.Bundle?
	for _, id in BundleCatalog.Order do
		local bundle = BundleCatalog.Bundles[id]
		if bundle ~= nil and bundleOnSale(bundle) then
			for _, item in bundle.Items do
				if item.ItemId == itemId then
					return bundle
				end
			end
		end
	end
	return nil
end

-- The weapon a SKINS button is about: the shop's selection, or the editor's focused slot.
local function skinsItem(): string?
	if shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		local entry = shopBinder:GetSelection()
		return if entry ~= nil then entry.ItemId else nil
	elseif shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		local itemId = (weaponsUi.Binder :: WeaponsScreen.Binder):GetSelection()
		return itemId
	end
	return nil
end

-- A shop / editor / lobby entry opens the card: NORMAL CHEST and the lobby's chest button on the first bundle on
-- sale (owned ones too: their button reads OWNED), SKINS on the bundle with a skin for the weapon in question.
showroomEntry = function(what: string): boolean
	if cardOpen or roomOpen then
		return true
	end
	local bundle: BundleCatalog.Bundle? = nil
	if what == "Skins" then
		local itemId = skinsItem()
		bundle = if itemId ~= nil then bundleWithItem(itemId) else nil
	else
		bundle = pickBundle(true)
	end
	if bundle == nil then
		return false
	end
	return openCard(bundle, true)
end

local function firstSerial(serials: any): number?
	if type(serials) ~= "table" then
		return nil
	end
	local best: number? = nil
	for _, value in serials do
		-- 0: numbered shortly (InventoryService's numbering)
		if type(value) == "number" and value > 0 and (best == nil or value < best) then
			best = value
		end
	end
	return best
end

-- Notify from the store (stream B's StoreService):
--   StoreCatalog { Bundles = { [id] = { PriceRobux?, OnSale, Owned, Purchasable } } }  on join and after every grant
--   StoreResult { BundleId, Action = "Buy" | "Gift", Ok, Reason?, Granted?, Serials?, RecipientUserId? }
--   GiftReceived { BundleId, FromUserId, FromName }
onStoreNotify = function(kind: string, info: any, ok: boolean, reason: string?)
	if kind == "StoreCatalog" then
		local fresh: { [string]: StoreButtons.StoreEntry } = {}
		if type(info.Bundles) == "table" then
			for id, raw in info.Bundles do
				if type(id) == "string" and type(raw) == "table" then
					fresh[id] = {
						PriceRobux = if type(raw.PriceRobux) == "number" then raw.PriceRobux else nil,
						OnSale = if type(raw.OnSale) == "boolean" then raw.OnSale else nil,
						Owned = if type(raw.Owned) == "boolean" then raw.Owned else nil,
						Purchasable = if type(raw.Purchasable) == "boolean" then raw.Purchasable else nil,
						Giftable = if type(raw.Giftable) == "boolean" then raw.Giftable else nil,
					}
				end
			end
		end
		store.Bundles = fresh
		store.Known = true
		syncStore()
	elseif kind == "StoreResult" then
		-- (2026-11-04, Shop build) gem packs and daily deals are the Final Shop's (ShopController reads their StoreResult
		-- itself): they never touch the bundle card or the showroom's buttons
		if info.Kind == "Pack" or info.Kind == "Deal" or info.Kind == "Offer" then
			return
		end
		-- (Shop v2, 2026-11-11) gem buys ("Offer") and the Shop page's gifts of a skin or a pack are ShopController's too
		if (info.Action == "Gift" or info.Kind == "Gift") and (type(info.DealId) == "string" or type(info.PackId) == "string") then
			return
		end
		local bundleId = if type(info.BundleId) == "string" then info.BundleId else nil
		if info.Action == "Gift" then
			if giftPicker ~= nil then
				(giftPicker :: GiftPicker.Picker):Result(ok, reason)
			end
			return
		end
		if ok and bundleId ~= nil then
			local entry = table.clone(store.Bundles[bundleId] or {})
			entry.Owned = true
			store.Bundles[bundleId] = entry
		end
		local function forBundle(bundle: BundleCatalog.Bundle?): boolean
			return bundleId == nil or (bundle ~= nil and bundle.Id == bundleId)
		end
		if cardBinder ~= nil and forBundle(cardBundle) then
			cardBinder.Buttons:Result(ok, reason)
		end
		if hudBinder ~= nil and forBundle(roomBundle or cardBundle) then
			hudBinder.Buttons:Result(ok, reason)
		end
		if ok then
			if roomOpen and showroom ~= nil then
				(showroom :: Showroom.Showroom):Celebrate()
			end
			if reason == "GiftToken" then
				-- it was owned meanwhile: the purchase became a gift to send
				task.delay(1.6, function()
					overlayNotice("You owned it already - it's now a gift for a friend", "Good")
				end)
			end
			local serial = firstSerial(info.Serials)
			if serial ~= nil then
				task.delay(1.6, function()
					overlayNotice(string.format("Your copy: #%04d", serial), "Good")
				end)
			end
		end
		syncStore()
	elseif kind == "GiftReceived" then
		local bundleId = if type(info.BundleId) == "string" then info.BundleId else nil
		if bundleId ~= nil then
			table.insert(giftsWaiting, {
				BundleId = bundleId,
				FromName = if type(info.FromName) == "string" and info.FromName ~= "" then info.FromName else "Someone",
				AsToken = info.AsToken == true,
			})
		elseif type(info.Kind) == "string" and type(info.Id) == "string" then
			-- (Shop v2, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7) a skin (Deal) or a pack gifted from the Shop page
			table.insert(giftsWaiting, {
				BundleId = "",
				Kind = info.Kind,
				Id = info.Id,
				Name = if type(info.Name) == "string" and info.Name ~= "" then info.Name else nil,
				FromName = if type(info.FromName) == "string" and info.FromName ~= "" then info.FromName else "Someone",
				AsToken = info.AsToken == true,
			})
		end
	end
end

-- The recipient's toast, once they're in the lobby with nothing else open.
local function showGiftToast()
	local picker = giftPicker
	local lobby = lobbyBinder
	local p = presented
	if #giftsWaiting == 0 or picker == nil or lobby == nil or p == nil or not p.Lobby or p.Screen == nil then
		return
	end
	if cardOpen or roomOpen or flow.Deploy ~= "Idle" or settingsOpen then
		return
	end
	local host = lobby.Gui:FindFirstChild("Screen")
	if host == nil or not host:IsA("GuiObject") then
		return
	end
	local gift = table.remove(giftsWaiting, 1) :: { BundleId: string, FromName: string, AsToken: boolean? }
	local bundle = if gift.BundleId ~= "" then BundleCatalog.get(gift.BundleId) else nil
	local screen: GuiObject = host
	-- (Shop v2, 2026-11-11) a skin or a pack from the Shop page: its own name, no bundle card to preview
	local shopGift = gift :: any
	local giftName = if bundle ~= nil
		then bundle.DisplayName
		elseif type(shopGift.Kind) == "string"
			then shopGift.Name or LobbyController.shopGiftName(shopGift.Kind, shopGift.Id) or shopGift.Id
		else gift.BundleId
	picker:ShowReceived(screen, { BundleName = giftName, FromName = gift.FromName, AsToken = gift.AsToken }, {
		Open = function()
			picker:PlayGiftBox(screen, function()
				StoreButtons.Slam(screen, "UNLOCKED!")
				local names: { string } = {}
				for _, item in (if bundle ~= nil then bundle.Items else {}) do
					table.insert(names, Common.itemName(item.ItemId, catalog))
				end
				if #names > 0 then
					overlayNotice("New skins: " .. table.concat(names, ", "), "Good")
				elseif bundle == nil and type(giftName) == "string" then
					overlayNotice(giftName .. " added", "Good")
				end
			end)
		end,
		Preview = function()
			if bundle ~= nil then
				openCard(bundle, true)
			end
		end,
	})
end

-- The join popup: once per join (and rejoin), after the lobby's entrance intro (MonetizationPackScreen.popDecision).
-- (2026-11-06, live audit #3) Never on a trip back from a match server (live, each one is a new client session), and
-- live never while the bundle's product isn't created (an unbuyable SOON price): TripBack / Buyable.
local function popupContext(now: number): MonetizationPackScreen.PopContext
	local p = presented
	local introAt = lobbyIntroAt
	local since = if introAt ~= nil then now - introAt - INTRO_TIME else 0
	local bundle = pickBundle(false)
	return {
		Pending = joinPending,
		InLobby = p ~= nil and p.Lobby,
		LobbyScreen = p ~= nil and p.Screen == Keys.UiScreens.LobbyScreen,
		Busy = settingsOpen
			or flow.Deploy ~= "Idle"
			or flow.VoteOpen
			or cardOpen
			or roomOpen
			or UiScreens:IsShown(Keys.UiScreens.MapVotingScreen)
			or UiScreens:IsShown(Keys.UiScreens.ResultsScreen)
			or UiScreens:IsShown(Keys.UiScreens.JudgingScreen)
			or LobbyController.LoadingHeld() -- (loading screen) never under the join's loading screen
			or LobbyController.TutorialHeld(), -- (2026-11-23, first-time tutorial) never while the tutorial runs
		IntroDone = introAt ~= nil and since >= 0,
		Known = synced.Source ~= "None" or store.Known,
		Waited = math.max(0, since),
		Bundle = bundle,
		TripBack = MonetizationPackScreen.tripBack(),
		Buyable = MonetizationPackScreen.buyable(bundle),
	}
end

local function stepShowroom(dt: number, now: number)
	if cardBinder ~= nil then
		if cardOpen then
			cardBinder:Tick(serverNow())
		end
		cardBinder:Step(dt)
	end
	if hudBinder ~= nil then
		hudBinder:Step(dt)
	end
	if now >= popupPollAt then
		popupPollAt = now + POPUP_POLL
		-- (2026-11-11, Update List D14) its join pop decides first; the card waits while it is open or still owed
		local updateListBusy = LobbyController.updateListPoll(now, popupContext, joinPending)
		-- (2026-10-08) no decision before the card is bound (a late card: the join's popup would be lost)
		if joinPending and cardBinder ~= nil then
			local ctx = popupContext(now)
			ctx.UpdateList = updateListBusy
			local decision = MonetizationPackScreen.popDecision(ctx)
			if decision == "Show" then
				joinPending = false
				openCard(ctx.Bundle)
			elseif decision == "Skip" then
				joinPending = false
				-- (2026-11-06, live audit #3) why, for the live log: TripBack / Unbuyable / NoBundle
				log:Info("join bundle card skipped (%s)", MonetizationPackScreen.popReason(ctx))
			end
		end
		if #giftsWaiting > 0 then
			showGiftToast()
		end
	end
end

local function showroomState(): { [string]: any }
	local now = os.clock()
	return {
		CardOpen = cardOpen,
		RoomOpen = roomOpen,
		JoinPending = joinPending,
		UpdateListPop = table.clone(LobbyController.UpdateListPop), -- (2026-11-11, Update List D14) the join's pop
		Popup = if joinPending then MonetizationPackScreen.popDecision(popupContext(now)) else "Done",
		-- (2026-11-06, live audit #3) the join popup's arrival / product rules on this client
		PopRules = { TripBack = MonetizationPackScreen.tripBack(), Buyable = MonetizationPackScreen.buyable(pickBundle(false)) },
		CardBundle = if cardBundle ~= nil then cardBundle.Id else nil,
		StoreReady = storeReady(),
		StoreKnown = store.Known,
		Store = store.Bundles,
		GiftsWaiting = #giftsWaiting,
		LobbyEntry = lobbyEntry ~= nil and lobbyEntry.Visible,
		Room = if showroom ~= nil then showroom:GetState() else nil,
		Describe = (function(): any
			local describe = (Showroom :: any).describe
			if showroom == nil or type(describe) ~= "function" then
				return nil
			end
			local ok, result = pcall(describe, showroom)
			return if ok then result else tostring(result)
		end)(),
		Card = if cardBinder ~= nil then cardBinder:Inspect() else nil,
		Hud = if hudBinder ~= nil then hudBinder:Inspect() else nil,
		Gift = if giftPicker ~= nil then giftPicker:Inspect() else nil,
	}
end

-- Studio DevBridge commands of the showroom (previews / specs / playtests):
--   "Bundle" { Id? } | id      opens the card (the first bundle on sale, owned or not, by default)
--   "Showroom" { BundleId?, Item?, Mode? }   opens the room (Mode "Shoulder" | "Front" | "Item")
--   "CloseCard"   "CloseRoom" (back to the card unless arg == false)   "Gift" (the picker on the open screen)
--   "Store" <Notify payload>   simulates the store: StoreCatalog / StoreResult / GiftReceived
--   "HudDevice" "Touch" | "Gamepad" | "KeyboardMouse"   the HUD's touch buttons without a touch device
--   "Showroom.State"   the showroom's part of State
local function showroomCommand(command: string, arg: any): (boolean, any)
	if command == "Bundle" then
		local id = if type(arg) == "table" then arg.Id elseif type(arg) == "string" then arg else nil
		local bundle = (if type(id) == "string" then BundleCatalog.get(id) else nil) or pickBundle(true) or BundleCatalog.get(BundleCatalog.Order[1])
		openCard(bundle, if type(arg) == "table" and arg.Wipe == false then false else true)
		return true, if cardBinder ~= nil then cardBinder:Inspect() else nil
	elseif command == "Showroom" then
		local args = if type(arg) == "table" then arg else {}
		local bundle = (if type(args.BundleId) == "string" then BundleCatalog.get(args.BundleId) else nil)
			or pickBundle(true)
			or BundleCatalog.get(BundleCatalog.Order[1])
		cardBundle = cardBundle or bundle
		openRoom(bundle, tonumber(args.Item), if type(args.Mode) == "string" then args.Mode else nil)
		return true, if hudBinder ~= nil then hudBinder:Inspect() else nil
	elseif command == "CloseCard" then
		closeCard(true)
		return true, true
	elseif command == "CloseRoom" then
		closeRoom(arg ~= false)
		return true, true
	elseif command == "Gift" then
		openGift()
		return true, if giftPicker ~= nil then giftPicker:Inspect() else nil
	elseif command == "Store" then
		onNotify(arg)
		return true, showroomState()
	elseif command == "HudDevice" then
		if hudBinder ~= nil then
			hudBinder:SetDevice(tostring(arg))
		end
		return true, if hudBinder ~= nil then hudBinder:Inspect() else nil
	elseif command == "Showroom.State" then
		return true, showroomState()
	end
	return false, nil
end

-- The lobby's chest button (a runtime addition to the lobby clone, under the settings button): it opens the card.
local function buildLobbyEntry(gui: ScreenGui)
	if not LOBBY_ENTRY then
		return
	end
	-- (2026-11-02, LobbyHUDNewPolished build, PLAN D6) that design has no bundle button (it would sit on the players
	-- list): new bundles show on the Shop badge. reference/lobby_hud_polished/build/lead/CHANGES.md
	if gui:GetAttribute("Version") == "LobbyHUDNewPolished" then
		return
	end
	local screen = gui:FindFirstChild("Screen")
	if screen == nil or not screen:IsA("GuiObject") or screen:FindFirstChild("LobbyBundleBtn") ~= nil then
		return
	end
	local settings = Common.find(gui, "Screen.LobbySettingsBtn")
	local base = if settings ~= nil and settings:IsA("GuiObject") then settings else nil
	local button = Instance.new("ImageButton")
	button.Name = "LobbyBundleBtn"
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.Image = ""
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(if base ~= nil then base.Position.X.Scale else 0.9308, 0.25)
	button.Size = if base ~= nil then UDim2.fromScale(base.Size.X.Scale, base.Size.Y.Scale) else UDim2.fromScale(0.05528, 0.1015)
	button.ZIndex = 3
	button.Visible = false
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = button
	local render = Instance.new("ImageLabel")
	render.Name = "Render"
	render.BackgroundTransparency = 1
	render.BorderSizePixel = 0
	render.AnchorPoint = Vector2.new(0.5, 0.5)
	render.Position = UDim2.fromScale(0.5, 0.45)
	render.Size = UDim2.fromScale(1.2, 1.2)
	render.ScaleType = Enum.ScaleType.Fit
	render.ZIndex = 1
	render.Parent = button
	Common.label(button, {
		Name = "Tag",
		Text = "NEW!",
		Position = UDim2.fromScale(0.5, 0.98),
		Size = UDim2.fromScale(1.05, 0.34),
		Color = Color3.fromRGB(255, 214, 64),
		Stroke = 3,
		ZIndex = 3,
	})
	button:SetAttribute(Common.RuntimeAttribute, true)
	button.Parent = screen
	lobbyEntry = button
	local handle = UiFx.Button(button, { HoverScale = 1.08 })
	table.insert(connections, handle.Activated:Connect(function()
		local entry = showroomEntry
		if entry == nil or not entry("Lobby") then
			soon(button, "Bundles")
		end
	end))
	if not UiFx.IsReducedMotion() then
		-- a gentle bob, like the card's chest
		render.Position = UDim2.fromScale(0.5, 0.42)
		TweenService:Create(render, TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromScale(0.5, 0.48) }):Play()
	end
	refreshLobbyEntry()
end

-- Binds the card, the HUD and the gift picker (after the lobby's own screens). (2026-10-08) The card's and the HUD's
-- binders go into `binders` too: a screen whose wait runs out binds when UiScreens has it (LateScreens); the gift
-- picker then wears its default gift art (the card's). They are locals here because LobbyController's top level is
-- at Luau's 200-local limit.
local function bindShowroomScreens(tracker: LateScreens.Tracker, lobbyGui: ScreenGui?, binders: Binders)
	-- the card's binder: now, or once UiScreens has it (LateScreens)
	local function bindCard(cardGui: ScreenGui)
		cardBinder = MonetizationPackScreen.new(cardGui, {
			Inspect = function()
				openRoom(cardBundle, 1, nil)
			end,
			Close = function()
				closeCard(true)
			end,
			Buy = function(): boolean
				return requestStore("Buy", cardBundle, nil)
			end,
			Gift = openGift,
			Expired = function()
				closeCard(true)
				syncStore()
			end,
		})
	end

	-- the showroom HUD's binder: now, or once UiScreens has it (LateScreens)
	local function bindHud(hudGui: ScreenGui)
		hudBinder = GunPreviewScreen.new(hudGui, {
			Stats = STATS,
			Catalog = catalog,
			Skins = (ItemCatalog :: any).Skins,
			WeaponInfo = function(itemId: string): any
				return WeaponCatalog.weapon(itemId)
			end,
		}, {
			SetItem = function(index: number)
				if showroom ~= nil then
					(showroom :: Showroom.Showroom):SetItem(index)
				end
			end,
			CycleView = function()
				if showroom ~= nil then
					(showroom :: Showroom.Showroom):CycleView()
				end
			end,
			Back = function()
				closeRoom(true)
			end,
			Fire = function(on: boolean)
				if showroom ~= nil then
					(showroom :: Showroom.Showroom):SetFiring(on)
				end
			end,
			Reload = function()
				if showroom ~= nil then
					(showroom :: Showroom.Showroom):Reload()
				end
			end,
			Inspect = function()
				if showroom ~= nil then
					(showroom :: Showroom.Showroom):Inspect()
				end
			end,
			Buy = function(): boolean
				return requestStore("Buy", roomBundle or cardBundle, nil)
			end,
			Gift = openGift,
		});
		(hudBinder :: GunPreviewScreen.Binder):SetDevice(device)
	end
	binders[Keys.UiScreens.MonetizationPackScreen] = bindCard
	binders[Keys.UiScreens.GunPreviewScreen] = bindHud
	local cardGui = tracker:Wait(Keys.UiScreens.MonetizationPackScreen)
	local hudGui = tracker:Wait(Keys.UiScreens.GunPreviewScreen)
	if cardGui ~= nil then
		bindCard(cardGui)
	end
	if hudGui ~= nil then
		bindHud(hudGui)
	end
	local giftArt = if cardGui ~= nil then Common.find(cardGui, "Screen.Bundle.ChestSingle.GiftBtn.Icon") else nil
	giftPicker = GiftPicker.new({
		Send = function(userId: number, _name: string): boolean
			return requestStore("Gift", if roomOpen then roomBundle else cardBundle, userId)
		end,
		Notice = overlayNotice,
		GiftImage = if giftArt ~= nil and giftArt:IsA("ImageLabel") then giftArt.Image else nil,
	})
	if lobbyGui ~= nil then
		buildLobbyEntry(lobbyGui)
	end
	syncStore()
end

------------------------------------------------------------------------------------------------
-- Input (ContextActionService; Escape is never bound by the lobby itself: the bundle card binds it while open)
------------------------------------------------------------------------------------------------

local function routingContext(): InputRouting.Context
	local p = presented
	return {
		Screen = if p ~= nil then p.ScreenId else nil,
		SpawnEnabled = p ~= nil and p.SpawnEnabled,
		-- (Lobby HUD, 2026-10-12) a lobby whose SPAWN queues a press between rounds takes F / gamepad X then too
		SpawnQueue = lobbyBinder ~= nil and (lobbyBinder :: any).CanQueue == true and p ~= nil and (p.Spawn == "Loading" or p.Spawn == "Waiting"),
		SettingsOpen = settingsOpen,
		Busy = flow.Deploy ~= "Idle" or cardOpen or roomOpen, -- (weapon showroom) off under the card / room (F: runAction)
	}
end

local function runAction(action: string): boolean
	if action == "Deploy" and LobbyController.LoadingUp() then
		return false -- (loading screen) F / gamepad X wait for it to go (ContextActionService keys pass a covering GUI)
	end
	if action == "Deploy" and cardOpen and not roomOpen then
		-- (weapon showroom) F / gamepad X over the bundle card: close it and deploy as usual (the SPAWN plate under it
		-- says "Press F"), unless the card's gift picker is open or spawning isn't possible right now
		local picker = giftPicker
		local context = routingContext()
		context.Busy = flow.Deploy ~= "Idle"
		if (picker ~= nil and picker:IsOpen()) or not InputRouting.allowed(action, context) then
			return false
		end
		closeCard(true)
	end
	if not InputRouting.allowed(action, routingContext()) then
		return false
	end
	if action == "Deploy" then
		local spawn = if lobbyBinder ~= nil then lobbyBinder.Spawn else nil
		if spawn ~= nil then
			UiFx.Activate(spawn) -- same visuals and sound as a click; Activated -> deploy()
		else
			deploy()
		end
	elseif action == "Back" then
		UiFx.PlaySound(UiFx.Sounds.Back)
		-- (2026-10-13, Inventory build) Esc / B on the Inventory closes its open card first
		if shownScreen == Keys.UiScreens.InventoryScreen and LobbyController.InventoryCall("CloseCard") == true then
			return true
		end
		-- (2026-11-05, FinalInventory build) Esc / B / Backspace on the Final Inventory with no card open: its close (M13)
		-- plays, then it goes Back itself (true = handled); the V2 / Lobby Minimal looks have no HandleBack (go Back now)
		if shownScreen == Keys.UiScreens.InventoryScreen and LobbyController.InventoryCall("HandleBack") == true then
			return true
		end
		-- (2026-10-15, InkShot Loadout) Esc / B on the Weapons screen goes back inside it first (the V2 binder's
		-- HandleBack: list -> Home, skins -> weapons, a focused search -> cleared; true = handled); V1 has none. Contained
		-- like every Weapons binder call: a failing HandleBack falls through to the screen's Back.
		local weaponsBinder = weaponsUi.Binder :: any
		if shownScreen == Keys.UiScreens.WeaponsScreen and weaponsBinder ~= nil and weaponsBinder.HandleBack ~= nil then
			local ok, handled = pcall(weaponsBinder.HandleBack, weaponsBinder)
			if ok and handled == true then
				return true
			end
		end
		-- (2026-11-04, Shop build) Esc / B / Backspace on the Final Shop: its HandleBack closes a Studio test prompt first, else
		-- plays the close (M9) and goes Back when it ends (true = handled); the Group 364 binder has none
		local shopFinal = shopBinder :: any
		if shownScreen == Keys.UiScreens.WeaponShopScreen and shopFinal ~= nil and shopFinal.HandleBack ~= nil then
			local ok, handled = pcall(shopFinal.HandleBack, shopFinal)
			if ok and handled == true then
				return true
			end
		end
		-- (2026-11-04, Missions build) Esc / B / Backspace on Missions: its close (M9) plays, then it goes Back itself
		if shownScreen == Keys.UiScreens.PassScreen and LobbyController.PassCall("HandleBack") == true then
			return true
		end
		-- (2026-11-13, Gamemode Selector) B / Backspace on the selector: its close (M7, the fly-in E7 while a search runs or
		-- a match was found) plays, then it goes Back itself (true = handled); the Minimal / InkShot binders have none
		if shownScreen == Keys.UiScreens.GamemodesScreen and LobbyController.GamemodesCall("HandleBack") == true then
			return true
		end
		dispatch({ Kind = "Back" })
	elseif action == "TabPrev" or action == "TabNext" then
		if shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
			weaponsUi.Call("CycleTab", if action == "TabPrev" then -1 else 1)
		elseif shownScreen == Keys.UiScreens.InventoryScreen then
			LobbyController.InventoryCall("CycleTab", if action == "TabPrev" then -1 else 1) -- (2026-10-13, Inventory build)
		elseif shownScreen == Keys.UiScreens.PassScreen then
			LobbyController.PassCall("CycleTab", if action == "TabPrev" then -1 else 1) -- (2026-11-04, Missions build)
		elseif shopBinder ~= nil then
			shopBinder:CycleTab(if action == "TabPrev" then -1 else 1)
		end
	elseif action == "Skin" then
		if shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
			if not shopBinder:CycleSkin() then
				local button = Common.find(shopBinder.Gui, "Screen.Categories.SkinsBtn") -- (Group 364)
				if button ~= nil and button:IsA("GuiObject") then
					soon(button, "Skins")
				end
			end
		end
	elseif action == "Settings" then
		openSettings(true)
	end
	return true
end

local function onAction(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() ~= nil then
		return Enum.ContextActionResult.Pass
	end
	local action = InputRouting.actionOf(input.KeyCode)
	if action == nil then
		return Enum.ContextActionResult.Pass
	end
	if action == "Settings" and input.KeyCode == Enum.KeyCode.ButtonStart then
		-- gamepad Start: open (never toggle: the Roblox menu may open with it)
		if flow.Deploy ~= "Idle" or cardOpen or roomOpen then
			return Enum.ContextActionResult.Pass
		end
		openSettings(false)
		return Enum.ContextActionResult.Pass
	end
	return if runAction(action) then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
end

local function bindInput()
	local keys: { Enum.KeyCode } = {}
	for _, action in InputRouting.Actions do
		for _, key in InputRouting.Keys[action] do
			table.insert(keys, key)
		end
	end
	ContextActionService:BindActionAtPriority(ACTION_NAME, onAction, false, ACTION_PRIORITY, table.unpack(keys))
end

local function refreshDevice()
	local ok, current = pcall(function(): any
		return InputController:GetDevice()
	end)
	if ok and (current == "KeyboardMouse" or current == "Gamepad" or current == "Touch") then
		device = current
	end
	padStyle = Glyphs.DetectPadStyle(function(key: Enum.KeyCode): string
		return UserInputService:GetStringForKeyCode(key)
	end)
	if lobbyBinder ~= nil then
		lobbyBinder:SetHints(InputRouting.keyText("Settings", device, padStyle))
	end
	if hudBinder ~= nil then
		hudBinder:SetDevice(device) -- (weapon showroom) FIRE / RELOAD / INSPECT on touch only
	end
	apply(true)
end

------------------------------------------------------------------------------------------------
-- Frame step
------------------------------------------------------------------------------------------------

-- (2026-11-13, round 4 perf, audit client_ui_lobby#29) the settings-menu check is one function made once (it was a new
-- closure every frame); a field, not a local (this chunk is near Luau's 200 locals)
function LobbyController._menuOpen(): boolean
	return UIController:IsMenuOpen()
end

local function step(dt: number)
	local now = os.clock()
	LobbyFlow.handle(flow, { Kind = "Tick", Now = now })
	-- (Chat 43) the VOTE plate's seconds
	local shown = presented
	if shown ~= nil and shown.Vote and lobbyBinder ~= nil then
		lobbyBinder:SetVote(true, voteText())
	end
	if now >= legacyPollAt then
		legacyPollAt = now + LEGACY_POLL
		pollLegacy()
	end
	-- settings panel open / closed (it can also close itself: BACK)
	local ok, open = pcall(LobbyController._menuOpen)
	local isOpen = ok and open == true
	if isOpen ~= settingsOpen then
		settingsOpen = isOpen
		apply(true)
		if not isOpen and device == "Gamepad" and shownScreen ~= nil then
			UiFx.Select(defaultFor(shownScreen))
		end
	end
	flushSaves(now)
	-- unconfirmed edits expire: the profile wins again
	local expired = false
	for index, overlay in overlays do
		if now > overlay.Until and pendingSaves[index] == nil then
			overlays[index] = nil
			expired = true
		end
	end
	local selection = pendingSelect
	if selection ~= nil and now > selection.Until then
		pendingSelect = nil
		expired = true
	end
	if expired then
		rebuildData()
		refreshScreens()
		loadoutNotice("Loadout not saved - no answer from the server")
	end
	-- (2026-10-13, review) an unconfirmed passive edit that ran out: the profile's list shows again
	local passiveLost, passiveDropped = false, false
	for itemId, pending in weaponsUi.Passives do
		if now > pending.Until and weaponsUi.PassiveSends[itemId] == nil then
			weaponsUi.Passives[itemId] = nil
			passiveDropped = true
			local server = (synced.Passives or {})[itemId] or {}
			passiveLost = passiveLost or table.concat(server, ",") ~= table.concat(pending.List, ",")
		end
	end
	if passiveDropped then
		rebuildData()
		refreshScreens()
		if passiveLost then
			loadoutNotice("Passive not saved - no answer from the server")
		end
	end
	local outcome: ShopModel.Outcome? = nil
	purchase, outcome = ShopModel.resolve(purchase, data, now)
	if outcome ~= nil and shopBinder ~= nil then
		if outcome == "Failed" then
			shopBinder:Notice("Purchase failed - no answer", "Error")
		end
		shopBinder:Refresh(shopView())
	end
	if outcome ~= nil and weaponsUi.Binder ~= nil and shownScreen == Keys.UiScreens.WeaponsScreen then
		if outcome == "Failed" then
			(weaponsUi.Binder :: WeaponsScreen.Binder):Notice("Purchase failed - no answer", "Error")
		end
		weaponsUi.Refresh()
	end
	-- (2026-10-13, Weapons screen) passive edits and seen keys go out at most once a second each
	if next(weaponsUi.PassiveSends) ~= nil and now - weaponsUi.LastPassiveAt >= SAVE_SPACING then
		local itemId, list = next(weaponsUi.PassiveSends)
		weaponsUi.PassiveSends[itemId :: string] = nil
		weaponsUi.LastPassiveAt = now
		local pending = weaponsUi.Passives[itemId :: string]
		if pending ~= nil then
			pending.Until = now + OVERLAY_TIME
		end
		fire("RequestSetPassives", { ItemId = itemId, Passives = list })
	end
	-- (2026-11-12, audit client_ui_lobby#13) skin wears and favorites: at most one request a second each, latest wins
	if next(weaponsUi.SkinSends) ~= nil and now - weaponsUi.LastSkinAt >= SAVE_SPACING then
		local itemId, skinId = next(weaponsUi.SkinSends)
		weaponsUi.SkinSends[itemId :: string] = nil
		weaponsUi.LastSkinAt = now
		weaponsUi.SkinSent[itemId :: string] = skinId :: string
		fire("RequestWearSkin", { ItemId = itemId, SkinId = skinId })
	end
	if next(weaponsUi.FavoriteSends) ~= nil and now - weaponsUi.LastFavoriteAt >= SAVE_SPACING then
		local itemId, on = next(weaponsUi.FavoriteSends)
		weaponsUi.FavoriteSends[itemId :: string] = nil
		weaponsUi.LastFavoriteAt = now
		fire("RequestSetFavorite", { ItemId = itemId, On = on })
	end
	if #weaponsUi.SeenQueue > 0 and now - weaponsUi.LastSeenAt >= SAVE_SPACING then
		local batch = {}
		while #batch < 32 and #weaponsUi.SeenQueue > 0 do
			table.insert(batch, table.remove(weaponsUi.SeenQueue, 1))
		end
		weaponsUi.LastSeenAt = now
		fire("RequestMarkSeen", { Keys = batch })
	end
	if shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		weaponsUi.Call("Step", dt)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Step(dt)
	end
	stepShowroom(dt, now) -- (weapon showroom)
	apply(false)
end

------------------------------------------------------------------------------------------------
-- Studio DevBridge (scripted playtests / live smoke)
------------------------------------------------------------------------------------------------

local function inspect(): { [string]: any }
	local p = presented or LobbyFlow.present(flow)
	return {
		Enabled = enabled,
		Started = started,
		Flow = {
			Deployed = flow.Deployed,
			Phase = flow.Phase,
			Deploy = flow.Deploy,
			Covered = flow.Covered,
			Stack = table.clone(flow.Stack),
			EditIndex = flow.EditIndex,
			ShopMode = flow.ShopMode,
			PickSlot = flow.PickSlot,
			Notice = flow.Notice,
			LobbyRequested = flow.LobbyRequested, -- (Chat 43)
			VoteOpen = flow.VoteOpen,
		},
		Presentation = {
			Lobby = p.Lobby,
			Screen = p.Screen,
			Spawn = p.Spawn,
			SpawnEnabled = p.SpawnEnabled,
			Context = p.Context,
			HudVisible = p.HudVisible,
			Splatter = p.Splatter,
			Vote = p.Vote, -- (Chat 43) the VOTE plate
		},
		Shown = shownScreen,
		UiShown = UiScreens:GetShown(),
		Context = (function(): any
			local ok, value = pcall(function(): any
				return InputController:GetContext()
			end)
			return if ok then value else nil
		end)(),
		Device = device,
		PadStyle = padStyle,
		SettingsOpen = settingsOpen,
		Data = {
			Source = data.Source,
			Selected = data.Selected,
			Coins = data.Coins,
			NetWorth = data.NetWorth,
			Loadout = selectedLoadout(),
			Owned = (function(): { string }
				local list: { string } = {}
				for id in data.Owned do
					table.insert(list, id)
				end
				table.sort(list)
				return list
			end)(),
		},
		Purchase = { Phase = purchase.Phase, ItemId = purchase.ItemId, SkinId = purchase.SkinId },
		PendingSaves = (function(): number
			local count = 0
			for _ in pendingSaves do
				count += 1
			end
			return count
		end)(),
		Lobby = if lobbyBinder ~= nil then lobbyBinder:Inspect() else nil,
		Weapons = if weaponsUi.Binder ~= nil then (weaponsUi.Binder :: WeaponsScreen.Binder):Inspect() else nil,
		Shop = if shopBinder ~= nil then shopBinder:Inspect() else nil,
		View = if view ~= nil then view:GetState() else nil,
		Camera = if Workspace.CurrentCamera ~= nil then tostring(Workspace.CurrentCamera.CFrame.Position) else nil,
		Showroom = showroomState(), -- (weapon showroom)
		LoadingHeld = LobbyController.LoadingHeld(), -- (2026-10-10, loading screen)
		LoadingUp = LobbyController.LoadingUp(),
		IntroOwed = LobbyController.IntroOwed,
		-- (2026-10-08) screens still waiting for UiScreens, and the waits' history (wait: / late: / bind: / missing:)
		LateScreens = if lateScreens ~= nil then lateScreens:GetLate() else {},
		ScreenHistory = if lateScreens ~= nil then lateScreens:GetHistory() else {},
	}
end

local function devCommand(command: string, arg: any): any
	if command == "Ping" then
		return "pong"
	elseif command == "State" then
		return inspect()
	elseif command == "Open" then
		local args = if type(arg) == "table" then arg else { Screen = arg }
		return dispatch({ Kind = "Open", Screen = args.Screen, Index = args.Index, Slot = args.Slot, Mode = args.Mode })
	elseif command == "Back" then
		return dispatch({ Kind = "Back" })
	elseif command == "Action" then
		return runAction(tostring(arg))
	elseif command == "Press" then
		-- { Screen = "WeaponShopScreen", Path = "Screen.StatsCard.Panel.EquipBtn" }
		local gui = UiScreens:Get(arg.Screen)
		local target = if gui ~= nil then Common.find(gui, arg.Path) else nil
		return target ~= nil and UiFx.Activate(target)
	elseif command == "Deployed" then
		-- simulate the server's answer (no RotationService yet): true / false
		rotationSeen = true
		rotationDeployed = arg == true
		return dispatch({ Kind = "Deployed", Value = arg == true })
	elseif command == "Phase" then
		rotationSeen = true
		return dispatch({ Kind = "Phase", Value = arg })
	elseif command == "Refuse" then
		return dispatch({ Kind = "DeployRefused", Reason = arg })
	elseif command == "Profile" then
		onProfile(arg)
		return data.Source
	elseif command == "Drag" then
		local preview = if shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil
			then shopBinder.Preview
			elseif weaponsUi.Binder ~= nil then (weaponsUi.Binder :: WeaponsScreen.Binder).Preview
			else nil
		if preview == nil then
			return false
		end
		preview:Grab()
		preview:Drag(tonumber(arg and arg.X) or 120, tonumber(arg and arg.Y) or 0, 0.016)
		preview:Release()
		return preview:GetState()
	elseif command == "Turn" then
		-- (Chat 38) a scripted horizontal drag of the lobby avatar: arg = pixels (default 120)
		if view == nil then
			return nil
		end
		view:Turn(tonumber(arg) or 120)
		return view:GetState()
	elseif command == "View" then
		return if view ~= nil then view:GetState() else nil
	elseif command == "Settings" then
		openSettings(true)
		return true
	elseif command == "Select" then
		selectLoadout(tonumber(arg) or 1)
		return data.Selected
	elseif command == "Weapons" then
		-- (2026-10-13) { Category? , ItemId?, SkinId? } on the Weapons screen; returns its Inspect
		local binder = weaponsUi.Binder
		if binder == nil then
			return nil
		end
		local args = if type(arg) == "table" then arg else {}
		if type(args.Category) == "string" then
			binder:SetCategory(args.Category)
		end
		if type(args.ItemId) == "string" then
			binder:Select(args.ItemId, args.SkinId)
		end
		return binder:Inspect()
	elseif command == "ShopSelect" then
		if shopBinder ~= nil then
			shopBinder:Select(arg.ItemId, arg.SkinId)
			return shopBinder:Inspect()
		end
		return nil
	end
	local handled, result = showroomCommand(command, arg) -- (weapon showroom)
	if handled then
		return result
	end
	error("LobbyController.DevBridge: unknown command " .. tostring(command), 2)
end

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "DevBridge"
	bridge.OnInvoke = devCommand
	bridge.Parent = script
end

------------------------------------------------------------------------------------------------
-- Boot
------------------------------------------------------------------------------------------------

-- Binds the lobby's screens and then the showroom's. (2026-10-08) A screen whose wait runs out is no longer skipped:
-- LateScreens binds it once UiScreens has it (UiScreens.Bound / Ready) and catchUp gives it what it missed. The
-- binders and catchUp are locals here because LobbyController's top level is at Luau's 200-local limit.
local function bindScreens()
	local binders: Binders = {}

	binders[Keys.UiScreens.LobbyScreen] = function(lobbyGui: ScreenGui)
		-- the lobby's settings button wears a close button's art: the loadout screen's (Group 326) or the shop's (Group
		-- 317). Since Group 364 the shop has a BACK button as well, and the lobby template carries its own
		-- LobbySettingsBtn (LobbyScreen uses it as it is): these are fallbacks for older templates
		local shopGui = UiScreens:Get(Keys.UiScreens.WeaponShopScreen)
		local closeArt = if shopGui ~= nil then Common.find(shopGui, "Screen.CloseBtn") else nil
		lobbyBinder = LobbyScreen.new(lobbyGui, {
			Open = function(screen: string): any
				-- (2026-11-11, Update List D1 / D2) the top bar's News: UpdateListController opens it (false: it didn't)
				if screen == "UpdateList" then
					return LobbyController.openUpdateList("TopBar")
				end
				-- (2026-10-29, Lobby Minimal) Shop / Pass -> the coming-soon frame (LobbyController.soonRoute)
				dispatch({ Kind = "Open", Screen = LobbyController.soonRoute(screen) :: any })
				return nil
			end,
			Deploy = deploy,
			Settings = function()
				openSettings(true)
			end,
			Soon = soon,
			Vote = reopenVote, -- (Chat 43)
			-- (2026-10-19, LobbyHUDNew build) the HUD asks before opening a screen that may not be there (Gamemodes,
			-- Pass: "Soon!" instead), and steps back while the Equip frame is open over the lobby (PLAN M13)
			Has = function(screen: string): boolean
				-- (2026-11-11, Update List D1 / D23) also its controller on and an update in the log ("Soon!" otherwise)
				if screen == "UpdateList" then
					return LobbyController.updateListReady()
				end
				local name = LobbyFlow.ScreenNames[screen]
				return name ~= nil and UiScreens:Get(name) ~= nil
			end,
			Focus = function(): boolean
				return UiScreens:IsShown(Keys.UiScreens.EquipScreen)
			end,
			-- (2026-10-20, matchmaking build; reference/matchmaking/PLAN.md §6 D1, code_map/BACKEND.md §E4) what SPAWN does:
			-- the lobby gui's attribute SpawnAction = "Matchmaking" (the SPAWN test) opens the Gamemodes screen; "Deploy" or
			-- none = today's Equip frame + deploy (the rollback). LobbyController:Spawn({ Direct = true }) deploys anyway.
			SpawnAction = function(): string
				local direct = LobbyController.SpawnDirectAt
				if direct ~= nil and os.clock() - direct < 1 then
					LobbyController.SpawnDirectAt = nil
					return "Deploy"
				end
				return if lobbyGui:GetAttribute("SpawnAction") == "Matchmaking" then "Matchmaking" else "Deploy"
			end,
		}, if closeArt ~= nil and closeArt:IsA("GuiButton") then closeArt else nil);
		(lobbyBinder :: LobbyScreen.Binder):SetCurrency(data.Coins, nil)
		if (lobbyBinder :: any).SetOwned ~= nil then
			(lobbyBinder :: any):SetOwned(data.Owned) -- (Lobby HUD) the Loadout badge's baseline
		end
	end

	-- (2026-10-13) the WEAPONS screen (the loadouts and the editor in one)
	binders[Keys.UiScreens.WeaponsScreen] = function(weaponsGui: ScreenGui)
		-- (2026-10-13, review) contained: a broken (temporary) frame or a missing config leaves the lobby running
		local ok, problem = pcall(function()
			local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
			local function config(name: string): any
				local module = Config:WaitForChild(name, 10)
				if module == nil or not module:IsA("ModuleScript") then
					error("ReplicatedStorage.Shared.Config." .. name .. " is missing")
				end
				return require(module) :: any
			end
			local ctx = {
				Catalog = catalog,
				Skins = (ItemCatalog :: any).Skins,
				Weapons = weapons,
				Stats = STATS,
				WeaponStats = WeaponStats,
				Passives = config("PassiveConfig"),
				Rarity = config("Rarity"),
				Crates = config("CrateConfig").ById,
				Bundles = BundleCatalog.Bundles,
				SpecialConfig = config("SpecialConfig"),
			}
			weaponsUi.Ctx = ctx
			local function edit(itemId: string, skinId: string?)
				local index = data.Selected
				local base = data.Loadouts[index] or LoadoutRules.Default
				local item = catalog[itemId]
				if type(item) == "table" and item.Kind == "Special" then
					editLoadout(index, LoadoutRules.withSpecial(base, itemId))
					return
				end
				local slot = LoadoutRules.slotOf(itemId, WeaponConfig.Weapons :: any)
				if slot == nil and type(item) == "table" and type(item.Arsenal) == "table" then
					slot = item.Arsenal.Slot
				end
				if slot == nil then
					return
				end
				editLoadout(index, LoadoutRules.withItem(base, slot, itemId, skinId))
			end
			weaponsUi.Binder = WeaponsScreen.new(weaponsGui, ctx, {
				Equip = edit,
				Buy = buy,
				SelectLoadout = selectLoadout,
				SetPassives = function(itemId: string, list: { string })
					if not profileReady() then
						return
					end
					weaponsUi.Passives[itemId] = { List = table.clone(list), Until = os.clock() + OVERLAY_TIME + SAVE_SPACING * 2 }
					weaponsUi.PassiveSends[itemId] = table.clone(list)
					rebuildData()
					refreshScreens()
				end,
				MarkSeen = function(keys: { string })
					local added = false
					for _, key in keys do
						if not weaponsUi.Seen[key] and not (data.Seen or {})[key] then
							weaponsUi.Seen[key] = true
							table.insert(weaponsUi.SeenQueue, key)
							added = true
						end
					end
					if added then
						rebuildData()
						refreshScreens()
					end
				end,
				Bundle = function(_itemId: string)
					local entry = showroomEntry
					if entry == nil or not entry("Skins") then
						overlayNotice("No bundle with this skin is on sale right now", "Error")
					end
				end,
				Soon = soon,
				-- (2026-10-30, Lobby Minimal W3; reference/lobby_minimal/build/lead/CHANGES.md) a skin worn per gun: the
				-- server keeps SkinByGun and every loadout slot holding the gun; WearSkinResult answers on Notify
				WearSkin = function(itemId: string, skinId: string)
					if not profileReady() then
						loadoutNotice(PURCHASE_REASONS.NotLoaded)
						return
					end
					-- (2026-11-12, audit client_ui_lobby#13) queued (one a second, the latest pick wins); back to the
					-- skin just sent = nothing to send
					if weaponsUi.SkinSent[itemId] == skinId then
						weaponsUi.SkinSends[itemId] = nil
						return
					end
					weaponsUi.SkinSends[itemId] = skinId
				end,
				-- (2026-11-08, the reworked Weapons frame) FAVORITE: saved per gun in the profile (data.Favorites)
				Favorite = function(itemId: string, on: boolean)
					if profileReady() then
						weaponsUi.FavoriteSends[itemId] = on -- (audit client_ui_lobby#13) queued, 1 a second, latest wins
					end
				end,
				-- (2026-10-15, InkShot Loadout D13) PREVIEW: the showroom with this one item in try-out mode (no bundle);
				-- leaving it (BACK / Backspace / Esc / B) comes back to this screen as it was, without the open wipe
				Preview = function(itemId: string, skinId: string?)
					if cardOpen or roomOpen then
						return
					end
					local request = Showroom.tryOutBundle(itemId, skinId, Common.itemName(itemId, catalog))
					if request == nil then
						overlayNotice("This can't be previewed", "Error")
					elseif not openRoom(request :: any, 1, nil) then
						overlayNotice("The preview room isn't ready yet", "Error")
					end
				end,
				Back = function()
					dispatch({ Kind = "Back" })
				end,
			});
			(weaponsUi.Binder :: WeaponsScreen.Binder):SetInkColor(Common.LobbyInk)
		end)
		if not ok then
			weaponsUi.Binder, weaponsUi.Ctx = nil, nil
			log:Warn("the Weapons screen failed to bind (the lobby carries on without it): %s", tostring(problem))
		end
	end

	binders[Keys.UiScreens.WeaponShopScreen] = function(shopGui: ScreenGui)
		shopBinder = WeaponShopScreen.new(shopGui, {
			Weapons = weapons,
			Catalog = catalog,
			Pricing = PRICING,
			SortOrder = sortOrder,
			Stats = STATS,
		}, {
			Equip = equip,
			Buy = buy,
			Soon = soon,
			Back = function()
				dispatch({ Kind = "Back" })
			end,
		})
	end

	--[[
		(2026-10-08) A screen bound after its wait ran out (a slow client boot) gets what its binder missed: the
		lobby's chest button and key hints, the showroom HUD's device (refreshDevice), the profile's numbers and the
		store's buttons (refreshScreens). The screen the flow already shows (UiScreens refused it while unbound) shows
		now, filled, selected and with its entrance (showScreen); a lobby under the deploy splatter leaves again.
		Before the lobby starts there is nothing to show: its first presentation shows the screen.
	]]
	local function catchUp(name: string, gui: ScreenGui)
		if name == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
			buildLobbyEntry(gui)
		end
		local plan = LateScreens.catchUp(name, {
			Started = started,
			Shown = shownScreen,
			RoomOpen = roomOpen,
			Exiting = splatter ~= nil,
		})
		if plan.Show then
			shownScreen = nil -- showScreen runs again for it (apply)
		end
		refreshScreens()
		refreshDevice() -- the key hints and the HUD's device; apply(true) once started
		if plan.Exit and lobbyBinder ~= nil then
			lobbyBinder:PlayExit()
		end
		log:Info("%s bound late%s", name, if plan.Show then " (shown now)" else "")
	end

	local tracker = LateScreens.new(UiScreens, {
		Bind = function(name: string, gui: ScreenGui)
			local bind = binders[name]
			if bind ~= nil then
				bind(gui)
				catchUp(name, gui)
			end
		end,
		Missing = function(name: string)
			log:Warn("%s is not available; that part of the lobby is off", name)
		end,
	})
	lateScreens = tracker
	-- the lobby's own three first, all waited for, then bound in this order (the lobby's settings button looks at the
	-- other screens)
	local order = {
		Keys.UiScreens.LobbyScreen,
		Keys.UiScreens.WeaponsScreen,
		Keys.UiScreens.WeaponShopScreen,
	}
	local guis: { [string]: ScreenGui } = {}
	for i, name in order do
		-- (audit 2026-11-14, round 6, client_ui_lobby#26) StartEarly (this ModuleScript's attribute; unset = the order
		-- above): the lobby starts once LobbyScreen is bound; the rest are waited for and bound behind it in their own
		-- thread, each one bound after the start through catchUp (the late-screen path), so a slow Weapons / shop / card
		-- / HUD bind no longer holds SPAWN and the keys. Without a LobbyScreen in time: the order above.
		if i == 2 and guis[order[1]] ~= nil and script:GetAttribute("StartEarly") == true then
			local lobbyGui = guis[order[1]]
			binders[order[1]](lobbyGui)
			task.spawn(function()
				for k = 2, #order do
					local rest = order[k]
					local restGui = tracker:Wait(rest)
					if restGui ~= nil then
						binders[rest](restGui)
						if started then
							catchUp(rest, restGui)
						end
					end
				end
				bindShowroomScreens(tracker, lobbyGui, binders) -- (weapon showroom)
				if started then
					refreshScreens()
					refreshDevice()
				end
				tracker:Watch()
				for _, late in tracker:GetLate() do
					log:Warn("%s is not bound yet (UiScreens is still binding); it binds when it appears", late)
				end
				log:Info("lobby screens bound behind the early start (StartEarly)")
			end)
			return
		end
		local gui = tracker:Wait(name)
		if gui ~= nil then
			guis[name] = gui
		end
	end
	for _, name in order do
		local gui = guis[name]
		if gui ~= nil then
			binders[name](gui)
		end
	end
	bindShowroomScreens(tracker, guis[Keys.UiScreens.LobbyScreen], binders) -- (weapon showroom)
	-- (2026-10-08) the screens whose wait ran out bind once UiScreens has them (UiScreens.Bound / Ready)
	tracker:Watch()
	for _, name in tracker:GetLate() do
		log:Warn("%s is not bound yet (UiScreens is still binding); it binds when it appears", name)
	end
end

function LobbyController:Init()
	if not enabled then
		return
	end
	local function listen(name: string, handler: (any) -> ())
		local ok, connection = pcall(Net.Client.On, name, handler)
		if ok then
			table.insert(connections, connection)
		else
			log:Warn("cannot listen to %s: %s", name, tostring(connection))
		end
	end
	listen("PlayerDataSync", onProfile)
	listen("RotationStateChanged", onRotation)
	listen("Notify", onNotify)
end

function LobbyController:Start()
	if not enabled then
		return
	end
	local player = localPlayer()
	if player ~= nil then
		table.insert(connections, player:GetAttributeChangedSignal(Keys.PlayerAttributes.Deployed):Connect(function()
			dispatch({ Kind = "Deployed", Value = computeDeployed() })
		end))
		-- (2026-10-21, DeathScreenFinal D10) the leave cover's hold (computeDeployed): its end, or its time running out,
		-- dispatches the Deployed state again
		table.insert(connections, player:GetAttributeChangedSignal("LeaveCover"):Connect(function()
			dispatch({ Kind = "Deployed", Value = computeDeployed() })
			local hold = (player :: Player):GetAttribute("LeaveCover")
			if type(hold) == "number" then
				task.delay(math.max(0, hold - os.clock()) + 0.05, function()
					dispatch({ Kind = "Deployed", Value = computeDeployed() })
				end)
			end
		end))
		table.insert(connections, player:GetAttributeChangedSignal(Keys.PlayerAttributes.LoadoutIndex):Connect(function()
			rebuildData()
			refreshScreens()
		end))
	end
	table.insert(connections, InputController.DeviceChanged:Connect(function()
		refreshDevice()
	end))
	-- the results screen's LOBBY button (Chat 34's MatchHud fires it)
	local mainMenu = (UIController :: any).MainMenuRequested -- created in UIController:Init (before this Start)
	if mainMenu ~= nil then
		table.insert(connections, mainMenu:Connect(function()
			dispatch({ Kind = "LobbyRequested" })
		end))
	end
	table.insert(connections, GuiService.MenuOpened:Connect(function()
		-- gamepad Start opens Roblox's menu; the settings panel waits underneath (WAVE_H §4.8)
		if device == "Gamepad" and flow.Deploy == "Idle" and not cardOpen and not roomOpen then
			openSettings(false)
		end
	end))
	-- (2026-10-12, lobby plate) the walkable plate: LobbyWalk wraps LobbyView (the pedestal shot while there is no plate)
	view = require(script.LobbyWalk).new({ CharacterVisualController = CharacterVisualController, CameraController = CameraController })
	-- (weapon showroom) the room: it suspends the lobby view while open and gives it back on close
	local room = Showroom.new({ View = view, CharacterVisualController = CharacterVisualController, CameraController = CameraController })
	showroom = room
	table.insert(connections, room.Changed:Connect(function(state: Showroom.State)
		if hudBinder ~= nil and roomOpen then
			hudBinder:SetState(state)
		end
	end))
	table.insert(connections, room.ExitRequested:Connect(function()
		local picker = giftPicker
		if picker ~= nil and picker:IsOpen() then
			picker:Close() -- Esc / B close the gift picker before the room
			return
		end
		closeRoom(true)
	end))
	-- (weekly quests, client helper 2026-10-10) a paid quest's coins stay off the coin counter until its eruption lands
	-- (ProfileAdapter.applyHold, QuestController.QuestEvents): when the hold changes the counter counts them in
	local questHold = ProfileAdapter.HoldChanged
	if questHold ~= nil then
		table.insert(connections, questHold:Connect(function()
			ProfileAdapter.applyHold(synced)
			rebuildData()
			refreshScreens()
		end))
	end
	installDevBridge()
	-- (2026-10-10, loading screen) feature-detected: the join's loading screen holds the entrance, the card and SPAWN
	-- until it reveals the lobby; the entrance then plays during its crossfade
	local okLoading, loadingError = pcall(function()
		local module = game:GetService("ReplicatedFirst"):FindFirstChild("LoadingScreen")
		local loading = if module ~= nil and module:IsA("ModuleScript") then (require(module) :: any) else nil
		if loading == nil then
			return
		end
		-- (2026-10-20, matchmaking build, for the teleport session's Studio trip) a later screen (the Return screen after a
		-- match) holds the lobby too: LoadingScreen.Started (feature-detected) re-arms this gate, so the lobby's entrance
		-- plays at that screen's reveal as well
		local startedSignal = loading.Started
		if startedSignal ~= nil then
			table.insert(connections, startedSignal:Connect(function()
				local ok, holding = pcall(loading.IsHolding)
				if ok and holding == true then
					LobbyController.Loading = loading
					-- (2026-10-21, for the teleport session's Studio-trip Return: Quit / match over / failure) a lobby already
					-- presented when this screen starts (Deployed -> false lands before the Return screen covers) plays its
					-- exit unseen under the opaque screen and owes its entrance: the full opening (M1) at this reveal
					if shownScreen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
						local binder: any = lobbyBinder
						pcall(function()
							binder:PlayExit()
						end)
						LobbyController.IntroOwed = true
					end
				end
			end))
		end
		local holdingNow = loading.IsHolding()
		if not holdingNow and startedSignal == nil then
			return
		end
		if holdingNow then
			LobbyController.Loading = loading
		end
		table.insert(connections, loading.Revealing:Connect(function()
			if LobbyController.IntroOwed and shownScreen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
				lobbyBinder:PlayIntro()
				lobbyIntroAt = os.clock()
			end
			LobbyController.IntroOwed = false
			apply(true)
		end))
		table.insert(connections, loading.Done:Connect(function()
			LobbyController.Loading = nil
			apply(true)
		end))
	end)
	if not okLoading then
		log:Warn("loading screen gate off: %s", tostring(loadingError))
	end
	task.spawn(function()
		bindScreens()
		started = true
		flow.Deployed = computeDeployed()
		LobbyFlow.handle(flow, { Kind = "Ready" })
		bindInput()
		refreshDevice()
		table.insert(connections, RunService.RenderStepped:Connect(PerfProbe.Wrap("LobbyController", step)))
		LobbyController.WireInventoryBadge() -- (2026-10-13, Inventory build)
		LobbyController.WireShopBadge() -- (2026-11-04, Shop build D18)
		LobbyController.WirePassBadge() -- (2026-11-04, Missions build D18)
		log:Info("lobby ready (deployed %s, profile %s)", tostring(flow.Deployed), data.Source)
	end)
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function LobbyController:IsInLobby(): boolean
	local p = presented
	return p ~= nil and p.Lobby
end

function LobbyController:GetScreen(): string?
	return shownScreen
end

function LobbyController:GetData(): LobbyData
	return data
end

function LobbyController:OpenSettings()
	openSettings(true)
end

--[[
	(2026-10-13, Inventory build; reference/inventory/build) the Inventory lives in its own controller
	(Controllers.InventoryController, which requires this module lazily): these are its ways in and out of the lobby
	flow, the hotbar badge it drives, and a contained call into it (no new top-level locals: 194/200).
]]
function LobbyController:OpenScreen(screen: string, opts: { Wipe: boolean? }?): boolean
	-- (2026-11-11, Update List D14 / M14) opts.Wipe = false: this open plays no SPAWN wipe (showScreen reads NoWipeOpen)
	local route = LobbyController.soonRoute(screen)
	LobbyController.NoWipeOpen = if type(opts) == "table" and opts.Wipe == false then LobbyFlow.ScreenNames[route] else nil
	local ok, changed = pcall(dispatch, { Kind = "Open", Screen = route :: any })
	LobbyController.NoWipeOpen = nil
	if not ok then
		error(changed, 0)
	end
	return changed == true
end

--[[
	(2026-11-11, Update List build D1 / D2 / D14 / D22 / D23; reference/update_list/PLAN.md section 8, build/ul-lobby/CHANGES.md)
	The top bar's News button opens the Update List: Controllers.UpdateListController (required lazily, so the lobby never
	depends on it) opens the flow's "UpdateList" route, a Menu screen like Party (the SPAWN wipe from the top bar, none
	for the join's pop: OpenScreen(screen, { Wipe = false })). Has("UpdateList") is false (= the top bar's "Soon!") while
	its screen isn't bound, the controller is missing or its Enabled attribute is false, or UpdateLogModel.latest() is 0
	(D23: never an empty screen). The join's pop (D14) goes first through the bundle card's gate
	(MonetizationPackScreen.updateListDecision); the card waits while the Update List is open or still owed
	(PopContext.UpdateList). Module fields, not locals (the top level is at the 200-local limit).
]]
LobbyController.UpdateListPop =
	{ Pending = true, Tries = 0, MaxTries = 12, Reason = "", Result = "", Warned = false, ProfileAt = -1, Settle = 0.5 }

-- Controllers.UpdateListController (nil: not there, or it failed to load)
function LobbyController.updateListController(): any
	local ok, controller = pcall(function(): any
		local module = script.Parent:FindFirstChild("UpdateListController")
		return if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
	end)
	return if ok then controller else nil
end

-- the controller is there and switched on (its Enabled attribute: false = News says "Soon!" again)
function LobbyController.updateListOn(): boolean
	local module = script.Parent:FindFirstChild("UpdateListController")
	return module ~= nil and module:IsA("ModuleScript") and module:GetAttribute("Enabled") ~= false
end

-- the newest Update in Shared.Config.UpdateLog (UpdateLogModel.latest(); 0: no valid block, or no model)
function LobbyController.updateListLatest(): number
	local ok, latest = pcall(function(): any
		local module = ReplicatedStorage.Shared:FindFirstChild("UpdateLogModel")
		return if module ~= nil and module:IsA("ModuleScript") then (require(module) :: any).latest() else 0
	end)
	return if ok and type(latest) == "number" then latest else 0
end

-- the Update List may open: its route and bound screen, the controller on, an update in the log
function LobbyController.updateListReady(): boolean
	local name = LobbyFlow.ScreenNames.UpdateList
	return name ~= nil
		and UiScreens:Get(name) ~= nil
		and LobbyController.updateListOn()
		and LobbyController.updateListLatest() > 0
end

-- opens it through its controller (Source "TopBar": the SPAWN wipe; "Join": none); false = not opened
function LobbyController.openUpdateList(source: string): boolean
	if not LobbyController.updateListReady() then
		return false
	end
	local controller = LobbyController.updateListController()
	if controller == nil or type(controller.Open) ~= "function" then
		return false
	end
	local ok, opened = pcall(controller.Open, controller, { Source = source })
	if not ok then
		log:Warn("UpdateListController:Open failed: %s", tostring(opened))
	end
	return ok and opened ~= false
end

-- (D14) one popup poll (stepShowroom, every POPUP_POLL s) while this join's Update List pop or bundle card is owed: the
-- Update List decides first (once per new update, the card's gate); true while it is open or still owed (the card waits)
function LobbyController.updateListStep(now: number, contextOf: (number) -> any, cardPending: boolean): boolean
	local pop = LobbyController.UpdateListPop
	if not pop.Pending and not cardPending then
		return false
	end
	local controller = LobbyController.updateListController()
	if pop.Pending then
		local ctx = contextOf(now)
		-- ShouldAutoOpen() answers false until the profile (its LastSeenUpdate setting) is in, so the gate's Known is this
		-- client's profile (not the store's catalog), and only once it has been here for a moment (Settle s)
		if pop.ProfileAt < 0 and synced.Source ~= "None" then
			pop.ProfileAt = now
		end
		local name = LobbyFlow.ScreenNames.UpdateList
		local gate: MonetizationPackScreen.UpdateListContext = {
			Pending = true,
			InLobby = ctx.InLobby == true,
			LobbyScreen = ctx.LobbyScreen == true,
			Busy = ctx.Busy == true,
			IntroDone = ctx.IntroDone == true,
			Known = pop.ProfileAt >= 0 and now - pop.ProfileAt >= pop.Settle,
			Waited = tonumber(ctx.Waited) or 0,
			TripBack = ctx.TripBack,
			Controller = controller ~= nil and LobbyController.updateListOn(),
			Bound = name ~= nil and UiScreens:Get(name) ~= nil,
			Latest = LobbyController.updateListLatest(),
			Wanted = true,
		}
		-- ask the controller (it reads LastSeenUpdate) only once everything else says Show
		if MonetizationPackScreen.updateListReason(gate) == "Show" then
			local ok, wanted = pcall(function(): any
				return controller:ShouldAutoOpen()
			end)
			gate.Wanted = ok and wanted == true
		end
		local reason = MonetizationPackScreen.updateListReason(gate)
		local decision = MonetizationPackScreen.updateListDecision(gate)
		pop.Reason = reason
		if decision == "Show" then
			if LobbyController.openUpdateList("Join") then
				pop.Pending, pop.Result = false, "Shown"
				log:Info("join Update List opened (Update %s)", tostring(gate.Latest))
			else
				pop.Tries += 1
				if pop.Tries >= pop.MaxTries then
					pop.Pending, pop.Result = false, "OpenFailed"
					log:Info("join Update List skipped (OpenFailed)")
				end
			end
		elseif decision == "Skip" then
			pop.Pending, pop.Result = false, reason
			log:Info("join Update List skipped (%s)", reason)
		end
	end
	if pop.Pending then
		return true
	end
	if controller ~= nil and type(controller.IsOpen) == "function" then
		local ok, open = pcall(controller.IsOpen, controller)
		return ok and open == true
	end
	return false
end

-- stepShowroom's call: updateListStep in a pcall, so a broken or rolled-back piece never stops the bundle card (warned once)
function LobbyController.updateListPoll(now: number, contextOf: (number) -> any, cardPending: boolean): boolean
	local ok, busy = pcall(LobbyController.updateListStep, now, contextOf, cardPending)
	if not ok then
		local pop = LobbyController.UpdateListPop
		if not pop.Warned then
			pop.Warned = true
			log:Warn("Update List join pop failed: %s", tostring(busy))
		end
		return false
	end
	return busy == true
end

--[[
	(2026-10-29, Lobby Minimal S1-S5; reference/lobby_minimal/build/lead/CHANGES.md) Shop and Pass are "coming soon":
	while Shared.Config.MinimalStyle's LobbyStyle is "Minimal" and the Pass screen has its minimal frame, both open the
	Pass screen (PassController.SoonMinimal) with the gui attribute Topic = "Shop" | "Pass". Otherwise today's screens
	(the bundle shop, this week's quests). Module fields, not locals (194 / 200 top-level locals).
]]
function LobbyController.minimalSoon(): boolean
	local ok, on = pcall(function(): boolean
		local style = require(ReplicatedStorage.Shared.Config.MinimalStyle) :: any
		local gui = UiScreens:Get(Keys.UiScreens.PassScreen)
		return style.isMinimal() == true and gui ~= nil and gui:FindFirstChild("Minimal") ~= nil
	end)
	return ok and on == true
end

--[[
	(2026-11-04, Shop build D1; reference/shop/build/CONTRACT.md) the SHOP tab opens the Final Shop while the live
	WeaponShopScreen template is the Final design (gui attribute Version = "ShopFinal"); the Group 364 template (the
	rollback) brings the coming-soon route back. Module fields, not locals (194 / 200 top-level locals).
]]
function LobbyController.shopFinal(): boolean
	local ok, final = pcall(function(): boolean
		local gui = UiScreens:Get(Keys.UiScreens.WeaponShopScreen)
		-- (a Final Shop whose binder failed has the gui attribute BindError: the coming-soon route again)
		-- (Shop v2, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.1) the two-screen page "ShopPage" counts too
		local version = if gui ~= nil then gui:GetAttribute("Version") else nil
		return gui ~= nil and (version == "ShopFinal" or version == "ShopPage") and gui:GetAttribute("BindError") == nil
	end)
	return ok and final == true
end

-- (Shop v2, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7) the name of a gift from the Shop page for the recipient's
-- toast: a skin ("Golden Carp skin") or a pack ("3,000 Gems"). Module field, not a local (the 200-local limit).
function LobbyController.shopGiftName(kind: string, id: string): string?
	local ok, name = pcall(function(): string?
		local config = game:GetService("ReplicatedStorage").Shared.Config
		if kind == "Deal" then
			local items = require(config.ItemCatalog) :: any
			local skin = if type(items.Skins) == "table" then items.Skins[id] else nil
			return if type(skin) == "table" and type(skin.DisplayName) == "string" then skin.DisplayName .. " skin" else nil
		elseif kind == "Pack" then
			local shop = require(config.ShopCatalog) :: any
			local pack = if type(shop.pack) == "function" then shop.pack(id) else nil
			if type(pack) ~= "table" then
				return nil
			end
			local amount = pack.Coins or pack.Gems or pack.Amount
			if type(amount) == "number" then
				local text = tostring(math.floor(amount))
				while true do
					local nextText, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
					text = nextText
					if count == 0 then
						break
					end
				end
				return text .. (if pack.Coins ~= nil or pack.Currency == "Coins" then " Coins" else " Gems")
			end
			return if type(pack.Name) == "string" then pack.Name else nil
		end
		return nil
	end)
	return if ok then name else nil
end

function LobbyController.soonRoute(screen: string): string
	if screen == "Shop" and LobbyController.shopFinal() then
		return screen
	end
	-- (2026-11-04, Missions build D1; reference/missions/build/CONTRACT.md §1) PASS opens Missions when PassScreen has its
	-- Missions frame: the coming-soon frame steps aside BEFORE UiScreens:Show, so the open wipe plays (E1)
	if screen == "Pass" then
		local gui = UiScreens:Get(Keys.UiScreens.PassScreen)
		local missions = if gui ~= nil then gui:FindFirstChild("Missions") else nil
		if gui ~= nil and missions ~= nil and missions:IsA("GuiObject") then
			gui:SetAttribute("Topic", "Pass")
			local minimal = gui:FindFirstChild("Minimal")
			if minimal ~= nil and minimal:IsA("GuiObject") then
				minimal.Visible = false
			end
			missions.Visible = true
			return "Pass"
		end
	end
	if (screen == "Shop" or screen == "Pass") and LobbyController.minimalSoon() then
		local gui = UiScreens:Get(Keys.UiScreens.PassScreen)
		if gui ~= nil then
			gui:SetAttribute("Topic", screen)
			-- (2026-11-04, Missions build) the coming-soon frame shows for its topic; a Missions frame steps aside
			local minimal = gui:FindFirstChild("Minimal")
			if minimal ~= nil and minimal:IsA("GuiObject") then
				minimal.Visible = true
			end
			local missions = gui:FindFirstChild("Missions")
			if missions ~= nil and missions:IsA("GuiObject") then
				missions.Visible = false
			end
		end
		return "Pass"
	end
	return screen
end

function LobbyController:Back(): boolean
	return dispatch({ Kind = "Back" }) == true
end

--[[
	(2026-10-19, LobbyHUDNew build; reference/lobby_hud_new/build/CONTRACT.md) the Gamemodes screen's Join: back to the
	lobby screen, then its SPAWN is pressed exactly as a click presses it (the Equip frame opens first; between rounds
	the press queues). true = pressed (the lobby is up and has a SPAWN).
	(2026-10-20, matchmaking build; code_map/BACKEND.md §E4) options.Direct = true: that press deploys even while the
	lobby's SpawnAction is "Matchmaking" (the SPAWN test opens the Gamemodes screen instead).
]]
function LobbyController:Spawn(options: { Direct: boolean? }?): boolean
	local p = presented
	if p == nil or not p.Lobby or lobbyBinder == nil then
		return false
	end
	if #flow.Stack > 1 then
		dispatch({ Kind = "Open", Screen = "Lobby" })
	end
	local spawn = (lobbyBinder :: LobbyScreen.Binder).Spawn
	if spawn == nil then
		return false
	end
	-- (2026-10-20) read and cleared by the lobby's SpawnAction action (a field, not a local: 194 / 200 top-level locals)
	LobbyController.SpawnDirectAt = if options ~= nil and options.Direct == true then os.clock() else nil
	task.defer(function()
		if spawn.Parent ~= nil then
			UiFx.Activate(spawn)
		end
	end)
	return true
end

function LobbyController.InventoryCall(method: string, ...: any): any
	local module = script.Parent:FindFirstChild("InventoryController")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(function(...)
		local inventory = require(module) :: any
		local fn = inventory[method]
		if type(fn) ~= "function" then
			return nil
		end
		return fn(inventory, ...)
	end, ...)
	if not ok then
		log:Warn("InventoryController:%s failed: %s", method, tostring(result))
		return nil
	end
	return result
end

-- The hotbar's Inventory badge = unopened crates + new consumables (InventoryController.BadgeChanged).
function LobbyController.WireInventoryBadge()
	local module = script.Parent:FindFirstChild("InventoryController")
	if module == nil or not module:IsA("ModuleScript") then
		return
	end
	local ok, inventory = pcall(require, module)
	if not ok or type(inventory) ~= "table" or (inventory :: any).BadgeChanged == nil then
		return
	end
	local function apply(count: number?)
		local binder = lobbyBinder :: any
		if binder ~= nil and type(binder.SetBadge) == "function" then
			local n = count or LobbyController.InventoryCall("GetBadge") or 0
			pcall(binder.SetBadge, binder, "Inventory", n)
		end
	end
	local connected, connection = pcall(function()
		return (inventory :: any).BadgeChanged:Connect(apply)
	end)
	if connected and connection ~= nil then
		table.insert(connections, connection)
	end
	apply(nil)
end

-- (2026-11-04, Shop build D18; reference/shop/build/CONTRACT.md §4.6) the hotbar's SHOP badge on the Final Shop = deals new
-- since the last visit (ShopController.BadgeChanged / :GetBadge()); refreshLobbyEntry reads LobbyController.ShopBadge.
-- No ShopController (or the Group 364 template live): nothing changes.
function LobbyController.WireShopBadge()
	local module = script.Parent:FindFirstChild("ShopController")
	if module == nil or not module:IsA("ModuleScript") then
		return
	end
	local ok, shop = pcall(require, module)
	if not ok or type(shop) ~= "table" then
		return
	end
	local function apply(count: number?)
		local n = count
		if n == nil and type((shop :: any).GetBadge) == "function" then
			local okCount, value = pcall((shop :: any).GetBadge, shop)
			n = if okCount then tonumber(value) else nil
		end
		(LobbyController :: any).ShopBadge = n or 0
		local binder = lobbyBinder :: any
		if binder ~= nil and type(binder.SetBadge) == "function" and LobbyController.shopFinal() then
			pcall(binder.SetBadge, binder, "Shop", n or 0)
		end
	end
	local changed = (shop :: any).BadgeChanged
	if changed ~= nil then
		local connected, connection = pcall(function()
			return changed:Connect(apply)
		end)
		if connected and connection ~= nil then
			table.insert(connections, connection)
		end
	end
	apply(nil)
end

--[[
	(2026-11-04, Shop build D8; reference/shop/build/CONTRACT.md §4.6) the Shop's Inspect (ShopController:InspectItem): the
	showroom over the shown screen, on a bundle (request.BundleId: the bundle room with its buy / gift buttons) or on one item
	(request.ItemId [+ SkinId, Name]: a try-out, as the Weapons screen's PREVIEW, Showroom.tryOutBundle). Leaving it comes
	back to the Shop as it was, never to the bundle card (closeRoom reads LobbyController.RoomFromShop). true = it opens.
]]
function LobbyController:OpenShowroom(request: { [string]: any }): boolean
	if type(request) ~= "table" or cardOpen or roomOpen then
		return false
	end
	local target: any = nil
	if type(request.BundleId) == "string" then
		target = BundleCatalog.get(request.BundleId)
	elseif type(request.ItemId) == "string" then
		local name = if type(request.Name) == "string" then request.Name else Common.itemName(request.ItemId, catalog)
		target = Showroom.tryOutBundle(request.ItemId, if type(request.SkinId) == "string" then request.SkinId else nil, name)
	end
	if target == nil then
		return false
	end
	(LobbyController :: any).RoomFromShop = true
	local index = if type(request.Index) == "number" then request.Index else nil
	if not openRoom(target, index, if type(request.Mode) == "string" then request.Mode else nil) then
		(LobbyController :: any).RoomFromShop = nil
		return false
	end
	return true
end

--[[
	(2026-11-04, Missions build; reference/missions/build/CONTRACT.md §6, ms-screen) PassController's Missions calls:
	"CycleTab" (Q / E, LB / RB on the Pass screen) and "HandleBack" (B / Backspace: Missions plays its close, M9, then
	goes Back itself; true = handled). nil when PassController or the method is missing. Module fields, not locals
	(194 / 200 top-level locals).
]]
function LobbyController.PassCall(method: string, ...: any): any
	local module = script.Parent:FindFirstChild("PassController")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, pass = pcall(require, module)
	if not ok or type(pass) ~= "table" or type((pass :: any)[method]) ~= "function" then
		return nil
	end
	local okCall, result = pcall((pass :: any)[method], pass, ...)
	return if okCall then result else nil
end

--[[
	(2026-11-13, Gamemode Selector build; reference/gamemode_selector/build/CONTRACT.md §6) GamemodesController's calls:
	"HandleBack" (B / Backspace on the selector: its close plays, then it goes Back itself; true = handled). nil when
	GamemodesController or the method is missing (the Minimal / InkShot binders answer false: go Back now).
]]
function LobbyController.GamemodesCall(method: string, ...: any): any
	local module = script.Parent:FindFirstChild("GamemodesController")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, gm = pcall(require, module)
	if not ok or type(gm) ~= "table" or type((gm :: any)[method]) ~= "function" then
		return nil
	end
	local okCall, result = pcall((gm :: any)[method], gm, ...)
	return if okCall then result else nil
end

-- (2026-11-04, Missions build D18) the hotbar's PASS badge = what can be claimed in Missions
-- (MissionsController:ClaimableCount(): finished daily + special rows not claimed, + reached track tiers), refreshed on
-- MissionsController.Changed; refreshLobbyEntry leaves it alone. Only while PassScreen is the Missions design (it has a
-- Missions frame); no MissionsController: nothing changes.
function LobbyController.WirePassBadge()
	local module = script.Parent:FindFirstChild("MissionsController")
	if module == nil or not module:IsA("ModuleScript") then
		return
	end
	local ok, missions = pcall(require, module)
	if not ok or type(missions) ~= "table" then
		return
	end
	local function apply()
		local gui = UiScreens:Get(Keys.UiScreens.PassScreen)
		local live = gui ~= nil and gui:FindFirstChild("Missions") ~= nil
		local n = 0
		if live and type((missions :: any).ClaimableCount) == "function" then
			local okCount, value = pcall((missions :: any).ClaimableCount, missions)
			n = if okCount then tonumber(value) or 0 else 0
		end
		(LobbyController :: any).PassBadge = n
		local binder = lobbyBinder :: any
		if binder ~= nil and type(binder.SetBadge) == "function" then
			pcall(binder.SetBadge, binder, "Pass", n)
		end
	end
	local changed = (missions :: any).Changed
	if changed ~= nil then
		local connected, connection = pcall(function()
			return changed:Connect(function()
				apply()
			end)
		end)
		if connected and connection ~= nil then
			table.insert(connections, connection)
		end
	end
	apply()
end

return LobbyController

--!strict
--[[
	EquipController — the Equip frame (reference/equip_frame/PLAN.md; user 2026-10-13: "go with all the
	recommendations ... make this plan live", a temporary frame the user will redesign later). Pick a Primary,
	Secondary, Utility and Ability every time you respawn and when you join from the lobby; the 4 saved loadouts are
	QUICK LOADOUTS (keys 1-4).

	  * Respawn: about 0.55 s after the local player is splatted (record Alive = false, RespawnAt set, a live match
	    phase, a mode with own loadouts), the frame lands above the death card. It hides while the stage map (M) or the
	    Tab leaderboard is up, or while the death screen is hidden. It LOCKS when the respawn cover starts (a SplatWipe /
	    GooWipe / splatter plays, or RespawnAt - 1.4 s), on RESPAWN NOW (UIController calls BeforeRespawnNow before it
	    fires the request) and when the player is alive again: Random slots roll, the pending save is sent, it closes.
	  * Join: OpenJoin({ Spawn, Back }) (the lobby SPAWN, see LobbyController). SPAWN / F / pad X locks and calls Spawn.
	  * Saves: a pick goes into the SELECTED saved loadout (RequestSaveLoadout, debounced, rate-limited: EquipSender);
	    a quick loadout sends RequestSelectLoadout. The server re-reads the selected loadout at every spawn
	    (WeaponService.onCharacterSpawned), so nothing else is needed. No new remote.
	  * Data: PlayerDataSync through LobbyController.ProfileAdapter (owned items, the 4 loadouts, the selection).
	Keys while open: 1-4 quick loadout, Q / E (pad LB / RB) category, pad X = RESPAWN NOW / SPAWN (pad A picks),
	Backspace / pad B = BACK (join).
	(audit 2026-11-14, round 7, client_ui_meta#36) attribute TouchBack (unset = as before): in Join mode a tap on the dimmed world
	behind the frame (EquipBackdropDim) is BACK, the touch way back (no new UI).
	Attributes on this module: Enabled (false = the frame never opens: rollback), Respawn (false = not on respawn),
	Join (false = the lobby SPAWN deploys at once).
	Public: :OpenJoin(actions) -> boolean   :Confirm()   :BeforeRespawnNow()   :BlocksJump() -> boolean   :IsOpen()
	        :Close(reason)
	        :Inspect()   EquipController.RespawnNow (set by UIController: the death screen's RESPAWN NOW)
	Studio only: EquipController.DevBridge (BindableFunction): "State", "Preview" { Mode? }, "Pick" k, "Slot" i,
	"Quick" i, "Lock", "Close".
	Nothing yields in require, Init or Start. Owner: equip frame build, 2026-10-13.

	(2026-10-14, Equip frame v2: reference/equip_frame_v2/PLAN.md, build/CHANGES.md) DRAFT MODE, when the bound view
	is the Figma design (view.Design == "V2", picked by the EquipView dispatcher; V1 keeps everything above):
	  * a pick changes only the SLOTS (this life's loadout); the highlighted card shows EDITED while they differ;
	    SAVE LOADOUT (button, S, pad Y) writes the slots into it (RequestSaveLoadout at once); a card click / 1-4 loads it
	    (RequestSelectLoadout) and never respawns by itself (D9 A)
	  * the lock sends the slots for the next spawn (RequestEquipLoadout: the server rolls the Random slots, not the
	    client) and keeps them for the next life of the match (D3 A); the match leaving its live phases forgets them
	  * every item of a category shows; the ones not owned are locked tiles with their coin price (D6 A); a card holding
	    an item that is not owned any more opens with the first owned one there and EDITED
	  * a refused save / equip (Notify LoadoutResult Ok = false) puts the server's cards back
	DevBridge adds "Save".

	(2026-10-17, LoadoutSelect: reference/loadout_select/PLAN.md §5, §8, build/CONTRACT.md, build/flow/CHANGES.md) when
	the bound view is the user's LoadoutSelect design (view.Design == "V3", picked by the EquipView dispatcher on the
	template's Version "LoadoutSelect"), draft mode as V2 plus:
	  * no Random (D13): the draft has NoRandom, so no tile, slot flag or payload carries it
	  * every pick is saved into the selected loadout too (D11 A: EquipModel.dSave + EquipSender:Save, debounced); a lock
	    whose slots still differ from that card (its old Random flags, a slot whose item is no longer owned) saves them
	  * join: a pick that leaves the draft Ready deploys by itself (D4 A: lock("Spawn")) AutoDeployDelay s (attribute of
	    the same name, else 0.6) after the view's All-set beat (the os.clock() time :Picked may return) or after the
	    pick; a slot click, a category switch or Back stops it
	  * keys (D15): 1-9 and 0 pick tiles 1-10 of the open slot (no quick loadouts; S / pad Y are not bound); Q / E and
	    pad LB / RB switch Weapons <-> Abilities (D14), as do the view's arrows (OnCategory(category)): the category's
	    first slot with a choice opens, or view:Category(state, category, now) shows it with no stroke when it has none
	  * a newer profile view never moves the slots (they are saved as they are made)
	DevBridge adds "Key" <KeyCode name> (the bound key handler, as a press of that key) and "Category" <1 | 2>.

	(2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, code_map/BACKEND.md E6, D12) PREMATCH: the
	opening pick on a match server. :OpenPrematch() (MatchTripController, at the arrival screen's reveal while the match
	has not started: MatchPhase Waiting / Lobby / Loading) opens the frame with the respawn look's parts (no SPAWN, no
	Back, no hint), the join's blur, and no auto-deploy; every pick is saved into the selected loadout as at join (V3
	D11), so the first spawn takes it. It locks PrematchLead s before Loading ends (PhaseEndsAt), when the phase moves on
	(Intro: MatchMachine spawns everyone), or after PrematchMax s; the lock sends the slots
	(RequestEquipLoadout). The module attribute Prematch = false switches it off (rollback). DevBridge "Preview" takes
	{ Mode = "Prematch" }.

	(2026-10-27, LoadoutSelect v2: reference/loadout_select_v2/PLAN.md §5, §8, build/CONTRACT.md, build/flow/CHANGES.md)
	when the bound view is the user's LoadoutSelectNew design (view.Design == "V4", picked by the EquipView dispatcher on
	the template's Version "LoadoutSelectNew"), every LoadoutSelect rule above applies (draft mode, no Random, every pick
	saved, the join's auto-deploy, blank join / prematch slots, SPAWN with an empty slot refused, 1-9 / 0 pick cards), plus:
	  * one row of slots, no categories (D13): Q / E and pad LB / RB step to the previous / next slot with a choice
	    (EquipController.slotStep: EquipModel.next from the slot being picked, else from either end; nothing at either
	    end); a category switch (the arrows' OnCategory, DevBridge "Category") does nothing
	  * the join deploys when the view says the screen is gone (D7): the module attribute AutoDeployDelay still wins, else
	    the view's own AutoDeployDelay (EquipViewV4: 0, so 0.3 s after the last pick, the time its :Picked returns), else
	    EquipController.AutoDeployDelay (EquipController.deployDelay)
	Every V4 rule is gated on view.Design == "V4": the V3 template back as EquipScreen is the rollback (build/rollback.lua).
	(2026-11-08, GameLoadout: reference/game_loadout/build/CHANGES.md) view.Design == "V5" (EquipViewV5, Figma 1848:98) takes
	every V4 rule; its list shows only what the player owns unless the screen's ShowLocked attribute is true (listedItems).
	One rule differs (user 2026-11-08, "Keys pick slots"): with V5 the keys 1-4 open the slot wearing that digit, not card n.
	And the world goes dark behind V5 while its blur is up (user 2026-11-08, stepDim): the screen's BackdropDim attribute, Figma's 0.8.
	(2026-11-08, the round's countdown: reference/round_countdown/CHANGES.md) the opening pick shows the server's count (view:Countdown).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

local UiScreens = require(script.Parent.UiScreens)

local EquipModel = require(script.EquipModel)
local EquipMotion = require(script.EquipMotion)
local EquipSender = require(script.EquipSender)

-- Other sessions' modules (the lobby's data helpers, the HUD catalog, the UI kit) are required safely: if one is
-- renamed or fails, the Equip frame stays off and the rest of the client still boots (the Loader fails fast).
local broken: { string } = {}
local function try(parent: Instance?, path: { string }): any
	local node: Instance? = parent
	for _, name in path do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	if node == nil or not node:IsA("ModuleScript") then
		table.insert(broken, table.concat(path, ".") .. " missing")
		return nil
	end
	local ok, result = pcall(require, node)
	if not ok then
		table.insert(broken, table.concat(path, ".") .. ": " .. tostring(result))
		return nil
	end
	return result
end
local Controllers = script.Parent
local ClientUI = script.Parent.Parent:FindFirstChild("UI")
local ProfileAdapter: any = try(Controllers, { "LobbyController", "ProfileAdapter" })
local LoadoutRules: any = try(Controllers, { "LobbyController", "LoadoutRules" })
local Catalog: any = try(Controllers, { "UIController", "Catalog" })
local UiFx: any = try(ClientUI, { "UiFx" })
local SplatWipe: any = try(ClientUI, { "SplatWipe" })
local GooWipe: any = try(ClientUI, { "GooWipe" })
local InkSplatter: any = try(ClientUI, { "InkSplatter" })
local EquipView: any = try(script, { "EquipView" })

local EquipController = {
	Name = "EquipController",
	Dependencies = { "UiScreens" } :: { string },
}

EquipController.ScreenName = ((Keys.UiScreens :: any).EquipScreen or "EquipScreen") :: string
EquipController.CoverLead = 1.4 -- RespawnFlow: the timer wipe starts this long before RespawnAt (SplatWipe.CoverLead wins)
EquipController.NoLoadoutModes = { GunGame = true } -- WeaponRules.Mode ~= "Loadout"
EquipController.LivePhases = { Playing = true, FinalPhase = true }
EquipController.RespawnNow = nil :: (() -> boolean)?
EquipController.AutoDeployDelay = 0.6 -- (2026-10-17, LoadoutSelect D4 A) the join screen deploys this long after its last pick
-- (2026-11-12, audit client_ui_meta#12) the most a spawn waits for picks still held by the rate limits (they go first)
EquipController.SpawnWait = 2
-- (2026-10-20, matchmaking) the prematch frame: the phases it may stay open in, how long before Loading ends it locks
-- (the picks reach the server before Intro spawns everyone), and how long it may stay open at most
EquipController.PrematchPhases = { Waiting = true, Lobby = true, Loading = true }
EquipController.PrematchLead = 0.5
EquipController.PrematchMax = 90

-- (2026-10-20, matchmaking) pure (specs, Equip/EquipPrematch): may the prematch frame open (the match not started, the
-- switch on, a profile loaded) / must it lock now (Loading ends within PrematchLead s, the phase moved on, or it has
-- been open PrematchMax s; NOT the Deployed attribute: the Studio trip's suspended rotation marks everyone deployed
-- before the match starts, and a match server's rotation never runs); the view's look for a session (the prematch
-- frame wears the respawn look's parts: no SPAWN, Back or hint)
function EquipController.prematchOpens(phase: any, switch: any, source: any): boolean
	return switch ~= false and source ~= "None" and EquipController.PrematchPhases[phase] == true
end
function EquipController.prematchLocks(phase: any, endsAt: any, serverNow: number, _deployed: boolean, openFor: number): boolean
	if EquipController.PrematchPhases[phase] ~= true then
		return true
	end
	if phase == "Loading" and type(endsAt) == "number" and serverNow >= endsAt - EquipController.PrematchLead then
		return true
	end
	return openFor >= EquipController.PrematchMax
end
function EquipController.viewMode(mode: string): string
	return if mode == "Prematch" then "Respawn" else mode
end

-- (2026-10-27, LoadoutSelect v2) pure (specs, Equip/EquipControllerV4): the slot Q / E (pad LB / RB) open with V4 (D13),
-- the previous (direction -1) / next (1) slot with a choice from the slot being picked, else from before the first /
-- after the last one; nil at either end. And the join's auto-deploy delay (D7): the module attribute AutoDeployDelay
-- when set, else the view's own (EquipViewV4: 0, its :Picked already returns the time the screen is gone), else
-- EquipController.AutoDeployDelay
function EquipController.slotStep(state: any, direction: number): number?
	local from = if state.Phase == "Pick" then state.Step elseif direction > 0 then 0 else #EquipModel.Keys + 1
	return EquipModel.next(state, from, direction)
end
-- (2026-11-08, GameLoadout; user: "Keys pick slots") pure (specs, Equip/EquipViewV5): what number key n does. With the V5
-- view the keys 1-4 open the slot wearing that digit ("Slot", nothing for 5-9 and 0); earlier designs pick card n ("Pick")
function EquipController.numberKey(design: any, n: number): string?
	if design == "V5" then
		return if EquipModel.Keys[n] ~= nil then "Slot" else nil
	end
	return "Pick"
end
-- (2026-11-08, GameLoadout; user: "make it so that the background in the game gets darker like the figma frame") pure (specs,
-- Equip/EquipViewV5): how dark the world goes behind the V5 screen, 0..1: the screen's BackdropDim attribute when set, else
-- Figma's own black at 80 % (1848:99); 0 with earlier designs
function EquipController.backdropDim(design: any, attribute: any): number
	if design ~= "V5" then
		return 0
	end
	return if type(attribute) == "number" then math.clamp(attribute, 0, 1) else 0.8
end
-- (2026-11-08, the round's countdown) pure (specs, Equip/EquipViewV5): what the opening pick shows: "Waiting" for everyone to
-- load in; "Running" and the seconds until the pick locks (PrematchLead s before Loading ends); nil = no countdown
function EquipController.roundCountdown(state: any, endsAt: any, serverNow: number): (string?, number?)
	if state == "Waiting" then
		return "Waiting", nil
	end
	if state == "Running" and type(endsAt) == "number" then
		return "Running", math.max(0, endsAt - EquipController.PrematchLead - serverNow)
	end
	return nil, nil
end
function EquipController.deployDelay(attribute: any, view: any): number
	if type(attribute) == "number" and attribute >= 0 then
		return attribute
	end
	local own = if type(view) == "table" then view.AutoDeployDelay else nil
	return if type(own) == "number" and own >= 0 then own else EquipController.AutoDeployDelay
end

local log = Log.new("EquipController")
local SCREENS: any = Keys.UiScreens
local COMBATANT: any = Keys.CombatantAttributes or {}
local PLAYER: any = Keys.PlayerAttributes or {}
local MATCH: any = Keys.MatchAttributes or {}
local MM: any = (Keys :: any).MatchmakingAttributes or {} -- (2026-11-08) the round's countdown

local catalog: { [string]: any } = ItemCatalog.Items :: any
local weapons: { [string]: any } = WeaponConfig.Weapons :: any

local connections: { any } = {}
local listening = false
local started = false
local data: any = if ProfileAdapter ~= nil then ProfileAdapter.empty() else { Source = "None", Loadouts = {}, Selected = 1 }
local gui: ScreenGui? = nil
local view: any = nil
local model: EquipModel.State? = nil
local sender: EquipSender.Sender? = nil
local sessionRandom: { [string]: boolean } = {}
local sessionDraft: any = nil -- (v2) EquipModel.dSession of the last lock: the next life opens with it (D3 A)
local wasLive = false -- (v2) the match phase was live on the last frame (leaving it forgets sessionDraft)
local bridge: BindableFunction? = nil

type Session = {
	Mode: "Respawn" | "Join" | "Prematch", -- (2026-10-20, matchmaking) Prematch: the opening pick on a match server
	OpenedAt: number,
	DeathKey: number?,
	RespawnAt: number?,
	ReadyAt: number?,
	Locked: boolean,
	ClosedAt: number?,
	Hidden: boolean,
	Actions: { Spawn: (() -> ())?, Back: (() -> ())? }?,
	Preview: boolean,
	Category: number?, -- (2026-10-17, LoadoutSelect) the category the V3 view shows (1 Weapons, 2 Abilities)
	DeployAt: number?, -- (LoadoutSelect D4 A) when the join screen deploys by itself (os.clock); nil = not waiting
	DeployTicket: number?, -- the waiting auto-deploy (a slot click, a category switch or Back drops it)
}
local session: Session? = nil
local deployTickets = 0 -- (LoadoutSelect) the last auto-deploy ticket handed out
local deadSince: number? = nil -- os.clock() when the local record turned dead
local deathKey: number? = nil -- the deadSince of the death the frame opened for (one open per death)
local blur: BlurEffect? = nil
local blurTarget = 0
local blurValue = 0
local dim: { Gui: ScreenGui?, Frame: Frame?, Value: number } = { Gui = nil, Frame = nil, Value = 0 } -- (2026-11-08) stepDim
local bound = false

local function now(): number
	return os.clock()
end

local function attr(name: string, key: string): string
	return (if type(name) == "string" then name else key)
end

local function enabled(): boolean
	return script:GetAttribute("Enabled") ~= false and #broken == 0
end

local function fire(name: string, payload: any): boolean
	local ok, problem = pcall(Net.Client.Fire, name, payload)
	if not ok then
		log:Warn("%s failed: %s", name, tostring(problem))
	end
	return ok
end

local function sortOrder(itemId: string): number?
	local item = catalog[itemId]
	return if type(item) == "table" and type(item.SortOrder) == "number" then item.SortOrder else nil
end

-- The owned items per category, in shop order (LoadoutRules.candidates; specials by ItemCatalog SortOrder).
local function choices(): { [string]: { string } }
	local owns = ProfileAdapter.ownsFn(data)
	local result: { [string]: { string } } = {}
	for _, slot in LoadoutRules.Slots do
		result[slot] = LoadoutRules.candidates(slot, owns, weapons, sortOrder)
	end
	local specials: { string } = {}
	for id, item in catalog do
		if type(item) == "table" and item.Kind == "Special" and ProfileAdapter.owns(data, id, nil) then
			table.insert(specials, id)
		end
	end
	table.sort(specials, function(a: string, b: string): boolean
		return (sortOrder(a) or 0) < (sortOrder(b) or 0)
	end)
	result.Special = specials
	return result
end

local function inkColor(): Color3
	local ok, color = pcall(function()
		return (UiFx :: any).TeamColor()
	end)
	if ok and typeof(color) == "Color3" then
		return color
	end
	return Color3.fromRGB(255, 138, 20)
end

local function headerText(): string
	local mapId = ReplicatedStorage:GetAttribute(attr(MATCH.MapId, "MapId"))
	local modeId = ReplicatedStorage:GetAttribute(attr(MATCH.ModeId, "ModeId"))
	local map = if type(mapId) == "string" and mapId ~= "" then Catalog.mapName(mapId) else nil
	local mode = if type(modeId) == "string" and modeId ~= "" then Catalog.modeName(modeId) else nil
	if map ~= nil and mode ~= nil then
		return string.upper(map) .. "  •  " .. string.upper(mode)
	end
	return string.upper(map or mode or "CHOOSE YOUR LOADOUT")
end

local function savePayload(state: EquipModel.State): any
	local loadout = EquipModel.loadout(state)
	return LoadoutRules.payload(state.Selected, loadout :: any)
end

------------------------------------------------------------------------------------------------
-- (2026-10-14, Equip frame v2) draft mode helpers
------------------------------------------------------------------------------------------------

-- the bound view is the Figma design (EquipViewV2), (2026-10-17) the LoadoutSelect design (EquipViewV3) or
-- (2026-10-27) LoadoutSelect v2 (EquipViewV4)
local function drafting(): boolean
	return view ~= nil and (view.Design == "V2" or view.Design == "V3" or view.Design == "V4" or view.Design == "V5")
end

-- (2026-10-17, LoadoutSelect) the bound view is the user's LoadoutSelect design (EquipViewV3) or (2026-10-27) its v2
-- (EquipViewV4): every LoadoutSelect rule applies to both
local function loadoutSelect(): boolean
	return view ~= nil and (view.Design == "V3" or view.Design == "V4" or view.Design == "V5")
end

-- (2026-10-27, LoadoutSelect v2) the bound view is the user's LoadoutSelectNew design (EquipViewV4): one row of slots,
-- no categories, its own deploy delay
local function loadoutSelectNew(): boolean
	return view ~= nil and (view.Design == "V4" or view.Design == "V5")
end

local function arsenalInfo(itemId: string): any
	local item = catalog[itemId]
	return if type(item) == "table" and type(item.Arsenal) == "table" then item.Arsenal else nil
end

-- Every item per category in shop order, owned or not (ItemCatalog.Arsenal; specials by SortOrder). Hidden items
-- (the old INKWAVE weapons) never show.
local function allItems(): { [string]: { string } }
	local result: { [string]: { string } } = {}
	local arsenal = (ItemCatalog :: any).Arsenal
	for _, slot in LoadoutRules.Slots do
		local list: { string } = {}
		if type(arsenal) == "table" then
			for _, id in arsenal do
				local item = catalog[id]
				if type(id) == "string" and LoadoutRules.slotOf(id, weapons) == slot
					and not (type(item) == "table" and item.Hidden == true) then
					table.insert(list, id)
				end
			end
		end
		result[slot] = list
	end
	local specials: { string } = {}
	for id, item in catalog do
		if type(item) == "table" and item.Kind == "Special" and item.Hidden ~= true then
			table.insert(specials, id)
		end
	end
	table.sort(specials, function(a: string, b: string): boolean
		return (sortOrder(a) or 0) < (sortOrder(b) or 0)
	end)
	result.Special = specials
	return result
end

-- coin prices of the arsenal items (the locked tiles' price tags)
local function prices(): { [string]: number }
	local result: { [string]: number } = {}
	for id in catalog do
		local info = arsenalInfo(id)
		if info ~= nil and type(info.Price) == "number" and info.Price > 0 then
			result[id] = info.Price
		end
	end
	return result
end

-- (2026-11-08, GameLoadout) what the V5 list shows: the items the player owns (user: "show all the weapons & Abilities a
-- player has"), in shop order; the screen's ShowLocked attribute keeps the shop's locked items in it (the 10-27 rule).
-- Earlier designs: every item.
local function listedItems(): { [string]: { string } }
	local all = allItems()
	if view == nil or view.Design ~= "V5" or (gui ~= nil and gui:GetAttribute("ShowLocked") == true) then
		return all
	end
	local owned = choices()
	for slot, list in all do
		local mine = owned[slot] or {}
		local kept = {}
		for _, id in list do
			if table.find(mine, id) ~= nil then
				table.insert(kept, id)
			end
		end
		all[slot] = kept
	end
	return all
end

-- (PLAN §12) a slot holding an item that is not owned any more takes the first owned one (EDITED then shows)
local function repairSlots(state: any)
	for _, key in EquipModel.Keys do
		local owned = state.Choices[key] or {}
		if #owned > 0 and table.find(owned, (state.Slots :: any)[key]) == nil then
			(state.Slots :: any)[key] = owned[1]
			if key ~= "Special" then
				state.Slots.Skins[key] = EquipModel.dSavedSkin(state, owned[1]) -- (2026-10-30, W3) its saved skin, else default
			end
		end
	end
	state.Edited = EquipModel.dEdited(state)
end

-- (2026-10-23, blank join) blank = true: every slot opens empty (EquipModel BLANK section); the carried slots don't apply
local function draftState(blank: boolean?): any
	local carried = if blank == true then nil else sessionDraft
	local state = EquipModel.draft({
		Loadouts = data.Loadouts :: any,
		Selected = data.Selected,
		Choices = choices(),
		All = listedItems(),
		Prices = prices(),
		Slots = if carried ~= nil and carried.Edited then carried.Slots else nil,
		SlotsRandom = if carried ~= nil and carried.Edited then carried.Random else nil,
		NoRandom = loadoutSelect(), -- (2026-10-17, LoadoutSelect D13) no Random tile, flag or payload
		Blank = blank == true,
		SkinByGun = data.SkinByGun, -- (2026-10-30, Lobby Minimal W3) a gun picked off its card wears its saved skin
	})
	repairSlots(state)
	return state
end

-- the v2 header: "Map: <map name>"
local function mapHeader(): string
	local mapId = ReplicatedStorage:GetAttribute(attr(MATCH.MapId, "MapId"))
	local map = if type(mapId) == "string" and mapId ~= "" then Catalog.mapName(mapId) else nil
	return if map ~= nil then "Map: " .. map else "Choose your loadout"
end

------------------------------------------------------------------------------------------------
-- Screen
------------------------------------------------------------------------------------------------

local onPick: (k: number) -> ()
local onSlot: (step: number) -> ()
local onQuick: (index: number) -> ()
local onSave: () -> ()
local lock: (reason: string) -> ()
local switchCategory: (category: number) -> () -- (2026-10-17, LoadoutSelect D14)

local function bind(screen: ScreenGui?)
	if screen == nil or screen == gui then
		return
	end
	gui = screen
	if view ~= nil then
		view:Destroy()
	end
	local ok, result = pcall(EquipView.new, screen, {
		Ink = inkColor(),
		OnPick = function(k: number)
			onPick(k)
		end,
		OnSlot = function(step: number)
			onSlot(step)
		end,
		OnQuick = function(index: number)
			onQuick(index)
		end,
		OnSave = function()
			onSave()
		end,
		OnSpawn = function()
			lock("Spawn")
		end,
		OnBack = function()
			EquipController:Close("Back")
		end,
		OnCategory = function(category: number) -- (2026-10-17, LoadoutSelect) an arrow (V3 only)
			switchCategory(category)
		end,
	})
	if ok then
		view = result
	else
		view = nil
		log:Warn("EquipScreen did not bind: %s", tostring(result))
	end
end

local function setBlur(target: number)
	blurTarget = target
	if blur == nil and target > 0 then
		local camera = Workspace.CurrentCamera
		if camera ~= nil then
			local effect = Instance.new("BlurEffect")
			effect.Name = "EquipBlur"
			effect.Size = 0
			effect.Parent = camera
			blur = effect
			blurValue = 0
		end
	end
end

-- (2026-11-08, GameLoadout) the world behind the V5 screen goes dark with its blur (0.3 s each way): a black layer in its own
-- ScreenGui under every other screen (the lowest order in use is -5), so the lobby's PLAY and the death screen's buttons stay lit
local function stepDim(dt: number)
	local amount = EquipController.backdropDim(if view ~= nil then view.Design else nil, if gui ~= nil then (gui :: ScreenGui):GetAttribute("BackdropDim") else nil)
	local goal = if blurTarget > 0 and amount > 0 then 1 else 0
	local step = dt / EquipMotion.T.Blur
	dim.Value = if dim.Value < goal then math.min(goal, dim.Value + step) else math.max(goal, dim.Value - step)
	if dim.Value <= 0 then
		if dim.Gui ~= nil then
			(dim.Gui :: ScreenGui):Destroy()
			dim.Gui, dim.Frame = nil, nil
		end
		return
	end
	if dim.Gui == nil then
		local localPlayer = Players.LocalPlayer
		local playerGui = if localPlayer ~= nil then localPlayer:FindFirstChildOfClass("PlayerGui") else nil
		if playerGui == nil then
			return
		end
		local screen = Instance.new("ScreenGui")
		screen.Name = "EquipBackdropDim"
		screen.ResetOnSpawn = false
		screen.IgnoreGuiInset = true
		screen.ScreenInsets = Enum.ScreenInsets.None
		screen.DisplayOrder = -10
		-- (audit 2026-11-14, round 7, client_ui_meta#36) TouchBack: under a Join frame the dim is a button and a tap
		-- on it is BACK (a Respawn / Prematch dim stays a plain frame: taps there keep reaching the world)
		local opening = session
		local touchBack = script:GetAttribute("TouchBack") == true and opening ~= nil and opening.Mode == "Join"
		local frame: any = Instance.new(if touchBack then "TextButton" else "Frame")
		if touchBack then
			frame.Text = ""
			frame.AutoButtonColor = false
			frame.Selectable = false
			frame.Activated:Connect(function()
				local s = session
				if s ~= nil and s.Mode == "Join" and not s.Locked and not s.Hidden then
					EquipController:Close("Back")
				end
			end)
		end
		frame.Name = "Dim"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromScale(1, 1)
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.BackgroundTransparency = 1
		frame.Parent = screen
		screen.Parent = playerGui
		dim.Gui, dim.Frame = screen, frame
	end
	(dim.Frame :: Frame).BackgroundTransparency = 1 - amount * dim.Value
end

local function stepBlur(dt: number)
	local effect = blur
	if effect == nil then
		return
	end
	local rate = EquipMotion.T.BlurJoin / EquipMotion.T.Blur
	if blurValue < blurTarget then
		blurValue = math.min(blurTarget, blurValue + rate * dt)
	else
		blurValue = math.max(blurTarget, blurValue - rate * dt)
	end
	effect.Size = blurValue
	if blurValue <= 0 and blurTarget <= 0 then
		effect:Destroy()
		blur = nil
	end
end

------------------------------------------------------------------------------------------------
-- (2026-10-17, LoadoutSelect) the V3 rules: auto-deploy (D4 A), the lock's save (D11 A / D13), categories (D14);
-- (2026-10-27, LoadoutSelect v2) V4's slot steps (D13) and the view's own deploy delay (D7)
------------------------------------------------------------------------------------------------

local function autoDeployDelay(): number
	return EquipController.deployDelay(script:GetAttribute("AutoDeployDelay"), view)
end

-- a slot click, a category switch, Back or the lock: the join screen no longer deploys by itself
local function cancelDeploy(s: Session)
	s.DeployAt = nil
	s.DeployTicket = nil
end

-- the join screen deploys by itself at `at` (os.clock), as SPAWN does, unless something cancels it first
local function scheduleDeploy(s: Session, at: number)
	deployTickets += 1
	local ticket = deployTickets
	s.DeployTicket = ticket
	s.DeployAt = at
	task.delay(math.max(0, at - now()), function()
		if session == s and s.DeployTicket == ticket and not s.Locked then
			cancelDeploy(s)
			lock("Spawn")
		end
	end)
end

-- the slots differ from the selected card, or the card still holds Random flags (saved without them, D13)
local function needsSave(state: any): boolean
	local card = state.Loadouts[state.Selected]
	local flags = if card ~= nil then card.Random else nil
	return EquipModel.dEdited(state) or (type(flags) == "table" and next(flags) ~= nil)
end

-- Q / E, pad LB / RB: the previous / next category (two today, so either key turns to the other one)
local function stepCategory(direction: number)
	local s, state = session, model
	if s == nil or state == nil then
		return
	end
	local current = s.Category or EquipModel.categoryOf(state.Step) or 1
	switchCategory((current - 1 + (if direction < 0 then -1 else 1)) % #EquipModel.Categories + 1)
end

-- (2026-10-27, LoadoutSelect v2 D13) Q / E, pad LB / RB with V4: the previous / next slot with a choice in the one row
-- of slots (EquipController.slotStep); nothing at either end
local function stepSlot(direction: number)
	local s, state = session, model
	if s == nil or state == nil then
		return
	end
	local target = EquipController.slotStep(state, direction)
	if target ~= nil then
		onSlot(target)
	end
end

------------------------------------------------------------------------------------------------
-- Input (bound only while the frame is shown)
------------------------------------------------------------------------------------------------

local ACTION = "InkEquipFrame"
local PRIORITY = 3100 -- above the lobby's InputRouting (3050) and the match's weapon slots

-- (2026-10-17, LoadoutSelect D15) 1-9 and 0 pick tiles 1-10 of the open slot
local TILE_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
	[Enum.KeyCode.Zero] = 10,
}
local boundKeys: { Enum.KeyCode } = {} -- the keys bound right now (DevBridge "Key" presses only these)

local function handleAction(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local s = session
	if s == nil or s.Locked or s.Hidden or model == nil then
		return Enum.ContextActionResult.Pass
	end
	local code = input.KeyCode
	if loadoutSelect() then
		-- (2026-10-17, LoadoutSelect) number keys pick tiles (D15); Q / E, pad LB / RB switch the category (D14), or
		-- (2026-10-27, LoadoutSelect v2 D13) step the one row of slots with V4
		local tile = TILE_KEYS[code]
		if tile ~= nil then
			local action = EquipController.numberKey(if view ~= nil then view.Design else nil, tile)
			if action == "Slot" then
				onSlot(tile)
			elseif action == "Pick" then
				onPick(tile)
			end
			return Enum.ContextActionResult.Sink
		elseif code == Enum.KeyCode.Q or code == Enum.KeyCode.ButtonL1 or code == Enum.KeyCode.E or code == Enum.KeyCode.ButtonR1 then
			local direction = if code == Enum.KeyCode.Q or code == Enum.KeyCode.ButtonL1 then -1 else 1
			if loadoutSelectNew() then
				stepSlot(direction)
			else
				stepCategory(direction)
			end
			return Enum.ContextActionResult.Sink
		elseif code == Enum.KeyCode.S or code == Enum.KeyCode.ButtonY then
			return Enum.ContextActionResult.Pass -- no Save button in V3 (every pick is saved)
		end
	end
	local numbers = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4 }
	if numbers[code] ~= nil then
		onQuick(numbers[code])
		return Enum.ContextActionResult.Sink
	elseif code == Enum.KeyCode.Q or code == Enum.KeyCode.ButtonL1 or code == Enum.KeyCode.E or code == Enum.KeyCode.ButtonR1 then
		local state0 = model :: EquipModel.State
		local direction = if code == Enum.KeyCode.Q or code == Enum.KeyCode.ButtonL1 then -1 else 1
		local from = if state0.Phase == "Pick" then state0.Step elseif direction > 0 then 0 else #EquipModel.Keys + 1
		local target = EquipModel.next(state0, from, direction)
		if target ~= nil then
			onSlot(target)
		end
		return Enum.ContextActionResult.Sink
	elseif (code == Enum.KeyCode.S or code == Enum.KeyCode.ButtonY) and drafting() then
		onSave()
		return Enum.ContextActionResult.Sink
	elseif (code == Enum.KeyCode.Backspace or code == Enum.KeyCode.ButtonB) and s.Mode == "Join" then
		EquipController:Close("Back")
		return Enum.ContextActionResult.Sink
	elseif code == Enum.KeyCode.ButtonX then
		if s.Mode == "Prematch" then
			return Enum.ContextActionResult.Pass -- (2026-10-20) nothing to spawn into yet: the match starts it
		elseif s.Mode == "Join" then
			lock("Spawn")
		else
			local respawn = EquipController.RespawnNow
			if respawn ~= nil then
				respawn()
			end
		end
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

local function bindInput(on: boolean)
	if on == bound then
		return
	end
	bound = on
	if on then
		boundKeys = if loadoutSelect()
			then {
				-- (2026-10-17, LoadoutSelect D15) 1-9 and 0 pick tiles; no S / pad Y (no Save button)
				Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five,
				Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine, Enum.KeyCode.Zero,
				Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonX,
				Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB,
			}
			else {
				Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four,
				Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonX,
				Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB, Enum.KeyCode.S, Enum.KeyCode.ButtonY,
			}
		if view ~= nil and view.Design == "V5" then
			-- (2026-11-08, GameLoadout) only the digits on its slots: 5-9 and 0 do nothing on this screen, so they stay unbound
			for i = #boundKeys, 1, -1 do
				local n = TILE_KEYS[boundKeys[i]]
				if n ~= nil and EquipController.numberKey("V5", n) == nil then
					table.remove(boundKeys, i)
				end
			end
		end
		ContextActionService:BindActionAtPriority(ACTION, handleAction, false, PRIORITY, table.unpack(boundKeys))
	else
		ContextActionService:UnbindAction(ACTION)
		boundKeys = {}
	end
end

------------------------------------------------------------------------------------------------
-- Open / pick / lock / close
------------------------------------------------------------------------------------------------

local function show(s: Session)
	local screen = gui
	if screen == nil or view == nil then
		return
	end
	local v2 = drafting()
	-- (2026-10-23, user: "when a player joins in a match ... It should all be blank/empty, a user should be able to
	-- select it") the join and the prematch frames open with every slot empty; after a death the loadout is there.
	-- The module attribute BlankJoin = false switches it off (rollback).
	local blank = loadoutSelect() and (s.Mode == "Join" or s.Mode == "Prematch") and script:GetAttribute("BlankJoin") ~= false
	local state = if v2
		then draftState(blank)
		else EquipModel.new({
			Loadouts = data.Loadouts :: any,
			Selected = data.Selected,
			Choices = choices(),
			Random = sessionRandom,
		})
	model = state
	if loadoutSelect() then
		s.Category = EquipModel.categoryOf(state.Step) or 1 -- (2026-10-17, LoadoutSelect) the category the view opens on
		cancelDeploy(s)
	end
	if sender == nil then
		sender = EquipSender.new(fire) -- one for the whole session: a save still waiting from the last frame is kept
	end
	view.Ink = inkColor()
	local t = now()
	-- (2026-10-20, matchmaking) the prematch frame: the respawn look's parts (no SPAWN, Back or hint), the join's blur
	view:Open(state, { Mode = EquipController.viewMode(s.Mode), Header = if v2 then mapHeader() else headerText() }, t)
	local root = screen:FindFirstChild("Screen")
	if root ~= nil and root:IsA("GuiObject") then
		root.Visible = true
	end
	UiScreens:Show(EquipController.ScreenName, { Transition = "None", Sound = false, Select = view:FirstSelectable() })
	setBlur(if s.Mode == "Join" or s.Mode == "Prematch" then EquipMotion.T.BlurJoin else EquipMotion.T.BlurRespawn)
	bindInput(true)
end

local function safeShow(s: Session): boolean
	local ok, err = pcall(show, s)
	if not ok then
		log:Warn("open failed: %s", tostring(err))
		session = nil
		model = nil
		bindInput(false)
		setBlur(0)
		return false
	end
	return true
end

local function openRespawn(death: number, respawnAt: number, readyAt: number?, preview: boolean?)
	session = {
		Mode = "Respawn",
		OpenedAt = now(),
		DeathKey = death,
		RespawnAt = respawnAt,
		ReadyAt = readyAt,
		Locked = false,
		ClosedAt = nil,
		Hidden = false,
		Actions = nil,
		Preview = preview == true,
		Category = nil,
		DeployAt = nil,
		DeployTicket = nil,
	}
	safeShow(session :: Session)
end

local function finishClose(s: Session)
	s.ClosedAt = now()
	bindInput(false)
	setBlur(0)
	task.delay(0.32, function()
		if session == s then
			session = nil
			model = nil
			UiScreens:Hide(EquipController.ScreenName, { Transition = "Fade", Sound = false })
		end
	end)
end

-- (2026-11-12, audit client_ui_meta#12) the deploy goes once the picks have left: a player who picks faster than the
-- rate limits had the equip sent after the deploy (the server spawned the previous loadout). onStep keeps sending as
-- the buckets refill; at most SpawnWait s.
local function spawnAfterSends(out: EquipSender.Sender?, spawn: () -> ())
	task.spawn(function()
		local until_ = now() + EquipController.SpawnWait
		while out ~= nil and out:Pending() > 0 and now() < until_ do
			task.wait()
		end
		spawn()
	end)
end

lock = function(reason: string)
	local s = session
	local state = model
	if s == nil or state == nil or s.Locked then
		return
	end
	if reason == "Spawn" and (state :: any).Draft == true then
		-- (2026-10-23, blank join) SPAWN / F / pad X with a slot still empty: no deploy; the stroke goes to that slot
		-- and the view says what to pick. (A forced lock, e.g. the prematch timer, sends the card's items there.)
		local empty = EquipModel.dFirstBlank(state, 0)
		if empty ~= nil then
			onSlot(empty)
			if view ~= nil and view.Incomplete ~= nil then
				view:Incomplete(state, empty, now())
			end
			return
		end
	end
	s.Locked = true
	cancelDeploy(s)
	local t = now()
	if (state :: any).Draft == true then
		-- (v2) the slots go to the server for the next spawn (it rolls the Random slots); a Save still waiting is sent
		local out = sender
		if loadoutSelect() and needsSave(state) then
			-- (2026-10-17, LoadoutSelect D11 A / D13) the selected card still differs from the slots (its old Random
			-- flags, a repaired slot): it gets them as they are, without Random
			local payload = EquipModel.dSavePayload(state)
			EquipModel.dSave(state)
			if out ~= nil then
				out:Save(state.Selected, payload, t)
			end
		end
		EquipModel.dLock(state)
		sessionDraft = EquipModel.dSession(state)
		if out ~= nil then
			out:Equip(EquipModel.dEquipPayload(state), t)
			out:Flush(t)
		end
		if view ~= nil then
			view:Close(t)
		end
		finishClose(s)
		if reason == "Spawn" and s.Actions ~= nil and s.Actions.Spawn ~= nil then
			spawnAfterSends(out, s.Actions.Spawn :: () -> ()) -- (audit client_ui_meta#12)
		end
		return
	end
	-- Random rolls only when it can still matter (the spawn is coming): not when the life ended some other way
	local rolls = reason ~= "Alive" and reason ~= "Left"
	local rolled = if rolls
		then EquipModel.lock(state, function(list: { string }): string
			return list[math.random(1, #list)]
		end)
		else {}
	if not rolls then
		state.Phase = "Locked"
	end
	local out = sender
	if out ~= nil then
		if state.Changed then
			out:Save(state.Selected, savePayload(state), t)
		end
		out:Flush(t)
	end
	if next(rolled) ~= nil and view ~= nil then
		view:Refresh(state, t)
	end
	if view ~= nil then
		view:Close(t)
	end
	finishClose(s)
	if reason == "Spawn" and s.Actions ~= nil and s.Actions.Spawn ~= nil then
		spawnAfterSends(out, s.Actions.Spawn :: () -> ()) -- (audit client_ui_meta#12)
	end
end

onPick = function(k: number)
	local s, state = session, model
	if s == nil or state == nil or s.Locked or state.Phase ~= "Pick" then
		return
	end
	local step = state.Step
	if (state :: any).Draft == true then
		-- (v2) into the slots only; a locked tile never gets here (the view refuses it)
		local tile = EquipModel.dChoices(state, step)[k]
		if tile == nil or tile.Locked then
			return
		end
		local picked = EquipModel.dPick(state, step, tile.Item)
		if not picked.Ok then
			return
		end
		local t = now()
		local v3 = loadoutSelect()
		if v3 then
			-- (2026-10-17, LoadoutSelect D11 A) the pick goes into the selected loadout too (EquipSender debounces it)
			local payload = EquipModel.dSavePayload(state)
			EquipModel.dSave(state)
			if sender ~= nil then
				(sender :: EquipSender.Sender):Save(state.Selected, payload, t)
			end
			s.Category = EquipModel.categoryOf(if state.Phase == "Pick" then state.Step else step) or s.Category
		end
		local beat = if view ~= nil then view:Picked(state, step, k, picked, t) else nil
		if v3 and s.Mode == "Join" and state.Phase == "Ready" then
			-- (D4 A) the last real pick deploys by itself: after the view's All-set beat when it says when that is
			local from = if type(beat) == "number" then math.clamp(beat, t, t + 3) else t
			scheduleDeploy(s, from + autoDeployDelay())
		end
		return
	end
	local list = EquipModel.choices(state, step)
	local itemId = list[k]
	if itemId == nil then
		return
	end
	local result = EquipModel.pick(state, step, itemId)
	if not result.Ok then
		return
	end
	local key = EquipModel.Keys[step]
	sessionRandom[key] = if itemId == EquipModel.Random then true else nil
	local t = now()
	if result.Saved and sender ~= nil then
		(sender :: EquipSender.Sender):Save(state.Selected, savePayload(state), t)
		state.Changed = false
	end
	if view ~= nil then
		view:Picked(state, step, k, result, t)
	end
end

onSlot = function(step: number)
	local s, state = session, model
	if s == nil or state == nil or s.Locked then
		return
	end
	if loadoutSelect() then
		-- (2026-10-17, LoadoutSelect) a slot click stops the auto-deploy (D4 A); the view shows the slot's category
		cancelDeploy(s)
		s.Category = EquipModel.categoryOf(step) or s.Category
	end
	local from = if state.Phase == "Pick" then state.Step else nil
	if from == step then
		return
	end
	EquipModel.go(state, step)
	if view ~= nil then
		view:Went(state, from, now())
	end
end

-- (2026-10-17, LoadoutSelect D14) Weapons <-> Abilities (Q / E, pad LB / RB, the view's arrows): the category's first
-- slot with a choice opens (onSlot); a category with none shows its slots with no stroke and no list (view:Category)
-- and no slot stays open (EquipModel.idle), so the number keys pick nothing until a slot is clicked.
-- (2026-10-27, LoadoutSelect v2) V4 has no categories: nothing happens
switchCategory = function(category: number)
	local s, state = session, model
	if s == nil or state == nil or s.Locked or not loadoutSelect() or loadoutSelectNew()
		or EquipModel.Categories[category] == nil then
		return
	end
	if category == (s.Category or EquipModel.categoryOf(state.Step)) then
		return
	end
	cancelDeploy(s)
	local step = EquipModel.firstChoiceIn(state, category)
	if step ~= nil then
		onSlot(step)
		return
	end
	EquipModel.idle(state)
	s.Category = category
	if view ~= nil and view.Category ~= nil then
		view:Category(state, category, now())
	end
end

onQuick = function(index: number)
	local s, state = session, model
	if s == nil or state == nil or s.Locked or loadoutSelect() then
		return -- (2026-10-17, LoadoutSelect D15) V3 has no quick loadouts
	end
	if (state :: any).Draft == true then
		-- (v2) the card into the slots (the draft is dropped); no respawn by itself (D9 A)
		if not EquipModel.dQuick(state, index) then
			return
		end
		repairSlots(state)
		local t = now()
		if sender ~= nil then
			(sender :: EquipSender.Sender):Select(index, t)
		end
		if view ~= nil then
			view:Quick(state, index, t)
		end
		return
	end
	if not EquipModel.quick(state, index) then
		return
	end
	table.clear(sessionRandom)
	local t = now()
	if sender ~= nil then
		(sender :: EquipSender.Sender):Select(index, t)
	end
	if view ~= nil then
		view:Quick(state, index, t)
	end
	-- (PLAN D10) after GO, one tap equips and respawns
	if s.Mode == "Respawn" and s.ReadyAt ~= nil and Workspace:GetServerTimeNow() >= (s.ReadyAt :: number) then
		local respawn = EquipController.RespawnNow
		if respawn ~= nil then
			task.delay(0.35, function()
				if session == s and not s.Locked then
					respawn()
				end
			end)
		end
	end
end

-- (v2) SAVE LOADOUT (button, S, pad Y): the slots into the highlighted card, sent at once. Ignored while locked.
onSave = function()
	local s, state = session, model
	if s == nil or state == nil or s.Locked or (state :: any).Draft ~= true or state.Phase == "Locked" then
		return
	end
	local index = state.Selected
	local changed = (state :: any).Edited == true
	local t = now()
	if changed then
		local payload = EquipModel.dSavePayload(state)
		EquipModel.dSave(state)
		if sender ~= nil then
			local out = sender :: EquipSender.Sender
			out:SaveNow(index, payload, t)
			out:Step(t)
		end
	end
	if view ~= nil then
		view:Save(state, index, changed, t)
	end
end

------------------------------------------------------------------------------------------------
-- The respawn watch (every frame)
------------------------------------------------------------------------------------------------

local function localRecord(): Instance?
	local player = Players.LocalPlayer
	if player == nil then
		return nil
	end
	local id = player:GetAttribute(attr(PLAYER.CombatantId, "CombatantId"))
	local folder = ReplicatedStorage:FindFirstChild((Keys :: any).Instances.CombatantsFolder) -- (2026-11-13, audit Modular)
	if folder == nil or id == nil then
		return nil
	end
	return folder:FindFirstChild(tostring(id))
end

local function coverLead(): number
	local lead = if SplatWipe ~= nil then (SplatWipe :: any).CoverLead else nil
	return if type(lead) == "number" and lead > 0 then lead else EquipController.CoverLead
end

local function coverPlaying(): boolean
	local ok, playing = pcall(function()
		return SplatWipe.IsPlaying() or GooWipe.IsPlaying() or InkSplatter.IsPlaying()
	end)
	return ok and playing == true
end

local function shown(name: string?): boolean
	if name == nil then
		return false
	end
	local ok, result = pcall(UiScreens.IsShown, UiScreens, name)
	return ok and result == true
end

local function watchRespawn()
	local player = Players.LocalPlayer
	local record = localRecord()
	local phase = ReplicatedStorage:GetAttribute(attr(MATCH.MatchPhase, "MatchPhase"))
	local modeId = ReplicatedStorage:GetAttribute(attr(MATCH.ModeId, "ModeId"))
	local deployed = player ~= nil and player:GetAttribute(attr(PLAYER.Deployed, "Deployed")) == true
	local alive = if record ~= nil then record:GetAttribute(attr(COMBATANT.Alive, "Alive")) else nil
	local respawnAt = if record ~= nil then record:GetAttribute(attr(COMBATANT.RespawnAt, "RespawnAt")) else nil
	local readyAt = if record ~= nil then record:GetAttribute(attr(COMBATANT.RespawnReadyAt, "RespawnReadyAt")) else nil
	local live = type(phase) == "string" and EquipController.LivePhases[phase] == true
	if wasLive and not live then
		sessionDraft = nil -- (v2) the match ended: the server forgot the slots too (InventoryService ClearPending)
	end
	wasLive = live
	local dead = alive == false
	if not dead then
		deadSince = nil
	elseif deadSince == nil then
		deadSince = now()
	end
	local s = session
	if s ~= nil and s.Mode == "Respawn" and not s.Preview then
		if not s.Locked then
			local serverNow = Workspace:GetServerTimeNow()
			if type(readyAt) == "number" then
				s.ReadyAt = readyAt
			end
			if type(respawnAt) == "number" then
				s.RespawnAt = respawnAt
			end
			-- the respawn cover starts at RespawnAt - CoverLead (RespawnFlow's timer) or on RESPAWN NOW (BeforeRespawnNow);
			-- other wipes (a menu's open wipe while dead) are not the respawn, so they never lock the frame
			local due = s.RespawnAt ~= nil and serverNow >= (s.RespawnAt :: number) - coverLead()
			if not dead or not deployed or not live or due then
				lock(if not dead then "Alive" elseif due then "Timer" else "Left")
			else
				-- not over the stage map, the Tab board, or a hidden death screen
				local hide = shown(SCREENS.StageMapScreen) or shown(SCREENS.LeaderboardQuestsScreen) or not shown(SCREENS.SplattedScreen)
				if hide ~= s.Hidden then
					s.Hidden = hide
					local screen = gui
					local root = if screen ~= nil then screen:FindFirstChild("Screen") else nil
					if root ~= nil and root:IsA("GuiObject") then
						root.Visible = not hide
					end
					bindInput(not hide)
					setBlur(if hide then 0 else EquipMotion.T.BlurRespawn)
				end
			end
		end
		return
	end
	if s ~= nil and s.Mode == "Prematch" then
		if view ~= nil and view.Countdown ~= nil then
			local countMode, countLeft = EquipController.roundCountdown(ReplicatedStorage:GetAttribute(attr(MM.RoundCountdown, "RoundCountdown")),
				ReplicatedStorage:GetAttribute(attr(MATCH.PhaseEndsAt, "PhaseEndsAt")), Workspace:GetServerTimeNow())
			view:Countdown(countMode, countLeft)
		end
		-- (2026-10-20, matchmaking) the opening pick locks just before Intro (everyone spawns then), when the phase moved
		-- on, or after PrematchMax s; the slots go with the first spawn
		if not s.Locked and not s.Preview then
			local endsAt = ReplicatedStorage:GetAttribute(attr(MATCH.PhaseEndsAt, "PhaseEndsAt"))
			if EquipController.prematchLocks(phase, endsAt, Workspace:GetServerTimeNow(), deployed, now() - s.OpenedAt) then
				lock("Intro")
			end
		end
		return
	end
	if s ~= nil then
		-- the join frame closes by itself when the player got deployed another way or the round's end screens show
		if s.Mode == "Join" and not s.Locked and not s.Preview
			and (deployed or shown(SCREENS.ResultsScreen) or shown(SCREENS.MapVotingScreen)) then
			EquipController:Close("Moved")
		end
		return
	end
	-- open once per death, after the splat's first beat
	if not enabled() or script:GetAttribute("Respawn") == false or gui == nil or view == nil then
		return
	end
	if not dead or not deployed or not live or type(respawnAt) ~= "number" then
		return
	end
	if type(modeId) == "string" and EquipController.NoLoadoutModes[modeId] then
		return
	end
	if data.Source == "None" or deadSince == nil or deathKey == deadSince then
		return -- one open per death (keyed on the moment it began: a republished RespawnAt is the same death)
	end
	if now() - (deadSince :: number) < EquipMotion.T.OpenDelay then
		return
	end
	if Workspace:GetServerTimeNow() >= respawnAt - coverLead() - 0.5 then
		deathKey = deadSince -- too late for this death
		return
	end
	if coverPlaying() then
		return -- the last respawn's reveal is still clearing: wait for it, the death is not over
	end
	deathKey = deadSince
	openRespawn(respawnAt, respawnAt, if type(readyAt) == "number" then readyAt else nil)
end

-- (2026-11-13, round 4 perf, audit client_ui_meta#13) the step's body is one function made once (it was a new closure
-- every Heartbeat); the pcall below still covers all of it
local function stepWork(dt: number)
	watchRespawn()
	local t = now()
	if view ~= nil and (session ~= nil or (gui ~= nil and (gui :: ScreenGui).Enabled)) then
		view:Step(t, dt)
	end
	local out = sender
	if out ~= nil then
		local pendingBefore = out:Pending()
		out:Step(t)
		if pendingBefore > out:Pending() and view ~= nil and model ~= nil then
			view:Saved((model :: EquipModel.State).Selected, t)
		end
	end
	stepBlur(dt)
	stepDim(dt)
end

local function onStep(dt: number)
	local ok, err = pcall(stepWork, dt)
	if not ok then
		log:Warn("step: %s", tostring(err))
	end
end

------------------------------------------------------------------------------------------------
-- Data
------------------------------------------------------------------------------------------------

local function onProfile(payload: any)
	local ok, result = pcall(ProfileAdapter.fromView, payload, { Weapons = weapons, Catalog = catalog })
	if not ok then
		log:Warn("profile view: %s", tostring(result))
		return
	end
	data = result
	local state = model
	-- a newer server view while nothing is waiting to be sent: take it (keeps the slots honest)
	if state ~= nil and session ~= nil and not (session :: Session).Locked and sender ~= nil
		and (sender :: EquipSender.Sender):Pending() == 0 then
		if (state :: any).Draft == true then
			-- (v2) the server's cards; an edit stays (D3 A)
			state.Choices = choices();
			(state :: any).All = listedItems();
			(state :: any).Prices = prices()
			-- (2026-10-17, LoadoutSelect D11 A) V3 keeps the slots: they are saved as they are made, so a view that lags
			-- behind a save in flight must not move them
			EquipModel.dReset(state, data.Loadouts :: any, data.Selected, loadoutSelect())
			repairSlots(state)
		else
			EquipModel.reset(state, data.Loadouts :: any, data.Selected)
			state.Choices = choices()
		end
		if view ~= nil then
			view:Refresh(state, now())
		end
	end
end

local function onNotify(payload: any)
	if type(payload) ~= "table" or payload.Kind ~= "LoadoutResult" then
		return
	end
	local info = if type(payload.Data) == "table" then payload.Data else {}
	if info.Ok == true then
		return
	end
	if info.Action == "Equip" then
		sessionDraft = nil -- (v2) the server spawns with the selected card: the next life opens with it
	end
	local state = model
	if state ~= nil and session ~= nil and not (session :: Session).Locked then
		local t = now()
		if (state :: any).Draft == true then
			-- (v2) a refused save / equip: the server's cards again, the slots follow the highlighted one
			EquipModel.dReset(state, data.Loadouts :: any, data.Selected)
			local d = state :: any
			d.Slots = EquipModel.copyDraftLoadout(d.Loadouts[d.Selected])
			d.Slots.Random = nil
			table.clear(d.Random)
			local flags = d.Loadouts[d.Selected].Random
			if type(flags) == "table" and d.NoRandom ~= true then -- (2026-10-17) never in V3 (D13)
				for _, key in EquipModel.Keys do
					if flags[key] == true and #(d.Choices[key] or {}) >= 2 then
						d.Random[key] = true
					end
				end
			end
			repairSlots(state)
			if view ~= nil then
				view:Refresh(state, t)
				view:Refused(t)
			end
		else
			EquipModel.reset(state, data.Loadouts :: any, data.Selected)
			if view ~= nil then
				view:Refresh(state, t)
			end
		end
		UiFx.PlaySound(UiFx.Sounds.Error)
	else
		-- (2026-11-12, audit client_ui_meta#10) the refusal came after the lock (the frame had already closed, so the
		-- player spawned with another loadout than the one on screen, unwarned): the HUD's notice pill says so
		local okUi, ui = pcall(function(): any
			return require(Controllers:FindFirstChild("UIController") :: ModuleScript)
		end)
		if okUi and type(ui) == "table" and type(ui.ShowCallout) == "function" then
			pcall(ui.ShowCallout, ui, "Toast", {
				Text = if info.Action == "Equip" then "Loadout not applied - you spawn with your saved one" else "Loadout not saved",
			})
		end
		UiFx.PlaySound(UiFx.Sounds.Error)
	end
end

------------------------------------------------------------------------------------------------
-- Dev bridge (Studio)
------------------------------------------------------------------------------------------------

local function installDevBridge()
	if not RunService:IsStudio() then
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
		if command == "Preview" then
			if session ~= nil then
				EquipController:Close("Preview")
			end
			local mode = if type(argument) == "table" and argument.Mode == "Join" then "Join" else "Respawn"
			if type(argument) == "table" and argument.Mode == "Prematch" then
				EquipController:OpenPrematch(true) -- (2026-10-20, matchmaking)
			elseif mode == "Join" then
				EquipController:OpenJoin({}, true)
			else
				local serverNow = Workspace:GetServerTimeNow()
				openRespawn(serverNow + 10, serverNow + 10, serverNow + 5, true)
			end
		elseif command == "Pick" then
			onPick(tonumber(argument) or 1)
		elseif command == "Slot" then
			onSlot(tonumber(argument) or 1)
		elseif command == "Quick" then
			onQuick(tonumber(argument) or 1)
		elseif command == "Save" then
			onSave()
		elseif command == "Category" then
			switchCategory(tonumber(argument) or 1) -- (2026-10-17, LoadoutSelect) an arrow
		elseif command == "Key" then
			-- (2026-10-17, LoadoutSelect) a press of a bound key through the real handler (VirtualInput can't send 1-9 / 0)
			local found, code = pcall(function(): any
				return (Enum.KeyCode :: any)[tostring(argument)]
			end)
			if found and typeof(code) == "EnumItem" and table.find(boundKeys, code) ~= nil then
				handleAction(ACTION, Enum.UserInputState.Begin, { KeyCode = code } :: any)
			end
		elseif command == "Lock" then
			lock("Dev")
		elseif command == "Close" then
			EquipController:Close("Dev")
		elseif command ~= "State" then
			error("EquipController DevBridge: unknown command " .. tostring(command), 0)
		end
		return EquipController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle and public API
------------------------------------------------------------------------------------------------

function EquipController:Init()
	if listening or #broken > 0 then
		return
	end
	listening = true
	for _, entry in { { "PlayerDataSync", onProfile }, { "Notify", onNotify } } do
		local ok, connection = pcall(Net.Client.On, entry[1], entry[2])
		if ok then
			table.insert(connections, connection)
		else
			log:Warn("cannot listen to %s: %s", entry[1], tostring(connection))
		end
	end
end

function EquipController:Start()
	if started then
		return
	end
	started = true
	if #broken > 0 then
		log:Warn("off: %s", table.concat(broken, "; "))
		return
	end
	local name = EquipController.ScreenName
	bind(UiScreens:Get(name))
	table.insert(connections, UiScreens.Bound:Connect(function(boundName: string)
		if boundName == name then
			bind(UiScreens:Get(name))
		end
	end))
	table.insert(connections, UiScreens.Ready:Connect(function()
		bind(UiScreens:Get(name))
	end))
	if Players.LocalPlayer ~= nil then
		table.insert(connections, RunService.Heartbeat:Connect(PerfProbe.Wrap("EquipController", onStep)))
	end
	installDevBridge()
end

function EquipController:Stop()
	for _, connection in connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	bindInput(false)
	if view ~= nil then
		view:Destroy()
		view = nil
	end
	if blur ~= nil then
		(blur :: BlurEffect):Destroy()
		blur = nil
	end
	if dim.Gui ~= nil then
		(dim.Gui :: ScreenGui):Destroy()
		dim.Gui, dim.Frame, dim.Value = nil, nil, 0
	end
	if bridge ~= nil then
		(bridge :: BindableFunction):Destroy()
		bridge = nil
	end
	gui = nil
	session = nil
	model = nil
	listening = false
	started = false
end

-- The lobby SPAWN (PLAN D2): opens the frame; its SPAWN calls actions.Spawn after the lock. false = not available
-- (switched off, not bound, no profile yet): the caller deploys as before.
function EquipController:OpenJoin(actions: { Spawn: (() -> ())?, Back: (() -> ())? }, preview: boolean?): boolean
	if session ~= nil and not (session :: Session).Locked then
		return true
	end
	if session ~= nil then
		session = nil -- still fading out after BACK: a new press opens a fresh frame at once
		model = nil
	end
	if preview ~= true and (not enabled() or script:GetAttribute("Join") == false or data.Source == "None") then
		return false
	end
	if gui == nil or view == nil then
		return false
	end
	session = {
		Mode = "Join",
		OpenedAt = now(),
		DeathKey = nil,
		RespawnAt = nil,
		ReadyAt = nil,
		Locked = false,
		ClosedAt = nil,
		Hidden = false,
		Actions = actions,
		Preview = preview == true,
		Category = nil,
		DeployAt = nil,
		DeployTicket = nil,
	}
	return safeShow(session :: Session)
end

-- (2026-10-20, lobby matchmaking: BACKEND.md E6, D12) The opening pick on a match server: MatchTripController opens it
-- at the arrival screen's reveal while the match has not started (MatchPhase Waiting / Lobby / Loading). Picks are
-- saved into the selected loadout as at join; no SPAWN, Back or auto-deploy; it locks before Intro (see the watch).
-- true = open (or already open as the prematch frame); false = not available (the attribute Prematch = false, not
-- bound, no profile yet, another frame open, the match already started): the first spawn takes the saved loadout.
function EquipController:OpenPrematch(preview: boolean?): boolean
	local s = session
	if s ~= nil and not s.Locked then
		return s.Mode == "Prematch"
	end
	if s ~= nil then
		session = nil -- still fading out: a fresh frame at once
		model = nil
	end
	if preview ~= true then
		local phase = ReplicatedStorage:GetAttribute(attr(MATCH.MatchPhase, "MatchPhase"))
		if not enabled() or not EquipController.prematchOpens(phase, script:GetAttribute("Prematch"), data.Source) then
			return false
		end
	end
	if gui == nil or view == nil then
		return false
	end
	session = {
		Mode = "Prematch",
		OpenedAt = now(),
		DeathKey = nil,
		RespawnAt = nil,
		ReadyAt = nil,
		Locked = false,
		ClosedAt = nil,
		Hidden = false,
		Actions = nil,
		Preview = preview == true,
		Category = nil,
		DeployAt = nil,
		DeployTicket = nil,
	}
	return safeShow(session :: Session)
end

-- The lobby's F / SPAWN while the join frame is open (LobbyController.deploy): deploy with the picks.
function EquipController:Confirm(): boolean
	local s = session
	if s == nil or s.Locked then
		return false
	end
	if s.Mode == "Join" then
		lock("Spawn")
		return true
	end
	if s.Mode == "Prematch" then
		return false -- (2026-10-20) the match starts it
	end
	local respawn = EquipController.RespawnNow
	return if respawn ~= nil then respawn() else false
end

-- UIController, just before it fires RequestRespawnNow: lock and send the picks first.
function EquipController:BeforeRespawnNow()
	local s = session
	if s ~= nil and s.Mode == "Respawn" and not s.Locked then
		lock("RespawnNow")
	end
end

-- Pad A picks while the frame has the gamepad selection (PLAN D8): the Jump input's RESPAWN NOW waits for X then.
function EquipController:BlocksJump(): boolean
	local s = session
	if s == nil or s.Locked or s.Hidden or gui == nil then
		return false
	end
	local lastInput = UserInputService:GetLastInputType()
	local pad = lastInput.Name:sub(1, 7) == "Gamepad"
	local selected = GuiService.SelectedObject
	return pad and selected ~= nil and selected:IsDescendantOf(gui :: ScreenGui)
end

-- The loadout the frame has selected (the lobby's RequestDeploy carries it: the select may not have synced yet).
function EquipController:SelectedLoadout(): number?
	local state = model
	return if state ~= nil then state.Selected else nil
end

function EquipController:IsOpen(): boolean
	return session ~= nil and not (session :: Session).Locked
end

function EquipController:Close(reason: string?)
	local s = session
	if s == nil then
		return
	end
	if not s.Locked then
		s.Locked = true
		cancelDeploy(s) -- (2026-10-17, LoadoutSelect D4 A) Back stops the auto-deploy
		local t = now()
		if sender ~= nil then
			(sender :: EquipSender.Sender):Flush(t)
		end
		if view ~= nil then
			view:Close(t)
		end
		if reason == "Back" and s.Actions ~= nil and s.Actions.Back ~= nil then
			task.spawn(s.Actions.Back :: () -> ())
		end
	end
	finishClose(s)
end

function EquipController:Inspect(): { [string]: any }
	local s = session
	local state = model
	return {
		Enabled = enabled(),
		Broken = if #broken > 0 then table.concat(broken, "; ") else nil,
		Bound = gui ~= nil and view ~= nil,
		Source = data.Source,
		Selected = data.Selected,
		Session = if s ~= nil then {
			Mode = s.Mode,
			Locked = s.Locked,
			Hidden = s.Hidden,
			Preview = s.Preview,
			Category = s.Category, -- (2026-10-17, LoadoutSelect) V3 only
			DeployIn = if s.DeployAt ~= nil then math.max(0, (s.DeployAt :: number) - now()) else nil,
		} else nil,
		Model = if state ~= nil then {
			Phase = state.Phase,
			Step = state.Step,
			Selected = state.Selected,
			Loadout = if (state :: any).Draft == true then (state :: any).Slots else EquipModel.loadout(state),
			Random = state.Random,
			Choices = state.Choices,
			Draft = (state :: any).Draft == true,
			Edited = (state :: any).Edited,
			NoRandom = (state :: any).NoRandom, -- (2026-10-17, LoadoutSelect D13)
			Blank = if (state :: any).Draft == true then EquipModel.dBlankKeys(state) else nil, -- (2026-10-23) empty slots
			Card = if (state :: any).Draft == true then (state :: any).Loadouts[state.Selected] else nil,
		} else nil,
		Design = if view ~= nil then (view.Design or "V1") else nil,
		SessionDraft = sessionDraft,
		Sender = if sender ~= nil then (sender :: EquipSender.Sender):Inspect() else nil,
		View = if view ~= nil then view:Inspect() else nil,
		DeathKey = deathKey,
		InputBound = bound,
		BoundKeys = (function(): { string }
			local names = {}
			for _, code in boundKeys do
				table.insert(names, code.Name)
			end
			return names
		end)(),
	}
end

return EquipController

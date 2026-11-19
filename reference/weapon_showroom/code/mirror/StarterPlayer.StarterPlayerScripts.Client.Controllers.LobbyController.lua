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
	Owner: Chat 33.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

local CameraController = require(script.Parent.CameraController)
local CharacterVisualController = require(script.Parent.CharacterVisualController)
local InputController = require(script.Parent.InputController)
local UIController = require(script.Parent.UIController)
local UiScreens = require(script.Parent.UiScreens)

local Common = require(script.Common)
local InputRouting = require(script.InputRouting)
local LoadoutRules = require(script.LoadoutRules)
local LobbyFlow = require(script.LobbyFlow)
local LobbyView = require(script.LobbyView)
local ProfileAdapter = require(script.ProfileAdapter)
local ShopModel = require(script.ShopModel)
local UiFx = require(script.Parent.Parent.UI.UiFx)
local WeaponStats = require(script.WeaponStats)

local LobbyScreen = require(script.Screens.LobbyScreen)
local LoadoutEditScreen = require(script.Screens.LoadoutEditScreen)
local LoadoutScreen = require(script.Screens.LoadoutScreen)
local WeaponShopScreen = require(script.Screens.WeaponShopScreen)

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
}

type Overlay = { Loadout: Loadout, Until: number }

local enabled = RotationConfig.Enabled == true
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
local loadoutsBinder: LoadoutScreen.Binder? = nil
local editBinder: LoadoutEditScreen.Binder? = nil
local shopBinder: WeaponShopScreen.Binder? = nil
local view: LobbyView.View? = nil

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

local function specialsOwned(): { string }
	local list: { string } = {}
	for id, item in catalog do
		if type(item) == "table" and item.Kind == "Special" and ProfileAdapter.owns(data, id, nil) then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a: string, b: string): boolean
		return (sortOrder(a) or 0) < (sortOrder(b) or 0)
	end)
	return list
end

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

local function soon(button: GuiObject, what: string)
	Common.wobble(button)
	local text = what .. " - coming soon"
	if shownScreen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.LoadoutScreen and loadoutsBinder ~= nil then
		loadoutsBinder:Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Notice(text, nil)
	end
end

------------------------------------------------------------------------------------------------
-- Presentation
------------------------------------------------------------------------------------------------

local apply: (force: boolean?) -> ()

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

local function refreshScreens()
	local p = presented
	if lobbyBinder ~= nil then
		lobbyBinder:SetCurrency(data.Coins, nil) -- (Group 367) counts up while the lobby shows
	end
	if loadoutsBinder ~= nil then
		loadoutsBinder:Refresh(data, catalog)
	end
	if editBinder ~= nil and p ~= nil then
		editBinder:Refresh(p.EditIndex, data.Loadouts[p.EditIndex] or LoadoutRules.Default, catalog)
	end
	if editBinder ~= nil then
		editBinder:SetCurrency(data.Coins, nil) -- (Group 362) counts up while the editor shows
	end
	if shopBinder ~= nil and shownScreen == Keys.UiScreens.WeaponShopScreen then
		shopBinder:Refresh(shopView())
	end
	if view ~= nil and view:IsActive() then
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
	elseif screen == Keys.UiScreens.LoadoutScreen and loadoutsBinder ~= nil then
		return loadoutsBinder:GetDefault()
	elseif screen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		return editBinder:GetDefault()
	elseif screen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		return shopBinder:GetDefault()
	end
	return nil
end

-- (Group 357) the loadout screen shows a big weapon render of its own: no avatar to show or turn there
local function ownsPreview(screen: string?): boolean
	local binder = loadoutsBinder
	return screen == Keys.UiScreens.LoadoutScreen and binder ~= nil and binder.HasPreview
end

local function showScreen(screen: string?)
	if screen == shownScreen then
		return
	end
	local previous = shownScreen
	shownScreen = screen
	if view ~= nil then
		-- the editor and the shop show their own big weapon: the avatar steps out of the shot meanwhile; so does
		-- the loadout screen when its design has a render of its own (Group 357)
		view:SetAvatarVisible(
			screen ~= Keys.UiScreens.LoadoutEditScreen and screen ~= Keys.UiScreens.WeaponShopScreen and not ownsPreview(screen)
		)
	end
	if screen == nil then
		if previous ~= nil then
			UiScreens:Hide(previous)
		end
		return
	end
	-- fill the screen before it shows
	local p = presented or LobbyFlow.present(flow)
	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:SetCurrency(data.Coins, nil)
	elseif screen == Keys.UiScreens.LoadoutScreen and loadoutsBinder ~= nil then
		loadoutsBinder:Refresh(data, catalog)
	elseif screen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Refresh(p.EditIndex, data.Loadouts[p.EditIndex] or LoadoutRules.Default, catalog)
		editBinder:SetCurrency(data.Coins, nil)
	elseif screen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		purchase = ShopModel.idle()
		shopBinder:Open(shopView())
	end
	local default = defaultFor(screen)
	UiScreens:SetDefaultSelection(screen, default)
	UiScreens:Show(screen, { Select = if device == "Gamepad" then default else nil })
	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:PlayIntro()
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
		return
	end
	if lobbyBinder ~= nil then
		lobbyBinder:PlayExit()
	end
	local ok, handle = pcall(function(): any
		return UiScreens:PlaySplatter({ Color = inkColor(), WaitForRelease = true, Hold = 0.2 })
	end)
	if not ok or handle == nil then
		log:Warn("splatter failed: %s", tostring(handle))
		dispatch({ Kind = "Covered" })
		dispatch({ Kind = "Entered" })
		return
	end
	splatter = handle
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
	-- the lobby shot
	local lobbyView = view
	if lobbyView ~= nil then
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
		local onAvatar = shown == Keys.UiScreens.LobbyScreen or (shown == Keys.UiScreens.LoadoutScreen and not ownsPreview(shown))
		lobbyView:SetTurnEnabled(p.Lobby and onAvatar and not settingsOpen and flow.Deploy == "Idle", onAvatar)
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
	if not LobbyFlow.handle(flow, { Kind = "DeployPressed" }) then
		return
	end
	if not fire("RequestDeploy", { LoadoutIndex = data.Selected }) then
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
	elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Notice(text, "Error")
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
		task.delay(SELECT_SPACING - (now - lastSelectAt), function()
			local selection = pendingSelect
			if selection ~= nil and selection.Index == index then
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

local function buy(entry: ShopModel.Entry)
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
end

local function cycleSpecial()
	local p = LobbyFlow.present(flow)
	local index = p.EditIndex
	local loadout = data.Loadouts[index] or LoadoutRules.Default
	local nextSpecial = LoadoutRules.cycle(specialsOwned(), loadout.Special, 1)
	if nextSpecial == nil or nextSpecial == loadout.Special then
		UiFx.PlaySound(UiFx.Sounds.Error)
		return
	end
	editLoadout(index, LoadoutRules.withSpecial(loadout, nextSpecial))
end

local function cycleSkin(slot: string)
	local p = LobbyFlow.present(flow)
	local index = p.EditIndex
	local loadout = data.Loadouts[index] or LoadoutRules.Default
	local itemId = LoadoutRules.itemIn(loadout, slot)
	local skins = ProfileAdapter.ownedSkins(data, itemId)
	local nextSkin = LoadoutRules.cycle(skins, LoadoutRules.skinIn(loadout, slot), 1)
	if nextSkin == nil or nextSkin == LoadoutRules.skinIn(loadout, slot) then
		-- only the default skin exists today
		local buttons = if editBinder ~= nil then Common.find(editBinder.Gui, "Screen.Buttons.SkinsBtn") else nil
		if buttons ~= nil and buttons:IsA("GuiObject") then
			soon(buttons, "Skins")
		end
		return
	end
	editLoadout(index, LoadoutRules.withSkin(loadout, slot, nextSkin))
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
	local open = payload.Phase == "Voting" and vote ~= nil and vote.WinnerMapId == nil
	local wasOpen = flow.VoteOpen
	dispatch({ Kind = "Vote", Value = { Open = open, EndsAt = if vote ~= nil then vote.EndsAt else nil } })
	if wasOpen and not open and vote ~= nil and type(vote.WinnerMapId) == "string" and shownScreen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		local name = vote.WinnerMapId
		if type(vote.Options) == "table" then
			for _, option in vote.Options do
				if type(option) == "table" and option.MapId == vote.WinnerMapId and type(option.DisplayName) == "string" then
					name = option.DisplayName
				end
			end
		end
		lobbyBinder:Notice("Next map: " .. name, "Good")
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
	if shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Notice(text, "Error")
	elseif lobbyBinder ~= nil then
		lobbyBinder:Notice(text, "Error")
	end
end

-- Notify answers: RotationService { Kind = "Deploy", Data = { Ok, Reason? } } (Chat 31); InventoryService
-- { Kind = "LoadoutResult", Data = { Action = "Save" | "Select", Index, Ok, Reason? } } and { Kind =
-- "PurchaseResult", Data = { ItemId, SkinId?, Ok, Reason?, ... } } (Chat 35); PlayerDataSync follows a success.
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
		else
			purchase = ShopModel.refuse(purchase)
			if shopBinder ~= nil then
				shopBinder:Notice((if reason ~= nil then PURCHASE_REASONS[reason] else nil) or "Purchase failed", "Error")
			end
		end
		if shopBinder ~= nil and shownScreen == Keys.UiScreens.WeaponShopScreen then
			shopBinder:Refresh(shopView())
		end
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
-- Input (ContextActionService; Escape is never bound)
------------------------------------------------------------------------------------------------

local function routingContext(): InputRouting.Context
	local p = presented
	return {
		Screen = if p ~= nil then p.ScreenId else nil,
		SpawnEnabled = p ~= nil and p.SpawnEnabled,
		SettingsOpen = settingsOpen,
		Busy = flow.Deploy ~= "Idle",
	}
end

local function runAction(action: string): boolean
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
		dispatch({ Kind = "Back" })
	elseif action == "TabPrev" or action == "TabNext" then
		if shopBinder ~= nil then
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
		elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
			cycleSkin(editBinder:GetFocus())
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
		if flow.Deploy ~= "Idle" then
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
	apply(true)
end

------------------------------------------------------------------------------------------------
-- Frame step
------------------------------------------------------------------------------------------------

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
	local ok, open = pcall(function(): boolean
		return UIController:IsMenuOpen()
	end)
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
	local outcome: ShopModel.Outcome? = nil
	purchase, outcome = ShopModel.resolve(purchase, data, now)
	if outcome ~= nil and shopBinder ~= nil then
		if outcome == "Failed" then
			shopBinder:Notice("Purchase failed - no answer", "Error")
		end
		shopBinder:Refresh(shopView())
	end
	if shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Step(dt)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Step(dt)
	end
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
		Loadouts = if loadoutsBinder ~= nil then loadoutsBinder:Inspect() else nil,
		Edit = if editBinder ~= nil then editBinder:Inspect() else nil,
		Shop = if shopBinder ~= nil then shopBinder:Inspect() else nil,
		View = if view ~= nil then view:GetState() else nil,
		Camera = if Workspace.CurrentCamera ~= nil then tostring(Workspace.CurrentCamera.CFrame.Position) else nil,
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
			elseif editBinder ~= nil then editBinder.Preview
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
	elseif command == "ShopSelect" then
		if shopBinder ~= nil then
			shopBinder:Select(arg.ItemId, arg.SkinId)
			return shopBinder:Inspect()
		end
		return nil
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

local function bindScreens()
	local lobbyGui = UiScreens:WaitFor(Keys.UiScreens.LobbyScreen)
	local loadoutGui = UiScreens:WaitFor(Keys.UiScreens.LoadoutScreen)
	local editGui = UiScreens:WaitFor(Keys.UiScreens.LoadoutEditScreen)
	local shopGui = UiScreens:WaitFor(Keys.UiScreens.WeaponShopScreen)
	-- the lobby's settings button wears a close button's art: the loadout screen's (Group 326) or the shop's (Group
	-- 317). Since Group 364 the shop has a BACK button as well, and the lobby template carries its own
	-- LobbySettingsBtn (LobbyScreen uses it as it is): these are fallbacks for older templates
	local closeArt = (if loadoutGui ~= nil then Common.find(loadoutGui, "Screen.CloseBtn") else nil)
		or (if shopGui ~= nil then Common.find(shopGui, "Screen.CloseBtn") else nil)
	if lobbyGui ~= nil then
		lobbyBinder = LobbyScreen.new(lobbyGui, {
			Open = function(screen: string)
				dispatch({ Kind = "Open", Screen = screen :: any })
			end,
			Deploy = deploy,
			Settings = function()
				openSettings(true)
			end,
			Soon = soon,
			Vote = reopenVote, -- (Chat 43)
		}, if closeArt ~= nil and closeArt:IsA("GuiButton") then closeArt else nil);
		(lobbyBinder :: LobbyScreen.Binder):SetCurrency(data.Coins, nil)
	end
	if loadoutGui ~= nil then
		loadoutsBinder = LoadoutScreen.new(loadoutGui, {
			Select = selectLoadout,
			Edit = function(index: number)
				dispatch({ Kind = "Open", Screen = "LoadoutEdit", Index = index })
			end,
			Back = function()
				dispatch({ Kind = "Back" })
			end,
			Soon = soon, -- (Group 357) the + buttons and the emote wheel
		})
	end
	if editGui ~= nil then
		editBinder = LoadoutEditScreen.new(editGui, {
			Pick = function(slot: string)
				dispatch({ Kind = "Open", Screen = "Shop", Mode = "Picker", Slot = slot })
			end,
			CycleSpecial = cycleSpecial,
			CycleSkin = cycleSkin,
			Soon = soon,
			Back = function()
				dispatch({ Kind = "Back" })
			end,
		});
		(editBinder :: LoadoutEditScreen.Binder):SetCurrency(data.Coins, nil)
	end
	if shopGui ~= nil then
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
	if lobbyBinder == nil or loadoutsBinder == nil or editBinder == nil or shopBinder == nil then
		log:Warn("some lobby screens are missing (lobby %s, loadout %s, editor %s, shop %s)",
			tostring(lobbyBinder ~= nil), tostring(loadoutsBinder ~= nil), tostring(editBinder ~= nil), tostring(shopBinder ~= nil))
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
		if device == "Gamepad" and flow.Deploy == "Idle" then
			openSettings(false)
		end
	end))
	view = LobbyView.new({ CharacterVisualController = CharacterVisualController, CameraController = CameraController })
	installDevBridge()
	task.spawn(function()
		bindScreens()
		started = true
		flow.Deployed = computeDeployed()
		LobbyFlow.handle(flow, { Kind = "Ready" })
		bindInput()
		refreshDevice()
		table.insert(connections, RunService.RenderStepped:Connect(step))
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

return LobbyController

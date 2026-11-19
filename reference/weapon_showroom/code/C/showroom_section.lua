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

local function openCard(bundle: BundleCatalog.Bundle?): boolean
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
	UiScreens:Show(Keys.UiScreens.MonetizationPackScreen, { Select = if device == "Gamepad" then default else nil })
	binder:PlayOpen()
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

-- Opens the room on `bundle` (TV-on): the card goes and the HUD comes while the screen is dark.
local function openRoom(bundle: BundleCatalog.Bundle?, index: number?, mode: string?): boolean
	local room = showroom
	local hud = hudBinder
	if room == nil or hud == nil or bundle == nil or roomOpen then
		return false
	end
	roomOpen = true
	roomBundle = bundle
	cardBundle = cardBundle or bundle
	local picker = giftPicker
	if picker ~= nil and picker:IsOpen() then
		picker:Close()
	end
	local start = math.clamp(index or 1, 1, math.max(1, #bundle.Items))
	hud:Open({ Bundle = bundle, Index = start, View = "Shoulder", Kills = data.WeaponKills })
	hud:SetDevice(device)
	syncStore()
	apply(true)
	room:Open({
		BundleId = bundle.Id,
		Items = bundle.Items,
		Index = start,
		InkColor = inkColor(),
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
			if roomOpen and (mode == "Front" or mode == "Item") then
				room:SetView(mode)
			end
		end,
	})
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
				UiScreens:Show(screen, { Transition = "None", Sound = false })
			end
			if backToCard and cardBundle ~= nil and cardAllowed() then
				openCard(cardBundle)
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
	elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		local p = presented or LobbyFlow.present(flow)
		local loadout = data.Loadouts[p.EditIndex] or LoadoutRules.Default
		return LoadoutRules.itemIn(loadout, editBinder:GetFocus())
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
	return openCard(bundle)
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
	local bundle = BundleCatalog.get(gift.BundleId)
	local screen: GuiObject = host
	picker:ShowReceived(screen, { BundleName = if bundle ~= nil then bundle.DisplayName else gift.BundleId, FromName = gift.FromName, AsToken = gift.AsToken }, {
		Open = function()
			picker:PlayGiftBox(screen, function()
				StoreButtons.Slam(screen, "UNLOCKED!")
				local names: { string } = {}
				for _, item in (if bundle ~= nil then bundle.Items else {}) do
					table.insert(names, Common.itemName(item.ItemId, catalog))
				end
				if #names > 0 then
					overlayNotice("New skins: " .. table.concat(names, ", "), "Good")
				end
			end)
		end,
		Preview = function()
			openCard(bundle)
		end,
	})
end

-- The join popup: once per join (and rejoin), after the lobby's entrance intro (MonetizationPackScreen.popDecision).
local function popupContext(now: number): MonetizationPackScreen.PopContext
	local p = presented
	local introAt = lobbyIntroAt
	local since = if introAt ~= nil then now - introAt - INTRO_TIME else 0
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
			or UiScreens:IsShown(Keys.UiScreens.JudgingScreen),
		IntroDone = introAt ~= nil and since >= 0,
		Known = synced.Source ~= "None" or store.Known,
		Waited = math.max(0, since),
		Bundle = pickBundle(false),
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
		if joinPending then
			local ctx = popupContext(now)
			local decision = MonetizationPackScreen.popDecision(ctx)
			if decision == "Show" then
				joinPending = false
				openCard(ctx.Bundle)
			elseif decision == "Skip" then
				joinPending = false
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
		Popup = if joinPending then MonetizationPackScreen.popDecision(popupContext(now)) else "Done",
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
		openCard(bundle)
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

-- Binds the card, the HUD and the gift picker (after the lobby's own screens).
local function bindShowroomScreens(lobbyGui: ScreenGui?)
	local cardGui = UiScreens:WaitFor(Keys.UiScreens.MonetizationPackScreen)
	local hudGui = UiScreens:WaitFor(Keys.UiScreens.GunPreviewScreen)
	if cardGui ~= nil then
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
	if hudGui ~= nil then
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
	if cardBinder == nil or hudBinder == nil then
		log:Warn("weapon showroom screens are missing (card %s, HUD %s)", tostring(cardBinder ~= nil), tostring(hudBinder ~= nil))
	end
end


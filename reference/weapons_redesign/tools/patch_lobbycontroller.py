# Weapons screen build (2026-10-13): LobbyController hunks. Run from reference/weapons_redesign/code.
p = "new/LobbyController.lua"
s = open(p).read()
def rep(a, b, count=1):
    global s
    n = s.count(a)
    assert n == count, (n, a[:80])
    s = s.replace(a, b)

# header note
rep("""	Owner: Chat 33.
]]""", """	(2026-10-13, Weapons screen; reference/weapons_redesign/PLAN.md, the user's decisions: all recommendations) The
	WEAPONS screen (Screens/WeaponsScreen, a temporary template) replaces the loadout cards and the loadout editor: the
	"Loadouts" screen id (the hotbar's Loadout button, renamed Weapons) shows it. Its categories Primary / Secondary /
	Utility / Abilities, the 4 loadouts (pips), equips (RequestSaveLoadout), buys (RequestPurchaseItem, BUY -> CONFIRM),
	skins, and the per-weapon passives (RequestSetPassives, profile v9) with NEW badges (RequestMarkSeen) live there.
	Its state is the `weaponsUi` table below (this top level is at Luau's local limit).
	Owner: Chat 33.
]]""")
# requires: the two old binders go, the Weapons binder comes
rep("""local LoadoutEditScreen = require(script.Screens.LoadoutEditScreen)
local LoadoutScreen = require(script.Screens.LoadoutScreen)
""", """local WeaponsScreen = require(script.Screens.WeaponsScreen) -- (2026-10-13) replaces LoadoutScreen + LoadoutEditScreen
""")
rep("""local loadoutsBinder: LoadoutScreen.Binder? = nil
local editBinder: LoadoutEditScreen.Binder? = nil
""", """-- (2026-10-13, Weapons screen) its binder, context, and the passive / seen requests waiting for the server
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
}
""")
# rebuildData: passive + seen overlays
rep("""	local selection = pendingSelect
	if selection ~= nil and now <= selection.Until then
		merged.Selected = selection.Index""", """	-- (2026-10-13, Weapons screen) unconfirmed passive edits and the keys seen here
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
		merged.Selected = selection.Index""")
# soon()
rep("""	elseif shownScreen == Keys.UiScreens.LoadoutScreen and loadoutsBinder ~= nil then
		loadoutsBinder:Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Notice(text, nil)
	end
end""", """	elseif shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Notice(text, nil)
	end
end""")
# refreshScreens
rep("""	if loadoutsBinder ~= nil then
		loadoutsBinder:Refresh(data, catalog)
	end
	if editBinder ~= nil and p ~= nil then
		editBinder:Refresh(p.EditIndex, data.Loadouts[p.EditIndex] or LoadoutRules.Default, catalog)
	end
	if editBinder ~= nil then
		editBinder:SetCurrency(data.Coins, nil) -- (Group 362) counts up while the editor shows
	end""", """	local weaponsBinder = weaponsUi.Binder
	if weaponsBinder ~= nil then
		weaponsBinder:Refresh(weaponsUi.View())
		weaponsBinder:SetCurrency(data.Coins, nil)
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
	local _ = p""")
# defaultFor
rep("""	elseif screen == Keys.UiScreens.LoadoutScreen and loadoutsBinder ~= nil then
		return loadoutsBinder:GetDefault()
	elseif screen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		return editBinder:GetDefault()
	elseif screen == Keys.UiScreens.WeaponShopScreen""", """	elseif screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		return (weaponsUi.Binder :: WeaponsScreen.Binder):GetDefault()
	elseif screen == Keys.UiScreens.WeaponShopScreen""")
# ownsPreview
rep("""-- (Group 357) the loadout screen shows a big weapon render of its own: no avatar to show or turn there
local function ownsPreview(screen: string?): boolean
	local binder = loadoutsBinder
	return screen == Keys.UiScreens.LoadoutScreen and binder ~= nil and binder.HasPreview
end""", """-- (2026-10-13) the Weapons screen shows its own big spinnable gun: no avatar to show or turn there
local function ownsPreview(screen: string?): boolean
	return screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil
end""")
# showScreen avatar + fill + reveal intro
rep("""	local avatar = screen ~= Keys.UiScreens.LoadoutEditScreen and screen ~= Keys.UiScreens.WeaponShopScreen and not ownsPreview(screen)""",
    """	local avatar = screen ~= Keys.UiScreens.WeaponShopScreen and not ownsPreview(screen)""")
rep("""	elseif screen == Keys.UiScreens.LoadoutScreen and loadoutsBinder ~= nil then
		loadoutsBinder:Refresh(data, catalog)
	elseif screen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Refresh(p.EditIndex, data.Loadouts[p.EditIndex] or LoadoutRules.Default, catalog)
		editBinder:SetCurrency(data.Coins, nil)
	elseif screen == Keys.UiScreens.WeaponShopScreen""", """	elseif screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		purchase = ShopModel.idle();
		(weaponsUi.Binder :: WeaponsScreen.Binder):Refresh(weaponsUi.View());
		(weaponsUi.Binder :: WeaponsScreen.Binder):SetCurrency(data.Coins, nil)
	elseif screen == Keys.UiScreens.WeaponShopScreen""")
rep("""		Wipe = if back then false else nil,
		OnPresent = placeAvatar,
	})""", """		Wipe = if back then false else nil,
		OnPresent = placeAvatar,
		-- (2026-10-13) the Weapons screen's entrance lands as the open wipe's hole opens
		OnReveal = if screen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil and not back
			then function()
				if shownScreen == screen and weaponsUi.Binder ~= nil then
					(weaponsUi.Binder :: WeaponsScreen.Binder):PlayIntro()
				end
			end
			else nil,
	})""")
rep("""		local p = presented or LobbyFlow.present(flow)
	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:SetCurrency(data.Coins, nil)""", """		local p = presented or LobbyFlow.present(flow)
	local _ = p
	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:SetCurrency(data.Coins, nil)""") if s.count("""		local p = presented or LobbyFlow.present(flow)
	if screen == Keys.UiScreens.LobbyScreen""") == 1 else None
# apply(): turning only on the lobby screen now
rep("""		local onAvatar = shown == Keys.UiScreens.LobbyScreen or (shown == Keys.UiScreens.LoadoutScreen and not ownsPreview(shown))""",
    """		local onAvatar = shown == Keys.UiScreens.LobbyScreen""")
# profileReady
rep("""	elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Notice(text, "Error")
	elseif lobbyBinder ~= nil then
		lobbyBinder:Notice(text, "Error")
	end
	return false""", """	elseif shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Notice(text, "Error")
	elseif lobbyBinder ~= nil then
		lobbyBinder:Notice(text, "Error")
	end
	return false""")
# buy(): the weapons screen shows the purchase too
rep("""			if shopBinder ~= nil then
				shopBinder:Notice("Please wait a moment", "Error")
			end""", """			if shopBinder ~= nil then
				shopBinder:Notice("Please wait a moment", "Error")
			end
			if weaponsUi.Binder ~= nil then
				(weaponsUi.Binder :: WeaponsScreen.Binder):Notice("Please wait a moment", "Error")
			end""")
rep("""	if shopBinder ~= nil then
		shopBinder:Refresh(shopView())
	end
end

local function cycleSpecial()""", """	if shopBinder ~= nil then
		shopBinder:Refresh(shopView())
	end
	if weaponsUi.Binder ~= nil and shownScreen == Keys.UiScreens.WeaponsScreen then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Refresh(weaponsUi.View())
	end
end

local function cycleSpecial()""")
# cycleSkin(): the editor is gone
rep("""		-- only the default skin exists today
		local buttons = if editBinder ~= nil then Common.find(editBinder.Gui, "Screen.Buttons.SkinsBtn") else nil
		if buttons ~= nil and buttons:IsA("GuiObject") then
			soon(buttons, "Skins")
		end
		return""", """		return -- (2026-10-13) the editor is gone: the Weapons screen previews skins itself""")
# onProfile: passive overlays confirmed
rep("""	local selection = pendingSelect
	if selection ~= nil and synced.Source == "v4" and synced.Selected == selection.Index then
		pendingSelect = nil
	end
	rebuildData()
	local outcome: ShopModel.Outcome? = nil""", """	local selection = pendingSelect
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
	local outcome: ShopModel.Outcome? = nil""")
# loadoutNotice
rep("""local function loadoutNotice(text: string)
	if shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Notice(text, "Error")""", """local function loadoutNotice(text: string)
	if shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Notice(text, "Error")""")
# onNotify: purchase notices + passive results
rep("""			purchase = ShopModel.idle()
			UiFx.PlaySound(UiFx.Sounds.Confirm)
			if shopBinder ~= nil then
				shopBinder:Notice("Purchased!", "Good")
			end
		else
			purchase = ShopModel.refuse(purchase)
			if shopBinder ~= nil then
				shopBinder:Notice((if reason ~= nil then PURCHASE_REASONS[reason] else nil) or "Purchase failed", "Error")
			end
		end""", """			purchase = ShopModel.idle()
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
			(weaponsUi.Binder :: WeaponsScreen.Binder):Refresh(weaponsUi.View())
		end""")
rep("""	elseif kind == "StoreCatalog" or kind == "StoreResult" or kind == "GiftReceived" then""", """	elseif kind == "PassiveResult" then
		-- (2026-10-13, Weapons screen) a refused passive edit: the profile's list wins again
		if not ok then
			local itemId = if type(info.ItemId) == "string" then info.ItemId else nil
			if itemId ~= nil then
				weaponsUi.Passives[itemId] = nil
			else
				table.clear(weaponsUi.Passives)
			end
			rebuildData()
			refreshScreens()
			loadoutNotice("Passive not saved" .. (if reason ~= nil then " (" .. reason .. ")" else ""))
		end
	elseif kind == "StoreCatalog" or kind == "StoreResult" or kind == "GiftReceived" then""")
# overlayNotice
rep("""	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Notice(text, kind)
	elseif lobbyBinder ~= nil then
		lobbyBinder:Notice(text, kind)
	end
end""", """	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Notice(text, kind)
	elseif shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Notice(text, kind)
	elseif lobbyBinder ~= nil then
		lobbyBinder:Notice(text, kind)
	end
end""")
# skinsItem
rep("""	elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		local p = presented or LobbyFlow.present(flow)
		local loadout = data.Loadouts[p.EditIndex] or LoadoutRules.Default
		return LoadoutRules.itemIn(loadout, editBinder:GetFocus())
	end
	return nil""", """	elseif shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		local itemId = (weaponsUi.Binder :: WeaponsScreen.Binder):GetSelection()
		return itemId
	end
	return nil""")
# runAction: tabs and skins
rep("""	elseif action == "TabPrev" or action == "TabNext" then
		if shopBinder ~= nil then
			shopBinder:CycleTab(if action == "TabPrev" then -1 else 1)
		end""", """	elseif action == "TabPrev" or action == "TabNext" then
		if shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
			(weaponsUi.Binder :: WeaponsScreen.Binder):CycleTab(if action == "TabPrev" then -1 else 1)
		elseif shopBinder ~= nil then
			shopBinder:CycleTab(if action == "TabPrev" then -1 else 1)
		end""")
rep("""		elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
			cycleSkin(editBinder:GetFocus())
		end""", """		end""")
# step(): the weapons binder steps; purchase outcomes refresh it; passive / seen sends
rep("""	if outcome ~= nil and shopBinder ~= nil then
		if outcome == "Failed" then
			shopBinder:Notice("Purchase failed - no answer", "Error")
		end
		shopBinder:Refresh(shopView())
	end
	if shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Step(dt)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Step(dt)
	end""", """	if outcome ~= nil and shopBinder ~= nil then
		if outcome == "Failed" then
			shopBinder:Notice("Purchase failed - no answer", "Error")
		end
		shopBinder:Refresh(shopView())
	end
	if outcome ~= nil and weaponsUi.Binder ~= nil and shownScreen == Keys.UiScreens.WeaponsScreen then
		if outcome == "Failed" then
			(weaponsUi.Binder :: WeaponsScreen.Binder):Notice("Purchase failed - no answer", "Error")
		end
		(weaponsUi.Binder :: WeaponsScreen.Binder):Refresh(weaponsUi.View())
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
	if #weaponsUi.SeenQueue > 0 and now - weaponsUi.LastSeenAt >= SAVE_SPACING then
		local batch = {}
		while #batch < 32 and #weaponsUi.SeenQueue > 0 do
			table.insert(batch, table.remove(weaponsUi.SeenQueue, 1))
		end
		weaponsUi.LastSeenAt = now
		fire("RequestMarkSeen", { Keys = batch })
	end
	if shownScreen == Keys.UiScreens.WeaponsScreen and weaponsUi.Binder ~= nil then
		(weaponsUi.Binder :: WeaponsScreen.Binder):Step(dt)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Step(dt)
	end""")
# inspect
rep("""		Loadouts = if loadoutsBinder ~= nil then loadoutsBinder:Inspect() else nil,
		Edit = if editBinder ~= nil then editBinder:Inspect() else nil,""", """		Weapons = if weaponsUi.Binder ~= nil then (weaponsUi.Binder :: WeaponsScreen.Binder):Inspect() else nil,""")
# devCommand Drag + weapons commands
rep("""		local preview = if shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil
			then shopBinder.Preview
			elseif editBinder ~= nil then editBinder.Preview
			else nil""", """		local preview = if shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil
			then shopBinder.Preview
			elseif weaponsUi.Binder ~= nil then (weaponsUi.Binder :: WeaponsScreen.Binder).Preview
			else nil""")
rep("""	elseif command == "ShopSelect" then""", """	elseif command == "Weapons" then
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
	elseif command == "ShopSelect" then""")
# bindScreens: the lobby's close art fallback no longer looks at the loadout screen
rep("""		local loadoutGui = UiScreens:Get(Keys.UiScreens.LoadoutScreen)
		local shopGui = UiScreens:Get(Keys.UiScreens.WeaponShopScreen)
		local closeArt = (if loadoutGui ~= nil then Common.find(loadoutGui, "Screen.CloseBtn") else nil)
			or (if shopGui ~= nil then Common.find(shopGui, "Screen.CloseBtn") else nil)""", """		local shopGui = UiScreens:Get(Keys.UiScreens.WeaponShopScreen)
		local closeArt = if shopGui ~= nil then Common.find(shopGui, "Screen.CloseBtn") else nil""")
start = s.index("	binders[Keys.UiScreens.LoadoutScreen] = function(loadoutGui: ScreenGui)")
end_ = s.index("	binders[Keys.UiScreens.WeaponShopScreen] = function(shopGui: ScreenGui)")
s = s[:start] + """	-- (2026-10-13) the WEAPONS screen (the loadouts and the editor in one)
	binders[Keys.UiScreens.WeaponsScreen] = function(weaponsGui: ScreenGui)
		local Shared = ReplicatedStorage:WaitForChild("Shared")
		local Config = Shared:WaitForChild("Config")
		local ctx = {
			Catalog = catalog,
			Skins = (ItemCatalog :: any).Skins,
			Weapons = weapons_ and weapons_ or WeaponConfig.Weapons,
			Stats = STATS,
			WeaponStats = WeaponStats,
			Passives = require(Config:WaitForChild("PassiveConfig")) :: any,
			Rarity = require(Config:WaitForChild("Rarity")) :: any,
			Crates = (require(Config:WaitForChild("CrateConfig")) :: any).ById,
			Bundles = BundleCatalog.Bundles,
			SpecialConfig = require(Config:WaitForChild("SpecialConfig")) :: any,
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
			Back = function()
				dispatch({ Kind = "Back" })
			end,
		});
		(weaponsUi.Binder :: WeaponsScreen.Binder):SetInkColor(Common.LobbyInk)
	end

""" + s[end_:]
s = s.replace("			Weapons = weapons_ and weapons_ or WeaponConfig.Weapons,\n", "			Weapons = weapons,\n")
rep("""	local order = {
		Keys.UiScreens.LobbyScreen,
		Keys.UiScreens.LoadoutScreen,
		Keys.UiScreens.LoadoutEditScreen,
		Keys.UiScreens.WeaponShopScreen,
	}""", """	local order = {
		Keys.UiScreens.LobbyScreen,
		Keys.UiScreens.WeaponsScreen,
		Keys.UiScreens.WeaponShopScreen,
	}""")
# weaponsUi.View (after selectedLoadout exists): put it right after the shopView function
rep("""local function refreshScreens()
	local p = presented""", """-- (2026-10-13) what the Weapons screen shows: the profile (with unconfirmed edits), the selected loadout, the purchase
weaponsUi.View = function(): WeaponsScreen.View
	return { Data = data, Loadout = selectedLoadout(), Purchase = purchase }
end

local function refreshScreens()
	local p = presented""")
open(p, "w").write(s)
print("patched")

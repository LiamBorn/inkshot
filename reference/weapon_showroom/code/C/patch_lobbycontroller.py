# Weapon showroom stream C (2026-10-08): builds new/C_LobbyController.lua from C/before/<LobbyController>.lua.
# Every anchor must occur exactly once (else the patch stops), so a changed source is never patched blindly.
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "before", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.lua")
DST = os.path.join(HERE, "..", "new", "C_LobbyController.lua")

s = open(SRC, encoding="utf-8").read()

def rep(old, new):
    global s
    n = s.count(old)
    if n != 1:
        sys.exit("anchor found %d times: %r" % (n, old[:80]))
    s = s.replace(old, new)

# 1. header ---------------------------------------------------------------------------------------------------------
rep("""Studio only: LobbyController.DevBridge (BindableFunction child of this module), see devCommand.
	Owner: Chat 33.""",
"""Studio only: LobbyController.DevBridge (BindableFunction child of this module), see devCommand.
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
	  Input        while the card or the room is open the lobby's keys are off (F never deploys) and the avatar
	               doesn't turn; Escape / Backspace / gamepad B close the card (or its gift picker).
	Owner: Chat 33.""")

rep("""local RunService = game:GetService("RunService")
""", """local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService") -- (weapon showroom) the lobby's chest button bobs
""")

# 2. requires -------------------------------------------------------------------------------------------------------
rep("""local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
""",
"""local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog) -- (weapon showroom)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes) -- (weapon showroom) is the store's request there yet?
""")
rep("""local UiScreens = require(script.Parent.UiScreens)
""",
"""local UiScreens = require(script.Parent.UiScreens)
local WeaponCatalog = require(script.Parent.UIController.Catalog) -- (weapon showroom) weapon descriptions
""")
rep("""local WeaponStats = require(script.WeaponStats)
""",
"""local WeaponStats = require(script.WeaponStats)
local GiftPicker = require(script.GiftPicker) -- (weapon showroom)
local Showroom = require(script.Showroom)
local StoreButtons = require(script.StoreButtons)
""")
rep("""local WeaponShopScreen = require(script.Screens.WeaponShopScreen)
""",
"""local WeaponShopScreen = require(script.Screens.WeaponShopScreen)
local GunPreviewScreen = require(script.Screens.GunPreviewScreen) -- (weapon showroom)
local MonetizationPackScreen = require(script.Screens.MonetizationPackScreen)
""")

# 3. constants and state -----------------------------------------------------------------------------------------------
rep("""local LEGACY_POLL = 0.25
""",
"""local LEGACY_POLL = 0.25
-- (weapon showroom)
local CARD_ACTION = "Inkwave.BundleCard"
local CARD_PRIORITY = 3060 -- above the lobby's keys (3050) while the bundle card is open
local STORE_SPACING = 1.0 -- RequestStorePurchase: one request a second at most
local INTRO_TIME = 0.9 -- seconds the lobby's entrance intro (LobbyScreen:PlayIntro) plays before the card may pop
local POPUP_POLL = 0.25
local LOBBY_ENTRY = true -- the lobby's chest button that reopens the card (runtime, in the lobby clone)
local HUD_INTRO_DELAY = 0.21 -- seconds after the room's OnCovered: its slit starts opening (stream D's timeline)
""")
rep("""local view: LobbyView.View? = nil
""",
"""local view: LobbyView.View? = nil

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
local joinPending = true -- this join's card popup hasn't happened yet (client memory: every rejoin pops again)
local lobbyIntroAt: number? = nil -- os.clock() of the lobby's last entrance intro
local popupPollAt = 0
local lastStoreAt = -math.huge
local giftsWaiting: { { BundleId: string, FromName: string, AsToken: boolean? } } = {}
local lobbyEntry: GuiButton? = nil
local roomToken = 0 -- bumps per room opening (a late HUD intro never plays into the next one)
""")

# 4. soon(): the shop's chest / skins entries open the card -----------------------------------------------------------
rep("""local function soon(button: GuiObject, what: string)
	Common.wobble(button)""",
"""-- (weapon showroom) a shop / editor entry ("Chests", "Skins") opens the bundle card; defined below
local showroomEntry: ((what: string) -> boolean)? = nil

local function soon(button: GuiObject, what: string)
	-- (weapon showroom) the shop's NORMAL CHEST slots and the SKINS buttons open the bundle card while one is on sale
	local entry = showroomEntry
	if (what == WeaponShopScreen.SoonChests or what == "Skins") and entry ~= nil and entry(what) then
		return
	end
	Common.wobble(button)""")

# 5. forward declaration for the overlays' sync in apply ----------------------------------------------------------------
rep("""local apply: (force: boolean?) -> ()
""",
"""local apply: (force: boolean?) -> ()
local syncOverlays: (p: Presentation) -> () -- (weapon showroom) the card / room leave when the lobby screen goes
local onStoreNotify: (kind: string, info: any, ok: boolean, reason: string?) -> () -- (weapon showroom) defined below
local syncStore: () -> () -- (weapon showroom) the buy / gift buttons follow the store and the profile
""")

# 6. refreshScreens: the room has its own character; the HUD's kills -----------------------------------------------------
rep("""	if view ~= nil and view:IsActive() then
		local loadout = selectedLoadout()
		local player = localPlayer()
		view:SetLook({""",
"""	if hudBinder ~= nil and roomOpen then
		hudBinder:SetKills(data.WeaponKills) -- (weapon showroom) the kills chip
	end
	if cardBinder ~= nil or hudBinder ~= nil then
		syncStore() -- (weapon showroom) owned bundles read OWNED even before the store's catalog
	end
	if view ~= nil and view:IsActive() and not roomOpen then
		local loadout = selectedLoadout()
		local player = localPlayer()
		view:SetLook({""")

# 7. showScreen: the lobby's entrance intro starts the card's clock --------------------------------------------------------
rep("""	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:PlayIntro()
	end
end""",
"""	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:PlayIntro()
		lobbyIntroAt = os.clock() -- (weapon showroom) the bundle card may pop once it has played
	end
end""")

# 8. apply: overlays first; no lobby shot changes while the room has the camera; no turning under the card / room ----------
rep("""	presented = p
	-- the lobby shot
	local lobbyView = view
	if lobbyView ~= nil then""",
"""	presented = p
	-- (weapon showroom) the bundle card and the room leave when their lobby screen goes (results, a vote, a deploy)
	syncOverlays(p)
	-- the lobby shot (the room suspends it while open)
	local lobbyView = view
	if lobbyView ~= nil and not roomOpen then""")
rep("""		lobbyView:SetTurnEnabled(p.Lobby and onAvatar and not settingsOpen and flow.Deploy == "Idle", onAvatar)""",
"""		lobbyView:SetTurnEnabled(p.Lobby and onAvatar and not settingsOpen and flow.Deploy == "Idle" and not cardOpen and not roomOpen, onAvatar)""")

# 9. routing: the card / room make the lobby's keys "busy" (off) -----------------------------------------------------------
rep("""		SettingsOpen = settingsOpen,
		Busy = flow.Deploy ~= "Idle",
	}""",
"""		SettingsOpen = settingsOpen,
		Busy = flow.Deploy ~= "Idle" or cardOpen or roomOpen, -- (weapon showroom) F never deploys under the card / room
	}""")
rep("""		-- gamepad Start: open (never toggle: the Roblox menu may open with it)
		if flow.Deploy ~= "Idle" then""",
"""		-- gamepad Start: open (never toggle: the Roblox menu may open with it)
		if flow.Deploy ~= "Idle" or cardOpen or roomOpen then""")
rep("""		if device == "Gamepad" and flow.Deploy == "Idle" then
			openSettings(false)
		end""",
"""		if device == "Gamepad" and flow.Deploy == "Idle" and not cardOpen and not roomOpen then
			openSettings(false)
		end""")

# 10. refreshDevice: the HUD's touch buttons ----------------------------------------------------------------------------------
rep("""	if lobbyBinder ~= nil then
		lobbyBinder:SetHints(InputRouting.keyText("Settings", device, padStyle))
	end
	apply(true)
end""",
"""	if lobbyBinder ~= nil then
		lobbyBinder:SetHints(InputRouting.keyText("Settings", device, padStyle))
	end
	if hudBinder ~= nil then
		hudBinder:SetDevice(device) -- (weapon showroom) FIRE / RELOAD / INSPECT on touch only
	end
	apply(true)
end""")

# 11. the showroom section, before the Input section ---------------------------------------------------------------------------
SHOWROOM = open(os.path.join(HERE, "showroom_section.lua"), encoding="utf-8").read()
rep("""------------------------------------------------------------------------------------------------
-- Input (ContextActionService; Escape is never bound)
------------------------------------------------------------------------------------------------""",
SHOWROOM + """------------------------------------------------------------------------------------------------
-- Input (ContextActionService; Escape is never bound by the lobby itself: the bundle card binds it while open)
------------------------------------------------------------------------------------------------""")

# 12. onNotify: the store's answers --------------------------------------------------------------------------------------------
rep("""	elseif kind == "LoadoutResult" then
		if not ok then""",
"""	elseif kind == "StoreCatalog" or kind == "StoreResult" or kind == "GiftReceived" then
		onStoreNotify(kind, info, ok, reason) -- (weapon showroom)
	elseif kind == "LoadoutResult" then
		if not ok then""")

# 13. step: card countdown, HUD animations, the join popup, gift toasts -------------------------------------------------------
rep("""	if shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Step(dt)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Step(dt)
	end
	apply(false)
end""",
"""	if shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
		editBinder:Step(dt)
	elseif shownScreen == Keys.UiScreens.WeaponShopScreen and shopBinder ~= nil then
		shopBinder:Step(dt)
	end
	stepShowroom(dt, now) -- (weapon showroom)
	apply(false)
end""")

# 14. inspect(): the showroom's state ----------------------------------------------------------------------------------------------
rep("""		View = if view ~= nil then view:GetState() else nil,
		Camera = if Workspace.CurrentCamera ~= nil then tostring(Workspace.CurrentCamera.CFrame.Position) else nil,
	}
end""",
"""		View = if view ~= nil then view:GetState() else nil,
		Camera = if Workspace.CurrentCamera ~= nil then tostring(Workspace.CurrentCamera.CFrame.Position) else nil,
		Showroom = showroomState(), -- (weapon showroom)
	}
end""")

# 15. devCommand: Bundle / Showroom / store simulation ---------------------------------------------------------------------------
rep("""	elseif command == "ShopSelect" then
		if shopBinder ~= nil then
			shopBinder:Select(arg.ItemId, arg.SkinId)
			return shopBinder:Inspect()
		end
		return nil
	end
	error("LobbyController.DevBridge: unknown command " .. tostring(command), 2)""",
"""	elseif command == "ShopSelect" then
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
	error("LobbyController.DevBridge: unknown command " .. tostring(command), 2)""")

# 16. bindScreens: the card, the HUD, the gift picker, the lobby's chest button ------------------------------------------------------
rep("""	if lobbyBinder == nil or loadoutsBinder == nil or editBinder == nil or shopBinder == nil then
		log:Warn("some lobby screens are missing (lobby %s, loadout %s, editor %s, shop %s)",
			tostring(lobbyBinder ~= nil), tostring(loadoutsBinder ~= nil), tostring(editBinder ~= nil), tostring(shopBinder ~= nil))
	end
end""",
"""	if lobbyBinder == nil or loadoutsBinder == nil or editBinder == nil or shopBinder == nil then
		log:Warn("some lobby screens are missing (lobby %s, loadout %s, editor %s, shop %s)",
			tostring(lobbyBinder ~= nil), tostring(loadoutsBinder ~= nil), tostring(editBinder ~= nil), tostring(shopBinder ~= nil))
	end
	bindShowroomScreens(lobbyGui) -- (weapon showroom)
end""")

# 17. Start: the room (it suspends the lobby view while open) --------------------------------------------------------------------
rep("""	view = LobbyView.new({ CharacterVisualController = CharacterVisualController, CameraController = CameraController })
	installDevBridge()""",
"""	view = LobbyView.new({ CharacterVisualController = CharacterVisualController, CameraController = CameraController })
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
	installDevBridge()""")

open(DST, "w", encoding="utf-8", newline="").write(s)
print("ok", len(s))

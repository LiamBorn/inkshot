"""Group 357 live: exact-text edits to Common.lua and LobbyController.lua (received/ = Studio before)."""
import sys

COMMON = [
("""		if plan.Root > 0 then
			local position, extent = authored[root].Position, authored[root].Size
			root.Position = position + UDim2.fromOffset(0, plan.Root)
			root.Size = extent - UDim2.fromOffset(0, plan.Root)
		end
""", """		if plan.Root > 0 then
			-- the top edge moves down by plan.Root and the bottom edge stays: a centre-anchored root (the Figma
			-- imports since Group 356) moves by the part of the shrink above its anchor
			local position, extent = authored[root].Position, authored[root].Size
			root.Position = position + UDim2.fromOffset(0, math.ceil(plan.Root * (1 - root.AnchorPoint.Y)))
			root.Size = extent - UDim2.fromOffset(0, plan.Root)
		end
"""),
]

CONTROLLER = [
("""	  Coins    (Figma Group 367 lobby, 2026-10-05) the lobby's coin counter follows the profile
	           (LobbyScreen:SetCurrency; gems show 0, the game has none); GAMEMODES, PASS and the + buttons
	           are "soon" like Inventory
""", """	  Coins    (Figma Group 367 lobby, 2026-10-05) the lobby's coin counter follows the profile
	           (LobbyScreen:SetCurrency; gems show 0, the game has none); GAMEMODES, PASS and the + buttons
	           are "soon" like Inventory
	  Loadouts (Figma Group 357, 2026-10-05) the LOADOUTS screen's big render shows the equipped loadout's
	           primary, so the avatar steps out there as in the editor and the shop (LoadoutScreen HasPreview);
	           its + buttons and emote wheel are "soon" (notices on that screen)
"""),
("""	if shownScreen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
""", """	if shownScreen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.LoadoutScreen and loadoutsBinder ~= nil then
		loadoutsBinder:Notice(text, nil)
	elseif shownScreen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then
"""),
("""local function showScreen(screen: string?)
	if screen == shownScreen then
		return
	end
	local previous = shownScreen
	shownScreen = screen
	if view ~= nil then
		-- the editor and the shop show their own big weapon: the avatar steps out of the shot meanwhile
		view:SetAvatarVisible(screen ~= Keys.UiScreens.LoadoutEditScreen and screen ~= Keys.UiScreens.WeaponShopScreen)
	end
""", """-- (Group 357) the loadout screen shows a big weapon render of its own: no avatar to show or turn there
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
"""),
("""	-- (Chat 38) turning the avatar: on the lobby and loadout screens (the avatar shows there), not under
	-- the settings panel, not while deploying; LB / RB do nothing else on those two screens
	if lobbyView ~= nil then
		local shown = shownScreen
		local onAvatar = shown == Keys.UiScreens.LobbyScreen or shown == Keys.UiScreens.LoadoutScreen
""", """	-- (Chat 38) turning the avatar: on the lobby and loadout screens (the avatar shows there; not on a loadout
	-- screen with its own render, Group 357), not under the settings panel, not while deploying; LB / RB do
	-- nothing else on those two screens
	if lobbyView ~= nil then
		local shown = shownScreen
		local onAvatar = shown == Keys.UiScreens.LobbyScreen or (shown == Keys.UiScreens.LoadoutScreen and not ownsPreview(shown))
"""),
("""	local closeArt = if loadoutGui ~= nil then Common.find(loadoutGui, "Screen.CloseBtn") else nil
""", """	-- the lobby's settings button wears a close button's art: the loadout screen's (Group 326) or, since Group 357
	-- has a BACK button instead, the shop's identical one
	local closeArt = (if loadoutGui ~= nil then Common.find(loadoutGui, "Screen.CloseBtn") else nil)
		or (if shopGui ~= nil then Common.find(shopGui, "Screen.CloseBtn") else nil)
"""),
("""			Back = function()
				dispatch({ Kind = "Back" })
			end,
		})
	end
	if editGui ~= nil then
""", """			Back = function()
				dispatch({ Kind = "Back" })
			end,
			Soon = soon, -- (Group 357) the + buttons and the emote wheel
		})
	end
	if editGui ~= nil then
"""),
]

def apply(src_path, out_path, edits):
    s = open(src_path, encoding="utf-8").read()
    for i, (old, new) in enumerate(edits, 1):
        n = s.count(old)
        if n != 1:
            sys.exit(f"{src_path} edit {i}: {n} matches for {old[:70]!r}")
        s = s.replace(old, new)
    open(out_path, "w", encoding="utf-8").write(s)
    h = 0
    for b in s.encode("utf-8"):
        h = (h * 31 + b) % 2**32
    print(f"{out_path}: {len(s.encode())} bytes, checksum {h}")

if __name__ == "__main__":
    apply("received/Common.lua", "Common.lua", COMMON)
    apply("received/LobbyController.lua", "LobbyController.lua", CONTROLLER)

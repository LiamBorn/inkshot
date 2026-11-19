--!strict
--[[
	ScreenPolicy — z-order, transitions and behaviour flags of the designer's screens (UiScreens).

	Layers (DisplayOrder base; the old code-built UI sits at FX 2-4, HUD 6, touch 7, map 20, judge /
	results overlay 30, menu backdrop 38, menus 40, status 45, ranked 50, menu transition 60, debug 1000):
	  Hud 8         GameplayHUDScreen                                   above the old HUD and touch controls
	  HudText 9     CombatTextScreen                                    hit / kill text over the HUD
	  Overlay 22    SplattedScreen, StageMapScreen,                     over the HUD, under menus
	                LeaderboardQuestsScreen (2026-10-10: held on Tab;
	                frees the cursor so the list scrolls)
	  Menu 40       LobbyScreen, WeaponsScreen (2026-10-13: replaces    exclusive: one menu screen at a time
	                (2026-10-19) GamemodesScreen (45), PassScreen (39)
	                the loadout cards and the loadout editor),
	                InventoryScreen (2026-10-13: crates + consumables),
	                WeaponShopScreen, GunPreviewScreen (the weapon
	                showroom's HUD; no fade: the room's TV transition
	                covers the swap)
	  Popup 46      MonetizationPackScreen (the bundle card)            over the menus without hiding them
	                                                                    (not exclusive), modal, frees the cursor
	                EquipScreen (2026-10-13: the Equip frame, Order 7 = 53, over the death card and
	                the lobby; EquipController)
	  Results 47    JudgingScreen, ResultsScreen, MapVotingScreen,     over menus
	                MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen (match end build: the round-end show)
	  Toast 55      QuestCompletedScreen (2026-10-11: the "Quest        in front of the HUD, overlays, menus, the bundle
	                Completed" banner, QuestController.QuestToast)     card and results; under the menu dim (56), the
	                                                                    settings panel and the ink transition; no cursor
	                MatchmakingScreen (2026-10-20: the search banner,   Order -1 = 54: over the menus and the Equip frame
	                MatchmakingController; reference/matchmaking)      (53), under the quest banner
	  Settings 57   SettingsScreen (2026-10-10: the SETTINGS panel,       over results and the menu dim (56) at the old
	                UIController Menus' Screens/Settings)               code-built panel's order; frees the cursor, modal
	  Transition 70 InkSplatterScreen                                   over everything (InkSplatter drives it)
	A screen's DisplayOrder = its layer's base + Order (later screens of a layer sit above earlier ones).
	Flags: Exclusive (showing it hides the other shown screens of its layer), FreeCursor (frees the mouse
	in gameplay while shown: InputController:SetCursorFree), Modal (gamepad selection is kept inside it:
	SelectionGroup on its root frames), OpenSound / CloseSound (UiFx cues, false = none).
	Transitions: "Fade" (transparency), "Pop" (fade + scale 0.94 -> 1), "Slide" (fade + rise from 6 %
	lower), "None". Reduced motion turns Pop / Slide into Fade.
	(2026-10-13, user request: "Whenever a user is opening a UI frame have the same spawning into a match effect";
	reference/ui_frame_open) OpenWipe = true: opening the screen plays the lobby SPAWN's splat wipe instead of its
	transition (UiScreens.OpenWipe): the loadouts, the loadout editor, the shop, the bundle card and the settings panel.
	Not the lobby screen (going back to it), the held Tab leaderboard / M map, the showroom HUD (its own TV cut), the
	results / vote / match-end screens, the HUD layers or the quest banner.
	Owner: Chat 30.
]]

export type LayerName = "Hud" | "HudText" | "Overlay" | "Menu" | "Popup" | "Results" | "Toast" | "Settings" | "Transition"
export type TransitionName = "Fade" | "Pop" | "Slide" | "None"

export type Layer = {
	DisplayOrder: number,
	Exclusive: boolean,
	FreeCursor: boolean,
	Modal: boolean,
}

export type ScreenRule = {
	Layer: LayerName,
	Order: number,
	Transition: TransitionName,
	OpenSound: (string | false)?,
	CloseSound: (string | false)?,
	FreeCursor: boolean?, -- overrides the layer
	OpenWipe: boolean?, -- (2026-10-13) opening it plays the SPAWN splat wipe (UiScreens.OpenWipe)
}

export type TransitionTiming = { In: number, Out: number }

local ScreenPolicy = {}

local LAYERS: { [LayerName]: Layer } = {
	Hud = { DisplayOrder = 8, Exclusive = false, FreeCursor = false, Modal = false },
	HudText = { DisplayOrder = 9, Exclusive = false, FreeCursor = false, Modal = false },
	Overlay = { DisplayOrder = 22, Exclusive = false, FreeCursor = false, Modal = false },
	Menu = { DisplayOrder = 40, Exclusive = true, FreeCursor = true, Modal = true },
	Popup = { DisplayOrder = 46, Exclusive = false, FreeCursor = true, Modal = true }, -- (2026-10-08) over the menus
	Results = { DisplayOrder = 47, Exclusive = false, FreeCursor = true, Modal = true },
	-- (2026-10-11) the "Quest Completed" banner: in front of everything you play with, never takes the cursor
	Toast = { DisplayOrder = 55, Exclusive = false, FreeCursor = false, Modal = false },
	-- (2026-10-10) the SETTINGS panel: where the old code-built panel (InkMenu, settings-only mode) sat
	Settings = { DisplayOrder = 57, Exclusive = false, FreeCursor = true, Modal = true },
	Transition = { DisplayOrder = 70, Exclusive = false, FreeCursor = false, Modal = false },
}

local OPEN: string = "UiOpen"
local CLOSE: string = "UiClose"

-- stylua: ignore
local SCREENS: { [string]: ScreenRule } = {
	GameplayHUDScreen = { Layer = "Hud", Order = 0, Transition = "Fade" },
	CombatTextScreen  = { Layer = "HudText", Order = 0, Transition = "None" },
	SplattedScreen    = { Layer = "Overlay", Order = 0, Transition = "Fade", FreeCursor = true },
	StageMapScreen    = { Layer = "Overlay", Order = 1, Transition = "Pop", FreeCursor = true, OpenSound = OPEN, CloseSound = CLOSE },
	-- (2026-10-10) the Tab leaderboard: a quick fade, no sound (held open and shut often), the mouse free to scroll it
	LeaderboardQuestsScreen = { Layer = "Overlay", Order = 2, Transition = "Fade", FreeCursor = true },
	LobbyScreen       = { Layer = "Menu", Order = 0, Transition = "Fade" },
	WeaponsScreen     = { Layer = "Menu", Order = 1, Transition = "Pop", OpenSound = OPEN, CloseSound = CLOSE, OpenWipe = true }, -- (2026-10-13)
	-- (2026-10-13, Inventory build; reference/inventory) Menu Order 2 = DisplayOrder 42 (45 is CrateOverlay's)
	InventoryScreen   = { Layer = "Menu", Order = 2, Transition = "Pop", OpenSound = OPEN, CloseSound = CLOSE, OpenWipe = true },
	WeaponShopScreen  = { Layer = "Menu", Order = 3, Transition = "Pop", OpenSound = OPEN, CloseSound = CLOSE, OpenWipe = true },
	GunPreviewScreen  = { Layer = "Menu", Order = 4, Transition = "None" }, -- (2026-10-08) the showroom's TV transition covers it
	-- (2026-10-19, LobbyHUDNew build; reference/lobby_hud_new) the lobby's Gamemodes screen (D1) and Pass screen (D2,
	-- this week's quests): menus one level above the lobby, opened with the SPAWN splat wipe. Display orders must be
	-- unique and 41-44 / 46+ are taken: Gamemodes takes 45, Pass 39 (under the lobby: the Menu layer is exclusive, so
	-- the lobby is hidden while either shows)
	GamemodesScreen   = { Layer = "Menu", Order = 5, Transition = "Pop", OpenSound = OPEN, CloseSound = CLOSE, OpenWipe = true },
	PassScreen        = { Layer = "Menu", Order = -1, Transition = "Pop", OpenSound = OPEN, CloseSound = CLOSE, OpenWipe = true },
	-- (2026-10-29, Lobby Minimal C15; reference/lobby_minimal/build/crates) the crate opening's results frame: Menu (the
	-- exclusive layer swaps it with the Inventory), DisplayOrder 38; CrateOpenScreen plays its own K1 (no transition, no cues)
	CrateOpenScreen   = { Layer = "Menu", Order = -2, Transition = "None", OpenSound = false, CloseSound = false },
	-- (2026-11-08, PartyUI build; reference/party_ui/build/CHANGES.md) the party screen: Menu (the exclusive layer hides the
	-- lobby under it), DisplayOrder 37; opens with the SPAWN splat wipe (its own entrance lands as the hole opens, PLAN M1);
	-- Back fades it out (0.14 s; PLAN M13's fade)
	PartyScreen       = { Layer = "Menu", Order = -3, Transition = "Fade", OpenSound = OPEN, CloseSound = CLOSE, OpenWipe = true },
	-- (2026-11-11, Update List build; reference/update_list/build/CONTRACT.md) the WHAT'S NEW screen: Menu (the exclusive layer
	-- hides the lobby HUD; the world stays behind its 80 % scrim), DisplayOrder 36; the SPAWN splat wipe from the top bar (D2);
	-- its join pop opens with no wipe (the controller passes Wipe = false, PLAN M14)
	UpdateListScreen  = { Layer = "Menu", Order = -4, Transition = "Fade", OpenSound = OPEN, CloseSound = CLOSE, OpenWipe = true },
	MonetizationPackScreen = { Layer = "Popup", Order = 0, Transition = "Fade", OpenSound = OPEN, CloseSound = CLOSE, OpenWipe = true }, -- (2026-10-08)
	JudgingScreen     = { Layer = "Results", Order = 0, Transition = "Fade" },
	ResultsScreen     = { Layer = "Results", Order = 1, Transition = "Slide", OpenSound = OPEN },
	MapVotingScreen   = { Layer = "Results", Order = 2, Transition = "Fade", OpenSound = OPEN, CloseSound = CLOSE }, -- (2026-11-17, Pick A Map) a plain fade: the binder's entrance (M1) carries the open
	-- (match end build, 2026-10-09) the round-end show; MatchHud shows them with no transition (RoundEnd draws them)
	MVPWinnerScreen   = { Layer = "Results", Order = 3, Transition = "None" },
	JudgingMeterScreen = { Layer = "Results", Order = 4, Transition = "None" },
	Top5PlayersScreen = { Layer = "Results", Order = 5, Transition = "None" },
	-- (2026-10-10) the SETTINGS panel (Menus/Screens/SettingsDesigner); the menu facade plays its own open / back cues
	SettingsScreen    = { Layer = "Settings", Order = 0, Transition = "Pop", OpenSound = false, CloseSound = false, OpenWipe = true },
	-- (2026-10-11) the quest banner moves on its own (QuestToast): no transition, no sound
	QuestCompletedScreen = { Layer = "Toast", Order = 0, Transition = "None", OpenSound = false, CloseSound = false },
	-- (2026-10-20, matchmaking build; reference/matchmaking/build/CONTRACT.md) the search banner (MatchmakingController
	-- moves it): DisplayOrder 54, over the menus (39-45) and the Equip frame (53), under the quest banner (55), the
	-- settings panel (57) and the ink transition (70); never takes the cursor; no transition, no sound, no open wipe
	MatchmakingScreen = { Layer = "Toast", Order = -1, Transition = "None", OpenSound = false, CloseSound = false },
	-- (2026-10-13, Equip frame; reference/equip_frame) the loadout picker (EquipController animates it): over the
	-- death card on respawn, over the lobby at SPAWN (its own backdrop); DisplayOrder 53: above the results,
	-- under the quest banner; no transition, no sound, no open wipe
	EquipScreen       = { Layer = "Popup", Order = 7, Transition = "None", FreeCursor = true, OpenSound = false, CloseSound = false },
	InkSplatterScreen = { Layer = "Transition", Order = 0, Transition = "None" },
}

-- Seconds per preset (In = show, Out = hide).
local TRANSITIONS: { [TransitionName]: TransitionTiming } = {
	Fade = { In = 0.18, Out = 0.14 },
	Pop = { In = 0.24, Out = 0.16 },
	Slide = { In = 0.3, Out = 0.2 },
	None = { In = 0, Out = 0 },
}

for _, list in { LAYERS :: any, SCREENS :: any, TRANSITIONS :: any } do
	for _, item in list do
		table.freeze(item)
	end
	table.freeze(list)
end

ScreenPolicy.Layers = LAYERS
ScreenPolicy.Screens = SCREENS
ScreenPolicy.Transitions = TRANSITIONS

-- The rule of a screen (unknown screens: an Overlay screen with a Fade).
function ScreenPolicy.rule(name: string): ScreenRule
	return ScreenPolicy.Screens[name] or { Layer = "Overlay", Order = 9, Transition = "Fade" }
end

function ScreenPolicy.layer(name: string): Layer
	return ScreenPolicy.Layers[ScreenPolicy.rule(name).Layer]
end

function ScreenPolicy.displayOrder(name: string): number
	local rule = ScreenPolicy.rule(name)
	return ScreenPolicy.Layers[rule.Layer].DisplayOrder + rule.Order
end

function ScreenPolicy.freesCursor(name: string): boolean
	local rule = ScreenPolicy.rule(name)
	if rule.FreeCursor ~= nil then
		return rule.FreeCursor
	end
	return ScreenPolicy.Layers[rule.Layer].FreeCursor
end

-- The transition actually used (reduced motion: Pop / Slide -> Fade).
function ScreenPolicy.transitionFor(name: string, requested: TransitionName?, reducedMotion: boolean): TransitionName
	local transition: TransitionName = requested or ScreenPolicy.rule(name).Transition
	if reducedMotion and (transition == "Pop" or transition == "Slide") then
		return "Fade"
	end
	return transition
end

return ScreenPolicy

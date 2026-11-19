#!/usr/bin/env python3
"""Live leaderboard on Tab (2026-10-10): received/MatchHud.lua -> MatchHud.lua,
received/GameplayScreen.lua -> GameplayScreen.lua, received/InputConfig.lua -> InputConfig.lua,
received/Keys.lua -> Keys.lua, received/ScreenPolicy.lua -> ScreenPolicy.lua, received/KeyHints.lua -> KeyHints.lua."""
import pathlib
import sys

HERE = pathlib.Path(__file__).parent


class Patch:
    def __init__(self, name: str):
        self.name = name
        self.src = (HERE / "received" / f"{name}.lua").read_text()

    def sub(self, old: str, new: str, count: int = 1):
        found = self.src.count(old)
        if found != count:
            sys.exit(f"{self.name}: expected {count} x {old[:80]!r}, found {found}")
        self.src = self.src.replace(old, new)

    def save(self):
        (HERE / f"{self.name}.lua").write_text(self.src)
        print("ok", self.name, len(self.src))


# --- MatchHud ---------------------------------------------------------------------------------------------------
p = Patch("MatchHud")
p.sub(
    """	  MapVotingScreen                        the map vote (RotationState Voting / Loading) unless closed; (Chat 43)
	                                         closing it (X) brings the lobby back (OnVoteClosed); the lobby's
	                                         VOTE plate reopens it while it runs (:ReopenVote)
""",
    """	  MapVotingScreen                        the map vote (RotationState Voting / Loading) unless closed; (Chat 43)
	                                         closing it (X) brings the lobby back (OnVoteClosed); the lobby's
	                                         VOTE plate reopens it while it runs (:ReopenVote)
	  LeaderboardQuestsScreen                (2026-10-10, user request) the leaderboard while Tab is held where the
	                                         round HUD may show (also splatted; not over the open stage map;
	                                         keyboard only for now): every player of the round, one section per
	                                         team (Screens/LeaderboardScreen). Its Quests panel belongs to the
	                                         weekly quests work (QuestController); MatchHud only shows the screen
""",
)
p.sub(
    """local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
""",
    """local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
""",
)
p.sub(
    """local Top5PlayersScreen: any = optionalModule(script, { "Screens", "Top5PlayersScreen" })
""",
    """local Top5PlayersScreen: any = optionalModule(script, { "Screens", "Top5PlayersScreen" })
-- (2026-10-10, user request) the Tab leaderboard, guarded the same way (a broken module: no board, the HUD runs)
local LeaderboardScreen: any = optionalModule(script, { "Screens", "LeaderboardScreen" })
""",
)
p.sub(
    """local HISTORY_SIZE = 80
""",
    """-- (2026-10-10) the leaderboard's screen (nil while Keys has none)
local BOARD_SCREEN: string? = (SCREENS :: any).LeaderboardQuestsScreen
local HISTORY_SIZE = 80
""",
)
p.sub(
    """	Mvp: any?,
	Meter: any?,
	Top5: any?,
}
""",
    """	Mvp: any?,
	Meter: any?,
	Top5: any?,
	Leaderboard: any?, -- (2026-10-10) Screens/LeaderboardScreen: the Tab leaderboard
}
""",
)
p.sub(
    """	_previewMap: boolean,
	_keysDevice: Device?,""",
    """	_previewMap: boolean,
	_previewBoard: boolean, -- (2026-10-10) preview only: hold the leaderboard open (no Tab there)
	_keysDevice: Device?,""",
)
p.sub(
    """		_previewMap = false,
		_keysDevice = nil,""",
    """		_previewMap = false,
		_previewBoard = false,
		_keysDevice = nil,""",
)
p.sub(
    """	if screens.Abilities ~= nil then
		screens.Abilities:Reset()
	end
	if screens.Splatted ~= nil then
		screens.Splatted:Hide()
	end
""",
    """	if screens.Abilities ~= nil then
		screens.Abilities:Reset()
	end
	if screens.Leaderboard ~= nil then
		screens.Leaderboard:Reset() -- (2026-10-10) rebuilt from the new source's roster
	end
	if screens.Splatted ~= nil then
		screens.Splatted:Hide()
	end
""",
)
p.sub(
    """	try(SCREENS.MapVotingScreen, function(gui: ScreenGui)
		screens.Voting = MapVotingScreen.new(gui, store, function(mapId: string)
			self:_vote(mapId)
		end, function()
			self:_closeVote()
		end)
	end)
	self._ready = true
""",
    """	try(SCREENS.MapVotingScreen, function(gui: ScreenGui)
		screens.Voting = MapVotingScreen.new(gui, store, function(mapId: string)
			self:_vote(mapId)
		end, function()
			self:_closeVote()
		end)
	end)
	-- (2026-10-10, user request) the Tab leaderboard (last: the screens before it keep their order)
	if LeaderboardScreen ~= nil and BOARD_SCREEN ~= nil then
		try(BOARD_SCREEN, function(gui: ScreenGui)
			screens.Leaderboard = LeaderboardScreen.new(gui, store)
		end)
	end
	self._ready = true
""",
)
p.sub(
    """--[[
	Which designer screens should show now (pure policy over the store; `mapHeld` = the Map action).
	(Chat 40) `splatted`: the death screen is up (RespawnFlow until the swap) — the GameplayHUDScreen and the
	CombatTextScreen hide, only the death screen shows (the stage map can still be held open).
	(Chat 43) `roundEnd`: what the round-end sequence shows (RoundEnd:Step): the JudgingScreen (the end
	callout, the judge) and when the results board is up; without it the results show as soon as they may.
]]
function MatchHud.wanted(
	store: Store,
	visible: boolean,
	mapHeld: boolean,
	dismissedResults: string?,
	closedVote: ClosedVote?,
	splatted: boolean?,
	roundEnd: RoundEnd.Wants?
): { [string]: boolean }
""",
    """--[[
	Which designer screens should show now (pure policy over the store; `mapHeld` = the Map action).
	(Chat 40) `splatted`: the death screen is up (RespawnFlow until the swap) — the GameplayHUDScreen and the
	CombatTextScreen hide, only the death screen shows (the stage map can still be held open).
	(Chat 43) `roundEnd`: what the round-end sequence shows (RoundEnd:Step): the JudgingScreen (the end
	callout, the judge) and when the results board is up; without it the results show as soon as they may.
	(2026-10-10) `boardHeld`: Tab is held: the leaderboard shows wherever the round HUD may (also splatted), but not
	over the open stage map.
]]
function MatchHud.wanted(
	store: Store,
	visible: boolean,
	mapHeld: boolean,
	dismissedResults: string?,
	closedVote: ClosedVote?,
	splatted: boolean?,
	roundEnd: RoundEnd.Wants?,
	boardHeld: boolean?
): { [string]: boolean }
""",
)
p.sub(
    """			wanted[name] = inResults and roundEnd ~= nil and (roundEnd :: any)[want] == true
		end
	end
	return wanted
end
""",
    """			wanted[name] = inResults and roundEnd ~= nil and (roundEnd :: any)[want] == true
		end
	end
	if BOARD_SCREEN ~= nil then
		wanted[BOARD_SCREEN :: string] = allowed and boardHeld == true and not mapHeld
	end
	return wanted
end
""",
)
p.sub(
    """--[[
	(2026-10-07, user request) The death screen steps aside while the stage map is open""",
    """--[[
	(2026-10-10, user request: "To open this click Tab"; hold to show, keyboard only for now) Tab is read straight from
	UserInputService, like the admin bar's "\\": a keyboard-only InputConfig action breaks the Glyphs and
	CrossPlatform/Coverage specs (every action needs a pad and a touch input). Not while a TextBox has focus (Roblox
	chat, the admin bar's own Tab completion). A "Scoreboard" action bound later in InputConfig takes over.
]]
local function boardHeld(self: MatchHud): boolean
	if self._sourceKind ~= "Live" then
		return self._previewBoard
	end
	if KeyHints.isBound("Scoreboard") then
		local input = self._options.Input
		if input ~= nil and type(input.IsDown) == "function" then
			local ok, down = pcall(input.IsDown, input, "Scoreboard")
			return ok and down == true
		end
		return false
	end
	return UserInputService:IsKeyDown(Enum.KeyCode.Tab) and UserInputService:GetFocusedTextBox() == nil
end

--[[
	(2026-10-07, user request) The death screen steps aside while the stage map is open""",
)
p.sub(
    """		self._respawn:HidesHud(),
		self._roundEndWants or { Judge = false, Board = showResults }
	)
""",
    """		self._respawn:HidesHud(),
		self._roundEndWants or { Judge = false, Board = showResults },
		boardHeld(self)
	)
""",
)
p.sub(
    """	-- (the results board is drawn by RoundEnd above)
	local voting = screens.Voting
""",
    """	-- (2026-10-10) the Tab leaderboard: rebuilt on roster changes also while hidden, so it opens complete
	local board = screens.Leaderboard
	if board ~= nil then
		stepScreen(self, "Leaderboard", function()
			board:Step(BOARD_SCREEN ~= nil and wanted[BOARD_SCREEN :: string] == true)
		end)
	end
	-- (the results board is drawn by RoundEnd above)
	local voting = screens.Voting
""",
)
p.sub(
    """-- Preview only: hold the map open (no Map input there).
function MatchHud.SetPreviewMap(self: MatchHud, open: boolean)
	self._previewMap = open
end
""",
    """-- Preview only: hold the map open (no Map input there).
function MatchHud.SetPreviewMap(self: MatchHud, open: boolean)
	self._previewMap = open
end

-- (2026-10-10) Preview only: hold the leaderboard open (no Tab there).
function MatchHud.SetPreviewBoard(self: MatchHud, open: boolean)
	self._previewBoard = open
end
""",
)
p.sub(
    """			Top5 = if screens.Top5 ~= nil then screens.Top5:Inspect() else nil,
			Stage = if self._show ~= nil then self._show:Inspect() else nil,
		},
""",
    """			Top5 = if screens.Top5 ~= nil then screens.Top5:Inspect() else nil,
			Stage = if self._show ~= nil then self._show:Inspect() else nil,
		},
		Leaderboard = if screens.Leaderboard ~= nil then screens.Leaderboard:Inspect() else nil, -- (2026-10-10)
""",
)
p.sub(
    """	for _, screen in { screens.Gameplay, screens.Results, screens.Voting, screens.Mvp, screens.Meter, screens.Top5 } :: { any } do""",
    """	for _, screen in { screens.Gameplay, screens.Results, screens.Voting, screens.Mvp, screens.Meter, screens.Top5, screens.Leaderboard } :: { any } do""",
)
p.sub(
    """	  (2026-10-06) :MountMinimap(content?)   :GetMinimapFrame() -> GuiObject?   :PreviewPolish(args) (DevBridge)
""",
    """	  (2026-10-06) :MountMinimap(content?)   :GetMinimapFrame() -> GuiObject?   :PreviewPolish(args) (DevBridge)
	  (2026-10-10) :SetPreviewBoard(open) (previews: hold the leaderboard open)
""",
)
p.save()

# --- GameplayScreen: the map card's key cap (comments only; MAP_ON_TAB turns false by itself) -------------------
g = Patch("GameplayScreen")
g.sub(
    """-- (2026-10-06) Tab holds the map on keyboards (InputConfig's Map action): the card shows the designer's "TAB".
""",
    """-- (2026-10-06) Tab holds the map on keyboards (InputConfig's Map action): the card shows the designer's "TAB".
-- (2026-10-10, user request: the map stays on M only, Tab holds the leaderboard) InputConfig's Map is M again, so
-- this is false and the card shows the Map key ("M").
""",
)
g.sub(
    """-- The minimap card's key cap: "TAB" on keyboards while Tab holds the map, else the Map key ("" on touch).
""",
    """-- The minimap card's key cap: "TAB" on keyboards while Tab holds the map, else the Map key ("M"; "" on touch).
""",
)
g.sub(
    """	-- (2026-10-08) the key bar: Grenade = the sub weapon's key (G), Leaderboard = the scoreboard's (TAB / VIEW)
""",
    """	-- (2026-10-08) the key bar: Grenade = the sub weapon's key (G), Leaderboard = the scoreboard's (TAB; (2026-10-10)
	-- keyboard only for now: no key on a pad, where the Leaderboard shortcut hides)
""",
)
g.sub(
    """		local key = Ui.find(root, pair[1] .. ".Keycap.Key")
		if key ~= nil and key:IsA("TextLabel") then
			key.Text = KeyHints.text(pair[2], device)
		end
	end
""",
    """		local key = Ui.find(root, pair[1] .. ".Keycap.Key")
		if key ~= nil and key:IsA("TextLabel") then
			key.Text = KeyHints.text(pair[2], device)
		end
	end
	-- (2026-10-10) the Leaderboard shortcut only where it has a key (keyboard: TAB)
	local boardShortcut = Ui.gui(root, "KeyBar.LeaderboardShortcut")
	if boardShortcut ~= nil then
		boardShortcut.Visible = KeyHints.text("Scoreboard", device) ~= ""
	end
""",
)
g.save()

# --- InputConfig: Tab leaves the Map ----------------------------------------------------------------------------
i = Patch("InputConfig")
i.sub(
    """		-- Wave H (Chat 32, for Chat 34's key hints): M is the primary key; Tab still holds the map until
		-- a Scoreboard action takes it (WAVE_H §4.8).
		Keys = { Enum.KeyCode.M, Enum.KeyCode.Tab },
""",
    """		-- Wave H (Chat 32, for Chat 34's key hints): M is the primary key. (2026-10-10, user request) M only: Tab
		-- holds the leaderboard now (MatchHud reads Tab itself: a keyboard-only action has no place here, see the
		-- Glyphs and CrossPlatform/Coverage specs).
		Keys = { Enum.KeyCode.M },
""",
)
i.save()

# --- Keys: the screen --------------------------------------------------------------------------------------------
k = Patch("Keys")
k.sub(
    """		Top5PlayersScreen = "Top5PlayersScreen",
	},
""",
    """		Top5PlayersScreen = "Top5PlayersScreen",
		-- (2026-10-10) the Tab leaderboard (MatchHud) with the weekly quests panel (QuestController)
		LeaderboardQuestsScreen = "LeaderboardQuestsScreen",
	},
""",
)
k.save()

# --- ScreenPolicy -----------------------------------------------------------------------------------------------
s = Patch("ScreenPolicy")
s.sub(
    """	  Overlay 22    SplattedScreen, StageMapScreen                      over the HUD, under menus
""",
    """	  Overlay 22    SplattedScreen, StageMapScreen,                     over the HUD, under menus
	                LeaderboardQuestsScreen (2026-10-10: held on Tab;
	                frees the cursor so the list scrolls)
""",
)
s.sub(
    """	StageMapScreen    = { Layer = "Overlay", Order = 1, Transition = "Pop", FreeCursor = true, OpenSound = OPEN, CloseSound = CLOSE },
""",
    """	StageMapScreen    = { Layer = "Overlay", Order = 1, Transition = "Pop", FreeCursor = true, OpenSound = OPEN, CloseSound = CLOSE },
	-- (2026-10-10) the Tab leaderboard: a quick fade, no sound (held open and shut often), the mouse free to scroll it
	LeaderboardQuestsScreen = { Layer = "Overlay", Order = 2, Transition = "Fade", FreeCursor = true },
""",
)
s.save()

# --- KeyHints: no pad key for the leaderboard yet ---------------------------------------------------------------
h = Patch("KeyHints")
h.sub(
    """	Scoreboard = { KeyboardMouse = "TAB", Gamepad = "VIEW" },
""",
    """	Scoreboard = { KeyboardMouse = "TAB", Gamepad = "" }, -- (2026-10-10) keyboard only for now (VIEW holds the map)
""",
)
h.save()

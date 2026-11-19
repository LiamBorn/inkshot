"""Quest banner live (2026-10-11): patches the pulled sources (code/mirror) into code/new/<Short>.lua and keeps the
originals in code/before/<Short>.lua. Every replacement must match exactly once. Run from code/."""
import os, shutil

MIRROR = "mirror"
C = "StarterPlayer.StarterPlayerScripts.Client.Controllers"
FILES = {
    "QuestEvents": C + ".QuestController.QuestEvents",
    "QuestController": C + ".QuestController",
    "HudCallouts": C + ".UIController.MatchHud.Screens.HudCallouts",
    "Keys": "ReplicatedStorage.Shared.Types.Keys",
    "ScreenPolicy": C + ".UiScreens.ScreenPolicy",
    "UiScreensSpec": "ServerStorage.Tests.UIKit.UiScreens.spec",
    "ContractsSpec": "ServerStorage.Tests.UIKit.Contracts.spec",
    "UiTemplatesLiveSpec": "ServerStorage.Tests.UIKit.Integration.UiTemplatesLive.spec",
}
os.makedirs("before", exist_ok=True)
os.makedirs("new", exist_ok=True)


def sub(text, old, new, name):
    n = text.count(old)
    assert n == 1, f"{name}: expected 1 match, got {n}: {old[:70]!r}"
    return text.replace(old, new)


def patch(short, edits):
    src = open(os.path.join(MIRROR, FILES[short] + ".lua"), encoding="utf-8", newline="").read()
    shutil.copyfile(os.path.join(MIRROR, FILES[short] + ".lua"), os.path.join("before", short + ".lua"))
    for old, new in edits:
        src = sub(src, old, new, short)
    open(os.path.join("new", short + ".lua"), "w", encoding="utf-8", newline="").write(src)
    print("patched", short, len(src.encode("utf-8")))


# ---------------------------------------------------------------- QuestEvents
patch("QuestEvents", [
    (
        "	  QuestEvents.reset()                                 specs: no holds, no coins seen\n",
        "	  QuestEvents.reset()                                 specs: no holds, no coins seen, no banner\n"
        "	(2026-10-11, quest banner; reference/quest_toast_live/CHANGES.md) QuestController's QuestToast shows the owner's\n"
        "	completions on their own screen (QuestCompletedScreen); while it is bound the HUD's call-out stands down:\n"
        "	  QuestEvents.setBanner(bound)                        QuestController: the banner is bound (true) / gone (false)\n"
        "	  QuestEvents.hasBanner() -> boolean                  HudCallouts: skip its own QUEST COMPLETE! call-out\n",
    ),
    (
        "local holds: { [string]: Hold } = {}\nlocal lastCoins: number? = nil\n",
        "local holds: { [string]: Hold } = {}\nlocal lastCoins: number? = nil\n"
        "local bannerBound = false -- (2026-10-11, quest banner) QuestController's QuestToast is bound\n",
    ),
    (
        "function QuestEvents.reset()\n\ttable.clear(holds)\n\tlastCoins = nil\nend\n",
        "-- (2026-10-11, quest banner) the \"Quest Completed\" banner shows the owner's completions (QuestController)\n"
        "function QuestEvents.setBanner(bound: boolean)\n\tbannerBound = bound == true\nend\n\n"
        "function QuestEvents.hasBanner(): boolean\n\treturn bannerBound\nend\n\n"
        "function QuestEvents.reset()\n\ttable.clear(holds)\n\tlastCoins = nil\n\tbannerBound = false\nend\n",
    ),
])

# ---------------------------------------------------------------- HudCallouts
patch("HudCallouts", [
    (
        "	shows \"QUEST COMPLETE! +500 Coins\" in the notification pill instead. Eruptions from the lobby puppet have no HUD.\n",
        "	shows \"QUEST COMPLETE! +500 Coins\" in the notification pill instead. Eruptions from the lobby puppet have no HUD.\n"
        "	(2026-10-11, quest banner; reference/quest_toast_live/CHANGES.md) While QuestController's QuestToast is bound\n"
        "	(QuestEvents.hasBanner: the \"Quest Completed\" banner on its own screen) none of this is queued: the banner shows it.\n",
    ),
    (
        "		table.insert(self._questConnections, events.Started:Connect(function(info: any)\n"
        "			if type(info) == \"table\" and info.Lobby ~= true then\n",
        "		table.insert(self._questConnections, events.Started:Connect(function(info: any)\n"
        "			-- (2026-10-11, quest banner) the \"Quest Completed\" banner (QuestController.QuestToast) shows it instead\n"
        "			local banner = type(events.hasBanner) == \"function\" and events.hasBanner() == true\n"
        "			if type(info) == \"table\" and info.Lobby ~= true and not banner then\n",
    ),
])

# ---------------------------------------------------------------- Keys
patch("Keys", [
    (
        "		SettingsScreen = \"SettingsScreen\",\n\t},\n",
        "		SettingsScreen = \"SettingsScreen\",\n"
        "		-- (2026-10-11) the \"Quest Completed\" banner (QuestController.QuestToast; ScreenPolicy \"Toast\")\n"
        "		QuestCompletedScreen = \"QuestCompletedScreen\",\n\t},\n",
    ),
])

# ---------------------------------------------------------------- ScreenPolicy
patch("ScreenPolicy", [
    (
        "	  Results 47    JudgingScreen, ResultsScreen, MapVotingScreen,     over menus\n"
        "	                MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen (match end build: the round-end show)\n",
        "	  Results 47    JudgingScreen, ResultsScreen, MapVotingScreen,     over menus\n"
        "	                MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen (match end build: the round-end show)\n"
        "	  Toast 55      QuestCompletedScreen (2026-10-11: the \"Quest        in front of the HUD, overlays, menus, the bundle\n"
        "	                Completed\" banner, QuestController.QuestToast)     card and results; under the menu dim (56), the\n"
        "	                                                                    settings panel and the ink transition; no cursor\n",
    ),
    (
        "export type LayerName = \"Hud\" | \"HudText\" | \"Overlay\" | \"Menu\" | \"Popup\" | \"Results\" | \"Settings\" | \"Transition\"\n",
        "export type LayerName = \"Hud\" | \"HudText\" | \"Overlay\" | \"Menu\" | \"Popup\" | \"Results\" | \"Toast\" | \"Settings\" | \"Transition\"\n",
    ),
    (
        "	Results = { DisplayOrder = 47, Exclusive = false, FreeCursor = true, Modal = true },\n",
        "	Results = { DisplayOrder = 47, Exclusive = false, FreeCursor = true, Modal = true },\n"
        "	-- (2026-10-11) the \"Quest Completed\" banner: in front of everything you play with, never takes the cursor\n"
        "	Toast = { DisplayOrder = 55, Exclusive = false, FreeCursor = false, Modal = false },\n",
    ),
    (
        "	SettingsScreen    = { Layer = \"Settings\", Order = 0, Transition = \"Pop\", OpenSound = false, CloseSound = false },\n",
        "	SettingsScreen    = { Layer = \"Settings\", Order = 0, Transition = \"Pop\", OpenSound = false, CloseSound = false },\n"
        "	-- (2026-10-11) the quest banner moves on its own (QuestToast): no transition, no sound\n"
        "	QuestCompletedScreen = { Layer = \"Toast\", Order = 0, Transition = \"None\", OpenSound = false, CloseSound = false },\n",
    ),
])


TOAST_FUNCTIONS = """------------------------------------------------------------------------------------------------
-- (2026-10-11, quest banner) QuestToast on QuestCompletedScreen
------------------------------------------------------------------------------------------------

-- The round-end show started: a round's banner leaves early (never a lobby banner's).
local function roundEnding(lobby: boolean): boolean
	if lobby then
		return false
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if phase == "Ended" or phase == "Results" then
		return true
	end
	for _, name in ROUND_END_SCREENS do
		if UiScreens:IsShown(name) then
			return true
		end
	end
	return false
end

-- The HUD screen whose parts the banner covers (the banner screen's CoverScreen attribute), shown or not.
local function coverRoot(): Instance?
	local gui = toastGui
	local name = if gui ~= nil then gui:GetAttribute("CoverScreen") else nil
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local hud = UiScreens:Get(name)
	if hud == nil then
		return nil
	end
	return hud:FindFirstChild("Screen") or hud
end

local function bindToast(gui: ScreenGui?)
	if gui == nil or toast ~= nil then
		return
	end
	local name = QuestController.ToastScreenName
	local ok, result = pcall(QuestToast.bind, gui, {
		Show = function()
			UiScreens:Show(name, { Transition = "None", Sound = false })
		end,
		Hide = function()
			UiScreens:Hide(name, { Transition = "None", Sound = false })
		end,
		CoverRoot = coverRoot,
		Interrupted = roundEnding,
		Reduced = function(): boolean
			return UiScreens.Fx.IsReducedMotion()
		end,
	})
	if not ok then
		log:Warn("could not bind the quest banner: %s", tostring(result))
		return
	end
	if result == nil then
		log:Warn("%s has no Screen.Banner (Glow, Plate, Clip.Content, Check): no quest banner", name)
		return
	end
	local bound = result :: QuestToast.Toast
	toast = bound
	toastGui = gui
	QuestEvents.setBanner(true)
	local now = os.clock()
	for _, moment in pendingToasts do
		if moment.Kind == "Start" then
			bound:Queue(moment.Info, now)
		elseif moment.Key ~= nil then
			bound:Done(moment.Key :: string, now)
		end
	end
	table.clear(pendingToasts)
end

local function onQuestStarted(info: any)
	local bound = toast
	if bound ~= nil then
		bound:Queue(info, os.clock())
	elseif #pendingToasts < 8 then
		table.insert(pendingToasts, { Kind = "Start", Info = info, Key = nil })
	end
end

local function onQuestFinished(key: string)
	local bound = toast
	if bound ~= nil then
		bound:Done(key, os.clock())
	elseif #pendingToasts < 8 then
		table.insert(pendingToasts, { Kind = "Done", Info = nil, Key = key })
	end
end

-- Studio previews: the banner as if a quest paid data.Amount (no coins move; the coins are "in" after DoneAfter s).
local function previewToast(data: any): boolean
	local bound = toast
	if bound == nil or type(data) ~= "table" then
		return false
	end
	previews += 1
	local key = "Preview:" .. previews
	local now = os.clock()
	local queued = bound:Queue({
		Key = key,
		Text = if type(data.Text) == "string" then data.Text else "Preview quest",
		Amount = if type(data.Amount) == "number" then data.Amount else 500,
		Kind = if type(data.Kind) == "string" then data.Kind else "Coins",
		Lobby = data.Lobby == true,
	}, now)
	local after = if type(data.DoneAfter) == "number" then data.DoneAfter else 0
	if after <= 0 then
		bound:Done(key, now)
	else
		task.delay(after, function()
			local current = toast
			if current ~= nil then
				current:Done(key, os.clock())
			end
		end)
	end
	return queued
end

"""

# ---------------------------------------------------------------- QuestController
patch("QuestController", [
    (
        "	Studio only: QuestController.DevBridge (BindableFunction): \"State\", \"Inject\" <Quests view>, \"Clear\".\n"
        "	Nothing yields in require, Init or Start.\n",
        "	Studio only: QuestController.DevBridge (BindableFunction): \"State\", \"Inject\" <Quests view>, \"Clear\"; (2026-10-11)\n"
        "	\"Toast\" { Amount?, Kind?, Text?, Lobby?, DoneAfter? } (a preview banner; pays nothing), \"ToastState\", \"ToastClear\".\n"
        "	(2026-10-11, quest banner; reference/quest_toast_live/CHANGES.md) The child QuestToast shows each of the player's own\n"
        "	completed quests on QuestCompletedScreen (the Figma \"Quest Completed\" banner, in front of everything): it starts\n"
        "	with the coin eruption (QuestEvents.Started), holds 3-5 s, closes on its check and zooms into the top right; in a\n"
        "	round the HUD's score bar and kill bar (the screen's CoverParts) step aside meanwhile. Bound like the panel\n"
        "	(UiScreens), stepped every frame; while it is bound QuestEvents.hasBanner() is true and the HUD's own QUEST\n"
        "	COMPLETE! call-out stands down.\n"
        "	Nothing yields in require, Init or Start.\n",
    ),
    (
        "local QuestPanel = require(script.QuestPanel)\n",
        "local QuestPanel = require(script.QuestPanel)\n"
        "local QuestEvents = require(script.QuestEvents)\n"
        "local QuestToast = require(script.QuestToast) -- (2026-10-11, quest banner)\n",
    ),
    (
        "QuestController.ScreenName = ((Keys.UiScreens :: any).LeaderboardQuestsScreen or \"LeaderboardQuestsScreen\") :: string\n",
        "QuestController.ScreenName = ((Keys.UiScreens :: any).LeaderboardQuestsScreen or \"LeaderboardQuestsScreen\") :: string\n"
        "-- (2026-10-11, quest banner) the \"Quest Completed\" banner's screen\n"
        "QuestController.ToastScreenName = ((Keys.UiScreens :: any).QuestCompletedScreen or \"QuestCompletedScreen\") :: string\n",
    ),
    (
        "local bridge: BindableFunction? = nil\n",
        "local bridge: BindableFunction? = nil\n"
        "-- (2026-10-11, quest banner)\n"
        "local toast: QuestToast.Toast? = nil\n"
        "local toastGui: ScreenGui? = nil\n"
        "local pendingToasts: { { Kind: string, Info: any, Key: string? } } = {} -- quest moments before the bind\n"
        "local previews = 0\n"
        "local stepWarnings = 0\n"
        "local ROUND_END_SCREENS = { \"MVPWinnerScreen\", \"JudgingMeterScreen\", \"Top5PlayersScreen\", \"ResultsScreen\", \"JudgingScreen\" }\n",
    ),
    (
        "local function onStep(dt: number)\n"
        "	local current = panel\n"
        "	if current == nil then\n"
        "		return\n"
        "	end\n",
        "local function onStep(dt: number)\n"
        "	local banner = toast -- (2026-10-11, quest banner)\n"
        "	if banner ~= nil then\n"
        "		local ok, err = pcall(function()\n"
        "			banner:Step(os.clock())\n"
        "		end)\n"
        "		if not ok and stepWarnings < 3 then\n"
        "			stepWarnings += 1\n"
        "			log:Warn(\"quest banner step failed: %s\", tostring(err))\n"
        "		end\n"
        "	end\n"
        "	local current = panel\n"
        "	if current == nil then\n"
        "		return\n"
        "	end\n",
    ),
    (
        "local function installDevBridge()\n",
        TOAST_FUNCTIONS + "local function installDevBridge()\n",
    ),
    (
        "		elseif command == \"Clear\" then\n"
        "			QuestController:SetQuests(nil)\n"
        "		elseif command ~= \"State\" then\n",
        "		elseif command == \"Clear\" then\n"
        "			QuestController:SetQuests(nil)\n"
        "		elseif command == \"Toast\" then\n"
        "			previewToast(argument)\n"
        "		elseif command == \"ToastClear\" then\n"
        "			if toast ~= nil then\n"
        "				(toast :: QuestToast.Toast):Clear()\n"
        "			end\n"
        "		elseif command ~= \"State\" and command ~= \"ToastState\" then\n",
    ),
    (
        "	local name = QuestController.ScreenName\n"
        "	-- bound already (it usually is not: UiScreens binds after boot), or whenever UiScreens binds it\n"
        "	bind(UiScreens:Get(name))\n"
        "	table.insert(connections, UiScreens.Bound:Connect(function(boundName: string)\n"
        "		if boundName == name then\n"
        "			bind(UiScreens:Get(name))\n"
        "		end\n"
        "	end))\n"
        "	table.insert(connections, UiScreens.Ready:Connect(function()\n"
        "		bind(UiScreens:Get(name))\n"
        "	end))\n",
        "	local name = QuestController.ScreenName\n"
        "	local toastName = QuestController.ToastScreenName\n"
        "	-- bound already (it usually is not: UiScreens binds after boot), or whenever UiScreens binds it\n"
        "	bind(UiScreens:Get(name))\n"
        "	bindToast(UiScreens:Get(toastName))\n"
        "	table.insert(connections, UiScreens.Bound:Connect(function(boundName: string)\n"
        "		if boundName == name then\n"
        "			bind(UiScreens:Get(name))\n"
        "		elseif boundName == toastName then\n"
        "			bindToast(UiScreens:Get(toastName))\n"
        "		end\n"
        "	end))\n"
        "	table.insert(connections, UiScreens.Ready:Connect(function()\n"
        "		bind(UiScreens:Get(name))\n"
        "		bindToast(UiScreens:Get(toastName))\n"
        "	end))\n"
        "	-- (2026-10-11, quest banner) the eruption's moments drive the banner\n"
        "	table.insert(connections, QuestEvents.Started:Connect(onQuestStarted))\n"
        "	table.insert(connections, QuestEvents.Finished:Connect(onQuestFinished))\n",
    ),
    (
        "	screenGui = nil\n"
        "	questsFrame = nil\n"
        "	quests = nil\n",
        "	if toast ~= nil then\n"
        "		(toast :: QuestToast.Toast):Destroy()\n"
        "		toast = nil\n"
        "	end\n"
        "	toastGui = nil\n"
        "	table.clear(pendingToasts)\n"
        "	QuestEvents.setBanner(false)\n"
        "	screenGui = nil\n"
        "	questsFrame = nil\n"
        "	quests = nil\n",
    ),
    (
        "		Panel = if panel ~= nil then (panel :: QuestPanel.Panel):Inspect() else nil,\n",
        "		Panel = if panel ~= nil then (panel :: QuestPanel.Panel):Inspect() else nil,\n"
        "		Toast = if toast ~= nil then (toast :: QuestToast.Toast):Inspect() else nil, -- (2026-10-11, quest banner)\n",
    ),
])

# ---------------------------------------------------------------- specs: 19 -> 20 screens
patch("UiScreensSpec", [
    ("-- UIKit/UiScreens (Chat 30): the z-order / transition policy of the 19 designer screens, the\n",
     "-- UIKit/UiScreens (Chat 30): the z-order / transition policy of the 20 designer screens, the\n"),
    (
        "		t.it(\"has a rule for each of the 19 screens with unique display orders\", function()\n"
        "			-- (weapon showroom, 2026-10-08) + MonetizationPackScreen, GunPreviewScreen; (match end build, 2026-10-09)\n"
        "			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen,\n"
        "			-- SettingsScreen\n"
        "			t.expect(#SCREEN_NAMES).toBe(19)\n",
        "		t.it(\"has a rule for each of the 20 screens with unique display orders\", function()\n"
        "			-- (weapon showroom, 2026-10-08) + MonetizationPackScreen, GunPreviewScreen; (match end build, 2026-10-09)\n"
        "			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen,\n"
        "			-- SettingsScreen; (2026-10-11) + QuestCompletedScreen\n"
        "			t.expect(#SCREEN_NAMES).toBe(20)\n",
    ),
    (
        "			t.expect(order(\"GameplayHUDScreen\")).toBeGreaterThan(7)\n"
        "			t.expect(order(\"InkSplatterScreen\")).toBeGreaterThan(60)\n"
        "		end)\n",
        "			t.expect(order(\"GameplayHUDScreen\")).toBeGreaterThan(7)\n"
        "			t.expect(order(\"InkSplatterScreen\")).toBeGreaterThan(60)\n"
        "		end)\n\n"
        "		t.it(\"puts the quest banner in front of the HUD, overlays, menus and results; under settings and the splatter\", function()\n"
        "			-- (2026-10-11, reference/quest_toast_live/CHANGES.md) the \"Quest Completed\" banner (QuestController.QuestToast)\n"
        "			local banner = ScreenPolicy.displayOrder(\"QuestCompletedScreen\")\n"
        "			for _, name in SCREEN_NAMES do\n"
        "				local rule = ScreenPolicy.Screens[name]\n"
        "				if name ~= \"QuestCompletedScreen\" and rule.Layer ~= \"Settings\" and rule.Layer ~= \"Transition\" then\n"
        "					t.expect(ScreenPolicy.displayOrder(name)).toBeLessThan(banner)\n"
        "				end\n"
        "			end\n"
        "			t.expect(banner).toBeLessThan(ScreenPolicy.displayOrder(\"SettingsScreen\"))\n"
        "			t.expect(banner).toBeLessThan(ScreenPolicy.displayOrder(\"InkSplatterScreen\"))\n"
        "			t.expect(banner).toBeLessThan(56) -- the old code-built menu dim\n"
        "			t.expect(ScreenPolicy.freesCursor(\"QuestCompletedScreen\")).toBe(false)\n"
        "			t.expect(ScreenPolicy.rule(\"QuestCompletedScreen\").Transition).toBe(\"None\")\n"
        "		end)\n",
    ),
    (
        "		-- appeared): the 19 screens the game binds must all be there with a design size; extra screens are allowed.\n"
        "		t.it(\"include the 19 Keys.UiScreens screens, each with a design size (extra designer screens allowed)\", function()\n",
        "		-- appeared): the 20 screens the game binds must all be there with a design size; extra screens are allowed.\n"
        "		t.it(\"include the 20 Keys.UiScreens screens, each with a design size (extra designer screens allowed)\", function()\n",
    ),
])
patch("ContractsSpec", [
    (
        "			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen,\n"
        "			-- SettingsScreen\n"
        "			t.expect(screens).toBe(19)\n",
        "			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen,\n"
        "			-- SettingsScreen; (2026-10-11) + QuestCompletedScreen\n"
        "			t.expect(screens).toBe(20)\n",
    ),
])
patch("UiTemplatesLiveSpec", [
    ("	* UiTemplateService moved StarterGui.UI to ReplicatedStorage.UITemplates at boot: the 19 screens, no\n",
     "	* UiTemplateService moved StarterGui.UI to ReplicatedStorage.UITemplates at boot: the 20 screens, no\n"),
    ("		t.expect(report.Screens >= 19).toBe(true)\n",
     "		t.expect(report.Screens >= 20).toBe(true) -- (2026-10-11) + QuestCompletedScreen\n"),
])
print("ok")

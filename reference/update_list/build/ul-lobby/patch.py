# ul-lobby (Update List build, 2026-11-11): the exact-string hunks this session pushes, applied to the exact
# before copies in before/ (pulled from Studio, checksums = ServerStorage.UpdateList_Rollback.<Name>_before).
# python3 -I patch.py  -> after/<file>, hunks.json (multi_edit edits per script), lengths + (h*31+byte) % 2^32 checksums.
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
T = "\t"

def ck(b: bytes) -> int:
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h

HUNKS = {}

# ------------------------------------------------------------------ HudCorner (D1, D2, D23)
HUNKS["HudCorner.lua"] = [
    (
        "Settings -> actions.Settings() (today's open wipe); the other four\n"
        "\t                  aren't built: the button shakes and its pill reads \"Soon!\" for 1.35 s. X / pad B closes it; nothing",
        "Settings -> actions.Settings() (today's open wipe); News reads \"Update\n"
        "\t                  List\" and opens it (2026-11-11, D1 / D23: HudCorner.openRoute); the other three, and News without\n"
        "\t                  that route, aren't built: the button shakes and its pill reads \"Soon!\" for 1.35 s. X / pad B closes\n"
        "\t                  it; nothing",
    ),
    (
        "\tNews = \"News\",\n",
        "\tNews = \"Update List\", -- (2026-11-11, Update List D1) the key, the NewsBtn part and its icon stay News\n",
    ),
    (
        "HudCorner.SoonShow = 1.35 -- s the pill reads \"Soon!\"\n",
        "HudCorner.SoonShow = 1.35 -- s the pill reads \"Soon!\"\n"
        "-- (2026-11-11, Update List build D1 / D2 / D23; reference/update_list/build/ul-lobby/CHANGES.md) News opens the lobby's\n"
        "-- route \"UpdateList\" (LobbyFlow.ScreenNames; LobbyController opens it through UpdateListController, a Menu screen like\n"
        "-- Party, with the SPAWN wipe)\n"
        "HudCorner.NewsRoute = \"UpdateList\"\n"
        "\n"
        "-- A top bar button opening a lobby screen (HudPolished.openScreen's rule, stricter): the lobby's actions.Has(route)\n"
        "-- must say yes (for \"UpdateList\": its screen is bound, UpdateListController is there with Enabled on, and the log has an\n"
        "-- update: D23) and actions.Open(route) must not answer false (the controller wasn't ready). Anything else, an error\n"
        "-- included, is false: today's shake + \"Soon!\".\n"
        "function HudCorner.openRoute(actions: any, route: string): boolean\n"
        "\tif type(actions) ~= \"table\" or type(actions.Has) ~= \"function\" or type(actions.Open) ~= \"function\" then\n"
        "\t\treturn false\n"
        "\tend\n"
        "\tlocal okHas, has = pcall(actions.Has, route)\n"
        "\tif not okHas or has ~= true then\n"
        "\t\treturn false\n"
        "\tend\n"
        "\tlocal okOpen, opened = pcall(actions.Open, route)\n"
        "\treturn okOpen and opened ~= false\n"
        "end\n",
    ),
    (
        "\t\t\tresult = \"settings\"\n\t\telse\n",
        "\t\t\tresult = \"settings\"\n"
        "\t\telseif key == \"News\" and HudCorner.openRoute(actions, HudCorner.NewsRoute) then\n"
        "\t\t\t-- (2026-11-11, Update List D1 / D2) the Update List opens (its SPAWN wipe); without the route: Soon! below\n"
        "\t\t\tresult = \"route\"\n"
        "\t\telse\n",
    ),
]

# ------------------------------------------------------------------ LobbyFlow (the route, D22)
HUNKS["LobbyFlow.lua"] = [
    (
        "| \"Pass\" | \"Party\"\n",
        "| \"Pass\" | \"Party\" | \"UpdateList\"\n",
    ),
    (
        "\tParty = \"PartyScreen\",\n",
        "\tParty = \"PartyScreen\",\n"
        "\t-- (2026-11-11, Update List build D1 / D22; reference/update_list/build/ul-lobby/CHANGES.md) the top bar's Update List\n"
        "\t-- (UpdateListController opens it: News, and the join's pop D14)\n"
        "\tUpdateList = \"UpdateListScreen\",\n",
    ),
    (
        "or screen == \"Pass\" or screen == \"Party\" then\n",
        "or screen == \"Pass\" or screen == \"Party\" or screen == \"UpdateList\" then\n"
        "\t\t-- (2026-11-11, Update List build D22) the Update List too, like Party\n",
    ),
]

# ------------------------------------------------------------------ LobbyController (actions, OpenScreen opts, D14)
UL_BLOCK = (
    "\n"
    "--[[\n"
    "\t(2026-11-11, Update List build D1 / D2 / D14 / D22 / D23; reference/update_list/PLAN.md section 8, build/ul-lobby/CHANGES.md)\n"
    "\tThe top bar's News button opens the Update List: Controllers.UpdateListController (required lazily, so the lobby never\n"
    "\tdepends on it) opens the flow's \"UpdateList\" route, a Menu screen like Party (the SPAWN wipe from the top bar, none\n"
    "\tfor the join's pop: OpenScreen(screen, { Wipe = false })). Has(\"UpdateList\") is false (= the top bar's \"Soon!\") while\n"
    "\tits screen isn't bound, the controller is missing or its Enabled attribute is false, or UpdateLogModel.latest() is 0\n"
    "\t(D23: never an empty screen). The join's pop (D14) goes first through the bundle card's gate\n"
    "\t(MonetizationPackScreen.updateListDecision); the card waits while the Update List is open or still owed\n"
    "\t(PopContext.UpdateList). Module fields, not locals (the top level is at the 200-local limit).\n"
    "]]\n"
    "LobbyController.UpdateListPop =\n"
    "\t{ Pending = true, Tries = 0, MaxTries = 12, Reason = \"\", Result = \"\", Warned = false, ProfileAt = -1, Settle = 0.5 }\n"
    "\n"
    "-- Controllers.UpdateListController (nil: not there, or it failed to load)\n"
    "function LobbyController.updateListController(): any\n"
    "\tlocal ok, controller = pcall(function(): any\n"
    "\t\tlocal module = script.Parent:FindFirstChild(\"UpdateListController\")\n"
    "\t\treturn if module ~= nil and module:IsA(\"ModuleScript\") then require(module) :: any else nil\n"
    "\tend)\n"
    "\treturn if ok then controller else nil\n"
    "end\n"
    "\n"
    "-- the controller is there and switched on (its Enabled attribute: false = News says \"Soon!\" again)\n"
    "function LobbyController.updateListOn(): boolean\n"
    "\tlocal module = script.Parent:FindFirstChild(\"UpdateListController\")\n"
    "\treturn module ~= nil and module:IsA(\"ModuleScript\") and module:GetAttribute(\"Enabled\") ~= false\n"
    "end\n"
    "\n"
    "-- the newest Update in Shared.Config.UpdateLog (UpdateLogModel.latest(); 0: no valid block, or no model)\n"
    "function LobbyController.updateListLatest(): number\n"
    "\tlocal ok, latest = pcall(function(): any\n"
    "\t\tlocal module = ReplicatedStorage.Shared:FindFirstChild(\"UpdateLogModel\")\n"
    "\t\treturn if module ~= nil and module:IsA(\"ModuleScript\") then (require(module) :: any).latest() else 0\n"
    "\tend)\n"
    "\treturn if ok and type(latest) == \"number\" then latest else 0\n"
    "end\n"
    "\n"
    "-- the Update List may open: its route and bound screen, the controller on, an update in the log\n"
    "function LobbyController.updateListReady(): boolean\n"
    "\tlocal name = LobbyFlow.ScreenNames.UpdateList\n"
    "\treturn name ~= nil\n"
    "\t\tand UiScreens:Get(name) ~= nil\n"
    "\t\tand LobbyController.updateListOn()\n"
    "\t\tand LobbyController.updateListLatest() > 0\n"
    "end\n"
    "\n"
    "-- opens it through its controller (Source \"TopBar\": the SPAWN wipe; \"Join\": none); false = not opened\n"
    "function LobbyController.openUpdateList(source: string): boolean\n"
    "\tif not LobbyController.updateListReady() then\n"
    "\t\treturn false\n"
    "\tend\n"
    "\tlocal controller = LobbyController.updateListController()\n"
    "\tif controller == nil or type(controller.Open) ~= \"function\" then\n"
    "\t\treturn false\n"
    "\tend\n"
    "\tlocal ok, opened = pcall(controller.Open, controller, { Source = source })\n"
    "\tif not ok then\n"
    "\t\tlog:Warn(\"UpdateListController:Open failed: %s\", tostring(opened))\n"
    "\tend\n"
    "\treturn ok and opened ~= false\n"
    "end\n"
    "\n"
    "-- (D14) one popup poll (stepShowroom, every POPUP_POLL s) while this join's Update List pop or bundle card is owed: the\n"
    "-- Update List decides first (once per new update, the card's gate); true while it is open or still owed (the card waits)\n"
    "function LobbyController.updateListStep(now: number, contextOf: (number) -> any, cardPending: boolean): boolean\n"
    "\tlocal pop = LobbyController.UpdateListPop\n"
    "\tif not pop.Pending and not cardPending then\n"
    "\t\treturn false\n"
    "\tend\n"
    "\tlocal controller = LobbyController.updateListController()\n"
    "\tif pop.Pending then\n"
    "\t\tlocal ctx = contextOf(now)\n"
    "\t\t-- ShouldAutoOpen() answers false until the profile (its LastSeenUpdate setting) is in, so the gate's Known is this\n"
    "\t\t-- client's profile (not the store's catalog), and only once it has been here for a moment (Settle s)\n"
    "\t\tif pop.ProfileAt < 0 and synced.Source ~= \"None\" then\n"
    "\t\t\tpop.ProfileAt = now\n"
    "\t\tend\n"
    "\t\tlocal name = LobbyFlow.ScreenNames.UpdateList\n"
    "\t\tlocal gate: MonetizationPackScreen.UpdateListContext = {\n"
    "\t\t\tPending = true,\n"
    "\t\t\tInLobby = ctx.InLobby == true,\n"
    "\t\t\tLobbyScreen = ctx.LobbyScreen == true,\n"
    "\t\t\tBusy = ctx.Busy == true,\n"
    "\t\t\tIntroDone = ctx.IntroDone == true,\n"
    "\t\t\tKnown = pop.ProfileAt >= 0 and now - pop.ProfileAt >= pop.Settle,\n"
    "\t\t\tWaited = tonumber(ctx.Waited) or 0,\n"
    "\t\t\tTripBack = ctx.TripBack,\n"
    "\t\t\tController = controller ~= nil and LobbyController.updateListOn(),\n"
    "\t\t\tBound = name ~= nil and UiScreens:Get(name) ~= nil,\n"
    "\t\t\tLatest = LobbyController.updateListLatest(),\n"
    "\t\t\tWanted = true,\n"
    "\t\t}\n"
    "\t\t-- ask the controller (it reads LastSeenUpdate) only once everything else says Show\n"
    "\t\tif MonetizationPackScreen.updateListReason(gate) == \"Show\" then\n"
    "\t\t\tlocal ok, wanted = pcall(function(): any\n"
    "\t\t\t\treturn controller:ShouldAutoOpen()\n"
    "\t\t\tend)\n"
    "\t\t\tgate.Wanted = ok and wanted == true\n"
    "\t\tend\n"
    "\t\tlocal reason = MonetizationPackScreen.updateListReason(gate)\n"
    "\t\tlocal decision = MonetizationPackScreen.updateListDecision(gate)\n"
    "\t\tpop.Reason = reason\n"
    "\t\tif decision == \"Show\" then\n"
    "\t\t\tif LobbyController.openUpdateList(\"Join\") then\n"
    "\t\t\t\tpop.Pending, pop.Result = false, \"Shown\"\n"
    "\t\t\t\tlog:Info(\"join Update List opened (Update %s)\", tostring(gate.Latest))\n"
    "\t\t\telse\n"
    "\t\t\t\tpop.Tries += 1\n"
    "\t\t\t\tif pop.Tries >= pop.MaxTries then\n"
    "\t\t\t\t\tpop.Pending, pop.Result = false, \"OpenFailed\"\n"
    "\t\t\t\t\tlog:Info(\"join Update List skipped (OpenFailed)\")\n"
    "\t\t\t\tend\n"
    "\t\t\tend\n"
    "\t\telseif decision == \"Skip\" then\n"
    "\t\t\tpop.Pending, pop.Result = false, reason\n"
    "\t\t\tlog:Info(\"join Update List skipped (%s)\", reason)\n"
    "\t\tend\n"
    "\tend\n"
    "\tif pop.Pending then\n"
    "\t\treturn true\n"
    "\tend\n"
    "\tif controller ~= nil and type(controller.IsOpen) == \"function\" then\n"
    "\t\tlocal ok, open = pcall(controller.IsOpen, controller)\n"
    "\t\treturn ok and open == true\n"
    "\tend\n"
    "\treturn false\n"
    "end\n"
    "\n"
    "-- stepShowroom's call: updateListStep in a pcall, so a broken or rolled-back piece never stops the bundle card (warned once)\n"
    "function LobbyController.updateListPoll(now: number, contextOf: (number) -> any, cardPending: boolean): boolean\n"
    "\tlocal ok, busy = pcall(LobbyController.updateListStep, now, contextOf, cardPending)\n"
    "\tif not ok then\n"
    "\t\tlocal pop = LobbyController.UpdateListPop\n"
    "\t\tif not pop.Warned then\n"
    "\t\t\tpop.Warned = true\n"
    "\t\t\tlog:Warn(\"Update List join pop failed: %s\", tostring(busy))\n"
    "\t\tend\n"
    "\t\treturn false\n"
    "\tend\n"
    "\treturn busy == true\n"
    "end\n"
)

HUNKS["LobbyController.lua"] = [
    (
        "\t\tWipe = if back then false else nil,\n",
        "\t\t-- (2026-11-11, Update List D14 / M14) OpenScreen(screen, { Wipe = false }): this open plays no wipe (the join's pop)\n"
        "\t\tWipe = if back or LobbyController.NoWipeOpen == screen then false else nil,\n",
    ),
    (
        "\t\tJoinPending = joinPending,\n",
        "\t\tJoinPending = joinPending,\n"
        "\t\tUpdateListPop = table.clone(LobbyController.UpdateListPop), -- (2026-11-11, Update List D14) the join's pop\n",
    ),
    (
        "\t\t-- (2026-10-08) no decision before the card is bound (a late card: the join's popup would be lost)\n"
        "\t\tif joinPending and cardBinder ~= nil then\n"
        "\t\t\tlocal ctx = popupContext(now)\n",
        "\t\t-- (2026-11-11, Update List D14) its join pop decides first; the card waits while it is open or still owed\n"
        "\t\tlocal updateListBusy = LobbyController.updateListPoll(now, popupContext, joinPending)\n"
        "\t\t-- (2026-10-08) no decision before the card is bound (a late card: the join's popup would be lost)\n"
        "\t\tif joinPending and cardBinder ~= nil then\n"
        "\t\t\tlocal ctx = popupContext(now)\n"
        "\t\t\tctx.UpdateList = updateListBusy\n",
    ),
    (
        "\t\t\tOpen = function(screen: string)\n"
        "\t\t\t\t-- (2026-10-29, Lobby Minimal) Shop / Pass -> the coming-soon frame (LobbyController.soonRoute)\n"
        "\t\t\t\tdispatch({ Kind = \"Open\", Screen = LobbyController.soonRoute(screen) :: any })\n"
        "\t\t\tend,\n",
        "\t\t\tOpen = function(screen: string): any\n"
        "\t\t\t\t-- (2026-11-11, Update List D1 / D2) the top bar's News: UpdateListController opens it (false: it didn't)\n"
        "\t\t\t\tif screen == \"UpdateList\" then\n"
        "\t\t\t\t\treturn LobbyController.openUpdateList(\"TopBar\")\n"
        "\t\t\t\tend\n"
        "\t\t\t\t-- (2026-10-29, Lobby Minimal) Shop / Pass -> the coming-soon frame (LobbyController.soonRoute)\n"
        "\t\t\t\tdispatch({ Kind = \"Open\", Screen = LobbyController.soonRoute(screen) :: any })\n"
        "\t\t\t\treturn nil\n"
        "\t\t\tend,\n",
    ),
    (
        "\t\t\tHas = function(screen: string): boolean\n"
        "\t\t\t\tlocal name = LobbyFlow.ScreenNames[screen]\n",
        "\t\t\tHas = function(screen: string): boolean\n"
        "\t\t\t\t-- (2026-11-11, Update List D1 / D23) also its controller on and an update in the log (\"Soon!\" otherwise)\n"
        "\t\t\t\tif screen == \"UpdateList\" then\n"
        "\t\t\t\t\treturn LobbyController.updateListReady()\n"
        "\t\t\t\tend\n"
        "\t\t\t\tlocal name = LobbyFlow.ScreenNames[screen]\n",
    ),
    (
        "function LobbyController:OpenScreen(screen: string): boolean\n"
        "\treturn dispatch({ Kind = \"Open\", Screen = LobbyController.soonRoute(screen) :: any }) == true\n"
        "end\n",
        "function LobbyController:OpenScreen(screen: string, opts: { Wipe: boolean? }?): boolean\n"
        "\t-- (2026-11-11, Update List D14 / M14) opts.Wipe = false: this open plays no SPAWN wipe (showScreen reads NoWipeOpen)\n"
        "\tlocal route = LobbyController.soonRoute(screen)\n"
        "\tLobbyController.NoWipeOpen = if type(opts) == \"table\" and opts.Wipe == false then LobbyFlow.ScreenNames[route] else nil\n"
        "\tlocal ok, changed = pcall(dispatch, { Kind = \"Open\", Screen = route :: any })\n"
        "\tLobbyController.NoWipeOpen = nil\n"
        "\tif not ok then\n"
        "\t\terror(changed, 0)\n"
        "\tend\n"
        "\treturn changed == true\n"
        "end\n" + UL_BLOCK,
    ),
]

# ------------------------------------------------------------------ MonetizationPackScreen (the gate, D14)
HUNKS["MonetizationPackScreen.lua"] = [
    (
        "price). Studio still pops it (its test purchases work).\n]]",
        "price). Studio still pops it (its test purchases work).\n"
        "\t(2026-11-11, Update List build D14; reference/update_list/build/ul-lobby/CHANGES.md) The Update List's own join pop goes\n"
        "\tfirst through the same gate (updateListReason / updateListDecision); PopContext.UpdateList = true (it is open, or still\n"
        "\towed this join) makes this card wait (reason \"UpdateList\").\n"
        "]]",
    ),
    (
        "\tBuyable: boolean?, -- the bundle can be bought here (MonetizationPackScreen.buyable): live, its product exists\n}\n",
        "\tBuyable: boolean?, -- the bundle can be bought here (MonetizationPackScreen.buyable): live, its product exists\n"
        "\t-- (2026-11-11, Update List D14) nil = as before\n"
        "\tUpdateList: boolean?, -- the Update List is open, or its join pop is still owed (it goes first: this card waits)\n"
        "}\n"
        "\n"
        "-- (2026-11-11, Update List D14) the Update List's join pop: this card's gate + its own facts (updateListReason)\n"
        "export type UpdateListContext = {\n"
        "\tPending: boolean, -- this join's Update List pop hasn't been decided yet\n"
        "\tInLobby: boolean,\n"
        "\tLobbyScreen: boolean,\n"
        "\tBusy: boolean,\n"
        "\tIntroDone: boolean,\n"
        "\tKnown: boolean, -- the profile (its settings: LastSeenUpdate) arrived\n"
        "\tWaited: number,\n"
        "\tTripBack: boolean?,\n"
        "\tController: boolean, -- Controllers.UpdateListController is there and on (its Enabled attribute isn't false)\n"
        "\tBound: boolean, -- its screen (UpdateListScreen) is bound\n"
        "\tLatest: number, -- UpdateLogModel.latest() (0: an empty log, D23)\n"
        "\tWanted: boolean?, -- UpdateListController:ShouldAutoOpen() (a new update, AutoOpen on, not shown this session)\n"
        "}\n",
    ),
    (
        "\tAway = \"Wait\",\n\tUnknown = \"Wait\",\n}",
        "\tAway = \"Wait\",\n\tUnknown = \"Wait\",\n"
        "\t-- (2026-11-11, Update List D14) this card waits for the Update List; the Update List's own reasons\n"
        "\tUpdateList = \"Wait\",\n"
        "\tOff = \"Skip\",\n"
        "\tEmpty = \"Skip\",\n"
        "\tUnbound = \"Skip\",\n"
        "\tSeen = \"Skip\",\n"
        "}",
    ),
    (
        "| \"NoBundle\" (owned / nothing on sale) | \"Unbuyable\".",
        "| \"NoBundle\" (owned / nothing on sale) | \"Unbuyable\" |\n"
        "\t\"UpdateList\" (2026-11-11: the Update List is open or its join pop still owed: it goes first, D14).",
    ),
    (
        "\t\treturn \"Away\"\n\tend\n\tif not ctx.Known and ctx.Waited < MonetizationPackScreen.KnownWait then\n",
        "\t\treturn \"Away\"\n\tend\n"
        "\t-- (2026-11-11, Update List D14) the Update List goes first: wait while it is open or still owed this join\n"
        "\tif ctx.UpdateList == true then\n"
        "\t\treturn \"UpdateList\"\n"
        "\tend\n"
        "\tif not ctx.Known and ctx.Waited < MonetizationPackScreen.KnownWait then\n",
    ),
    (
        "function MonetizationPackScreen.popDecision(ctx: PopContext): Decision\n"
        "\treturn DECISIONS[MonetizationPackScreen.popReason(ctx)]\n"
        "end\n",
        "function MonetizationPackScreen.popDecision(ctx: PopContext): Decision\n"
        "\treturn DECISIONS[MonetizationPackScreen.popReason(ctx)]\n"
        "end\n"
        "\n"
        "--[[\n"
        "\t(2026-11-11, Update List build D14; reference/update_list/PLAN.md section 8) the Update List opens by itself once per new\n"
        "\tupdate after the loading screen, before this card, through this card's gate: never on a trip back from a match, only\n"
        "\ton the lobby's main screen with its intro played and nothing busy, the profile known (or KnownWait seconds). Reasons:\n"
        "\t\"Show\" | \"Done\" (decided already) | \"TripBack\" | \"Off\" (no UpdateListController, or its Enabled is false) | \"Empty\"\n"
        "\t(no update in the log, D23) | \"Away\" | \"Unknown\" (the profile or the screen not there yet) | \"Unbound\" (still no\n"
        "\tscreen after KnownWait) | \"Seen\" (ShouldAutoOpen() is false: nothing new for this player, AutoOpen off, shown).\n"
        "]]\n"
        "function MonetizationPackScreen.updateListReason(ctx: UpdateListContext): string\n"
        "\tif not ctx.Pending then\n"
        "\t\treturn \"Done\"\n"
        "\tend\n"
        "\tif ctx.TripBack == true then\n"
        "\t\treturn \"TripBack\"\n"
        "\tend\n"
        "\tif not ctx.Controller then\n"
        "\t\treturn \"Off\"\n"
        "\tend\n"
        "\tif ctx.Latest <= 0 then\n"
        "\t\treturn \"Empty\"\n"
        "\tend\n"
        "\tif not ctx.InLobby or not ctx.LobbyScreen or ctx.Busy or not ctx.IntroDone then\n"
        "\t\treturn \"Away\"\n"
        "\tend\n"
        "\tif (not ctx.Known or not ctx.Bound) and ctx.Waited < MonetizationPackScreen.KnownWait then\n"
        "\t\treturn \"Unknown\"\n"
        "\tend\n"
        "\tif not ctx.Bound then\n"
        "\t\treturn \"Unbound\"\n"
        "\tend\n"
        "\tif ctx.Wanted ~= true then\n"
        "\t\treturn \"Seen\"\n"
        "\tend\n"
        "\treturn \"Show\"\n"
        "end\n"
        "\n"
        "function MonetizationPackScreen.updateListDecision(ctx: UpdateListContext): Decision\n"
        "\treturn DECISIONS[MonetizationPackScreen.updateListReason(ctx)]\n"
        "end\n",
    ),
]

# ------------------------------------------------------------------ specs
HUNKS["LobbyHudCorner.spec.lua"] = [
    (
        "local function make(device: string?, w: number?, h: number?, setup: ((ScreenGui) -> ())?): (ScreenGui, any, Calls)",
        "local function make(\n"
        "\tdevice: string?,\n"
        "\tw: number?,\n"
        "\th: number?,\n"
        "\tsetup: ((ScreenGui) -> ())?,\n"
        "\textra: { [string]: any }? -- (2026-11-11, Update List D1) more lobby actions (News' Has / Open)\n"
        "): (ScreenGui, any, Calls)",
    ),
    (
        "\t\tOpen = function() end,\n\t\tDeploy = function() end,\n\t}\n\tlocal corner = HudCorner.new(",
        "\t\tOpen = function() end,\n\t\tDeploy = function() end,\n\t}\n"
        "\tfor key, value in extra or {} do\n"
        "\t\t(actions :: any)[key] = value\n"
        "\tend\n"
        "\tlocal corner = HudCorner.new(",
    ),
    (
        "t.it(\"Settings opens Settings; the four not built say Soon! in their pill and shake; X closes\", function()",
        "-- (2026-11-11, Update List D1) a lobby without the \"UpdateList\" route (no Has here): News says Soon! as the rest\n"
        "\t\tt.it(\"Settings opens Settings; the four without a route say Soon! in their pill and shake; X closes\", function()",
    ),
    (
        "t.it(\"touch has no hover: a tap on a button shows its pill 1.4 s (Soon! for the four not built)\", function()",
        "t.it(\"touch has no hover: a tap on a button shows its pill 1.4 s (Soon! for the four without a route)\", function()",
    ),
    (
        "\t\t\ti = corner:Inspect()\n\t\t\tt.expect(i.TopBar.Tip.Key).toBeNil()\n\t\t\tdone(gui, corner)\n\t\tend)\n\tend)\n",
        "\t\t\ti = corner:Inspect()\n\t\t\tt.expect(i.TopBar.Tip.Key).toBeNil()\n\t\t\tdone(gui, corner)\n\t\tend)\n"
        "\n"
        "\t\t-- (2026-11-11, Update List build D1 / D2 / D23; reference/update_list/build/ul-lobby/CHANGES.md) News reads \"Update\n"
        "\t\t-- List\" and opens the lobby's \"UpdateList\" route when the lobby has it (LobbyController's Has: the screen bound, the\n"
        "\t\t-- controller on, an update in the log); without it the shake and \"Soon!\" stay\n"
        "\t\tt.it(\"(2026-11-11) News is the Update List: its pill names it and a press opens the route (D1)\", function()\n"
        "\t\t\tlocal asked: { string } = {}\n"
        "\t\t\tlocal opened: { string } = {}\n"
        "\t\t\tlocal gui, corner = make(nil, nil, nil, nil, {\n"
        "\t\t\t\tHas = function(screen: string): boolean\n"
        "\t\t\t\t\ttable.insert(asked, screen)\n"
        "\t\t\t\t\treturn screen == \"UpdateList\"\n"
        "\t\t\t\tend,\n"
        "\t\t\t\tOpen = function(screen: string): boolean\n"
        "\t\t\t\t\ttable.insert(opened, screen)\n"
        "\t\t\t\t\treturn true\n"
        "\t\t\t\tend,\n"
        "\t\t\t})\n"
        "\t\t\tt.expect(HudCorner.Labels.News).toBe(\"Update List\")\n"
        "\t\t\tt.expect(HudCorner.NewsRoute).toBe(\"UpdateList\")\n"
        "\t\t\tlocal t0 = run(corner, 0, 0.1)\n"
        "\t\t\tcorner:_press(\"Settings\")\n"
        "\t\t\tt0 = run(corner, t0, 0.3)\n"
        "\t\t\tcorner:_hover(\"News\")\n"
        "\t\t\tt0 = run(corner, t0, 0.2)\n"
        "\t\t\tt.expect(corner:Inspect().TopBar.Tip.Text).toBe(\"Update List\")\n"
        "\t\t\tt.expect(corner:_press(\"News\")).toBe(\"route\")\n"
        "\t\t\tt.expect(asked).toEqual({ \"UpdateList\" })\n"
        "\t\t\tt.expect(opened).toEqual({ \"UpdateList\" })\n"
        "\t\t\tt0 = run(corner, t0, 0.2)\n"
        "\t\t\tlocal i = corner:Inspect()\n"
        "\t\t\tt.expect(i.TopBar.Tip.Text).toBe(\"Update List\") -- no \"Soon!\"\n"
        "\t\t\tt.expect(i.TopBar.Buttons.News.Rotation).toBe(0) -- no shake\n"
        "\t\t\tt.expect(i.TopBar.Open).toBe(true) -- the bar stays open (only X / pad B close it)\n"
        "\t\t\t-- the other three still say Soon! and open nothing\n"
        "\t\t\tcorner:_hover(\"Codes\")\n"
        "\t\t\tt0 = run(corner, t0, 0.1)\n"
        "\t\t\tt.expect(corner:_press(\"Codes\")).toBe(\"soon\")\n"
        "\t\t\tt.expect(opened).toEqual({ \"UpdateList\" })\n"
        "\t\t\t-- a touch tap opens it too (no pill: the screen comes up)\n"
        "\t\t\tdone(gui, corner)\n"
        "\t\t\tlocal gui2, corner2 = make(\"Phone\", 844, 390, nil, {\n"
        "\t\t\t\tHas = function(): boolean\n"
        "\t\t\t\t\treturn true\n"
        "\t\t\t\tend,\n"
        "\t\t\t\tOpen = function(screen: string): boolean\n"
        "\t\t\t\t\ttable.insert(opened, screen)\n"
        "\t\t\t\t\treturn true\n"
        "\t\t\t\tend,\n"
        "\t\t\t})\n"
        "\t\t\tlocal t1 = run(corner2, 0, 0.1)\n"
        "\t\t\tt.expect(corner2:_press(\"Settings\")).toBe(\"open\")\n"
        "\t\t\tt1 = run(corner2, t1, 0.3)\n"
        "\t\t\tt.expect(corner2:_press(\"News\")).toBe(\"route\")\n"
        "\t\t\tt.expect(opened).toEqual({ \"UpdateList\", \"UpdateList\" })\n"
        "\t\t\trun(corner2, t1, 0.1)\n"
        "\t\t\tt.expect(corner2:Inspect().TopBar.Buttons.News.Rotation).toBe(0)\n"
        "\t\t\tdone(gui2, corner2)\n"
        "\t\tend)\n"
        "\n"
        "\t\tt.it(\"(2026-11-11) News keeps Soon! without the route: no Has, Has says no (D23), Open false, errors\", function()\n"
        "\t\t\tlocal opens = 0\n"
        "\t\t\tlocal cases: { { [string]: any } } = {\n"
        "\t\t\t\t{}, -- an older lobby (no Has): the route can't be confirmed\n"
        "\t\t\t\t{ -- no screen, the controller missing or Enabled = false, an empty log (D23)\n"
        "\t\t\t\t\tHas = function(): boolean\n"
        "\t\t\t\t\t\treturn false\n"
        "\t\t\t\t\tend,\n"
        "\t\t\t\t\tOpen = function(): boolean\n"
        "\t\t\t\t\t\topens += 1\n"
        "\t\t\t\t\t\treturn true\n"
        "\t\t\t\t\tend,\n"
        "\t\t\t\t},\n"
        "\t\t\t\t{\n"
        "\t\t\t\t\tHas = function(): any\n"
        "\t\t\t\t\t\terror(\"no lobby\")\n"
        "\t\t\t\t\tend,\n"
        "\t\t\t\t},\n"
        "\t\t\t\t{ -- the controller wasn't ready (its Open answered false)\n"
        "\t\t\t\t\tHas = function(): boolean\n"
        "\t\t\t\t\t\treturn true\n"
        "\t\t\t\t\tend,\n"
        "\t\t\t\t\tOpen = function(): boolean\n"
        "\t\t\t\t\t\topens += 1\n"
        "\t\t\t\t\t\treturn false\n"
        "\t\t\t\t\tend,\n"
        "\t\t\t\t},\n"
        "\t\t\t\t{\n"
        "\t\t\t\t\tHas = function(): boolean\n"
        "\t\t\t\t\t\treturn true\n"
        "\t\t\t\t\tend,\n"
        "\t\t\t\t\tOpen = function(): any\n"
        "\t\t\t\t\t\terror(\"broken controller\")\n"
        "\t\t\t\t\tend,\n"
        "\t\t\t\t},\n"
        "\t\t\t}\n"
        "\t\t\tfor n, extra in cases do\n"
        "\t\t\t\tlocal gui, corner = make(nil, nil, nil, nil, extra)\n"
        "\t\t\t\tlocal t0 = run(corner, 0, 0.1)\n"
        "\t\t\t\tcorner:_press(\"Settings\")\n"
        "\t\t\t\tt0 = run(corner, t0, 0.3)\n"
        "\t\t\t\tcorner:_hover(\"News\")\n"
        "\t\t\t\tt0 = run(corner, t0, 0.1)\n"
        "\t\t\t\tt.expect(\"case \" .. n .. \": \" .. tostring(corner:_press(\"News\"))).toBe(\"case \" .. n .. \": soon\")\n"
        "\t\t\t\trun(corner, t0, 0.1)\n"
        "\t\t\t\tlocal i = corner:Inspect()\n"
        "\t\t\t\tt.expect(i.TopBar.Tip.Text).toBe(\"Soon!\")\n"
        "\t\t\t\tt.expect(math.abs(i.TopBar.Buttons.News.Rotation)).toBeGreaterThan(1) -- the shake\n"
        "\t\t\t\tdone(gui, corner)\n"
        "\t\t\tend\n"
        "\t\t\tt.expect(opens).toBe(1) -- Has said no: never opened; Open answered false once\n"
        "\t\tend)\n"
        "\tend)\n",
    ),
]

HUNKS["LobbyFlow.spec.lua"] = [
    (
        "\t\t\t\tt.expect(InputRouting.allowed(\"Back\", { Screen = screen, SpawnEnabled = false, SettingsOpen = false, Busy = false })).toBe(true)\n"
        "\t\t\tend\n\t\tend)\n\tend)\n",
        "\t\t\t\tt.expect(InputRouting.allowed(\"Back\", { Screen = screen, SpawnEnabled = false, SettingsOpen = false, Busy = false })).toBe(true)\n"
        "\t\t\tend\n\t\tend)\n"
        "\n"
        "\t\t-- (2026-11-11, Update List build D1 / D22; reference/update_list/build/ul-lobby/CHANGES.md) the top bar's Update List\n"
        "\t\t-- (News; UpdateListController opens it) sits one level above the lobby like Party; its controller binds its own\n"
        "\t\t-- Backspace / B / Q / E / LB / RB while shown (CAS 3102, Party's pattern), so InputRouting stays as it is\n"
        "\t\tt.it(\"(2026-11-11) opens the Update List over the lobby like Party, never twice, and Back returns to the lobby\", function()\n"
        "\t\t\tt.expect(LobbyFlow.ScreenNames.UpdateList).toBe(\"UpdateListScreen\")\n"
        "\t\t\tlocal state = ready()\n"
        "\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(true)\n"
        "\t\t\tt.expect(LobbyFlow.present(state).Screen).toBe(\"UpdateListScreen\")\n"
        "\t\t\tt.expect(LobbyFlow.present(state).ScreenId).toBe(\"UpdateList\")\n"
        "\t\t\tt.expect(state.Stack).toEqual({ \"Lobby\", \"UpdateList\" })\n"
        "\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(false)\n"
        "\t\t\tt.expect(LobbyFlow.present(state).SpawnEnabled).toBe(false) -- SPAWN only from the lobby itself\n"
        "\t\t\t-- another menu from it replaces it (one level above the lobby), and it replaces Party\n"
        "\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"Party\" })).toBe(true)\n"
        "\t\t\tt.expect(state.Stack).toEqual({ \"Lobby\", \"Party\" })\n"
        "\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(true)\n"
        "\t\t\tt.expect(state.Stack).toEqual({ \"Lobby\", \"UpdateList\" })\n"
        "\t\t\tLobbyFlow.handle(state, { Kind = \"Back\" })\n"
        "\t\t\tt.expect(LobbyFlow.present(state).Screen).toBe(\"LobbyScreen\")\n"
        "\t\t\tt.expect(LobbyFlow.present(state).SpawnEnabled).toBe(true)\n"
        "\t\t\t-- never while deploying, never in a round\n"
        "\t\t\tLobbyFlow.handle(state, { Kind = \"DeployPressed\" })\n"
        "\t\t\tt.expect(state.Deploy).toBe(\"Requesting\")\n"
        "\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(false)\n"
        "\t\t\tlocal round = inRound()\n"
        "\t\t\tt.expect(LobbyFlow.handle(round, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(false)\n"
        "\t\t\tt.expect(LobbyFlow.present(round).Screen).toBeNil()\n"
        "\t\tend)\n"
        "\tend)\n",
    ),
]

HUNKS["BundleCard.spec.lua"] = [
    (
        "\t\t\tt.expect(MonetizationPackScreen.popReason(none)).toBe(\"NoBundle\")\n\t\tend)\n",
        "\t\t\tt.expect(MonetizationPackScreen.popReason(none)).toBe(\"NoBundle\")\n\t\tend)\n"
        "\n"
        "\t\t-- (2026-11-11, Update List build D14; reference/update_list/build/ul-lobby/CHANGES.md) the Update List opens by itself\n"
        "\t\t-- once per new update through this card's gate, before the card; the card waits while it is open or still owed\n"
        "\t\tt.it(\"(2026-11-11) the Update List's join pop: the card's gate, first, once per new update (D14)\", function()\n"
        "\t\t\tlocal base: MonetizationPackScreen.UpdateListContext = {\n"
        "\t\t\t\tPending = true,\n"
        "\t\t\t\tInLobby = true,\n"
        "\t\t\t\tLobbyScreen = true,\n"
        "\t\t\t\tBusy = false,\n"
        "\t\t\t\tIntroDone = true,\n"
        "\t\t\t\tKnown = true,\n"
        "\t\t\t\tWaited = 0,\n"
        "\t\t\t\tTripBack = false,\n"
        "\t\t\t\tController = true,\n"
        "\t\t\t\tBound = true,\n"
        "\t\t\t\tLatest = 5,\n"
        "\t\t\t\tWanted = true,\n"
        "\t\t\t}\n"
        "\t\t\tlocal function with(changes: { [string]: any }): MonetizationPackScreen.UpdateListContext\n"
        "\t\t\t\tlocal ctx = table.clone(base) :: any\n"
        "\t\t\t\tfor key, value in changes do\n"
        "\t\t\t\t\tctx[key] = value\n"
        "\t\t\t\tend\n"
        "\t\t\t\treturn ctx\n"
        "\t\t\tend\n"
        "\t\t\tlocal function reason(changes: { [string]: any }): string\n"
        "\t\t\t\treturn MonetizationPackScreen.updateListReason(with(changes))\n"
        "\t\t\tend\n"
        "\t\t\tlocal function decide(changes: { [string]: any }): string\n"
        "\t\t\t\treturn MonetizationPackScreen.updateListDecision(with(changes))\n"
        "\t\t\tend\n"
        "\t\t\tt.expect(reason({})).toBe(\"Show\")\n"
        "\t\t\tt.expect(decide({})).toBe(\"Show\")\n"
        "\t\t\tt.expect(reason({ Pending = false })).toBe(\"Done\")\n"
        "\t\t\tt.expect(decide({ Pending = false })).toBe(\"Skip\")\n"
        "\t\t\t-- never after a match (a trip back), even before the intro or while busy\n"
        "\t\t\tt.expect(reason({ TripBack = true, IntroDone = false, Busy = true })).toBe(\"TripBack\")\n"
        "\t\t\tt.expect(decide({ TripBack = true })).toBe(\"Skip\")\n"
        "\t\t\t-- switched off (no controller / Enabled = false) or an empty log (D23): skipped at once\n"
        "\t\t\tt.expect(reason({ Controller = false, Busy = true })).toBe(\"Off\")\n"
        "\t\t\tt.expect(decide({ Controller = false })).toBe(\"Skip\")\n"
        "\t\t\tt.expect(reason({ Latest = 0, IntroDone = false })).toBe(\"Empty\")\n"
        "\t\t\tt.expect(decide({ Latest = 0 })).toBe(\"Skip\")\n"
        "\t\t\t-- the card's waits: in a round, another menu up, busy (settings / deploy / vote / results / the loading\n"
        "\t\t\t-- screen), the lobby's intro still playing\n"
        "\t\t\tfor _, change in { { InLobby = false }, { LobbyScreen = false }, { Busy = true }, { IntroDone = false } } do\n"
        "\t\t\t\tt.expect(reason(change)).toBe(\"Away\")\n"
        "\t\t\t\tt.expect(decide(change)).toBe(\"Wait\")\n"
        "\t\t\tend\n"
        "\t\t\t-- the profile (LastSeenUpdate) or the screen not there yet: up to KnownWait, then the screen rule\n"
        "\t\t\tt.expect(decide({ Known = false, Waited = 2 })).toBe(\"Wait\")\n"
        "\t\t\tt.expect(decide({ Known = false, Waited = MonetizationPackScreen.KnownWait })).toBe(\"Show\")\n"
        "\t\t\tt.expect(decide({ Bound = false, Waited = 2 })).toBe(\"Wait\")\n"
        "\t\t\tt.expect(reason({ Bound = false, Waited = MonetizationPackScreen.KnownWait })).toBe(\"Unbound\")\n"
        "\t\t\tt.expect(decide({ Bound = false, Waited = MonetizationPackScreen.KnownWait })).toBe(\"Skip\")\n"
        "\t\t\t-- nothing new for this player (LastSeenUpdate), AutoOpen off or shown already: ShouldAutoOpen() says no\n"
        "\t\t\tt.expect(reason({ Wanted = false })).toBe(\"Seen\")\n"
        "\t\t\tt.expect(decide({ Wanted = false })).toBe(\"Skip\")\n"
        "\t\t\tlocal unasked = with({}) :: any\n"
        "\t\t\tunasked.Wanted = nil\n"
        "\t\t\tt.expect(MonetizationPackScreen.updateListReason(unasked)).toBe(\"Seen\")\n"
        "\t\tend)\n"
        "\n"
        "\t\tt.it(\"(2026-11-11) the bundle card waits while the Update List is open or still owed, then pops (D14)\", function()\n"
        "\t\t\tlocal base: MonetizationPackScreen.PopContext = {\n"
        "\t\t\t\tPending = true,\n"
        "\t\t\t\tInLobby = true,\n"
        "\t\t\t\tLobbyScreen = true,\n"
        "\t\t\t\tBusy = false,\n"
        "\t\t\t\tIntroDone = true,\n"
        "\t\t\t\tKnown = true,\n"
        "\t\t\t\tWaited = 0,\n"
        "\t\t\t\tBundle = bundle(),\n"
        "\t\t\t}\n"
        "\t\t\tlocal function with(changes: { [string]: any }): MonetizationPackScreen.PopContext\n"
        "\t\t\t\tlocal ctx = table.clone(base) :: any\n"
        "\t\t\t\tfor key, value in changes do\n"
        "\t\t\t\t\tctx[key] = value\n"
        "\t\t\t\tend\n"
        "\t\t\t\treturn ctx\n"
        "\t\t\tend\n"
        "\t\t\tt.expect(MonetizationPackScreen.popReason(with({ UpdateList = true }))).toBe(\"UpdateList\")\n"
        "\t\t\tt.expect(MonetizationPackScreen.popDecision(with({ UpdateList = true }))).toBe(\"Wait\")\n"
        "\t\t\t-- closed (or never owed): the card pops as before; nil (an older caller) keeps the old rule\n"
        "\t\t\tt.expect(MonetizationPackScreen.popDecision(with({ UpdateList = false }))).toBe(\"Show\")\n"
        "\t\t\tt.expect(MonetizationPackScreen.popDecision(base)).toBe(\"Show\")\n"
        "\t\t\t-- the card's own skips and its other waits come first\n"
        "\t\t\tt.expect(MonetizationPackScreen.popReason(with({ UpdateList = true, TripBack = true }))).toBe(\"TripBack\")\n"
        "\t\t\tt.expect(MonetizationPackScreen.popReason(with({ UpdateList = true, Pending = false }))).toBe(\"Done\")\n"
        "\t\t\tt.expect(MonetizationPackScreen.popReason(with({ UpdateList = true, LobbyScreen = false }))).toBe(\"Away\")\n"
        "\t\tend)\n",
    ),
]


def main():
    os.makedirs(os.path.join(HERE, "after"), exist_ok=True)
    out = {}
    for name, hunks in HUNKS.items():
        src = open(os.path.join(HERE, "before", name), "rb").read().decode("utf-8", "surrogateescape")
        before = src
        for i, (old, new) in enumerate(hunks):
            n = src.count(old)
            if n != 1:
                sys.exit(f"{name} hunk {i + 1}: old matches {n} times")
            src = src.replace(old, new, 1)
        b0 = before.encode("utf-8", "surrogateescape")
        b1 = src.encode("utf-8", "surrogateescape")
        open(os.path.join(HERE, "after", name), "wb").write(b1)
        out[name] = {
            "before": {"len": len(b0), "ck": ck(b0)},
            "after": {"len": len(b1), "ck": ck(b1)},
            "edits": [{"old_string": o, "new_string": w} for o, w in hunks],
        }
        print(f"{name}: before {len(b0)} / {ck(b0)}  after {len(b1)} / {ck(b1)}  ({len(hunks)} hunks)")
    json.dump(out, open(os.path.join(HERE, "hunks.json"), "w"), indent=1, ensure_ascii=False)


if __name__ == "__main__":
    main()

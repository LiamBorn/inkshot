"""ms-screen's exact-string edits to the shared scripts (PassController, LobbyController, InputRouting).

  python3 tools/edits.py            applies every edit to before/<file>.lua -> after/<file>.lua, checks each old string is
                                    unique, prints bytes + checksum, and writes after/<file>.edits.json (the multi_edit list)
The same old / new pairs go to Studio with multi_edit (exact strings, atomic per script).
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def ck(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


EDITS = {}

# ----------------------------------------------------------------------------------------------------------- PassController
EDITS["PassController"] = [
    (
        '\tquests panel, and the quests path below is not used. Inspect().Soon reports it. LobbyStyle = "Current" = today\'s quests.\n]]',
        '\tquests panel, and the quests path below is not used. Inspect().Soon reports it. LobbyStyle = "Current" = today\'s quests.\n'
        '\t(2026-11-04, Missions build; reference/missions/build/CONTRACT.md §1, ms-screen) when the gui has a Missions frame (the\n'
        '\tMissions design, gui attribute Version = "Missions") the child module PassController.Missions binds it next to\n'
        '\tSoonMinimal. The gui attribute Topic routes Shown / Hidden / Step / Press / the default selection: "Shop" -> the\n'
        '\tcoming-soon frame, anything else -> Missions. Its data: MissionsController (GetView, Changed, ClaimResult,\n'
        '\tResetResult; looked up again every 2 s until it exists) + the lobby\'s coins / gems; its actions: Back -> :Back(),\n'
        '\tClaim / Reset -> MissionsController, "+" -> ShopController:OpenAtPacks() when it exists. :CycleTab(dir) (Q / E,\n'
        '\tLB / RB) and :HandleBack() (B / Backspace: M9 first) are called by LobbyController. Inspect().Design = "Missions".\n'
        ']]',
    ),
    (
        "\tSoon: any?, -- (2026-10-29, Lobby Minimal) SoonMinimal's binder when the minimal frame is bound\n}",
        "\tSoon: any?, -- (2026-10-29, Lobby Minimal) SoonMinimal's binder when the minimal frame is bound\n"
        "\tMissions: any?, -- (2026-11-04, Missions build) PassController.Missions' binder when the gui has a Missions frame\n}",
    ),
    (
        '\tReduced: () -> boolean, -- reduced motion (ignored game-wide today: UiFx says false)\n}',
        '\tReduced: () -> boolean, -- reduced motion (ignored game-wide today: UiFx says false)\n'
        '\tMissions: () -> any, -- (2026-11-04) the client MissionsController (nil until it exists)\n'
        '\tShop: () -> any, -- (2026-11-04) the ShopController (D16: the "+" open its packs when it has OpenAtPacks)\n'
        '\tCurrency: () -> (number, number), -- (2026-11-04) coins, gems for the Missions counters\n}',
    ),
    (
        'local function soonModule(): any\n\treturn lazy("SoonMinimal", function(): Instance?\n\t\treturn script:FindFirstChild("SoonMinimal")\n\tend)\nend\n',
        'local function soonModule(): any\n\treturn lazy("SoonMinimal", function(): Instance?\n\t\treturn script:FindFirstChild("SoonMinimal")\n\tend)\nend\n'
        '\n'
        '-- (2026-11-04, Missions build) the Missions binder (PassController.Missions; its stub says Stub = true), the client\n'
        '-- MissionsController (ms-systems; looked up again every 2 s until it exists) and the ShopController (D16\'s packs)\n'
        'local function missionsModule(): any\n'
        '\treturn lazy("Missions", function(): Instance?\n'
        '\t\treturn script:FindFirstChild("Missions")\n'
        '\tend)\n'
        'end\n'
        '\n'
        'local missionsController: any = nil\n'
        'local missionsLookedAt = -math.huge\n'
        '\n'
        'local function findMissionsController(): any\n'
        '\tif missionsController ~= nil then\n'
        '\t\treturn missionsController\n'
        '\tend\n'
        '\tlocal now = os.clock()\n'
        '\tif now - missionsLookedAt < 2 then\n'
        '\t\treturn nil\n'
        '\tend\n'
        '\tmissionsLookedAt = now\n'
        '\tlocal module = script.Parent:FindFirstChild("MissionsController")\n'
        '\tif module ~= nil and module:IsA("ModuleScript") then\n'
        '\t\tlocal ok, result = pcall(require, module)\n'
        '\t\tif ok and type(result) == "table" then\n'
        '\t\t\tmissionsController = result\n'
        '\t\tend\n'
        '\tend\n'
        '\treturn missionsController\n'
        'end\n'
        '\n'
        'local function shopModule(): any\n'
        '\treturn lazy("ShopController", childOf("ShopController"))\n'
        'end\n',
    ),
    (
        '\tReduced = function(): boolean\n'
        '\t\tlocal ok, reduced = pcall(function(): boolean\n'
        '\t\t\treturn UiScreens.Fx.IsReducedMotion()\n'
        '\t\tend)\n'
        '\t\treturn ok and reduced == true\n'
        '\tend,\n'
        '}',
        '\tReduced = function(): boolean\n'
        '\t\tlocal ok, reduced = pcall(function(): boolean\n'
        '\t\t\treturn UiScreens.Fx.IsReducedMotion()\n'
        '\t\tend)\n'
        '\t\treturn ok and reduced == true\n'
        '\tend,\n'
        '\tMissions = findMissionsController,\n'
        '\tShop = shopModule,\n'
        '\tCurrency = function(): (number, number)\n'
        '\t\t-- MissionsController\'s balances (PlayerDataSync: Currency / Gems) when it has them, else the lobby\'s data\n'
        '\t\tlocal missions = findMissionsController()\n'
        '\t\tif missions ~= nil and type(missions.GetBalances) == "function" then\n'
        '\t\t\tlocal okBalances, balance, gemBalance = pcall(missions.GetBalances, missions)\n'
        '\t\t\tif okBalances and type(balance) == "number" then\n'
        '\t\t\t\treturn balance, if type(gemBalance) == "number" then gemBalance else 0\n'
        '\t\t\tend\n'
        '\t\tend\n'
        '\t\tlocal controller = lobbyController()\n'
        '\t\tlocal ok, data = pcall(function(): any\n'
        '\t\t\treturn if controller ~= nil and type(controller.GetData) == "function" then controller:GetData() else nil\n'
        '\t\tend)\n'
        '\t\tlocal coins = if ok and type(data) == "table" and type(data.Coins) == "number" then data.Coins else 0\n'
        '\t\tlocal gems = if ok and type(data) == "table" and type(data.Gems) == "number" then data.Gems else 0\n'
        '\t\treturn coins, gems\n'
        '\tend,\n'
        '}',
    ),
    (
        'local function unbind()\n\tlocal b = bound\n',
        '------------------------------------------------------------------------------------------------\n'
        '-- (2026-11-04, Missions build) the Missions design: its binder, its data, the Topic routing\n'
        '------------------------------------------------------------------------------------------------\n'
        '\n'
        'local missionsWires: { any } = {}\n'
        'local missionsWired: any = nil -- the MissionsController the wires belong to\n'
        'local missionsSent: { [string]: any } = { View = false, Coins = -1, Gems = -1 }\n'
        'local missionsPollAt = 0\n'
        '\n'
        '-- "Missions" (the Missions frame shows: PASS), "Soon" (the coming-soon frame: SHOP) or "Quests" (no new design)\n'
        'local function topicOf(b: Bound): string\n'
        '\tif b.Missions ~= nil and (b.Soon == nil or b.Gui:GetAttribute("Topic") ~= "Shop") then\n'
        '\t\treturn "Missions"\n'
        '\telseif b.Soon ~= nil then\n'
        '\t\treturn "Soon"\n'
        '\tend\n'
        '\treturn "Quests"\n'
        'end\n'
        '\n'
        'local function missionsCall(method: string, ...: any): any\n'
        '\tlocal b = bound\n'
        '\tlocal binder = if b ~= nil then b.Missions else nil\n'
        '\tif binder == nil or type(binder[method]) ~= "function" then\n'
        '\t\treturn nil\n'
        '\tend\n'
        '\tlocal ok, result = pcall(binder[method], binder, ...)\n'
        '\tif not ok then\n'
        '\t\twarnOnce("Missions" .. method, "the Missions binder\'s " .. method .. " failed: " .. tostring(result))\n'
        '\t\treturn nil\n'
        '\tend\n'
        '\treturn result\n'
        'end\n'
        '\n'
        '-- the view (MissionsController:GetView()) + the lobby\'s coins / gems -> the binder, when any of them changed\n'
        'local function sendMissions(force: boolean)\n'
        '\tlocal b = bound\n'
        '\tif b == nil or b.Missions == nil then\n'
        '\t\treturn\n'
        '\tend\n'
        '\tlocal controller = env.Missions()\n'
        '\tlocal view: any = nil\n'
        '\tif controller ~= nil and type(controller.GetView) == "function" then\n'
        '\t\tlocal ok, v = pcall(controller.GetView, controller)\n'
        '\t\tview = if ok then v else nil\n'
        '\tend\n'
        '\tlocal okCurrency, coins, gems = pcall(env.Currency)\n'
        '\tif not okCurrency then\n'
        '\t\tcoins, gems = 0, 0\n'
        '\tend\n'
        '\tif not force and view == missionsSent.View and coins == missionsSent.Coins and gems == missionsSent.Gems then\n'
        '\t\treturn\n'
        '\tend\n'
        '\tmissionsSent.View = view\n'
        '\tmissionsSent.Coins = coins\n'
        '\tmissionsSent.Gems = gems\n'
        '\tmissionsCall("SetData", view, coins, gems, env.ServerNow())\n'
        'end\n'
        '\n'
        'local function disconnectMissions()\n'
        '\tfor _, connection in missionsWires do\n'
        '\t\tpcall(function()\n'
        '\t\t\tconnection:Disconnect()\n'
        '\t\tend)\n'
        '\tend\n'
        '\ttable.clear(missionsWires)\n'
        '\tmissionsWired = nil\n'
        'end\n'
        '\n'
        '-- MissionsController\'s signals -> the binder (Changed: a new view; ClaimResult / ResetResult: the server\'s answers,\n'
        '-- which the CLAIM / RESET motions finish on)\n'
        'local function wireMissions()\n'
        '\tlocal controller = env.Missions()\n'
        '\tif controller == nil or controller == missionsWired then\n'
        '\t\treturn\n'
        '\tend\n'
        '\tdisconnectMissions()\n'
        '\tmissionsWired = controller\n'
        '\tlocal function hook(name: string, fn: (...any) -> ())\n'
        '\t\tlocal signal = controller[name]\n'
        '\t\tif signal == nil or not (typeof(signal) == "RBXScriptSignal" or (type(signal) == "table" and type(signal.Connect) == "function")) then\n'
        '\t\t\treturn\n'
        '\t\tend\n'
        '\t\tlocal ok, connection = pcall(function(): any\n'
        '\t\t\treturn signal:Connect(fn)\n'
        '\t\tend)\n'
        '\t\tif ok and connection ~= nil then\n'
        '\t\t\ttable.insert(missionsWires, connection)\n'
        '\t\tend\n'
        '\tend\n'
        '\thook("Changed", function()\n'
        '\t\tsendMissions(true)\n'
        '\tend)\n'
        '\thook("ClaimResult", function(result: any)\n'
        '\t\tmissionsCall("ClaimResult", result)\n'
        '\t\tsendMissions(false)\n'
        '\tend)\n'
        '\thook("ResetResult", function(result: any)\n'
        '\t\tmissionsCall("ResetResult", result)\n'
        '\t\tsendMissions(false)\n'
        '\tend)\n'
        'end\n'
        '\n'
        '-- the binder on the gui\'s Missions frame (nil: no frame, the stub, or a failed bind; the frame then stays inert)\n'
        'local function bindMissions(gui: ScreenGui): any\n'
        '\tif gui:FindFirstChild("Missions") == nil then\n'
        '\t\treturn nil\n'
        '\tend\n'
        '\tlocal M = missionsModule()\n'
        '\tif M == nil or type(M.bind) ~= "function" or M.Stub == true then\n'
        '\t\twarnOnce("MissionsModule", PassController.ScreenName .. " has a Missions frame but PassController.Missions is not built: it stays inert")\n'
        '\t\treturn nil\n'
        '\tend\n'
        '\tlocal function send(method: string, ...: any): (boolean, string?)\n'
        '\t\tlocal controller = env.Missions()\n'
        '\t\tif controller == nil or type(controller[method]) ~= "function" then\n'
        '\t\t\treturn false, "NoController"\n'
        '\t\tend\n'
        '\t\tlocal ok, sent, reason = pcall(controller[method], controller, ...)\n'
        '\t\tif not ok then\n'
        '\t\t\treturn false, tostring(sent)\n'
        '\t\tend\n'
        '\t\treturn sent == true, reason\n'
        '\tend\n'
        '\tlocal ok, result = pcall(M.bind, gui, {\n'
        '\t\tBack = function()\n'
        '\t\t\tPassController:Back()\n'
        '\t\tend,\n'
        '\t\tClaim = function(kind: string, slot: number): (boolean, string?)\n'
        '\t\t\treturn send("Claim", kind, slot)\n'
        '\t\tend,\n'
        '\t\tReset = function(): (boolean, string?)\n'
        '\t\t\treturn send("Reset")\n'
        '\t\tend,\n'
        '\t\tPlus = function(kind: string): boolean\n'
        '\t\t\tlocal shop = env.Shop()\n'
        '\t\t\tif shop == nil or type(shop.OpenAtPacks) ~= "function" then\n'
        '\t\t\t\treturn false -- the binder shows today\'s "Soon!" (D16)\n'
        '\t\t\tend\n'
        '\t\t\tlocal okOpen, opened = pcall(shop.OpenAtPacks, shop, kind)\n'
        '\t\t\treturn okOpen and opened ~= false\n'
        '\t\tend,\n'
        '\t\tSound = function(cue: string)\n'
        '\t\t\tpcall(function()\n'
        '\t\t\t\tUiScreens.Fx.PlaySound(cue)\n'
        '\t\t\tend)\n'
        '\t\tend,\n'
        '\t\tRevealed = function(): boolean\n'
        '\t\t\treturn env.Revealed()\n'
        '\t\tend,\n'
        '\t\tServerNow = function(): number\n'
        '\t\t\treturn env.ServerNow()\n'
        '\t\tend,\n'
        '\t})\n'
        '\tif not ok then\n'
        '\t\twarnOnce("MissionsBind", "the Missions frame could not bind: " .. tostring(result))\n'
        '\t\treturn nil\n'
        '\tend\n'
        '\treturn result\n'
        'end\n'
        '\n'
        'local function unbind()\n\tlocal b = bound\n',
    ),
    (
        '\tif b.Soon ~= nil then\n\t\tlocal soon = b.Soon\n\t\tpcall(function()\n\t\t\tsoon:Destroy()\n\t\tend)\n\tend\n\tpartsAtRest(b)\n',
        '\tif b.Soon ~= nil then\n\t\tlocal soon = b.Soon\n\t\tpcall(function()\n\t\t\tsoon:Destroy()\n\t\tend)\n\tend\n'
        '\tif b.Missions ~= nil then\n'
        '\t\tlocal missions = b.Missions\n'
        '\t\tpcall(function()\n'
        '\t\t\tmissions:Destroy()\n'
        '\t\tend)\n'
        '\tend\n'
        '\tdisconnectMissions()\n'
        '\tmissionsSent = { View = false, Coins = -1, Gems = -1 }\n'
        '\tpartsAtRest(b)\n',
    ),
    (
        'local function defaultSelection(): GuiObject?\n\tlocal b = bound\n\tif b ~= nil and b.Soon ~= nil then\n',
        'local function defaultSelection(): GuiObject?\n\tlocal b = bound\n'
        '\tif b ~= nil and b.Missions ~= nil and topicOf(b) == "Missions" then\n'
        '\t\treturn missionsCall("GetDefault")\n'
        '\tend\n'
        '\tif b ~= nil and b.Soon ~= nil then\n',
    ),
    (
        '\tunbind()\n\tlocal screen = gui:FindFirstChild("Screen") or gui\n'
        '\t-- (2026-10-29, Lobby Minimal) Shop + Pass coming soon: the Minimal frame instead of the quests panel\n',
        '\tunbind()\n\tlocal screen = gui:FindFirstChild("Screen") or gui\n'
        '\t-- (2026-11-04, Missions build) the Missions design: its binder when the gui has a Missions frame\n'
        '\tlocal missions = bindMissions(gui)\n'
        '\t-- (2026-10-29, Lobby Minimal) Shop + Pass coming soon: the Minimal frame instead of the quests panel\n',
    ),
    (
        '\t\t\t\t\tCreated = {},\n\t\t\t\t\tSoon = result,\n\t\t\t\t}\n\t\t\t\tbound = soonBound\n'
        '\t\t\t\tnote("bound:" .. gui.Name .. " (minimal)")\n',
        '\t\t\t\t\tCreated = {},\n\t\t\t\t\tSoon = result,\n\t\t\t\t\tMissions = missions,\n\t\t\t\t}\n\t\t\t\tbound = soonBound\n'
        '\t\t\t\tnote("bound:" .. gui.Name .. (if missions ~= nil then " (minimal + missions)" else " (minimal)"))\n'
        '\t\t\t\tif missions ~= nil then\n'
        '\t\t\t\t\twireMissions()\n'
        '\t\t\t\t\tsendMissions(true)\n'
        '\t\t\t\tend\n',
    ),
    (
        '\t\t\twarnOnce("SoonBind", "the minimal frame could not bind: " .. tostring(result))\n\t\tend\n\tend\n'
        '\tlocal questsNode = screen:FindFirstChild("Quests")\n',
        '\t\t\twarnOnce("SoonBind", "the minimal frame could not bind: " .. tostring(result))\n\t\tend\n\tend\n'
        '\t-- (2026-11-04, Missions build) Missions without the coming-soon frame (or with the minimal style off)\n'
        '\tif missions ~= nil then\n'
        '\t\tlocal missionsBound: Bound = {\n'
        '\t\t\tGui = gui,\n'
        '\t\t\tScreen = screen,\n'
        '\t\t\tQuests = nil,\n'
        '\t\t\tPanel = nil,\n'
        '\t\t\tBack = nil,\n'
        '\t\t\tVersion = nil,\n'
        '\t\t\tParts = {},\n'
        '\t\t\tConnections = {},\n'
        '\t\t\tCreated = {},\n'
        '\t\t\tSoon = nil,\n'
        '\t\t\tMissions = missions,\n'
        '\t\t}\n'
        '\t\tbound = missionsBound\n'
        '\t\tnote("bound:" .. gui.Name .. " (missions)")\n'
        '\t\tdefaultRegistered = env.RegisterDefault(defaultSelection) == true\n'
        '\t\twireMissions()\n'
        '\t\tsendMissions(true)\n'
        '\t\tconnectStep()\n'
        '\t\treturn\n'
        '\tend\n'
        '\tlocal questsNode = screen:FindFirstChild("Quests")\n',
    ),
    (
        '\tif b.Soon ~= nil then\n\t\tlocal soon = b.Soon\n\t\tlocal topic = b.Gui:GetAttribute("Topic")\n',
        '\t-- (2026-11-04, Missions build) the gui\'s Topic picks the frame: Missions (PASS) or the coming-soon frame (SHOP)\n'
        '\tif b.Missions ~= nil then\n'
        '\t\tlocal missionsFrame = b.Gui:FindFirstChild("Missions")\n'
        '\t\tlocal minimal = b.Gui:FindFirstChild("Minimal")\n'
        '\t\tlocal active = topicOf(b) == "Missions"\n'
        '\t\tif missionsFrame ~= nil and missionsFrame:IsA("GuiObject") then\n'
        '\t\t\tmissionsFrame.Visible = active\n'
        '\t\tend\n'
        '\t\tif minimal ~= nil and minimal:IsA("GuiObject") then\n'
        '\t\t\tminimal.Visible = not active\n'
        '\t\tend\n'
        '\t\tif active then\n'
        '\t\t\twireMissions()\n'
        '\t\t\tsendMissions(true)\n'
        '\t\t\tmissionsCall("Shown")\n'
        '\t\t\treturn\n'
        '\t\tend\n'
        '\tend\n'
        '\tif b.Soon ~= nil then\n\t\tlocal soon = b.Soon\n\t\tlocal topic = b.Gui:GetAttribute("Topic")\n',
    ),
    (
        '\tlocal b = bound\n\tif b ~= nil and b.Soon ~= nil then\n\t\tlocal soon = b.Soon\n\t\tpcall(function()\n\t\t\tsoon:Hidden()\n\t\tend)\n',
        '\tlocal b = bound\n'
        '\tif b ~= nil and b.Missions ~= nil then\n'
        '\t\tmissionsCall("Hidden")\n'
        '\tend\n'
        '\tif b ~= nil and b.Soon ~= nil then\n\t\tlocal soon = b.Soon\n\t\tpcall(function()\n\t\t\tsoon:Hidden()\n\t\tend)\n',
    ),
    (
        '\tlocal t = if now ~= nil then now else env.Clock()\n\tif b.Soon ~= nil then\n',
        '\tlocal t = if now ~= nil then now else env.Clock()\n'
        '\t-- (2026-11-04, Missions build) the Missions binder steps on its own clock; its data is polled while it shows\n'
        '\tif b.Missions ~= nil then\n'
        '\t\tmissionsCall("Step", dt)\n'
        '\t\tif shown and topicOf(b) == "Missions" and t >= missionsPollAt then\n'
        '\t\t\tmissionsPollAt = t + 0.25\n'
        '\t\t\twireMissions()\n'
        '\t\t\tsendMissions(false)\n'
        '\t\tend\n'
        '\t\tif b.Soon == nil then\n'
        '\t\t\treturn\n'
        '\t\tend\n'
        '\tend\n'
        '\tif b.Soon ~= nil then\n',
    ),
    (
        '-- Studio / specs: the lobby flow opens the screen (LobbyController:OpenScreen("Pass")); the mount shows itself.\n',
        '-- (2026-11-04, Missions build) Q / E, LB / RB (LobbyController\'s TabPrev / TabNext on the Pass screen): Missions\'\n'
        '-- REWARDS / CHALLENGES. true = switched.\n'
        'function PassController:CycleTab(dir: number): boolean\n'
        '\tlocal b = bound\n'
        '\tif b == nil or b.Missions == nil or not shown or topicOf(b) ~= "Missions" then\n'
        '\t\treturn false\n'
        '\tend\n'
        '\treturn missionsCall("CycleTab", dir) == true\n'
        'end\n'
        '\n'
        '-- (2026-11-04, Missions build) B / Backspace on Missions: its close (M9) plays first and goes Back when it ends.\n'
        '-- true = handled (LobbyController then does nothing more).\n'
        'function PassController:HandleBack(): boolean\n'
        '\tlocal b = bound\n'
        '\tif b == nil or b.Missions == nil or not shown or topicOf(b) ~= "Missions" then\n'
        '\t\treturn false\n'
        '\tend\n'
        '\treturn missionsCall("HandleBack") == true\n'
        'end\n'
        '\n'
        '-- Studio / specs: the lobby flow opens the screen (LobbyController:OpenScreen("Pass")); the mount shows itself.\n',
    ),
    (
        '\tif b.Soon ~= nil then\n\t\tlocal soon = b.Soon\n\t\tlocal ok, pressed = pcall(function(): boolean\n',
        '\tif b.Missions ~= nil and topicOf(b) == "Missions" then\n'
        '\t\treturn missionsCall("Press", if name == "BackBtn" then "Back" else name) == true\n'
        '\tend\n'
        '\tif b.Soon ~= nil then\n\t\tlocal soon = b.Soon\n\t\tlocal ok, pressed = pcall(function(): boolean\n',
    ),
    (
        '\t\telseif command == "Entrance" then\n\t\t\tif shown and bound ~= nil then\n\t\t\t\tonShown()\n\t\t\tend\n',
        '\t\telseif command == "Entrance" then\n\t\t\tif shown and bound ~= nil then\n\t\t\t\tonShown()\n\t\t\tend\n'
        '\t\telseif command == "Missions" then\n'
        '\t\t\t-- (2026-11-04, Missions build) a binder method: { Method = "SetDevice" | "Press" | "SetTab" | "Hover" | "Select"\n'
        '\t\t\t-- | "Inspect", Args = { ... } }\n'
        '\t\t\tlocal spec = if type(argument) == "table" then argument else {}\n'
        '\t\t\tif type(spec.Method) == "string" then\n'
        '\t\t\t\tlocal result = missionsCall(spec.Method, table.unpack(spec.Args or {}))\n'
        '\t\t\t\treturn { Result = result, State = PassController:Inspect() }\n'
        '\t\t\tend\n',
    ),
    (
        '\tdefaultRegistered = false\n\tenvOverride = {}\n\trebuildEnv()\nend\n',
        '\tdefaultRegistered = false\n'
        '\tdisconnectMissions()\n'
        '\tmissionsController = nil\n'
        '\tmissionsLookedAt = -math.huge\n'
        '\tmissionsSent = { View = false, Coins = -1, Gems = -1 }\n'
        '\tmissionsPollAt = 0\n'
        '\tenvOverride = {}\n\trebuildEnv()\nend\n',
    ),
    (
        '\t\tDesign = if b ~= nil and b.Soon ~= nil then "SoonMinimal" elseif b ~= nil then b.Gui:GetAttribute("Version") else nil,\n',
        '\t\tDesign = if b ~= nil and b.Missions ~= nil then "Missions" elseif b ~= nil and b.Soon ~= nil then "SoonMinimal" elseif b ~= nil then b.Gui:GetAttribute("Version") else nil,\n'
        '\t\tActive = if b ~= nil then topicOf(b) else nil, -- (2026-11-04) "Missions" | "Soon" | "Quests"\n'
        '\t\tTopic = if b ~= nil then b.Gui:GetAttribute("Topic") else nil,\n'
        '\t\tMissions = if b ~= nil and b.Missions ~= nil then missionsCall("Inspect") else nil,\n'
        '\t\tMissionsWired = missionsWired ~= nil,\n',
    ),
]

# ----------------------------------------------------------------------------------------------------------- LobbyController
EDITS["LobbyController"] = [
    (
        '\tif screen == "Shop" and LobbyController.shopFinal() then\n\t\treturn screen\n\tend\n'
        '\tif (screen == "Shop" or screen == "Pass") and LobbyController.minimalSoon() then\n'
        '\t\tlocal gui = UiScreens:Get(Keys.UiScreens.PassScreen)\n'
        '\t\tif gui ~= nil then\n'
        '\t\t\tgui:SetAttribute("Topic", screen)\n'
        '\t\tend\n'
        '\t\treturn "Pass"\n'
        '\tend\n',
        '\tif screen == "Shop" and LobbyController.shopFinal() then\n\t\treturn screen\n\tend\n'
        '\t-- (2026-11-04, Missions build D1; reference/missions/build/CONTRACT.md §1) PASS opens Missions when PassScreen has its\n'
        '\t-- Missions frame: the coming-soon frame steps aside BEFORE UiScreens:Show, so the open wipe plays (E1)\n'
        '\tif screen == "Pass" then\n'
        '\t\tlocal gui = UiScreens:Get(Keys.UiScreens.PassScreen)\n'
        '\t\tlocal missions = if gui ~= nil then gui:FindFirstChild("Missions") else nil\n'
        '\t\tif gui ~= nil and missions ~= nil and missions:IsA("GuiObject") then\n'
        '\t\t\tgui:SetAttribute("Topic", "Pass")\n'
        '\t\t\tlocal minimal = gui:FindFirstChild("Minimal")\n'
        '\t\t\tif minimal ~= nil and minimal:IsA("GuiObject") then\n'
        '\t\t\t\tminimal.Visible = false\n'
        '\t\t\tend\n'
        '\t\t\tmissions.Visible = true\n'
        '\t\t\treturn "Pass"\n'
        '\t\tend\n'
        '\tend\n'
        '\tif (screen == "Shop" or screen == "Pass") and LobbyController.minimalSoon() then\n'
        '\t\tlocal gui = UiScreens:Get(Keys.UiScreens.PassScreen)\n'
        '\t\tif gui ~= nil then\n'
        '\t\t\tgui:SetAttribute("Topic", screen)\n'
        '\t\t\t-- (2026-11-04, Missions build) the coming-soon frame shows for its topic; a Missions frame steps aside\n'
        '\t\t\tlocal minimal = gui:FindFirstChild("Minimal")\n'
        '\t\t\tif minimal ~= nil and minimal:IsA("GuiObject") then\n'
        '\t\t\t\tminimal.Visible = true\n'
        '\t\t\tend\n'
        '\t\t\tlocal missions = gui:FindFirstChild("Missions")\n'
        '\t\t\tif missions ~= nil and missions:IsA("GuiObject") then\n'
        '\t\t\t\tmissions.Visible = false\n'
        '\t\t\tend\n'
        '\t\tend\n'
        '\t\treturn "Pass"\n'
        '\tend\n',
    ),
    (
        '\t\tLobbyController.WireShopBadge() -- (2026-11-04, Shop build D18)\n',
        '\t\tLobbyController.WireShopBadge() -- (2026-11-04, Shop build D18)\n'
        '\t\tLobbyController.WirePassBadge() -- (2026-11-04, Missions build D18)\n',
    ),
    (
        '\t\tif ok and handled == true then\n\t\t\t\treturn true\n\t\t\tend\n\t\tend\n\t\tdispatch({ Kind = "Back" })\n',
        '\t\tif ok and handled == true then\n\t\t\t\treturn true\n\t\t\tend\n\t\tend\n'
        '\t\t-- (2026-11-04, Missions build) Esc / B / Backspace on Missions: its close (M9) plays, then it goes Back itself\n'
        '\t\tif shownScreen == Keys.UiScreens.PassScreen and LobbyController.PassCall("HandleBack") == true then\n'
        '\t\t\treturn true\n'
        '\t\tend\n'
        '\t\tdispatch({ Kind = "Back" })\n',
    ),
    (
        '\t\t\tLobbyController.InventoryCall("CycleTab", if action == "TabPrev" then -1 else 1) -- (2026-10-13, Inventory build)\n'
        '\t\telseif shopBinder ~= nil then\n',
        '\t\t\tLobbyController.InventoryCall("CycleTab", if action == "TabPrev" then -1 else 1) -- (2026-10-13, Inventory build)\n'
        '\t\telseif shownScreen == Keys.UiScreens.PassScreen then\n'
        '\t\t\tLobbyController.PassCall("CycleTab", if action == "TabPrev" then -1 else 1) -- (2026-11-04, Missions build)\n'
        '\t\telseif shopBinder ~= nil then\n',
    ),
    (
        '\nreturn LobbyController\n',
        '\n'
        '--[[\n'
        '\t(2026-11-04, Missions build; reference/missions/build/CONTRACT.md §6, ms-screen) PassController\'s Missions calls:\n'
        '\t"CycleTab" (Q / E, LB / RB on the Pass screen) and "HandleBack" (B / Backspace: Missions plays its close, M9, then\n'
        '\tgoes Back itself; true = handled). nil when PassController or the method is missing. Module fields, not locals\n'
        '\t(194 / 200 top-level locals).\n'
        ']]\n'
        'function LobbyController.PassCall(method: string, ...: any): any\n'
        '\tlocal module = script.Parent:FindFirstChild("PassController")\n'
        '\tif module == nil or not module:IsA("ModuleScript") then\n'
        '\t\treturn nil\n'
        '\tend\n'
        '\tlocal ok, pass = pcall(require, module)\n'
        '\tif not ok or type(pass) ~= "table" or type((pass :: any)[method]) ~= "function" then\n'
        '\t\treturn nil\n'
        '\tend\n'
        '\tlocal okCall, result = pcall((pass :: any)[method], pass, ...)\n'
        '\treturn if okCall then result else nil\n'
        'end\n'
        '\n'
        '-- (2026-11-04, Missions build D18) the hotbar\'s PASS badge = what can be claimed in Missions\n'
        '-- (MissionsController:ClaimableCount(): finished daily + special rows not claimed, + reached track tiers), refreshed on\n'
        '-- MissionsController.Changed; refreshLobbyEntry leaves it alone. Only while PassScreen is the Missions design (it has a\n'
        '-- Missions frame); no MissionsController: nothing changes.\n'
        'function LobbyController.WirePassBadge()\n'
        '\tlocal module = script.Parent:FindFirstChild("MissionsController")\n'
        '\tif module == nil or not module:IsA("ModuleScript") then\n'
        '\t\treturn\n'
        '\tend\n'
        '\tlocal ok, missions = pcall(require, module)\n'
        '\tif not ok or type(missions) ~= "table" then\n'
        '\t\treturn\n'
        '\tend\n'
        '\tlocal function apply()\n'
        '\t\tlocal gui = UiScreens:Get(Keys.UiScreens.PassScreen)\n'
        '\t\tlocal live = gui ~= nil and gui:FindFirstChild("Missions") ~= nil\n'
        '\t\tlocal n = 0\n'
        '\t\tif live and type((missions :: any).ClaimableCount) == "function" then\n'
        '\t\t\tlocal okCount, value = pcall((missions :: any).ClaimableCount, missions)\n'
        '\t\t\tn = if okCount then tonumber(value) or 0 else 0\n'
        '\t\tend\n'
        '\t\t(LobbyController :: any).PassBadge = n\n'
        '\t\tlocal binder = lobbyBinder :: any\n'
        '\t\tif binder ~= nil and type(binder.SetBadge) == "function" then\n'
        '\t\t\tpcall(binder.SetBadge, binder, "Pass", n)\n'
        '\t\tend\n'
        '\tend\n'
        '\tlocal changed = (missions :: any).Changed\n'
        '\tif changed ~= nil then\n'
        '\t\tlocal connected, connection = pcall(function()\n'
        '\t\t\treturn changed:Connect(function()\n'
        '\t\t\t\tapply()\n'
        '\t\t\tend)\n'
        '\t\tend)\n'
        '\t\tif connected and connection ~= nil then\n'
        '\t\t\ttable.insert(connections, connection)\n'
        '\t\tend\n'
        '\tend\n'
        '\tapply()\n'
        'end\n'
        '\n'
        'return LobbyController\n',
    ),
]

# ----------------------------------------------------------------------------------------------------------- InputRouting
EDITS["InputRouting"] = [
    (
        '\t  TabPrev   Q / LB, TabNext E / RB                   (shop / picker category tabs; the Weapons screen\'s categories)\n',
        '\t  TabPrev   Q / LB, TabNext E / RB                   (shop / picker category tabs; the Weapons screen\'s categories;\n'
        '\t                                                    2026-11-04: Missions\' REWARDS / CHALLENGES on the Pass screen)\n',
    ),
    (
        '\t\treturn screen == "Shop" or screen == "Loadouts" or screen == "Inventory"\n\telseif action == "Skin" then\n',
        '\t\t-- (2026-11-04, Missions build) Missions\' REWARDS / CHALLENGES (the Pass screen)\n'
        '\t\treturn screen == "Shop" or screen == "Loadouts" or screen == "Inventory" or screen == "Pass"\n'
        '\telseif action == "Skin" then\n',
    ),
]


def main() -> int:
    bad = 0
    for name, edits in EDITS.items():
        src = open(os.path.join(ROOT, "before", name + ".lua"), "rb").read().decode("utf-8")
        before = src.encode("utf-8")
        for i, (old, new) in enumerate(edits):
            n = src.count(old)
            if n != 1:
                print(f"{name} edit {i}: old string found {n} times")
                bad += 1
                continue
            src = src.replace(old, new)
        data = src.encode("utf-8")
        open(os.path.join(ROOT, "after", name + ".lua"), "wb").write(data)
        json.dump([{"old_string": o, "new_string": n} for o, n in edits], open(os.path.join(ROOT, "after", name + ".edits.json"), "w"), ensure_ascii=False, indent=1)
        print(f"{name}: before {len(before)} / {ck(before)}  after {len(data)} / {ck(data)}  ({len(edits)} edits)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())

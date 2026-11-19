# client_ui_lobby#32, round 4 perf (2026-11-13): the Test Range's frame keeps its controllers once found (no lazy()
# look-ups a frame), makes its RaycastParams once per hall and its pcall'd functions once. Look and behaviour identical.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"
HUNKS = [
    (
        "local function renderer(): any\n"
        "\treturn lazy(\"ProjectileRenderer\", Controllers.Parent:FindFirstChild(\"Rendering\"))\n"
        "end\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the controllers a frame reads (the settings, the input\n"
        "-- controller, the renderer while you jump in), kept once found: lazy() made a closure, a pcall, a FindFirstChild and\n"
        "-- a require for each, up to four times a frame. A miss is not kept (the next call looks again, as lazy() did);\n"
        "-- build() forgets them all, so every open looks them up afresh.\n"
        "local kept: { [string]: any } = {}\n"
        "\n"
        "local function keptLazy(name: string): any\n"
        "\tlocal module = kept[name]\n"
        "\tif module == nil then\n"
        "\t\tmodule = lazy(name)\n"
        "\t\tkept[name] = module\n"
        "\tend\n"
        "\treturn module\n"
        "end\n"
        "\n"
        "local function renderer(): any\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) kept like keptLazy's\n"
        "\tlocal module = kept[\"Rendering.ProjectileRenderer\"]\n"
        "\tif module == nil then\n"
        "\t\tmodule = lazy(\"ProjectileRenderer\", Controllers.Parent:FindFirstChild(\"Rendering\"))\n"
        "\t\tkept[\"Rendering.ProjectileRenderer\"] = module\n"
        "\tend\n"
        "\treturn module\n"
        "end\n",
    ),
    (
        "local function setting(name: string): any\n"
        "\tlocal settings = lazy(\"SettingsController\")\n"
        "\tif settings == nil then\n"
        "\t\treturn nil\n"
        "\tend\n"
        "\tlocal ok, value = pcall(function(): any\n"
        "\t\treturn settings:GetValue(name)\n"
        "\tend)\n"
        "\treturn if ok then value else nil\n"
        "end\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the same calls in the same pcalls as before, made once instead\n"
        "-- of as a new closure on every call (the step and the input read several settings a frame, and the step sets the\n"
        "-- cursor icon)\n"
        "local function readSetting(settings: any, name: string): any\n"
        "\treturn settings:GetValue(name)\n"
        "end\n"
        "\n"
        "local function hideCursorIcon(inputController: any, hidden: boolean)\n"
        "\tinputController:SetCursorIconHidden(Range.Reason, hidden)\n"
        "end\n"
        "\n"
        "local function setting(name: string): any\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) kept once found\n"
        "\tlocal settings = keptLazy(\"SettingsController\")\n"
        "\tif settings == nil then\n"
        "\t\treturn nil\n"
        "\tend\n"
        "\tlocal ok, value = pcall(readSetting, settings, name)\n"
        "\treturn if ok then value else nil\n"
        "end\n",
    ),
    (
        "\tlocal aimPoint: Vector3? = nil\n"
        "\n"
        "\tlocal self = {} :: Session\n",
        "\tlocal aimPoint: Vector3? = nil\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the aim's RaycastParams, kept with the hall model its\n"
        "\t-- filter holds (made again for another hall)\n"
        "\tlocal aimParams: RaycastParams? = nil\n"
        "\tlocal aimModel: Instance? = nil\n"
        "\n"
        "\tlocal self = {} :: Session\n",
    ),
    (
        "\tlocal function build()\n"
        "\t\ttakeCamera()\n"
        "\t\tlocal built = scene:Open()\n",
        "\tlocal function build()\n"
        "\t\ttable.clear(kept) -- (2026-11-13, round 4 perf, audit client_ui_lobby#32) every open looks them up afresh\n"
        "\t\ttakeCamera()\n"
        "\t\tlocal built = scene:Open()\n",
    ),
    (
        "\t\tkit = Kit.new({\n"
        "\t\t\tFolder = folder,\n"
        "\t\t\tWorld = {\n"
        "\t\t\t\tRaycast = function(origin: Vector3, displacement: Vector3): any\n"
        "\t\t\t\t\tlocal params = RaycastParams.new()\n"
        "\t\t\t\t\tparams.FilterType = Enum.RaycastFilterType.Include\n"
        "\t\t\t\t\tparams.FilterDescendantsInstances = { built.Model }\n"
        "\t\t\t\t\tparams.RespectCanCollide = true\n"
        "\t\t\t\t\tlocal hit = Workspace:Raycast(origin, displacement, params)\n",
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) one RaycastParams for this hall's casts (a flying\n"
        "\t\t-- grenade made a new one on every cast): the same filter, this hall's model, which never changes for this kit\n"
        "\t\tlocal worldParams = RaycastParams.new()\n"
        "\t\tworldParams.FilterType = Enum.RaycastFilterType.Include\n"
        "\t\tworldParams.FilterDescendantsInstances = { built.Model }\n"
        "\t\tworldParams.RespectCanCollide = true\n"
        "\t\tkit = Kit.new({\n"
        "\t\t\tFolder = folder,\n"
        "\t\t\tWorld = {\n"
        "\t\t\t\tRaycast = function(origin: Vector3, displacement: Vector3): any\n"
        "\t\t\t\t\tlocal params = worldParams\n"
        "\t\t\t\t\tlocal hit = Workspace:Raycast(origin, displacement, params)\n",
    ),
    (
        "\t\tframes = nil\n"
        "\t\tgiveCameraBack()\n"
        "\tend\n",
        "\t\tframes = nil\n"
        "\t\taimParams, aimModel = nil, nil -- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the hall is gone\n"
        "\t\tgiveCameraBack()\n"
        "\tend\n",
    ),
    (
        "\tstep = function(dt: number)\n"
        "\t\tlocal built = frames\n"
        "\t\tlocal currentBody = body\n"
        "\t\tif built == nil or currentBody == nil then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tlocal ok, problem = pcall(function()\n"
        "\t\t\tlocal t = now()\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the frame's work as one function made once: step (below)\n"
        "\t-- made a new closure for its pcall every frame, and one more for the lobby-view check. The same code in the same\n"
        "\t-- pcall (the do block keeps the body's lines as they were).\n"
        "\tlocal function viewActive(): boolean\n"
        "\t\treturn deps.View:IsActive() == true\n"
        "\tend\n"
        "\n"
        "\tlocal function stepFrame(dt: number, built: Scene.Frames, currentBody: any)\n"
        "\t\tdo\n"
        "\t\t\tlocal t = now()\n",
    ),
    (
        "\t\t\t\tlocal okActive, active = pcall(function(): boolean\n"
        "\t\t\t\t\treturn deps.View:IsActive() == true\n"
        "\t\t\t\tend)\n",
        "\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) no closure a frame\n"
        "\t\t\t\tlocal okActive, active = pcall(viewActive)\n",
    ),
    (
        "\t\t\tlocal origin, direction = currentBody:GetAimRay()\n"
        "\t\t\tlocal params = RaycastParams.new()\n"
        "\t\t\tparams.FilterType = Enum.RaycastFilterType.Include\n"
        "\t\t\tparams.FilterDescendantsInstances = { built.Model }\n"
        "\t\t\tparams.RespectCanCollide = true\n"
        "\t\t\tlocal reach = direction * Range.AimDistance\n",
        "\t\t\tlocal origin, direction = currentBody:GetAimRay()\n"
        "\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) one RaycastParams per hall (a new one every frame\n"
        "\t\t\t-- before), made again whenever the hall's model is not the one its filter holds\n"
        "\t\t\tlocal params = aimParams\n"
        "\t\t\tif params == nil or aimModel ~= built.Model then\n"
        "\t\t\t\tlocal made = RaycastParams.new()\n"
        "\t\t\t\tmade.FilterType = Enum.RaycastFilterType.Include\n"
        "\t\t\t\tmade.FilterDescendantsInstances = { built.Model }\n"
        "\t\t\t\tmade.RespectCanCollide = true\n"
        "\t\t\t\taimParams, aimModel = made, built.Model\n"
        "\t\t\t\tparams = made\n"
        "\t\t\tend\n"
        "\t\t\tlocal reach = direction * Range.AimDistance\n",
    ),
    (
        "\t\t\tlocal inputController = lazy(\"InputController\")\n"
        "\t\t\tif inputController ~= nil then\n"
        "\t\t\t\tpcall(function()\n"
        "\t\t\t\t\tinputController:SetCursorIconHidden(Range.Reason, not free)\n"
        "\t\t\t\tend)\n"
        "\t\t\tend\n"
        "\t\tend)\n"
        "\t\tif not ok then\n",
        "\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) kept once found; the same call in the same pcall\n"
        "\t\t\tlocal inputController = keptLazy(\"InputController\")\n"
        "\t\t\tif inputController ~= nil then\n"
        "\t\t\t\tpcall(hideCursorIcon, inputController, not free)\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\tend\n"
        "\n"
        "\tstep = function(dt: number)\n"
        "\t\tlocal built = frames\n"
        "\t\tlocal currentBody = body\n"
        "\t\tif built == nil or currentBody == nil then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) stepFrame, made once\n"
        "\t\tlocal ok, problem = pcall(stepFrame, dt, built, currentBody)\n"
        "\t\tif not ok then\n",
    ),
]

# client_ui_lobby#33 (round 4 perf): LobbyWalk (the lobby plate). No closure per walker per frame (puppet SetCFrame), the ground
# probe's vectors made once, steer()'s keys table refilled, the Roblox camera's first-frame distance worked out only when used.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk"
HUNKS = [
    (
        "local DROP = CONFIG.Walker.RootSize.Y / 2 + CONFIG.Walker.HipHeight -- root centre to feet\n",
        "local DROP = CONFIG.Walker.RootSize.Y / 2 + CONFIG.Walker.HipHeight -- root centre to feet\n"
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) step()'s per-walker vectors and the puppet setter, made once (every\n"
        "-- walker made them, and a closure, every frame): the same values, the same pcall\n"
        "local FEET_DROP = Vector3.new(0, DROP, 0)\n"
        "local PROBE_LIFT = Vector3.new(0, 0.5, 0)\n"
        "local PROBE_DOWN = Vector3.new(0, -(0.5 + T.GroundProbe), 0)\n"
        "local function setPuppetFrame(puppet: any, frame: CFrame)\n"
        "\tpuppet:SetCFrame(frame)\n"
        "end\n",
    ),
    # steer(): one keys table, refilled every frame
    (
        "\t-- the local walker follows the controls (camera-relative)\n\tlocal function steer()\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) steer()'s keys, one table refilled every frame (moveInput only reads it)\n"
        "\tlocal steerKeys: Keys = { Forward = false, Back = false, Left = false, Right = false }\n"
        "\n"
        "\t-- the local walker follows the controls (camera-relative)\n\tlocal function steer()\n",
    ),
    (
        "\t\tlocal keys: Keys = {\n"
        "\t\t\tForward = anyDown(FORWARD_KEYS),\n"
        "\t\t\tBack = anyDown(BACK_KEYS),\n"
        "\t\t\tLeft = if arrows then anyDown(LEFT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.A),\n"
        "\t\t\tRight = if arrows then anyDown(RIGHT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.D),\n"
        "\t\t}\n",
        "\t\tlocal keys = steerKeys\n"
        "\t\tkeys.Forward = anyDown(FORWARD_KEYS)\n"
        "\t\tkeys.Back = anyDown(BACK_KEYS)\n"
        "\t\tkeys.Left = if arrows then anyDown(LEFT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.A)\n"
        "\t\tkeys.Right = if arrows then anyDown(RIGHT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.D)\n",
    ),
    # robloxCamera(): the first frame's distance only when a first frame is placed
    (
        "\t-- (2026-11-03, Roblox) Roblox's own camera follows this visit's walker while camera input is allowed; under a menu,\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) a first frame's distance (two attribute reads), worked out only when a\n"
        "\t-- first frame is placed (robloxCamera did it every frame for nothing)\n"
        "\tlocal function robloxStartDistance(): number\n"
        "\t\tlocal low, high = robloxZoom(if robloxClaim ~= nil then robloxClaim.MaxZoom else 128)\n"
        "\t\treturn math.clamp(T.RobloxStartDistance, low, high)\n"
        "\tend\n"
        "\n"
        "\t-- (2026-11-03, Roblox) Roblox's own camera follows this visit's walker while camera input is allowed; under a menu,\n",
    ),
    (
        "\t\tlocal player = Players.LocalPlayer\n"
        "\t\tlocal low, high = robloxZoom(if robloxClaim ~= nil then robloxClaim.MaxZoom else 128)\n"
        "\t\tlocal startDistance = math.clamp(T.RobloxStartDistance, low, high)\n",
        "\t\tlocal player = Players.LocalPlayer\n",
    ),
    (
        "WalkCamera.yawOf(root.CFrame.LookVector, CONFIG.SpawnFacing), startDistance, T.RobloxStartPitch)\n",
        "WalkCamera.yawOf(root.CFrame.LookVector, CONFIG.SpawnFacing), robloxStartDistance(), T.RobloxStartPitch)\n",
    ),
    (
        "\t\t\tcurrent.CFrame = LobbyWalk.robloxPose(CONFIG.Origin, CONFIG.SpawnFacing, startDistance, T.RobloxStartPitch)\n",
        "\t\t\tcurrent.CFrame = LobbyWalk.robloxPose(CONFIG.Origin, CONFIG.SpawnFacing, robloxStartDistance(), T.RobloxStartPitch)\n",
    ),
    # step(): the walkers' loop
    (
        "\t\t\t\tlocal feet = root.Position - Vector3.new(0, DROP, 0)\n"
        "\t\t\t\tgrounded = Workspace:Raycast(feet + Vector3.new(0, 0.5, 0), Vector3.new(0, -(0.5 + T.GroundProbe), 0), probe) ~= nil\n"
        "\t\t\tend\n"
        "\t\t\tpcall(function()\n"
        "\t\t\t\tpuppet:SetCFrame(frame)\n"
        "\t\t\tend)\n",
        "\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the probe stays every frame (plate parts stream in and out, so a\n"
        "\t\t\t\t-- still walker's answer can change); only its vectors are made once now\n"
        "\t\t\t\tlocal feet = root.Position - FEET_DROP\n"
        "\t\t\t\tgrounded = Workspace:Raycast(feet + PROBE_LIFT, PROBE_DOWN, probe) ~= nil\n"
        "\t\t\tend\n"
        "\t\t\tpcall(setPuppetFrame, puppet, frame) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) no closure per walker\n",
    ),
]

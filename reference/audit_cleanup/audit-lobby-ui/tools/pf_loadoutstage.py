# client_ui_lobby#33 (round 4 perf): LoadoutStage. values() refills its tables (11 new ones a frame), apply writes its own frames'
# Position / Scale / Visible and the tint copy's part colours on a change, the live model is looked up only when it is used.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LoadoutStage"
HUNKS = [
    # the header's note on screen fades
    (
        "\tScreen fades restore the transparencies they recorded (UiScreens.Transitions): Step writes every property each\n"
        "\tframe, so a restored value never sticks.\n]]\n",
        "\tScreen fades restore the transparencies they recorded (UiScreens.Transitions): Step writes every transparency (and\n"
        "\tcolour) each frame, so a restored value never sticks. (2026-11-13, round 4 perf, audit client_ui_lobby#33) This module's\n"
        "\town frames' Position / Scale / Visible and the tint copy's part colours are written on a change only (no other writer).\n]]\n",
    ),
    (
        "type Tint = { Viewport: ViewportFrame, Camera: Camera, Model: Model, Source: Model, Parts: { TintPart } }\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) Flash: the flash its part colours were last written for (nil: not yet)\n"
        "type Tint = { Viewport: ViewportFrame, Camera: Camera, Model: Model, Source: Model, Parts: { TintPart }, Flash: number? }\n",
    ),
    # values(): the frame's tables, made once
    (
        "\t-- every value of the frame at time t (pure)\n"
        "\tlocal function values(t: number): { [string]: any }\n"
        "\t\tlocal v: { [string]: any } = {}\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) values() refills these tables (it built 11 new ones every frame: the\n"
        "\t-- frame, the padlock, the shard list and 8 shards); apply reads them at once and `last` (Inspect copies it) only ever holds\n"
        "\t-- the newest\n"
        "\tlocal frameV: { [string]: any } = {}\n"
        "\tlocal framePad: { [string]: any } = {}\n"
        "\tlocal frameShards: { { [string]: any } } = {}\n"
        "\tfor i = 1, M.Shards do\n"
        "\t\tframeShards[i] = {}\n"
        "\tend\n"
        "\n"
        "\t-- every value of the frame at time t (pure)\n"
        "\tlocal function values(t: number): { [string]: any }\n"
        "\t\tlocal v = frameV\n",
    ),
    (
        "\t\tlocal pad = { Visible = false, Drop = 1, Alpha = 0, Scale = 1, Rotation = v.Sway }\n",
        "\t\tlocal pad = framePad\n"
        "\t\tpad.Visible, pad.Drop, pad.Alpha, pad.Scale, pad.Rotation = false, 1, 0, 1, v.Sway\n",
    ),
    (
        "\t\tlocal shardList = {}\n"
        "\t\tlocal count = 0\n"
        "\t\tfor i = 1, M.Shards do\n"
        "\t\t\tlocal a = ((i - 1) / M.Shards) * math.pi * 2 + M.ShardAngle\n"
        "\t\t\tlocal u = if unlockAt > NEVER and ua >= 0 and ua < M.ShardLife then seg(ua, M.ShardDelay, M.ShardFly) else 1\n"
        "\t\t\tlocal fly = outCubic(u)\n"
        "\t\t\tlocal shard = {\n"
        "\t\t\t\tVisible = u < 1,\n"
        "\t\t\t\tX = math.cos(a) * M.ShardReachX * fly,\n"
        "\t\t\t\tY = math.sin(a) * M.ShardReachY * fly,\n"
        "\t\t\t\tRotation = u * M.ShardSpin + (i - 1) * M.ShardStep,\n"
        "\t\t\t\tSize = M.ShardSize * (1 - u * M.ShardShrink),\n"
        "\t\t\t\tTransparency = u,\n"
        "\t\t\t}\n"
        "\t\t\tif shard.Visible then\n"
        "\t\t\t\tcount += 1\n"
        "\t\t\tend\n"
        "\t\t\ttable.insert(shardList, shard)\n"
        "\t\tend\n",
        "\t\tlocal shardList = frameShards\n"
        "\t\tlocal count = 0\n"
        "\t\tfor i = 1, M.Shards do\n"
        "\t\t\tlocal a = ((i - 1) / M.Shards) * math.pi * 2 + M.ShardAngle\n"
        "\t\t\tlocal u = if unlockAt > NEVER and ua >= 0 and ua < M.ShardLife then seg(ua, M.ShardDelay, M.ShardFly) else 1\n"
        "\t\t\tlocal fly = outCubic(u)\n"
        "\t\t\tlocal shard = shardList[i]\n"
        "\t\t\tshard.Visible = u < 1\n"
        "\t\t\tshard.X = math.cos(a) * M.ShardReachX * fly\n"
        "\t\t\tshard.Y = math.sin(a) * M.ShardReachY * fly\n"
        "\t\t\tshard.Rotation = u * M.ShardSpin + (i - 1) * M.ShardStep\n"
        "\t\t\tshard.Size = M.ShardSize * (1 - u * M.ShardShrink)\n"
        "\t\t\tshard.Transparency = u\n"
        "\t\t\tif shard.Visible then\n"
        "\t\t\t\tcount += 1\n"
        "\t\t\tend\n"
        "\t\tend\n",
    ),
    (
        "\t\t\tv.Padlock = { Visible = false, Drop = 1, Alpha = 0, Scale = 1, Rotation = 0 }\n",
        "\t\t\tpad.Visible, pad.Drop, pad.Alpha, pad.Scale, pad.Rotation = false, 1, 0, 1, 0 -- (2026-11-13, round 4 perf) refilled\n"
        "\t\t\tv.Padlock = pad\n",
    ),
    # apply(): this module's own frames written on a change
    (
        "\t-- writes the frame (and keeps the tint on the live model)\n"
        "\tlocal function apply(v: { [string]: any })\n"
        "\t\tlast = v\n"
        "\t\troot.Position = UDim2.fromScale(0.5, 0.5 + v.Bob / D.Y)\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) what apply last wrote to this module's own frames: the root's and the\n"
        "\t-- live frame's Position, the StagePop scale, the padlock's and the shards' Visible (nothing else writes those: WeaponPreview\n"
        "\t-- sets its frame's Position once, the binders move the host). Written on a change only; transparencies and colours are\n"
        "\t-- still written every frame (UiScreens.Transitions writes back the transparencies it recorded when a screen fade ends)\n"
        "\tlocal drawnBob: number? = nil\n"
        "\tlocal drawnSlide: number? = nil\n"
        "\tlocal drawnPop: number? = nil\n"
        "\tlocal drawnPadlock: boolean? = nil\n"
        "\tlocal drawnShards: { boolean } = {}\n"
        "\n"
        "\t-- writes the frame (and keeps the tint on the live model)\n"
        "\tlocal function apply(v: { [string]: any })\n"
        "\t\tlast = v\n"
        "\t\tif v.Bob ~= drawnBob then\n"
        "\t\t\tdrawnBob = v.Bob\n"
        "\t\t\troot.Position = UDim2.fromScale(0.5, 0.5 + v.Bob / D.Y)\n"
        "\t\tend\n",
    ),
    (
        "\t\t\tcurrent.Frame.Position = UDim2.fromScale(0.5 + v.Slide / D.X, 0.5)\n"
        "\t\t\tlocal pop = livePop\n"
        "\t\t\tif pop ~= nil then\n"
        "\t\t\t\tpop.Scale = v.Pop\n"
        "\t\t\tend\n"
        "\t\t\tlocal viewport = current.Viewport\n"
        "\t\t\tviewport.ImageTransparency = 1 - v.Alpha\n"
        "\t\t\tviewport.ImageColor3 = dimColor:Lerp(WHITE, v.Flash)\n"
        "\t\t\tviewport.Ambient = baseAmbient:Lerp(DARK_AMBIENT, v.Dim)\n"
        "\t\t\tlocal model = liveModel()\n"
        "\t\t\tlocal needTint = model ~= nil and (v.Dim > 0.001 or v.Flash > 0.001)\n",
        "\t\t\tif v.Slide ~= drawnSlide then\n"
        "\t\t\t\tdrawnSlide = v.Slide\n"
        "\t\t\t\tcurrent.Frame.Position = UDim2.fromScale(0.5 + v.Slide / D.X, 0.5)\n"
        "\t\t\tend\n"
        "\t\t\tlocal pop = livePop\n"
        "\t\t\tif pop ~= nil and v.Pop ~= drawnPop then\n"
        "\t\t\t\tdrawnPop = v.Pop\n"
        "\t\t\t\tpop.Scale = v.Pop\n"
        "\t\t\tend\n"
        "\t\t\tlocal viewport = current.Viewport\n"
        "\t\t\tviewport.ImageTransparency = 1 - v.Alpha\n"
        "\t\t\tviewport.ImageColor3 = dimColor:Lerp(WHITE, v.Flash)\n"
        "\t\t\tviewport.Ambient = baseAmbient:Lerp(DARK_AMBIENT, v.Dim)\n"
        "\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the live model is looked up only when a tint is wanted or shown (an\n"
        "\t\t\t-- unlocked gun did two FindFirstChildOfClass a frame for nothing)\n"
        "\t\t\tlocal wantTint = v.Dim > 0.001 or v.Flash > 0.001\n"
        "\t\t\tlocal model = if wantTint or tint ~= nil then liveModel() else nil\n"
        "\t\t\tlocal needTint = model ~= nil and wantTint\n",
    ),
    (
        "\t\t\t\tfor _, entry in currentTint.Parts do\n"
        "\t\t\t\t\tentry.Part.Color = entry.Grey:Lerp(WHITE, v.Flash)\n"
        "\t\t\t\tend\n",
        "\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the grey copy's part colours change only with the flash (this\n"
        "\t\t\t\t-- private copy has no other writer): rewritten when v.Flash moved, not every frame\n"
        "\t\t\t\tif currentTint.Flash ~= v.Flash then\n"
        "\t\t\t\t\tcurrentTint.Flash = v.Flash\n"
        "\t\t\t\t\tfor _, entry in currentTint.Parts do\n"
        "\t\t\t\t\t\tentry.Part.Color = entry.Grey:Lerp(WHITE, v.Flash)\n"
        "\t\t\t\t\tend\n"
        "\t\t\t\tend\n",
    ),
    (
        "\t\tlocal pad = v.Padlock\n"
        "\t\tpadlock.Visible = pad.Visible\n"
        "\t\tif pad.Visible then\n",
        "\t\tlocal pad = v.Padlock\n"
        "\t\tif pad.Visible ~= drawnPadlock then\n"
        "\t\t\tdrawnPadlock = pad.Visible\n"
        "\t\t\tpadlock.Visible = pad.Visible\n"
        "\t\tend\n"
        "\t\tif pad.Visible then\n",
    ),
    (
        "\t\t\tlocal s = v.ShardList[i]\n"
        "\t\t\tshard.Visible = s.Visible\n"
        "\t\t\tif s.Visible then\n",
        "\t\t\tlocal s = v.ShardList[i]\n"
        "\t\t\tif drawnShards[i] ~= s.Visible then\n"
        "\t\t\t\tdrawnShards[i] = s.Visible\n"
        "\t\t\t\tshard.Visible = s.Visible\n"
        "\t\t\tend\n"
        "\t\t\tif s.Visible then\n",
    ),
    # Step(): the live model / camera looked up only when a roll applies
    (
        "\t\t\tlocal model = liveModel()\n"
        "\t\t\tlocal camera = current.Viewport.CurrentCamera\n"
        "\t\t\tif model ~= nil and camera ~= nil and roll ~= 0 then\n"
        "\t\t\t\tmodel:PivotTo(CFrame.fromAxisAngle(camera.CFrame.LookVector, math.rad(roll)) * model:GetPivot())\n"
        "\t\t\tend\n",
        "\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) looked up only when there is a roll to apply (Calm: never)\n"
        "\t\t\tif roll ~= 0 then\n"
        "\t\t\t\tlocal model = liveModel()\n"
        "\t\t\t\tlocal camera = current.Viewport.CurrentCamera\n"
        "\t\t\t\tif model ~= nil and camera ~= nil then\n"
        "\t\t\t\t\tmodel:PivotTo(CFrame.fromAxisAngle(camera.CFrame.LookVector, math.rad(roll)) * model:GetPivot())\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n",
    ),
]

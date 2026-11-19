# client_ui_lobby#32, round 4 perf (2026-11-13): the Test Range HUD resolves its paths once, skips the hidden Board's
# meter texts, and draws the charge dots / FAVORITE only when they change. Look and behaviour identical.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range.Hud"
HUNKS = [
    (
        "\t\telse { Exit = \"Board.Exit\", Buy = \"Board.Buy\", Notice = \"Board.Notice\", Keys = \"Board.Keys\", Favorite = \"Board.Favorite\", Edit = \"Board.Edit\" }\n"
        "\tlocal favoriteOn = false\n",
        "\t\telse { Exit = \"Board.Exit\", Buy = \"Board.Buy\", Notice = \"Board.Notice\", Keys = \"Board.Keys\", Favorite = \"Board.Favorite\", Edit = \"Board.Edit\" }\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the paths Step and rescale read every frame, joined once\n"
        "\t-- (three strings and two small tables a frame before)\n"
        "\tlocal FAVORITE_SHAPE = PATH.Favorite .. \".Shape\"\n"
        "\tlocal FAVORITE_LABEL = PATH.Favorite .. \".Label\"\n"
        "\tlocal FAVORITE_SPLAT = PATH.Favorite .. \".Splat\"\n"
        "\tlocal SCALE_PATHS = { \"Firing.Keys.Scale\", \"Firing.NoticeHost.Scale\" }\n"
        "\tlocal SCOPE_LINES = { \"Scope.Hole.LineH\", \"Scope.Hole.LineV\" }\n"
        "\tlocal favoriteOn = false\n",
    ),
    (
        "\tlocal smoothedDps = 0\n"
        "\n"
        "\tlocal self = {} :: Hud\n",
        "\tlocal smoothedDps = 0\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) what Step last drew on the charge dots and FAVORITE (nil:\n"
        "\t-- draw on the next Step)\n"
        "\tlocal dotsLit: number? = nil\n"
        "\tlocal dotsAlpha: number? = nil\n"
        "\tlocal dotsFor: Instance? = nil\n"
        "\tlocal favoriteDrawn: number? = nil\n"
        "\tlocal favoriteAlpha: number? = nil\n"
        "\n"
        "\tlocal self = {} :: Hud\n",
    ),
    (
        "\tlocal function part(path: string): any\n"
        "\t\treturn find(root, path)\n"
        "\tend\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) each path is looked up once and kept while what it found\n"
        "\t-- is still in the tree (Step split and searched 15 to 20 paths a frame); a path not found is searched again on\n"
        "\t-- the next call, as before\n"
        "\tlocal resolved: { [string]: Instance? } = {}\n"
        "\n"
        "\tlocal function part(path: string): any\n"
        "\t\tlocal known = resolved[path]\n"
        "\t\tif known ~= nil and known.Parent ~= nil then\n"
        "\t\t\treturn known\n"
        "\t\tend\n"
        "\t\tlocal found = find(root, path)\n"
        "\t\tresolved[path] = found\n"
        "\t\treturn found\n"
        "\tend\n",
    ),
    (
        "\t\tfor _, path in { \"Firing.Keys.Scale\", \"Firing.NoticeHost.Scale\" } do\n",
        "\t\tfor _, path in SCALE_PATHS do -- (2026-11-13, round 4 perf, audit client_ui_lobby#32) made once\n",
    ),
    (
        "\tlocal function stepCounters()\n"
        "\t\tfor _, counter in counters do\n",
        "\tlocal function stepCounters()\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the meter's rows are on the old Board, which Show\n"
        "\t\t-- hides while the Firing frame is up: then none of them can show and nothing reads their texts back, so no\n"
        "\t\t-- easing, formatting or six text writes a frame (setCounter still moves the values; a Board shown again gets\n"
        "\t\t-- them on its next frame)\n"
        "\t\tif firing ~= nil then\n"
        "\t\t\tlocal board = part(\"Board\")\n"
        "\t\t\tif board ~= nil and not board.Visible then\n"
        "\t\t\t\treturn\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\t\tfor _, counter in counters do\n",
    ),
    (
        "\t\t\t\tif d:IsA(\"Frame\") then\n"
        "\t\t\t\t\td.BackgroundTransparency = 1\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\t\tself:SetOwned(info.Owned, info.Price)\n",
        "\t\t\t\tif d:IsA(\"Frame\") then\n"
        "\t\t\t\t\td.BackgroundTransparency = 1\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) Show set the dots and FAVORITE's blend: the next Step\n"
        "\t\t-- draws them\n"
        "\t\tdotsLit, favoriteDrawn = nil, nil\n"
        "\t\tself:SetOwned(info.Owned, info.Price)\n",
    ),
    (
        "\t\t\tlocal shape = part(PATH.Favorite .. \".Shape\")\n"
        "\t\t\tif shape ~= nil and shape:IsA(\"ImageLabel\") then\n"
        "\t\t\t\tshape.ImageColor3 = Hud.Dark:Lerp(Color3.new(1, 1, 1), favoriteA)\n"
        "\t\t\tend\n"
        "\t\t\tlocal label = part(PATH.Favorite .. \".Label\")\n"
        "\t\t\tif label ~= nil and label:IsA(\"TextLabel\") then\n"
        "\t\t\t\tlabel.TextColor3 = Color3.new(1, 1, 1):Lerp(Color3.new(0, 0, 0), favoriteA)\n"
        "\t\t\tend\n"
        "\t\t\tlocal splatImage = part(PATH.Favorite .. \".Splat\")\n"
        "\t\t\tif splatImage ~= nil and splatImage:IsA(\"ImageLabel\") then\n"
        "\t\t\t\tsplatImage.ImageTransparency = 1 - favoriteA * alpha\n"
        "\t\t\tend\n"
        "\t\tend\n",
        "\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) drawn when the blend or the HUD's fade moved: Step\n"
        "\t\t\t-- is the only writer of these three (applyFade writes other properties and skips the splat; Press gives\n"
        "\t\t\t-- FAVORITE no splat), so the same values went in again every frame\n"
        "\t\t\tif favoriteA ~= favoriteDrawn or alpha ~= favoriteAlpha then\n"
        "\t\t\t\tfavoriteDrawn, favoriteAlpha = favoriteA, alpha\n"
        "\t\t\t\tlocal shape = part(FAVORITE_SHAPE)\n"
        "\t\t\t\tif shape ~= nil and shape:IsA(\"ImageLabel\") then\n"
        "\t\t\t\t\tshape.ImageColor3 = Hud.Dark:Lerp(Color3.new(1, 1, 1), favoriteA)\n"
        "\t\t\t\tend\n"
        "\t\t\t\tlocal label = part(FAVORITE_LABEL)\n"
        "\t\t\t\tif label ~= nil and label:IsA(\"TextLabel\") then\n"
        "\t\t\t\t\tlabel.TextColor3 = Color3.new(1, 1, 1):Lerp(Color3.new(0, 0, 0), favoriteA)\n"
        "\t\t\t\tend\n"
        "\t\t\t\tlocal splatImage = part(FAVORITE_SPLAT)\n"
        "\t\t\t\tif splatImage ~= nil and splatImage:IsA(\"ImageLabel\") then\n"
        "\t\t\t\t\tsplatImage.ImageTransparency = 1 - favoriteA * alpha\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n"
        "\t\tend\n",
    ),
    (
        "\t\t\tlocal lit = Hud.chargeDots(state.Charge)\n"
        "\t\t\tfor _, d in dots:GetChildren() do\n"
        "\t\t\t\tif d:IsA(\"Frame\") then\n"
        "\t\t\t\t\tlocal index = tonumber(string.sub(d.Name, 4)) or 0\n"
        "\t\t\t\t\td.BackgroundTransparency = if index <= lit then 1 - alpha else 1\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n"
        "\t\tend\n",
        "\t\t\tlocal lit = Hud.chargeDots(state.Charge)\n"
        "\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the dots are drawn when what they show changes\n"
        "\t\t\t-- (the lit count or the HUD's fade): this module is their only writer (Show resets them, applyFade skips\n"
        "\t\t\t-- them), so a frame with the same two values wrote the same transparencies again (GetChildren and about\n"
        "\t\t\t-- 70 property calls a frame)\n"
        "\t\t\tif lit ~= dotsLit or alpha ~= dotsAlpha or dots ~= dotsFor then\n"
        "\t\t\t\tdotsLit, dotsAlpha, dotsFor = lit, alpha, dots\n"
        "\t\t\t\tfor _, d in dots:GetChildren() do\n"
        "\t\t\t\t\tif d:IsA(\"Frame\") then\n"
        "\t\t\t\t\t\tlocal index = tonumber(string.sub(d.Name, 4)) or 0\n"
        "\t\t\t\t\t\td.BackgroundTransparency = if index <= lit then 1 - alpha else 1\n"
        "\t\t\t\t\tend\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n"
        "\t\tend\n",
    ),
    (
        "\t\t\t\tfor _, name in { \"LineH\", \"LineV\" } do\n"
        "\t\t\t\t\tlocal line = part(\"Scope.Hole.\" .. name)\n",
        "\t\t\t\tfor _, path in SCOPE_LINES do -- (2026-11-13, round 4 perf, audit client_ui_lobby#32) joined once\n"
        "\t\t\t\t\tlocal line = part(path)\n",
    ),
]

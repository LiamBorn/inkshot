# client_ui_lobby#33 (round 4 perf): WeaponsScreenFinal (the live Weapons binder). Counter texts formatted on a change, the
# cards' / rolls' dirty-check keys compared in place, no per-frame closures (band drawer, stage step), WFBaseT read once.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenFinal"
HUNKS = [
    # the Legendary band: one drawer for every card
    (
        "-- (2026-11-08) a Legendary card's band, in the shape of the look on show, fading with the card\n"
        "local function shineCard(c: any, now: number, screenAlpha: number)\n"
        "\tlocal p = c.Parts\n"
        "\tif p.ShineRest == nil and p.ShineSel == nil then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal alpha = c.A.V * screenAlpha\n"
        "\tlocal function draw(picture: any, look: boolean)\n"
        "\t\tif picture ~= nil then\n"
        "\t\t\tpicture.ImageTransparency = 1 - CardShine.Strength * alpha\n"
        "\t\t\tCardShine.step(picture, now, look and alpha > 0.01)\n"
        "\t\tend\n"
        "\tend\n"
        "\tdraw(p.ShineRest, not c.Selected)\n"
        "\tdraw(p.ShineSel, c.Selected)\n"
        "end\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) one band of a Legendary card: its fade, then CardShine's step (shineCard's\n"
        "-- old inner draw(), unchanged, with alpha and now passed in instead of a new closure per card per frame)\n"
        "local function drawShine(picture: any, look: boolean, alpha: number, now: number)\n"
        "\tif picture ~= nil then\n"
        "\t\tpicture.ImageTransparency = 1 - CardShine.Strength * alpha\n"
        "\t\tCardShine.step(picture, now, look and alpha > 0.01)\n"
        "\tend\n"
        "end\n"
        "\n"
        "-- (2026-11-08) a Legendary card's band, in the shape of the look on show, fading with the card\n"
        "local function shineCard(c: any, now: number, screenAlpha: number)\n"
        "\tlocal p = c.Parts\n"
        "\tif p.ShineRest == nil and p.ShineSel == nil then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal alpha = c.A.V * screenAlpha\n"
        "\tdrawShine(p.ShineRest, not c.Selected, alpha, now)\n"
        "\tdrawShine(p.ShineSel, c.Selected, alpha, now)\n"
        "end\n",
    ),
    # paintRoll: no key table per roll per frame
    (
        "\t\tlocal rv = r.R.V\n"
        "\t\tlocal key = { rv, alpha, dy, r.Cur, r.Incoming }\n"
        "\t\tlocal last = r.Last\n"
        "\t\tif not force and last ~= nil and last[1] == key[1] and last[2] == key[2] and last[3] == key[3] and last[4] == key[4] and last[5] == key[5] then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tr.Last = key\n",
        "\t\tlocal rv = r.R.V\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) compared in place: the key table is made only when the roll repaints\n"
        "\t\t-- (the eight rolls built one each every frame)\n"
        "\t\tlocal last = r.Last\n"
        "\t\tif not force and last ~= nil and last[1] == rv and last[2] == alpha and last[3] == dy and last[4] == r.Cur and last[5] == r.Incoming then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tr.Last = { rv, alpha, dy, r.Cur, r.Incoming }\n",
    ),
    # paintCard: no 14-value key table per card per frame
    (
        "\t\tlocal key = { s, lift, scale, alpha, c.Dy.V, c.Dx.V, c.LockV.V, c.LockS.V, c.LockDy.V, c.LockA.V, c.Sheen.V, c.TagS.V, c.TagA.V, c.Index }\n"
        "\t\tlocal last = c.Last\n"
        "\t\tif not force and last ~= nil then\n"
        "\t\t\tlocal same = true\n"
        "\t\t\tfor i = 1, #key do\n"
        "\t\t\t\tif last[i] ~= key[i] then\n"
        "\t\t\t\t\tsame = false\n"
        "\t\t\t\t\tbreak\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n"
        "\t\t\tif same then\n"
        "\t\t\t\treturn\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\t\tc.Last = key\n",
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) compared in place: the 14-value key table is made only when the card\n"
        "\t\t-- repaints (every card built one every frame); a nil Index is left out of the comparison, as #key did\n"
        "\t\tlocal dy, dx, lockV, lockS, lockDy, lockA = c.Dy.V, c.Dx.V, c.LockV.V, c.LockS.V, c.LockDy.V, c.LockA.V\n"
        "\t\tlocal sheen, tagS, tagA, index = c.Sheen.V, c.TagS.V, c.TagA.V, c.Index\n"
        "\t\tlocal last = c.Last\n"
        "\t\tif not force and last ~= nil and last[1] == s and last[2] == lift and last[3] == scale and last[4] == alpha and last[5] == dy\n"
        "\t\t\tand last[6] == dx and last[7] == lockV and last[8] == lockS and last[9] == lockDy and last[10] == lockA\n"
        "\t\t\tand last[11] == sheen and last[12] == tagS and last[13] == tagA and (index == nil or last[14] == index) then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tc.Last = { s, lift, scale, alpha, dy, dx, lockV, lockS, lockDy, lockA, sheen, tagS, tagA, index }\n",
    ),
    # the counters' formatting state (kills, coins) and the tab textures' recorded base, next to lastCoinsText
    (
        "\tlocal lastCoinsText = \"\"\n\tlocal function paint(force: boolean)\n",
        "\tlocal lastCoinsText = \"\"\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the kills and coins counters are formatted again only when their whole\n"
        "\t-- number changed (fmt is a pure function of it; it ran twice every frame); tabBaseT: each tab texture's recorded base\n"
        "\t-- (WFBaseT) once this binder has set it\n"
        "\tlocal killsShownN: number? = nil\n"
        "\tlocal killsShownText = \"\"\n"
        "\tlocal coinsShownN: number? = nil\n"
        "\tlocal coinsShownText = \"\"\n"
        "\tlocal tabBaseT: { [number]: any } = {}\n"
        "\tlocal function killsCount(): string\n"
        "\t\tlocal n = math.round(killsV.V)\n"
        "\t\tif n ~= killsShownN then\n"
        "\t\t\tkillsShownN, killsShownText = n, fmt(n)\n"
        "\t\tend\n"
        "\t\treturn killsShownText\n"
        "\tend\n"
        "\tlocal function coinsCount(): string\n"
        "\t\tlocal n = math.round(coinsV.V)\n"
        "\t\tif n ~= coinsShownN then\n"
        "\t\t\tcoinsShownN, coinsShownText = n, fmt(n)\n"
        "\t\tend\n"
        "\t\treturn coinsShownText\n"
        "\tend\n"
        "\tlocal function paint(force: boolean)\n",
    ),
    # the tab textures: a WFBaseT this binder set itself is kept, not read from the attribute every frame
    (
        "\t\t\t\t\tlocal base = tex:GetAttribute(\"WFBaseT\")\n\t\t\t\t\tif base == nil then\n",
        "\t\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) a base this binder set itself (its own restore clears it, and\n"
        "\t\t\t\t\t-- only its Destroy runs that) is kept in tabBaseT; one found on the attribute is still read every frame, as before\n"
        "\t\t\t\t\tlocal base: any = tabBaseT[i]\n"
        "\t\t\t\t\tif base == nil then\n"
        "\t\t\t\t\t\tbase = tex:GetAttribute(\"WFBaseT\")\n"
        "\t\t\t\t\tend\n"
        "\t\t\t\t\tif base == nil then\n",
    ),
    (
        "\t\t\t\t\t\t\ttex:SetAttribute(\"WFBaseT\", nil)\n\t\t\t\t\t\tend)\n\t\t\t\t\tend\n",
        "\t\t\t\t\t\t\ttex:SetAttribute(\"WFBaseT\", nil)\n\t\t\t\t\t\tend)\n"
        "\t\t\t\t\t\ttabBaseT[i] = base\n"
        "\t\t\t\t\tend\n",
    ),
    # the six stat counters: formatted again only when their number changed
    (
        "\t\t\tif info ~= nil then\n"
        "\t\t\t\tlocal text = numberText(statNum[i].V, info.Decimals) .. info.Suffix\n"
        "\t\t\t\tlocal line = r.Lines[r.Cur]\n",
        "\t\t\tif info ~= nil then\n"
        "\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the counter is formatted again only when its number, decimals or\n"
        "\t\t\t\t-- suffix changed (a zero's sign too: -0 formats as \"-0.0\"); the label is still compared every frame, as before\n"
        "\t\t\t\tlocal num = statNum[i].V\n"
        "\t\t\t\tlocal text = r.NumText\n"
        "\t\t\t\tif text == nil or num ~= r.NumV or 1 / num ~= 1 / r.NumV or info.Decimals ~= r.NumDecimals or info.Suffix ~= r.NumSuffix then\n"
        "\t\t\t\t\ttext = numberText(num, info.Decimals) .. info.Suffix\n"
        "\t\t\t\t\tr.NumV, r.NumDecimals, r.NumSuffix, r.NumText = num, info.Decimals, info.Suffix, text\n"
        "\t\t\t\tend\n"
        "\t\t\t\tlocal line = r.Lines[r.Cur]\n",
    ),
    # kills and coins
    (
        "\t\tlocal killsText = killsFixed or fmt(math.round(killsV.V))\n"
        "\t\tif (P.KillsCount :: TextLabel).Text ~= killsText then\n"
        "\t\t\tsetText(P.KillsCount, killsText)\n"
        "\t\tend\n"
        "\t\tif P.Coins ~= nil and P.Coins.Amount ~= nil then\n"
        "\t\t\tlocal text = fmt(math.round(coinsV.V))\n",
        "\t\tlocal killsText = killsFixed or killsCount() -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) formatted on a change\n"
        "\t\tif (P.KillsCount :: TextLabel).Text ~= killsText then\n"
        "\t\t\tsetText(P.KillsCount, killsText)\n"
        "\t\tend\n"
        "\t\tif P.Coins ~= nil and P.Coins.Amount ~= nil then\n"
        "\t\t\tlocal text = coinsCount() -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) formatted on a change\n",
    ),
    # Step: the stage's step without a new closure (and safe()'s table.pack) every frame
    (
        "\tfunction self.Step(_self: any, dt: number)\n"
        "\t\tif destroyed then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tlocal d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)\n"
        "\t\tm:Step(d)\n"
        "\t\tsafe(function()\n"
        "\t\t\tstage:Step(d)\n"
        "\t\tend)\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) Step's stage step, made once (a new closure every frame before)\n"
        "\tlocal stageDt = 0\n"
        "\tlocal function stepStage()\n"
        "\t\tstage:Step(stageDt)\n"
        "\tend\n"
        "\n"
        "\tfunction self.Step(_self: any, dt: number)\n"
        "\t\tif destroyed then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tlocal d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)\n"
        "\t\tm:Step(d)\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the same pcall and warning as safe(), without its closure and pack\n"
        "\t\tstageDt = d\n"
        "\t\tlocal stepped, problem = pcall(stepStage)\n"
        "\t\tif not stepped then\n"
        "\t\t\twarn(\"[WeaponsScreenFinal] \" .. tostring(problem))\n"
        "\t\tend\n",
    ),
]

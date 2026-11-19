# client_ui_lobby#38, round 4 perf pass (2026-11-13), LobbyController.Screens.ShopPage (the LIVE Shop page binder): less
# work per Step while the page sits idle / animates; every look, timing and behaviour as before (see the round-4 report).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage"
HUNKS = [
    # 1. an IsA cache (an instance's class never changes); gui / textOf use it
    (
        "local function gui(node: any): GuiObject?\n"
        "\treturn if typeof(node) == \"Instance\" and node:IsA(\"GuiObject\") then node else nil\n"
        "end\n"
        "local function textOf(node: any): TextLabel?\n"
        "\treturn if typeof(node) == \"Instance\" and (node:IsA(\"TextLabel\") or node:IsA(\"TextButton\")) then node else nil\n"
        "end\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) an instance's class never changes: each IsA answer is asked of\n"
        "-- the engine once per instance (Step checks the same parts every frame); anything not an Instance is asked as before\n"
        "local classOf: { [Instance]: { [string]: boolean } } = setmetatable({}, { __mode = \"k\" }) :: any\n"
        "local function isA(object: any, className: string): boolean\n"
        "\tif typeof(object) ~= \"Instance\" then\n"
        "\t\treturn object:IsA(className)\n"
        "\tend\n"
        "\tlocal known = classOf[object]\n"
        "\tif known == nil then\n"
        "\t\tknown = {}\n"
        "\t\tclassOf[object] = known\n"
        "\tend\n"
        "\tlocal answer = known[className]\n"
        "\tif answer == nil then\n"
        "\t\tanswer = object:IsA(className)\n"
        "\t\tknown[className] = answer\n"
        "\tend\n"
        "\treturn answer\n"
        "end\n"
        "local function gui(node: any): GuiObject?\n"
        "\treturn if typeof(node) == \"Instance\" and isA(node, \"GuiObject\") then node else nil\n"
        "end\n"
        "local function textOf(node: any): TextLabel?\n"
        "\treturn if typeof(node) == \"Instance\" and (isA(node, \"TextLabel\") or isA(node, \"TextButton\")) then node else nil\n"
        "end\n",
    ),
    # 2. pressAmount's inner closure at module scope (it was made on every call for every button pressed once)
    (
        "local function pressAmount(p: Press, t: number, down: any, up: any): number\n"
        "\tif p.DownAt < -1e8 then\n"
        "\t\treturn 0\n"
        "\tend\n"
        "\tlocal function downAt(time: number): number\n"
        "\t\treturn ShopMotion.ease(down, (time - p.DownAt) / down.Time)\n"
        "\tend\n"
        "\tif p.UpAt < p.DownAt or t < p.UpAt then\n"
        "\t\treturn downAt(t)\n"
        "\tend\n"
        "\tlocal u = (t - p.UpAt) / up.Time\n"
        "\tif u >= 1 then\n"
        "\t\treturn 0\n"
        "\tend\n"
        "\treturn downAt(p.UpAt) * (1 - ShopMotion.ease(up, u)) -- Back Out: a little past rest on the way back\n"
        "end\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the press's eased depth at `time`, at module scope (pressAmount\n"
        "-- made it as a closure on every call: every frame for every button pressed once)\n"
        "local function pressDown(p: Press, down: any, time: number): number\n"
        "\treturn ShopMotion.ease(down, (time - p.DownAt) / down.Time)\n"
        "end\n"
        "local function pressAmount(p: Press, t: number, down: any, up: any): number\n"
        "\tif p.DownAt < -1e8 then\n"
        "\t\treturn 0\n"
        "\tend\n"
        "\tif p.UpAt < p.DownAt or t < p.UpAt then\n"
        "\t\treturn pressDown(p, down, t)\n"
        "\tend\n"
        "\tlocal u = (t - p.UpAt) / up.Time\n"
        "\tif u >= 1 then\n"
        "\t\treturn 0\n"
        "\tend\n"
        "\treturn pressDown(p, down, p.UpAt) * (1 - ShopMotion.ease(up, u)) -- Back Out: a little past rest on the way back\n"
        "end\n",
    ),
    # 3. a mover can be marked as one only this binder moves (the commit then compares with its own last write)
    (
        "\tLastRot: number,\n"
        "\tWrote: boolean,\n"
        "}\n",
        "\tLastRot: number,\n"
        "\tWrote: boolean,\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) a part only this binder moves (a card, its Face, Tag, CountSplat:\n"
        "\t-- _makeCard): _commit compares with its last write (LastP / LastSize) instead of reading the part back every frame\n"
        "\tOwn: boolean,\n"
        "\tLastP: UDim2?,\n"
        "\tLastSize: UDim2?,\n"
        "}\n",
    ),
    # 4. setVisible: the class from the cache (called every frame for Pop and the ring's glyphs)
    (
        "local function setVisible(object: Instance?, on: boolean)\n"
        "\tif object ~= nil and object:IsA(\"GuiObject\") and object.Visible ~= on then\n"
        "\t\tobject.Visible = on\n"
        "\tend\n"
        "end\n",
        "local function setVisible(object: Instance?, on: boolean)\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the class from isA's cache (Step checks the same parts every frame)\n"
        "\tlocal g: any = object\n"
        "\tif g ~= nil and isA(g, \"GuiObject\") and g.Visible ~= on then\n"
        "\t\tg.Visible = on\n"
        "\tend\n"
        "end\n",
    ),
    (
        "\t\tLastRot = if restRot ~= nil then restRot else object.Rotation,\n"
        "\t\tWrote = false,\n"
        "\t}\n",
        "\t\tLastRot = if restRot ~= nil then restRot else object.Rotation,\n"
        "\t\tWrote = false,\n"
        "\t\tOwn = false, -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _makeCard marks a card's own parts\n"
        "\t\tLastP = nil,\n"
        "\t\tLastSize = nil,\n"
        "\t}\n",
    ),
    (
        "\tc.TagMover = self:_mover(c.Tag)\n"
        "\tc.CountMover = self:_mover(c.Count)\n",
        "\tc.TagMover = self:_mover(c.Tag)\n"
        "\tc.CountMover = self:_mover(c.Count)\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the card itself, its Face, Tag and CountSplat: only this binder\n"
        "\t-- writes their Position / Size (ShopLayout lays out a card's Name, Sub, Item, BuyBtn, GiftBtn and their insides, never\n"
        "\t-- these; ShopInk, UiFx and UiScale write only their own parts / TextLabels), so _commit keeps its last write instead\n"
        "\tfor _, name in { \"Mover\", \"FaceMover\", \"TagMover\", \"CountMover\" } do\n"
        "\t\tlocal m: Mover? = c[name]\n"
        "\t\tif m ~= nil then\n"
        "\t\t\tm.Own = true\n"
        "\t\t\tm.LastP, m.LastSize = m.Part.Position, m.Part.Size\n"
        "\t\tend\n"
        "\tend\n",
    ),
    # 5. the rolls' list, made once at bind (it was made twice per frame)
    (
        "\tself._rollEnds = roll(p.TimerLabel)\n"
        "\tself._rollRefresh = roll(self._sections.Deals.Refresh)\n",
        "\tself._rollEnds = roll(p.TimerLabel)\n"
        "\tself._rollRefresh = roll(self._sections.Deals.Refresh)\n"
        "\tself._rolls = { self._rollEnds, self._rollRefresh } -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once\n",
    ),
    # 6. the price looks' memo is forgotten wherever a look is made dirty (_priceCurrency, _dirtyLooks)
    (
        "\tif rec.GemLook ~= nil then\n"
        "\t\trec.GemLook.Last = -1\n"
        "\tend\n"
        "end\n",
        "\tif rec.GemLook ~= nil then\n"
        "\t\trec.GemLook.Last = -1\n"
        "\tend\n"
        "\trec.LookIn = nil -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _render writes this price's looks again\n"
        "end\n",
    ),
    (
        "\t\tdirty(rec.StateLook)\n"
        "\t\tdirty(rec.GemLook)\n"
        "\tend\n",
        "\t\tdirty(rec.StateLook)\n"
        "\t\tdirty(rec.GemLook)\n"
        "\t\trec.LookIn = nil -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _render's look memo too\n"
        "\tend\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the gift picker rows' Hot lights are written again too\n"
        "\tlocal pop = self._pop\n"
        "\tif pop ~= nil then\n"
        "\t\tfor _, row in pop.Rows do\n"
        "\t\t\trow.LastH = nil\n"
        "\t\tend\n"
        "\tend\n",
    ),
    # 7. _offset: the parent's class from the cache (every moving part, every frame)
    (
        "\tlocal parent = m.Part.Parent\n"
        "\tlocal w, h = 0, 0\n"
        "\tif parent ~= nil and parent:IsA(\"ScrollingFrame\") then\n"
        "\t\tlocal canvas = parent.AbsoluteCanvasSize\n"
        "\t\tw, h = canvas.X, canvas.Y\n"
        "\telseif parent ~= nil and parent:IsA(\"GuiObject\") then\n",
        "\tlocal parent: any = m.Part.Parent\n"
        "\tlocal w, h = 0, 0\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the parent's class from isA's cache (each moving part, each frame)\n"
        "\tif parent ~= nil and isA(parent, \"ScrollingFrame\") then\n"
        "\t\tlocal canvas = parent.AbsoluteCanvasSize\n"
        "\t\tw, h = canvas.X, canvas.Y\n"
        "\telseif parent ~= nil and isA(parent, \"GuiObject\") then\n",
    ),
    # 8. _commit: a card's own parts compare with the last write (no two read-backs per moving part per frame)
    (
        "\tif part.Position ~= position then\n"
        "\t\tpart.Position = position\n"
        "\tend\n"
        "\tif part.Size ~= size then\n"
        "\t\tpart.Size = size\n"
        "\tend\n"
        "\tm.Wrote = moving\n",
        "\tif m.Own then\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) a part only this binder writes (_makeCard): it holds the\n"
        "\t\t-- last write, so that is compared instead of reading Position / Size back every frame\n"
        "\t\tif m.LastP ~= position then\n"
        "\t\t\tpart.Position = position\n"
        "\t\t\tm.LastP = position\n"
        "\t\tend\n"
        "\t\tif m.LastSize ~= size then\n"
        "\t\t\tpart.Size = size\n"
        "\t\t\tm.LastSize = size\n"
        "\t\tend\n"
        "\telse\n"
        "\t\tif part.Position ~= position then\n"
        "\t\t\tpart.Position = position\n"
        "\t\tend\n"
        "\t\tif part.Size ~= size then\n"
        "\t\t\tpart.Size = size\n"
        "\t\tend\n"
        "\tend\n"
        "\tm.Wrote = moving\n",
    ),
    # 9. the counters' text: no new string for the number shown already (_render calls this every frame)
    (
        "function Binder._writeCount(self: any, cn: any, value: number)\n"
        "\tlocal text = groups(value)\n",
        "function Binder._writeCount(self: any, cn: any, value: number)\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _render calls this every frame: the number formatted last time\n"
        "\t-- shows already (only this sets cn.Shown after the bind), so the same number makes no new string\n"
        "\tif value == cn.ShownValue then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal text = groups(value)\n"
        "\tcn.ShownValue = value\n",
    ),
    # 10. _render's helpers at module scope (the audit's fix: no closures per frame), cardIn keeping its last values for an
    # unchanged e (the lower sections waiting for M14 call it with e = -1 every frame), the ring's lists made once
    (
        "-- `since`: the clock the state changes seen now were made at (from Step: the last Step's clock), so a hover, pad focus\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _render's helpers at module scope: no closures made per frame\n"
        "-- (they read only their arguments, T and the module's own helpers); the lists _renderRing walks, made once\n"
        "local function alpha(node: FadeNode?, value: number)\n"
        "\tif node ~= nil then\n"
        "\t\tnode.Alpha *= value\n"
        "\tend\n"
        "end\n"
        "local function move(m: Mover?, dx: number, dy: number)\n"
        "\tif m ~= nil then\n"
        "\t\tm.Dx += dx\n"
        "\t\tm.Dy += dy\n"
        "\tend\n"
        "end\n"
        "local function scale(m: Mover?, s: number)\n"
        "\tif m ~= nil then\n"
        "\t\tm.S *= s\n"
        "\tend\n"
        "end\n"
        "-- a card's entrance `e` s after its section's start: fade + rise 35 ms apart, the face settles, its parts pop in. Its\n"
        "-- values (pure functions of e, base and the card's index) are kept on the card: a call with the same e and base (a\n"
        "-- lower section waiting for M14 passes e = -1 every frame) applies them again without evaluating the eleven curves\n"
        "local function cardIn(c: any, e: number, base: number)\n"
        "\tlocal v = c.InValues\n"
        "\tif v == nil or v.E ~= e or v.Base ~= base or v.Index ~= c.Index then\n"
        "\t\tlocal O = T.Open\n"
        "\t\tlocal index = c.Index\n"
        "\t\tlocal cardStart = base + O.CardFade.Stagger * (index - 1)\n"
        "\t\tv = v or {}\n"
        "\t\tv.E, v.Base, v.Index = e, base, index\n"
        "\t\tv.Fade = at(O.CardFade, e, index, base)\n"
        "\t\tv.Rise = O.CardRise.From * (1 - at(O.CardRise, e, index, base))\n"
        "\t\tv.Settle = O.FaceSettle.From * (1 - at(O.FaceSettle, e, 1, cardStart))\n"
        "\t\tv.ItemFade = at(O.ItemFade, e, 1, cardStart)\n"
        "\t\tv.ItemScale = lerp(O.ItemScale.From, 1, at(O.ItemScale, e, 1, cardStart))\n"
        "\t\tv.TagFade = at(O.CardTagFade, e, 1, cardStart)\n"
        "\t\tv.TagScale = lerp(O.CardTagScale.From, 1, at(O.CardTagScale, e, 1, cardStart))\n"
        "\t\tv.CountFade = at(O.CountFade, e, 1, cardStart)\n"
        "\t\tv.CountScale = lerp(O.CountScale.From, 1, at(O.CountScale, e, 1, cardStart))\n"
        "\t\tv.PriceScale = lerp(O.CardPriceScale.From, 1, at(O.CardPriceScale, e, 1, cardStart))\n"
        "\t\tv.GiftScale = lerp(O.CardGiftScale.From, 1, at(O.CardGiftScale, e, 1, cardStart))\n"
        "\t\tc.InValues = v\n"
        "\tend\n"
        "\talpha(c.Node, v.Fade)\n"
        "\tmove(c.Mover, 0, v.Rise)\n"
        "\tmove(c.FaceMover, v.Settle, v.Settle)\n"
        "\talpha(c.ItemNode, v.ItemFade)\n"
        "\tscale(c.ItemMover, v.ItemScale)\n"
        "\talpha(c.TagNode, v.TagFade)\n"
        "\tscale(c.TagMover, v.TagScale)\n"
        "\talpha(c.CountNode, v.CountFade)\n"
        "\tscale(c.CountMover, v.CountScale)\n"
        "\tscale(c.Price.Mover, v.PriceScale)\n"
        "\tif c.Gift ~= nil then\n"
        "\t\tscale(c.Gift.Mover, v.GiftScale)\n"
        "\tend\n"
        "end\n"
        "local GLYPH_LETTERS = table.freeze({ \"A\", \"X\", \"Y\" })\n"
        "local CENTRE = Vector2.new(0.5, 0.5)\n"
        "\n"
        "-- `since`: the clock the state changes seen now were made at (from Step: the last Step's clock), so a hover, pad focus\n",
    ),
    (
        "\tlocal function alpha(node: FadeNode?, value: number)\n"
        "\t\tif node ~= nil then\n"
        "\t\t\tnode.Alpha *= value\n"
        "\t\tend\n"
        "\tend\n"
        "\tlocal function move(m: Mover?, dx: number, dy: number)\n"
        "\t\tif m ~= nil then\n"
        "\t\t\tm.Dx += dx\n"
        "\t\t\tm.Dy += dy\n"
        "\t\tend\n"
        "\tend\n"
        "\tlocal function scale(m: Mover?, s: number)\n"
        "\t\tif m ~= nil then\n"
        "\t\t\tm.S *= s\n"
        "\t\tend\n"
        "\tend\n"
        "\tlocal O = T.Open\n"
        "\t-- a card's entrance `e` s after its section's start: fade + rise 35 ms apart, the face settles, its parts pop in\n"
        "\tlocal function cardIn(c: any, e: number, base: number)\n"
        "\t\tlocal index = c.Index\n"
        "\t\tlocal cardStart = base + O.CardFade.Stagger * (index - 1)\n"
        "\t\talpha(c.Node, at(O.CardFade, e, index, base))\n"
        "\t\tmove(c.Mover, 0, O.CardRise.From * (1 - at(O.CardRise, e, index, base)))\n"
        "\t\tlocal settle = O.FaceSettle.From * (1 - at(O.FaceSettle, e, 1, cardStart))\n"
        "\t\tmove(c.FaceMover, settle, settle)\n"
        "\t\talpha(c.ItemNode, at(O.ItemFade, e, 1, cardStart))\n"
        "\t\tscale(c.ItemMover, lerp(O.ItemScale.From, 1, at(O.ItemScale, e, 1, cardStart)))\n"
        "\t\talpha(c.TagNode, at(O.CardTagFade, e, 1, cardStart))\n"
        "\t\tscale(c.TagMover, lerp(O.CardTagScale.From, 1, at(O.CardTagScale, e, 1, cardStart)))\n"
        "\t\talpha(c.CountNode, at(O.CountFade, e, 1, cardStart))\n"
        "\t\tscale(c.CountMover, lerp(O.CountScale.From, 1, at(O.CountScale, e, 1, cardStart)))\n"
        "\t\tscale(c.Price.Mover, lerp(O.CardPriceScale.From, 1, at(O.CardPriceScale, e, 1, cardStart)))\n"
        "\t\tif c.Gift ~= nil then\n"
        "\t\t\tscale(c.Gift.Mover, lerp(O.CardGiftScale.From, 1, at(O.CardGiftScale, e, 1, cardStart)))\n"
        "\t\tend\n"
        "\tend\n",
        "\tlocal O = T.Open -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) alpha / move / scale / cardIn: module scope, above\n",
    ),
    (
        "\t-- the timers' rolls (M6)\n"
        "\tfor _, r in { self._rollEnds, self._rollRefresh } do\n",
        "\t-- the timers' rolls (M6)\n"
        "\tfor _, r in self._rolls do -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once at bind\n",
    ),
    # 11. the gift picker's rows: their two transparencies written when they change (the audit's "unguarded" writes)
    (
        "\t\t\t\trow.Hot.BackgroundTransparency = 1 - 0.16 * h\n"
        "\t\t\t\trow.Stroke.Transparency = 1 - 0.7 * h\n",
        "\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) written when it changes, as setLook does for the binder's\n"
        "\t\t\t\t-- other looks: a row's Hot light and its stroke are made in _fillPicker (skipped by the fader); only a screen\n"
        "\t\t\t\t-- transition also writes them, and _dirtyLooks has them written again after one\n"
        "\t\t\t\tif row.LastH ~= h then\n"
        "\t\t\t\t\trow.Hot.BackgroundTransparency = 1 - 0.16 * h\n"
        "\t\t\t\t\trow.Stroke.Transparency = 1 - 0.7 * h\n"
        "\t\t\t\t\trow.LastH = h\n"
        "\t\t\t\tend\n",
    ),
    # 12. the price looks: six setLook calls skipped when their inputs are those of the last pass (each would do nothing)
    (
        "\t\tlocal selFace = clamp01(animGet(rec.SelFace, t))\n"
        "\t\tlocal labelA = eff * (1 - dark) * lerp(1, T.Buy.Dim.To, wait)\n"
        "\t\tsetLook(rec.Face, eff * (1 - dark))\n"
        "\t\tsetLook(rec.SelectedFace, eff * (if textures then selFace else 0) * (1 - dark))\n"
        "\t\tsetLook(rec.OwnedFace, eff * dark)\n"
        "\t\tsetLook(rec.LabelLook, labelA)\n"
        "\t\tsetLook(rec.GemLook, if rec.Currency == \"Gems\" then labelA else 0)\n"
        "\t\tsetLook(rec.StateLook, eff * dark)\n"
        "\tend\n"
        "\tfor _, r in { self._rollEnds, self._rollRefresh } do\n"
        "\t\tif r ~= nil and r.A.Visible then\n",
        "\t\tlocal selFace = clamp01(animGet(rec.SelFace, t))\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the same inputs as this price's last pass and no look made\n"
        "\t\t-- dirty since (_dirtyLooks and _priceCurrency forget LookIn): each setLook below would leave its look as it is\n"
        "\t\tlocal was = rec.LookIn\n"
        "\t\tif was ~= nil and was.Eff == eff and was.Dark == dark and was.Wait == wait and was.SelFace == selFace and was.Textures == textures and was.Currency == rec.Currency then\n"
        "\t\t\tcontinue\n"
        "\t\tend\n"
        "\t\tlocal labelA = eff * (1 - dark) * lerp(1, T.Buy.Dim.To, wait)\n"
        "\t\tsetLook(rec.Face, eff * (1 - dark))\n"
        "\t\tsetLook(rec.SelectedFace, eff * (if textures then selFace else 0) * (1 - dark))\n"
        "\t\tsetLook(rec.OwnedFace, eff * dark)\n"
        "\t\tsetLook(rec.LabelLook, labelA)\n"
        "\t\tsetLook(rec.GemLook, if rec.Currency == \"Gems\" then labelA else 0)\n"
        "\t\tsetLook(rec.StateLook, eff * dark)\n"
        "\t\tif was == nil then\n"
        "\t\t\twas = {}\n"
        "\t\t\trec.LookIn = was\n"
        "\t\tend\n"
        "\t\twas.Eff, was.Dark, was.Wait, was.SelFace, was.Textures, was.Currency = eff, dark, wait, selFace, textures, rec.Currency\n"
        "\tend\n"
        "\tfor _, r in self._rolls do -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once at bind\n"
        "\t\tif r ~= nil and r.A.Visible then\n",
    ),
    # 13. the ring's glyphs: one `want` table refilled, the letters and the anchor made once (both were made every frame)
    (
        "\t\tlocal want = {\n"
        "\t\t\tA = true,\n"
        "\t\t\tX = g ~= nil and g.Shown,\n"
        "\t\t\tY = onPrice and (key == \"Featured\" or (c ~= nil and c.Kind == \"Deal\")),\n"
        "\t\t}\n"
        "\t\tlocal px = self._pxNow or 1\n"
        "\t\tlocal n = 0\n"
        "\t\tfor _, letter in { \"A\", \"X\", \"Y\" } do\n",
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) one `want` table refilled each frame; the letters made once\n"
        "\t\tlocal want = self._ringWant\n"
        "\t\tif want == nil then\n"
        "\t\t\twant = {}\n"
        "\t\t\tself._ringWant = want\n"
        "\t\tend\n"
        "\t\twant.A = true\n"
        "\t\twant.X = g ~= nil and g.Shown\n"
        "\t\twant.Y = onPrice and (key == \"Featured\" or (c ~= nil and c.Kind == \"Deal\"))\n"
        "\t\tlocal px = self._pxNow or 1\n"
        "\t\tlocal n = 0\n"
        "\t\tfor _, letter in GLYPH_LETTERS do\n",
    ),
    (
        "\t\tlocal k = 0\n"
        "\t\tfor _, letter in { \"A\", \"X\", \"Y\" } do\n",
        "\t\tlocal k = 0\n"
        "\t\tfor _, letter in GLYPH_LETTERS do -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once\n",
    ),
    (
        "\t\t\t\t\tif glyph.AnchorPoint ~= Vector2.new(0.5, 0.5) then\n"
        "\t\t\t\t\t\tglyph.AnchorPoint = Vector2.new(0.5, 0.5)\n",
        "\t\t\t\t\tif glyph.AnchorPoint ~= CENTRE then -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once\n"
        "\t\t\t\t\t\tglyph.AnchorPoint = CENTRE\n",
    ),
]

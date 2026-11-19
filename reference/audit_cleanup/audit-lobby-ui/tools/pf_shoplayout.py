# client_ui_lobby#38, round 4 perf pass (2026-11-13), LobbyController.Screens.ShopPage.ShopLayout: InView / Box (the binder
# asks InView every frame for each lower section still waiting for M14) read each part's parent once and its class once.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopLayout"
HUNKS = [
    # 1. an IsA("GuiObject") cache (an instance's class never changes)
    (
        "-- a part that draws something: text, a picture or a fill\n"
        "local function draws(g: Instance): boolean\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) an instance's class never changes: Box / InView ask the engine\n"
        "-- IsA(\"GuiObject\") once per part (the binder calls InView every frame while GEM / COIN PACKS wait for M14)\n"
        "local guiClass: { [Instance]: boolean } = setmetatable({}, { __mode = \"k\" }) :: any\n"
        "local function isGuiObject(object: Instance): boolean\n"
        "\tlocal known = guiClass[object]\n"
        "\tif known == nil then\n"
        "\t\tknown = object:IsA(\"GuiObject\")\n"
        "\t\tguiClass[object] = known\n"
        "\tend\n"
        "\treturn known\n"
        "end\n"
        "\n"
        "-- a part that draws something: text, a picture or a fill\n"
        "local function draws(g: Instance): boolean\n",
    ),
    # 2. InView: the class from the cache
    (
        "function ShopLayout.InView(self: any, gui: Instance, margin: number?): boolean\n"
        "\tif typeof(gui) ~= \"Instance\" or not gui:IsA(\"GuiObject\") then\n",
        "function ShopLayout.InView(self: any, gui: Instance, margin: number?): boolean\n"
        "\tif typeof(gui) ~= \"Instance\" or not isGuiObject(gui) then -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) cached\n",
    ),
    # 3. Box: each chain part's parent kept from the walk (it was read once in the walk and twice more in the loop) and the
    # class from the cache; the same chain, the same comparisons, the same box
    (
        "function ShopLayout.Box(self: any, part: Instance): Box?\n"
        "\tlocal chain: { GuiObject } = {}\n"
        "\tlocal node: Instance? = part\n"
        "\twhile node ~= nil and node ~= self.Board do\n"
        "\t\tif node:IsA(\"GuiObject\") then\n"
        "\t\t\ttable.insert(chain, 1, node :: GuiObject)\n"
        "\t\tend\n"
        "\t\tnode = node.Parent\n"
        "\tend\n"
        "\tif node ~= self.Board then\n"
        "\t\treturn nil\n"
        "\tend\n"
        "\tlocal touch = self._mode == \"Phone\" or self._mode == \"Tablet\"\n"
        "\tlocal cur = box(0, 0, if touch then self._W else DW, if touch then self._H else DH)\n"
        "\tfor _, n in chain do\n"
        "\t\tlocal parent = cur\n"
        "\t\tif n.Parent == self._row then\n"
        "\t\t\tparent = box(0, self._strip.y, self._CW, self._strip.h) -- the row's canvas, unscrolled\n"
        "\t\telseif n.Parent == self.Page then\n",
        "function ShopLayout.Box(self: any, part: Instance): Box?\n"
        "\tlocal chain: { GuiObject } = {}\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) each chain part's parent as the walk read it (one read, not\n"
        "\t-- three) and its class from the cache: the binder's InView asks for a box every frame\n"
        "\tlocal ups: { Instance? } = {}\n"
        "\tlocal node: Instance? = part\n"
        "\twhile node ~= nil and node ~= self.Board do\n"
        "\t\tlocal up = node.Parent\n"
        "\t\tif isGuiObject(node) then\n"
        "\t\t\ttable.insert(chain, 1, node :: GuiObject)\n"
        "\t\t\ttable.insert(ups, 1, up)\n"
        "\t\tend\n"
        "\t\tnode = up\n"
        "\tend\n"
        "\tif node ~= self.Board then\n"
        "\t\treturn nil\n"
        "\tend\n"
        "\tlocal touch = self._mode == \"Phone\" or self._mode == \"Tablet\"\n"
        "\tlocal cur = box(0, 0, if touch then self._W else DW, if touch then self._H else DH)\n"
        "\tfor i, n in chain do\n"
        "\t\tlocal parent = cur\n"
        "\t\tlocal up = ups[i]\n"
        "\t\tif up == self._row then\n"
        "\t\t\tparent = box(0, self._strip.y, self._CW, self._strip.h) -- the row's canvas, unscrolled\n"
        "\t\telseif up == self.Page then\n",
    ),
]

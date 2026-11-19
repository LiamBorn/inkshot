local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopLayout"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 40560562 or #src ~= 85699 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "-- a part that draws something: text, a picture or a fill\nlocal function draws(g: Instance): boolean\n", "-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) an instance's class never changes: Box / InView ask the engine\n-- IsA(\"GuiObject\") once per part (the binder calls InView every frame while GEM / COIN PACKS wait for M14)\nlocal guiClass: { [Instance]: boolean } = setmetatable({}, { __mode = \"k\" }) :: any\nlocal function isGuiObject(object: Instance): boolean\n\tlocal known = guiClass[object]\n\tif known == nil then\n\t\tknown = object:IsA(\"GuiObject\")\n\t\tguiClass[object] = known\n\tend\n\treturn known\nend\n\n-- a part that draws something: text, a picture or a fill\nlocal function draws(g: Instance): boolean\n" })
table.insert(H, { "function ShopLayout.InView(self: any, gui: Instance, margin: number?): boolean\n\tif typeof(gui) ~= \"Instance\" or not gui:IsA(\"GuiObject\") then\n", "function ShopLayout.InView(self: any, gui: Instance, margin: number?): boolean\n\tif typeof(gui) ~= \"Instance\" or not isGuiObject(gui) then -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) cached\n" })
table.insert(H, { "function ShopLayout.Box(self: any, part: Instance): Box?\n\tlocal chain: { GuiObject } = {}\n\tlocal node: Instance? = part\n\twhile node ~= nil and node ~= self.Board do\n\t\tif node:IsA(\"GuiObject\") then\n\t\t\ttable.insert(chain, 1, node :: GuiObject)\n\t\tend\n\t\tnode = node.Parent\n\tend\n\tif node ~= self.Board then\n\t\treturn nil\n\tend\n\tlocal touch = self._mode == \"Phone\" or self._mode == \"Tablet\"\n\tlocal cur = box(0, 0, if touch then self._W else DW, if touch then self._H else DH)\n\tfor _, n in chain do\n\t\tlocal parent = cur\n\t\tif n.Parent == self._row then\n\t\t\tparent = box(0, self._strip.y, self._CW, self._strip.h) -- the row's canvas, unscrolled\n\t\telseif n.Parent == self.Page then\n", "function ShopLayout.Box(self: any, part: Instance): Box?\n\tlocal chain: { GuiObject } = {}\n\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) each chain part's parent as the walk read it (one read, not\n\t-- three) and its class from the cache: the binder's InView asks for a box every frame\n\tlocal ups: { Instance? } = {}\n\tlocal node: Instance? = part\n\twhile node ~= nil and node ~= self.Board do\n\t\tlocal up = node.Parent\n\t\tif isGuiObject(node) then\n\t\t\ttable.insert(chain, 1, node :: GuiObject)\n\t\t\ttable.insert(ups, 1, up)\n\t\tend\n\t\tnode = up\n\tend\n\tif node ~= self.Board then\n\t\treturn nil\n\tend\n\tlocal touch = self._mode == \"Phone\" or self._mode == \"Tablet\"\n\tlocal cur = box(0, 0, if touch then self._W else DW, if touch then self._H else DH)\n\tfor i, n in chain do\n\t\tlocal parent = cur\n\t\tlocal up = ups[i]\n\t\tif up == self._row then\n\t\t\tparent = box(0, self._strip.y, self._CW, self._strip.h) -- the row's canvas, unscrolled\n\t\telseif up == self.Page then\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4190459389 or #src ~= 86546 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 40560562 -> 4190459389 live=%d bytes=%d", PATH, sum(now), #now)

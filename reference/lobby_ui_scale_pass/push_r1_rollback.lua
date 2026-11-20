local SES = game:GetService("ScriptEditorService")
local DRY = false
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		if part ~= "game" then
			node = node:FindFirstChild(part)
			assert(node ~= nil, "missing " .. path)
		end
	end
	return node
end
local report = {}
local jobs = {}
table.insert(jobs, { name = "Tasks", path = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Tasks", beforeLen = 114434, beforeSum = 1682551964, afterLen = 113280, afterSum = 466533980, edits = {
	{ "-- (2026-11-20, lobby UI scale pass) Roblox's own top-bar buttons in this gui's px: (their right edge, the band's height),\n-- or nil. They take the band above GuiService.TopbarInset.Max.Y left of TopbarInset.Min.X (208 x 58 measured on PC).\n-- The gui attribute TopbarBand (a Vector2, same meaning) stands in for them in specs / previews (Edit has no top bar).\nfunction Binder._topBand(self: any): Vector2?\n\tlocal o = self.Gui:GetAttribute(\"TopbarBand\")\n\tif typeof(o) == \"Vector2\" then\n\t\treturn if o.Y > 0 then o else nil\n\tend\n\tlocal ok, inset = pcall(function(): Rect\n\t\treturn GuiService.TopbarInset\n\tend)\n\tif not ok or inset.Max.Y <= 0 then\n\t\treturn nil\n\tend\n\treturn Vector2.new(inset.Min.X - self.Gui.AbsolutePosition.X, inset.Max.Y)\nend\n\nfunction Binder._screenSize(self: any): Vector2\n", "function Binder._screenSize(self: any): Vector2\n" },
	{ "\tlocal place = Layout.place(device, size.X, size.Y, self:_topBand()) -- (2026-11-20, scale pass T2)\n", "\tlocal place = Layout.place(device, size.X, size.Y)\n" },
	{ "\tself.Gui = gui\n\t-- (2026-11-20, lobby UI scale pass T1) the bound copy lays out inside a phone's safe area (notch, home bar) like\n\t-- every other lobby screen; the template keeps ScreenInsets None (switch: this module's SafeInsets attribute)\n\tif script:GetAttribute(\"SafeInsets\") == true and gui:IsA(\"ScreenGui\") then\n\t\tgui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets\n\tend\n\tself.Root = root\n", "\tself.Gui = gui\n\tself.Root = root\n" }
} })
table.insert(jobs, { name = "TasksLayout", path = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Tasks.TasksLayout", beforeLen = 20919, beforeSum = 3548682708, afterLen = 20325, afterSum = 271592111, edits = {
	{ "\t\t\tListBottom = (ch - 10 - top) / 0.6 + ly,\n", "\t\t\tListBottom = (ch - 10 - 8) / 0.6 + ly,\n" },
	{ "\t\t\tList = at(0.6, lx, ly, 44, top),\n", "\t\t\tList = at(0.6, lx, ly, 44, 8),\n" },
	{ "\t\tlocal lx, ly = MX(139), MY(302)\n\t\t-- (2026-11-20, lobby UI scale pass T2) the list's TASKS banner sat under Roblox's top-bar buttons: when they\n\t\t-- cover its left end it starts TopBarGap px below their band (the list still ends 10 px above the bottom)\n\t\tlocal top = 8\n\t\tif band ~= nil and band.Y > 0 and band.X > 44 * fit then\n\t\t\ttop = math.max(top, (band.Y + TasksLayout.TopBarGap) / fit)\n\t\tend\n", "\t\tlocal lx, ly = MX(139), MY(302)\n" },
	{ "-- band (optional) = Roblox's top-bar buttons in screen px (right edge, band height): Binder._topBand\nfunction TasksLayout.place(device: string, w: number, h: number, band: Vector2?): Place\n", "function TasksLayout.place(device: string, w: number, h: number): Place\n" },
	{ "TasksLayout.PhoneHeight = 500 -- a touch screen shorter than this is a phone (MissionsLayout's rule)\nTasksLayout.TopBarGap = 4 -- (2026-11-20, scale pass T2) px kept under Roblox's top-bar buttons on a phone\n", "TasksLayout.PhoneHeight = 500 -- a touch screen shorter than this is a phone (MissionsLayout's rule)\n" }
} })
table.insert(jobs, { name = "SettingsTabs.Layout", path = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsTabs.Layout", beforeLen = 27837, beforeSum = 299115327, afterLen = 25685, afterSum = 2025011891, edits = {
	{ "\t\tif self._status ~= nil then\n\t\t\tself._status.Visible = not L.Touch\n\t\t\t-- (2026-11-20, lobby UI scale pass S5) wider than 16:9 the status line keeps the SCREEN's top-right corner (where\n\t\t\t-- the lobby's own sits) instead of the 16:9 board's: it floated ~20 % in from the edge at 3440 x 1440\n\t\t\tlocal home = self._statusHome\n\t\t\tif home == nil then\n\t\t\t\thome = self._status.Position\n\t\t\t\tself._statusHome = home\n\t\t\tend\n\t\t\tlocal wide = if L.H > 0 then (L.W / L.H) / (16 / 9) else 1\n\t\t\tself._status.Position = if wide > 1.001 then home + UDim2.fromScale((wide - 1) / 2, 0) else home\n\t\tend\n", "\t\tif self._status ~= nil then\n\t\t\tself._status.Visible = not L.Touch\n\t\tend\n" },
	{ "\t-- (2026-11-20, lobby UI scale pass) Roblox's own top-bar buttons in this gui's px: (their right edge, the band's height),\n\t-- or nil. They take the band above GuiService.TopbarInset.Max.Y left of TopbarInset.Min.X (208 x 58 measured on PC).\n\t-- The gui attribute TopbarBand (a Vector2, same meaning) stands in for them in specs / previews (Edit has no top bar).\n\tfunction S._topBand(self: any): Vector2?\n\t\tlocal o = self.Gui:GetAttribute(\"TopbarBand\")\n\t\tif typeof(o) == \"Vector2\" then\n\t\t\treturn if o.Y > 0 then o else nil\n\t\tend\n\t\tlocal ok, inset = pcall(function(): Rect\n\t\t\treturn GuiService.TopbarInset\n\t\tend)\n\t\tif not ok or inset.Max.Y <= 0 then\n\t\t\treturn nil\n\t\tend\n\t\treturn Vector2.new(inset.Min.X - self._screen.AbsolutePosition.X, inset.Max.Y)\n\tend\n\n\tfunction S._computeLayout(self: any): any\n", "\tfunction S._computeLayout(self: any): any\n" },
	{ "\t\t\tlocal edge = S.PhoneEdge\n\t\t\t-- (2026-11-20, lobby UI scale pass S1 / S2) the window's top clears Roblox's top-bar buttons (they sat over\n\t\t\t-- the first tabs and took their taps) and the X's rim (it stands taller than the tab row); the panels still\n\t\t\t-- end PhoneEdge above the bottom\n\t\t\tlocal top = math.max(edge, (cb.h - tb.h) / 2 * L.Scale + 2)\n\t\t\tlocal band = self:_topBand()\n\t\t\tif band ~= nil and band.X > 0 then\n\t\t\t\ttop = math.max(top, band.Y + (S.TopBarGap or 4))\n\t\t\tend\n\t\t\tself._phoneTop = top\n\t\t\t-- (S4) centre what a phone shows (the tabs + X, the list and the info panel; touch has no KEYBINDS tab), not\n\t\t\t-- the whole 1149-px window: it sat ~78 design px left of centre\n\t\t\tlocal ia = A[self._info]\n\t\t\tlocal left = math.min(tb.x, la.x)\n\t\t\tlocal right = math.max(if ia ~= nil then ia.x + ia.w else la.x + la.w, tabsRight + 14 + cb.w)\n\t\t\tlocal cx = (S.Window.W / 2 - (left + right) / 2) * L.Scale\n\t\t\tself._window.Position = UDim2.new(0.5, cx, 0, top + S.Window.H * L.Scale / 2)\n\t\t\textra = (L.H - top - edge) / L.Scale - (la.y + dy + la.h)\n", "\t\t\tlocal edge = S.PhoneEdge\n\t\t\tself._window.Position = UDim2.new(0.5, 0, 0, edge + S.Window.H * L.Scale / 2)\n\t\t\textra = (L.H - 2 * edge) / L.Scale - (la.y + dy + la.h)\n" }
} })
table.insert(jobs, { name = "SettingsTabs", path = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsTabs", beforeLen = 35261, beforeSum = 3705491780, afterLen = 35004, afterSum = 3336825781, edits = {
	{ "-- (2026-11-20, lobby UI scale pass S4) the window's content on a phone: touch has no KEYBINDS tab, so the widest part\n-- is the info panel (its right edge 992.5; the X beside four tabs ends at ~918). Was 1123.4 (five tabs + the X), which\n-- drew phones ~12 % smaller than they fit (rows 41 pt on an iPhone SE)\nSettingsTabs.PhoneContentW = 993\n", "SettingsTabs.PhoneContentW = 1123.4 -- the window's content with the X beside the tabs\n" }
} })
table.insert(jobs, { name = "ShopNew", path = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopNew", beforeLen = 104497, beforeSum = 469040994, afterLen = 103276, afterSum = 1352152199, edits = {
	{ "-- (2026-11-20, lobby UI scale pass) Roblox's own top-bar buttons in this gui's px: (their right edge, the band's height),\n-- or nil. They take the band above GuiService.TopbarInset.Max.Y left of TopbarInset.Min.X (208 x 58 measured on PC).\n-- The gui attribute TopbarBand (a Vector2, same meaning) stands in for them in specs / previews (Edit has no top bar).\nfunction Binder._topBand(self: any): Vector2?\n\tlocal o = self.Gui:GetAttribute(\"TopbarBand\")\n\tif typeof(o) == \"Vector2\" then\n\t\treturn if o.Y > 0 then o else nil\n\tend\n\tlocal ok, inset = pcall(function(): Rect\n\t\treturn GuiService.TopbarInset\n\tend)\n\tif not ok or inset.Max.Y <= 0 then\n\t\treturn nil\n\tend\n\treturn Vector2.new(inset.Min.X - self.Gui.AbsolutePosition.X, inset.Max.Y)\nend\n\nfunction Binder._viewport(self: any): Vector2\n", "function Binder._viewport(self: any): Vector2\n" },
	{ "\t\t\t-- (2026-11-20, lobby UI scale pass) the title sat under Roblox's top-bar buttons: when they cover its left\n\t\t\t-- end it starts 4 px below their band, never lower than the first card allows\n\t\t\tlocal ty = L.Phone.Title[2]\n\t\t\tlocal band = self:_topBand()\n\t\t\tif band ~= nil and band.X > L.Phone.Title[1] * self._fit then\n\t\t\t\tlocal lowest = L.Phone.Top + 22 - 2 - L.Phone.Title[3] * 1.25 / 2 - L.Phone.Title[3] / 2\n\t\t\t\tty = math.clamp((band.Y + 4) / self._fit, ty, math.max(ty, lowest))\n\t\t\tend\n\t\t\ttitle.Position = UDim2.fromOffset(L.Phone.Title[1] + w / 2, ty + L.Phone.Title[3] / 2)\n", "\t\t\ttitle.Position = UDim2.fromOffset(L.Phone.Title[1] + w / 2, L.Phone.Title[2] + L.Phone.Title[3] / 2)\n" }
} })
-- every job is checked before anything is written (all or none)
local ready = {}
for _, j in jobs do
	local inst = find(j.path)
	local src = inst.Source
	if #src ~= j.beforeLen or sum(src) ~= j.beforeSum then
		if #src == j.afterLen and sum(src) == j.afterSum then
			table.insert(report, j.name .. ": already applied")
			continue
		end
		error(j.name .. ": live source changed (" .. #src .. " / " .. sum(src) .. ", expected " .. j.beforeLen .. " / " .. j.beforeSum .. ")", 0)
	end
	for _, e in j.edits do
		local a, b = string.find(src, e[1], 1, true)
		assert(a ~= nil, j.name .. ": anchor missing: " .. string.sub(e[1], 1, 60))
		assert(string.find(src, e[1], b + 1, true) == nil, j.name .. ": anchor twice: " .. string.sub(e[1], 1, 60))
		src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
	end
	assert(#src == j.afterLen and sum(src) == j.afterSum, j.name .. ": result " .. #src .. " / " .. sum(src) .. " expected " .. j.afterLen .. " / " .. j.afterSum)
	local fn, err = loadstring(src)
	assert(fn ~= nil, j.name .. ": compile: " .. tostring(err))
	table.insert(ready, { j = j, inst = inst, src = src })
end
for _, r in ready do
	if DRY then
		table.insert(report, r.j.name .. ": DRY ok -> " .. r.j.afterLen .. " / " .. r.j.afterSum)
	else
		SES:UpdateSourceAsync(r.inst, function()
			return r.src
		end)
		local back = r.inst.Source
		assert(#back == r.j.afterLen and sum(back) == r.j.afterSum, r.j.name .. ": read-back mismatch")
		table.insert(report, r.j.name .. ": pushed " .. r.j.beforeLen .. " / " .. r.j.beforeSum .. " -> " .. r.j.afterLen .. " / " .. r.j.afterSum)
	end
end
return table.concat(report, "\n")

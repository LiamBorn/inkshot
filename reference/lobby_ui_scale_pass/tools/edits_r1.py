# Lobby UI scale pass, round 1 (2026-11-20): the code fixes. Run: python3 splice.py edits_r1.py --out ../push_r1.lua
import os

R = "/Users/liamsantos/Roblox Splatoon/reference/"
C = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers."

TOPBAND_DOC = """-- (2026-11-20, lobby UI scale pass) Roblox's own top-bar buttons in this gui's px: (their right edge, the band's height),
-- or nil. They take the band above GuiService.TopbarInset.Max.Y left of TopbarInset.Min.X (208 x 58 measured on PC).
-- The gui attribute TopbarBand (a Vector2, same meaning) stands in for them in specs / previews (Edit has no top bar).
"""


def topband(indent, owner, gui, origin):
    body = TOPBAND_DOC + """function %s._topBand(self: any): Vector2?
	local o = %s:GetAttribute("TopbarBand")
	if typeof(o) == "Vector2" then
		return if o.Y > 0 then o else nil
	end
	local ok, inset = pcall(function(): Rect
		return GuiService.TopbarInset
	end)
	if not ok or inset.Max.Y <= 0 then
		return nil
	end
	return Vector2.new(inset.Min.X - %s.AbsolutePosition.X, inset.Max.Y)
end

""" % (owner, gui, origin)
    return "".join(indent + line if line.strip() else line for line in body.splitlines(True))


EDITS = [
    {
        "name": "Tasks",
        "path": C + "PassController.Tasks",
        "before": R + "tasks_plan/build/code/Tasks.lua",
        "edits": [
            ("\tself.Gui = gui\n\tself.Root = root\n",
             "\tself.Gui = gui\n"
             "\t-- (2026-11-20, lobby UI scale pass T1) the bound copy lays out inside a phone's safe area (notch, home bar) like\n"
             "\t-- every other lobby screen; the template keeps ScreenInsets None (switch: this module's SafeInsets attribute)\n"
             "\tif script:GetAttribute(\"SafeInsets\") == true and gui:IsA(\"ScreenGui\") then\n"
             "\t\tgui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets\n"
             "\tend\n"
             "\tself.Root = root\n"),
            ("\tlocal place = Layout.place(device, size.X, size.Y)\n",
             "\tlocal place = Layout.place(device, size.X, size.Y, self:_topBand()) -- (2026-11-20, scale pass T2)\n"),
            ("function Binder._screenSize(self: any): Vector2\n",
             topband("", "Binder", "self.Gui", "self.Gui") + "function Binder._screenSize(self: any): Vector2\n"),
        ],
    },
    {
        "name": "TasksLayout",
        "path": C + "PassController.Tasks.TasksLayout",
        "before": R + "tasks_plan/build/code/TasksLayout.lua",
        "edits": [
            ("TasksLayout.PhoneHeight = 500 -- a touch screen shorter than this is a phone (MissionsLayout's rule)\n",
             "TasksLayout.PhoneHeight = 500 -- a touch screen shorter than this is a phone (MissionsLayout's rule)\n"
             "TasksLayout.TopBarGap = 4 -- (2026-11-20, scale pass T2) px kept under Roblox's top-bar buttons on a phone\n"),
            ("function TasksLayout.place(device: string, w: number, h: number): Place\n",
             "-- band (optional) = Roblox's top-bar buttons in screen px (right edge, band height): Binder._topBand\n"
             "function TasksLayout.place(device: string, w: number, h: number, band: Vector2?): Place\n"),
            ("\t\tlocal lx, ly = MX(139), MY(302)\n",
             "\t\tlocal lx, ly = MX(139), MY(302)\n"
             "\t\t-- (2026-11-20, lobby UI scale pass T2) the list's TASKS banner sat under Roblox's top-bar buttons: when they\n"
             "\t\t-- cover its left end it starts TopBarGap px below their band (the list still ends 10 px above the bottom)\n"
             "\t\tlocal top = 8\n"
             "\t\tif band ~= nil and band.Y > 0 and band.X > 44 * fit then\n"
             "\t\t\ttop = math.max(top, (band.Y + TasksLayout.TopBarGap) / fit)\n"
             "\t\tend\n"),
            ("\t\t\tList = at(0.6, lx, ly, 44, 8),\n", "\t\t\tList = at(0.6, lx, ly, 44, top),\n"),
            ("\t\t\tListBottom = (ch - 10 - 8) / 0.6 + ly,\n", "\t\t\tListBottom = (ch - 10 - top) / 0.6 + ly,\n"),
        ],
    },
    {
        "name": "SettingsTabs.Layout",
        "path": C + "UIController.Menus.Screens.SettingsTabs.Layout",
        "before": R + "settings_newinkshot/build/binder/src/SettingsTabs.Layout.lua",
        "edits": [
            ("\t\t\tlocal edge = S.PhoneEdge\n"
             "\t\t\tself._window.Position = UDim2.new(0.5, 0, 0, edge + S.Window.H * L.Scale / 2)\n"
             "\t\t\textra = (L.H - 2 * edge) / L.Scale - (la.y + dy + la.h)\n",
             "\t\t\tlocal edge = S.PhoneEdge\n"
             "\t\t\t-- (2026-11-20, lobby UI scale pass S1 / S2) the window's top clears Roblox's top-bar buttons (they sat over\n"
             "\t\t\t-- the first tabs and took their taps) and the X's rim (it stands taller than the tab row); the panels still\n"
             "\t\t\t-- end PhoneEdge above the bottom\n"
             "\t\t\tlocal top = math.max(edge, (cb.h - tb.h) / 2 * L.Scale + 2)\n"
             "\t\t\tlocal band = self:_topBand()\n"
             "\t\t\tif band ~= nil and band.X > 0 then\n"
             "\t\t\t\ttop = math.max(top, band.Y + (S.TopBarGap or 4))\n"
             "\t\t\tend\n"
             "\t\t\tself._phoneTop = top\n"
             "\t\t\t-- (S4) centre what a phone shows (the tabs + X, the list and the info panel; touch has no KEYBINDS tab), not\n"
             "\t\t\t-- the whole 1149-px window: it sat ~78 design px left of centre\n"
             "\t\t\tlocal ia = A[self._info]\n"
             "\t\t\tlocal left = math.min(tb.x, la.x)\n"
             "\t\t\tlocal right = math.max(if ia ~= nil then ia.x + ia.w else la.x + la.w, tabsRight + 14 + cb.w)\n"
             "\t\t\tlocal cx = (S.Window.W / 2 - (left + right) / 2) * L.Scale\n"
             "\t\t\tself._window.Position = UDim2.new(0.5, cx, 0, top + S.Window.H * L.Scale / 2)\n"
             "\t\t\textra = (L.H - top - edge) / L.Scale - (la.y + dy + la.h)\n"),
            ("\tfunction S._computeLayout(self: any): any\n",
             topband("\t", "S", "self.Gui", "self._screen") + "\tfunction S._computeLayout(self: any): any\n"),
            ("\t\tif self._status ~= nil then\n\t\t\tself._status.Visible = not L.Touch\n\t\tend\n",
             "\t\tif self._status ~= nil then\n\t\t\tself._status.Visible = not L.Touch\n"
             "\t\t\t-- (2026-11-20, lobby UI scale pass S5) wider than 16:9 the status line keeps the SCREEN's top-right corner (where\n"
             "\t\t\t-- the lobby's own sits) instead of the 16:9 board's: it floated ~20 % in from the edge at 3440 x 1440\n"
             "\t\t\tlocal home = self._statusHome\n"
             "\t\t\tif home == nil then\n"
             "\t\t\t\thome = self._status.Position\n"
             "\t\t\t\tself._statusHome = home\n"
             "\t\t\tend\n"
             "\t\t\tlocal wide = if L.H > 0 then (L.W / L.H) / (16 / 9) else 1\n"
             "\t\t\tself._status.Position = if wide > 1.001 then home + UDim2.fromScale((wide - 1) / 2, 0) else home\n"
             "\t\tend\n"),
        ],
    },
    {
        "name": "SettingsTabs",
        "path": C + "UIController.Menus.Screens.SettingsTabs",
        "before": R + "settings_newinkshot/build/binder/src/SettingsTabs.lua",
        "edits": [
            ("SettingsTabs.PhoneContentW = 1123.4 -- the window's content with the X beside the tabs\n",
             "-- (2026-11-20, lobby UI scale pass S4) the window's content on a phone: touch has no KEYBINDS tab, so the widest part\n"
             "-- is the info panel (its right edge 992.5; the X beside four tabs ends at ~918). Was 1123.4 (five tabs + the X), which\n"
             "-- drew phones ~12 % smaller than they fit (rows 41 pt on an iPhone SE)\n"
             "SettingsTabs.PhoneContentW = 993\n"),
        ],
    },
    {
        "name": "ShopNew",
        "path": C + "LobbyController.Screens.ShopNew",
        "before": R + "shop_newinkshot/build/code/ShopNew.lua",
        "edits": [
            ("\t\t\ttitle.Position = UDim2.fromOffset(L.Phone.Title[1] + w / 2, L.Phone.Title[2] + L.Phone.Title[3] / 2)\n",
             "\t\t\t-- (2026-11-20, lobby UI scale pass) the title sat under Roblox's top-bar buttons: when they cover its left\n"
             "\t\t\t-- end it starts 4 px below their band, never lower than the first card allows\n"
             "\t\t\tlocal ty = L.Phone.Title[2]\n"
             "\t\t\tlocal band = self:_topBand()\n"
             "\t\t\tif band ~= nil and band.X > L.Phone.Title[1] * self._fit then\n"
             "\t\t\t\tlocal lowest = L.Phone.Top + 22 - 2 - L.Phone.Title[3] * 1.25 / 2 - L.Phone.Title[3] / 2\n"
             "\t\t\t\tty = math.clamp((band.Y + 4) / self._fit, ty, math.max(ty, lowest))\n"
             "\t\t\tend\n"
             "\t\t\ttitle.Position = UDim2.fromOffset(L.Phone.Title[1] + w / 2, ty + L.Phone.Title[3] / 2)\n"),
            ("function Binder._viewport(self: any): Vector2\n",
             topband("", "Binder", "self.Gui", "self.Gui") + "function Binder._viewport(self: any): Vector2\n"),
        ],
    },
]

def patch(name, edits, out=None):
    src = open("before/" + name + ".lua").read()
    for old, new in edits:
        assert src.count(old) == 1, (name, old[:70], src.count(old))
        src = src.replace(old, new)
    open("new/" + (out or name) + ".lua", "w").write(src)
    print("ok", out or name)

KIT = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Kit"
patch(KIT, [
("""-- An invisible selection image so GuiService's default highlight never shows (we draw focus).""",
"""-- (2026-10-10, additive) Makes `fn` the keyboard Enter / Kit.activate action of a button Kit did not build
-- (a designer screen's: Screens/SettingsDesigner); nil removes it.
function Kit.bindActivate(object: GuiObject, fn: (() -> ())?)
	activators[object] = fn
end

-- An invisible selection image so GuiService's default highlight never shows (we draw focus)."""),
])

MENUS = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus"
patch(MENUS, [
("""local function isOurs(self: Menus, object: Instance): boolean
	local canvas = self._canvas
	local status = self._status
	return (canvas ~= nil and object:IsDescendantOf(canvas.Gui)) or (status ~= nil and object:IsDescendantOf(status.Canvas.Gui))
end""",
"""local function isOurs(self: Menus, object: Instance): boolean
	local canvas = self._canvas
	local status = self._status
	if (canvas ~= nil and object:IsDescendantOf(canvas.Gui)) or (status ~= nil and object:IsDescendantOf(status.Canvas.Gui)) then
		return true
	end
	-- (2026-10-10) a screen drawn in a designer ScreenGui of its own names it `Gui` (SETTINGS: the designer's
	-- StarterGui.UI.SettingsScreen, Screens/Settings): selections inside it are the menu's too
	local current = self._current
	local gui = if current ~= nil then (current :: any).Gui else nil
	return typeof(gui) == "Instance" and object:IsDescendantOf(gui)
end"""),
("""	REMATCH; the only screen is SETTINGS, opened by UIController:OpenMenu("Settings") (the lobby's K /""",
"""	REMATCH; the only screen is SETTINGS (2026-10-10: drawn on the designer's StarterGui.UI.SettingsScreen,
	Screens/Settings -> SettingsDesigner), opened by UIController:OpenMenu("Settings") (the lobby's K /"""),
])

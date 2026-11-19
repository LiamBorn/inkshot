# client_gameplay#69 (Low), batch B: IgnoreGuiInset -> ScreenInsets with the same layout (IgnoreGuiInset true is
# ScreenInsets None, false is CoreUISafeInsets; IgnoreGuiInset keeps reading the same value). Pushed only after the
# window's preflight confirms that mapping in Studio on a detached ScreenGui.
C = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.'
EDITS = [
    (C + 'MovementController.DebugOverlay', [
        ('''<T><T>screen.IgnoreGuiInset = false
''', '''<T><T>screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- (audit 2026-11-14, cg#69: IgnoreGuiInset false)
'''),
    ]),
    (C + 'MatchTripController', [
        ('''<T>gui.IgnoreGuiInset = true
<T>gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
<T>gui.DisplayOrder = MatchTripController.Order
''', '''<T>gui.ScreenInsets = Enum.ScreenInsets.None -- (audit 2026-11-14, cg#69: IgnoreGuiInset true)
<T>gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
<T>gui.DisplayOrder = MatchTripController.Order
'''),
    ]),
    (C + 'DisplaySettingsController.FpsCounter', [
        ('''<T>gui.IgnoreGuiInset = false -- under the Roblox top bar
''', '''<T>gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- under the Roblox top bar (audit 2026-11-14, cg#69)
'''),
    ]),
    (C + 'MapController.MapView', [
        ('''<T><T>Name = "InkTacticalMap",
<T><T>DisplayOrder = DISPLAY_ORDER,
<T><T>IgnoreGuiInset = true,
''', '''<T><T>Name = "InkTacticalMap",
<T><T>DisplayOrder = DISPLAY_ORDER,
<T><T>ScreenInsets = Enum.ScreenInsets.None, -- (audit 2026-11-14, cg#69: IgnoreGuiInset true)
'''),
    ]),
]

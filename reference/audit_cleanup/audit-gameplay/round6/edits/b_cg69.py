# client_gameplay#69 (Low), batch A part: superseded APIs with identical replacements.
# - Fonts: `x.Font = Enum.Font.X` -> `x.FontFace = Font.fromEnum(Enum.Font.X)` (setting Font sets FontFace to exactly
#   that; the codebase already writes FredokaOne this way): RankedPanel (5, Gotham / GothamBold / GothamBlack) and the
#   movement DebugOverlay (Code).
# - RenderStepped -> PreRender where order does not matter (measured frame order, memory "particle slots":
#   BindToRenderStep, then RenderStepped connections, then PreRender connections, then the draw). Both callbacks
#   still run after every BindToRenderStep (MinimapView's "MapController's render step runs before" holds) and only
#   draw their own UI / step their own timers, which nothing reads later in the same frame:
#   MatchTripController's step (stamps, the prematch close, the return give-up, its FX) and MinimapView's round step.
# The ScreenInsets half is batch B (c_cg69_insets.py), behind a preflight of the IgnoreGuiInset mapping.
C = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.'
EDITS = [
    (C + 'RankedController.RankedPanel', [
        ('item.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham',
         'item.FontFace = Font.fromEnum(if bold then Enum.Font.GothamBold else Enum.Font.Gotham) -- (audit 2026-11-14, cg#69)'),
        ('emblem.Font = Enum.Font.GothamBlack', 'emblem.FontFace = Font.fromEnum(Enum.Font.GothamBlack)'),
        ('rankName.Font = Enum.Font.GothamBold', 'rankName.FontFace = Font.fromEnum(Enum.Font.GothamBold)'),
        ('points.Font = Enum.Font.Gotham', 'points.FontFace = Font.fromEnum(Enum.Font.Gotham)'),
        ('button.Font = Enum.Font.GothamBold', 'button.FontFace = Font.fromEnum(Enum.Font.GothamBold)'),
    ]),
    (C + 'MovementController.DebugOverlay', [
        ('''<T><T>text.Font = Enum.Font.Code
''', '''<T><T>text.FontFace = Font.fromEnum(Enum.Font.Code) -- (audit 2026-11-14, cg#69: FontFace, the same font)
'''),
    ]),
    (C + 'MatchTripController', [
        ('''<T>table.insert(connections, RunService.RenderStepped:Connect(function()
<T><T>local ok, err = pcall(step)
''', '''<T>-- (audit 2026-11-14, Round 6, client_gameplay#69) PreRender, RenderStepped's replacement: still after every render
<T>-- step binding; step only moves this controller's own timers and FX
<T>table.insert(connections, RunService.PreRender:Connect(function()
<T><T>local ok, err = pcall(step)
'''),
    ]),
    (C + 'MapController.MinimapView', [
        ('''<T>  * Motion, frame-stepped by the view's own RenderStepped while it is on screen (Update stays at MapController's
''', '''<T>  * Motion, frame-stepped by the view's own PreRender while it is on screen (Update stays at MapController's
'''),
        ('''<T>Step: (self: MinimapView, now: number?) -> (), -- (2026-10-19) round mode's frame step (live: its own RenderStepped)
''', '''<T>Step: (self: MinimapView, now: number?) -> (), -- (2026-10-19) round mode's frame step (live: its own PreRender)
'''),
        ('''<T><T>S.Stepping = RunService.RenderStepped:Connect(function()
<T><T><T>local now = os.clock()
<T><T><T>-- (an Update this frame already stepped: MapController's render step runs before RenderStepped)
''', '''<T><T>-- (audit 2026-11-14, Round 6, client_gameplay#69) PreRender, RenderStepped's replacement: it still runs after
<T><T>-- MapController's render step, and the round step only draws this card
<T><T>S.Stepping = RunService.PreRender:Connect(function()
<T><T><T>local now = os.clock()
<T><T><T>-- (an Update this frame already stepped: MapController's render step runs before PreRender)
'''),
    ]),
]

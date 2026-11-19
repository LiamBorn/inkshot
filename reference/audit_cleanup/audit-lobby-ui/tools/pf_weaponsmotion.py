# client_ui_lobby#33 (round 4 perf): WeaponsMotion. No closure per fader entry / ink splat write, a resting ink splat keeps
# its Size / Rotation / Visible (written on a change), the clock's event list rebuilt only when an event finished.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsMotion"
HUNKS = [
    # Value.set: an empty tween list is kept (the grid's scroll value is set every frame)
    (
        "function Value.set(self: Value, v: number): Value\n\tself._x = v\n\tself._segs = {}\n",
        "function Value.set(self: Value, v: number): Value\n\tself._x = v\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) an empty list is kept (the Weapons grid's scroll value is set every\n"
        "\t-- frame); a value with tweens queued still drops them for a new list, as before\n"
        "\tif #self._segs > 0 then\n"
        "\t\tself._segs = {}\n"
        "\tend\n",
    ),
    # Clock.Step: no new `live` table every Step
    (
        "\tlocal live = {}\n\tfor _, event in self._events do\n\t\tif not event.Done then\n\t\t\ttable.insert(live, event)\n\t\tend\n\tend\n\tself._events = live\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the list is rebuilt only when an event ran or was cancelled (it was a\n"
        "\t-- new table every Step); the same events stay, in the same order\n"
        "\tlocal anyDone = false\n"
        "\tfor _, event in self._events do\n"
        "\t\tif event.Done then\n"
        "\t\t\tanyDone = true\n"
        "\t\t\tbreak\n"
        "\t\tend\n"
        "\tend\n"
        "\tif anyDone then\n"
        "\t\tlocal live = {}\n"
        "\t\tfor _, event in self._events do\n"
        "\t\t\tif not event.Done then\n"
        "\t\t\t\ttable.insert(live, event)\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\t\tself._events = live\n"
        "\tend\n",
    ),
    # one module-level setter (used by Fader.Apply and Ink.Step)
    (
        "-- alpha 1 = as authored, 0 = invisible\nfunction Fader.Apply(self: Fader, alpha: number, force: boolean?)\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) one setter for every fader entry and ink splat write: pcall(setProperty,\n"
        "-- ...) instead of a new closure per write (the same assignment, the same errors caught)\n"
        "local function setProperty(instance: Instance, property: string, value: any)\n"
        "\t(instance :: any)[property] = value\n"
        "end\n"
        "\n"
        "-- alpha 1 = as authored, 0 = invisible\nfunction Fader.Apply(self: Fader, alpha: number, force: boolean?)\n",
    ),
    # Fader.Apply: no closure per entry (every animating node / card / roll, and the whole forced repaint every 0.5 s)
    (
        "\t\tlocal value = entry.Base + (1 - entry.Base) * (1 - a)\n\t\tpcall(function()\n\t\t\t(entry.Instance :: any)[entry.Property] = value\n\t\tend)\n",
        "\t\tlocal value = entry.Base + (1 - entry.Base) * (1 - a)\n"
        "\t\tpcall(setProperty, entry.Instance, entry.Property, value) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) no closure\n",
    ),
    # a splat's last written Size / Rotation / Visible
    (
        "\tDryTime: number,\n\tSerial: number,\n}\n",
        "\tDryTime: number,\n\tSerial: number,\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) what Ink.Step last wrote (nil: it writes them again next Step)\n"
        "\tDrawnSize: UDim2?,\n"
        "\tDrawnScale: number?,\n"
        "\tDrawnRotation: number?,\n"
        "\tDrawnVisible: boolean?,\n"
        "}\n",
    ),
    (
        "-- registers a splat image (or updates its rest size / rotation after a layout change)\nfunction Ink.Track(",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the next Step writes the splat's Size, Rotation and Visible again (a\n"
        "-- layout re-Tracks the splat after writing them; Land / Show bring it back from hidden)\n"
        "local function redraw(state: SplatState)\n"
        "\tstate.DrawnSize, state.DrawnScale, state.DrawnRotation, state.DrawnVisible = nil, nil, nil, nil\n"
        "end\n"
        "\n"
        "-- registers a splat image (or updates its rest size / rotation after a layout change)\nfunction Ink.Track(",
    ),
    (
        "\telse\n\t\tstate.RestSize = restSize or state.RestSize\n\t\tstate.RestRotation = restRotation or state.RestRotation\n\tend\n",
        "\telse\n\t\tstate.RestSize = restSize or state.RestSize\n\t\tstate.RestRotation = restRotation or state.RestRotation\n"
        "\t\tredraw(state) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33)\n"
        "\tend\n",
    ),
    (
        "\tst.Sign = if math.random() < 0.5 then -1 else 1\n\tst.DryAt = nil\n",
        "\tst.Sign = if math.random() < 0.5 then -1 else 1\n\tst.DryAt = nil\n"
        "\tredraw(st) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33)\n",
    ),
    (
        "\tst.LandAt = nil\n\tst.DryAt = nil\nend\n\nfunction Ink.Hide(",
        "\tst.LandAt = nil\n\tst.DryAt = nil\n"
        "\tredraw(st) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33)\n"
        "end\n\nfunction Ink.Hide(",
    ),
    # Ink.Step: a shown splat's writes
    (
        "\t\tlocal rest = state.RestSize\n"
        "\t\timage.Size = UDim2.new(rest.X.Scale * scale, rest.X.Offset * scale, rest.Y.Scale * scale, rest.Y.Offset * scale)\n"
        "\t\timage.Rotation = state.RestRotation + turn\n"
        "\t\tpcall(function()\n"
        "\t\t\t(image :: any).ImageTransparency = 1 - (1 - state.BaseT) * alpha * fade\n"
        "\t\tend)\n"
        "\t\timage.Visible = alpha * fade > 0.001\n",
        "\t\tlocal rest = state.RestSize\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) a resting splat was rewritten every frame: Size, Rotation and Visible\n"
        "\t\t-- are written when they change (only Ink and the binder's layouts write them, and a layout re-Tracks the splat = redraw);\n"
        "\t\t-- ImageTransparency still every frame (UiScreens.Transitions writes back the transparencies it recorded when a screen\n"
        "\t\t-- fade ends), through setProperty (no closure per splat)\n"
        "\t\tif state.DrawnSize ~= rest or state.DrawnScale ~= scale then\n"
        "\t\t\tstate.DrawnSize, state.DrawnScale = rest, scale\n"
        "\t\t\timage.Size = UDim2.new(rest.X.Scale * scale, rest.X.Offset * scale, rest.Y.Scale * scale, rest.Y.Offset * scale)\n"
        "\t\tend\n"
        "\t\tlocal rotation = state.RestRotation + turn\n"
        "\t\tif state.DrawnRotation ~= rotation then\n"
        "\t\t\tstate.DrawnRotation = rotation\n"
        "\t\t\timage.Rotation = rotation\n"
        "\t\tend\n"
        "\t\tpcall(setProperty, image, \"ImageTransparency\", 1 - (1 - state.BaseT) * alpha * fade)\n"
        "\t\tlocal visible = alpha * fade > 0.001\n"
        "\t\tif state.DrawnVisible ~= visible then\n"
        "\t\t\tstate.DrawnVisible = visible\n"
        "\t\t\timage.Visible = visible\n"
        "\t\tend\n",
    ),
]

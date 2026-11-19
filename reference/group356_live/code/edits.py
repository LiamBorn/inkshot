"""
Group 356 live HUD: the edits to MatchHud.Screens.GameplayScreen and MatchHud.Screens.InkWarning.

Each edit is (old, new); every `old` must occur exactly once (apply_edits.py refuses otherwise), so the
patch can be re-applied after an InkSync / Rojo overwrite of the Group 353 version.
"""

T = "\t"

GAMEPLAY = [
    # 1. header: which screen this drives now
    (
        T + "(Documentation/WAVE_H.md §1, §5 Chat 34). Since 2026-10-04 (user request) that screen is Figma Group 353\n"
        + T + "(the grey metal HUD); the Group 307 screen it replaced is kept in StarterGui.UI.Drafts:\n",
        T + "(Documentation/WAVE_H.md §1, §5 Chat 34). Since 2026-10-05 (user request) that screen is Figma Group 356\n"
        + T + "(the splat HUD); the Group 353 and Group 307 screens it replaced are kept in StarterGui.UI.Drafts:\n",
    ),
    (
        T + "Everything is read from the Store each frame and written only when it changed.\n",
        T + "Everything is read from the Store each frame and written only when it changed.\n"
        + T + "(Group 356) Killstreak.Bar.Fill is the special's charge (\"Ready (F)\" when full); the health bar may sit at\n"
        + T + "the root (HealthBar); fills may be centre-anchored (they still grow from the bottom / left); an authored\n"
        + T + "Crosshair.AmmoSlot places the ammo text; the slots' key caps show the slot keys; a goal written in\n"
        + T + "capitals stays in capitals; text copies of the gradient \"+Np\" label are plain.\n",
    ),
    # 2. fields
    (
        T * 2 + "_now: number,\n",
        T * 2 + "_now: number,\n"
        + T * 2 + "_killFill: GuiObject?,\n"
        + T * 2 + "_killLabel: GuiObject?,\n"
        + T * 2 + "_killShown: number,\n"
        + T * 2 + "_killText: string,\n"
        + T * 2 + "_killReady: boolean,\n",
    ),
    # 3. text copies drop the source's colour gradient
    (
        T + "local copy = source:Clone()\n" + T + "copy.Name = name\n" + T + "copy.Parent = parent or source.Parent\n",
        T + "local copy = source:Clone()\n" + T + "copy.Name = name\n"
        + T + "-- (Group 356) a copy is plain text: the source's colour gradient (the \"+Np\" pop's) is not copied\n"
        + T + "for _, descendant in copy:GetDescendants() do\n"
        + T * 2 + "if descendant:IsA(\"UIGradient\") then\n"
        + T * 3 + "descendant:Destroy()\n"
        + T * 2 + "end\n"
        + T + "end\n"
        + T + "copy.Parent = parent or source.Parent\n",
    ),
    # 4. the health bar may sit at the root
    (
        T * 2 + "_health = Ui.gui(root, \"Loadout.HealthBar\"),\n",
        T * 2 + "_health = Ui.gui(root, \"Loadout.HealthBar\") or Ui.gui(root, \"HealthBar\"),\n",
    ),
    (
        T * 2 + "_healthFill = Ui.gui(root, \"Loadout.HealthBar.Fill\"),\n",
        T * 2 + "_healthFill = Ui.gui(root, \"Loadout.HealthBar.Fill\") or Ui.gui(root, \"HealthBar.Fill\"),\n",
    ),
    (
        T * 2 + "_now = 0,\n",
        T * 2 + "_now = 0,\n"
        + T * 2 + "_killFill = Ui.gui(root, \"Killstreak.Bar.Fill\"),\n"
        + T * 2 + "_killLabel = Ui.gui(root, \"Killstreak.Label\"),\n"
        + T * 2 + "_killShown = -1,\n"
        + T * 2 + "_killText = \"\",\n"
        + T * 2 + "_killReady = false,\n",
    ),
    # 5. a goal written in capitals stays in capitals
    (
        T + "local mode = self._mode\n" + T + "Ui.setText(self._goal, \"\")\n",
        T + "local mode = self._mode\n"
        + T + "-- (Group 356) a designer goal written in capitals (\"FIRST TO 200!\") shows the goal in capitals\n"
        + T + "local authoredGoal = Ui.getText(self._goal)\n"
        + T + "if string.find(authoredGoal, \"%a\") ~= nil and string.upper(authoredGoal) == authoredGoal then\n"
        + T * 2 + "self._goalUpper = true\n"
        + T + "end\n"
        + T + "Ui.setText(self._goal, \"\")\n",
    ),
    # 6. an authored AmmoSlot places the ammo text and the reload bar
    (
        T * 2 + "local ammo = copyText(pointsLabel, \"Ammo\", crosshair)\n"
        + T * 2 + "if ammo ~= nil then\n"
        + T * 3 + "ammo.AnchorPoint = Vector2.new(0.5, 0.5)\n"
        + T * 3 + "ammo.Position = UDim2.fromScale(0.5, 0.86)\n"
        + T * 3 + "ammo.Size = UDim2.fromScale(0.62, 0.15)\n",
        T * 2 + "-- (Group 356) an authored Crosshair.AmmoSlot (centre-anchored) places the ammo text, the reload bar under it\n"
        + T * 2 + "local slot = Ui.gui(crosshair, \"AmmoSlot\")\n"
        + T * 2 + "local ammo = copyText(pointsLabel, \"Ammo\", crosshair)\n"
        + T * 2 + "if ammo ~= nil then\n"
        + T * 3 + "ammo.AnchorPoint = Vector2.new(0.5, 0.5)\n"
        + T * 3 + "ammo.Position = if slot ~= nil then slot.Position else UDim2.fromScale(0.5, 0.86)\n"
        + T * 3 + "ammo.Size = if slot ~= nil then slot.Size else UDim2.fromScale(0.62, 0.15)\n",
    ),
    (
        T * 2 + "bar.Position = UDim2.fromScale(0.5, 0.965)\n",
        T * 2 + "bar.Position = if slot ~= nil then slot.Position + UDim2.fromScale(0, slot.Size.Y.Scale * 0.75) else UDim2.fromScale(0.5, 0.965)\n",
    ),
    # 7. quick melee is not in the game either; "Ready (F)" starts hidden
    (
        T + "-- Hints the game does not have yet.\n"
        + T + "for _, path in { \"Controls.EmoteKey\", \"Controls.SlideKey\", \"Controls.InspectKey\", \"Actions.ScoreboardKey\" } do\n",
        T + "-- Hints the game does not have yet (Group 356: quick melee as well).\n"
        + T + "for _, path in { \"Controls.EmoteKey\", \"Controls.SlideKey\", \"Controls.InspectKey\", \"Actions.ScoreboardKey\", \"Actions.QuickMeleeKey\" } do\n",
    ),
    (
        T * 3 + "hint.Visible = false\n" + T * 2 + "end\n" + T + "end\n" + T + "return self\nend\n",
        T * 3 + "hint.Visible = false\n" + T * 2 + "end\n" + T + "end\n"
        + T + "-- (Group 356) \"Ready (F)\" shows only when the special is full\n"
        + T + "local killLabel = self._killLabel\n"
        + T + "if killLabel ~= nil then\n"
        + T * 2 + "killLabel.Visible = false\n"
        + T + "end\n"
        + T + "return self\nend\n",
    ),
    # 8. centre-anchored fills still grow from the bottom (ink) / the left (health, its ghost)
    (
        T * 3 + "fill.Size = UDim2.new(fill.Size.X.Scale, fill.Size.X.Offset, shown, height.Offset)\n" + T * 2 + "end\n",
        T * 3 + "fill.Size = UDim2.new(fill.Size.X.Scale, fill.Size.X.Offset, shown, height.Offset)\n"
        + T * 3 + "-- (Group 356) it stands on the tank's bottom whatever its AnchorPoint (centre-anchored there)\n"
        + T * 3 + "local anchorY = fill.AnchorPoint.Y\n"
        + T * 3 + "if anchorY < 1 then\n"
        + T * 4 + "fill.Position = UDim2.new(fill.Position.X.Scale, fill.Position.X.Offset, 1 - shown * (1 - anchorY), 0)\n"
        + T * 3 + "end\n"
        + T * 2 + "end\n",
    ),
    (
        T + "if shown ~= previous then\n" + T * 2 + "fill.Size = UDim2.new(shown, 0, size.Y.Scale, size.Y.Offset)\n" + T + "end\n",
        T + "if shown ~= previous then\n" + T * 2 + "fill.Size = UDim2.new(shown, 0, size.Y.Scale, size.Y.Offset)\n"
        + T * 2 + "-- (Group 356) it grows from the bar's left edge whatever its AnchorPoint (centre-anchored there)\n"
        + T * 2 + "if fill.AnchorPoint.X > 0 then\n"
        + T * 3 + "fill.Position = UDim2.new(shown * fill.AnchorPoint.X, 0, fill.Position.Y.Scale, fill.Position.Y.Offset)\n"
        + T * 2 + "end\n"
        + T + "end\n",
    ),
    (
        T * 3 + "ghost.Size = UDim2.new(width, 0, size.Y.Scale, size.Y.Offset)\n",
        T * 3 + "ghost.Size = UDim2.new(width, 0, size.Y.Scale, size.Y.Offset)\n"
        + T * 3 + "if ghost.AnchorPoint.X > 0 then\n"
        + T * 4 + "ghost.Position = UDim2.new(width * ghost.AnchorPoint.X, 0, ghost.Position.Y.Scale, ghost.Position.Y.Offset)\n"
        + T * 3 + "end\n",
    ),
    # 9. the weapon slots' key caps per device
    (
        T + "-- Touch: the loadout sits bottom-centre, away from the move stick (left half) and the action buttons.\n",
        T + "-- (Group 356) the weapon slots' key caps: the slot keys (\"1\" - \"3\" on keyboard), hidden where there are none\n"
        + T + "for slot = 1, 3 do\n"
        + T * 2 + "local cap = Ui.find(root, \"Loadout.Item\" .. slot .. \"Btn.Keycap\")\n"
        + T * 2 + "if cap ~= nil and cap:IsA(\"GuiObject\") then\n"
        + T * 3 + "local key = KeyHints.text(\"Slot\" .. slot, device)\n"
        + T * 3 + "cap.Visible = key ~= \"\"\n"
        + T * 3 + "local label = cap:FindFirstChild(\"Key\")\n"
        + T * 3 + "if key ~= \"\" and label ~= nil and label:IsA(\"TextLabel\") then\n"
        + T * 4 + "label.Text = key\n"
        + T * 3 + "end\n"
        + T * 2 + "end\n"
        + T + "end\n"
        + T + "-- Touch: the loadout sits bottom-centre, away from the move stick (left half) and the action buttons.\n",
    ),
    # 10. the killstreak bar = the special's charge
    (
        "function GameplayScreen._stepHealth(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)\n",
        "-- (Group 356) The killstreak bar is the special's charge, filling from the bottom (smoothly); when it is full\n"
        "-- \"Ready (<key>)\" pops up (the special's key on this device, \"Ready!\" on touch) and the fill pulses.\n"
        "function GameplayScreen._stepKillstreak(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)\n"
        + T + "local fill = self._killFill\n"
        + T + "if fill == nil or entry == nil then\n"
        + T * 2 + "return\n"
        + T + "end\n"
        + T + "local ready = entry.SpecialReady\n"
        + T + "local charge = if ready then 1 else Ui.clamp01(entry.SpecialCharge)\n"
        + T + "local previous = self._killShown\n"
        + T + "local shown = if previous < 0 then charge else previous + (charge - previous) * math.clamp(frame.Dt * 8, 0, 1)\n"
        + T + "if math.abs(shown - charge) < 1e-3 then\n"
        + T * 2 + "shown = charge\n"
        + T + "end\n"
        + T + "if shown ~= previous then\n"
        + T * 2 + "self._killShown = shown\n"
        + T * 2 + "local anchorY = fill.AnchorPoint.Y\n"
        + T * 2 + "fill.Size = UDim2.new(fill.Size.X.Scale, fill.Size.X.Offset, shown, 0)\n"
        + T * 2 + "fill.Position = UDim2.new(fill.Position.X.Scale, fill.Position.X.Offset, 1 - shown * (1 - anchorY), 0)\n"
        + T * 2 + "fill.Visible = shown > 0.01\n"
        + T + "end\n"
        + T + "local tint = if ready then WHITE:Lerp(Color3.fromRGB(255, 236, 190), 0.5 + 0.5 * math.sin(frame.Now * 6)) else WHITE\n"
        + T + "if fill.BackgroundColor3 ~= tint then\n"
        + T * 2 + "fill.BackgroundColor3 = tint\n"
        + T + "end\n"
        + T + "local label = self._killLabel\n"
        + T + "if label == nil then\n"
        + T * 2 + "return\n"
        + T + "end\n"
        + T + "if ready ~= self._killReady then\n"
        + T * 2 + "self._killReady = ready\n"
        + T * 2 + "label.Visible = ready\n"
        + T * 2 + "if ready then\n"
        + T * 3 + "Ui.pop(label, 1.45, 0.35)\n"
        + T * 2 + "end\n"
        + T + "end\n"
        + T + "local key = KeyHints.text(\"Special\", frame.Device)\n"
        + T + "local text = if key ~= \"\" then \"Ready (\" .. key .. \")\" else \"Ready!\"\n"
        + T + "if ready and text ~= self._killText then\n"
        + T * 2 + "self._killText = text\n"
        + T * 2 + "Ui.setText(label, text)\n"
        + T + "end\n"
        + "end\n"
        + "\n"
        + "function GameplayScreen._stepHealth(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)\n",
    ),
    (
        T + "self:_stepSpecial(frame, entry)\n",
        T + "self:_stepSpecial(frame, entry)\n" + T + "self:_stepKillstreak(frame, entry)\n",
    ),
    (
        T + "self._inkShown = -1\n",
        T + "self._inkShown = -1\n" + T + "self._killShown = -1\n",
    ),
    (
        T + "SpecialReady: boolean,\n",
        T + "SpecialReady: boolean,\n" + T + "Killstreak: number,\n" + T + "KillstreakText: string?,\n",
    ),
    (
        T * 2 + "SpecialReady = entry ~= nil and entry.SpecialReady,\n",
        T * 2 + "SpecialReady = entry ~= nil and entry.SpecialReady,\n"
        + T * 2 + "Killstreak = self._killShown,\n"
        + T * 2 + "KillstreakText = if self._killLabel ~= nil and (self._killLabel :: GuiObject).Visible then Ui.getText(self._killLabel) else nil,\n",
    ),
]

INKWARNING = [
    (
        T + "local label = source:Clone()\n" + T + "label.Name = \"InkWarning\"\n",
        T + "local label = source:Clone()\n" + T + "label.Name = \"InkWarning\"\n"
        + T + "-- (Group 356) the \"+Np\" text it copies has a colour gradient; the warning sets its own colours\n"
        + T + "for _, descendant in label:GetDescendants() do\n"
        + T * 2 + "if descendant:IsA(\"UIGradient\") then\n"
        + T * 3 + "descendant:Destroy()\n"
        + T * 2 + "end\n"
        + T + "end\n",
    ),
]


# Second round (after the first playtest): the call-outs under the kill bar, the slot column as a row on touch.
GAMEPLAY += [
    (
        T * 3 + "toast.AnchorPoint = Vector2.new(0.5, 0)\n"
        + T * 3 + "toast.Position = UDim2.fromScale(0.5, 0.33)\n"
        + T * 3 + "toast.Size = UDim2.fromScale(0.42, 0.042)\n",
        T * 3 + "-- (Group 356) an authored ToastSlot (under the kill bar) places the call-outs\n"
        + T * 3 + "local toastSlot = Ui.gui(root, \"ToastSlot\")\n"
        + T * 3 + "toast.AnchorPoint = if toastSlot ~= nil then toastSlot.AnchorPoint else Vector2.new(0.5, 0)\n"
        + T * 3 + "toast.Position = if toastSlot ~= nil then toastSlot.Position else UDim2.fromScale(0.5, 0.33)\n"
        + T * 3 + "toast.Size = if toastSlot ~= nil then toastSlot.Size else UDim2.fromScale(0.42, 0.042)\n",
    ),
    (
        T * 2 + "_killReady: boolean,\n",
        T * 2 + "_killReady: boolean,\n" + T * 2 + "_loadoutColumn: { [string]: any }?,\n",
    ),
    (
        T * 2 + "_killReady = false,\n",
        T * 2 + "_killReady = false,\n" + T * 2 + "_loadoutColumn = nil,\n",
    ),
    (
        T + "local loadout = self._loadout\n"
        + T + "if loadout ~= nil then\n"
        + T * 2 + "self._loadoutHome = { Position = loadout.Position, Anchor = loadout.AnchorPoint }\n"
        + T + "end\n",
        T + "local loadout = self._loadout\n"
        + T + "if loadout ~= nil then\n"
        + T * 2 + "self._loadoutHome = { Position = loadout.Position, Anchor = loadout.AnchorPoint }\n"
        + T + "end\n"
        + T + "-- (Group 356) a column loadout (slots stacked, taller than wide) is laid out as a row on touch (_layoutLoadout)\n"
        + T + "local loadoutRatio = if loadout ~= nil then loadout:FindFirstChildOfClass(\"UIAspectRatioConstraint\") else nil\n"
        + T + "if loadout ~= nil and loadoutRatio ~= nil and loadoutRatio.AspectRatio < 1 and #self._items > 1 then\n"
        + T * 2 + "local count = #self._items\n"
        + T * 2 + "local first = self._items[1].BaseSize\n"
        + T * 2 + "local homes = {}\n"
        + T * 2 + "for _, item in self._items do\n"
        + T * 3 + "table.insert(homes, { Position = item.Button.Position, Size = item.BaseSize })\n"
        + T * 2 + "end\n"
        + T * 2 + "local size = loadout.Size\n"
        + T * 2 + "local grow = 1.25 -- thumbs: the row's slots are a little larger than the column's\n"
        + T * 2 + "self._loadoutColumn = {\n"
        + T * 3 + "Size = size,\n"
        + T * 3 + "Aspect = loadoutRatio.AspectRatio,\n"
        + T * 3 + "Items = homes,\n"
        + T * 3 + "RowSize = UDim2.fromScale(count * first.X.Scale * size.X.Scale * grow, first.Y.Scale * size.Y.Scale * grow),\n"
        + T * 3 + "RowAspect = count * first.X.Scale * loadoutRatio.AspectRatio / math.max(first.Y.Scale, 1e-6),\n"
        + T * 2 + "}\n"
        + T + "end\n",
    ),
    (
        T * 3 + "loadout.Position = home.Position\n" + T * 2 + "end\n" + T + "end\n" + "end\n",
        T * 3 + "loadout.Position = home.Position\n" + T * 2 + "end\n" + T + "end\n"
        + T + "self:_layoutLoadout(touch)\n"
        + "end\n"
        + "\n"
        + "-- (Group 356) A column loadout (the slots stacked, taller than wide) becomes a row of its slots on touch, at the\n"
        + "-- bottom centre between the move stick and the buttons (a column there would cover the player); back on PC / pad.\n"
        + "function GameplayScreen._layoutLoadout(self: GameplayScreen, touch: boolean)\n"
        + T + "local column = self._loadoutColumn\n"
        + T + "local loadout = self._loadout\n"
        + T + "if column == nil or loadout == nil then\n"
        + T * 2 + "return\n"
        + T + "end\n"
        + T + "local ratio = loadout:FindFirstChildOfClass(\"UIAspectRatioConstraint\")\n"
        + T + "loadout.Size = if touch then column.RowSize else column.Size\n"
        + T + "if ratio ~= nil then\n"
        + T * 2 + "ratio.AspectRatio = if touch then column.RowAspect else column.Aspect\n"
        + T + "end\n"
        + T + "local count = #self._items\n"
        + T + "for index, item in self._items do\n"
        + T * 2 + "local home = column.Items[index]\n"
        + T * 2 + "if home ~= nil then\n"
        + T * 3 + "item.Button.Position = if touch then UDim2.fromScale((index - 0.5) / count, 0.5) else home.Position\n"
        + T * 3 + "item.BaseSize = if touch then UDim2.fromScale(1 / count, 1) else home.Size\n"
        + T * 3 + "item.Button.Size = item.BaseSize\n"
        + T * 3 + "item.StateKey = \"\" -- the active slot grows again from its new size\n"
        + T * 2 + "end\n"
        + T + "end\n"
        + "end\n",
    ),
]

COMBATTEXT = [
    (
        "local POINTS_Y = 0.37 -- screen height fraction of the kill pop-up (authored 0.29)\n",
        "local POINTS_Y = 0.46 -- screen height fraction of the kill pop-up (authored 0.29); (Group 356 HUD) under its\n"
        "-- Settings hint and above its weapon slots (at 0.37 it covered the Settings hint)\n",
    ),
]

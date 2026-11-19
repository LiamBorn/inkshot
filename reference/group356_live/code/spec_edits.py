"""
Group 356 live HUD: test updates (Tests/Hud/HudScreens.spec, Tests/CrossPlatform/TouchLayout.spec).

    python3 spec_edits.py   (reads code/received/*.spec.before.lua, writes code/*.spec.lua)
"""

import os

from apply_edits import apply, checksum

T = "\t"

HUDSCREENS = [
    (
        T * 3 + "t.expect(view.Goal).toBe(\"First to 500!\") -- (Group 353) the designer's goal label, as written\n",
        T * 3 + "t.expect(view.Goal).toBe(\"FIRST TO 500!\") -- (Group 356) the designer's goal label is in capitals\n",
    ),
    (
        T * 2 + "t.it(\"lists eliminations newest first (no headshot marks), and drops old ones\", function()\n",
        T * 2 + "-- (Group 356) white splat art painted in team inks at runtime; the glosses stay white\n"
        + T * 2 + "t.it(\"paints the score splats, their droplets and the kill-bar cards in team inks, never the glosses\", function()\n"
        + T * 3 + "local host = Instance.new(\"Folder\")\n"
        + T * 3 + "local gui = copy(\"GameplayHUDScreen\", host)\n"
        + T * 3 + "if gui == nil then\n"
        + T * 4 + "t.fail(\"no GameplayHUDScreen template\")\n"
        + T * 4 + "return\n"
        + T * 3 + "end\n"
        + T * 3 + "local screen = GameplayScreen.new({ Gui = gui, Store = world(3) })\n"
        + T * 3 + "screen:Step(frame(1))\n"
        + T * 3 + "-- the middle of the paint (UiFx's light-to-dark shade of the ink), nil when unpainted\n"
        + T * 3 + "local function paintOf(image: Instance?): Color3?\n"
        + T * 4 + "local gradient = if image ~= nil then image:FindFirstChildOfClass(\"UIGradient\") else nil\n"
        + T * 4 + "if gradient == nil then\n"
        + T * 5 + "return nil\n"
        + T * 4 + "end\n"
        + T * 4 + "local keys = gradient.Color.Keypoints\n"
        + T * 4 + "return keys[1].Value:Lerp(keys[#keys].Value, 0.5)\n"
        + T * 3 + "end\n"
        + T * 3 + "local function isInk(color: Color3?, ink: Color3, other: Color3): boolean\n"
        + T * 4 + "if color == nil then\n"
        + T * 5 + "return false\n"
        + T * 4 + "end\n"
        + T * 4 + "local function distance(a: Color3, b: Color3): number\n"
        + T * 5 + "return (Vector3.new(a.R, a.G, a.B) - Vector3.new(b.R, b.G, b.B)).Magnitude\n"
        + T * 4 + "end\n"
        + T * 4 + "return distance(color, ink) < distance(color, other)\n"
        + T * 3 + "end\n"
        + T * 3 + "local root = gui:FindFirstChild(\"Screen\") :: any\n"
        + T * 3 + "local bar = root.Top.TopBar\n"
        + T * 3 + "-- the viewer is on team 1 (lime): lime left, magenta right\n"
        + T * 3 + "t.expect(isInk(paintOf(bar.LimeScore.Blob), LIME, MAGENTA)).toBe(true)\n"
        + T * 3 + "t.expect(isInk(paintOf(bar.LimeScore.Drip1), LIME, MAGENTA)).toBe(true)\n"
        + T * 3 + "t.expect(isInk(paintOf(bar.MagentaScore.Blob), MAGENTA, LIME)).toBe(true)\n"
        + T * 3 + "t.expect(isInk(paintOf(bar.MagentaScore.Drip4), MAGENTA, LIME)).toBe(true)\n"
        + T * 3 + "t.expect(paintOf(bar.LimeScore.Gloss)).toBeNil()\n"
        + T * 3 + "-- the kill bar: ranks 1-9 are ids 2-10 (even = magenta), slot 10 is the viewer (lime)\n"
        + T * 3 + "local cards: { GuiObject } = {}\n"
        + T * 3 + "for _, card in root.Top.Roster:GetChildren() do\n"
        + T * 4 + "if card:IsA(\"GuiObject\") and card.Visible then\n"
        + T * 5 + "table.insert(cards, card)\n"
        + T * 4 + "end\n"
        + T * 3 + "end\n"
        + T * 3 + "table.sort(cards, function(a, b)\n"
        + T * 4 + "return a.Position.X.Scale < b.Position.X.Scale\n"
        + T * 3 + "end)\n"
        + T * 3 + "t.expect(#cards).toBe(10)\n"
        + T * 3 + "for slot, card in cards do\n"
        + T * 4 + "local lime = slot == 10 or slot % 2 == 0\n"
        + T * 4 + "local paint = paintOf(card:FindFirstChild(\"Blob\"))\n"
        + T * 4 + "t.expect(isInk(paint, if lime then LIME else MAGENTA, if lime then MAGENTA else LIME)).toBe(true)\n"
        + T * 4 + "t.expect(paintOf(card:FindFirstChild(\"Gloss\"))).toBeNil()\n"
        + T * 3 + "end\n"
        + T * 3 + "screen:Destroy()\n"
        + T * 3 + "host:Destroy()\n"
        + T * 2 + "end)\n"
        + "\n"
        + T * 2 + "-- (Group 356) the killstreak bar is the special's charge; centre-anchored fills keep their bottom / left edge\n"
        + T * 2 + "t.it(\"fills the killstreak bar with the special's charge and says Ready (F) when it is full\", function()\n"
        + T * 3 + "local host = Instance.new(\"Folder\")\n"
        + T * 3 + "local gui = copy(\"GameplayHUDScreen\", host)\n"
        + T * 3 + "if gui == nil then\n"
        + T * 4 + "t.fail(\"no GameplayHUDScreen template\")\n"
        + T * 4 + "return\n"
        + T * 3 + "end\n"
        + T * 3 + "local store = world(3) -- SpecialCharge 0.5, HP 128 / 200, ink 62 / 100\n"
        + T * 3 + "local screen = GameplayScreen.new({ Gui = gui, Store = store })\n"
        + T * 3 + "screen:Step(frame(1))\n"
        + T * 3 + "local view = screen:Inspect()\n"
        + T * 3 + "t.expect(view.Killstreak).toBeCloseTo(0.5, 1e-6)\n"
        + T * 3 + "t.expect(view.KillstreakText).toBeNil()\n"
        + T * 3 + "local root = gui:FindFirstChild(\"Screen\") :: any\n"
        + T * 3 + "local function bottom(fill: GuiObject): number\n"
        + T * 4 + "return fill.Position.Y.Scale + fill.Size.Y.Scale * (1 - fill.AnchorPoint.Y)\n"
        + T * 3 + "end\n"
        + T * 3 + "local function left(fill: GuiObject): number\n"
        + T * 4 + "return fill.Position.X.Scale - fill.Size.X.Scale * fill.AnchorPoint.X\n"
        + T * 3 + "end\n"
        + T * 3 + "t.expect(bottom(root.Killstreak.Bar.Fill)).toBeCloseTo(1, 1e-6)\n"
        + T * 3 + "t.expect(root.Crosshair.InkTank.Fill.Size.Y.Scale).toBeCloseTo(0.62, 1e-6)\n"
        + T * 3 + "t.expect(bottom(root.Crosshair.InkTank.Fill)).toBeCloseTo(1, 1e-6)\n"
        + T * 3 + "t.expect(root.HealthBar.Fill.Size.X.Scale).toBeCloseTo(0.64, 1e-6)\n"
        + T * 3 + "t.expect(left(root.HealthBar.Fill)).toBeCloseTo(0, 1e-6)\n"
        + T * 3 + "store:ApplyAttribute(1, ATTR.SpecialReady, true)\n"
        + T * 3 + "local ready = frame(2)\n"
        + T * 3 + "ready.Dt = 1 -- the bar's smoothing settles in one step\n"
        + T * 3 + "screen:Step(ready)\n"
        + T * 3 + "local after = screen:Inspect()\n"
        + T * 3 + "t.expect(after.Killstreak).toBeCloseTo(1, 1e-6)\n"
        + T * 3 + "t.expect(after.KillstreakText).toBe(\"Ready (F)\")\n"
        + T * 3 + "t.expect(bottom(root.Killstreak.Bar.Fill)).toBeCloseTo(1, 1e-6)\n"
        + T * 3 + "-- the slots' key caps: 1-3 on keyboard, none on touch\n"
        + T * 3 + "t.expect(root.Loadout.Item2Btn.Keycap.Key.Text).toBe(\"2\")\n"
        + T * 3 + "local touch = frame(3)\n"
        + T * 3 + "touch.Device = \"Touch\"\n"
        + T * 3 + "screen:Step(touch)\n"
        + T * 3 + "t.expect(root.Loadout.Item2Btn.Keycap.Visible).toBe(false)\n"
        + T * 3 + "t.expect(screen:Inspect().KillstreakText).toBe(\"Ready!\")\n"
        + T * 3 + "-- the slot column becomes a row at the bottom centre on touch, and a column again on PC\n"
        + T * 3 + "local loadout = root.Loadout\n"
        + T * 3 + "local items = { loadout.Item1Btn, loadout.Item2Btn, loadout.Item3Btn }\n"
        + T * 3 + "t.expect(loadout:FindFirstChildOfClass(\"UIAspectRatioConstraint\").AspectRatio > 1).toBe(true)\n"
        + T * 3 + "t.expect(items[1].Position.Y.Scale).toBeCloseTo(items[3].Position.Y.Scale, 1e-6)\n"
        + T * 3 + "t.expect(items[1].Position.X.Scale < items[2].Position.X.Scale and items[2].Position.X.Scale < items[3].Position.X.Scale).toBe(true)\n"
        + T * 3 + "screen:Step(frame(4))\n"
        + T * 3 + "t.expect(loadout:FindFirstChildOfClass(\"UIAspectRatioConstraint\").AspectRatio < 1).toBe(true)\n"
        + T * 3 + "t.expect(items[1].Position.X.Scale).toBeCloseTo(items[3].Position.X.Scale, 1e-6)\n"
        + T * 3 + "t.expect(items[1].Position.Y.Scale < items[3].Position.Y.Scale).toBe(true)\n"
        + T * 3 + "screen:Destroy()\n"
        + T * 3 + "host:Destroy()\n"
        + T * 2 + "end)\n"
        + "\n"
        + T * 2 + "t.it(\"lists eliminations newest first (no headshot marks), and drops old ones\", function()\n",
    ),
]

TOUCHLAYOUT = [
    (
        "local function layoutFor(size: Vector2, topInset: number?, minimap: Rect?, label: Rect?): (TouchLayout.Layout, number)\n",
        "-- (Group 356) TouchLayout.compute's rule: a label moves the MAP column only when it overlaps the column (the gear\n"
        "-- beside MAP on portrait screens) and starts above the MAP button's bottom; the Group 356 HUD's mode label sits\n"
        "-- top-right, beside the scores, and leaves the column alone.\n"
        "local function sharesColumn(label: Rect, plain: TouchLayout.Layout, size: Vector2, hudScale: number): boolean\n"
        + T + "local gap = TouchConfig.Map.LabelGap * hudScale\n"
        + T + "local settingsGap = TouchConfig.Settings.Gap * hudScale\n"
        + T + "local settingsSize = TouchConfig.Settings.Size * hudScale\n"
        + T + "local map = plain.MapButton\n"
        + T + "local columnMaxX = if size.Y > size.X then map.Max.X + settingsGap + settingsSize else math.max(map.Max.X, map.Min.X + settingsSize)\n"
        + T + "return label.Min.X < columnMaxX + gap and label.Max.X > map.Min.X - gap and label.Min.Y < map.Max.Y + gap\n"
        + "end\n"
        + "\n"
        + "local function layoutFor(size: Vector2, topInset: number?, minimap: Rect?, label: Rect?): (TouchLayout.Layout, number)\n",
    ),
    (
        T * 4 + "local wanted = math.max(plain.MapButton.Min.Y, label.Max.Y + gap)\n"
        + T * 4 + "if math.abs(map.Min.Y - wanted) > 1e-3 or map.Min.Y < label.Max.Y + gap - 1e-3 then\n",
        T * 4 + "local shares = sharesColumn(label, plain, size, hudScale)\n"
        + T * 4 + "local wanted = if shares then math.max(plain.MapButton.Min.Y, label.Max.Y + gap) else plain.MapButton.Min.Y\n"
        + T * 4 + "if math.abs(map.Min.Y - wanted) > 1e-3 or (shares and map.Min.Y < label.Max.Y + gap - 1e-3) then\n",
    ),
    (
        T * 3 + "local plain = layoutFor(window, 0)\n"
        + T * 3 + "local label = labels[sizeKey(window)]\n"
        + T * 3 + "t.expect(plain.MapButton.Min.Y < label.Max.Y + 1).toBe(true)\n"
        + T * 3 + "t.expect(layoutFor(window, 0, nil, label).MapButton.Min.Y > label.Max.Y + 1).toBe(true)\n",
        T * 3 + "local plain, windowScale = layoutFor(window, 0)\n"
        + T * 3 + "local label = labels[sizeKey(window)]\n"
        + T * 3 + "if sharesColumn(label, plain, window, windowScale) then -- a mode label in the MAP column (Groups 307 / 353)\n"
        + T * 4 + "t.expect(plain.MapButton.Min.Y < label.Max.Y + 1).toBe(true)\n"
        + T * 4 + "t.expect(layoutFor(window, 0, nil, label).MapButton.Min.Y > label.Max.Y + 1).toBe(true)\n"
        + T * 3 + "else -- (Group 356) beside the scores: the column stays where it is\n"
        + T * 4 + "t.expect(layoutFor(window, 0, nil, label).MapButton.Min.Y).toBeCloseTo(plain.MapButton.Min.Y, 1e-3)\n"
        + T * 3 + "end\n",
    ),
]

if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    for name, edits in (("HudScreens.spec", HUDSCREENS), ("TouchLayout.spec", TOUCHLAYOUT)):
        source = open(os.path.join(here, "received", name + ".before.lua"), encoding="utf-8").read()
        patched = apply(source, edits)
        out = os.path.join(here, name + ".lua")
        open(out, "w", encoding="utf-8").write(patched)
        data = patched.encode("utf-8")
        print(f"{name}: {len(edits)} edits, {len(data)} bytes, sum32 {checksum(data)}")

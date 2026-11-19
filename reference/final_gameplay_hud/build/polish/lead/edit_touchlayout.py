"""lead/edit_touchlayout.py (2026-10-27, polish build, lead): before/TouchLayout.spec.lua -> lead/TouchLayout.spec.lua.

The full suite after the swap failed two CrossPlatform/TouchLayout cases (INSPECT, and EMOTE / BOARD / MELEE / SLIDE
"x Crosshair" on phones): the spec measures the crosshair with HudGeometry.bounds, which leaves UIScales out, and
CrosshairRig draws in a 200 px root that its RigScale (the Crosshair box's px / 200) shrinks to the box. NewCrossHair's
spread lines sit past that root (+-245 rig px at the shotgun's 1.3 rest), so unscaled they reached the touch buttons;
drawn, they stay within +-85 px of the centre on an iPhone SE. The edit:
  * drawnRig(gui): the copy's rig root sized to the box's width (Scale 1 + a width-dominant square constraint, which
    HudGeometry models; every NewCrossHair part is in Scale of the root, the per-class rig's few Offset parts can only
    measure larger), called in withTouchHud and withLiveTouchHud after the steps;
  * hudTemplates also checks the parked Drafts.GameplayHUDScreen_FinalV1 (the polish's rollback) while a newer Final
    template is live.
"""
import pathlib

here = pathlib.Path(__file__).resolve().parent
src = (here.parent / "before" / "TouchLayout.spec.lua").read_text()


def sub(old: str, new: str) -> None:
    global src
    assert src.count(old) == 1, (src.count(old), old[:80])
    src = src.replace(old, new)


sub(
    "-- as before.\n\nlocal ReplicatedStorage",
    "-- as before.\n"
    "-- (2026-10-27, XP Feed + NewCrossHair; reference/final_gameplay_hud/build/polish/CHANGES.md) the crosshair counts at the\n"
    "-- size the game draws it (drawnRig: HudGeometry leaves CrosshairRig's RigScale out), and the parked FinalV1 (the\n"
    "-- polish's rollback) is checked beside the live FinalV2.\n"
    "\nlocal ReplicatedStorage",
)

sub(
    "		if draft ~= nil and draft:IsA(\"ScreenGui\") and draft:GetAttribute(\"Design\") == pair[2] and liveDesign ~= pair[2] then\n"
    "			table.insert(list, draft)\n"
    "		end\n"
    "	end\n"
    "	return list\n",
    "		if draft ~= nil and draft:IsA(\"ScreenGui\") and draft:GetAttribute(\"Design\") == pair[2] and liveDesign ~= pair[2] then\n"
    "			table.insert(list, draft)\n"
    "		end\n"
    "	end\n"
    "	-- (2026-10-27, polish) the parked FinalV1 (the 10-21 Final HUD: the orange coin line and the per-class rig), the\n"
    "	-- rollback of the live FinalV2 (XP Feed + NewCrossHair)\n"
    "	local parked = if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_FinalV1\") else nil\n"
    "	if parked ~= nil and parked:IsA(\"ScreenGui\") and parked:GetAttribute(\"Design\") == \"Final\" and live ~= nil and live:GetAttribute(\"Version\") ~= \"FinalV1\" then\n"
    "		table.insert(list, parked)\n"
    "	end\n"
    "	return list\n",
)

sub(
    "--[[\n\t(2026-10-10, gun inspect) Calls `body` with the designer HUD as touch lays it out",
    "-- (2026-10-27, polish) The crosshair as the game draws it. CrosshairRig lays its parts out in a 200 px root that its\n"
    "-- RigScale (the Crosshair box's px / 200) shrinks to the box; HudGeometry leaves UIScales out, so the copy's root is\n"
    "-- sized to the box's width instead (the rig's parts are in Scale of the root; the per-class rig's few Offset parts can\n"
    "-- only measure larger). NewCrossHair's spread lines sit past the 200 px root (+-245 rig px at the shotgun's rest):\n"
    "-- measured unscaled they reached INSPECT and the touch buttons on phones, while drawn they stay within +-85 px of the\n"
    "-- centre of an iPhone SE.\n"
    "local function drawnRig(gui: Instance)\n"
    "	local screen = gui:FindFirstChild(\"Screen\")\n"
    "	local crosshair = if screen ~= nil then screen:FindFirstChild(\"Crosshair\") else nil\n"
    "	local root = if crosshair ~= nil then crosshair:FindFirstChild(\"CrosshairRig\") else nil\n"
    "	if root == nil or not root:IsA(\"GuiObject\") then\n"
    "		return\n"
    "	end\n"
    "	root.Size = UDim2.fromScale(1, 1)\n"
    "	local square = Instance.new(\"UIAspectRatioConstraint\")\n"
    "	square.AspectRatio = 1\n"
    "	square.AspectType = Enum.AspectType.ScaleWithParentSize\n"
    "	square.DominantAxis = Enum.DominantAxis.Width\n"
    "	square.Parent = root\n"
    "end\n"
    "\n"
    "--[[\n\t(2026-10-10, gun inspect) Calls `body` with the designer HUD as touch lays it out",
)

sub(
    "	local final: any = if isFinal then stepFinal(gui, store, screen) else nil\n"
    "	local root = gui:FindFirstChild(\"Screen\")\n",
    "	local final: any = if isFinal then stepFinal(gui, store, screen) else nil\n"
    "	drawnRig(gui) -- (2026-10-27, polish) the rig at its drawn size\n"
    "	local root = gui:FindFirstChild(\"Screen\")\n",
)

sub(
    "		end\n"
    "		local root = gui:FindFirstChild(\"Screen\")\n"
    "		local found = if root ~= nil then root:FindFirstChild(\"Minimap\") else nil\n",
    "		end\n"
    "		drawnRig(gui) -- (2026-10-27, polish) the rig at its drawn size\n"
    "		local root = gui:FindFirstChild(\"Screen\")\n"
    "		local found = if root ~= nil then root:FindFirstChild(\"Minimap\") else nil\n",
)

out = here / "TouchLayout.spec.lua"
out.write_text(src)
data = out.read_bytes()
h = 0
for c in data:
    h = (h * 31 + c) % 4294967296
print(out.name, len(data), h)

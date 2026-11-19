"""tools/edit_combattext_v3.py (2026-10-28, hit markers, live check of the second pass): v2/after/CombatTextScreen.lua ->
v3/after/CombatTextScreen.lua.
The live check (01:55Z) found every Ink number drawn 58 px below its spot. screenPoint used WorldToViewportPoint (the
window's top = 0), but the frames are placed against holder.AbsolutePosition, which leaves out the top-bar inset
(GuiService:GetGuiInset() = 0, 58 in Studio Play and on desktop), even in this IgnoreGuiInset ScreenGui. Edit has no
inset (0, 0), so the specs passed. Changes:
- screenPoint takes CombatTextScreen.guiInset() off (the numbers, the no-position fallback and the shards);
- CombatTextScreen.guiInset(): the inset, which a spec can swap;
- shoulderPlace's fits() measures the screen's edges in the same space; the docstrings and the header say so;
- (second push) alignNumber: an Ink number's digits hug the shoulder (right-aligned on the left side); Classic keeps the
  template's alignment (Number.Align);
- (third push) the splat's number stays where the splat landed: OnHit pins the chest it located, Step stops locating.
The Classic look's own projection (stepNumber) is left as it was, so the rollback draws exactly as before.
The live file is v2/after (78979 / 575672946).
"""
import pathlib
here = pathlib.Path(__file__).resolve().parent.parent
src = (here / "v2" / "after" / "CombatTextScreen.lua").read_text()

def sub(old, new, count=1):
    global src
    n = src.count(old)
    assert n == count, (n, old[:90])
    src = src.replace(old, new)

sub("""	                  shards burst from the enemy's chest (a headshot's from its head).
""", """	                  shards burst from the enemy's chest (a headshot's from its head).
	                  (2026-10-28, live check) Every Ink spot is in the holder's pixel space: screenPoint takes off
	                  the top-bar inset AbsolutePosition leaves out (before, the numbers and shards drew 58 px low),
	                  and the digits hug the shoulder (alignNumber: right-aligned on the left side).
""")

sub("""local TextService = game:GetService("TextService")
""", """local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
""")

sub("""-- (2026-10-28) a world point on screen (viewport px), else nil; without a point, the screen's centre
local function screenPoint(world: Vector3?, camera: Camera?): Vector2?
	if camera == nil then
		return nil
	end
	if world == nil then
		return camera.ViewportSize / 2
	end
	local projected, onScreen = camera:WorldToViewportPoint(world :: Vector3)
	if onScreen and projected.Z > 0 then
		return Vector2.new(projected.X, projected.Y)
	end
	return nil
end
""", """-- (2026-10-28, live check) the top-left inset GuiObject.AbsolutePosition leaves out, even in an IgnoreGuiInset
-- ScreenGui (the top bar: 0, 58 in Studio Play and on desktop; 0, 0 in Edit); a spec may swap it
function CombatTextScreen.guiInset(): Vector2
	return (GuiService:GetGuiInset())
end

-- (2026-10-28) a world point on screen, else nil; without a point, the screen's centre. (Live check) In the holder's
-- pixel space: WorldToViewportPoint counts from the window's top, so the inset comes off (without it every Ink number
-- and shard drew the inset's height below its spot)
local function screenPoint(world: Vector3?, camera: Camera?): Vector2?
	if camera == nil then
		return nil
	end
	local inset = CombatTextScreen.guiInset()
	if world == nil then
		return camera.ViewportSize / 2 - inset
	end
	local projected, onScreen = camera:WorldToViewportPoint(world :: Vector3)
	if onScreen and projected.Z > 0 then
		return Vector2.new(projected.X, projected.Y) - inset
	end
	return nil
end
""")

sub("""	shoulder is off it) the other side is used. Returns the box's centre (viewport px) and the side used; nil when
	neither shoulder is on screen.
""", """	shoulder is off it) the other side is used. Returns the box's centre (in the holder's px like screenPoint: the
	viewport less the GUI inset) and the side used; nil when neither shoulder is on screen.
""")

sub("""	local view = camera.ViewportSize
	local function box(which: string): Vector2?
""", """	local view = camera.ViewportSize
	local inset = CombatTextScreen.guiInset() -- the screen's edges in screenPoint's space
	local function box(which: string): Vector2?
""")

sub("""	local function fits(centre: Vector2?): boolean
		return centre ~= nil and (centre :: Vector2).X - width / 2 >= 0 and (centre :: Vector2).X + width / 2 <= view.X
	end
""", """	local function fits(centre: Vector2?): boolean
		if centre == nil then
			return false
		end
		local x = (centre :: Vector2).X
		return x - width / 2 >= -inset.X and x + width / 2 <= view.X - inset.X
	end
""")

# (second push, 02:06Z) the frame is a little wider than the digits (setNumberText: Width per character) and InkHit's
# labels are left-aligned, so a short total beside the screen-left shoulder floated ~12 px (20 px at 1080p) off it
sub("""	Chest: Vector3?, -- (second pass) where the enemy's chest was last seen: the number stays there once its puppet goes
""", """	Chest: Vector3?, -- (second pass) where the enemy's chest was last seen: the number stays there once its puppet goes
	Align: Enum.TextXAlignment, -- (2026-10-28, live check) the template's label alignment (Classic keeps it)
""")

sub("""	frame.Parent = holder
	local number: Number = {
		Frame = frame,
		Text = Ui.textLabel(frame),
""", """	frame.Parent = holder
	local label = Ui.textLabel(frame)
	local number: Number = {
		Frame = frame,
		Text = label,
""")

sub("""		Side = "Left",
		Chest = nil,
	}
""", """		Side = "Left",
		Chest = nil,
		Align = if label ~= nil then label.TextXAlignment else Enum.TextXAlignment.Center,
	}
""")

sub("""		number.Frame.Size = UDim2.new(info.Width * math.max(#text, 2), 0, number.Height.Scale, number.Height.Offset)
	end
end
""", """		number.Frame.Size = UDim2.new(info.Width * math.max(#text, 2), 0, number.Height.Scale, number.Height.Offset)
	end
end

-- (2026-10-28, live check) a number's digits flush against one edge of its frame (Text and Shadow). The frame is a
-- little wider than the digits (Width per character), so an Ink number beside the screen-left shoulder goes
-- right-aligned: a short total no longer floats away from the shoulder
local function alignNumber(number: Number, alignment: Enum.TextXAlignment)
	local text = number.Text
	if text == nil or text.TextXAlignment == alignment then
		return
	end
	for _, label in number.Frame:GetDescendants() do
		if label:IsA("TextLabel") then
			label.TextXAlignment = alignment
		end
	end
end
""")

sub("""		number.Side = "Left"
	end
	if centre == nil then
""", """		number.Side = "Left"
	end
	-- (live check) the digits hug the shoulder (the inner edge)
	alignNumber(number, if number.Side == "Right" then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right)
	if centre == nil then
""")

sub("""	number.Scale.Scale = if UiFx.IsReducedMotion() then 1 else scale
	fade(number.Faders, 1 - alpha)
end
""", """	number.Scale.Scale = if UiFx.IsReducedMotion() then 1 else scale
	alignNumber(number, number.Align) -- (2026-10-28, live check) the template's, should an Ink number have changed it
	fade(number.Faders, 1 - alpha)
end
""")

# (third push, 02:18Z) the frozen live check drew the splat's number beside the bot after it had respawned across the map:
# the number only kept its last chest once the puppet was gone. Real time (HUD running) the puppet stayed put for the
# number's whole life (chest moved <= 2.6 px, the server root 0 for 1.55 s), so this is for robustness and faithful
# captures: the splatting hit pins the chest it located (the shards' origin), and Step stops locating a splatted enemy
sub("""		local kind = if killed then "Kill" elseif zone == "Head" then "Head" else "Body"
		spawnShards(self, shardOrigin(self, victimId, kind, world), kind, now)
		return
""", """		local kind = if killed then "Kill" elseif zone == "Head" then "Head" else "Body"
		local origin = shardOrigin(self, victimId, kind, world)
		spawnShards(self, origin, kind, now)
		if killed and self._shardFrom == "Chest" then
			number.Chest = origin -- (live check) the splat's spot: its number stays here whatever the puppet does next
		end
		return
""")

sub("""	local chest: Vector3? = nil
	local locate = self._locate
	if locate ~= nil and number.VictimId ~= nil then
""", """	local chest: Vector3? = nil
	local locate = self._locate
	-- (2026-10-28, live check) a splatted enemy's number stays where the splat landed (OnHit pins number.Chest): its
	-- puppet may move on (a frozen live check showed the number following the bot to its respawn)
	if locate ~= nil and number.VictimId ~= nil and not (number.Killed and number.Chest ~= nil) then
""")

out = here / "v3" / "after" / "CombatTextScreen.lua"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(src)
print("wrote", out, len(src.encode()))

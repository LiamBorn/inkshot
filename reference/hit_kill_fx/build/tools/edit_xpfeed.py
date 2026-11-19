"""tools/edit_xpfeed.py (2026-10-28, hit markers + kill streak): pull/XPFeed.lua -> after/XPFeed.lua.
XP10, the kill streak: a Kill line (Kind "Splat") gets the reference video's light streak as goo: the line template's
Streak (the goo smear picture in your ink) + StreakCore (its white glossy core) splat in behind the whole line, throw
droplets off both ends, hold, then dry away. Switch: the feed's KillStreak attribute (false = off); GooFx off = off.
"""
import pathlib
here = pathlib.Path(__file__).resolve().parent.parent
src = (here / "pull" / "XPFeed.lua").read_text()

def sub(old, new, count=1):
    global src
    n = src.count(old)
    assert n == count, (n, old[:90])
    src = src.replace(old, new)

sub("""	  XP9  hidden while the big map is open; phones (frame.Device "Touch", Screen PhoneLayout not false): the newest
	       TouchMaxLines (2) lines, the whole feed TouchDY design px higher (riding up with the touch ability row)
""", """	  XP9  hidden while the big map is open; phones (frame.Device "Touch", Screen PhoneLayout not false): the newest
	       TouchMaxLines (2) lines, the whole feed TouchDY design px higher (riding up with the touch ability row)
	  XP10 (2026-10-28, the user: "Make the Kill Feed when an enemy gets eliminated have a similar effect like the video
	       reference, but make sure to keep it like an ink splat/gooey splat"; reference/hit_kill_fx, record
	       build/CHANGES.md) the kill streak: a Kill line gets the reference's light streak as goo. Templates.Line.Streak
	       (a goo smear in your ink) + StreakCore (its white glossy core) splat in behind the whole line (x0.3 -> 1.12 -> 1
	       wide, x1.5 -> 0.86 -> 1 high in 0.24 s), throwing StreakDrops droplets off each end; they hold, then dry away
	       from StreakDryAt (the core first; all gone by 0.62 s). Off with the feed's KillStreak = false (or GooFx off).
""")

sub("""XPFeed.CoinDY = -4 -- the flying coins leave 4 px above the line's centre, on its number (the preview's)
""", """XPFeed.CoinDY = -4 -- the flying coins leave 4 px above the line's centre, on its number (the preview's)
-- (2026-10-28, XP10) the kill streak behind a Kill line (s, design px)
XPFeed.StreakIn = 0.14 -- the splat in: wide x0.3 -> 1.12 (outBack), high x1.5 -> 0.86
XPFeed.StreakSettle = 0.1 -- then to x1 both ways
XPFeed.StreakDryAt = 0.3 -- it dries from here: thinner (to x0.3 high), a little wider, fading out
XPFeed.StreakDryTime = 0.32
XPFeed.StreakCoreTime = 0.18 -- the white core fades first
XPFeed.StreakWide = 1.18 -- its width: the line's x this + StreakPad
XPFeed.StreakPad = 28
XPFeed.StreakHigh = 1.5 -- its height: the line's x this
XPFeed.StreakDrops = 3 -- droplets off each end
""")

# the pure pose, beside the other pure helpers (after wordsFor's neighbour textWidth is defined: place before markup)
sub("""local function markup(pre: string, num: string, post: string, color: string?, size: number?): string
""", """-- (2026-10-28, XP10) the kill streak's pose `a` s after its line shows: its width and height factors, its alpha and
-- its white core's alpha (both 0 before it shows and once it has dried)
function XPFeed.streakPose(a: number): (number, number, number, number)
	if a < 0 then
		return 0.3, 1.5, 0, 0
	end
	local sx, sy
	if a < XPFeed.StreakIn then
		local u = a / XPFeed.StreakIn
		sx = lerp(0.3, 1.12, outBack(u, 1.4))
		sy = lerp(1.5, 0.86, outCubic(u))
	else
		local u = outCubic(u01(a - XPFeed.StreakIn, XPFeed.StreakSettle))
		sx = lerp(1.12, 1, u)
		sy = lerp(0.86, 1, u)
	end
	local alpha = u01(a, 0.04)
	local core = alpha
	local dry = a - XPFeed.StreakDryAt
	if dry > 0 then
		local du = u01(dry, XPFeed.StreakDryTime)
		alpha *= 1 - du * du
		sy *= lerp(1, 0.3, outCubic(du))
		sx *= lerp(1, 1.06, du)
		core *= 1 - outCubic(u01(dry, XPFeed.StreakCoreTime))
	end
	return sx, sy, alpha, core
end

local function markup(pre: string, num: string, post: string, color: string?, size: number?): string
""")

# looks: the streak's authored transparencies, read at rest like the others
sub("""	looks.Blot = image(p.Blot, 0)
	looks.Rim = image(p.Rim, 0)
""", """	looks.Blot = image(p.Blot, 0)
	looks.Rim = image(p.Rim, 0)
	looks.Streak = image(p.Streak, 0.06) -- (XP10)
	looks.StreakCore = image(p.StreakCore, 0.3)
""")

sub("""	local blot = line:FindFirstChild("Blot")
	local rim = line:FindFirstChild("BlotRim")
	local shadow = (words :: Instance):FindFirstChild("Shadow")
""", """	local blot = line:FindFirstChild("Blot")
	local rim = line:FindFirstChild("BlotRim")
	local streak = line:FindFirstChild("Streak") -- (XP10) the kill streak's parts, when the template has them
	local streakCore = line:FindFirstChild("StreakCore")
	local shadow = (words :: Instance):FindFirstChild("Shadow")
""")

sub("""			Blot = if blot ~= nil and blot:IsA("ImageLabel") then blot else nil,
			Rim = if rim ~= nil and rim:IsA("ImageLabel") then rim else nil,
		},
""", """			Blot = if blot ~= nil and blot:IsA("ImageLabel") then blot else nil,
			Rim = if rim ~= nil and rim:IsA("ImageLabel") then rim else nil,
			Streak = if streak ~= nil and streak:IsA("ImageLabel") then streak else nil,
			StreakCore = if streakCore ~= nil and streakCore:IsA("ImageLabel") then streakCore else nil,
		},
""")

sub("""		_looks = { Blot = 0, Rim = 0, Icon = 0, Text = 0, TextStroke = 0.72, Shade = 0.58, ShadeStroke = 0.58 },
""", """		_looks = { Blot = 0, Rim = 0, Icon = 0, Text = 0, TextStroke = 0.72, Shade = 0.58, ShadeStroke = 0.58, Streak = 0.06, StreakCore = 0.3 },
""")

sub("""		_gooFx = true,
	}, XPFeed)
""", """		_gooFx = true,
		-- (XP10) the kill streak: the template has its Streak and the feed doesn't switch it off
		_streakOn = streak ~= nil and streak:IsA("ImageLabel") and feed:GetAttribute("KillStreak") ~= false,
	}, XPFeed)
""")

# newLine: a Kill line keeps (and inks) its streak; other lines drop theirs
sub("""	if rim ~= nil and rim:IsA("ImageLabel") then
		rim.Visible = false
	else
		rim = nil
	end
	local pre, num, post, word = XPFeed.wordsFor(entry.Kind, entry.Amount, entry.Label)
""", """	if rim ~= nil and rim:IsA("ImageLabel") then
		rim.Visible = false
	else
		rim = nil
	end
	-- (XP10) a Kill line's streak in your ink under its white core; other lines drop theirs
	local withStreak = entry.Kind == "Splat" and self._streakOn
	local streak: ImageLabel? = nil
	local core: ImageLabel? = nil
	for _, name in { "Streak", "StreakCore" } do
		local part = gui:FindFirstChild(name)
		if part ~= nil and part:IsA("ImageLabel") then
			part.Visible = false
			if not withStreak then
				part:Destroy()
			elseif name == "Streak" then
				part.ImageColor3 = ink
				streak = part
			else
				core = part
			end
		end
	end
	local pre, num, post, word = XPFeed.wordsFor(entry.Kind, entry.Amount, entry.Label)
""")

sub("""		Blot = blot,
		Rim = rim,
		Alpha = 0,
""", """		Blot = blot,
		Rim = rim,
		Streak = streak, -- (XP10)
		Core = core,
		StreakSprayed = false,
		Alpha = 0,
""")

# drawLine: the streak, after the blot
sub("""	view.Blot = blotAlpha
	view.BlotScale = bs * ds
""", """	view.Blot = blotAlpha
	view.BlotScale = bs * ds
	-- (XP10) the kill streak: the reference's light streak as goo, behind the whole line
	local streak, core = line.Streak :: ImageLabel?, line.Core :: ImageLabel?
	if streak ~= nil then
		local sx, sy, sa, ca = XPFeed.streakPose(a)
		local on = self._gooFx and sa * alpha > 0.002
		local coreOn = on and core ~= nil and ca * alpha > 0.002
		setVisible(streak, on)
		setVisible(core, coreOn)
		local full = w * XPFeed.StreakWide + XPFeed.StreakPad
		if on then
			local sw, shh = full * sx, lh * XPFeed.StreakHigh * sy
			place(streak, w / 2, lh / 2, sw, shh, w, lh)
			fadeImage(streak, sa * alpha, looks.Streak)
			if coreOn then
				place(core, w / 2, lh * 0.46, sw * 0.9, shh * 0.42, w, lh)
				fadeImage(core, ca * alpha, looks.StreakCore)
			end
			if not line.StreakSprayed and a >= 0.02 then
				line.StreakSprayed = true
				local half = full / 2 - 8
				local drops = { dist = { 1.1, 1.8 }, size = { 3, 6 }, radius = 9, gravity = 480, hold = 0.12 }
				self._fx:Spray(self._x - half - box.X, cy - box.Y, XPFeed.StreakDrops, line.Ink, drops, line.At + 0.02)
				self._fx:Spray(self._x + half - box.X, cy - box.Y, XPFeed.StreakDrops, line.Ink, drops, line.At + 0.02)
			end
		end
		view.Streak = if on then sa * alpha else 0
		view.StreakCore = if coreOn then ca * alpha else 0
		view.StreakWide = sx
		view.StreakHigh = sy
	end
""")

sub("""		GooFx = s._gooFx,
		Fx = #s._fx.Items,
""", """		GooFx = s._gooFx,
		KillStreak = s._streakOn, -- (XP10)
		Fx = #s._fx.Items,
""")

out = here / "after" / "XPFeed.lua"
out.write_text(src)
b = out.read_bytes(); h = 0
for c in b: h = (h * 31 + c) % 4294967296
print("after/XPFeed.lua", len(b), h)

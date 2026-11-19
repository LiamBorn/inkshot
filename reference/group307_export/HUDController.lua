-- HUDController — animation layer for the "NightkillerYT X LiamBorn" HUD.
-- Motion is ported from the INKWAVE web HUD (github.com/jaydendavisnc/inkwave, styles/hud.css + ui.css,
-- src/ui/hud.js): same durations, delays, staggers and cubic-bezier curves.
--
--   local HUD = require(player.PlayerGui["NightkillerYT X LiamBorn"].HUDController)
--   HUD.Intro()                    HUD entrance
--   HUD.SetTimer(59)               tick (purple at <=60s, red + bump at <=10s)
--   HUD.SetScore("A", 16)          team score pill count-up + bump
--   HUD.Splat(3, 6) / HUD.Respawn(3)
--   HUD.SetReady(3, true)          roster badge special-ready flash + glow
--   HUD.Feed("LiamBorn", "NightKillerYT")
--   HUD.AddPoints(2)               "+2p" pop
--   HUD.SetSpecial(0.5) / HUD.UseSpecial(6)
--   HUD.SetInk(0.4)  HUD.Hit(dmg)  HUD.Kill()   hit ticks (combo), kill ticks + ring
--   HUD.UseCharge(1) / HUD.RefillCharge(1)
--   HUD.PressKey(HUD.Get("Emotes/Emote1/Key"))
--   HUD.SetTeamColors(Color3, Color3)
--   HUD.Animate(obj, keyframes, duration, opts) / HUD.To(obj, props, duration, ease, delay)
--     virtual props: scale, rot, x, y (1920x1080 design px), alpha (0..1, whole subtree)
--     plus any Color3 / number / UDim2 property (ImageColor3, TextColor3, Size, ...)

local RunService = game:GetService("RunService")

local gui = script.Parent
local root = gui:WaitForChild("HUD")

local HUD = {}

---------------------------------------------------------------------------
-- cubic-bezier easing (CSS semantics)
---------------------------------------------------------------------------
local function bezier(x1, y1, x2, y2)
	local function sample(a1, a2, t)
		local u = 1 - t
		return 3 * u * u * t * a1 + 3 * u * t * t * a2 + t * t * t
	end
	local function slope(a1, a2, t)
		local u = 1 - t
		return 3 * u * u * a1 + 6 * u * t * (a2 - a1) + 3 * t * t * (1 - a2)
	end
	return function(x)
		if x <= 0 then return 0 elseif x >= 1 then return 1 end
		local t = x
		for _ = 1, 8 do
			local err = sample(x1, x2, t) - x
			if math.abs(err) < 1e-5 then break end
			local d = slope(x1, x2, t)
			if math.abs(d) < 1e-6 then break end
			t -= err / d
		end
		if t < 0 or t > 1 or math.abs(sample(x1, x2, t) - x) > 1e-3 then
			local lo, hi = 0, 1
			t = x
			for _ = 1, 30 do
				if sample(x1, x2, t) < x then lo = t else hi = t end
				t = (lo + hi) / 2
			end
		end
		return sample(y1, y2, t)
	end
end

local EASE = {
	linear = function(x) return x end,
	ease = bezier(0.25, 0.1, 0.25, 1),
	easeOut = bezier(0, 0, 0.58, 1),
	easeIn = bezier(0.42, 0, 1, 1),
	easeInOut = bezier(0.42, 0, 0.58, 1),
	spring = bezier(0.34, 1.56, 0.64, 1), -- --spring
	spring2 = bezier(0.26, 1.9, 0.5, 1), -- --spring2
	out = bezier(0.22, 1, 0.36, 1), -- --out
	inn = bezier(0.6, 0, 0.8, 0.25), -- --in
	bump = bezier(0.34, 1.8, 0.64, 1), -- BUMP (hud.js)
	bump2 = bezier(0.34, 1.9, 0.64, 1), -- special ready
	exit = bezier(0.5, 0, 0.75, 0), -- feed expire
}
HUD.Ease = EASE

local function ease(e)
	if type(e) == "function" then return e end
	return EASE[e or "linear"] or EASE.linear
end

---------------------------------------------------------------------------
-- per-object virtual state (scale / rot / x / y / alpha)
---------------------------------------------------------------------------
local VIRTUAL = {scale = 1, rot = 0, x = 0, y = 0, alpha = 1}
-- Strong tables on purpose: Instance keys in weak tables get collected while the Instance is
-- still alive, which made rest values get re-captured mid-animation (stuck alpha / size drift).
-- Entries are dropped when the object leaves the HUD (see DescendantRemoving below).
local state = {}

local function st(obj)
	local s = state[obj]
	if not s then
		s = {Size = obj.Size, Position = obj.Position, Rotation = obj.Rotation,
			scale = 1, rot = 0, x = 0, y = 0, alpha = 1}
		state[obj] = s
	end
	return s
end

local function applyTransform(obj, s)
	local sz = s.Size
	obj.Size = UDim2.new(sz.X.Scale * s.scale, sz.X.Offset * s.scale, sz.Y.Scale * s.scale, sz.Y.Offset * s.scale)
	local p = obj.Parent
	local pw = p and p:GetAttribute("DW") or 1920
	local ph = p and p:GetAttribute("DH") or 1080
	obj.Position = s.Position + UDim2.fromScale(s.x / pw, s.y / ph)
	obj.Rotation = s.Rotation + s.rot
end

-- alpha multiplies down the tree: effective = product of every animated ancestor's alpha
local TPROPS = {
	Frame = {"BackgroundTransparency"},
	ImageLabel = {"BackgroundTransparency", "ImageTransparency"},
	TextLabel = {"BackgroundTransparency", "TextTransparency"},
	UIStroke = {"Transparency"},
}
local baseT = {}

local function effAlpha(inst)
	local a, n = 1, inst
	while n and n ~= gui do
		local s = state[n]
		if s then a *= s.alpha end
		n = n.Parent
	end
	return a
end

local function applyAlpha(obj)
	local list = obj:GetDescendants()
	table.insert(list, obj)
	for _, d in ipairs(list) do
		local props = TPROPS[d.ClassName]
		if props then
			local b = baseT[d]
			if not b then
				b = {}
				for _, p in ipairs(props) do b[p] = d[p] end
				baseT[d] = b
			end
			local a = effAlpha(d)
			for _, p in ipairs(props) do d[p] = 1 - (1 - b[p]) * a end
		end
	end
end

local function lerp(a, b, t)
	local ty = typeof(a)
	if ty == "number" then return a + (b - a) * t
	elseif ty == "Color3" or ty == "UDim2" or ty == "Vector2" then return a:Lerp(b, t)
	end
	return t < 1 and a or b
end

local function current(obj, p)
	if VIRTUAL[p] ~= nil then return st(obj)[p] end
	return obj[p]
end

local function restValue(obj, p)
	if VIRTUAL[p] ~= nil then return VIRTUAL[p] end
	return obj[p]
end

---------------------------------------------------------------------------
-- animation runner
---------------------------------------------------------------------------
local anims = {}
local owners = {} -- owners[obj][prop] = anim

root.DescendantRemoving:Connect(function(d)
	state[d], baseT[d], owners[d] = nil, nil, nil
end)

local function claim(anim, obj, p)
	local o = owners[obj]
	if not o then o = {}; owners[obj] = o end
	local prev = o[p]
	if prev and prev ~= anim then prev.tracks[p] = nil end
	o[p] = anim
end

local function release(anim)
	local o = anim.obj and owners[anim.obj]
	if o then
		for p, a in pairs(o) do if a == anim then o[p] = nil end end
	end
end

local function evalTrack(tr, tau)
	local pts = tr
	if tau <= pts[1].t then return pts[1].v end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		if tau <= b.t then
			local span = b.t - a.t
			local u = span > 0 and (tau - a.t) / span or 1
			return lerp(a.v, b.v, a.ease(u))
		end
	end
	return pts[#pts].v
end

local function step(anim, tau)
	local obj = anim.obj
	if anim.fn then anim.fn(anim.fnEase(tau)) return end
	if not obj or not obj.Parent then return end
	local s, dirtyT, dirtyA = st(obj), false, false
	for p, tr in pairs(anim.tracks) do
		local v = evalTrack(tr, tau)
		if VIRTUAL[p] ~= nil then
			s[p] = v
			if p == "alpha" then dirtyA = true else dirtyT = true end
		else
			obj[p] = v
		end
	end
	if dirtyT then applyTransform(obj, s) end
	if dirtyA then applyAlpha(obj) end
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for i = #anims, 1, -1 do
		local a = anims[i]
		local el = now - a.start - a.delay
		local tau, done
		if el < 0 then
			tau = 0
		elseif a.loop then
			tau = (el % a.dur) / a.dur
		else
			tau = math.min(el / a.dur, 1)
			done = el >= a.dur
		end
		if el >= 0 or a.fillBackwards then
			local ok, err = pcall(step, a, tau)
			if not ok then
				a.cancelled = true
				warn("[HUDController] animation stopped: " .. tostring(err))
			end
		end
		if not a.fn and next(a.tracks) == nil then a.cancelled = true end
		if done or a.cancelled then
			table.remove(anims, i)
			release(a)
			if a.onDone and not a.cancelled then task.spawn(a.onDone) end
		end
	end
end)

-- keyframes = { {t = 0, scale = .5, alpha = 0}, {t = .6, alpha = 1, ease = "out"}, ... }
-- Missing 0 / 1 keyframes resolve to the rest value (CSS from{} / to{} behaviour).
-- opts: ease (segment easing), delay, loop, onDone, fill (apply frame 0 during delay, default true)
function HUD.Animate(obj, frames, dur, opts)
	opts = opts or {}
	local defaultEase = ease(opts.ease)
	local anim = {obj = obj, tracks = {}, dur = math.max(dur, 1e-3), delay = opts.delay or 0,
		loop = opts.loop, onDone = opts.onDone, start = os.clock(), fillBackwards = opts.fill ~= false}
	local props = {}
	for _, f in ipairs(frames) do
		for k in pairs(f) do if k ~= "t" and k ~= "ease" then props[k] = true end end
	end
	for p in pairs(props) do
		local pts = {}
		for _, f in ipairs(frames) do
			if f[p] ~= nil then table.insert(pts, {t = f.t, v = f[p], ease = f.ease and ease(f.ease) or defaultEase}) end
		end
		table.sort(pts, function(a, b) return a.t < b.t end)
		if pts[1].t > 0 then table.insert(pts, 1, {t = 0, v = restValue(obj, p), ease = defaultEase}) end
		if pts[#pts].t < 1 then table.insert(pts, {t = 1, v = restValue(obj, p), ease = defaultEase}) end
		-- a keyframe's easing applies to the segment that follows it
		for i = 1, #pts do
			local src
			for _, f in ipairs(frames) do if f.t == pts[i].t and f[p] ~= nil then src = f end end
			pts[i].ease = (src and src.ease) and ease(src.ease) or defaultEase
		end
		anim.tracks[p] = pts
		claim(anim, obj, p)
	end
	table.insert(anims, anim)
	if anim.fillBackwards then step(anim, 0) end
	return anim
end

-- CSS-transition style: from current values to props.
function HUD.To(obj, props, dur, e, delay, onDone)
	local frames = {{t = 0}, {t = 1}}
	for p, v in pairs(props) do
		frames[1][p] = current(obj, p)
		frames[2][p] = v
	end
	return HUD.Animate(obj, frames, dur, {ease = e, delay = delay, onDone = onDone, fill = false})
end

-- Generic timed callback: fn(easedProgress) every frame.
function HUD.Run(dur, e, fn, delay, onDone)
	local anim = {tracks = {}, dur = math.max(dur, 1e-3), delay = delay or 0, start = os.clock(),
		fn = fn, fnEase = ease(e), onDone = onDone}
	table.insert(anims, anim)
	return anim
end

function HUD.Cancel(anim)
	if anim then anim.cancelled = true end
end

-- Stop every animation on obj and optionally snap back to rest.
function HUD.Stop(obj, snap)
	local o = owners[obj]
	if o then
		for p, a in pairs(o) do a.tracks[p] = nil end
		owners[obj] = nil
	end
	if snap then HUD.Set(obj, {scale = 1, rot = 0, x = 0, y = 0}) end
end

function HUD.Set(obj, props)
	local s, dirtyT, dirtyA = st(obj), false, false
	for p, v in pairs(props) do
		if VIRTUAL[p] ~= nil then
			s[p] = v
			if p == "alpha" then dirtyA = true else dirtyT = true end
		else
			obj[p] = v
		end
	end
	if dirtyT then applyTransform(obj, s) end
	if dirtyA then applyAlpha(obj) end
end

---------------------------------------------------------------------------
-- lookup helpers
---------------------------------------------------------------------------
function HUD.Get(path)
	local node = root
	for part in string.gmatch(path, "[^/]+") do node = node:WaitForChild(part) end
	return node
end

function HUD.SetText(container, value)
	for _, n in ipairs({"Text", "Shadow"}) do
		local l = container:FindFirstChild(n)
		if l then l.Text = tostring(value) end
	end
end

function HUD.SetTextColor(container, color, time)
	local l = container:FindFirstChild("Text")
	if not l then return end
	if time then HUD.To(l, {TextColor3 = color}, time, "ease") else l.TextColor3 = color end
end

function HUD.Tint(obj, color, time)
	local prop = obj:IsA("ImageLabel") and "ImageColor3" or "BackgroundColor3"
	if time then return HUD.To(obj, {[prop] = color}, time, "ease") end
	obj[prop] = color
end

-- u = 1% of the 1920 design width (inkwave's --u)
local U = 19.2

local function bumpText(container, from)
	HUD.Animate(container, {{t = 0, scale = from or 1.3, rot = -4}}, 0.32, {ease = "bump"})
end

---------------------------------------------------------------------------
-- nodes
---------------------------------------------------------------------------
local G = {
	ModeTitle = root:WaitForChild("ModeTitle"),
	TopBar = root:WaitForChild("TopBar"),
	Badges = root:WaitForChild("PlayerBadges"),
	Feed = root:WaitForChild("PlayerList"),
	Emotes = root:WaitForChild("Emotes"),
	Keybinds = root:WaitForChild("Keybinds"),
	Arrow = root:WaitForChild("DirectionArrow"),
	Reticle = root:WaitForChild("Reticle"),
	Abilities = root:WaitForChild("Abilities"),
}
HUD.Groups = G

local teamColor = {A = Color3.new(1, 1, 1), B = Color3.new(1, 1, 1)}
local DEAD_FILL = Color3.fromRGB(74, 68, 88) -- #4a4458

local function slotTeam(i) return i <= 5 and "A" or "B" end

-- prime base state for everything we animate before anything moves
for _, d in ipairs(root:GetDescendants()) do
	if d:IsA("GuiObject") then st(d) end
end
for _, g in pairs(G) do st(g) end

-- templates (captured before any alpha is applied)
local pointsTemplate = G.Reticle:WaitForChild("Points")
pointsTemplate.Visible = false
local feedTemplate = G.Feed:WaitForChild("Row1"):Clone()

-- splat overlays start hidden
for i = 1, 10 do
	local dead = G.Badges:WaitForChild("Slot" .. i):WaitForChild("Dead")
	dead.Visible = true
	for _, n in ipairs({"X", "Count", "Ring"}) do HUD.Set(dead[n], {alpha = 0}) end
end

---------------------------------------------------------------------------
-- entrance (setVisible(true) -> .is-enter)
---------------------------------------------------------------------------
local feedRows = {}

function HUD.Intro()
	local drop = function(obj, delay, dur, e)
		HUD.Animate(obj, {{t = 0, alpha = 0, y = -6 * U}}, dur or 0.7, {ease = e or "spring", delay = delay})
	end
	local slide = function(obj, delay, dx)
		HUD.Animate(obj, {{t = 0, alpha = 0, x = dx}}, 0.7, {ease = "spring", delay = delay})
	end
	local pop = function(obj, delay, dur, e)
		HUD.Animate(obj, {{t = 0, alpha = 0, scale = 0.4}}, dur, {ease = e, delay = delay})
	end
	local inUp = function(obj, delay)
		HUD.Animate(obj, {{t = 0, alpha = 0, y = 3.2 * U, scale = 0.94}}, 0.5, {ease = "spring", delay = delay})
	end

	drop(G.TopBar, 0.05) -- top bar
	slide(G.ModeTitle, 0.1, -12 * U) -- minimap slot
	drop(G.Badges, 0.12) -- boss-bar slot
	pop(G.Abilities.SpecialButton, 0.15, 0.7, "spring2") -- special orb
	pop(G.Abilities.ProgressBar, 0.25, 0.6, "spring") -- turf counter
	for i = 1, 3 do pop(G.Abilities["Charge" .. i], 0.3 + (i - 1) * 0.08, 0.6, "spring2") end -- sub badge
	pop(G.Reticle.Crosshair, 0.3, 0.5, "spring2") -- crosshair
	pop(G.Reticle.Meter, 0.3, 0.6, "spring2")
	pop(G.Arrow.Arrow, 0.3, 0.5, "spring2")
	for i = 1, 4 do inUp(G.Emotes["Emote" .. i], 0.15 + (i - 1) * 0.08) end -- lineup stagger
	for i = 1, 3 do inUp(G.Keybinds["Key" .. i], 0.35 + (i - 1) * 0.08) end
	-- existing feed rows slide in like fresh entries
	feedRows = {}
	for i = 1, 2 do
		local row = G.Feed:FindFirstChild("Row" .. i)
		if row then
			table.insert(feedRows, row)
			HUD.Animate(row, {{t = 0, alpha = 0, x = 0.7 * 363, scale = 0.8}}, 0.5, {ease = "spring", delay = 0.2 + (i - 1) * 0.08})
			task.delay(4.2 + i * 0.3, function() HUD.ExpireFeed(row) end)
		end
	end

	-- idle loops
	task.delay(1, function()
		HUD.Animate(G.Arrow.Arrow, {{t = 0, y = 0}, {t = 0.5, y = 6}, {t = 1, y = 0}}, 1.4, {ease = "easeInOut", loop = true}) -- iw-you
		HUD.Animate(G.ModeTitle.Star, {{t = 0, rot = 0}, {t = 1, rot = 360}}, 6, {loop = true}) -- iw-spin (slowed)
	end)
end

---------------------------------------------------------------------------
-- timer
---------------------------------------------------------------------------
local timerMode = "normal"
local timerGlow

function HUD.SetTimer(seconds)
	seconds = math.max(0, math.floor(seconds))
	local timer = G.TopBar.Timer
	local time = timer.Time
	HUD.SetText(time, string.format("%d:%02d", seconds // 60, seconds % 60))

	local mode = seconds <= 10 and "final" or seconds <= 60 and "last" or "normal"
	if mode ~= timerMode then
		timerMode = mode
		if mode == "normal" then
			HUD.Tint(timer, Color3.new(1, 1, 1), 0.3)
			HUD.SetTextColor(time, Color3.new(1, 1, 1), 0.3)
		else
			HUD.Tint(timer, mode == "final" and Color3.fromRGB(200, 23, 58) or Color3.fromRGB(58, 26, 79), 0.3)
			HUD.SetTextColor(time, Color3.fromRGB(255, 226, 122), 0.3)
		end
		if mode == "final" then
			timerGlow = HUD.Animate(timer, {{t = 0, scale = 1}, {t = 0.5, scale = 1.05}, {t = 1, scale = 1}}, 1, {ease = "easeInOut", loop = true})
		elseif timerGlow then
			HUD.Cancel(timerGlow); timerGlow = nil
			HUD.To(timer, {scale = 1}, 0.3, "ease")
		end
	end
	if mode == "final" and seconds > 0 then bumpText(time) end
end

---------------------------------------------------------------------------
-- team scores (top pills)
---------------------------------------------------------------------------
local scores = {A = 15, B = 15}
local scoreRuns = {}

function HUD.SetScore(team, value)
	local pill = team == "A" and G.TopBar.TeamAScore or G.TopBar.TeamBScore
	local from = scores[team]
	scores[team] = value
	HUD.Cancel(scoreRuns[team])
	scoreRuns[team] = HUD.Run(0.4, "out", function(e)
		HUD.SetText(pill.Score, math.floor(from + (value - from) * e + 0.5))
	end)
	bumpText(pill.Score)
	HUD.Animate(pill, {{t = 0, scale = 1.08}}, 0.26, {ease = "bump"})
end

---------------------------------------------------------------------------
-- roster badges: splat / respawn
---------------------------------------------------------------------------
local splatRuns = {}

local function setRing(ring, p)
	p = math.clamp(p, 0, 1)
	ring.R.Arc.UIGradient.Rotation = math.clamp(p * 360, 0, 180)
	ring.L.Arc.UIGradient.Rotation = math.clamp(p * 360 - 180, 0, 180)
end

-- special ready on a roster badge (.is-ready / .is-readyflash): white flash pop on the rising
-- edge, then iw-sq-glow (1.1s ease-in-out: brighter + lifted .15u at 50%) until cleared.
local readyLoops = {}
local WHITE = Color3.new(1, 1, 1)

local function startGlow(index)
	local r = readyLoops[index]
	HUD.Cancel(r.glow)
	local c = teamColor[slotTeam(index)]
	r.glow = HUD.Animate(G.Badges["Slot" .. index].Badge, {
		{t = 0, y = 0, ImageColor3 = c},
		{t = 0.5, y = -0.15 * U, ImageColor3 = c:Lerp(WHITE, 0.22)},
		{t = 1, y = 0, ImageColor3 = c},
	}, 1.1, {ease = "easeInOut", loop = true})
end

function HUD.SetReady(index, on)
	local slot = G.Badges["Slot" .. index]
	local badge = slot.Badge
	if on and not readyLoops[index] and not splatRuns[index] then
		local r = {}
		readyLoops[index] = r
		local c = teamColor[slotTeam(index)]
		HUD.Animate(slot, {{t = 0, scale = 1.5}}, 0.6, {ease = "spring2"})
		HUD.Animate(badge, {{t = 0, ImageColor3 = WHITE}, {t = 1, ImageColor3 = c}}, 0.6, {ease = "out"})
		task.delay(0.6, function()
			if readyLoops[index] == r then startGlow(index) end
		end)
	elseif not on and readyLoops[index] then
		HUD.Cancel(readyLoops[index].glow)
		readyLoops[index] = nil
		HUD.To(badge, {y = 0}, 0.25, "ease")
		if not splatRuns[index] then HUD.To(badge, {ImageColor3 = teamColor[slotTeam(index)]}, 0.25, "ease") end
	end
end

function HUD.IsReady(index) return readyLoops[index] ~= nil end

function HUD.Splat(index, respawnTime)
	respawnTime = respawnTime or 6
	local slot = G.Badges["Slot" .. index]
	local dead = slot.Dead
	if splatRuns[index] then HUD.Cancel(splatRuns[index].ring) end
	HUD.SetReady(index, false) -- dying drops the special

	HUD.Animate(slot, {{t = 0, scale = 1.35}}, 0.35, {ease = "spring2"})
	HUD.To(slot.Badge, {ImageColor3 = DEAD_FILL}, 0.3, "ease")
	for _, n in ipairs({"Rank", "Score"}) do
		HUD.To(slot[n], {alpha = 0.35}, 0.25, "ease")
		HUD.To(slot[n], {scale = 0.85}, 0.3, "spring")
	end
	HUD.To(dead.X, {alpha = 0.95}, 0.2, "ease")
	HUD.Animate(dead.X, {{t = 0, scale = 0.3}, {t = 1, scale = 1}}, 0.35, {ease = "spring2"})
	HUD.To(dead.Count, {alpha = 1}, 0.2, "ease")
	HUD.Animate(dead.Count, {{t = 0, scale = 0.4}, {t = 1, scale = 1}}, 0.3, {ease = "spring"})
	HUD.To(dead.Ring, {alpha = 1}, 0.2, "ease")

	local lastShown = -1
	local run = {}
	splatRuns[index] = run
	run.ring = HUD.Run(respawnTime, "linear", function(e)
		setRing(dead.Ring, 1 - e)
		local left = math.max(1, math.ceil(respawnTime * (1 - e)))
		if left ~= lastShown then
			lastShown = left
			HUD.SetText(dead.Count.Num, left)
			HUD.Animate(dead.Count.Num, {{t = 0, scale = 1.5}}, 0.32, {ease = "bump"})
		end
	end, 0, function()
		if splatRuns[index] == run then HUD.Respawn(index) end
	end)
end

function HUD.Respawn(index)
	local slot = G.Badges["Slot" .. index]
	local dead = slot.Dead
	local run = splatRuns[index]
	if run then HUD.Cancel(run.ring) end
	splatRuns[index] = nil
	HUD.To(slot.Badge, {ImageColor3 = teamColor[slotTeam(index)]}, 0.3, "ease")
	for _, n in ipairs({"Rank", "Score"}) do
		HUD.To(slot[n], {alpha = 1}, 0.25, "ease")
		HUD.To(slot[n], {scale = 1}, 0.3, "spring")
	end
	HUD.To(dead.X, {alpha = 0, scale = 0.3}, 0.2, "ease")
	HUD.To(dead.Count, {alpha = 0, scale = 0.4}, 0.2, "ease")
	HUD.To(dead.Ring, {alpha = 0}, 0.2, "ease")
	HUD.Animate(slot, {{t = 0, scale = 1.25}}, 0.6, {ease = "spring2"}) -- readyflash-style pop
end

function HUD.IsSplatted(index) return splatRuns[index] ~= nil end

---------------------------------------------------------------------------
-- kill feed
---------------------------------------------------------------------------
local ROW_STEP = 78 -- design px between rows
local ROW_TOP = 40 -- design y of the first row
local FEED_MAX = 5

local function slotY(row, i)
	return ROW_TOP + (i - 1) * ROW_STEP - (row:GetAttribute("DY") or ROW_TOP)
end

local function layoutFeed(dur)
	for i, row in ipairs(feedRows) do
		if not row:GetAttribute("Leaving") then
			HUD.To(row, {y = slotY(row, i)}, dur or 0.3, "out")
		end
	end
end

function HUD.ExpireFeed(row, fast)
	local idx = table.find(feedRows, row)
	if not idx or row:GetAttribute("Leaving") then return end
	row:SetAttribute("Leaving", true)
	HUD.Animate(row, {
		{t = 0, x = 0, alpha = 1},
		{t = 0.55, x = 0.4 * 363, alpha = 0},
		{t = 1, x = 0.6 * 363, alpha = 0},
	}, fast and 0.22 or 0.42, {ease = "exit", onDone = function()
		local i = table.find(feedRows, row)
		if i then table.remove(feedRows, i) end
		row:Destroy()
		layoutFeed()
	end})
end

function HUD.Feed(leftName, rightName)
	local row = feedTemplate:Clone()
	row.Name = "Entry"
	HUD.SetText(row.TeamAName, leftName)
	HUD.SetText(row.TeamBName, rightName)
	row.Parent = G.Feed
	table.insert(feedRows, 1, row)
	HUD.Set(row, {y = slotY(row, 1)})
	layoutFeed()
	HUD.Animate(row, {{t = 0, alpha = 0, x = 0.7 * 363, scale = 0.8}}, 0.5, {ease = "spring"})
	while #feedRows > FEED_MAX do
		local last = feedRows[#feedRows]
		if last:GetAttribute("Leaving") then break end
		HUD.ExpireFeed(last, true)
		break
	end
	task.delay(4.2, function() HUD.ExpireFeed(row) end)
	return row
end

---------------------------------------------------------------------------
-- points pops ("+2p")
---------------------------------------------------------------------------
local livePops = {}

function HUD.AddPoints(n)
	if #livePops >= 4 then
		local oldest = table.remove(livePops, 1)
		if oldest then oldest:Destroy() end
	end
	local pop = pointsTemplate:Clone()
	pop.Name = "PointsPop"
	pop.Visible = true
	HUD.SetText(pop, "+" .. n .. "p")
	pop.Parent = G.Reticle
	table.insert(livePops, pop)
	local big = n >= 25 and 1.3 or 1
	local jitter = math.random(-8, 8)
	HUD.Animate(pop, {
		{t = 0, alpha = 0, y = 8, scale = 0.5 * big, x = jitter},
		{t = 0.18, alpha = 1, y = 0, scale = 1.15 * big},
		{t = 0.3, y = -2, scale = 1 * big},
		{t = 0.75, alpha = 1},
		{t = 1, alpha = 0, y = -26, scale = 0.95 * big, x = jitter},
	}, 1, {ease = "out", onDone = function()
		local i = table.find(livePops, pop)
		if i then table.remove(livePops, i) end
		pop:Destroy()
	end})
end

---------------------------------------------------------------------------
-- special gauge (progress bar + special button)
---------------------------------------------------------------------------
local special, specialReady = 0.26, false
local specialLoops = {}
local RING_IMG = "rbxassetid://106623383499378"

local function fx(parent, name, class, cx, cy, w, h, z)
	local obj = Instance.new(class)
	obj.Name = name
	obj.BackgroundTransparency = 1
	obj.BorderSizePixel = 0
	obj.AnchorPoint = Vector2.new(0.5, 0.5)
	local px, py = parent:GetAttribute("DX"), parent:GetAttribute("DY")
	local pw, ph = parent:GetAttribute("DW"), parent:GetAttribute("DH")
	obj.Position = UDim2.fromScale((cx - px) / pw, (cy - py) / ph)
	obj.Size = UDim2.fromScale(w / pw, h / ph)
	obj.ZIndex = z or 50
	obj:SetAttribute("DX", cx - w / 2); obj:SetAttribute("DY", cy - h / 2)
	obj:SetAttribute("DW", w); obj:SetAttribute("DH", h)
	obj.Parent = parent
	return obj
end

local function stopSpecialLoops()
	for _, a in ipairs(specialLoops) do HUD.Cancel(a) end
	specialLoops = {}
	local btn = G.Abilities.SpecialButton
	HUD.To(btn, {scale = 1, rot = 0}, 0.25, "ease")
	HUD.To(btn.Key, {scale = 1}, 0.25, "ease")
end

local function specialReadyBurst()
	local btn = G.Abilities.SpecialButton
	HUD.Animate(btn, {{t = 0, scale = 1.35, rot = -10}}, 0.56, {ease = "bump2"})
	local cx = btn:GetAttribute("DX") + btn:GetAttribute("DW") / 2
	local cy = btn:GetAttribute("DY") + btn:GetAttribute("DH") / 2
	-- flare ring (iw-sp-ring)
	local ring = fx(G.Abilities, "Flare", "ImageLabel", cx, cy, 170, 170)
	ring.Image = RING_IMG
	HUD.Animate(ring, {{t = 0, alpha = 1, scale = 0.7}, {t = 1, alpha = 0, scale = 2.1}}, 0.7,
		{ease = "out", onDone = function() ring:Destroy() end})
	-- 12 rays (iw-sp-ray), stagger (i % 3) * 40ms
	for i = 0, 11 do
		local ang = math.rad(i * 30)
		local dx, dy = math.sin(ang), -math.cos(ang)
		local ray = fx(G.Abilities, "Ray", "Frame", cx + dx * 95, cy + dy * 95, 7, 26)
		ray.BackgroundTransparency = 0
		ray.BackgroundColor3 = Color3.new(1, 1, 1)
		ray.Rotation = i * 30
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = ray
		HUD.Animate(ray, {
			{t = 0, alpha = 1, scale = 0.4, x = dx * -2 * U, y = dy * -2 * U},
			{t = 0.6, alpha = 1},
			{t = 1, alpha = 0, scale = 1, x = dx * 1.6 * U, y = dy * 1.6 * U},
		}, 0.6, {ease = "out", delay = (i % 3) * 0.04, onDone = function() ray:Destroy() end})
	end
	-- ready loops start after the burst settles
	task.delay(0.56, function()
		if not specialReady then return end
		table.insert(specialLoops, HUD.Animate(btn, {{t = 0, scale = 1, rot = 0}, {t = 0.5, scale = 1.12, rot = -6}, {t = 1, scale = 1, rot = 0}}, 1, {ease = "easeInOut", loop = true}))
	end)
	task.delay(0.4, function()
		if not specialReady then return end
		table.insert(specialLoops, HUD.Animate(btn.Key, {{t = 0, scale = 1}, {t = 0.5, scale = 1.08}, {t = 1, scale = 1}}, 0.8, {ease = "easeInOut", loop = true}))
	end)
end

function HUD.SetSpecial(s)
	s = math.clamp(s, 0, 1)
	local fill = G.Abilities.ProgressBar.Fill
	HUD.To(fill, {Size = UDim2.fromScale(math.max(s, 0.001), 1)}, 0.35, "spring")
	if s - special > 0.035 and s < 1 then
		HUD.Animate(G.Abilities.SpecialButton, {{t = 0, scale = 1.08}}, 0.26, {ease = "bump"})
	end
	special = s
	if s >= 1 and not specialReady then
		specialReady = true
		specialReadyBurst()
	elseif s < 1 and specialReady then
		specialReady = false
		stopSpecialLoops()
	end
end

function HUD.UseSpecial(duration)
	if not specialReady then return end
	specialReady = false
	stopSpecialLoops()
	HUD.Animate(G.Abilities.SpecialButton, {{t = 0, scale = 1.35, rot = 10}}, 0.5, {ease = "spring2"})
	special = 0
	HUD.To(G.Abilities.ProgressBar.Fill, {Size = UDim2.fromScale(0.001, 1)}, duration or 6, "linear")
end

function HUD.IsSpecialReady() return specialReady end

---------------------------------------------------------------------------
-- ink tank (Reticle/Meter), hits and kills
---------------------------------------------------------------------------
local ink, lowLoop = 61 / 141, nil
local SHAKE = {{t = 0, x = 0}, {t = 0.2, x = -4}, {t = 0.4, x = 4}, {t = 0.6, x = -3}, {t = 0.8, x = 2}, {t = 1, x = 0}}

function HUD.Shake(obj)
	HUD.Animate(obj, SHAKE, 0.35, {ease = "linear"})
end

function HUD.SetInk(a)
	a = math.clamp(a, 0, 1)
	local meter = G.Reticle.Meter
	HUD.To(meter.Fill, {Size = UDim2.fromScale(1, math.max(a, 0.001))}, 0.35, "spring")
	if a < 0.2 and not lowLoop then
		lowLoop = HUD.Animate(meter, {{t = 0, scale = 1}, {t = 0.5, scale = 1.12}, {t = 1, scale = 1}}, 0.9, {ease = "easeInOut", loop = true})
	elseif a >= 0.2 and lowLoop then
		HUD.Cancel(lowLoop); lowLoop = nil
		HUD.To(meter, {scale = 1}, 0.2, "ease")
	end
	if a <= 0.01 and ink > 0.01 then HUD.Shake(meter) end
	ink = a
end

function HUD.GetInk() return ink end

-- hit markers (hitMarker in hud.js): 4 ticks at 45/135/225/315deg flying outward from the
-- reticle centre. Hits inside .55s build a combo (0..6) that makes ticks bigger and inkier.
local dot = G.Reticle.Crosshair.CenterDot
local RET_CX = dot:GetAttribute("DX") + dot:GetAttribute("DW") / 2
local RET_CY = dot:GetAttribute("DY") + dot:GetAttribute("DH") / 2
local combo, lastHit = 0, 0

local function tick(angle, w, h, color, frames, dur, e)
	local a = math.rad(angle)
	local dx, dy = math.sin(a), -math.cos(a)
	local t = fx(G.Reticle, "HitTick", "Frame", RET_CX, RET_CY, w, h, 260)
	t.BackgroundTransparency = 0
	t.BackgroundColor3 = color
	t.Rotation = angle
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = t
	local s = Instance.new("UIStroke"); s.Thickness = 1.5; s:SetAttribute("BaseThickness", 1.5); s.Parent = t
	local keyed = {}
	for i, f in ipairs(frames) do
		keyed[i] = {t = f.t, alpha = f.alpha, scale = f.scale, ease = f.ease}
		if f.d then keyed[i].x, keyed[i].y = dx * f.d, dy * f.d end
	end
	HUD.Animate(t, keyed, dur, {ease = e, onDone = function() t:Destroy() end})
end

-- dmg is optional (defaults to a light hit); heavy hits (>= 60) get fat ticks + a ring
function HUD.Hit(dmg)
	dmg = dmg or 30
	local now = os.clock()
	combo = (now - lastHit < 0.55) and math.min(combo + 1, 6) or 0
	lastHit = now
	local k = math.clamp(0.8 + dmg / 90, 0.8, 1.6) * (1 + combo * 0.06)
	local color = WHITE:Lerp(teamColor.A, combo * 0.11)
	local heavy = dmg >= 60
	for i = 0, 3 do
		tick(45 + i * 90, heavy and 8 or 6, 18, color, {
			{t = 0, alpha = 1, d = 26 + combo, scale = 1.3 * k},
			{t = 1, alpha = 0, d = 38 + 2 * combo, scale = k},
		}, 0.24, "easeOut")
	end
	if heavy then
		local ring = fx(G.Reticle, "HitRing", "ImageLabel", RET_CX, RET_CY, 70, 70, 259)
		ring.Image = RING_IMG
		HUD.Animate(ring, {{t = 0, alpha = 0.95, scale = 0.55}, {t = 1, alpha = 0, scale = 1.45}}, 0.22,
			{ease = "easeOut", onDone = function() ring:Destroy() end})
	end
	HUD.Animate(G.Reticle.Crosshair, {{t = 0, scale = 1.12}}, 0.18, {ease = "easeOut"}) -- iw-ret-hit
end

function HUD.Kill()
	for i = 0, 3 do
		tick(45 + i * 90, 8, 22, WHITE, {
			{t = 0, alpha = 1, d = 30, scale = 1.6},
			{t = 0.6, alpha = 1},
			{t = 1, alpha = 0, d = 52, scale = 1},
		}, 0.55, "out") -- iw-kill
	end
	local ring = fx(G.Reticle, "KillRing", "ImageLabel", RET_CX, RET_CY, 90, 90, 259)
	ring.Image = RING_IMG
	ring.ImageColor3 = teamColor.A
	HUD.Animate(ring, {{t = 0, alpha = 1, scale = 0.3}, {t = 1, alpha = 0, scale = 1.9}}, 0.5,
		{ease = "out", onDone = function() ring:Destroy() end}) -- iw-kill-ring
	HUD.Animate(G.Reticle.Crosshair, {{t = 0, scale = 1.45, rot = 45}}, 0.45, {ease = "spring"}) -- iw-ret-kill
end

---------------------------------------------------------------------------
-- charges (sub badges)
---------------------------------------------------------------------------
function HUD.UseCharge(i)
	local slot = G.Abilities["Charge" .. i]
	HUD.Shake(slot)
	HUD.SetText(slot.Count, "0")
	bumpText(slot.Count, 1.5)
	HUD.To(slot.Badge, {ImageColor3 = DEAD_FILL}, 0.3, "ease")
end

function HUD.RefillCharge(i)
	local slot = G.Abilities["Charge" .. i]
	HUD.SetText(slot.Count, "1")
	HUD.To(slot.Badge, {ImageColor3 = teamColor.A}, 0.3, "ease")
	HUD.Animate(slot, {{t = 0, scale = 1.4}}, 0.45, {ease = "spring2"})
end

---------------------------------------------------------------------------
-- keycaps
---------------------------------------------------------------------------
function HUD.PressKey(key)
	HUD.Animate(key, {{t = 0, scale = 0.7}}, 0.45, {ease = "spring2"})
	local row = key.Parent
	if row and row.Name:match("^Emote") then
		HUD.Animate(row.Label, {{t = 0, scale = 1.15, rot = -4}}, 0.32, {ease = "bump"})
	end
end

---------------------------------------------------------------------------
-- colours
---------------------------------------------------------------------------
function HUD.SetTeamColors(a, b, time)
	teamColor.A, teamColor.B = a, b
	HUD.Tint(G.TopBar.TeamAScore, a, time)
	HUD.Tint(G.TopBar.TeamBScore, b, time)
	for i = 1, 10 do
		if readyLoops[i] and readyLoops[i].glow then
			startGlow(i)
		elseif not splatRuns[i] then
			HUD.Tint(G.Badges["Slot" .. i].Badge, i <= 5 and a or b, time)
		end
	end
	for i = 1, 3 do HUD.Tint(G.Abilities["Charge" .. i].Badge, a, time) end
	HUD.Tint(G.Abilities.SpecialButton, a, time)
end

return HUD

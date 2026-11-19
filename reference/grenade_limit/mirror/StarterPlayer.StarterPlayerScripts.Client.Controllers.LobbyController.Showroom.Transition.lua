--!strict
--[[
	Showroom.Transition — the weapon showroom's "TV on" / "TV off" overlay (weapon showroom, 2026-10-08; PLAN.md §3,
	stream D). Its own ScreenGui (never UiScreens.Transitions: those record and restore transparencies, which would
	fight these frames), DisplayOrder 71, IgnoreGuiInset, ScreenInsets None, built for one transition and destroyed at
	its end.

	The timeline is a pure function of the time (Transition.sample), so specs check it frame by frame and the player
	just writes the sampled frame every render step (no Tween objects to cancel or race).
	  In  (TV on, measured on the reference at 60 fps): Dim 1 -> 0 (0.12 s Quad Out); COVERED at 0.12 (the caller swaps
	      the screens, the room and the camera; the dark may be held there while the room preloads, at most MaxHold);
	      panels shown, Dim hidden; 0.15 LineL / LineR grow from the screen edges to the centre (0.07 s Quad In);
	      0.22 the Core line spreads from the centre (0.08 s Quad Out, transparency 0.4 -> 0); hold 0.03; 0.33 the
	      panels open (0.25 s Sine InOut: the top one shrinks up, the bottom one down) with the white edges riding
	      them and fading out over the last 30 %; done at 0.58.
	  Out (TV off, mirrored): the panels close (0.2 s Quad In, edges fading in over the first 30 %), the Core line
	      collapses to a centre dot (0.1 s Quad In); COVERED at 0.30 (restore the lobby), the dot fades (0.06 s) over
	      the Dim, which clears 0 -> 1 (0.15 s Quad Out); done at 0.45.
	  Reduced motion (UiFx.IsReducedMotion, decided by the caller): a plain fade through the dark, no lines or panels.
	Line thickness is in pixels: 2 px at 1080p, scaled with the screen height, never below 1 px.

	  Transition.sample(kind, t, reduced?) -> Sample         pure
	  Transition.coveredAt(kind, reduced?) -> number         pure
	  Transition.duration(kind, reduced?) -> number          pure
	  Transition.thickness(screenHeight) -> number           pure
	  Transition.play(parent, kind, options) -> Player       options { Reduced, OnCovered, CanReveal?, MaxHold?, OnFinished? }
	  player:Step(dt)  player:IsDone()  player:Finish()  player:Destroy()
]]

local TweenService = game:GetService("TweenService")

local Transition = {}

export type Kind = "In" | "Out"

export type Sample = {
	Dim: number, -- Dim's BackgroundTransparency (1 = clear)
	DimVisible: boolean,
	Panels: number, -- each panel's height as a share of the screen: 0.5 = closed, 0 = open
	PanelsVisible: boolean,
	Line: number, -- LineL / LineR width share (0 .. 0.5)
	LineVisible: boolean,
	Core: number, -- the Core line's width share (0 .. 1)
	CoreTransparency: number,
	CoreVisible: boolean,
	Edge: number, -- TopEdge / BottomEdge transparency
	EdgesVisible: boolean,
	Covered: boolean, -- nothing behind the overlay shows
}

export type Options = {
	Reduced: boolean?,
	OnCovered: (() -> ())?, -- once, when the screen is fully covered
	CanReveal: (() -> boolean)?, -- In: holds the covered moment until true (preloading), at most MaxHold seconds
	MaxHold: number?,
	OnFinished: (() -> ())?, -- once, at the end (the overlay is destroyed right after)
}

export type Player = {
	Kind: Kind,
	Time: number,
	Step: (self: Player, dt: number) -> (),
	IsDone: (self: Player) -> boolean,
	Finish: (self: Player) -> (),
	Destroy: (self: Player) -> (),
}

Transition.DisplayOrder = 71
Transition.GuiName = "ShowroomTransition"
Transition.Color = Color3.fromRGB(14, 13, 20) -- #0E0D14
Transition.MaxHold = 0.6

Transition.Timing = table.freeze({
	In = table.freeze({
		DimTime = 0.12, -- Quad Out
		Covered = 0.12,
		LineStart = 0.15,
		LineTime = 0.07, -- Quad In
		CoreStart = 0.22,
		CoreTime = 0.08, -- Quad Out
		OpenStart = 0.33, -- after a 0.03 s hold
		OpenTime = 0.25, -- Sine InOut
		EdgeFadeFrom = 0.7, -- the edges fade over the last 30 % of the opening
		Duration = 0.58,
	}),
	Out = table.freeze({
		CloseTime = 0.2, -- Quad In
		EdgeFadeUntil = 0.3, -- the edges fade in over the first 30 % of the closing
		CollapseStart = 0.2,
		CollapseTime = 0.1, -- Quad In: the line becomes a centre dot
		DotWidth = 0.006,
		Covered = 0.3,
		DotFade = 0.06,
		ClearStart = 0.3,
		ClearTime = 0.15, -- Quad Out
		Duration = 0.45,
	}),
	ReducedIn = table.freeze({ DimTime = 0.12, Covered = 0.12, ClearTime = 0.2, Duration = 0.32 }),
	ReducedOut = table.freeze({ DimTime = 0.12, Covered = 0.12, ClearTime = 0.15, Duration = 0.27 }),
})

local T = Transition.Timing

local function ease(alpha: number, style: Enum.EasingStyle, direction: Enum.EasingDirection): number
	return TweenService:GetValue(math.clamp(alpha, 0, 1), style, direction)
end

local function progress(t: number, start: number, length: number): number
	if length <= 0 then
		return if t >= start then 1 else 0
	end
	return math.clamp((t - start) / length, 0, 1)
end

local function blank(): Sample
	return {
		Dim = 1,
		DimVisible = false,
		Panels = 0.5,
		PanelsVisible = false,
		Line = 0,
		LineVisible = false,
		Core = 0,
		CoreTransparency = 1,
		CoreVisible = false,
		Edge = 1,
		EdgesVisible = false,
		Covered = false,
	}
end

function Transition.coveredAt(kind: Kind, reduced: boolean?): number
	if reduced then
		return if kind == "In" then T.ReducedIn.Covered else T.ReducedOut.Covered
	end
	return if kind == "In" then T.In.Covered else T.Out.Covered
end

function Transition.duration(kind: Kind, reduced: boolean?): number
	if reduced then
		return if kind == "In" then T.ReducedIn.Duration else T.ReducedOut.Duration
	end
	return if kind == "In" then T.In.Duration else T.Out.Duration
end

-- The line thickness in pixels for a screen this tall: 2 px at 1080p, never below 1 px.
function Transition.thickness(screenHeight: number): number
	local height = if screenHeight == screenHeight and screenHeight > 0 then screenHeight else 1080
	return math.max(1, math.floor(2 * height / 1080 + 0.5))
end

local function sampleReduced(kind: Kind, t: number): Sample
	local frame = blank()
	local timing = if kind == "In" then T.ReducedIn else T.ReducedOut
	frame.DimVisible = t < timing.Duration
	if t < timing.Covered then
		frame.Dim = 1 - ease(progress(t, 0, timing.DimTime), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	else
		frame.Dim = ease(progress(t, timing.Covered, timing.ClearTime), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
	frame.Covered = frame.Dim <= 1e-6
	return frame
end

local function sampleIn(t: number): Sample
	local timing = T.In
	local frame = blank()
	if t < timing.Covered then
		frame.DimVisible = true
		frame.Dim = 1 - ease(progress(t, 0, timing.DimTime), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		frame.Covered = frame.Dim <= 1e-6
		return frame
	end
	if t >= timing.Duration then
		return frame -- done: nothing shows
	end
	frame.PanelsVisible = true
	frame.Covered = t < timing.OpenStart
	if t < timing.OpenStart then
		frame.Panels = 0.5
		if t >= timing.LineStart then
			frame.LineVisible = true
			frame.Line = 0.5 * ease(progress(t, timing.LineStart, timing.LineTime), Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		if t >= timing.CoreStart then
			local a = progress(t, timing.CoreStart, timing.CoreTime)
			local eased = ease(a, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			frame.CoreVisible = true
			frame.Core = eased
			frame.CoreTransparency = 0.4 * (1 - eased)
		end
		return frame
	end
	-- the slit opens vertically: the panels shrink toward the screen edges, the edges ride them
	local a = progress(t, timing.OpenStart, timing.OpenTime)
	frame.Panels = 0.5 * (1 - ease(a, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
	frame.EdgesVisible = true
	frame.Edge = if a <= timing.EdgeFadeFrom then 0 else (a - timing.EdgeFadeFrom) / (1 - timing.EdgeFadeFrom)
	return frame
end

local function sampleOut(t: number): Sample
	local timing = T.Out
	local frame = blank()
	if t >= timing.Duration then
		return frame
	end
	if t < timing.Covered then
		-- the panels close toward the centre line, the edges riding them
		local a = progress(t, 0, timing.CloseTime)
		frame.PanelsVisible = true
		frame.Panels = 0.5 * ease(a, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		if a < 1 then
			frame.EdgesVisible = true
			frame.Edge = if a >= timing.EdgeFadeUntil then 0 else 1 - a / timing.EdgeFadeUntil
		end
		if t >= timing.CollapseStart then
			-- closed: the seam is a bright line that collapses to a dot
			local c = ease(progress(t, timing.CollapseStart, timing.CollapseTime), Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			frame.CoreVisible = true
			frame.Core = 1 + (timing.DotWidth - 1) * c
			frame.CoreTransparency = 0
		end
		frame.Covered = a >= 1
		return frame
	end
	-- covered: the lobby is back behind the dark, the dot fades and the dark clears
	frame.Covered = t <= timing.ClearStart
	frame.DimVisible = true
	frame.Dim = ease(progress(t, timing.ClearStart, timing.ClearTime), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local fade = progress(t, timing.Covered, timing.DotFade)
	if fade < 1 then
		frame.CoreVisible = true
		frame.Core = timing.DotWidth
		frame.CoreTransparency = fade
	end
	return frame
end

-- What the overlay shows `t` seconds into a transition.
function Transition.sample(kind: Kind, t: number, reduced: boolean?): Sample
	local time = if t == t then math.max(t, 0) else 0
	if reduced then
		return sampleReduced(kind, time)
	end
	return if kind == "In" then sampleIn(time) else sampleOut(time)
end

------------------------------------------------------------------------------------------------
-- The overlay
------------------------------------------------------------------------------------------------

type Parts = {
	Gui: ScreenGui,
	Dim: Frame,
	Top: Frame,
	Bottom: Frame,
	TopEdge: Frame,
	BottomEdge: Frame,
	LineL: Frame,
	LineR: Frame,
	Core: Frame,
	Glow: Frame,
}

local function frameOf(name: string, parent: Instance, color: Color3, z: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = z
	frame.Visible = false
	frame.Parent = parent
	return frame
end

local function build(parent: Instance): Parts
	local gui = Instance.new("ScreenGui")
	gui.Name = Transition.GuiName
	gui.DisplayOrder = Transition.DisplayOrder
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local white = Color3.new(1, 1, 1)
	local dark = Transition.Color

	local dim = frameOf("Dim", gui, dark, 1)
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundTransparency = 1

	local top = frameOf("TopPanel", gui, dark, 2)
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.fromScale(0.5, 0)
	top.Size = UDim2.fromScale(1, 0.5)
	local bottom = frameOf("BottomPanel", gui, dark, 2)
	bottom.AnchorPoint = Vector2.new(0.5, 1)
	bottom.Position = UDim2.fromScale(0.5, 1)
	bottom.Size = UDim2.fromScale(1, 0.5)
	local topEdge = frameOf("TopEdge", top, white, 3)
	topEdge.AnchorPoint = Vector2.new(0.5, 1)
	topEdge.Position = UDim2.fromScale(0.5, 1)
	local bottomEdge = frameOf("BottomEdge", bottom, white, 3)
	bottomEdge.AnchorPoint = Vector2.new(0.5, 0)
	bottomEdge.Position = UDim2.fromScale(0.5, 0)

	local lineL = frameOf("LineL", gui, white, 4)
	lineL.AnchorPoint = Vector2.new(0, 0.5)
	lineL.Position = UDim2.fromScale(0, 0.5)
	local lineR = frameOf("LineR", gui, white, 4)
	lineR.AnchorPoint = Vector2.new(1, 0.5)
	lineR.Position = UDim2.fromScale(1, 0.5)

	local core = frameOf("Core", gui, white, 6)
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	-- the soft glow behind the core line: ~12 px tall, white fading to nothing above and below
	local glow = frameOf("Glow", core, white, 5)
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Visible = true
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = glow

	gui.Parent = parent
	return {
		Gui = gui,
		Dim = dim,
		Top = top,
		Bottom = bottom,
		TopEdge = topEdge,
		BottomEdge = bottomEdge,
		LineL = lineL,
		LineR = lineR,
		Core = core,
		Glow = glow,
	}
end

local function render(parts: Parts, frame: Sample)
	local height = parts.Gui.AbsoluteSize.Y
	local px = Transition.thickness(height)
	local glowPx = math.max(4, math.floor(12 * (if height > 0 then height else 1080) / 1080 + 0.5))
	parts.Dim.Visible = frame.DimVisible
	parts.Dim.BackgroundTransparency = frame.Dim
	parts.Top.Visible = frame.PanelsVisible
	parts.Bottom.Visible = frame.PanelsVisible
	parts.Top.Size = UDim2.fromScale(1, frame.Panels)
	parts.Bottom.Size = UDim2.fromScale(1, frame.Panels)
	parts.TopEdge.Visible = frame.EdgesVisible
	parts.BottomEdge.Visible = frame.EdgesVisible
	parts.TopEdge.Size = UDim2.new(1, 0, 0, px)
	parts.BottomEdge.Size = UDim2.new(1, 0, 0, px)
	parts.TopEdge.BackgroundTransparency = frame.Edge
	parts.BottomEdge.BackgroundTransparency = frame.Edge
	parts.LineL.Visible = frame.LineVisible
	parts.LineR.Visible = frame.LineVisible
	parts.LineL.Size = UDim2.new(frame.Line, 0, 0, px)
	parts.LineR.Size = UDim2.new(frame.Line, 0, 0, px)
	parts.Core.Visible = frame.CoreVisible
	parts.Core.Size = UDim2.new(frame.Core, 0, 0, px)
	parts.Core.BackgroundTransparency = frame.CoreTransparency
	parts.Glow.Size = UDim2.new(1, 0, 0, glowPx)
	parts.Glow.BackgroundTransparency = frame.CoreTransparency
end

--[[
	Starts a transition on a new overlay under `parent` (the PlayerGui). The caller advances it with Step(dt) every
	render step; OnCovered runs once at the covered moment (In: the clock then waits there while CanReveal() is false,
	at most MaxHold seconds), OnFinished once at the end, after which the overlay is gone.
]]
function Transition.play(parent: Instance, kind: Kind, options: Options): Player
	local reduced = options.Reduced == true
	local coveredAt = Transition.coveredAt(kind, reduced)
	local duration = Transition.duration(kind, reduced)
	local maxHold = options.MaxHold or Transition.MaxHold
	local parts: Parts? = build(parent)
	local covered = false
	local finished = false
	local held = 0

	local player = {} :: Player
	player.Kind = kind
	player.Time = 0

	local function finish()
		if finished then
			return
		end
		finished = true
		if not covered then
			covered = true
			if options.OnCovered ~= nil then
				options.OnCovered()
			end
		end
		local current = parts
		parts = nil
		if current ~= nil then
			current.Gui:Destroy()
		end
		if options.OnFinished ~= nil then
			options.OnFinished()
		end
	end

	function player.Step(_self: Player, dt: number)
		if finished then
			return
		end
		local step = if dt == dt and dt > 0 then math.min(dt, 0.1) else 0
		local nextTime = player.Time + step
		if not covered and nextTime >= coveredAt then
			player.Time = coveredAt
			covered = true
			if parts ~= nil then
				render(parts :: Parts, Transition.sample(kind, coveredAt, reduced))
			end
			if options.OnCovered ~= nil then
				options.OnCovered()
			end
			return
		end
		if covered and kind == "In" and player.Time <= coveredAt + 1e-9 and options.CanReveal ~= nil and held < maxHold then
			local ready = options.CanReveal()
			if not ready then
				held += step
				return -- hold the dark while the room preloads
			end
		end
		player.Time = nextTime
		if player.Time >= duration then
			finish()
			return
		end
		if parts ~= nil then
			render(parts :: Parts, Transition.sample(kind, player.Time, reduced))
		end
	end

	function player.IsDone(_self: Player): boolean
		return finished
	end

	-- jumps to the end: the covered callback (if it has not run) and the finished callback run now
	function player.Finish(_self: Player)
		finish()
	end

	-- removes the overlay without running any callback
	function player.Destroy(_self: Player)
		finished = true
		local current = parts
		parts = nil
		if current ~= nil then
			current.Gui:Destroy()
		end
	end

	if parts ~= nil then
		render(parts, Transition.sample(kind, 0, reduced))
	end
	return player
end

return table.freeze(Transition)

local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WL_Motion")
if not v then v = Instance.new("StringValue"); v.Name = "WL_Motion"; v.Archivable = true; v.Parent = f end
v.Value = [====[--!strict
--[[
	WeaponLoadoutMotion — the WEAPONS (Weapon Loadout) screen's motion (2026-11-17; plan reference/weapon_loadout_plan/PLAN.md §5,
	every number the plan's videos use; record build/CHANGES.md). Ink removed 11-17 at the user's request (no splats, no drops).

	A clock the binder steps (binder:Step(dt)): deterministic, runs while Studio isn't drawing, specs finish it with Step(5).
	  local m = Motion.new()
	  m:tween(key, target, prop, from, to, spec, delay?)   prop = a property name or a setter function(target, value);
	                                                        spec = { Time, Style, Dir } (a T entry); a new tween with the same
	                                                        key replaces the old one. Values: number, UDim2, Color3, Vector2.
	  m:at(delay, fn, key?)                                 run fn once the clock passes now + delay (same key: replaced)
	  m:step(dt)  m:finish()  m:busy() -> boolean  m:cancel(key)  m:clear()
	  Motion.fader(root) -> fader                           every transparency under root kept at bind time (at rest);
	                                                        fader:set(alpha) writes 1 - (1 - authored) * alpha; fader:add(inst)
	  Motion.bump(u, peak) -> scale                         a sine bump 1 -> peak -> 1 over u = 0..1
	  Motion.shake(u, px, swings) -> px                     the deny shake (decays to 0)
	Switches (gui attributes of the same name override these): none of the ink set (InkFx false since 11-17).
]]

local TweenService = game:GetService("TweenService")

local Motion = {}
Motion.__index = Motion

local function spec(time: number, style: string, dir: string): { Time: number, Style: Enum.EasingStyle, Dir: Enum.EasingDirection }
	return table.freeze({ Time = time, Style = (Enum.EasingStyle :: any)[style], Dir = (Enum.EasingDirection :: any)[dir] })
end

-- PLAN §5 (M#) as data; seconds
Motion.T = table.freeze({
	Open = table.freeze({
		Start = 0.05, -- after the wipe's reveal
		Blur = spec(0.22, "Quad", "Out"), BlurSize = 12, ScrimAlpha = 0.22,
		Title = spec(0.15, "Cubic", "Out"), TitleDelay = 0.05, TitleDy = -14,
		Close = spec(0.18, "Back", "Out"), CloseDelay = 0.10, CloseFrom = 0.6,
		Status = spec(0.15, "Quad", "Out"), StatusDelay = 0.05,
		Tabs = spec(0.15, "Cubic", "Out"), TabsDelay = 0.08, TabsStagger = 0.04, TabsDx = -24,
		Slots = spec(0.15, "Cubic", "Out"), SlotsDelay = 0.14, SlotsStagger = 0.035, SlotsDy = -14,
		SlotPop = spec(0.18, "Back", "Out"), SlotPopFrom = 0.9,
		List = spec(0.18, "Cubic", "Out"), ListDelay = 0.10, ListDx = -30,
		Rows = spec(0.15, "Cubic", "Out"), RowsDelay = 0.22, RowsStagger = 0.035, RowsDx = -40,
		Info = spec(0.18, "Cubic", "Out"), InfoDelay = 0.12, InfoDx = 40,
		Ring = spec(0.20, "Back", "Out"), RingDelay = 0.24, RingFrom = 0.9,
		Arc = spec(0.45, "Cubic", "Out"), ArcDelay = 0.30,
		Count = spec(0.30, "Quad", "Out"), CountDelay = 0.30,
		Stats = spec(0.15, "Cubic", "Out"), StatsDelay = 0.28, StatsStagger = 0.035, StatsDx = 20,
		Action = spec(0.18, "Back", "Out"), ActionDelay = 0.34, ActionFrom = 0.8,
		Bar = spec(0.18, "Cubic", "Out"), BarDelay = 0.20, BarDy = 30,
		Icons = spec(0.18, "Back", "Out"), IconsDelay = 0.24, IconsStagger = 0.035, IconsFrom = 0.6,
		Gun = spec(0.24, "Back", "Out"), GunDelay = 0.18, GunFrom = 0.85,
		Preview = spec(0.18, "Back", "Out"), PreviewDelay = 0.30, PreviewFrom = 0.8,
		Fade = spec(0.12, "Quad", "Out"),
	}),
	Tab = table.freeze({ Color = spec(0.12, "Quad", "Out") }), -- M2
	Slot = table.freeze({ -- M3
		Look = spec(0.18, "Back", "Out"), LookFrom = 0.9, LookOut = spec(0.14, "Cubic", "Out"),
		Header = spec(0.14, "Cubic", "Out"),
	}),
	Rows = table.freeze({ -- M3 / M10 rows in, 35 ms apart
		In = spec(0.15, "Cubic", "Out"), Stagger = 0.035, Dx = -40,
	}),
	Select = table.freeze({ -- M6
		Old = spec(0.14, "Cubic", "Out"),
		Slide = spec(0.18, "Back", "Out"), SlideFrom = -58, Pop = 1.08,
		Fade = spec(0.12, "Quad", "Out"), Arc = spec(0.35, "Cubic", "Out"), Count = spec(0.30, "Quad", "Out"),
		CountStagger = 0.035, Bump = 1.08, BumpTime = 0.16,
	}),
	Action = table.freeze({ Color = spec(0.12, "Quad", "Out"), Bump = 1.08, BumpTime = 0.16 }), -- M7
	Equip = table.freeze({ -- M8
		CheckDelay = 0.08, CheckOut = spec(0.12, "Cubic", "In"), CheckIn = spec(0.24, "Back", "Out"),
		SlotBump = 1.08, SlotBumpTime = 0.20,
	}),
	Buy = table.freeze({ -- M9
		LockDelay = 0.25, Lock = spec(0.22, "Cubic", "Out"), LockTo = 1.3, LockDy = -20, ToastDelay = 0.42,
		Shake = 7, ShakeSwings = 3, ShakeTime = 0.25,
	}),
	Toast = table.freeze({ In = spec(0.18, "Quad", "Out"), Hold = 2.6, Out = spec(0.16, "Quad", "In"), Dy = -10 }), -- E9
	Close = table.freeze({ -- M11
		Rows = spec(0.09, "Quad", "In"), RowsStagger = 0.02, RowsDy = -10,
		All = spec(0.20, "Cubic", "In"), Blur = spec(0.22, "Quad", "In"),
	}),
	Soon = table.freeze({ In = spec(0.20, "Back", "Out"), Hold = 1.3, Out = spec(0.15, "Quad", "In") }), -- M14
	Favorite = table.freeze({ Pop = 1.2, PopTime = 0.22 }), -- M15
})

local function lerp(a: any, b: any, u: number): any
	local ta = typeof(a)
	if ta == "number" then
		return a + (b - a) * u
	elseif ta == "UDim2" then
		return UDim2.new(a.X.Scale + (b.X.Scale - a.X.Scale) * u, a.X.Offset + (b.X.Offset - a.X.Offset) * u,
			a.Y.Scale + (b.Y.Scale - a.Y.Scale) * u, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * u)
	elseif ta == "Color3" then
		return (a :: Color3):Lerp(b, u)
	elseif ta == "Vector2" then
		return (a :: Vector2):Lerp(b, u)
	end
	return if u >= 1 then b else a
end

export type Track = { target: any, prop: any, from: any, to: any, t0: number, time: number, style: Enum.EasingStyle, dir: Enum.EasingDirection }

function Motion.new()
	return setmetatable({ t = 0, tracks = {} :: { [any]: Track }, calls = {} :: { [any]: { at: number, fn: () -> () } }, n = 0 }, Motion)
end

local function apply(track: Track, value: any)
	if type(track.prop) == "function" then
		track.prop(track.target, value)
	else
		track.target[track.prop] = value
	end
end

function Motion.tween(self: any, key: any, target: any, prop: any, from: any, to: any, s: any, delay: number?)
	if key == nil then
		self.n += 1
		key = "_" .. self.n
	end
	local track: Track = { target = target, prop = prop, from = from, to = to, t0 = self.t + (delay or 0),
		time = math.max(s.Time or 0, 1e-4), style = s.Style or Enum.EasingStyle.Quad, dir = s.Dir or Enum.EasingDirection.Out }
	self.tracks[key] = track
	if (delay or 0) <= 0 then
		apply(track, from)
	end
	return key
end

function Motion.at(self: any, delay: number, fn: () -> (), key: any?)
	if key == nil then
		self.n += 1
		key = "_" .. self.n
	end
	self.calls[key] = { at = self.t + delay, fn = fn }
	return key
end

function Motion.cancel(self: any, key: any)
	self.tracks[key] = nil
	self.calls[key] = nil
end

function Motion.step(self: any, dt: number)
	self.t += math.max(dt, 0)
	local t = self.t
	for key, track in self.tracks do
		if t >= track.t0 then
			local u = math.clamp((t - track.t0) / track.time, 0, 1)
			local e = if u >= 1 then 1 else TweenService:GetValue(u, track.style, track.dir)
			local ok = pcall(apply, track, lerp(track.from, track.to, e))
			if u >= 1 or not ok then
				self.tracks[key] = nil
			end
		end
	end
	local due = {}
	for key, call in self.calls do
		if t >= call.at then
			table.insert(due, call)
			self.calls[key] = nil
		end
	end
	table.sort(due, function(a, b)
		return a.at < b.at
	end)
	for _, call in due do
		pcall(call.fn)
	end
end

function Motion.finish(self: any)
	for _ = 1, 20 do
		if next(self.tracks) == nil and next(self.calls) == nil then
			break
		end
		self:step(5)
	end
end

function Motion.busy(self: any): boolean
	return next(self.tracks) ~= nil or next(self.calls) ~= nil
end

-- drop every tween and timed call (a fresh open, Destroy); values stay where they are
function Motion.clear(self: any)
	table.clear(self.tracks)
	table.clear(self.calls)
end

function Motion.bump(u: number, peak: number): number
	u = math.clamp(u, 0, 1)
	return 1 + (peak - 1) * math.sin(math.pi * u)
end

function Motion.shake(u: number, px: number, swings: number): number
	u = math.clamp(u, 0, 1)
	return px * (1 - u) * math.sin(u * swings * 2 * math.pi)
end

-- every transparency under root, kept as authored; set(alpha) fades the tree without losing the authored values
local PROPS = {
	Frame = { "BackgroundTransparency" },
	ScrollingFrame = { "BackgroundTransparency", "ScrollBarImageTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency" },
	ViewportFrame = { "BackgroundTransparency", "ImageTransparency" },
	UIStroke = { "Transparency" },
	UIShadow = { "Transparency" },
}
function Motion.fader(root: Instance)
	local base: { [Instance]: { [string]: number } } = {}
	local self = { Alpha = 1 }
	function self.add(_self: any, inst: Instance)
		local list = PROPS[inst.ClassName]
		if list ~= nil and base[inst] == nil and inst:GetAttribute("NoFade") ~= true then
			local entry = {}
			for _, p in list do
				entry[p] = (inst :: any)[p]
			end
			base[inst] = entry
		end
	end
	function self.addTree(_self: any, r: Instance)
		self:add(r)
		for _, d in r:GetDescendants() do
			self:add(d)
		end
	end
	function self.forget(_self: any, inst: Instance)
		base[inst] = nil
		for _, d in inst:GetDescendants() do
			base[d] = nil
		end
	end
	function self.base(_self: any, inst: Instance, p: string): number?
		local entry = base[inst]
		return if entry ~= nil then entry[p] else nil
	end
	function self.rebase(_self: any, inst: Instance, p: string, v: number)
		local entry = base[inst]
		if entry ~= nil then
			entry[p] = v
		end
	end
	function self.set(_self: any, alpha: number)
		self.Alpha = alpha
		for inst, entry in base do
			if inst.Parent ~= nil then
				for p, v in entry do
					(inst :: any)[p] = 1 - (1 - v) * alpha
				end
			end
		end
	end
	self:addTree(root)
	return self
end

return table.freeze(Motion)
]====]
return "WL_Motion part 1/1: " .. #v.Value

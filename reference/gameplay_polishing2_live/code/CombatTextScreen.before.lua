--!strict
--[[
	CombatTextScreen — hit and kill text over the HUD (designer screen CombatTextScreen):

	  HitText.Damage   one pooled copy per hit, at the hit point in the world (projected every frame so it
	                   sticks to the target), pops, rises and fades; the number is CombatFeedback.Damage
	                   (the damage after the hit-zone multiplier, Chat 32) or Amount
	  HitText.Crit     "Crit!" above a head-zone hit's number, which turns gold (CombatFeedback.Zone "Head")
	  HitText.Kill     "Kill!" pops by the crosshair when the viewer splats someone
	  PointsPopup      the splatted player's name + the viewer's score gain ("+1p"; "KILL" until a gain arrives)
	The authored labels are templates (hidden); copies are pooled. Blocked hits (spawn protection) show no
	number.
]]

local TweenService = game:GetService("TweenService")

local Format = require(script.Parent.Parent.Parent.ViewModels.Format)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

export type FrameInfo = { Dt: number, Now: number, Camera: Camera? }

type Pop = {
	Label: TextLabel,
	Scale: UIScale,
	Strokes: { UIStroke },
	World: Vector3?,
	Offset: Vector2, -- px added to the projected point (jitter, the crit tag's lift)
	Born: number,
	Life: number,
	Rise: number, -- px over the life
	Active: boolean,
}

type Fields = {
	_gui: ScreenGui,
	_root: GuiObject,
	_damage: { Pop },
	_crit: { Pop },
	_kill: TextLabel?,
	_killScale: UIScale?,
	_killUntil: number,
	_points: GuiObject?,
	_pointsName: TextLabel?,
	_pointsValue: TextLabel?,
	_pointsHome: UDim2?,
	_pointsUntil: number,
	_pointsVictim: number?,
	_pointsAt: number,
	_jitter: Random,
	_now: number,
	_hits: number,
	_kills: number,
}

local CombatTextScreen = {}
CombatTextScreen.__index = CombatTextScreen

export type CombatTextScreen = typeof(setmetatable({} :: Fields, CombatTextScreen))

local DAMAGE_POOL = 18
local CRIT_POOL = 6
local DAMAGE_LIFE = 0.75
local CRIT_LIFE = 0.85
local KILL_HOLD = 0.9
local POINTS_HOLD = 1.8
local POINTS_Y = 0.46 -- screen height fraction of the kill pop-up (authored 0.29); (Group 356 HUD) under its
-- Settings hint and above its weapon slots (at 0.37 it covered the Settings hint)
local GOLD = Color3.fromRGB(255, 200, 40)
local WHITE = Color3.new(1, 1, 1)

local function strokesOf(label: Instance): { UIStroke }
	local list: { UIStroke } = {}
	for _, child in label:GetDescendants() do
		if child:IsA("UIStroke") then
			table.insert(list, child)
		end
	end
	return list
end

local function newPop(template: TextLabel, parent: Instance, index: number): Pop
	local label = template:Clone()
	label.Name = template.Name .. "Pop" .. index
	label.Visible = false
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Parent = parent
	return {
		Label = label,
		Scale = Ui.scaleOf(label, "HudPop"),
		Strokes = strokesOf(label),
		World = nil,
		Offset = Vector2.zero,
		Born = 0,
		Life = DAMAGE_LIFE,
		Rise = 0,
		Active = false,
	}
end

local function setAlpha(pop: Pop, alpha: number)
	local transparency = 1 - math.clamp(alpha, 0, 1)
	pop.Label.TextTransparency = transparency
	for _, stroke in pop.Strokes do
		stroke.Transparency = transparency
	end
end

function CombatTextScreen.new(gui: ScreenGui): CombatTextScreen
	local root = Ui.gui(gui, "Screen") or (Instance.new("Frame") :: GuiObject)
	local hitText = Ui.gui(root, "HitText")
	local damageTemplate = Ui.find(hitText, "Damage")
	local critTemplate = Ui.find(hitText, "Crit")
	local kill = Ui.find(hitText, "Kill")
	local fields: Fields = {
		_gui = gui,
		_root = root,
		_damage = {},
		_crit = {},
		_kill = if kill ~= nil and kill:IsA("TextLabel") then kill else nil,
		_killScale = nil,
		_killUntil = 0,
		_points = Ui.gui(root, "PointsPopup"),
		_pointsName = nil,
		_pointsValue = nil,
		_pointsHome = nil,
		_pointsUntil = 0,
		_pointsVictim = nil,
		_pointsAt = -math.huge,
		_jitter = Random.new(34),
		_now = 0,
		_hits = 0,
		_kills = 0,
	}
	local self = setmetatable(fields, CombatTextScreen)
	-- Damage / crit copies live directly under the screen root (placed in pixels).
	if damageTemplate ~= nil and damageTemplate:IsA("TextLabel") then
		damageTemplate.Visible = false
		for index = 1, DAMAGE_POOL do
			table.insert(self._damage, newPop(damageTemplate, root, index))
		end
	end
	if critTemplate ~= nil and critTemplate:IsA("TextLabel") then
		critTemplate.Visible = false
		for index = 1, CRIT_POOL do
			table.insert(self._crit, newPop(critTemplate, root, index))
		end
	end
	local killLabel = self._kill
	if killLabel ~= nil then
		killLabel.Visible = false
		self._killScale = Ui.scaleOf(killLabel, "HudPop")
	end
	local points = self._points
	if points ~= nil then
		points.Visible = false
		-- A little lower than authored: the top-10 bar's last slot sits where the designer put it.
		points.Position = UDim2.new(points.Position.X.Scale, points.Position.X.Offset, POINTS_Y, 0)
		self._pointsHome = points.Position
		local name = points:FindFirstChild("PlayerName")
		local value = points:FindFirstChild("Points")
		self._pointsName = if name ~= nil and name:IsA("TextLabel") then name else nil
		self._pointsValue = if value ~= nil and value:IsA("TextLabel") then value else nil
	end
	return self
end

local function take(pool: { Pop }): Pop?
	local oldest: Pop? = nil
	for _, pop in pool do
		if not pop.Active then
			return pop
		end
		if oldest == nil or pop.Born < (oldest :: Pop).Born then
			oldest = pop
		end
	end
	return oldest -- every copy is busy: reuse the oldest
end

local function start(pop: Pop, world: Vector3?, offset: Vector2, now: number, life: number, rise: number)
	pop.World = world
	pop.Offset = offset
	pop.Born = now
	pop.Life = life
	pop.Rise = rise
	pop.Active = true
	pop.Label.Visible = false -- placed by the next Step
	setAlpha(pop, 1)
end

--[[
	A hit by the viewer (CombatFeedback). `zone` "Head" = a crit. `world` = the hit point; without one
	the number appears by the crosshair.
]]
function CombatTextScreen.OnHit(self: CombatTextScreen, damage: number, zone: string?, world: Vector3?, blocked: boolean, now: number)
	if blocked or damage ~= damage or damage <= 0 then
		return
	end
	local pop = take(self._damage)
	if pop == nil then
		return
	end
	self._hits += 1
	local crit = zone == "Head"
	local jitter = Vector2.new(self._jitter:NextNumber(-18, 18), self._jitter:NextNumber(-8, 6))
	start(pop, world, jitter, now, DAMAGE_LIFE, 46)
	pop.Label.Text = Format.thousands(math.floor(damage + 0.5))
	pop.Label.TextColor3 = if crit then GOLD else WHITE
	if crit then
		local tag = take(self._crit)
		if tag ~= nil then
			start(tag, world, jitter + Vector2.new(0, -30), now, CRIT_LIFE, 52)
			tag.Label.TextColor3 = GOLD
		end
	end
end

-- The viewer splatted `victimName` (id `victimId`): Kill! by the crosshair and the name pop-up.
function CombatTextScreen.OnKill(self: CombatTextScreen, victimId: number, victimName: string, now: number)
	if self._pointsVictim == victimId and now - self._pointsAt < 0.6 then
		return -- CombatFeedback.Killed and CombatantEliminated both report it
	end
	self._kills += 1
	self._pointsVictim = victimId
	self._pointsAt = now
	local kill = self._kill
	if kill ~= nil then
		kill.Visible = true
		kill.TextTransparency = 0
		for _, stroke in strokesOf(kill) do
			stroke.Transparency = 0
		end
		self._killUntil = now + KILL_HOLD
		local scale = self._killScale
		if scale ~= nil then
			if UiFx.IsReducedMotion() then
				scale.Scale = 1
			else
				scale.Scale = 1.6
				TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end
	end
	local points = self._points
	if points ~= nil then
		if self._pointsName ~= nil then
			UiFx.SetText(self._pointsName :: TextLabel, victimName)
		end
		if self._pointsValue ~= nil then
			UiFx.SetText(self._pointsValue :: TextLabel, "KILL")
		end
		points.Visible = true
		self._pointsUntil = now + POINTS_HOLD
		local home = self._pointsHome or points.Position
		if UiFx.IsReducedMotion() then
			points.Position = home
		else
			points.Position = home + UDim2.fromScale(0.25, 0)
			TweenService:Create(points, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = home }):Play()
		end
	end
end

-- The viewer's score grew by `gain` (MatchScoreUpdated): the open pop-up shows it.
function CombatTextScreen.OnPoints(self: CombatTextScreen, gain: number, now: number)
	if gain <= 0 or self._points == nil or now >= self._pointsUntil then
		return
	end
	local value = self._pointsValue
	if value ~= nil then
		UiFx.SetText(value, "+" .. Format.thousands(gain) .. "p")
		Ui.pop(value, 1.35, 0.25)
	end
	self._pointsUntil = math.max(self._pointsUntil, now + 1.2)
end

local function stepPop(self: CombatTextScreen, pop: Pop, camera: Camera?, now: number)
	local t = now - pop.Born
	if t >= pop.Life then
		pop.Active = false
		pop.Label.Visible = false
		return
	end
	local point: Vector2? = nil
	if pop.World ~= nil and camera ~= nil then
		local projected, onScreen = camera:WorldToViewportPoint(pop.World :: Vector3)
		if onScreen and projected.Z > 0 then
			point = Vector2.new(projected.X, projected.Y)
		end
	elseif camera ~= nil then
		point = camera.ViewportSize / 2 + Vector2.new(70, -40)
	end
	if point == nil then
		pop.Label.Visible = false
		return
	end
	local origin = self._root.AbsolutePosition
	local u = t / pop.Life
	local rise = pop.Rise * (1 - (1 - u) * (1 - u))
	local at = (point :: Vector2) - origin + pop.Offset - Vector2.new(0, rise)
	pop.Label.Position = UDim2.fromOffset(at.X, at.Y)
	pop.Label.Visible = true
	-- Pop: 0.55 -> 1.18 -> 1 in the first 0.18 s; fade over the last 35 %.
	local scale = if t < 0.09 then 0.55 + (1.18 - 0.55) * (t / 0.09) elseif t < 0.18 then 1.18 - 0.18 * ((t - 0.09) / 0.09) else 1
	pop.Scale.Scale = if UiFx.IsReducedMotion() then 1 else scale
	setAlpha(pop, if u > 0.65 then 1 - (u - 0.65) / 0.35 else 1)
end

function CombatTextScreen.Step(self: CombatTextScreen, frame: FrameInfo)
	local now = frame.Now
	self._now = now
	local camera = frame.Camera
	for _, pop in self._damage do
		if pop.Active then
			stepPop(self, pop, camera, now)
		end
	end
	for _, pop in self._crit do
		if pop.Active then
			stepPop(self, pop, camera, now)
		end
	end
	local kill = self._kill
	if kill ~= nil and kill.Visible then
		local left = self._killUntil - now
		if left <= 0 then
			kill.Visible = false
		elseif left < 0.25 then
			local transparency = 1 - left / 0.25
			kill.TextTransparency = transparency
			for _, stroke in strokesOf(kill) do
				stroke.Transparency = transparency
			end
		end
	end
	local points = self._points
	if points ~= nil and points.Visible and now >= self._pointsUntil then
		points.Visible = false
	end
end

function CombatTextScreen.Reset(self: CombatTextScreen)
	for _, pop in self._damage do
		pop.Active = false
		pop.Label.Visible = false
	end
	for _, pop in self._crit do
		pop.Active = false
		pop.Label.Visible = false
	end
	if self._kill ~= nil then
		(self._kill :: TextLabel).Visible = false
	end
	if self._points ~= nil then
		(self._points :: GuiObject).Visible = false
	end
end

function CombatTextScreen.Inspect(self: CombatTextScreen): { [string]: any }
	local active = 0
	local texts: { string } = {}
	for _, pop in self._damage do
		if pop.Active then
			active += 1
			table.insert(texts, pop.Label.Text)
		end
	end
	local crits = 0
	for _, pop in self._crit do
		if pop.Active then
			crits += 1
		end
	end
	return {
		Hits = self._hits,
		Kills = self._kills,
		ActiveNumbers = active,
		Numbers = texts,
		ActiveCrits = crits,
		KillShown = self._kill ~= nil and (self._kill :: TextLabel).Visible,
		PointsShown = self._points ~= nil and (self._points :: GuiObject).Visible,
		PointsName = if self._pointsName ~= nil then (self._pointsName :: TextLabel).Text else nil,
		PointsValue = if self._pointsValue ~= nil then (self._pointsValue :: TextLabel).Text else nil,
	}
end

return CombatTextScreen

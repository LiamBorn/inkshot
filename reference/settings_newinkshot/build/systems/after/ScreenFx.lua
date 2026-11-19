--!strict
--[[
	ScreenFx — full-screen feedback that the HUD does not draw (INKWAVE src/fx/screenfx.js):

	  * kill-confirm edge flash in the local ink colour (ScreenGui below the HUD),
	  * hurt contrast pulse on heavy hits, GO saturation pop, respawn brightness pop,
	  * a slight ink tint + saturation while the local squid is submerged,
	  * a short blur pulse near explosions.

	The ink frame, lens splats, heartbeat vignette and death flood stay Chat 14's HealthFx /
	DeathScreen. Post effects (ColorCorrectionEffect "InkFxGrade", BlurEffect "InkFxBlur") live under
	the current camera and are disabled whenever idle; the tier flags (ScreenGrade / Blur) turn them
	off on low quality. Visual only.
	(2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the kill-confirm edge flash (this
	module's vignette) is drawn x the player's vignette scale (SettingsController.Readers: 1 = today,
	REDUCED_VIGNETTE_SCALE with REDUCED VIGNETTES on); the grade, the swim tint and the blur are not vignettes.
	Owner: Chat 19.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
-- (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the player's settings, nil-safe:
-- SettingsController.Readers (nil off the client tree: every setting then reads as today's game)
local SettingsReaders: any = (function(): any
	local controllers = script:FindFirstAncestor("Controllers")
	local holder = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
	local module = if holder ~= nil then holder:FindFirstChild("Readers") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, readers = pcall(require, module)
	return if ok then readers else nil
end)()

local CFG = FXConfig.Screen
local WHITE = Color3.new(1, 1, 1)
local GUI_NAME = "InkFxScreen"
local GRADE_NAME = "InkFxGrade"
local BLUR_NAME = "InkFxBlur"
local EPSILON = 1e-3

export type State = {
	Kill: number,
	Hurt: number,
	Go: number,
	Respawn: number,
	Swim: number,
	Blur: number,
	GradeEnabled: boolean,
	BlurEnabled: boolean,
	FlashVisible: boolean,
}

export type ScreenFx = {
	KillFlash: (self: ScreenFx, color: Color3) -> (),
	HurtPulse: (self: ScreenFx, strength: number) -> (),
	GoPop: (self: ScreenFx) -> (),
	RespawnPop: (self: ScreenFx) -> (),
	SetSwim: (self: ScreenFx, active: boolean, color: Color3?) -> (),
	BlurPulse: (self: ScreenFx, strength: number) -> (),
	SetQuality: (self: ScreenFx, grade: boolean, blur: boolean) -> (),
	Step: (self: ScreenFx, dt: number) -> (),
	Reset: (self: ScreenFx) -> (),
	GetState: (self: ScreenFx) -> State,
	Destroy: (self: ScreenFx) -> (),
	_gui: ScreenGui,
	_edges: { Frame },
	_grade: ColorCorrectionEffect,
	_blur: BlurEffect,
	_kill: number,
	_killRising: boolean,
	_killColor: Color3,
	_hurt: number,
	_go: number,
	_respawn: number,
	_swim: number,
	_swimTarget: number,
	_swimColor: Color3,
	_blurAmount: number,
	_gradeAllowed: boolean,
	_blurAllowed: boolean,
	_host: () -> Instance?,
}

local ScreenFx = {}
ScreenFx.__index = ScreenFx

local function edge(parent: Instance, name: string, size: UDim2, position: UDim2, anchor: Vector2, rotation: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = WHITE
	frame.BackgroundTransparency = 1
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.45, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	frame.Parent = parent
	return frame
end

local function currentCamera(): Instance?
	return Workspace.CurrentCamera
end

-- `host` returns where the post effects live (default: the current camera; specs pass a detached folder).
function ScreenFx.new(playerGui: Instance, host: (() -> Instance?)?): ScreenFx
	local self = setmetatable({}, ScreenFx) :: any
	self._host = host or currentCamera
	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = CFG.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	local t = CFG.KillFlash.Thickness
	self._edges = {
		edge(gui, "Top", UDim2.fromScale(1, t), UDim2.fromScale(0, 0), Vector2.zero, 90),
		edge(gui, "Bottom", UDim2.fromScale(1, t), UDim2.fromScale(0, 1), Vector2.new(0, 1), -90),
		edge(gui, "Left", UDim2.fromScale(t * 0.6, 1), UDim2.fromScale(0, 0), Vector2.zero, 0),
		edge(gui, "Right", UDim2.fromScale(t * 0.6, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180),
	}
	gui.Parent = playerGui
	self._gui = gui

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = GRADE_NAME
	grade.Enabled = false
	self._grade = grade
	local blur = Instance.new("BlurEffect")
	blur.Name = BLUR_NAME
	blur.Enabled = false
	blur.Size = 0
	self._blur = blur

	self._kill = 0
	self._killRising = false
	self._killColor = WHITE
	self._hurt = 0
	self._go = 0
	self._respawn = 0
	self._swim = 0
	self._swimTarget = 0
	self._swimColor = WHITE
	self._blurAmount = 0
	self._gradeAllowed = true
	self._blurAllowed = true
	return self :: ScreenFx
end

function ScreenFx.KillFlash(self: ScreenFx, color: Color3)
	self._killColor = color
	self._killRising = true
	for _, frame in self._edges do
		frame.BackgroundColor3 = color
	end
end

function ScreenFx.HurtPulse(self: ScreenFx, strength: number)
	self._hurt = math.clamp(math.max(self._hurt, strength), 0, 1)
end

function ScreenFx.GoPop(self: ScreenFx)
	self._go = 1
end

function ScreenFx.RespawnPop(self: ScreenFx)
	self._respawn = 1
end

function ScreenFx.SetSwim(self: ScreenFx, active: boolean, color: Color3?)
	self._swimTarget = if active then 1 else 0
	if color then
		self._swimColor = color
	end
end

function ScreenFx.BlurPulse(self: ScreenFx, strength: number)
	self._blurAmount = math.clamp(math.max(self._blurAmount, strength), 0, 1)
end

function ScreenFx.SetQuality(self: ScreenFx, grade: boolean, blur: boolean)
	self._gradeAllowed = grade
	self._blurAllowed = blur
end

local function decay(value: number, seconds: number, dt: number): number
	if value <= 0 then
		return 0
	end
	return math.max(0, value - dt / math.max(seconds, EPSILON))
end

local function attachToCamera(self: ScreenFx, effect: PostEffect, enabled: boolean)
	local camera = self._host()
	if enabled and camera and effect.Parent ~= camera then
		effect.Parent = camera
	end
	effect.Enabled = enabled
end

function ScreenFx.Step(self: ScreenFx, dt: number)
	-- Kill flash: fast attack to 1, then decay.
	local flash = CFG.KillFlash
	if self._killRising then
		self._kill = math.min(1, self._kill + dt / math.max(flash.Attack, EPSILON))
		if self._kill >= 1 then
			self._killRising = false
		end
	else
		self._kill = decay(self._kill, flash.Decay, dt)
	end
	-- (2026-11-18, NewInkShot Settings: REDUCED VIGNETTES) the edge flash x the player's vignette scale (1 = today)
	local alpha = self._kill * flash.Peak * (if SettingsReaders ~= nil then SettingsReaders.vignetteScale() else 1)
	local visible = alpha > EPSILON
	if self._gui.Enabled ~= visible then
		self._gui.Enabled = visible
	end
	if visible then
		for _, frame in self._edges do
			frame.BackgroundTransparency = 1 - alpha
		end
	end

	self._hurt = decay(self._hurt, CFG.HurtPulse.Decay, dt)
	self._go = decay(self._go, CFG.GoPop.Decay, dt)
	self._respawn = decay(self._respawn, CFG.RespawnPop.Decay, dt)
	local k = 1 - math.exp(-CFG.SwimTint.Rate * dt)
	self._swim += (self._swimTarget - self._swim) * k
	if math.abs(self._swim - self._swimTarget) < EPSILON then
		self._swim = self._swimTarget
	end

	local gradeActive = self._gradeAllowed
		and (self._hurt > EPSILON or self._go > EPSILON or self._respawn > EPSILON or self._swim > EPSILON)
	if gradeActive then
		local grade = self._grade
		grade.Contrast = self._hurt * CFG.HurtPulse.Contrast
		grade.Saturation = self._go * CFG.GoPop.Saturation
			+ self._respawn * CFG.RespawnPop.Saturation
			+ self._swim * CFG.SwimTint.Saturation
		grade.Brightness = self._respawn * CFG.RespawnPop.Brightness
		grade.TintColor = WHITE:Lerp(self._swimColor, self._swim * CFG.SwimTint.Mix)
	end
	if self._grade.Enabled ~= gradeActive then
		attachToCamera(self, self._grade, gradeActive)
	elseif gradeActive and self._grade.Parent ~= self._host() then
		attachToCamera(self, self._grade, true)
	end

	self._blurAmount = decay(self._blurAmount, CFG.Blur.Decay, dt)
	local blurActive = self._blurAllowed and self._blurAmount > EPSILON
	if blurActive then
		self._blur.Size = self._blurAmount * CFG.Blur.Size
	end
	if self._blur.Enabled ~= blurActive then
		attachToCamera(self, self._blur, blurActive)
	end
end

function ScreenFx.Reset(self: ScreenFx)
	self._kill = 0
	self._killRising = false
	self._hurt = 0
	self._go = 0
	self._respawn = 0
	self._swim = 0
	self._swimTarget = 0
	self._blurAmount = 0
	self:Step(0)
end

function ScreenFx.GetState(self: ScreenFx): State
	return {
		Kill = self._kill,
		Hurt = self._hurt,
		Go = self._go,
		Respawn = self._respawn,
		Swim = self._swim,
		Blur = self._blurAmount,
		GradeEnabled = self._grade.Enabled,
		BlurEnabled = self._blur.Enabled,
		FlashVisible = self._gui.Enabled,
	}
end

function ScreenFx.Destroy(self: ScreenFx)
	self._gui:Destroy()
	self._grade:Destroy()
	self._blur:Destroy()
end

return ScreenFx

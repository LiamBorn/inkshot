--!strict
--[[
	InspectVignette — the soft darkening of the screen's edges while the Showcase gun inspect has the gun up (weapon
	inspect build, 2026-11-10; reference/weapon_inspect/PLAN.md §3; the amount is InspectConfig.Showcase.Vignette, eased
	with the camera's push-in by WeaponController).

	Four black edge strips with a gradient (CrateOverlay's way: no image asset), in their own ScreenGui behind the HUD
	(UIController.Theme.DisplayOrder.Fx). Built on the first non-zero amount; properties are written only when the
	amount changes. Cosmetic: nothing here takes input, and every call is safe before the PlayerGui exists.

		InspectVignette.set(amount)     0..1 = how dark the very edge is (0 hides it)
		InspectVignette.get(): number   the amount on screen
		InspectVignette.amountFor(value): number   (2026-11-18) what set(value) draws (REDUCED VIGNETTES)
	(2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the amount drawn is x the player's
	vignette scale (SettingsController.Readers: 1 = today, REDUCED_VIGNETTE_SCALE while ReducedVignettes is on); set() is
	called every frame of an inspect, so a change of the setting shows at once.
	Owner: weapon inspect build (lead).
]]

local Players = game:GetService("Players")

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

local InspectVignette = {}

local GUI_NAME = "InspectVignette"
local DISPLAY_ORDER = 4 -- UIController.Theme.DisplayOrder.Fx: full-screen effects, behind the HUD (6)
local STEP = 200 -- amounts are rounded to 1 / STEP: no property write for a change nobody can see

-- name, position, size, the gradient's rotation (opaque at the screen's edge, clear toward the middle)
local EDGES: { { any } } = {
	{ "Top", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.3), 90 },
	{ "Bottom", UDim2.fromScale(0, 0.7), UDim2.fromScale(1, 0.3), -90 },
	{ "Left", UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1), 0 },
	{ "Right", UDim2.fromScale(0.78, 0), UDim2.fromScale(0.22, 1), 180 },
}

local gui: ScreenGui? = nil
local frames: { Frame } = {}
local amount = 0

local function build(): boolean
	local existing = gui
	if existing ~= nil then
		if existing.Parent ~= nil then
			return true
		end
		gui = nil -- destroyed with its PlayerGui: build it again
		table.clear(frames)
	end
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	if playerGui == nil then
		return false
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.ResetOnSpawn = false
	screen.DisplayOrder = DISPLAY_ORDER
	screen.Enabled = false
	for _, edge in EDGES do
		local strip = Instance.new("Frame")
		strip.Name = edge[1]
		strip.Position = edge[2]
		strip.Size = edge[3]
		strip.BackgroundColor3 = Color3.new(0, 0, 0)
		strip.BackgroundTransparency = 1
		strip.BorderSizePixel = 0
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = edge[4]
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.45, 0.62),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = strip
		strip.Parent = screen
		table.insert(frames, strip)
	end
	screen.Parent = playerGui
	gui = screen
	return true
end

-- (2026-11-18, NewInkShot Settings: REDUCED VIGNETTES) The amount drawn for `value`: clamped to 0..1, x the player's
-- vignette scale (1 = today), rounded to 1 / STEP.
function InspectVignette.amountFor(value: number): number
	local v = if value == value then math.clamp(value, 0, 1) else 0
	if SettingsReaders ~= nil then
		v *= SettingsReaders.vignetteScale()
	end
	return math.floor(v * STEP + 0.5) / STEP
end

-- How dark the very edge of the screen is, 0..1 (0 hides the strips).
function InspectVignette.set(value: number)
	local v = InspectVignette.amountFor(value)
	if v == amount then
		return
	end
	if v > 0 and not build() then
		return
	end
	amount = v
	local screen = gui
	if screen == nil then
		return
	end
	screen.Enabled = v > 0
	for _, strip in frames do
		strip.BackgroundTransparency = 1 - v
	end
end

function InspectVignette.get(): number
	return amount
end

return table.freeze(InspectVignette)

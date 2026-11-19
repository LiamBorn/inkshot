-- Top 3 stage, Edit-mode preview (t3-stage, 2026-10-21). Paste into execute_luau (Edit datamodel); no playtest.
-- Builds a non-Archivable clone of a map in the Workspace, three Mannequin stand-ins driven by the REAL
-- MatchHud.MatchEndShow Top 3 mode (spot lookup, formation, camera, drop-in timing; no animations, no ink VFX), steps it
-- to part time L, points the Edit camera through the show's camera, and marks each player's FeetPoints() (where the
-- plates' anchors go) in a ScreenGui. Then screen_capture. Run again with CLEANUP = true to remove it all and give
-- the Edit camera back.
-- Other sessions' full-screen preview GUIs in StarterGui (e.g. a "Sky" backdrop) hide the 3D view: capture when none
-- is up. State lives in _G.T3StagePreview between calls.
local CLEANUP = false
local MAP = "TidewaterPlaza"
local SPOT = "AlphaStage" -- a map.Showcase.Top3 part name (nil / unknown = the spawn-pad fallback)
local L = 2.6 -- part time: everyone has landed at 2.0 (1st); the end pose is l = Top3.Camera.PushTime (1.6)
local OFFSET = Vector3.new(3000, 0, 0) -- the copy stands aside (another session's copy at the authored spot would z-fight)

local camera = workspace.CurrentCamera
local previous = _G.T3StagePreview
if previous ~= nil then
	pcall(function()
		previous.Show:Leave()
	end)
	if previous.Root then
		previous.Root:Destroy()
	end
	if previous.Gui then
		previous.Gui:Destroy()
	end
	local saved = previous.Saved
	camera.CFrame, camera.FieldOfView, camera.Focus = saved.CFrame, saved.Fov, saved.Focus
	_G.T3StagePreview = nil
end
if CLEANUP then
	return "cleaned up"
end
local state: any = { Saved = { CFrame = camera.CFrame, Fov = camera.FieldOfView, Focus = camera.Focus } }
_G.T3StagePreview = state

local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = FreshRequire.new()
local Hud = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local MatchEndShow = loader:Require(Hud.MatchEndShow)
local Mannequin = loader:Require(game.ReplicatedStorage.Shared.Characters.Mannequin)

local root = Instance.new("Folder")
root.Name = "T3StagePreview"
root.Archivable = false
local map = game.ServerStorage.Maps[MAP]:Clone()
map.Name = "T3PreviewMap"
map:PivotTo(map:GetPivot() + OFFSET) -- the spots move with it
map.Parent = root
local puppets = Instance.new("Folder")
puppets.Name = "Puppets"
puppets.Parent = root
root.Parent = workspace
state.Root = root

local INK = { [1] = Color3.fromRGB(162, 240, 12), [2] = Color3.fromRGB(253, 58, 228) }
local visuals: any = {}
function visuals.CreateDisplayPuppet(_self: any, options: any)
	local model = Mannequin.build({ Shirt = options.Color, Pants = Color3.fromRGB(38, 40, 52), Shoes = Color3.fromRGB(20, 20, 26) })
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	local base = model:GetPivot() -- built with its feet at the origin
	model.Parent = puppets
	model:PivotTo(options.CFrame * base)
	local handle: any = {}
	function handle.SetCFrame(_h: any, cframe: CFrame)
		model:PivotTo(cframe * base)
	end
	function handle.Destroy(_h: any)
		model:Destroy()
	end
	return handle
end
function visuals.SetLiveHidden(_self: any, _hidden: boolean) end
local mode = "Fixed"
local controller: any = {}
function controller.GetMode(_c: any)
	return mode
end
function controller.SetMode(_c: any, m: string)
	mode = m
end
function controller.GetCamera(_c: any)
	return camera
end

local show = MatchEndShow.new({
	Visuals = visuals,
	Camera = controller,
	Workspace = workspace,
	RenderStep = false,
	GuiOrigin = function(): Vector2
		return Vector2.zero
	end,
	Effects = false,
	LowQuality = function(): boolean
		return false
	end,
})
state.Show = show
show:SetMap(map)
show:PrepareLineup({
	{ CombatantId = 1, TeamId = 1, WeaponId = "InkSniper" },
	{ CombatantId = 2, TeamId = 2, WeaponId = "InkShotgun" },
	{ CombatantId = 3, TeamId = 1, WeaponId = "InkAK" },
}, INK, { Style = "Top3" })
-- no CardPoints: the formation's own (on a 16:9 view these are the Figma frame's plate anchors)
show:Enter("Lineup", { CardPoints = {}, Viewport = camera.ViewportSize, Style = "Top3", Spot = SPOT })
show:Step("Lineup", L, 1 / 60, false)
local feet = show:FeetPoints()

local gui = Instance.new("ScreenGui")
gui.Name = "T3StagePreviewGui"
gui.IgnoreGuiInset = true
gui.Archivable = false
gui.DisplayOrder = 50
for rank, word in { "1st", "2nd", "3rd" } do
	local point = feet[rank]
	if point ~= nil then
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromOffset(point.X, point.Y)
		dot.Size = UDim2.fromOffset(16, 16)
		dot.BackgroundColor3 = Color3.fromRGB(255, 225, 0)
		dot.BorderSizePixel = 0
		Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
		Instance.new("UIStroke", dot).Thickness = 2
		dot.Parent = gui
		local text = Instance.new("TextLabel")
		text.AnchorPoint = Vector2.new(0.5, 0)
		text.Position = UDim2.fromOffset(point.X, point.Y + 12)
		text.Size = UDim2.fromOffset(200, 22)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.FredokaOne
		text.TextSize = 20
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeTransparency = 0
		text.Text = word .. " feet (plate anchor)"
		text.Parent = gui
	end
end
gui.Parent = game.StarterGui
state.Gui = gui

local info = show:Inspect()
local out = { "source " .. tostring(info.Top3 and info.Top3.Source) .. ", start scale " .. tostring(info.Top3 and info.Top3.StartScale) }
for rank = 1, 3 do
	table.insert(out, string.format("rank %d stand %s %s, feet px %s", rank, tostring(info.Top3.Stand[rank]), tostring(info.Top3.Phases[rank]), tostring(feet[rank])))
end
table.insert(out, "errors: " .. table.concat(info.Errors, " | "))
return table.concat(out, "\n")

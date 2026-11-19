-- Edit-mode preview of the stage map's Super Jump markers for a 10 v 10 team (2026-10-11, super_jump_all_pins).
-- Run in execute_luau (Edit). Builds the real MapView (FreshRequire) into a non-Archivable StarterGui folder, with the
-- live template's Marker1, and places: the base + 6 teammates on the base pad (a crowd), 3 teammates elsewhere (one
-- splatted, one hovered). World X / Z are used directly as screen px (no camera needed). Delete with
-- game.StarterGui.SJPinsPreview:Destroy() after the screen capture.
local StarterGui = game:GetService("StarterGui")
local old = StarterGui:FindFirstChild("SJPinsPreview")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "SJPinsPreview"
folder.Archivable = false
folder.Parent = StarterGui

local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local Folder = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
local MapView = loader:Require(Folder.MapView)
local MapProjection = loader:Require(Folder.MapProjection)

local view = MapView.new(folder, function() end)
view:SetDiorama(StarterGui.UI.StageMapScreen.Screen.Marker1)
local viewport = workspace.CurrentCamera.ViewportSize

local function pin(index, kind, label, valid, status)
	return {
		Index = index,
		Kind = kind,
		CombatantId = if kind == "Combatant" then index * 10 else nil,
		Label = label,
		Alive = status == nil or status == "",
		Jumping = false,
		Status = status or "",
		Valid = valid,
	}
end
local names = { "iceAlien72", "camila", "nakizu77", "Bot Coral", "Bot Reef", "Bot Squid", "Bot Kelp", "Bot Tide", "Bot Wave" }
local base = Vector3.new(viewport.X * 0.5, 0, viewport.Y * 0.84)
local pins = { pin(0, "Spawn", "BASE", true) }
local world = { [0] = base }
local keys = { [0] = "0" }
local avatars = {}
for index = 1, 9 do
	local splatted = index == 8
	table.insert(pins, pin(index, "Combatant", names[index], not splatted, if splatted then "4" else nil))
	keys[index] = tostring(index)
	avatars[index] = ({ 156, 1, 261, 0, 0, 0, 0, 0, 0 })[index]
end
for index = 1, 6 do
	world[index] = base + Vector3.new((index % 3) * 6 - 6, 0, 0) -- standing on the pad
end
world[7] = Vector3.new(viewport.X * 0.30, 0, viewport.Y * 0.42)
world[8] = Vector3.new(viewport.X * 0.66, 0, viewport.Y * 0.30)
world[9] = Vector3.new(viewport.X * 0.70, 0, viewport.Y * 0.34) -- near 8: a small crowd of two
local frame = {
	K = 1,
	Viewport = viewport,
	Projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176 }, Vector3.zAxis, 1),
	Pins = pins,
	PinWorld = world,
	SelfWorld = base + Vector3.new(4, 0, 0),
	SelfFacing = Vector3.new(0, 0, -1),
	Hover = 7,
	Cursor = nil,
	ShowArc = true,
	TeamColor = Color3.fromRGB(166, 240, 26),
	Marks = {},
	Pads = {},
	Title = "",
	Hint = "",
	ShowHeader = false,
	Planning = false,
	PlannedIndex = nil,
	ServerNow = 0,
	Project = function(w)
		return w.X, w.Z, true
	end,
	PinAvatar = avatars,
	KeyText = keys,
}
for _ = 1, 3 do
	view:Update(frame)
	task.wait(0.3)
end
view:Update(frame)
local gui = folder:FindFirstChildOfClass("ScreenGui")
local shown = 0
for _, child in gui.Overlay:GetChildren() do
	if child:IsA("CanvasGroup") and child.Visible then
		shown += 1
	end
end
return string.format("viewport %dx%d, %d markers shown", viewport.X, viewport.Y, shown)

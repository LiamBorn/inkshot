-- Runtime-like preview (gs-import): the draft laid out on a TW × TH "screen" (a clipped holder Frame scaled down to the
-- Edit viewport), Board "Fit" = f = min(TW / 1920, TH / 1080), the binder's Purple base (white) and splat placement
-- emulated, then the game's own UiScale.ApplyAll(gui, f), as UiScreens' UiScale.Attach does at runtime.
-- TW / TH = 2560 / 1440 or 1280 / 720; "off" removes the copy.
local TW, TH = __TW__, __TH__
local old = game.StarterGui:FindFirstChild("GS_ImportPreview")
if old then old:Destroy() end
if TW == 0 then return "preview removed" end
local src = game.StarterGui.UI.Drafts.GamemodesScreen_Selector
local gui = src:Clone()
gui.Name = "GS_ImportPreview"
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
local vp = workspace.CurrentCamera.ViewportSize
local holder = Instance.new("Frame")
holder.Name = "Holder"
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = UDim2.fromScale(0.5, 0.5)
holder.Size = UDim2.fromOffset(TW, TH)
holder.BackgroundTransparency = 1
holder.ClipsDescendants = true
holder.Parent = gui
local view = Instance.new("UIScale")
view.Scale = math.min(vp.X / TW, vp.Y / TH)
view.Parent = holder
gui.Backdrop.Parent = holder
gui.Screen.Parent = holder
local f = math.min(TW / 1920, TH / 1080)
holder.Screen.Board:FindFirstChild("Fit").Scale = f
holder.Backdrop.BackgroundColor3 = Color3.new(1, 1, 1) -- the binder's Purple base
local u = TH / 1080
local fill = holder.Backdrop.Fill
fill.SplatBL:FindFirstChild("Scale").Scale = u
fill.SplatBL.Position = UDim2.new(0, 115 * u, 1, -95 * u)
fill.SplatBR:FindFirstChild("Scale").Scale = u
fill.SplatBR.Position = UDim2.new(1, -230 * u, 1, -140 * u)
holder.Screen.CloseX.Visible = true
-- the binder sizes the ✕ in screen px (Layout.fit CloseX); here: 64 px × f, 24 px × f in from the corner
holder.Screen.CloseX.Size = UDim2.fromOffset(64 * f, 64 * f)
holder.Screen.CloseX.Position = UDim2.new(1, -24 * f, 0, 24 * f)
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local mod = game.StarterPlayer:FindFirstChild("UiScale", true)
assert(mod and mod:IsA("ModuleScript"), "UiScale module not found")
local UiScale = F.new():Require(mod)
UiScale.ApplyAll(gui, f)
gui.Parent = game.StarterGui
local list = {}
for _, d in gui:GetDescendants() do
	if d:IsA("ImageLabel") then table.insert(list, d) end
end
game:GetService("ContentProvider"):PreloadAsync(list)
local border = holder.Screen.Board.Content.Cards.CaptureTheFlagCard.Body.Border:FindFirstChildOfClass("UIStroke")
local cxs = holder.Screen.CloseX:FindFirstChildOfClass("UIStroke")
return string.format("runtime preview %dx%d: f %.3f, view %.3f, module %s | CTF Border stroke %.2f (template 3) | CloseX stroke %.2f (Base 4 × f)",
	TW, TH, f, view.Scale, mod:GetFullName(), border.Thickness, cxs.Thickness)

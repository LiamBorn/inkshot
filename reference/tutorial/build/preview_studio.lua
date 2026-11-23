-- First-time tutorial: an Edit-mode look at TutorialView (2026-11-23; reference/tutorial/build/CHANGES.md).
-- Run AFTER push / install. It draws the tracker and a spotlight on a stand-in PLAY button in CoreGui (nothing in the
-- place changes), stepping on Heartbeat. Drive it from the Command Bar:
--   _G.TutorialPreview:SetProgress(1, true)    _G.TutorialPreview:Celebrate()    _G.TutorialPreview:SetFocus(nil)
-- Run again with CLOSE = true to remove it.
local CLOSE = false

local CoreGui = game:GetService("CoreGui")
local RunService = game:GetService("RunService")

for _, name in { "TutorialScreen", "TutorialPreviewTarget" } do
	local old = CoreGui:FindFirstChild(name)
	if old ~= nil then
		old:Destroy()
	end
end
if _G.TutorialPreviewConn ~= nil then
	_G.TutorialPreviewConn:Disconnect()
	_G.TutorialPreviewConn = nil
end
_G.TutorialPreview = nil
if CLOSE then
	return "closed"
end

local module = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.TutorialController.TutorialView
local View = loadstring(module.Source)() -- a fresh copy (require caches the old one in Edit)

local target = Instance.new("ScreenGui")
target.Name = "TutorialPreviewTarget"
target.IgnoreGuiInset = true
target.DisplayOrder = 40
local play = Instance.new("TextButton")
play.Name = "SpawnBtn"
play.AnchorPoint = Vector2.new(0.5, 1)
play.Position = UDim2.new(0.5, 0, 1, -48)
play.Size = UDim2.fromOffset(300, 96)
play.BackgroundColor3 = Color3.fromRGB(255, 214, 64)
play.Text = "PLAY"
play.TextSize = 54
play.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
play.TextColor3 = Color3.fromRGB(30, 30, 46)
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 18)
corner.Parent = play
play.Parent = target
target.Parent = CoreGui

local view = View.new(CoreGui, {
	Steps = { { Title = "GEAR UP" }, { Title = "PICK A MODE" }, { Title = "YOUR LOADOUT" } },
	OnSkip = function()
		print("[TutorialPreview] skip pressed")
	end,
})
view:Show()
view:SetProgress(1, true)
view:SetFocus({ Key = "Lobby.Play", Targets = { play }, Tooltip = "PRESS PLAY" })
_G.TutorialPreview = view
_G.TutorialPreviewConn = RunService.Heartbeat:Connect(function(dt)
	view:Step(dt)
end)
return "preview up: step 2 current, spotlight on a stand-in PLAY (CoreGui)"

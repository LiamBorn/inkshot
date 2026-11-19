-- Client datamodel, playtest: the InkShot Settings panel in the lobby. Opens it through the menu DevBridge, walks
-- every tab and control through the panel's own InkShotBridge, rebinds Reload to T (and back) through the real
-- KeyBindsController capture path, and returns a log. Inline-only (loadstring is blocked in play): paste as is.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local log = {}
local function say(...)
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, tostring(select(i, ...)))
	end
	table.insert(log, string.format("%5.2f ", os.clock() % 1000) .. table.concat(parts, " "))
end
local t0 = os.clock()
while pg:GetAttribute("LoadingDoneAt") == nil and os.clock() - t0 < 45 do
	task.wait(0.5)
end
say("loaded", pg:GetAttribute("LoadingDoneAt") ~= nil, "viewport", workspace.CurrentCamera.ViewportSize)
local menu = pg:FindFirstChild("InkMenu")
local menuBridge = menu and menu:FindFirstChild("DevBridge")
say("menu bridge", menuBridge ~= nil)
local opened = menuBridge and menuBridge:Invoke("Open", "Settings")
say("Open Settings ->", opened)
task.wait(3.5) -- the open wipe (~2.5 s) then the dropdown
local gui = pg:FindFirstChild("SettingsScreen")
say("SettingsScreen enabled", gui and gui.Enabled, "design", gui and gui:GetAttribute("Design"), "bound", gui and gui:GetAttribute("SettingsBound"))
local bridge = gui and gui:FindFirstChild("InkShotBridge")
if bridge == nil then
	return table.concat(log, "\n") .. "\nNO InkShotBridge"
end
local s = bridge:Invoke("State")
say("State tab", s.Tab, "phase", s.Phase, "rows", #s.Rows, "info", s.Info, "keybinds", s.KeyBinds, "xhPreview", s.CrosshairPreview)
local blur = workspace.CurrentCamera:FindFirstChild("InkShotSettingsBlur")
say("blur", blur and blur.Size)
-- GENERAL: a slider, a toggle, a choice, reset
say("FOV -> 1:", bridge:Invoke("Fraction", "FieldOfView", 1))
say("AimFovScale -> 0.5:", bridge:Invoke("Fraction", "AimFovScale", 0.5))
bridge:Invoke("Pick", "ToggleAim", true)
bridge:Invoke("Pick", "GraphicsQuality", "High")
local sc = player.PlayerScripts.Client.Controllers
local cam = sc.CameraController:FindFirstChild("DevBridge")
local function setting(key)
	if cam == nil then
		return "?"
	end
	local ok, v = pcall(function()
		return cam:Invoke("SettingsController", "GetValue", key)
	end)
	return if ok then v else ("err " .. tostring(v))
end
say("SettingsController FOV", setting("FieldOfView"), "AimFovScale", setting("AimFovScale"), "ToggleAim", setting("ToggleAim"), "Quality", setting("GraphicsQuality"))
bridge:Invoke("Focus", "FieldOfView")
bridge:Invoke("Press", "Reset")
task.wait(0.3)
say("after RESET FOV", setting("FieldOfView"))
-- tabs
for i = 2, 4 do
	bridge:Invoke("Tab", i)
	task.wait(0.9)
	local st = bridge:Invoke("State")
	say("tab", i, "rows", #st.Rows, "first", st.Rows[2], "info", st.Info, "xhPreview", st.CrosshairPreview)
end
bridge:Invoke("Tab", 2)
task.wait(0.9)
say("Crosshair length half ->", bridge:Invoke("Fraction", "CrosshairLength", 0.5))
-- CONTROLS: rebind Reload to T through the panel, then put it back
bridge:Invoke("Tab", 3)
task.wait(0.9)
say("Reload binds", table.concat(bridge:Invoke("Binds", "Reload") or {}, ","))
local listening = bridge:Invoke("Listen", "Reload", 1)
say("listening", listening)
bridge:Invoke("Captured", "T")
task.wait(0.2)
say("Reload binds after T", table.concat(bridge:Invoke("Binds", "Reload") or {}, ","))
bridge:Invoke("Listen", "Melee", 2)
bridge:Invoke("Captured", "T")
task.wait(0.2)
say("after T to Melee spare: Reload", table.concat(bridge:Invoke("Binds", "Reload") or {}, ","), "Melee", table.concat(bridge:Invoke("Binds", "Melee") or {}, ","))
-- RESET ALL on CONTROLS
bridge:Invoke("Press", "ResetAll")
bridge:Invoke("Press", "ResetAll")
task.wait(1.2)
say("after RESET ALL: Melee", table.concat(bridge:Invoke("Binds", "Melee") or {}, ","), "Reload", table.concat(bridge:Invoke("Binds", "Reload") or {}, ","))
-- back to GENERAL and reset the tab so the test profile keeps the defaults
bridge:Invoke("Tab", 1)
task.wait(0.9)
bridge:Invoke("Press", "ResetAll")
bridge:Invoke("Press", "ResetAll")
task.wait(1.2)
bridge:Invoke("Tab", 2)
task.wait(0.9)
bridge:Invoke("Press", "ResetAll")
bridge:Invoke("Press", "ResetAll")
task.wait(1.2)
say("defaults back: FOV", setting("FieldOfView"), "ToggleAim", setting("ToggleAim"), "Quality", setting("GraphicsQuality"), "Length", setting("CrosshairLength"))
-- anchors of the live screen
local bad = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
		bad += 1
		if bad <= 3 then
			say("anchor off:", d:GetFullName(), d.AnchorPoint)
		end
	end
end
say("anchors not 0.5,0.5:", bad)
-- close
bridge:Invoke("Tab", 1)
task.wait(0.6)
bridge:Invoke("Press", "Close")
task.wait(0.8)
say("after Close: enabled", gui.Enabled, "phase", bridge:Invoke("State").Phase, "blur", workspace.CurrentCamera:FindFirstChild("InkShotSettingsBlur") ~= nil)
return table.concat(log, "\n")

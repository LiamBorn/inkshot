local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["CameraController"]
if stage == nil or stage.Step ~= 1 then return "CameraController: commit out of order" end
local src = stage.Source
if #src ~= 56915 or sum(src) ~= 655968798 then return "CameraController: staged text is not the after file" end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local live = m.Source
if #live ~= 54515 or sum(live) ~= 3231574525 then return "CameraController: LIVE changed since it was staged: " .. #live .. " " .. sum(live) end
local fn, problem = loadstring(src)
if not fn then return "CameraController: compile error: " .. tostring(problem) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
_G.FPP["CameraController"] = nil
return "CameraController: written " .. #m.Source .. " " .. sum(m.Source)

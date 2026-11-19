local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["CameraEffects"]
if stage == nil or stage.Step ~= 1 then return "CameraEffects: commit out of order" end
local src = stage.Source
if #src ~= 6747 or sum(src) ~= 967700885 then return "CameraEffects: staged text is not the after file" end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.CameraEffects
local live = m.Source
if #live ~= 4016 or sum(live) ~= 4103778092 then return "CameraEffects: LIVE changed since it was staged: " .. #live .. " " .. sum(live) end
local fn, problem = loadstring(src)
if not fn then return "CameraEffects: compile error: " .. tostring(problem) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
_G.FPP["CameraEffects"] = nil
return "CameraEffects: written " .. #m.Source .. " " .. sum(m.Source)

local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["FirstPerson"]
if stage == nil or stage.Step ~= 1 then return "FirstPerson: commit out of order" end
local src = stage.Source
if #src ~= 20551 or sum(src) ~= 220274304 then return "FirstPerson: staged text is not the after file" end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.FirstPerson
local live = m.Source
if #live ~= 15480 or sum(live) ~= 3274123304 then return "FirstPerson: LIVE changed since it was staged: " .. #live .. " " .. sum(live) end
local fn, problem = loadstring(src)
if not fn then return "FirstPerson: compile error: " .. tostring(problem) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
_G.FPP["FirstPerson"] = nil
return "FirstPerson: written " .. #m.Source .. " " .. sum(m.Source)

local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["WeaponController"]
if stage == nil or stage.Step ~= 1 then return "WeaponController: commit out of order" end
local src = stage.Source
if #src ~= 107306 or sum(src) ~= 1469378710 then return "WeaponController: staged text is not the after file" end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController
local live = m.Source
if #live ~= 106259 or sum(live) ~= 2154648857 then return "WeaponController: LIVE changed since it was staged: " .. #live .. " " .. sum(live) end
local fn, problem = loadstring(src)
if not fn then return "WeaponController: compile error: " .. tostring(problem) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
_G.FPP["WeaponController"] = nil
return "WeaponController: written " .. #m.Source .. " " .. sum(m.Source)

local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.CameraEffects
local src = m.Source
if #src ~= 4016 or sum(src) ~= 4103778092 then return "CameraEffects: LIVE is not the before file: " .. #src .. " " .. sum(src) end
_G.FPP["CameraEffects"] = { Source = src, Step = 0 }
return "CameraEffects: staged " .. #src

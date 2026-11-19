local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local src = m.Source
if #src ~= 54515 or sum(src) ~= 3231574525 then return "CameraController: LIVE is not the before file: " .. #src .. " " .. sum(src) end
_G.FPP["CameraController"] = { Source = src, Step = 0 }
return "CameraController: staged " .. #src

local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.FirstPerson
local src = m.Source
if #src ~= 15480 or sum(src) ~= 3274123304 then return "FirstPerson: LIVE is not the before file: " .. #src .. " " .. sum(src) end
_G.FPP["FirstPerson"] = { Source = src, Step = 0 }
return "FirstPerson: staged " .. #src

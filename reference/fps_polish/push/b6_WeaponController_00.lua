local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController
local src = m.Source
if #src ~= 106259 or sum(src) ~= 2154648857 then return "WeaponController: LIVE is not the before file: " .. #src .. " " .. sum(src) end
_G.FPP["WeaponController"] = { Source = src, Step = 0 }
return "WeaponController: staged " .. #src

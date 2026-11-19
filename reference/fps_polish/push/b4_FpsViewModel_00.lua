local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.FpsViewModel
local src = m.Source
if #src ~= 47052 or sum(src) ~= 4291344517 then return "FpsViewModel: LIVE is not the before file: " .. #src .. " " .. sum(src) end
_G.FPP["FpsViewModel"] = { Source = src, Step = 0 }
return "FpsViewModel: staged " .. #src

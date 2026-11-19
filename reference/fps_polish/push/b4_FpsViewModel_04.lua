local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["FpsViewModel"]
if stage == nil or stage.Step ~= 3 then return "FpsViewModel: commit out of order" end
local src = stage.Source
if #src ~= 56069 or sum(src) ~= 1431226077 then return "FpsViewModel: staged text is not the after file" end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.FpsViewModel
local live = m.Source
if #live ~= 47052 or sum(live) ~= 4291344517 then return "FpsViewModel: LIVE changed since it was staged: " .. #live .. " " .. sum(live) end
local fn, problem = loadstring(src)
if not fn then return "FpsViewModel: compile error: " .. tostring(problem) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
_G.FPP["FpsViewModel"] = nil
return "FpsViewModel: written " .. #m.Source .. " " .. sum(m.Source)

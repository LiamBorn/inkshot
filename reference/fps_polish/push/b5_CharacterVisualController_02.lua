local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["CharacterVisualController"]
if stage == nil or stage.Step ~= 1 then return "CharacterVisualController: commit out of order" end
local src = stage.Source
if #src ~= 89865 or sum(src) ~= 3244831532 then return "CharacterVisualController: staged text is not the after file" end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController
local live = m.Source
if #live ~= 88267 or sum(live) ~= 498639834 then return "CharacterVisualController: LIVE changed since it was staged: " .. #live .. " " .. sum(live) end
local fn, problem = loadstring(src)
if not fn then return "CharacterVisualController: compile error: " .. tostring(problem) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
_G.FPP["CharacterVisualController"] = nil
return "CharacterVisualController: written " .. #m.Source .. " " .. sum(m.Source)

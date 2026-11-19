-- (2026-11-10) after swap.lua: puts a rebuilt Drafts.WeaponsScreen_V4 (template_v4.lua) live again. The parked 11-08 frame stays parked.
local UI = game.StarterGui.UI
local live = UI.WeaponsScreen
assert(live:GetAttribute("FinalV3") == true, "run swap.lua first")
live.Final:Destroy()
local new = UI.Drafts.WeaponsScreen_V4.Final:Clone()
new.Name = "Final"
new.Parent = live
return "re-swapped: " .. tostring(new:GetAttribute("Figma"))

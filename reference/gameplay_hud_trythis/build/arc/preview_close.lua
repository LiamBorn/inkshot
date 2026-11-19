-- Removes the ink arc's Edit preview (StarterGui.ArcPreview_ArcAgent) and the pre-push copy (ServerStorage.ArcScratch).
local removed = {}
local gui = game:GetService("StarterGui"):FindFirstChild("ArcPreview_ArcAgent")
if gui then gui:Destroy() table.insert(removed, "StarterGui.ArcPreview_ArcAgent") end
local folder = game:GetService("ServerStorage"):FindFirstChild("ArcScratch")
if folder then folder:Destroy() table.insert(removed, "ServerStorage.ArcScratch") end
return "removed: " .. (if #removed > 0 then table.concat(removed, ", ") else "nothing")

if _G.HudNewPreview then
	_G.HudNewPreview.Close()
end
local left = game:GetService("StarterGui"):FindFirstChild("HudNewPreview")
if left then
	left:Destroy()
end
return "preview closed"

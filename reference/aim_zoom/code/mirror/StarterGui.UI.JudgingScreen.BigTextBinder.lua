-- BigTextBinder — re-lays out every BigText container in this ScreenGui when its "Text"
-- attribute changes at runtime (e.g. Percent:SetAttribute("Text", "71.4%")).
local gui = script.Parent
local BigText = require(gui:WaitForChild("BigText"))

local busy = {}
local function bind(c)
	if not c:GetAttribute("BigText") then return end
	c:GetAttributeChangedSignal("Text"):Connect(function()
		if busy[c] then return end
		busy[c] = true
		BigText.Set(c, c:GetAttribute("Text") or "")
		busy[c] = nil
	end)
end

for _, d in ipairs(gui:GetDescendants()) do bind(d) end
gui.DescendantAdded:Connect(bind)

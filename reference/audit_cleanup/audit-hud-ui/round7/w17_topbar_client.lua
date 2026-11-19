-- audit-hud-ui round 7 (client_ui_hud#28), Play CLIENT, read-only: Roblox's top bar as the game sees it.
-- GuiService.TopbarInset (the free part of the top bar band), the viewport, TopbarEnabled, and the core top bar's visible
-- buttons in that band (CoreGui, when readable): where Roblox's own controls sit, to compare with the HUD's top row.
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local out = {}
local inset = GuiService.TopbarInset
table.insert(out, string.format("TopbarInset Min=(%d, %d) Max=(%d, %d) size %d x %d", inset.Min.X, inset.Min.Y, inset.Max.X, inset.Max.Y, inset.Width, inset.Height))
local camera = workspace.CurrentCamera
table.insert(out, "viewport=" .. tostring(if camera ~= nil then camera.ViewportSize else nil))
local a, b = GuiService:GetGuiInset()
table.insert(out, "GetGuiInset=" .. tostring(a) .. " / " .. tostring(b))
local okTop, top = pcall(function()
	return StarterGui:GetCore("TopbarEnabled")
end)
table.insert(out, "TopbarEnabled=" .. tostring(top) .. " ok=" .. tostring(okTop))
local okCore, lines = pcall(function()
	local core = game:GetService("CoreGui")
	local found = {}
	for _, d in core:GetDescendants() do
		if d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.X >= 20 and d.AbsoluteSize.X <= 400 and d.AbsoluteSize.Y >= 20 and d.AbsoluteSize.Y <= 80 then
			local p, s = d.AbsolutePosition, d.AbsoluteSize
			if p.Y < 70 and p.Y + s.Y <= 90 then
				table.insert(found, { d:GetFullName(), p.X, p.Y, s.X, s.Y })
			end
		end
	end
	table.sort(found, function(x, y)
		return x[2] + x[4] > y[2] + y[4]
	end)
	local text = {}
	for i = 1, math.min(#found, 12) do
		local f = found[i]
		table.insert(text, string.format("%s at (%d, %d) %d x %d", string.sub(f[1], -70), f[2], f[3], f[4], f[5]))
	end
	return #found .. " in the band; rightmost first:\n  " .. table.concat(text, "\n  ")
end)
table.insert(out, "core top bar: " .. tostring(lines) .. " ok=" .. tostring(okCore))
return table.concat(out, "\n")

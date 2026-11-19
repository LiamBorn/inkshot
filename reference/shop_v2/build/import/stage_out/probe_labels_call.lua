-- read-only: the two labels the round trip flagged, in the draft template and in the live screen (if it is the page)
local out = {}
local function label(root, tag)
	if root == nil then
		table.insert(out, tag .. ": none")
		return
	end
	local function at(path)
		local n = root
		for s in string.gmatch(path, "[^%.]+") do n = n and n:FindFirstChild(s) end
		return n
	end
	for _, path in { "Screen.Board.Page.Content.Featured.Title", "Screen.Board.Page.Content.Featured.Price.BuyBtn.Label" } do
		local n = at(path)
		if n then
			table.insert(out, string.format("%s %s: Size %s | BaseSize %s | FitLine %s | BigText %s | TextScaled %s | Abs %s", tag, string.match(path, "[^%.]+%.[^%.]+$"), tostring(n.Size), tostring(n:GetAttribute("BaseSize")), tostring(n:GetAttribute("FitLine")), tostring(n:FindFirstChild("BigText") ~= nil), tostring(n.TextScaled), tostring(n.AbsoluteSize)))
		else
			table.insert(out, tag .. " " .. path .. ": missing")
		end
	end
	local odd, labels = {}, 0
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") then
			labels += 1
			local b = d:GetAttribute("BaseSize")
			if (typeof(b) == "UDim2" and b ~= d.Size) or d:FindFirstChild("BigText") then
				table.insert(odd, d.Name)
			end
		end
	end
	table.insert(out, string.format("%s: %d labels, %d with BaseSize ~= Size or BigText%s | Version %s | parent %s", tag, labels, #odd, #odd > 0 and (" (" .. table.concat(odd, ", ", 1, math.min(#odd, 10)) .. ")") or "", tostring(root:GetAttribute("Version")), root.Parent and root.Parent:GetFullName() or "nil"))
end
local ui = game.StarterGui:FindFirstChild("UI")
label(ui and ui:FindFirstChild("Drafts") and ui.Drafts:FindFirstChild("WeaponShopScreen_Page"), "DRAFT")
local live = ui and ui:FindFirstChild("WeaponShopScreen")
label(live and live:GetAttribute("Version") == "ShopPage" and live or nil, "LIVE(ShopPage)")
table.insert(out, "live WeaponShopScreen Version: " .. tostring(live and live:GetAttribute("Version")))
return table.concat(out, "\n")

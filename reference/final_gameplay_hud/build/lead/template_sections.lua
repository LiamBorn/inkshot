--!nocheck
--[[
	template_sections.lua (2026-10-21, FinalGameplayHUD build, lead): in-place additions to
	StarterGui.UI.Drafts.GameplayHUDScreen_Final after template_final.lua, from the pieces' reports:
	  - KillFeed (feed piece): the frame bottom left, its bottom-left corner on the rows' (41, 961.48); DX/DY/DW/DH
	    41 / 857.48 / 380 / 104; TouchPosition top right under the tag counter (GameplayScreen's device layouts move it)
	  - CoinFeed + Currency (coins piece): the import's parts as drawn (Final.Coins calibrates on Unit.Plate and the
	    Coin), the feed raised 60 px (D15) then x0.8 toward (961, 842), the pill x0.85 toward (1887, 540) (PLAN §2b)
	Refuses to run twice (a CoinFeed already in the draft).
]]
local DW, DH = 1920, 1080
local UI = game:GetService("StarterGui").UI
local draft = UI.Drafts.GameplayHUDScreen_Final
local S = draft.Screen
local IMP = UI.Drafts.FinalGameplayHUDScreen_Import.Screen
local out = {}

assert(S:FindFirstChild("CoinFeed") == nil, "the draft already has a CoinFeed")

-- KillFeed
local feed = S.KillFeed
feed.Position = UDim2.fromScale(0.1203125, 0.8421096)
feed:SetAttribute("DX", 41)
feed:SetAttribute("DY", 857.48)
feed:SetAttribute("DW", 380)
feed:SetAttribute("DH", 104)
feed:SetAttribute("TouchPosition", UDim2.fromScale(0.9144568, 0.2217393))
feed:SetAttribute("FeedAnchor", "BottomLeft")
table.insert(out, "KillFeed bottom left, TouchPosition top right")

-- a copy of an import section, moved and scaled in screen design px
local function copySection(name: string, dy: number, scale: number, ax: number, ay: number, z: number): GuiObject
	local src = IMP[name]
	local copy = src:Clone()
	local cx = src.Position.X.Scale * DW
	local cy = src.Position.Y.Scale * DH + dy
	local w, h = src.Size.X.Scale * DW, src.Size.Y.Scale * DH
	cx, cy, w, h = ax + (cx - ax) * scale, ay + (cy - ay) * scale, w * scale, h * scale
	copy.AnchorPoint = Vector2.new(0.5, 0.5)
	copy.Position = UDim2.fromScale(cx / DW, cy / DH)
	copy.Size = UDim2.fromScale(w / DW, h / DH)
	copy.ZIndex = z
	copy:SetAttribute("FigmaBox", string.format("centre (%.2f, %.2f), %.2f x %.2f design px", cx, cy, w, h))
	copy.Parent = S
	table.insert(out, string.format("%s: centre (%.2f, %.2f), %.2f x %.2f", name, cx, cy, w, h))
	return copy
end

local coinFeed = copySection("CoinFeed", -60, 0.8, 961, 842, 4)
coinFeed:SetAttribute("FigmaNode", "Points Feed 1189:446 (raised 60 px, D15; x0.8 toward (961, 842), PLAN §2b)")
local currency = copySection("Currency", 0, 0.85, 1887, 540, 4)
currency:SetAttribute("FigmaNode", "Currency 1193:774 (x0.85 toward (1887, 540), PLAN §2b)")

local n = 0
for _ in draft:GetDescendants() do
	n += 1
end
table.insert(out, "draft descendants: " .. n)
return table.concat(out, "\n")

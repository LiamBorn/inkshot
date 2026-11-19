-- (2026-11-18, build/newlobby) Read-only: the live UI.LobbyScreen parts the new lobby changes (SpawnBtn, Party,
-- Currency, Hotbar labels, Players / TopBar texts, Missions) + the gui attributes. Edit mode.
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("LobbyScreen")
assert(live ~= nil, "no UI.LobbyScreen")
local out = {}
local function p(s) table.insert(out, s) end
local function u(v: UDim2) return string.format("{%.4g,%.4g,%.4g,%.4g}", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset) end
local attrs = {}
for k, v in live:GetAttributes() do table.insert(attrs, k .. "=" .. tostring(v)) end
table.sort(attrs)
p("GUI " .. live.ClassName .. " attrs: " .. table.concat(attrs, " "))
local screen = live:FindFirstChild("Screen")
local kids = {}
for _, c in screen:GetChildren() do table.insert(kids, c.Name .. ":" .. c.ClassName) end
table.sort(kids)
p("Screen children: " .. table.concat(kids, " "))
local function line(d: Instance, depth: number)
	local s = string.rep("  ", depth) .. d.Name .. " " .. d.ClassName
	if d:IsA("GuiObject") then
		s ..= " P" .. u(d.Position) .. " S" .. u(d.Size) .. " Z" .. d.ZIndex .. (d.Visible and "" or " HIDDEN") .. (d.Rotation ~= 0 and (" R" .. d.Rotation) or "")
		if d.BackgroundTransparency < 1 then s ..= string.format(" bg#%02x%02x%02x@%.2f", d.BackgroundColor3.R * 255, d.BackgroundColor3.G * 255, d.BackgroundColor3.B * 255, d.BackgroundTransparency) end
	end
	if d:IsA("ImageLabel") or d:IsA("ImageButton") then s ..= " img=" .. (d :: any).Image .. string.format(" tint#%02x%02x%02x it%.2f", (d :: any).ImageColor3.R * 255, (d :: any).ImageColor3.G * 255, (d :: any).ImageColor3.B * 255, (d :: any).ImageTransparency) end
	if d:IsA("TextLabel") or d:IsA("TextButton") then s ..= " txt=" .. string.format("%q", (d :: any).Text) .. " font=" .. tostring((d :: any).FontFace.Family):match("[^/]+$") .. " ts=" .. (d :: any).TextSize .. ((d :: any).TextScaled and " scaled" or "") .. " xa=" .. tostring((d :: any).TextXAlignment):match("%w+$") end
	if d:IsA("UIStroke") then s ..= " th=" .. d.Thickness .. " mode=" .. tostring(d.ApplyStrokeMode):match("%w+$") end
	if d:IsA("UITextSizeConstraint") then s ..= " max=" .. d.MaxTextSize .. " min=" .. d.MinTextSize end
	if d:IsA("UIAspectRatioConstraint") then s ..= " ar=" .. d.AspectRatio end
	local a = {}
	for k, v in d:GetAttributes() do table.insert(a, k .. "=" .. tostring(v)) end
	if #a > 0 then table.sort(a) s ..= " @" .. table.concat(a, ",") end
	p(s)
end
local function tree(root: Instance?, depth: number, maxDepth: number)
	if root == nil then p("(missing)") return end
	line(root, depth)
	if depth < maxDepth then
		local list = root:GetChildren()
		table.sort(list, function(x, y) return x.Name < y.Name end)
		for _, c in list do tree(c, depth + 1, maxDepth) end
	end
end
for _, name in { "SpawnBtn", "Party", "Currency" } do
	p("== " .. name)
	tree(screen:FindFirstChild(name), 0, 5)
end
p("== Hotbar labels")
local cats = screen:FindFirstChild("Hotbar") and screen.Hotbar:FindFirstChild("Categories")
if cats then
	for _, b in cats:GetChildren() do
		for _, d in b:GetDescendants() do
			if d:IsA("TextLabel") then line(d, 1) end
		end
	end
end
p("== Players (texts)")
local players = screen:FindFirstChild("Players")
if players then
	line(players, 0)
	for _, d in players:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then line(d, 1) end
	end
end
p("== TopBar (texts)")
local top = screen:FindFirstChild("TopBar")
if top then
	line(top, 0)
	for _, d in top:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then line(d, 1) end
	end
end
p("== Missions host")
local m = screen:FindFirstChild("Missions")
if m then line(m, 0) end
return table.concat(out, "\n")

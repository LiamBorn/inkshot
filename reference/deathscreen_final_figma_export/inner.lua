-- DeathScreenFinal (1025:583) inner check (Studio Edit mode): lays a copy of the draft's Screen out at 1920x1080 and
-- compares every planned part (plan.lua, served next to this file) with its Figma box, plus the
-- Shadow / Text pair inside each text frame.
local HttpService = game:GetService("HttpService")
local PLAN = loadstring("return " .. HttpService:GetAsync("http://127.0.0.1:8872/plan.lua", true))()
local src = game.StarterGui.UI.Drafts.DeathScreenFinalScreen_Import
local probeGui = Instance.new("ScreenGui")
probeGui.Name = "ProbeDeathScreenFinalScreen_ImportInner"
probeGui.Archivable = false
probeGui.IgnoreGuiInset = true
probeGui.Parent = game.StarterGui
local out
local ok, err = pcall(function()
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(1920, 1080)
	box.Position = UDim2.fromOffset(6000, 0)
	box.BackgroundTransparency = 1
	box.Parent = probeGui
	local screen = src.Screen:Clone()
	screen.Parent = box
	-- the live screen's 1 px tile bleed (Size = scale 1/3 + 1 px, against seams) is a rendering detail: check the scale geometry
	for _, d in screen:GetDescendants() do
		if d:IsA("GuiObject") and string.match(d.Name, "^TileR%dC%d$") then
			d.Size = UDim2.fromScale(d.Size.X.Scale, d.Size.Y.Scale)
		end
	end
	task.wait()
	task.wait()
	local origin = box.AbsolutePosition
	local made = { [0] = { inst = screen:FindFirstChild("Board") or screen, x = 0, y = 0, names = {} } }
	local worst, bad, missing, checked = 0, {}, {}, 0
	local function check(inst, x, y, w, h, label)
		local p, z = inst.AbsolutePosition - origin, inst.AbsoluteSize
		local d = math.max(math.abs(p.X - x), math.abs(p.Y - y), math.abs(z.X - w), math.abs(z.Y - h))
		checked += 1
		worst = math.max(worst, d)
		if d > 0.5 then
			table.insert(bad, string.format("%s %.1f px", label, d))
		end
	end
	for _, e in PLAN do
		local parent = made[e.p]
		local n = (parent.names[e.n] or 0) + 1 -- the builder's uniqueName
		parent.names[e.n] = n
		local name = if n == 1 then e.n else e.n .. n
		local inst = parent.inst:FindFirstChild(name) or (e.p == 0 and screen:FindFirstChild(name)) or nil -- Border sits on Screen
		if not inst then
			table.insert(missing, e.i .. ":" .. name)
			made[e.i] = { inst = parent.inst, x = 0, y = 0, names = {} }
			continue
		end
		local x, y = parent.x + e.cx - e.w / 2, parent.y + e.cy - e.h / 2
		if e.k ~= "D" then
			check(inst, x, y, e.w, e.h, inst:GetFullName():gsub("^.-Screen%.", ""))
		end
		if e.k == "T" and e.tshadow then
			check(inst.Text, x, y, e.w, e.h, name .. ".Text")
			check(inst.Shadow, x + e.tshadow[1], y + e.tshadow[2], e.w, e.h, name .. ".Shadow")
		end
		made[e.i] = { inst = inst, x = x, y = y, names = {} }
	end
	-- every picture has its image
	local blank = {}
	for _, d in screen:GetDescendants() do
		if d:IsA("ImageLabel") and d.Image == "" then
			table.insert(blank, (d:GetFullName():gsub("^.-Screen%.", "")))
		end
	end
	out = string.format("plan %d parts, %d boxes checked, worst %.2f px, over 0.5 px: %s | not found: %s | ImageLabels without image: %s",
		#PLAN, checked, worst, #bad > 0 and table.concat(bad, "; ", 1, math.min(#bad, 8)) or "none",
		#missing > 0 and table.concat(missing, ", ") or "none", #blank > 0 and table.concat(blank, ", ") or "none")
end)
probeGui:Destroy()
return if ok then out else "inner check failed: " .. tostring(err)

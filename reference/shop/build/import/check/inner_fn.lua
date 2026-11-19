-- FinalShop (1598:738) inner check (Studio Edit mode): lays a copy of the draft's Screen out at 1920x1080 and
-- compares every planned part (plan.lua, served next to this file) with its Figma box, plus the
-- Shadow / Text pair inside each text frame. Rotation-aware (shop-import 2026-11-04).
return function(src, PLAN)
local probeGui = Instance.new("ScreenGui")
probeGui.Name = "Probe" .. src.Name .. "Inner"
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
	task.wait()
	task.wait()
	local origin = box.AbsolutePosition
	-- rotation-aware: a part under a turned frame is laid out by Roblox at its centre turned about the parent's centre,
	-- so each part's expected box = its plan centre turned through every turned ancestor (cumulative rotation)
	local made = { [0] = { inst = screen:FindFirstChild("Board") or screen, ccx = 960, ccy = 540, w = 1920, h = 1080, rot = 0, names = {} } }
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
		local inst = parent.inst:FindFirstChild(name) or (e.p == 0 and screen:FindFirstChild(name)) or nil
		if not inst then
			table.insert(missing, e.i .. ":" .. name)
			made[e.i] = { inst = parent.inst, ccx = parent.ccx, ccy = parent.ccy, w = parent.w, h = parent.h, rot = parent.rot, names = {} }
			continue
		end
		local ox, oy = e.cx - parent.w / 2, e.cy - parent.h / 2
		local th = math.rad(parent.rot)
		local ccx, ccy = parent.ccx + ox * math.cos(th) - oy * math.sin(th), parent.ccy + ox * math.sin(th) + oy * math.cos(th)
		local x, y = ccx - e.w / 2, ccy - e.h / 2
		if e.k ~= "D" then
			check(inst, x, y, e.w, e.h, inst:GetFullName():gsub("^.-Screen%.", ""))
		end
		if e.k == "T" and e.tshadow then
			check(inst.Text, x, y, e.w, e.h, name .. ".Text")
			check(inst.Shadow, x + e.tshadow[1], y + e.tshadow[2], e.w, e.h, name .. ".Shadow")
		end
		made[e.i] = { inst = inst, ccx = ccx, ccy = ccy, w = e.w, h = e.h, rot = parent.rot + (e.r or 0), names = {} }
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
end

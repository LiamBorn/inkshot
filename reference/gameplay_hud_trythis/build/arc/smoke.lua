-- Smoke test of code/CrosshairRig.lua BEFORE the push: a non-Archivable copy in ServerStorage.ArcScratch, loaded through
-- FreshRequire, driven on a detached ScreenGui; the copy is destroyed at the end. Returns a compact report.
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local ServerStorage = game:GetService("ServerStorage")

local src = Http:GetAsync("http://127.0.0.1:8866/code/CrosshairRig.lua?t=" .. os.clock(), true)
local folder = Instance.new("Folder")
folder.Name = "ArcScratch"
folder.Archivable = false
local module = Instance.new("ModuleScript")
module.Name = "CrosshairRig"
module.Parent = folder
folder.Parent = ServerStorage
SES:UpdateSourceAsync(module, function()
	return src
end)

local out = {}
local function say(...)
	local parts = table.pack(...)
	for i = 1, parts.n do
		parts[i] = tostring(parts[i])
	end
	table.insert(out, table.concat(parts, " "))
end

local ok, err = pcall(function()
	local FreshRequire = loadstring(ServerStorage.DevTools.FreshRequire.Source)()
	local Rig = FreshRequire.new():Require(module)
	say("ArcLength", string.format("%.3f", Rig.ArcLength))
	local p0 = Rig.arcAt(0)
	local p5, n5 = Rig.arcAt(0.5)
	local p1 = Rig.arcAt(1)
	say("arcAt 0", p0, "0.5", p5, "n", n5, "1", p1)

	local function bench(arc: boolean)
		local host = Instance.new("ScreenGui")
		local box = Instance.new("Frame")
		box.Name = "Crosshair"
		box.Size = UDim2.fromOffset(200, 200)
		box.BackgroundTransparency = 1
		box.Parent = host
		if arc then
			box:SetAttribute("GaugeStyle", "Arc")
		end
		local rig = Rig.new(box)
		return { Rig = rig, Host = host, Box = box, Now = 10 }
	end
	local INK = Color3.fromHex("#fd3ae4")
	local input = { WeaponId = "InkAK", Spread = 0, Charge = 0, Zoom = 0, Hostile = false, Squid = false, Swim = 1, Lateral = 0, YawRate = 0, Reloading = false, Ammo = 30, Reduced = false }
	local function run(b, seconds, share, low, alpha, changes)
		for k, v in changes or {} do
			input[k] = v
		end
		local frames = math.max(1, math.ceil(seconds * 240 - 1e-6))
		for _ = 1, frames do
			b.Now += 1 / 240
			b.Rig:Step(b.Now, 1 / 240, table.clone(input))
			if share ~= nil then
				b.Rig:SetGauge(if type(share) == "function" then share(b.Now) else share, low == true, INK)
			end
			b.Rig:SetGaugeAlpha(alpha or 1)
			b.Rig:Render(b.Now, false)
		end
		return b.Rig:Inspect()
	end
	local function px(part: GuiObject): string
		return string.format("(%.2f, %.2f) %.2fx%.2f r%.1f t%.2f", (part.Position.X.Scale - 0.5) * 200 + part.Position.X.Offset, (part.Position.Y.Scale - 0.5) * 200 + part.Position.Y.Offset, part.Size.X.Scale * 200 + part.Size.X.Offset, part.Size.Y.Scale * 200 + part.Size.Y.Offset, part.Rotation, (part :: any).ImageTransparency or part.BackgroundTransparency)
	end
	local function keys(part: Instance): string
		local g = part:FindFirstChild("Crop") :: UIGradient
		if g == nil then
			return "no crop"
		end
		local t = {}
		for _, k in g.Transparency.Keypoints do
			table.insert(t, string.format("%.4f:%.2f", k.Time, k.Value))
		end
		return table.concat(t, " ")
	end

	-- the pill stays the pill
	local pill = bench(false)
	local view = run(pill, 0.2, 0.5)
	say("pill style", view.Gauge.Style, "ArcTrack?", pill.Rig:Inspect().Root:FindFirstChild("ArcTrack") ~= nil, "GaugeTrack vis", pill.Rig:Inspect().Root.GaugeTrack.Visible)
	pill.Rig:Refused(pill.Now)
	run(pill, 0.1, 0.5)
	pill.Rig:Destroy()
	pill.Host:Destroy()

	local b = bench(true)
	local root = b.Rig:Inspect().Root
	view = run(b, 0.3, 0.5)
	say("arc style", view.Gauge.Style, "GaugeTrack vis", root.GaugeTrack.Visible, "GaugeDrop vis", root.GaugeDrop.Visible)
	for _, name in { "ArcTrack", "ArcFill", "ArcFillEnd", "ArcHighlight", "ArcHighlightEnd", "ArcGhost", "ArcRed", "ArcShine", "ArcMeniscus" } do
		local part = root:FindFirstChild(name)
		say(name, if part then (tostring(part.Visible) .. " " .. px(part)) else "MISSING")
	end
	say("fill crop", keys(root.ArcFill), "expect top v", string.format("%.4f", (Rig.arcAt(0.5).Y + 52) / 98))
	say("fill end crop", keys(root.ArcFillEnd))
	say("hi crop", keys(root.ArcHighlight))
	-- a shot: 0.5 -> 0.3; the ghost holds 0.18 s, then drains
	b.Rig:Shot(b.Now)
	view = run(b, 0.1, 0.3)
	say("ghost after 0.1 s", string.format("%.3f", view.Arc.Ghost), "ArcGhost vis", root.ArcGhost.Visible, keys(root.ArcGhost))
	view = run(b, 0.15, 0.3)
	say("ghost after 0.25 s", string.format("%.3f", view.Arc.Ghost))
	view = run(b, 0.2, 0.3)
	say("ghost after 0.45 s", string.format("%.3f", view.Arc.Ghost), "vis", root.ArcGhost.Visible)
	-- refused: shake + red
	b.Rig:Refused(b.Now)
	local maxShake, redFrames, frames = 0, 0, 0
	for _ = 1, 150 do
		view = run(b, 1 / 240, 0.3)
		frames += 1
		maxShake = math.max(maxShake, math.abs(view.Arc.Shake))
		if view.Arc.Red then
			redFrames += 1
		end
	end
	say("refused: max shake", string.format("%.2f", maxShake), "red frames", redFrames, "of", frames, "red crop", keys(root.ArcRed))
	-- low pulse
	local lo, hi = 1, 0
	for _ = 1, 240 do
		run(b, 1 / 240, 0.2, true)
		local c = root.ArcFill.ImageColor3
		local d = (Vector3.new(c.R, c.G, c.B) - Vector3.new(INK.R, INK.G, INK.B)).Magnitude
		lo, hi = math.min(lo, d), math.max(hi, d)
	end
	say("low pulse colour distance", string.format("%.3f .. %.3f", lo, hi))
	-- rising: bubbles + meniscus
	local start = b.Now
	local most, men = 0, 0
	for _ = 1, 240 do
		view = run(b, 1 / 240, function(now)
			return math.min(1, 0.2 + 0.5 * (now - start))
		end)
		most = math.max(most, view.Bubbles)
		if view.Arc.Meniscus then
			men += 1
		end
	end
	say("rising 1 s: bubbles made", view.BubblesMade, "most alive", most, "meniscus frames", men)
	-- full: shine + pop
	local shine, peak = 0, 1
	for _ = 1, 120 do
		view = run(b, 1 / 240, 1)
		if view.Arc.Shining then
			shine += 1
		end
		peak = math.max(peak, view.Arc.Pop)
	end
	say("full: shine frames", shine, "peak pop", string.format("%.3f", peak), "track", px(root.ArcTrack))
	-- squid tilt
	run(b, 0.1, 1, false, 1, { Lateral = 1 })
	view = run(b, 0.3, 1, false, 1, { Squid = true })
	say("tilt", string.format("%.2f", view.Tilt), "track", px(root.ArcTrack), "arc tilt", view.Arc.Tilt)
	-- hidden
	view = run(b, 0.1, 1, false, 0, { Squid = false, Lateral = 0 })
	local shown = 0
	for _, child in root:GetChildren() do
		if string.sub(child.Name, 1, 3) == "Arc" and child.Visible then
			shown += 1
		end
	end
	say("alpha 0: arc parts shown", shown)
	-- live switch back to the pill
	b.Box:SetAttribute("GaugeStyle", nil)
	view = run(b, 0.1, 0.5)
	shown = 0
	for _, child in root:GetChildren() do
		if string.sub(child.Name, 1, 3) == "Arc" and child.Visible then
			shown += 1
		end
	end
	say("attribute removed: style", view.Gauge.Style, "arc parts shown", shown, "GaugeTrack vis", root.GaugeTrack.Visible)
	b.Rig:Reset()
	b.Rig:Destroy()
	b.Host:Destroy()
end)
folder:Destroy()
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
return table.concat(out, "\n")

-- lhp-hud layout dump (Edit, no screen_capture needed): binds HudPolished to a non-Archivable clone of the real
-- template in StarterGui at each case's size / device / UI scale, plays the opening to rest, then POSTs every visible
-- GuiObject's box (relative to Screen, render order), picture, colours and text to the build server
-- (dumps/<case>.json). tools/render_dump.py redraws them with the imported art. Everything made here is destroyed.
local Http = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local PORT = 8721
local CASES = {
	{ Name = "pc_1920x1080", View = Vector2.new(1920, 1080) },
	{ Name = "ultrawide_2520x1080", View = Vector2.new(2520, 1080) },
	{ Name = "tablet_1024x768", View = Vector2.new(1024, 768), Force = "Touch" },
	{ Name = "phone_844x390", View = Vector2.new(844, 390), Force = "Touch" },
	{ Name = "phone_667x375", View = Vector2.new(667, 375), Force = "Touch" },
	{ Name = "tv_1920x1080", View = Vector2.new(1920, 1080), Force = "TV" },
	{ Name = "pc_uiscale120", View = Vector2.new(1920, 1080), UiScale = 1.2 },
	{ Name = "phone_844x390_uiscale080", View = Vector2.new(844, 390), Force = "Touch", UiScale = 0.8 },
}

local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local HudPolished = F:Require(Controllers.LobbyController.Screens.LobbyScreen.HudPolished)
local Cloner = F:Require(Controllers.UiScreens.ScreenCloner)
local SoonBubble = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.SoonBubble)
SoonBubble.Manual = true

local function c3(c: Color3): { number }
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function collect(root: GuiObject): { any }
	local origin = root.AbsolutePosition
	local out = {}
	local order = 0
	local function walk(inst: Instance, path: string)
		local kids: { GuiObject } = {}
		local index: { [Instance]: number } = {}
		for i, c in inst:GetChildren() do
			if c:IsA("GuiObject") then
				table.insert(kids, c)
				index[c] = i
			end
		end
		table.sort(kids, function(a, b)
			if a.ZIndex ~= b.ZIndex then
				return a.ZIndex < b.ZIndex
			end
			return index[a] < index[b]
		end)
		for _, c in kids do
			if not c.Visible then
				continue
			end
			order += 1
			local p, s = c.AbsolutePosition - origin, c.AbsoluteSize
			local e: { [string]: any } = {
				n = c.Name,
				p = path .. "." .. c.Name,
				c = c.ClassName,
				o = order,
				x = p.X,
				y = p.Y,
				w = s.X,
				h = s.Y,
				r = c.AbsoluteRotation,
				bg = c3(c.BackgroundColor3),
				bt = c.BackgroundTransparency,
				btn = c:IsA("GuiButton") or nil,
			}
			local corner = c:FindFirstChildOfClass("UICorner")
			if corner ~= nil then
				e.cr = corner.CornerRadius.Scale * math.min(s.X, s.Y) + corner.CornerRadius.Offset
			end
			local stroke = c:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil and stroke.Enabled then
				e.st = { c3(stroke.Color), stroke.Transparency, stroke.Thickness }
			end
			local gradient = c:FindFirstChildOfClass("UIGradient")
			if gradient ~= nil and gradient.Enabled then
				local points = {}
				for _, k in gradient.Transparency.Keypoints do
					table.insert(points, { k.Time, k.Value })
				end
				e.gr = { gradient.Rotation, points }
			end
			if c:IsA("TextLabel") or c:IsA("TextButton") then
				e.t = c.Text
				e.tc = c3(c.TextColor3)
				e.tt = c.TextTransparency
				e.tb = { c.TextBounds.X, c.TextBounds.Y }
				e.f = c.FontFace.Family
				e.ax = c.TextXAlignment.Name
				e.ay = c.TextYAlignment.Name
				local ts = c:FindFirstChildOfClass("UIStroke")
				if ts ~= nil and ts.Enabled then
					e.ts = { c3(ts.Color), ts.Transparency, ts.Thickness }
				end
			end
			if c:IsA("ImageLabel") or c:IsA("ImageButton") then
				e.i = c.Image
				e.ic = c3(c.ImageColor3)
				e.it = c.ImageTransparency
				e.sc = c.ScaleType.Name
			end
			table.insert(out, e)
			walk(c, e.p)
		end
	end
	walk(root, "Screen")
	return out
end

local report = {}
for _, case in CASES do
	local gui = Cloner.CloneScreen(game.StarterGui.UI.Drafts.LobbyScreen_Polished, nil, 40)
	gui.Name = "_lhp_hud_dump"
	gui.Archivable = false
	gui.Enabled = true
	if case.Force then
		gui:SetAttribute("ForceDevice", case.Force)
	end
	if case.UiScale then
		gui:SetAttribute("UiScale", case.UiScale)
	end
	local screen = gui:FindFirstChild("Screen") :: GuiObject
	screen.Size = UDim2.fromOffset(case.View.X, case.View.Y)
	gui.Parent = StarterGui
	local ok, problem = pcall(function()
		task.wait()
		local clock = { T = 1000 }
		local binder = HudPolished.new(gui, {
			Open = function() end,
			Deploy = function() end,
			Settings = function() end,
			Soon = function() end,
		}, nil, { Clock = function()
			return clock.T
		end, Players = false })
		binder:Refit(case.View)
		binder:SetSpawn("Ready", true, "Press F")
		binder:SetCurrency(143879, 15)
		binder:SetBadge("Inventory", 2)
		binder:SetBadge("Shop", 1)
		binder:PlayIntro()
		for _ = 1, 114 do -- +1.9 s: the opening has settled (1.76 s), the first shine pass starts at +2.0
			clock.T += 1 / 60
			binder:Step(clock.T)
		end
		task.wait()
		local info = binder:Inspect()
		local nodes = collect(screen)
		local body = Http:JSONEncode({
			name = case.Name,
			w = case.View.X,
			h = case.View.Y,
			device = info.Device,
			safe = info.Info.Safe,
			uiscale = info.Info.UiScale,
			factor = info.Info.Factor,
			corner = info.HasCorner,
			nodes = nodes,
		})
		local reply = Http:PostAsync(string.format("http://127.0.0.1:%d/save?dir=dumps&name=%s.json", PORT, case.Name), body, Enum.HttpContentType.ApplicationJson)
		table.insert(report, string.format("%s %s nodes=%d k=%.2f corner=%s %s", case.Name, info.Device, #nodes, info.Info.UiScale, tostring(info.HasCorner), reply))
		binder:Destroy()
	end)
	gui:Destroy()
	if not ok then
		table.insert(report, case.Name .. " ERROR " .. tostring(problem))
	end
end
SoonBubble.clear()
return table.concat(report, "\n")

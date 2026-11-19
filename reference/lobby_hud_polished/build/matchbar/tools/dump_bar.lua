-- dump_bar.lua (lhp-matchbar, 2026-11-02): the Matching Bar laid out without drawing (Studio may be in the background
-- or the Mac locked). Per scene: a fresh non-Archivable clone of Drafts.MatchmakingScreen_V2 in ServerStorage, its
-- Screen frame sized to the scene's screen, ForceDevice set, bound through the real MatchmakingController.Banner,
-- stepped to the scene's state, then every visible GuiObject of Screen and of the ink layer is POSTed as JSON (boxes
-- relative to Screen, rotation, scale chain, images, tints, texts, strokes). tools/render_bar.py draws them.
-- Usage: loadstring(<source>)()(port, scenes?) -> summary string
local Http = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local GREY = Color3.fromRGB(140, 143, 156)
local LIME = Color3.fromRGB(178, 240, 44)
local RED = Color3.fromRGB(255, 80, 64)

local SCENES = {
	{ Name = "pc_search", W = 1920, H = 1080, Device = "PC", State = "search" },
	{ Name = "pc_hover", W = 1920, H = 1080, Device = "PC", State = "hover" },
	{ Name = "pc_cancel", W = 1920, H = 1080, Device = "PC", State = "cancel" },
	{ Name = "pc_found", W = 1920, H = 1080, Device = "PC", State = "found" },
	{ Name = "pc_teleport", W = 1920, H = 1080, Device = "PC", State = "teleport" },
	{ Name = "pc_dock", W = 1920, H = 1080, Device = "PC", State = "dock" },
	{ Name = "pc_tdm", W = 1920, H = 1080, Device = "PC", State = "search", Mode = "TDM" },
	{ Name = "pc_land", W = 1920, H = 1080, Device = "PC", State = "land", At = 0.3 },
	{ Name = "phone_search", W = 844, H = 390, Device = "Phone", State = "search" },
	{ Name = "tablet_search", W = 1024, H = 768, Device = "Tablet", State = "search" },
	{ Name = "tv_search", W = 1920, H = 1080, Device = "TV", State = "search" },
	{ Name = "pc_ui12", W = 1920, H = 1080, Device = "PC", State = "search", UiScale = 1.2 },
	{ Name = "pc_ui08", W = 1920, H = 1080, Device = "PC", State = "search", UiScale = 0.8 },
	{ Name = "phone_ui12_dock", W = 844, H = 390, Device = "Phone", State = "dock", UiScale = 1.2 },
}

local function c3(c: Color3): { number }
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function collect(root: GuiObject, extra: Instance?): { any }
	local o = root.AbsolutePosition
	local out = {}
	local function walk(inst: Instance, depth: number, path: string)
		for _, c in inst:GetChildren() do
			if c:IsA("GuiObject") and c.Visible then
				local p, s = c.AbsolutePosition - o, c.AbsoluteSize
				local e: { [string]: any } = { n = c.Name, path = path .. c.Name, c = c.ClassName, d = depth, x = p.X, y = p.Y, w = s.X, h = s.Y,
					z = c.ZIndex, r = c.Rotation, bg = c3(c.BackgroundColor3), bt = c.BackgroundTransparency }
				local corner = c:FindFirstChildOfClass("UICorner")
				if corner then
					e.cr = { corner.CornerRadius.Scale, corner.CornerRadius.Offset }
				end
				for _, k in c:GetChildren() do
					if k:IsA("UIStroke") and k.Enabled then
						e.st = { c3(k.Color), k.Transparency, k.Thickness }
					elseif k:IsA("UIGradient") and k.Enabled then
						local kps = {}
						for _, kp in k.Transparency.Keypoints do
							table.insert(kps, { kp.Time, kp.Value })
						end
						e.gr = { k.Rotation, kps }
					end
				end
				if c:IsA("TextLabel") or c:IsA("TextButton") then
					e.t = c.Text
					e.tc = c3(c.TextColor3)
					e.tt = c.TextTransparency
					e.ts = c.TextSize
					e.ax = c.TextXAlignment.Name
					e.ay = c.TextYAlignment.Name
				end
				if c:IsA("ImageLabel") or c:IsA("ImageButton") then
					e.i = c.Image
					e.ic = c3(c.ImageColor3)
					e.it = c.ImageTransparency
				end
				-- the UIScale chain (Roblox applies a part's FIRST UIScale): text sizes and strokes are pre-scale
				local scale = 1
				local n: Instance? = c
				while n ~= nil and n ~= root.Parent do
					local first = n:FindFirstChildOfClass("UIScale")
					if first then
						scale *= first.Scale
					end
					n = n.Parent
				end
				e.k = scale
				table.insert(out, e)
				walk(c, depth + 1, path .. c.Name .. ".")
			end
		end
	end
	walk(root, 0, "")
	if extra ~= nil then
		walk(extra, 0, "Fx.")
	end
	return out
end

return function(port: number, only: { string }?): string
	local Fresh = loadstring(ServerStorage.DevTools.FreshRequire.Source)().new()
	local Banner = Fresh:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.Banner)
	local scalerModule = game.StarterPlayer.StarterPlayerScripts.Client.Controllers:FindFirstChild("DisplaySettingsController")
	scalerModule = scalerModule and scalerModule:FindFirstChild("UiScaler")
	local UiScaler = if scalerModule then Fresh:Require(scalerModule) else nil
	local folder = Instance.new("Folder")
	folder.Name = "_lhp_mb_dump"
	folder.Archivable = false
	folder.Parent = ServerStorage
	local results = {}
	local ok, err = pcall(function()
		for _, sc in SCENES do
			if only ~= nil and table.find(only, sc.Name) == nil then
				continue
			end
			local gui = StarterGui.UI.Drafts.MatchmakingScreen_V2:Clone()
			gui.Archivable = false
			gui:SetAttribute("ForceDevice", sc.Device)
			gui:SetAttribute("AvatarUserId", 156)
			local scaler = gui:FindFirstChild("Scaler")
			if scaler then
				scaler:Destroy()
			end
			gui.Parent = folder
			local screen = gui:FindFirstChild("Screen") :: Frame
			screen.Size = UDim2.fromOffset(sc.W, sc.H)
			task.wait()
			if sc.UiScale then
				gui:SetAttribute("UiScale", sc.UiScale) -- the binder draws FinalSettings' UI SCALE (UiScaleSelf)
			end
			local b = Banner.bind(gui, {})
			local attachment = nil
			if sc.UiScale and UiScaler then
				attachment = UiScaler.attach(gui, sc.UiScale) -- (it leaves a UiScaleSelf screen alone)
			end
			local function step(seconds: number)
				for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
					b:Step(1 / 60)
				end
				task.wait()
			end
			b:Refit()
			b:Land(sc.Mode or "1V1", "MATCHMAKING...", GREY, 45)
			if sc.State == "land" then
				step(sc.At or 0.3)
			else
				step(1.4)
				b:SetTimer(46, false)
				step(0.6)
				step(0.05) -- (a deferred UiScaler follow, then the layout reads it)
			end
			if sc.State == "hover" then
				b:Hover(true)
				step(0.3)
			elseif sc.State == "cancel" then
				b:SetStatus("CANCELLED", RED)
				b:Cancel()
				step(0.12)
			elseif sc.State == "found" or sc.State == "teleport" then
				b:SetStatus("MATCH FOUND!", LIME)
				b:SetTimer(46, true)
				b:Found()
				step(0.4)
				if sc.State == "teleport" then
					step(0.8)
					b:SetStatus("TELEPORTING...", LIME)
					b:HideCancel()
					step(0.5)
				end
			elseif sc.State == "dock" then
				b:SetDock(true)
				step(0.6)
			end
			local ink = gui:FindFirstChild("BarInkFx")
			ink = ink and ink:FindFirstChild("Ink")
			local nodes = collect(screen, ink)
			local s = b:Inspect()
			local body = Http:JSONEncode({ name = sc.Name, w = sc.W, h = sc.H, device = s.Device, state = sc.State, top = s.Top, scale = s.Scale, uiScale = s.UiScale, drawn = s.Drawn, nodes = nodes })
			local reply = Http:PostAsync(string.format("http://127.0.0.1:%d/save?dir=dumps&name=%s.json", port, sc.Name), body, Enum.HttpContentType.TextPlain)
			table.insert(results, string.format("%s %s top %.1f drawn %.3f nodes %d %s", sc.Name, tostring(s.Device), s.Top or -1, s.Drawn or -1, #nodes, reply))
			if attachment then
				attachment:Destroy()
			end
			b:Destroy()
			gui:Destroy()
		end
	end)
	folder:Destroy()
	if not ok then
		table.insert(results, "ERROR " .. tostring(err))
	end
	return table.concat(results, "\n")
end

-- Layout dump of the InkShot death screen bound by the real V2 binder (Studio not drawing: no capture possible).
-- Binds a non-Archivable clone in StarterGui (laid out at the viewport size), steps it to T seconds after a splat,
-- writes every visible GuiObject's absolute box / rotation / art / text / colours to the build server
-- (captures/layout_<tag>.json), then removes the clone. Fill T / TAG / KILLER_HP below via string.format.
local T, TAG, KILLER_HP, KILLER_ALIVE = __T__, "__TAG__", __HP__, __ALIVE__
local HOVER_AT: number? = __HOVER__ -- (2026-10-18) the pointer goes onto SPAWN at this time (Jelly mode)
local Http = game:GetService("HttpService")
local NAME = "DeathScreenV2Dump"
local old = game.StarterGui:FindFirstChild(NAME)
if old then old:Destroy() end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local Dispatcher = F:Require(Controllers.UIController.MatchHud.Screens.SplattedScreen)
local source = game.StarterGui.UI:FindFirstChild("SplattedScreen")
if source == nil or source:GetAttribute("Layout") ~= "InkShot" then
	source = game.StarterGui.UI.Drafts.SplattedScreen_InkShot
end
local gui = source:Clone()
gui.Name = NAME
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
local scaler = gui:FindFirstChild("Scaler")
if scaler then scaler:Destroy() end
gui.Parent = game.StarterGui
if __BOX__ then
	-- lay the screen out in a 16:9 box (the Studio viewport is wider), to compare with the 1920 x 1080 Figma frame
	local screenFrame = gui:FindFirstChild("Screen") :: Frame
	local h = gui.AbsoluteSize.Y
	screenFrame.Size = UDim2.fromOffset(math.floor(h * 16 / 9 + 0.5), h)
	screenFrame.Position = UDim2.fromScale(0.5, 0.5)
end
local killer = { HP = KILLER_HP, MaxHP = 200, Alive = KILLER_ALIVE, Present = true }
local screen = Dispatcher.new({
	LocalColor = function() return Color3.fromRGB(255, 138, 20) end,
	RequestRespawnNow = function() end,
	SetShown = function(shown) gui.Enabled = shown end,
	CanRespawn = function() return true end,
	KillerHealth = function() return killer end,
}, function() return gui end)
local DIED = 1000
local out = { Tag = TAG, T = T, Viewport = { gui.AbsoluteSize.X, gui.AbsoluteSize.Y }, Items = {} }
local ok, err = pcall(function()
	screen:Show({ KillerName = "cosmicfox", WeaponId = "InkShotgun", SourceKind = "Weapon", Color = Color3.fromRGB(47, 91, 255),
		RespawnAt = DIED + 10, ReadyAt = DIED + 5, DiedAt = DIED, KillerUserId = 156, KillerId = 4 }, 0)
	for i = 0, math.floor(T * 30) do
		if HOVER_AT ~= nil and i / 30 >= HOVER_AT and not screen._hoverHot then
			screen._hoverHot = true
			screen._hoverSince = i / 30
			screen._hoverLeftAt = nil
		end
		screen:Step({ Dt = 1 / 30, Now = i / 30, ServerNow = DIED + i / 30 })
	end
	screen:Step({ Dt = 1 / 30, Now = T, ServerNow = DIED + T })
	task.wait()
	local order = 0
	local function visibleChain(o: Instance): boolean
		local x: Instance? = o
		while x ~= nil and x ~= gui do
			if x:IsA("GuiObject") and not x.Visible then
				return false
			end
			x = x.Parent
		end
		return true
	end
	local function absRotation(o: Instance): number
		local r = 0
		local x: Instance? = o
		while x ~= nil and x ~= gui do
			if x:IsA("GuiObject") then r += x.Rotation end
			x = x.Parent
		end
		return r
	end
	local function zpath(o: Instance): { number }
		local list = {}
		local x: Instance? = o
		while x ~= nil and x ~= gui do
			if x:IsA("GuiObject") then table.insert(list, 1, x.ZIndex) end
			x = x.Parent
		end
		return list
	end
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and visibleChain(d) then
			order += 1
			local item: any = {
				Path = string.sub(d:GetFullName(), #gui:GetFullName() + 2),
				Class = d.ClassName,
				Order = order,
				Z = zpath(d),
				X = d.AbsolutePosition.X, Y = d.AbsolutePosition.Y, W = d.AbsoluteSize.X, H = d.AbsoluteSize.Y,
				R = absRotation(d),
				BgT = d.BackgroundTransparency,
				Bg = d.BackgroundColor3:ToHex(),
			}
			local scale = d:FindFirstChildOfClass("UIScale")
			item.Scale = if scale then scale.Scale else 1
			local corner = d:FindFirstChildOfClass("UICorner")
			if corner then item.Corner = { corner.CornerRadius.Scale, corner.CornerRadius.Offset } end
			local stroke = d:FindFirstChildOfClass("UIStroke")
			if stroke and stroke.Enabled then item.Stroke = { stroke.Thickness, stroke.Color:ToHex(), stroke.Transparency, stroke.ApplyStrokeMode.Name } end
			local grad = d:FindFirstChildOfClass("UIGradient")
			if grad and grad.Enabled then
				local keys = {}
				for _, k in grad.Color.Keypoints do table.insert(keys, { k.Time, k.Value:ToHex() }) end
				local tk = {}
				for _, k in grad.Transparency.Keypoints do table.insert(tk, { k.Time, k.Value }) end
				item.Grad = { Rotation = grad.Rotation, Color = keys, Transparency = tk, Offset = { grad.Offset.X, grad.Offset.Y } }
			end
			if d:IsA("ImageLabel") or d:IsA("ImageButton") then
				item.Image = d.Image
				item.ImgT = d.ImageTransparency
				item.ImgC = d.ImageColor3:ToHex()
				item.Rect = { d.ImageRectOffset.X, d.ImageRectOffset.Y, d.ImageRectSize.X, d.ImageRectSize.Y }
				item.ScaleType = d.ScaleType.Name
			end
			if d:IsA("TextLabel") then
				item.Text = d.Text
				item.TxtT = d.TextTransparency
				item.TxtC = d.TextColor3:ToHex()
				item.XAlign = d.TextXAlignment.Name
			end
			if d:IsA("ViewportFrame") then item.Viewport = true end
			table.insert(out.Items, item)
		end
	end
	out.Inspect = screen:Inspect()
	out.Inspect.InkColor = nil
	screen:Destroy()
end)
gui:Destroy()
if not ok then
	return "ERROR " .. tostring(err)
end
local body = Http:JSONEncode(out)
local reply = Http:PostAsync("http://127.0.0.1:8941/save?dir=captures&name=layout_" .. TAG .. ".json", body, Enum.HttpContentType.TextPlain)
return reply .. " items=" .. #out.Items .. " viewport=" .. out.Viewport[1] .. "x" .. out.Viewport[2]

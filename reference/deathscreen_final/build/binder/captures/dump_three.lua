-- Layout dump of DeathScreenFinal bound by the real SplattedScreenV2 (Final mode), for a visual check while Studio
-- isn't drawing (screen_capture times out). After reference/deathscreen_inkshot/build/dump_layout.lua (2026-10-17).
-- Binds a non-Archivable clone of StarterGui.UI.Drafts.SplattedScreen_Final in StarterGui with its Screen laid out at
-- 1920 x 1080 px, steps a death to T s (LOBBY pressed at PRESS_AT, during the lock or once lit), writes every visible
-- GuiObject's absolute box / rotation / art / text / colours to the build server (captures/layout_<TAG>.json), then
-- removes the clone. Background task: the result is in _G.DsBinderDump[TAG].
_G.DsBinderDump = _G.DsBinderDump or {}
local function dumpOne(T, TAG, PRESS_AT, HOVER)
	_G.DsBinderDump[TAG] = "running"
	local Http = game:GetService("HttpService")
	local NAME = "DeathScreenFinalDump"
	local old = game.StarterGui:FindFirstChild(NAME)
	if old then
		old:Destroy()
	end
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
	local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
	local Dispatcher = F:Require(Controllers.UIController.MatchHud.Screens.SplattedScreen)
	local gui = game.StarterGui.UI.Drafts.SplattedScreen_Final:Clone()
	gui.Name = NAME
	gui.Archivable = false
	gui.DisplayOrder = 1000
	gui.Enabled = true
	local scaler = gui:FindFirstChild("Scaler")
	if scaler then
		scaler:Destroy()
	end
	local screenFrame = gui:FindFirstChild("Screen") :: Frame
	screenFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	screenFrame.Size = UDim2.fromOffset(1920, 1080)
	screenFrame.Position = UDim2.fromOffset(960, 540)
	gui.Parent = game.StarterGui
	local screen = Dispatcher.new({
		LocalColor = function()
			return Color3.fromRGB(178, 240, 44)
		end,
		RequestRespawnNow = function() end,
		SetShown = function(shown)
			gui.Enabled = shown
		end,
		CanRespawn = function()
			return true
		end,
		RequestLeave = function()
			return true
		end,
	}, function()
		return gui
	end)
	local DIED = 1000
	local out = { Tag = TAG, T = T, Viewport = { 1920, 1080 }, Items = {} }
	local ok, err = pcall(function()
		screen:SetRespawnKey("SPACE")
		screen:SetLobbyKey("L")
		screen:Show({ KillerName = "LIAMBORN", WeaponId = "InkShotgun", SourceKind = "Weapon", Color = Color3.fromRGB(47, 91, 255),
			RespawnAt = DIED + 10, ReadyAt = DIED + 5, DiedAt = DIED, LobbyLockUntil = DIED + 5 }, 0)
		local pressed = false
		for i = 0, math.floor(T * 60) do
			local now = i / 60
			if PRESS_AT ~= nil and not pressed and now >= PRESS_AT then
				pressed = true
				screen:TryLeave(now)
			end
			if HOVER ~= "" and now >= T - 0.25 then
				screen:_setHover(HOVER, true)
			end
			screen:Step({ Dt = 1 / 60, Now = now, ServerNow = DIED + now })
			if i % 30 == 0 then
				task.wait()
			end
		end
		screen:Step({ Dt = 1 / 60, Now = T, ServerNow = DIED + T })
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
				if x:IsA("GuiObject") then
					r += x.Rotation
				end
				x = x.Parent
			end
			return r
		end
		local function zpath(o: Instance): { number }
			local list = {}
			local x: Instance? = o
			while x ~= nil and x ~= gui do
				if x:IsA("GuiObject") then
					table.insert(list, 1, x.ZIndex)
				end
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
					X = d.AbsolutePosition.X,
					Y = d.AbsolutePosition.Y,
					W = d.AbsoluteSize.X,
					H = d.AbsoluteSize.Y,
					R = absRotation(d),
					BgT = d.BackgroundTransparency,
					Bg = d.BackgroundColor3:ToHex(),
				}
				local scale = d:FindFirstChildOfClass("UIScale")
				item.Scale = if scale then scale.Scale else 1
				local corner = d:FindFirstChildOfClass("UICorner")
				if corner then
					item.Corner = { corner.CornerRadius.Scale, corner.CornerRadius.Offset }
				end
				local stroke = d:FindFirstChildOfClass("UIStroke")
				if stroke and stroke.Enabled then
					item.Stroke = { stroke.Thickness, stroke.Color:ToHex(), stroke.Transparency, stroke.ApplyStrokeMode.Name }
				end
				local grad = d:FindFirstChildOfClass("UIGradient")
				if grad and grad.Enabled then
					local keys = {}
					for _, k in grad.Color.Keypoints do
						table.insert(keys, { k.Time, k.Value:ToHex() })
					end
					local tk = {}
					for _, k in grad.Transparency.Keypoints do
						table.insert(tk, { k.Time, k.Value })
					end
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
				if d:IsA("ViewportFrame") then
					item.Viewport = true
				end
				table.insert(out.Items, item)
			end
		end
		local inspect = screen:Inspect()
		out.Inspect = {
			Mode = inspect.Mode,
			RespawnNow = inspect.RespawnNow,
			ButtonText = inspect.ButtonText,
			ButtonFace = inspect.ButtonFace,
			Count = inspect.Count,
			CountPhase = inspect.CountPhase,
			SpawnFill = inspect.SpawnFill,
			SpawnKey = inspect.SpawnKey,
			Lobby = inspect.Lobby,
			Wave = inspect.Wave,
			Wiggle = inspect.Wiggle,
			Shine = inspect.Shine,
		}
		screen:Destroy()
	end)
	gui:Destroy()
	if not ok then
		_G.DsBinderDump[TAG] = "ERROR " .. tostring(err)
		return
	end
	local body = Http:JSONEncode(out)
	local reply = Http:PostAsync("http://127.0.0.1:8877/save?dir=captures&name=layout_" .. TAG .. ".json", body, Enum.HttpContentType.TextPlain)
	_G.DsBinderDump[TAG] = reply .. " items=" .. #out.Items
end
task.spawn(function()
	task.wait()
	for _, s in { { 6.0, "fready", nil, "" }, { 4.12, "frefused", 4.0, "" }, { 6.32, "fleaving", 6.2, "" } } do
		dumpOne(s[1], s[2], s[3], s[4])
	end
	_G.DsBinderDump.All = "done"
end)
return "started 3 dumps"

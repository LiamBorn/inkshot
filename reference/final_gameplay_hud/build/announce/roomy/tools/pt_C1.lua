local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
local function now() return workspace:GetServerTimeNow() end
local function clean(v, d)
	d = d or 0
	local t = typeof(v)
	if t == "number" then return if v ~= v or math.abs(v) == math.huge then tostring(v) else math.round(v * 1000) / 1000 end
	if v == nil or t == "string" or t == "boolean" then return v end
	if t == "Vector2" then return { math.round(v.X * 10) / 10, math.round(v.Y * 10) / 10 } end
	if t == "Color3" then return "#" .. v:ToHex() end
	if t ~= "table" then return tostring(v) end
	if d > 5 then return "..." end
	local arr = true
	for k in v do
		if type(k) ~= "number" then arr = false break end
	end
	local o = {}
	for k, x in v do o[if arr then k else tostring(k)] = clean(x, d + 1) end
	return o
end
local function J(v) local ok, s = pcall(Http.JSONEncode, Http, clean(v)) return if ok then s else "JSON error " .. tostring(s) end
local function stamp(text)
	local g = P.PlayerGui:FindFirstChild("PT_Timer")
	if g == nil then
		g = Instance.new("ScreenGui")
		g.Name, g.Archivable, g.ResetOnSpawn, g.IgnoreGuiInset, g.DisplayOrder = "PT_Timer", false, false, true, 9999
		local l = Instance.new("TextLabel")
		l.Name, l.AnchorPoint, l.Position, l.Size = "L", Vector2.new(0, 1), UDim2.new(0, 6, 1, -4), UDim2.fromOffset(660, 20)
		l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3 = Color3.new(0, 0, 0), 0.3, Color3.fromRGB(255, 255, 120)
		l.Font, l.TextSize, l.TextXAlignment = Enum.Font.Code, 15, Enum.TextXAlignment.Left
		l.Parent = g
		g.Parent = P.PlayerGui
	end
	g.L.Text = string.format("%s  @%.2f", text, now() % 1000)
end
local t0 = os.clock()
while P.PlayerGui:GetAttribute("LoadingDoneAt") == nil and os.clock() - t0 < 20 do task.wait(0.25) end
local frames = 0
local conn = Run.RenderStepped:Connect(function() frames += 1 end)
task.wait(0.5)
conn:Disconnect()
local UIS = game:GetService("UserInputService")
local vp = workspace.CurrentCamera.ViewportSize
local inset = game:GetService("GuiService"):GetGuiInset()
local function bridge(name) local m = CC:FindFirstChild(name) return m ~= nil and m:FindFirstChild("DevBridge") ~= nil end
stamp("C1 boot")
return J({
	LoadingDoneAt = P.PlayerGui:GetAttribute("LoadingDoneAt"), WaitedS = os.clock() - t0,
	Drawing = vp.X > 1 and frames >= 5, FramesIn0_5s = frames, Viewport = vp,
	MouseLeftDown = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1),
	MouseRightDown = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2),
	CentreForMouseInput = Vector2.new(vp.X / 2 - inset.X, vp.Y / 2 - inset.Y), GuiInset = inset,
	ServerRole = RS:GetAttribute("ServerRole"), MatchPhase = RS:GetAttribute("MatchPhase"), Deployed = P:GetAttribute("Deployed"),
	Bridges = { UI = UI ~= nil, Lobby = bridge("LobbyController"), Gamemodes = bridge("GamemodesController"), Weapon = bridge("WeaponController") },
})


local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 4138629143 or #src ~= 58162 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local DROP = CONFIG.Walker.RootSize.Y / 2 + CONFIG.Walker.HipHeight -- root centre to feet\n", "local DROP = CONFIG.Walker.RootSize.Y / 2 + CONFIG.Walker.HipHeight -- root centre to feet\n-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) step()'s per-walker vectors and the puppet setter, made once (every\n-- walker made them, and a closure, every frame): the same values, the same pcall\nlocal FEET_DROP = Vector3.new(0, DROP, 0)\nlocal PROBE_LIFT = Vector3.new(0, 0.5, 0)\nlocal PROBE_DOWN = Vector3.new(0, -(0.5 + T.GroundProbe), 0)\nlocal function setPuppetFrame(puppet: any, frame: CFrame)\n\tpuppet:SetCFrame(frame)\nend\n" })
table.insert(H, { "\t-- the local walker follows the controls (camera-relative)\n\tlocal function steer()\n", "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) steer()'s keys, one table refilled every frame (moveInput only reads it)\n\tlocal steerKeys: Keys = { Forward = false, Back = false, Left = false, Right = false }\n\n\t-- the local walker follows the controls (camera-relative)\n\tlocal function steer()\n" })
table.insert(H, { "\t\tlocal keys: Keys = {\n\t\t\tForward = anyDown(FORWARD_KEYS),\n\t\t\tBack = anyDown(BACK_KEYS),\n\t\t\tLeft = if arrows then anyDown(LEFT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.A),\n\t\t\tRight = if arrows then anyDown(RIGHT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.D),\n\t\t}\n", "\t\tlocal keys = steerKeys\n\t\tkeys.Forward = anyDown(FORWARD_KEYS)\n\t\tkeys.Back = anyDown(BACK_KEYS)\n\t\tkeys.Left = if arrows then anyDown(LEFT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.A)\n\t\tkeys.Right = if arrows then anyDown(RIGHT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.D)\n" })
table.insert(H, { "\t-- (2026-11-03, Roblox) Roblox's own camera follows this visit's walker while camera input is allowed; under a menu,\n", "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) a first frame's distance (two attribute reads), worked out only when a\n\t-- first frame is placed (robloxCamera did it every frame for nothing)\n\tlocal function robloxStartDistance(): number\n\t\tlocal low, high = robloxZoom(if robloxClaim ~= nil then robloxClaim.MaxZoom else 128)\n\t\treturn math.clamp(T.RobloxStartDistance, low, high)\n\tend\n\n\t-- (2026-11-03, Roblox) Roblox's own camera follows this visit's walker while camera input is allowed; under a menu,\n" })
table.insert(H, { "\t\tlocal player = Players.LocalPlayer\n\t\tlocal low, high = robloxZoom(if robloxClaim ~= nil then robloxClaim.MaxZoom else 128)\n\t\tlocal startDistance = math.clamp(T.RobloxStartDistance, low, high)\n\t\tlocal entry = if localModel ~= nil then entries[localModel] else nil\n", "\t\tlocal player = Players.LocalPlayer\n\t\tlocal entry = if localModel ~= nil then entries[localModel] else nil\n" })
table.insert(H, { "WalkCamera.yawOf(root.CFrame.LookVector, CONFIG.SpawnFacing), startDistance, T.RobloxStartPitch)\n", "WalkCamera.yawOf(root.CFrame.LookVector, CONFIG.SpawnFacing), robloxStartDistance(), T.RobloxStartPitch)\n" })
table.insert(H, { "\t\t\tcurrent.CFrame = LobbyWalk.robloxPose(CONFIG.Origin, CONFIG.SpawnFacing, startDistance, T.RobloxStartPitch)\n", "\t\t\tcurrent.CFrame = LobbyWalk.robloxPose(CONFIG.Origin, CONFIG.SpawnFacing, robloxStartDistance(), T.RobloxStartPitch)\n" })
table.insert(H, { "\t\t\t\tlocal feet = root.Position - Vector3.new(0, DROP, 0)\n\t\t\t\tgrounded = Workspace:Raycast(feet + Vector3.new(0, 0.5, 0), Vector3.new(0, -(0.5 + T.GroundProbe), 0), probe) ~= nil\n\t\t\tend\n\t\t\tpcall(function()\n\t\t\t\tpuppet:SetCFrame(frame)\n\t\t\tend)\n", "\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the probe stays every frame (plate parts stream in and out, so a\n\t\t\t\t-- still walker's answer can change); only its vectors are made once now\n\t\t\t\tlocal feet = root.Position - FEET_DROP\n\t\t\t\tgrounded = Workspace:Raycast(feet + PROBE_LIFT, PROBE_DOWN, probe) ~= nil\n\t\t\tend\n\t\t\tpcall(setPuppetFrame, puppet, frame) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) no closure per walker\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2738556818 or #src ~= 59289 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 4138629143 -> 2738556818 live=%d bytes=%d", PATH, sum(now), #now)

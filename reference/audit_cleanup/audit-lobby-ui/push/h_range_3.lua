local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1661687263 or #src ~= 52786 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal cameraTaken = false\n\tlocal cameraModeBefore: string? = nil", "\tlocal cameraTaken = false\n\tlocal cameraModeBefore: string? = nil\n\tlocal cameraBefore: { Type: Enum.CameraType, Fov: number }? = nil -- (audit client_ui_lobby#28)" })
table.insert(H, { "\t\tif cameraTaken then\n\t\t\treturn\n\t\tend\n\t\tcameraTaken = true\n\t\tlocal lobbyView = deps.View", "\t\tif cameraTaken then\n\t\t\treturn\n\t\tend\n\t\tcameraTaken = true\n\t\t-- (2026-11-12, audit client_ui_lobby#28) the range writes CameraType and FieldOfView every frame: kept to give back\n\t\tlocal camera = Workspace.CurrentCamera\n\t\tcameraBefore = if camera ~= nil then { Type = camera.CameraType, Fov = camera.FieldOfView } else nil\n\t\tlocal lobbyView = deps.View" })
table.insert(H, { "\t\tif not cameraTaken then\n\t\t\treturn\n\t\tend\n\t\tcameraTaken = false\n\t\tlocal controller = deps.CameraController", "\t\tif not cameraTaken then\n\t\t\treturn\n\t\tend\n\t\tcameraTaken = false\n\t\t-- (2026-11-12, audit client_ui_lobby#28) the camera as it was, before its controller takes it again\n\t\tlocal camera = Workspace.CurrentCamera\n\t\tlocal was = cameraBefore\n\t\tcameraBefore = nil\n\t\tif camera ~= nil and was ~= nil then\n\t\t\tpcall(function()\n\t\t\t\tcamera.CameraType = was.Type\n\t\t\t\tcamera.FieldOfView = was.Fov\n\t\t\tend)\n\t\tend\n\t\tlocal controller = deps.CameraController" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1998141081 or #src ~= 53477 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1661687263 -> 1998141081 live=%d bytes=%d", PATH, sum(now), #now)

local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1846114106 or #src ~= 46300 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal result = table.pack(pcall(fn, target, ...))\n\tif not result[1] then\n\t\twarnOnce(\"Call\" .. method, \"binder:\" .. method .. \" failed: \" .. tostring(result[2]))\n\t\treturn nil\n\tend\n\treturn result[2]\n", "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the first two results without a table (the frame step calls\n\t-- this every frame): the same pcall, the same warning, the same result\n\tlocal ok, result = pcall(fn, target, ...)\n\tif not ok then\n\t\twarnOnce(\"Call\" .. method, \"binder:\" .. method .. \" failed: \" .. tostring(result))\n\t\treturn nil\n\tend\n\treturn result\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2344598069 or #src ~= 46469 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1846114106 -> 2344598069 live=%d bytes=%d", PATH, sum(now), #now)

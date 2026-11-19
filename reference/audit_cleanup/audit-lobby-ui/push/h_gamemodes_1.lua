local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3510693897 or #src ~= 45678 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local modules: { [string]: any } = {}\nlocal looked: { [string]: boolean } = {}\n\nlocal function lazy(key: string, find: () -> Instance?): any\n\tif looked[key] then\n\t\treturn modules[key]\n\tend\n\tlooked[key] = true\n\tlocal ok, module = pcall(find)\n\tif ok and module ~= nil and module:IsA(\"ModuleScript\") then\n\t\tlocal loaded, result = pcall(require, module)\n\t\tif loaded then\n\t\t\tmodules[key] = result\n\t\tend\n\tend\n\treturn modules[key]\nend", "local modules: { [string]: any } = {}\nlocal looked: { [string]: boolean } = {}\nlocal lookAgainAt: { [string]: number } = {} -- (audit client_ui_lobby#43) a failed lookup's next try\n\nlocal function lazy(key: string, find: () -> Instance?): any\n\tif looked[key] then\n\t\treturn modules[key]\n\tend\n\t-- (2026-11-12, audit client_ui_lobby#43) only a success is cached: a module missing early (or failing to load) is\n\t-- looked for again 2 s later (one early failure used to turn queueing off until rejoin)\n\tif os.clock() < (lookAgainAt[key] or -math.huge) then\n\t\treturn nil\n\tend\n\tlocal ok, module = pcall(find)\n\tif ok and module ~= nil and module:IsA(\"ModuleScript\") then\n\t\tlocal loaded, result = pcall(require, module)\n\t\tif loaded then\n\t\t\tmodules[key] = result\n\t\t\tlooked[key] = true\n\t\t\treturn result\n\t\tend\n\tend\n\tlookAgainAt[key] = os.clock() + 2\n\treturn nil\nend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2984489573 or #src ~= 46104 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3510693897 -> 2984489573 live=%d bytes=%d", PATH, sum(now), #now)

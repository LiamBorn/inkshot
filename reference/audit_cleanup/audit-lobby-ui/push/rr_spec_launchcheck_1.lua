local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Audit.Lobby.LaunchCheck.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1092751756 or #src ~= 6485 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\tt.it(\"refuses outside Studio, and Report() lists it all\", function()\n", "\t\t-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false\n\t\tt.it(\"ranked removed (Enabled = false): no storage error; a ranked playlist still queueable is one\", function()\n\t\t\tlocal f = fakes(true)\n\t\t\tf.Opts.RankedConfig = { Enabled = false, Storage = { UseDataStores = false } }\n\t\t\tf.Opts.QueueConfig.Playlists.Ranked4v4.Queueable = false\n\t\t\tf.Opts.QueueConfig.Playlists.DevRanked.Queueable = false\n\t\t\tlocal r = LaunchCheck.Run(f.Opts)\n\t\t\tt.expect(r.Ok).toBe(true)\n\t\t\tt.expect(has(r.Errors, \"UseDataStores\")).toBe(false)\n\t\t\tf.Opts.QueueConfig.Playlists.Ranked4v4.Queueable = true\n\t\t\tf.Opts.QueueConfig.Playlists.DevRanked.Queueable = nil -- not closed: still queueable\n\t\t\tr = LaunchCheck.Run(f.Opts)\n\t\t\tt.expect(r.Ok).toBe(false)\n\t\t\tt.expect(has(r.Errors, \"RankedConfig.Enabled is false but ranked playlist Ranked4v4 is still queueable\")).toBe(true)\n\t\t\tt.expect(has(r.Errors, \"ranked playlist DevRanked is still queueable\")).toBe(true) -- Studio-only ones too\n\t\t\tt.expect(has(r.Errors, \"UseDataStores\")).toBe(false) -- the storage rule passes while ranked is removed\n\t\t\tt.expect(has(r.Errors, \"Quick\")).toBe(false) -- not ranked\n\t\t\tf.Root:Destroy()\n\t\tend)\n\n\t\tt.it(\"refuses outside Studio, and Report() lists it all\", function()\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 351289791 or #src ~= 7655 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1092751756 -> 351289791 live=%d bytes=%d", PATH, sum(now), #now)

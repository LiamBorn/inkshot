local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 753494168 or #src ~= 45263 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t    A Full <-> Lite change reaches a running show only through handle:SetLod when CrateShow has it.\n", "\t    A Full <-> Lite change reaches a running show only through handle:SetLod when CrateShow has it.\n\t    (audit 2026-11-14, round 6, client_ui_meta#31) CrateShow has it only while LiveLod is on: Full -> Lite in place\n\t    (its heavy effects stop for the rest of the show); a Lite show stays Lite (SetLod false: the entry keeps Lite).\n" })
table.insert(H, { "CrateController.CameraShake = true -- the opener's camera shake (handle:Shake, session.js shake); false = off\n", "CrateController.CameraShake = true -- the opener's camera shake (handle:Shake, session.js shake); false = off\n-- (audit 2026-11-14, round 6, client_ui_meta#31) LiveLod: the LOD reaches a running show. On: shows are played\n-- with opts.LiveLod, so one that drifts past the Full radius or loses its Full slot stops drawing its heavy effects\n-- (particles, globs, splats, glow, lights, ink, gun, koi spirits) for the rest of the show and the \"3 Full at most\"\n-- budget holds. Off (default = before the audit): a show keeps the LOD it started with.\nCrateController.LiveLod = false\n" })
table.insert(H, { "\t\tEffects = crateInk(), -- (crate VFX v2)\n", "\t\tEffects = crateInk(), -- (crate VFX v2)\n\t\tLiveLod = CrateController.LiveLod == true, -- (audit 2026-11-14, round 6, client_ui_meta#31) CrateShow's SetLod\n" })
table.insert(H, { "\t\t\t\tlocal ok = pcall(handle.SetLod, handle, lod)\n\t\t\t\tif ok then\n", "\t\t\t\tlocal ok, took = pcall(handle.SetLod, handle, lod)\n\t\t\t\tif ok and took ~= false then -- (audit 2026-11-14, round 6, client_ui_meta#31) false: it can't (Lite stays Lite)\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2552166469 or #src ~= 46186 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 753494168 -> 2552166469 live=%d bytes=%d", PATH, sum(now), #now)

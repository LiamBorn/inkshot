local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Crates.Styles.Koi"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1528526633 or #src ~= 33996 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tsplats, globs, glow sprite or lights.\n", "\tsplats, globs, glow sprite or lights.\n\t(audit 2026-11-14, round 6, client_ui_meta#31) ctx.LiteNow() true (CrateShow's handle:SetLod(\"Lite\") on a Full show):\n\tfrom the next Step the spirits, the chest light and the gun stop (CrateShow stops the effects added here).\n" })
table.insert(H, { "\tOneShot: (at: number, name: string, fire: () -> ()) -> (),\n}\n", "\tOneShot: (at: number, name: string, fire: () -> ()) -> (),\n\tLiteNow: (() -> boolean)?, -- (audit 2026-11-14, round 6, client_ui_meta#31) true once CrateShow's handle:SetLod(\"Lite\") ran\n}\n" })
table.insert(H, { "\t\tlocal s = run.Scale\n\t\t-- body: fall (no tumble, a quarter-turn yaw into place), heavy land, charge hops, slam, sink\n", "\t\tlocal s = run.Scale\n\t\tlocal skip = ctx.LiteNow ~= nil and (ctx.LiteNow :: () -> boolean)() -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite\n\t\t-- body: fall (no tumble, a quarter-turn yaw into place), heavy land, charge hops, slam, sink\n" })
table.insert(H, { "\t\t\tlocal on = glowLevel > 0.02\n", "\t\t\tlocal on = glowLevel > 0.02 and not skip -- (audit 2026-11-14, round 6, client_ui_meta#31) off once set Lite\n" })
table.insert(H, { "\t\t\tif gun ~= nil then\n\t\t\t\tlocal cf = CFrame.new(at)\n", "\t\t\tif gun ~= nil and not skip then -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite: no gun\n\t\t\t\tlocal cf = CFrame.new(at)\n" })
table.insert(H, { "\t\t\t\tgun.Show(if visible then cf else nil, size)\n\t\t\t\trun.GunShown = visible\n\t\t\tend\n", "\t\t\t\tgun.Show(if visible then cf else nil, size)\n\t\t\t\trun.GunShown = visible\n\t\t\telseif gun ~= nil and run.GunShown then\n\t\t\t\trun.GunShown = false\n\t\t\t\tgun.Show(nil, 1)\n\t\t\tend\n" })
table.insert(H, { "\t\t\tstepFish(run, fish, t, moves)\n", "\t\t\tstepFish(run, fish, if skip then -1 else t, moves) -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite: the spirits go\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1839935666 or #src ~= 34825 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1528526633 -> 1839935666 live=%d bytes=%d", PATH, sum(now), #now)

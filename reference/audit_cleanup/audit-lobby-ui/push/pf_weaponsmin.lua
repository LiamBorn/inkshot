local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenMin"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3984465776 or #src ~= 64442 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal statText = {} :: { any }\n\tfor i = 1, 6 do\n\t\tstatFill[i], statTick[i], statTickA[i], statNum[i] = m:val(0), m:val(0), m:val(0), m:val(0)\n\t\tstatText[i] = { Text = \"\", Count = false, Suffix = \"\" }\n\tend\n", "\tlocal statText = {} :: { any }\n\tlocal statShown = {} :: { any } -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) each counter's last number, suffix, text\n\tfor i = 1, 6 do\n\t\tstatFill[i], statTick[i], statTickA[i], statNum[i] = m:val(0), m:val(0), m:val(0), m:val(0)\n\t\tstatText[i] = { Text = \"\", Count = false, Suffix = \"\" }\n\t\tstatShown[i] = { Text = \"\" }\n\tend\n" })
table.insert(H, { "\t\t\tif tx.Count then\n\t\t\t\tKit.setText(s.Value, Kit.fmt(statNum[i].V) .. tx.Suffix)\n\t\t\telse\n", "\t\t\tif tx.Count then\n\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) formatted again only when the number or its suffix changed (Kit.fmt\n\t\t\t\t-- is a pure function of it); Kit.setText still runs every frame, as before\n\t\t\t\tlocal n = statNum[i].V\n\t\t\t\tlocal shown = statShown[i]\n\t\t\t\tif shown.N ~= n or shown.Suffix ~= tx.Suffix then\n\t\t\t\t\tshown.N, shown.Suffix, shown.Text = n, tx.Suffix, Kit.fmt(n) .. tx.Suffix\n\t\t\t\tend\n\t\t\t\tKit.setText(s.Value, shown.Text)\n\t\t\telse\n" })
table.insert(H, { "\tfunction self.Step(_self: any, dt: number)\n\t\tif destroyed then\n\t\t\treturn\n\t\tend\n\t\tlocal d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)\n\t\tm:Step(d)\n\t\tsafe(function()\n\t\t\tstage:Step(d)\n\t\tend)\n", "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) Step's stage step, made once (a new closure every frame before)\n\tlocal stageDt = 0\n\tlocal function stepStage()\n\t\tstage:Step(stageDt)\n\tend\n\n\tfunction self.Step(_self: any, dt: number)\n\t\tif destroyed then\n\t\t\treturn\n\t\tend\n\t\tlocal d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)\n\t\tm:Step(d)\n\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the same pcall and warning as safe(), without its closure and pack\n\t\tstageDt = d\n\t\tlocal stepped, problem = pcall(stepStage)\n\t\tif not stepped then\n\t\t\twarn(\"[WeaponsScreenMin] \" .. tostring(problem))\n\t\tend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3749591405 or #src ~= 65403 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3984465776 -> 3749591405 live=%d bytes=%d", PATH, sum(now), #now)

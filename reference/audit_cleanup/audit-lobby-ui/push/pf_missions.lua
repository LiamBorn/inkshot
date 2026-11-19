local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2857012143 or #src ~= 161087 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tself._wake = math.huge -- something animates until this time (the open / close force-writes regardless)\n", "\tself._wake = math.huge -- something animates until this time (the open / close force-writes regardless)\n\tself._inkIdle = false -- (2026-11-13, round 4 perf, audit client_ui_meta#13) the ink's last Step found nothing live\n\tself._inkLag = 0 -- (2026-11-13, round 4 perf, audit client_ui_meta#13) seconds its clock owes for the frames it skipped\n" })
table.insert(H, { "\tif ink == nil or SW.InkFx == false or type(ink[method]) ~= \"function\" then\n\t\treturn nil\n\tend\n\tlocal ok, result = pcall(ink[method], ink, ...)\n", "\tif ink == nil or SW.InkFx == false or type(ink[method]) ~= \"function\" then\n\t\treturn nil\n\tend\n\t-- (2026-11-13, round 4 perf, audit client_ui_meta#13) its clock up to date first; the call may make it live again\n\tself:_inkCatchUp()\n\tself._inkIdle = false\n\tlocal ok, result = pcall(ink[method], ink, ...)\n" })
table.insert(H, { "\treturn result\nend\n\nfunction Binder._sound(self: any, cue: string)\n", "\treturn result\nend\n\n-- (2026-11-13, round 4 perf, audit client_ui_meta#13) the frames an idle ink skipped go on its clock at once (with\n-- nothing live, its Step only moves its clock)\nfunction Binder._inkCatchUp(self: any)\n\tlocal lag = self._inkLag or 0\n\tif lag > 0 and self._ink ~= nil then\n\t\tself._inkLag = 0\n\t\tpcall(self._ink.Step, self._ink, lag)\n\tend\nend\n\nfunction Binder._sound(self: any, cue: string)\n" })
table.insert(H, { "\tif self._ink ~= nil then\n\t\tpcall(self._ink.Step, self._ink, d)\n\tend\n", "\tif self._ink ~= nil then\n\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#13) an ink with nothing live has nothing to draw: its Step (a\n\t\t-- pcall and its live checks, every frame, hidden too) waits for its next call (_inkCall puts the time on its clock)\n\t\tif self._inkIdle then\n\t\t\tself._inkLag += d\n\t\telse\n\t\t\tlocal ok, busy = pcall(self._ink.Step, self._ink, d)\n\t\t\tself._inkIdle = ok and busy == false\n\t\tend\n\tend\n" })
table.insert(H, { "\tlocal text = if resetsAt ~= nil then MissionsLayout.timeLeft(resetsAt - self:_serverNow()) else \"\"\n", "\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the time string only when its whole second changes (timeLeft\n\t-- reads the floored seconds: the same second gives the same text)\n\tlocal text = \"\"\n\tif resetsAt ~= nil then\n\t\tlocal left = resetsAt - self:_serverNow()\n\t\tlocal whole = if left == left and left > 0 then math.floor(left) else 0\n\t\tif whole ~= self._leftWhole then\n\t\t\tself._leftText = MissionsLayout.timeLeft(whole)\n\t\t\tself._leftWhole = whole\n\t\tend\n\t\ttext = self._leftText\n\tend\n" })
table.insert(H, { "\t\tlocal roll = ease(T.Timer, (t - timer.RollAt) / T.Timer.Time)\n\t\tlocal rolling = t - timer.RollAt < T.Timer.Time\n\t\tlocal h = label.Size.Y.Scale\n\t\tif rolling then\n", "\t\tlocal rolling = t - timer.RollAt < T.Timer.Time\n\t\tif rolling then\n\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the roll's curve and label height only while it rolls\n\t\t\tlocal roll = ease(T.Timer, (t - timer.RollAt) / T.Timer.Time)\n\t\t\tlocal h = label.Size.Y.Scale\n" })
table.insert(H, { "\t\tlocal v = aval(c.Shown, t)\n\t\tlocal text = MissionsLayout.fmt(v)\n", "\t\tlocal v = aval(c.Shown, t)\n\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the count's text only when its shown value changes\n\t\tif v ~= c.FmtV then\n\t\t\tc.FmtText = MissionsLayout.fmt(v)\n\t\t\tc.FmtV = v\n\t\tend\n\t\tlocal text = c.FmtText\n" })
table.insert(H, { "\tlocal countText = MissionsLayout.fmt(nShown) .. \"/\" .. MissionsLayout.fmt(card.Shown.Target or 1)\n", "\tlocal countTarget = card.Shown.Target or 1\n\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) \"n/target\" only when either number changes\n\tif nShown ~= card.FmtN or countTarget ~= card.FmtTarget then\n\t\tcard.FmtCount = MissionsLayout.fmt(nShown) .. \"/\" .. MissionsLayout.fmt(countTarget)\n\t\tcard.FmtN = nShown\n\t\tcard.FmtTarget = countTarget\n\tend\n\tlocal countText = card.FmtCount\n" })
table.insert(H, { "\tif self._ink ~= nil and type(self._ink.Inspect) == \"function\" then\n\t\tlocal ok, v = pcall(self._ink.Inspect, self._ink)\n", "\tif self._ink ~= nil and type(self._ink.Inspect) == \"function\" then\n\t\tself:_inkCatchUp() -- (2026-11-13, round 4 perf, audit client_ui_meta#13) its clock as if it had stepped every frame\n\t\tlocal ok, v = pcall(self._ink.Inspect, self._ink)\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 203999892 or #src ~= 163260 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2857012143 -> 203999892 live=%d bytes=%d", PATH, sum(now), #now)

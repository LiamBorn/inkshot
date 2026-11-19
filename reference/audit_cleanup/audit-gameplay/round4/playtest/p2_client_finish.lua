-- Round 4 measurement playtest, Client: wait SECONDS, then finish every capture and summarise (labels, frame, memory, paint, FX, audio, map)
local SECONDS = 20
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local P = Players.LocalPlayer
local root = P.PlayerScripts.Client
local function bridge(path: string): BindableFunction?
	local cur: Instance? = root
	for _, seg in string.split(path, "/") do cur = if cur then cur:FindFirstChild(seg) else nil end
	return if cur then cur:FindFirstChild("DevBridge") :: BindableFunction? else nil
end
local function fmt(v: any): string
	if type(v) == "number" then return string.format("%.4g", v) end
	return tostring(v)
end
local function flat(t: any, keys: { string }?): string
	if type(t) ~= "table" then return tostring(t) end
	local parts = {}
	local list = keys or {}
	if keys == nil then for k, v in t do if type(v) ~= "table" then table.insert(list, tostring(k)) end end table.sort(list) end
	for _, k in list do if t[k] ~= nil then table.insert(parts, k .. "=" .. fmt(t[k])) end end
	return table.concat(parts, " ")
end
-- allocation rate while waiting: the sum of every per-frame rise of the Lua heap (gcinfo, KB); a GC step shows as a drop
local RunService = game:GetService("RunService")
local allocKb, drops, prev, frames = 0, 0, gcinfo(), 0
local started = os.clock()
while os.clock() - started < SECONDS do
	RunService.Heartbeat:Wait()
	local now = gcinfo()
	if now >= prev then allocKb += now - prev else drops += 1 end
	prev = now
	frames += 1
end
local elapsed = os.clock() - started
local out = {}
table.insert(out, string.format("alloc ~%.0f KB/s (%.1f KB/frame over %d frames, %d GC drops, heap now %.1f MB)", allocKb / elapsed, allocKb / math.max(1, frames), frames, drops, gcinfo() / 1024))
local diag = bridge("Controllers/DiagnosticsController")
local paint = bridge("Rendering/PaintRenderer")
local fx = bridge("Controllers/FXController")
local audio = bridge("Controllers/AudioController")
local map = bridge("Controllers/MapController")
if diag then
	local r = diag:Invoke("Finish")
	local rep = r.Report
	table.insert(out, string.format("%s %.1fs %d frames fps %.1f | frame avg %.1f p50 %.1f p95 %.1f p99 %.1f max %.1f | work avg %.2f p95 %.2f max %.1f",
		rep.Label, rep.Seconds, rep.Frame.Count, rep.Fps, rep.Frame.AvgMs, rep.Frame.P50Ms, rep.Frame.P95Ms, rep.Frame.P99Ms, rep.Frame.MaxMs, rep.Work.AvgMs, rep.Work.P95Ms, rep.Work.MaxMs))
	for i, row in rep.Labels do
		if i <= 22 then
			table.insert(out, string.format("  %-34s %.3f ms/f  calls/f %.2f  avg/call %.3f  max %.2f", row.Label, row.AvgMsPerFrame, row.CallsPerFrame, row.AvgMsPerCall, row.MaxMs))
		end
	end
	table.insert(out, "  memory: " .. flat(rep.Memory))
	table.insert(out, "  extra: " .. flat(rep.Extra))
end
if paint then
	local ok, m = pcall(function() return paint:Invoke("EndMeasure") end)
	table.insert(out, "paint measure: " .. (if ok then flat(m) else tostring(m)))
	local ok2, prof = pcall(function() return paint:Invoke("Profile", false) end)
	table.insert(out, "splat profile: " .. (if ok2 then flat(prof) else tostring(prof)))
	local ok3, st = pcall(function() return paint:Invoke("Stats") end)
	table.insert(out, "paint stats: " .. (if ok3 then flat(st) else tostring(st)))
end
if fx then
	local ok, st = pcall(function() return fx:Invoke("Stats") end)
	table.insert(out, "fx stats: " .. (if ok then flat(st) else tostring(st)))
end
if audio then
	local ok, st = pcall(function() return audio:Invoke("Stats") end)
	table.insert(out, "audio stats: " .. (if ok then flat(st) else tostring(st)))
end
if map then
	local ok, st = pcall(function() return map:Invoke("State") end)
	if ok and type(st) == "table" then
		table.insert(out, "map state: " .. flat(st))
		for k, v in st do if type(v) == "table" and (string.find(tostring(k), "Raster") or string.find(tostring(k), "Stats")) then table.insert(out, "  map." .. tostring(k) .. ": " .. flat(v)) end end
	else
		table.insert(out, "map state: " .. tostring(st))
	end
end
local combatants = RS:FindFirstChild("Combatants")
table.insert(out, string.format("phase=%s mode=%s combatants=%d deployed=%s at %s", tostring(RS:GetAttribute("MatchPhase")), tostring(RS:GetAttribute("ModeId")),
	if combatants then #combatants:GetChildren() else -1, tostring(P:GetAttribute("Deployed")), os.date("!%H:%M:%S")))
return table.concat(out, "\n")

-- Round 4 measurement playtest, Client: a 1,000-coin quest burst in front of the camera, captured for 6 s (cg#10)
local P = game:GetService("Players").LocalPlayer
local root = P.PlayerScripts.Client
local function bridge(path: string): BindableFunction
	local cur: Instance = root
	for _, seg in string.split(path, "/") do cur = cur:FindFirstChild(seg) :: Instance end
	return cur:FindFirstChild("DevBridge") :: BindableFunction
end
local diag, fx = bridge("Controllers/DiagnosticsController"), bridge("Controllers/FXController")
local before = fx:Invoke("Stats")
local workspaceBefore = #workspace:GetDescendants()
diag:Invoke("Begin", "r4-coins")
local heap0 = gcinfo()
fx:Invoke("QuestBurst", { Amount = 1000, Position = "Camera" })
local peakInstances, peakHeap = 0, 0
local t0 = os.clock()
while os.clock() - t0 < 6 do
	peakInstances = math.max(peakInstances, #workspace:GetDescendants() - workspaceBefore)
	peakHeap = math.max(peakHeap, gcinfo())
	task.wait(0.25)
end
local r = diag:Invoke("Finish")
local rep = r.Report
local out = { string.format("%s %.1fs fps %.1f | frame avg %.1f p95 %.1f p99 %.1f max %.1f | work avg %.2f p95 %.2f max %.1f | +instances peak %d | heap KB %d -> peak %d",
	rep.Label, rep.Seconds, rep.Fps, rep.Frame.AvgMs, rep.Frame.P95Ms, rep.Frame.P99Ms, rep.Frame.MaxMs, rep.Work.AvgMs, rep.Work.P95Ms, rep.Work.MaxMs, peakInstances, heap0, peakHeap) }
for i, row in rep.Labels do
	if i <= 8 then table.insert(out, string.format("  %-30s %.3f ms/f max %.2f", row.Label, row.AvgMsPerFrame, row.MaxMs)) end
end
local after = fx:Invoke("Stats")
local function pick(t: any): string
	local parts = {}
	for k, v in t do if type(v) == "number" and (string.find(k, "Coin") or string.find(k, "Instances") or string.find(k, "Burst")) then table.insert(parts, k .. "=" .. v) end end
	table.sort(parts)
	return table.concat(parts, " ")
end
table.insert(out, "fx before: " .. pick(before))
table.insert(out, "fx after:  " .. pick(after))
return table.concat(out, "\n")

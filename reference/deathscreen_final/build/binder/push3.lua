-- push3 (2026-10-21, run inline): the wave-seam fix (FinalMotion.stripOffset + V2 stepWave), checksum-guarded both ways
-- and compile-checked before writing. Served by serve.py 8877 from build/binder.
assert(game.PlaceId == 116196356143708, "wrong place")
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local v2 = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreenV2
local fm = v2:FindFirstChild("FinalMotion")
local STEPS = {
	{ Target = fm, File = "code/FinalMotion.lua", Bytes = 12219, Sum = 3455567082, LiveBytes = 11036, LiveSum = 237412353 },
	{ Target = v2, File = "code/SplattedScreenV2.lua", Bytes = 130462, Sum = 969125808, LiveBytes = 130365, LiveSum = 3945611901 },
}
for _, s in STEPS do
	assert(s.Target ~= nil, s.File .. ": no target")
	local live = s.Target.Source
	assert(#live == s.LiveBytes and sum(live) == s.LiveSum, string.format("%s changed since the last push: %d / %d", s.File, #live, sum(live)))
	local src = Http:GetAsync("http://127.0.0.1:8877/" .. s.File .. "?t=" .. os.clock(), true)
	assert(#src == s.Bytes and sum(src) == s.Sum, string.format("%s served %d / %d", s.File, #src, sum(src)))
	local fn, err = loadstring(src)
	assert(fn ~= nil, s.File .. " does not compile: " .. tostring(err))
	s.Source = src
end
local rec = CHS:TryBeginRecording("DeathScreenFinal binder: wave seams")
local ok, err = pcall(function()
	for _, s in STEPS do
		SES:UpdateSourceAsync(s.Target, function()
			return s.Source
		end)
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
local out = {}
for _, s in STEPS do
	local now = s.Target.Source
	local fn = loadstring(now)
	table.insert(out, string.format("%s %d %d %s%s", s.Target:GetFullName(), #now, sum(now), if #now == s.Bytes and sum(now) == s.Sum then "match" else "MISMATCH", if fn then ", compiles" else ", DOES NOT COMPILE"))
end
return table.concat(out, "\n")

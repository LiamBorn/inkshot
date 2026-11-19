-- Death screen goo, second pass (2026-10-07): the drips go behind the tiles (Border.Drips.ZIndex = -1, the band
-- hides their tops) and every cut picture takes its re-export (cleared pixels keep their colour: no dark seam).
-- Reads uploads.json from localhost:8806. One undo step.
local CHS = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local IDS = HttpService:JSONDecode(HttpService:GetAsync("http://localhost:8806/uploads.json", true))
local border = game.StarterGui.UI.SplattedScreen.Screen.Border
local drips = border:FindFirstChild("Drips")
assert(drips, "no Border.Drips: run make_goo.lua first")
local recording = CHS:TryBeginRecording("Death screen goo: drips behind the tiles, seamless pictures")
drips.ZIndex = -1
local changed = 0
for c = 0, 2 do
	local tile = border["TileR0C" .. c]
	tile.Image = IDS["tiles/BorderTint_r0c" .. c .. ".png"]
	tile.Shine.Image = IDS["tiles/BorderShine_r0c" .. c .. ".png"]
	changed += 2
end
for _, label in drips:GetChildren() do
	if label:IsA("ImageLabel") then
		local base = string.match(label.Name, "^(Drip%d+)")
		local layer = if label:GetAttribute("NoTint") == true then "shine" else "tint"
		label.Image = IDS["drips/" .. base .. "_" .. layer .. ".png"]
		changed += 1
	end
end
if recording then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return string.format("%d pictures re-imaged, Drips.ZIndex %d", changed, drips.ZIndex)

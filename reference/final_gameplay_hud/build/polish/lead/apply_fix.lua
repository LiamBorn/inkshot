--!nocheck
--[[
	lead/apply_fix.lua (2026-10-27, polish build, lead): the device check's P1 + P3 fixes.
	  P1/P2: the XP Feed's newest line 8 px higher (DesignBottom 817.8 -> 809.8, the XPFeed frame y 800.04 -> 792.04), so an
	         ability's x1.3 ready stamp and the line's own x1.6 icon stamp clear each other.
	  P3:    Final.XPFeed turns TouchDY by the Screen's height (like the touch ability row), so 4:3 / 16:10 touch screens
	         keep the gap. The FinalXPFeed spec follows the new bottom.
	Checks the before-checksums, fetches the new sources first (UpdateSourceAsync callbacks must not yield), applies,
	re-checks. The template: the live one if it is already FinalV2, else Drafts.GameplayHUDScreen_FinalV2.
]]
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local BASE = "http://127.0.0.1:8891/lead/"
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local feedScript = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final.XPFeed
local spec = game.ServerStorage.Tests.Hud:FindFirstChild("FinalXPFeed.spec")
assert(spec ~= nil, "no FinalXPFeed.spec")
local JOBS = {
	{ Script = feedScript, File = "XPFeed.lua", Before = { 45383, 3879322386 }, After = { 46080, 2744563112 } },
	{ Script = spec, File = "FinalXPFeed.spec.lua", Before = { 49567, 1457021290 }, After = { 49567, 2165455135 } },
}
local out = {}
for _, job in JOBS do
	local cur = job.Script.Source
	assert(#cur == job.Before[1] and sum(cur) == job.Before[2], job.File .. ": Studio changed since the pull (" .. #cur .. " " .. sum(cur) .. ")")
	local src = Http:GetAsync(BASE .. job.File .. "?t=" .. os.clock(), true)
	assert(#src == job.After[1] and sum(src) == job.After[2], job.File .. ": the served file is not the expected one (" .. #src .. " " .. sum(src) .. ")")
	job.Src = src
end
for _, job in JOBS do
	SES:UpdateSourceAsync(job.Script, function()
		return job.Src
	end)
	local now = job.Script.Source
	table.insert(out, string.format("%s %d %d %s", job.File, #now, sum(now), (#now == job.After[1] and sum(now) == job.After[2]) and "match" or "MISMATCH"))
end
local UI = game:GetService("StarterGui").UI
local gui = if UI.GameplayHUDScreen:GetAttribute("Version") == "FinalV2" then UI.GameplayHUDScreen else UI.Drafts.GameplayHUDScreen_FinalV2
local feed = gui.Screen.XPFeed
feed.Position = UDim2.fromScale(945.65 / 1920, 792.04 / 1080)
feed:SetAttribute("DesignBottom", 809.8)
feed:SetAttribute("FigmaNode", "XP Feed 1244:2 in NewPolishedGameplay 1309:12 (raised 68 px: D32's 60 + 8 so the ability ready stamp clears it, device check P1)")
table.insert(out, string.format("%s.Screen.XPFeed: y %.2f design px, DesignBottom %s", gui:GetFullName(), feed.Position.Y.Scale * 1080, tostring(feed:GetAttribute("DesignBottom"))))
return table.concat(out, "\n")

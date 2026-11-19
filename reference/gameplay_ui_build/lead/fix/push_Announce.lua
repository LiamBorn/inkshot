-- push Announce.lua (lead fix 2026-11-18): checksum-first, single-match hunks, compile check, UpdateSourceAsync
local SES = game:GetService("ScriptEditorService")
local target = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final.Announce
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = target.Source
if #src ~= 120153 or sum(src) ~= 4270145074 then return "before mismatch: " .. #src .. " " .. sum(src) end
local hunks = {
	{ [=[	local callout, countdown = spot(self, "SpotCallout"), spot(self, "SpotCountdown")
	for _, line in rows do
		if not line.Leaving and line.Kind ~= "Flag" and (callout or countdown) then
			if callout and now - line.At < Announce.MinShow then
				push(self, line.Kind, line.Priority, line.Plain, line.Rich, now, true, line.Feat)
			end
			leave(line, now)
]=],
	[=[	local callout, countdown = spot(self, "SpotCallout"), spot(self, "SpotCountdown")
	-- (2026-11-18, the lead, after the live Duel) the Duel's round-end words (GameplayHUDNew.RoundEnd's RoundEndSpot, which
	-- HudCallouts adds to SpotCallout) take the spot at once: a row they cut goes now, without its dry-away (0.64 s under
	-- WON) and without coming back after them
	local roundEnd = spot(self, "RoundEndSpot")
	for _, line in rows do
		if not line.Leaving and line.Kind ~= "Flag" and (callout or countdown) then
			if roundEnd then
				leave(line, now)
				line.ExitAt = now - InkSplat.dryEnd() - 1e-3
			else
				if callout and now - line.At < Announce.MinShow then
					push(self, line.Kind, line.Priority, line.Plain, line.Rich, now, true, line.Feat)
				end
				leave(line, now)
			end
]=] },
}
for i, pair in hunks do
	local a = string.find(src, pair[1], 1, true)
	if a == nil then return "hunk " .. i .. " not found" end
	if string.find(src, pair[1], a + 1, true) ~= nil then return "hunk " .. i .. " twice" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, a + #pair[1])
end
if #src ~= 120593 or sum(src) ~= 227189812 then return "after mismatch: " .. #src .. " " .. sum(src) end
local ok, err = loadstring(src)
if not ok then return "compile: " .. tostring(err) end
SES:UpdateSourceAsync(target, function() return src end)
local now = target.Source
return "Announce.lua pushed: " .. #now .. " / " .. sum(now) .. (if #now == 120593 and sum(now) == 227189812 then " (match)" else " (MISMATCH)")

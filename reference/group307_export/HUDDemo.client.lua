-- HUDDemo — plays a looping mock match so every HUD animation can be seen in a playtest,
-- paced like the INKWAVE reference clip (timer ticking, splats + respawn rings, kill feed,
-- "+Np" pops, special filling to READY, ink draining, charges used/refilled).
-- Disable this script (or set its "Enabled" attribute to false) once real game events drive the HUD.

if script:GetAttribute("Enabled") == false then return end

local gui = script.Parent
local HUD = require(gui:WaitForChild("HUDController"))

local MATCH_LENGTH = script:GetAttribute("MatchLength") or 75
local RESPAWN = script:GetAttribute("RespawnTime") or 6
if script:GetAttribute("UseTeamColors") ~= false then
	HUD.SetTeamColors(Color3.fromRGB(176, 240, 40), Color3.fromRGB(240, 60, 200))
end

local NAMES = {"LiamBorn", "Kelp", "Bubbles", "Coral", "Loop", "NightKillerYT", "Suki", "Reef", "Squidy", "Marlin"}

task.wait(1)
HUD.Intro()
task.wait(1.2)

-- shooting: ink drains, crosshair bumps on hits, turf "+Np" pops; refill when low
task.spawn(function()
	local ink = 0.6
	while true do
		for _ = 1, math.random(8, 14) do
			ink -= 0.035
			if ink <= 0 then ink = 0 end
			HUD.SetInk(ink)
			if ink > 0 then
				if math.random() < 0.55 then HUD.Hit(math.random() < 0.15 and 70 or 30) end
				if math.random() < 0.35 then HUD.AddPoints(math.random() < 0.1 and math.random(25, 40) or math.random(1, 6)) end
			end
			task.wait(0.14)
		end
		task.wait(0.6)
		if ink < 0.35 then
			task.wait(0.6)
			ink = 1
			HUD.SetInk(ink)
			task.wait(0.5)
		end
	end
end)

-- special gauge fills -> READY burst -> used a few seconds later -> drains
task.spawn(function()
	local s = 0.26
	HUD.SetSpecial(s)
	while true do
		task.wait(0.5)
		if not HUD.IsSpecialReady() then
			s = math.min(1, s + 0.04 + math.random() * 0.03)
			HUD.SetSpecial(s)
			if s >= 1 then
				task.wait(4)
				HUD.UseSpecial(5)
				task.wait(5.2)
				s = 0
			end
		end
	end
end)

-- splats: a random live player is splatted, kill feed entry, score + reticle feedback
task.spawn(function()
	local scoreA, scoreB = 15, 15
	while true do
		task.wait(2.5 + math.random() * 3)
		local alive = {}
		for i = 1, 10 do if not HUD.IsSplatted(i) then table.insert(alive, i) end end
		if #alive > 0 then
			local victim = alive[math.random(#alive)]
			local killer = victim <= 5 and math.random(6, 10) or math.random(1, 5)
			HUD.Splat(victim, RESPAWN)
			HUD.Feed(NAMES[killer], NAMES[victim])
			if killer <= 5 then
				scoreA += 1
				HUD.SetScore("A", scoreA)
				HUD.Kill()
				HUD.AddPoints(10)
			else
				scoreB += 1
				HUD.SetScore("B", scoreB)
			end
		end
	end
end)

-- roster specials: badges light up (flash + glow) when a player's special is ready, clear when used
task.spawn(function()
	while true do
		task.wait(2 + math.random() * 3)
		local i = math.random(1, 10)
		if HUD.IsReady(i) then
			HUD.SetReady(i, false)
		elseif not HUD.IsSplatted(i) then
			HUD.SetReady(i, true)
		end
	end
end)

-- charges + keycap presses
task.spawn(function()
	while true do
		task.wait(7)
		local i = math.random(1, 3)
		HUD.UseCharge(i)
		task.wait(3)
		HUD.RefillCharge(i)
		task.wait(2)
		HUD.PressKey(HUD.Get("Emotes/Emote" .. math.random(1, 4) .. "/Key"))
		task.wait(1.5)
		HUD.PressKey(HUD.Get("Keybinds/Key" .. math.random(1, 3)))
	end
end)

-- match timer: normal -> last minute (purple) -> final 10s (red, bump every second) -> loop
while true do
	for t = MATCH_LENGTH, 0, -1 do
		HUD.SetTimer(t)
		task.wait(1)
	end
	task.wait(2)
end

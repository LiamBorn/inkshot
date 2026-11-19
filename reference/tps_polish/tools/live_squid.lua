--!nocheck
--[[
	Third-person polish: the squid over mixed ink, measured in a match (2026-11-12, 13:08 to 13:27Z). DEV ONLY;
	snippets for the Studio MCP's execute_luau during Play: the steps that worked, in order (the run itself took a
	few more tries; in it the bots fired twice, 7 s and then 5 s). Each "-- == N (Client | Server) ==" block is one
	call. Results: captures/live3/ (sample_A..D.txt, three pictures); replay: tools/replay_squid_sample.py; the
	record: CHANGES.md "On-screen check 5".

	Before Play: the screen unlocked (ioreg ... CGSSessionScreenIsLocked = 0), a caffeinate -d running, the playtest
	lock (reference/admin_dashboard/build/.playtest_lock) and, while the audit build runs, its
	reference/audit_cleanup/.studio_lock. Studio must be the FRONT window: behind another window it drew 0.4 to 0.7
	frames a second. A call that waits more than about two seconds answers "Target is not reachable" and still runs:
	long steps go in task.spawn and write to a player attribute that a later short call reads.

	What worked: `freezebots on` in the lobby; in the match `god me on`, `bring bots` (all bots behind the player),
	`freezebots off` for 5 to 7 s (their shots make the mixed ink), `freezebots on`, `to b:<combatant id>` (next to a
	bot), `pausetimer on` typed again once the HUD is up. What did not: `fillink 1` (painted nothing).
	The squid's sample reads the animator itself: workspace.CharacterVisuals.DevCommand:Invoke("Describe", id) gives
	State (the predicted state it was fed), Mound, Ghost. A swimming squid in enemy ink only crawls, so the lane has
	to be the player's own ink: 13 pistol taps with the aim rising from 57 degrees down make a dotted lane ahead.
]]

-- == 1 (Client) lobby: freeze the bots, join ==
local player = game:GetService("Players").LocalPlayer
local Controllers = player.PlayerScripts.Client.Controllers
pcall(function() Controllers.LobbyController.DevBridge:Invoke("Press", { Screen = "MonetizationPackScreen", Path = "Screen.Bundle.CloseBtn" }) end)
local bridge = Controllers.AdminController.DevBridge
local function admin(text)
	local ok = pcall(function() bridge:Invoke("Open") bridge:Invoke("Type", text) bridge:Invoke("Run") bridge:Invoke("Close") end)
	task.wait(0.35)
	return ok
end
admin("freezebots on")
local ok = pcall(function() return Controllers.MatchmakingController.DevBridge:Invoke("Join", "Duels1v1") end)
return "Join " .. tostring(ok) .. " | BotsFrozen " .. tostring(game.ReplicatedStorage:GetAttribute("BotsFrozen"))

-- == 2 (Server) skip the wait for a real player ==
return tostring(game.ServerScriptService.Server.Services.MatchmakingService.DevBridge:Invoke("Skip", { Seconds = 12 }))

-- == 3 (Client) in the match (MatchPhase "Playing", Deployed, a character): protect, pause, bots lay the ink ==
local player = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local bridge = player.PlayerScripts.Client.Controllers.AdminController.DevBridge
local function admin(text)
	local ok = pcall(function() bridge:Invoke("Open") bridge:Invoke("Type", text) bridge:Invoke("Run") bridge:Invoke("Close") end)
	task.wait(0.4)
	return ok
end
player:SetAttribute("TpsPrep", "starting")
task.spawn(function()
	admin("god me on")
	admin("infink me on")
	admin("pausetimer on")
	admin("bring bots")
	admin("freezebots off")
	task.wait(7)
	admin("freezebots on")
	admin("pausetimer on") -- the first one did not hold
	player:SetAttribute("TpsPrep", "done, frozen " .. tostring(RS:GetAttribute("BotsFrozen")) .. ", paused " .. tostring(RS:GetAttribute("MatchClockPaused")))
end)
return "prep started"

-- == 4 (Client) paint a dotted lane with the pistol, swim strokes along it, sample every frame ==
-- result: player attributes TpsSampleD (summary), TpsSampleDSeq (one token a frame: S | D | E, M = mound, G = ghost,
-- then the server record's state), TpsSampleDDt (frame times in ms). Read them 16 s later.
local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Controllers = player.PlayerScripts.Client.Controllers
local move, weapons, cam = Controllers.MovementController.DevBridge, Controllers.WeaponController.DevBridge, Controllers.CameraController.DevBridge
local camera = workspace.CurrentCamera
local id = player:GetAttribute("CombatantId")
local record = RS.Combatants:FindFirstChild(tostring(id))
local visuals = workspace:FindFirstChild("CharacterVisuals")
local cmd = visuals:FindFirstChild("DevCommand")
local function flatUnit(v) local f = Vector3.new(v.X, 0, v.Z) return if f.Magnitude > 1e-3 then f.Unit else Vector3.zAxis end
local key, seconds = "TpsSampleD", 9
player:SetAttribute(key, "painting")
task.spawn(function()
	local ok, err = pcall(function()
		move:Invoke("Override", { Move = false, Squid = "clear" })
		task.wait(0.3)
		weapons:Invoke("Slot", 2)
		task.wait(0.7)
		local function pitchNow() return math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1)) end
		cam:Invoke("CameraController", "AddLook", 0, -1.0 - pitchNow())
		task.wait(0.35)
		local shots = 0
		for step = 1, 13 do
			weapons:Invoke("Trigger", true)
			task.wait(0.09)
			weapons:Invoke("Trigger", false)
			shots += 1
			task.wait(0.22)
			cam:Invoke("CameraController", "AddLook", 0, 0.065)
			task.wait(0.08)
		end
		task.wait(0.4)
		local w = weapons:Invoke("State")
		local root = player.Character.PrimaryPart
		local puppet = visuals:FindFirstChild("Puppet_" .. tostring(id))
		local fwd = flatUnit(camera.CFrame.LookVector)
		local start = root.Position
		player:SetAttribute(key, "sampling")
		local frames, last = 0, os.clock()
		local toks, dts = {}, {}
		local stFlips, shortRuns, runT = 0, 0, 0
		local aM, aG, iM, iG = 0, 0, 0, 0
		local lastSt, lastAM, lastAG, lastIM, lastIG
		local recFlips, lastRec = 0, nil
		local counts = {}
		local lastY, maxStep, far = nil, 0, 0
		local squidPart
		local s0 = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			local dt = now - last
			last = now
			local d = cmd:Invoke("Describe", id)
			local st = tostring(d and d.State)
			local am, ag = d ~= nil and d.Mound == true, d ~= nil and d.Ghost == true
			local mound = puppet:FindFirstChild("SwimMound")
			local ghost = puppet:FindFirstChild("SwimGhost") -- made on the first swim: look it up here, every frame
			local im = mound ~= nil and mound.LocalTransparencyModifier < 0.5
			local ig = ghost ~= nil and ghost.Enabled
			local rec = record:GetAttribute("State")
			frames += 1
			counts[st] = (counts[st] or 0) + 1
			if lastSt ~= nil and st ~= lastSt then
				stFlips += 1
				if runT <= 0.1 then shortRuns += 1 end
				runT = 0
			end
			runT += dt
			if lastAM ~= nil and am ~= lastAM then aM += 1 end
			if lastAG ~= nil and ag ~= lastAG then aG += 1 end
			if lastIM ~= nil and im ~= lastIM then iM += 1 end
			if lastIG ~= nil and ig ~= lastIG then iG += 1 end
			if lastRec ~= nil and rec ~= lastRec then recFlips += 1 end
			if squidPart == nil then
				local sq = puppet:FindFirstChild("Squid")
				squidPart = sq and (sq:FindFirstChild("Mantle", true) or sq:FindFirstChildWhichIsA("BasePart", true))
			end
			if squidPart then
				local y = squidPart.Position.Y - root.Position.Y
				if lastY ~= nil then maxStep = math.max(maxStep, math.abs(y - lastY)) end
				lastY = y
			end
			far = math.max(far, ((root.Position - start) * Vector3.new(1, 0, 1)).Magnitude)
			local code = if st == "SquidSwimming" then "S" elseif st == "SquidDry" then "D" elseif st == "SquidEnemyInk" then "E" else string.sub(st, 1, 4)
			toks[#toks + 1] = code .. (am and "M" or "-") .. (ag and "G" or "-") .. tostring(rec)
			dts[#dts + 1] = tostring(math.floor(dt * 1000 + 0.5))
			lastSt, lastAM, lastAG, lastIM, lastIG, lastRec = st, am, ag, im, ig, rec
			if now - s0 > seconds then
				conn:Disconnect()
				local c = {}
				for k, v in counts do c[#c + 1] = k .. "x" .. v end
				table.sort(c)
				player:SetAttribute(key .. "Seq", table.concat(toks, " "))
				player:SetAttribute(key .. "Dt", table.concat(dts, " "))
				player:SetAttribute(key, string.format("%d frames in %.1f s (%.0f fps), up to %.0f studs from the start, gun %s, %d taps | frames per state: %s | animator state changes %d (%d after a run of 0.1 s or less), server record changes %d | mound on/off: animator %d, part %d | ghost on/off: animator %d, highlight %d | largest height step %.2f", frames, now - s0, frames / (now - s0), far, tostring(type(w) == "table" and w.WeaponId), shots, table.concat(c, " "), stFlips, shortRuns, recFlips, aM, iM, aG, iG, maxStep))
			end
		end)
		local dir = 1
		local t1 = os.clock()
		local first = true
		while os.clock() - t1 < seconds + 0.6 do
			move:Invoke("Override", { Move = fwd * dir, Squid = true })
			task.wait(if first then 0.7 else 0.55)
			first = false
			dir = -dir
		end
		move:Invoke("Override", { Move = false, Squid = "clear" })
	end)
	if not ok then player:SetAttribute(key, "ERR " .. tostring(err)) end
end)
return "sample D started"

-- == 5 (Client) read the sample ==
local player = game:GetService("Players").LocalPlayer
return tostring(player:GetAttribute("TpsSampleD")) .. "\nSEQ " .. tostring(player:GetAttribute("TpsSampleDSeq")) .. "\nDT " .. tostring(player:GetAttribute("TpsSampleDDt"))

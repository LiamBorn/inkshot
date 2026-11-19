--!nocheck
--[[
	Third-person polish: the live pass in a real match (2026-11-12). DEV ONLY; snippets for the Studio MCP's
	execute_luau during Play, in the order they are sent. Each "-- == N (Client | Server) ==" block is one call.
	Play needs Studio as the FRONT window (ask the user first) and the shared playtest lock
	(reference/admin_dashboard/build/.playtest_lock). Captures go one per message (two at once: one times out).

	The driver (block 5) runs on the client and reads the player's attribute TpsLive:
	  idle | run | strafe | back | diag | swim | stop      (there and back every 1.3 s, never more than 18 studs from
	  where it started), TpsFire = true holds the trigger. It samples the local puppet every frame while swimming:
	  the combatant's State (5 = swimming, 4 = squid on bare ground) and whether the swim mound is drawn.
]]

-- == 1 (Client) wait for the loading screen ==
local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local frames = 0
local c = RunService.RenderStepped:Connect(function() frames += 1 end)
local t = os.clock()
while player:GetAttribute("LoadingDoneAt") == nil and os.clock() - t < 12 do task.wait(0.25) end
c:Disconnect()
return string.format("%.0f fps over %.1f s, LoadingDoneAt %s, viewport %s", frames / math.max(os.clock() - t, 0.01), os.clock() - t, tostring(player:GetAttribute("LoadingDoneAt")), tostring(workspace.CurrentCamera.ViewportSize))

-- == 2 (Client) close the join pop-ups, join a bot duel ==   (then a click at 1170, 93 if UpdateListScreen is up)
local player = game:GetService("Players").LocalPlayer
local Controllers = player.PlayerScripts.Client.Controllers
pcall(function() Controllers.LobbyController.DevBridge:Invoke("Press", { Screen = "MonetizationPackScreen", Path = "Screen.Bundle.CloseBtn" }) end)
local gui = player.PlayerGui:FindFirstChild("UpdateListScreen")
local ok, result = pcall(function() return Controllers.MatchmakingController.DevBridge:Invoke("Join", "Duels1v1") end)
return "UpdateListScreen " .. tostring(gui and gui.Enabled) .. " | Join " .. tostring(ok) .. " " .. tostring(result)

-- == 3 (Server) skip the wait for a real player ==
return tostring(game.ServerScriptService.Server.Services.MatchmakingService.DevBridge:Invoke("Skip", { Seconds = 12 }))

-- == 4 (Client) deployed -> god, pausetimer (the bot stays alive and moving), 3RD PERSON, face the open side ==
local player = game:GetService("Players").LocalPlayer
local Controllers = player.PlayerScripts.Client.Controllers
local t = os.clock()
while player:GetAttribute("Deployed") ~= true and os.clock() - t < 14 do task.wait(0.25) end
local out = { string.format("deployed %s after %.1f s", tostring(player:GetAttribute("Deployed")), os.clock() - t) }
if player:GetAttribute("Deployed") == true then
	local bridge = Controllers.AdminController.DevBridge
	for _, text in { "god", "pausetimer" } do
		local ok = pcall(function() bridge:Invoke("Open") bridge:Invoke("Type", text) bridge:Invoke("Run") bridge:Invoke("Close") end)
		table.insert(out, text .. " " .. tostring(ok))
		task.wait(0.2)
	end
	local cam = Controllers.CameraController.DevBridge
	cam:Invoke("SettingsController", "Set", "MatchView", "Third")
	task.wait(1.2)
	local character = player.Character
	local root = character and (character.PrimaryPart or character:FindFirstChildWhichIsA("BasePart"))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, workspace:FindFirstChild("CharacterVisuals") }
	local best, bestYaw = 0, 0
	for step = 0, 23 do
		local a = step / 24 * 2 * math.pi
		local hit = workspace:Raycast(root.Position, Vector3.new(-math.sin(a), 0, -math.cos(a)) * 200, params)
		local d = if hit then hit.Distance else 200
		if d > best then best, bestYaw = d, a end
	end
	local look = workspace.CurrentCamera.CFrame.LookVector
	local delta = (bestYaw - math.atan2(-look.X, -look.Z) + math.pi) % (2 * math.pi) - math.pi
	cam:Invoke("CameraController", "AddLook", delta, 0)
	task.wait(0.5)
	local s = cam:Invoke("CameraController", "GetDebugState")
	table.insert(out, string.format("open %.0f studs | view %s boom %.1f shoulder %.1f lower %.1f mode %s", best, tostring(cam:Invoke("SettingsController", "GetValue", "MatchView")), s.Boom, s.Shoulder, s.Lower, tostring(s.Mode)))
end
return table.concat(out, ", ")

-- == 5 (Client) start the driver ==
local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Controllers = player.PlayerScripts.Client.Controllers
local move, weapons = Controllers.MovementController.DevBridge, Controllers.WeaponController.DevBridge
local camera = workspace.CurrentCamera
local function flat(v) local f = Vector3.new(v.X, 0, v.Z) return if f.Magnitude > 1e-3 then f.Unit else Vector3.zAxis end
local function rootPart() local ch = player.Character return ch and (ch.PrimaryPart or ch:FindFirstChildWhichIsA("BasePart")) end
local gen = (player:GetAttribute("TpsGen") or 0) + 1
player:SetAttribute("TpsGen", gen)
player:SetAttribute("TpsLive", "idle")
player:SetAttribute("TpsFire", false)
local home = rootPart().Position
task.spawn(function()
	local t0, lastMode, firing = os.clock(), "idle", false
	local runs, runState, runFrames, moundFlips, lastMound, swimFrames = {}, nil, 0, 0, nil, 0
	local mound
	local conn = RunService.RenderStepped:Connect(function()
		if player:GetAttribute("TpsLive") ~= "swim" then return end
		local record = RS.Combatants:FindFirstChild(tostring(player:GetAttribute("CombatantId")))
		local state = record and record:GetAttribute("State")
		swimFrames += 1
		if state ~= runState then
			if runState ~= nil then table.insert(runs, tostring(runState) .. "x" .. runFrames) end
			runState, runFrames = state, 0
		end
		runFrames += 1
		if mound == nil then
			local r, best = rootPart(), math.huge
			local visuals = workspace:FindFirstChild("CharacterVisuals")
			if r and visuals then
				for _, d in visuals:GetDescendants() do
					if d.Name == "Mound" and d:IsA("BasePart") and (d.Position - r.Position).Magnitude < best then
						best, mound = (d.Position - r.Position).Magnitude, d
					end
				end
			end
		end
		if mound then
			local shown = mound.LocalTransparencyModifier < 0.5
			if lastMound ~= nil and shown ~= lastMound then moundFlips += 1 end
			lastMound = shown
		end
		if #runs > 60 then table.remove(runs, 1) end
		player:SetAttribute("TpsSwim", string.format("frames %d, mound flips %d, state runs: %s %sx%d", swimFrames, moundFlips, table.concat(runs, " "), tostring(runState), runFrames))
	end)
	while player:GetAttribute("TpsGen") == gen and player:GetAttribute("TpsLive") ~= "stop" do
		local mode = player:GetAttribute("TpsLive")
		local r = rootPart()
		if r then
			local fwd, right = flat(camera.CFrame.LookVector), flat(camera.CFrame.RightVector)
			local swing = if math.floor((os.clock() - t0) / 1.3) % 2 == 0 then 1 else -1
			local dir = if mode == "run" or mode == "swim" then fwd * swing
				elseif mode == "strafe" then right * swing
				elseif mode == "back" then fwd * -swing
				elseif mode == "diag" then (right - fwd).Unit * swing
				else nil
			local away = (r.Position - home) * Vector3.new(1, 0, 1)
			if dir and away.Magnitude > 18 and away.Unit:Dot(dir) > 0 then dir = -away.Unit end
			local override = { Move = dir or false }
			if mode == "swim" then override.Squid = true elseif lastMode == "swim" then override.Squid = "clear" end
			move:Invoke("Override", override)
			lastMode = mode
		end
		local want = player:GetAttribute("TpsFire") == true
		if want ~= firing then
			firing = want
			weapons:Invoke("Trigger", want)
		end
		task.wait(0.05)
	end
	conn:Disconnect()
	pcall(function() weapons:Invoke("Trigger", false) end)
	pcall(function() move:Invoke("Clear") end)
	player:SetAttribute("TpsLive", "stopped")
end)
return "driver " .. gen .. " started at " .. tostring(home)

-- == 6 (Client) set a mode (and the trigger, the gun slot), report ==   one of these, then ONE screen_capture
local player = game:GetService("Players").LocalPlayer
local Controllers = player.PlayerScripts.Client.Controllers
local MODE, FIRE, SLOT, PITCH = "strafe", true, nil, nil
if SLOT then Controllers.WeaponController.DevBridge:Invoke("Slot", SLOT) task.wait(0.4) end
if PITCH then Controllers.CameraController.DevBridge:Invoke("CameraController", "AddLook", 0, PITCH) end
player:SetAttribute("TpsFire", FIRE)
player:SetAttribute("TpsLive", MODE)
task.wait(0.9)
local w = Controllers.WeaponController.DevBridge:Invoke("State")
local s = Controllers.CameraController.DevBridge:Invoke("CameraController", "GetDebugState")
local record = game.ReplicatedStorage.Combatants:FindFirstChild(tostring(player:GetAttribute("CombatantId")))
return string.format("%s fire %s | gun %s | boom %.1f lower %.1f recoilYaw %s | state %s alive %s | swim: %s", MODE, tostring(FIRE), tostring(type(w) == "table" and w.WeaponId), s.Boom, s.Lower, tostring(s.RecoilYaw), tostring(record and record:GetAttribute("State")), tostring(record and record:GetAttribute("Alive")), tostring(player:GetAttribute("TpsSwim")))

-- == 7 (Client) stop the driver ==
local player = game:GetService("Players").LocalPlayer
player:SetAttribute("TpsFire", false)
player:SetAttribute("TpsLive", "stop")
task.wait(0.4)
return tostring(player:GetAttribute("TpsLive")) .. " | swim: " .. tostring(player:GetAttribute("TpsSwim"))

-- == 8 (Client) the third-person weapon inspect, held on a look (asked for by the weapon-inspect session) ==
-- standing still, 3RD PERSON, a rifle in hand; HOLD = 1.45 (the left look) or 3.4 (the right look); then ONE capture
local player = game:GetService("Players").LocalPlayer
local Controllers = player.PlayerScripts.Client.Controllers
local HOLD = 1.45
player:SetAttribute("TpsFire", false)
player:SetAttribute("TpsLive", "idle")
task.wait(0.6)
local weapons = Controllers.WeaponController.DevBridge
local ok, err = pcall(function() return weapons:Invoke("Inspect", { HoldAt = HOLD }) end)
task.wait(1.2)
local okS, state = pcall(function() return weapons:Invoke("Inspect", "State") end)
local s = Controllers.CameraController.DevBridge:Invoke("CameraController", "GetDebugState")
local third = {}
if okS and type(state) == "table" then
	for k, v in state do
		if type(v) == "table" then
			local row = {}
			for k2, v2 in v do if type(v2) ~= "table" then table.insert(row, tostring(k2) .. "=" .. tostring(v2)) end end
			table.sort(row)
			table.insert(third, tostring(k) .. "{" .. table.concat(row, " ") .. "}")
		else
			table.insert(third, tostring(k) .. "=" .. tostring(v))
		end
	end
	table.sort(third)
end
local w = weapons:Invoke("State")
return string.format("inspect %s %s | gun %s | camera boom %s closeUp %s lower %s shoulder %s | %s", tostring(ok), tostring(err), tostring(type(w) == "table" and w.WeaponId), tostring(s.Boom), tostring(s.CloseUp), tostring(s.Lower), tostring(s.Shoulder), table.concat(third, " "))

-- == 9 (Client) end the inspect ==
local Controllers = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers
return tostring(pcall(function() return Controllers.WeaponController.DevBridge:Invoke("Inspect", "Cancel") end))

-- == 10 (Client) leave the saved view as the first-person session found it, stop the driver ==
local player = game:GetService("Players").LocalPlayer
local Controllers = player.PlayerScripts.Client.Controllers
player:SetAttribute("TpsFire", false)
player:SetAttribute("TpsLive", "stop")
local cam = Controllers.CameraController.DevBridge
cam:Invoke("SettingsController", "Set", "MatchView", "Third")
task.wait(0.5)
return "MatchView " .. tostring(cam:Invoke("SettingsController", "GetValue", "MatchView")) .. " | driver " .. tostring(player:GetAttribute("TpsLive")) .. " | swim: " .. tostring(player:GetAttribute("TpsSwim"))

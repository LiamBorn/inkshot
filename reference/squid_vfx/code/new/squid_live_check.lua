--!strict
-- Live check of the squid-mode ink (run with execute_luau on the CLIENT, deployed and standing on the ground).
-- Drives squid form through MovementController's DevBridge Override (no real input needed), and after each form
-- change reports the ink-mesh globs near the feet (count, height range, spread) and which FXController recipes the
-- trace saw. With TOGGLE_LOOP > 0 it then keeps toggling for that many seconds on a background thread, so a
-- screen_capture (5-8 s late) catches a splash. Bots' effects show up in the renderer totals, so count globs near
-- the feet instead.
-- Expect on High in own ink: kid -> squid = FormSplash, 22 globs, no DiveSplash (movement suppresses Dived right after a
-- form change); squid -> kid = FormSplash x0.6, 13-14 globs, the Emerged splash skipped (LOCAL_SPLASH_GAP).
-- Admin flight (MovementController State FlyOn) blocks squid form: check it first.
local TOGGLE_LOOP = 0 -- seconds of squid on / off toggling after the check (0 = none)

local Controllers = game.Players.LocalPlayer.PlayerScripts.Client.Controllers
local movement = Controllers.MovementController.DevBridge :: BindableFunction
local fx = Controllers.FXController.DevBridge :: BindableFunction

local function globsNear(center: Vector3): string
	local count, lowest, highest, widest = 0, math.huge, -math.huge, 0
	for _, d in workspace:GetDescendants() do
		if d.Name == "InkBit" and d:IsA("BasePart") then
			local offset = d.Position - center
			if offset.Magnitude < 9 then
				count += 1
				lowest = math.min(lowest, offset.Y)
				highest = math.max(highest, offset.Y)
				widest = math.max(widest, Vector3.new(offset.X, 0, offset.Z).Magnitude)
			end
		end
	end
	if count == 0 then
		return "0 globs near"
	end
	return ("%d globs near (%.1f..%.1f studs up, %.1f out)"):format(count, lowest, highest, widest)
end

local function recent(window: number): string
	local counts: { [string]: number } = {}
	for _, entry in fx:Invoke("Trace", window) do
		local name = entry.Effect
		if name == "FormSplash" or name == "DiveSplash" or name == "SwimWake" or name == "WallWake" then
			counts[name] = (counts[name] or 0) + 1
		end
	end
	local parts = {}
	for name, n in counts do
		table.insert(parts, name .. " " .. n)
	end
	table.sort(parts)
	return if #parts > 0 then table.concat(parts, ", ") else "no squid recipes"
end

local state = movement:Invoke("State")
local log = { ("start: %s, ground %s, fly %s"):format(tostring(state.Predicted), tostring(state.Relation), tostring(state.FlyOn)) }
movement:Invoke("Override", { Squid = false })
task.wait(1)
local feet = movement:Invoke("State").Position
movement:Invoke("Override", { Squid = true })
task.wait(0.12)
table.insert(log, ("to squid +0.12 s: %s, %s; trace (0.4 s): %s"):format(tostring(movement:Invoke("State").Predicted), globsNear(feet), recent(0.4)))
task.wait(1.2)
feet = movement:Invoke("State").Position
movement:Invoke("Override", { Squid = false })
task.wait(0.12)
table.insert(log, ("to kid +0.12 s: %s, %s; trace (0.4 s): %s"):format(tostring(movement:Invoke("State").Predicted), globsNear(feet), recent(0.4)))
if TOGGLE_LOOP > 0 then
	task.spawn(function()
		local started = os.clock()
		local on = false
		while os.clock() - started < TOGGLE_LOOP do
			on = not on
			movement:Invoke("Override", { Squid = on })
			task.wait(if on then 0.35 else 0.5)
		end
		movement:Invoke("Override", { Squid = false })
	end)
	table.insert(log, ("toggling for %d s: capture now"):format(TOGGLE_LOOP))
end
return table.concat(log, "\n")

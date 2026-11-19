-- fps_polish: the owed on-screen check (2026-11-12, morning): the landing dip and the sway behind a turn, first person.
-- Client datamodel, in a duel (after A_join and B_skip_SERVER). LABEL names the pass; SETUP = true on the first pass
-- (waits for the round, pausetimer, god, MatchView First). The work runs in a spawned thread and prints lines tagged
-- [FPP-H <label>]; the summary lines are also left on the player attribute FppH_<label>; "done" ends it.
-- Every frame is recorded (the render step's dt and the root's velocity as the feel reads them, the camera and the
-- rig's place in camera space once the frame is set) and replayed through the real ViewFeel module: the errors printed
-- are the live rig against the module for the same inputs, so the check holds at any frame rate.
-- The rig stands at Camera * CFrame.new(P + G + O) * T * CFrame.new(-G) (FpsViewModel.Step): its turn in camera space
-- IS the feel's Turn, and the point G of its pivot frame sits at P + G + Offset.
local LABEL, SETUP = "bg", true -- 2026-11-12: run as "bg" (pose written four times), "bg2" and "front" (this file)

local lp = game.Players.LocalPlayer
local C = lp.PlayerScripts.Client.Controllers
local cam = workspace.CurrentCamera
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local function bridge(name) local m = C:FindFirstChild(name) return m and m:FindFirstChild("DevBridge") end
local cb, mb, wb, ab = bridge("CameraController"), bridge("MovementController"), bridge("WeaponController"), bridge("AdminController")
local function dbg() return cb:Invoke("CameraController", "GetDebugState") end
local function admin(text) ab:Invoke("Open") task.wait(0.15) ab:Invoke("Type", text) task.wait(0.15) ab:Invoke("Run") task.wait(0.45) pcall(function() ab:Invoke("Close") end) end
local TAG = "[FPP-H " .. LABEL .. "] "
local ATTR = "FppH_" .. LABEL
local summary = {}
local function say(s) table.insert(summary, s) print(TAG .. s) lp:SetAttribute(ATTR, table.concat(summary, " || ")) end
local function dump(name, parts)
	local line, n = "", 0
	for _, p in parts do
		if #line + #p > 800 then n += 1 print(string.format("%s%s rows %02d: %s", TAG, name, n, line)) line = "" end
		line ..= p
	end
	if #line > 0 then n += 1 print(string.format("%s%s rows %02d: %s", TAG, name, n, line)) end
end
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function rigNow()
	local best, bestD = nil, math.huge
	for _, ch in cam:GetChildren() do
		if string.sub(ch.Name, 1, 13) == "FpsViewModel_" then
			local d = (ch:GetPivot().Position - cam.CFrame.Position).Magnitude
			if d < bestD then best, bestD = ch, d end
		end
	end
	return best
end
lp:SetAttribute("FppHGen", (lp:GetAttribute("FppHGen") or 0) + 1)
lp:SetAttribute(ATTR, "started")

task.spawn(function()
	local conR, conH
	local FEELCFG = RS.Shared.Config.ViewFeelConfig
	local ok, err = pcall(function()
		if SETUP then
			local t0 = os.clock()
			while (RS:GetAttribute("MatchPhase") ~= "Playing" or lp:GetAttribute("Deployed") ~= true) and os.clock() - t0 < 30 do task.wait(0.3) end
			admin("pausetimer on")
			admin("god me on")
			cb:Invoke("SettingsController", "Set", "MatchView", "First")
			local t1 = os.clock()
			repeat task.wait(0.2) until (dbg().FirstPerson or 0) > 0.95 or os.clock() - t1 > 6
			task.wait(0.8)
		end
		mb:Invoke("Clear")
		local char = lp.Character
		local root = char.PrimaryPart
		local rig = rigNow()
		if rig == nil then error("no first-person rig in the camera (first person " .. tostring(dbg().FirstPerson) .. ")") end
		local rigName = string.sub(rig.Name, 14)
		local weaponId = wb:Invoke("State").WeaponId
		local VIEW = require(RS.Shared.Config.CameraConfig).FirstPerson.ViewModel
		local FEEL = require(FEELCFG)
		local grip = (weaponId ~= nil and VIEW.GripByWeapon[weaponId]) or VIEW.Grip[rigName] or CFrame.identity
		local template = RS:FindFirstChild(VIEW.Folder):FindFirstChild(rigName)
		local bodyRest = template.Root.CFrame:ToObjectSpace(template.Blaster.Body.CFrame)
		local G = (bodyRest * grip).Position
		-- the hip's own place moves with the field of view (FpsViewModel.hipPosition, FovMatch): taken out of every row
		local function fovScale(f)
			if not VIEW.FovMatch or not (f > 1) then return 1 end
			local ref = math.tan(math.rad(VIEW.ReferenceFov) / 2)
			local now = math.tan(math.rad(math.clamp(f, 1, 179)) / 2)
			return math.clamp(ref / now, VIEW.FovScaleMin, VIEW.FovScaleMax)
		end
		local function hip(f) return (VIEW.Offset + bodyRest.Position) * fovScale(f) - bodyRest.Position end
		local VF = require(C.CharacterVisualController.ViewFeel)
		local TOP = 26.4
		pcall(function() TOP = require(RS.Shared.Config.PlayerConfig).Movement.Run.TopSpeed end)

		-- the recorder
		local recording, rows = false, {}
		local look = nil
		-- ONE row per render step: with Studio in the background the render step runs at about 15 a second while
		-- Heartbeat keeps 60 (the first run of this block wrote every pose four times and replayed four times the time)
		local rsDt, rsVel, frames, lastRow = 0, Vector3.zero, 0, 0
		conR = RunService.RenderStepped:Connect(function(dt)
			rsDt += dt
			rsVel = root.AssemblyLinearVelocity
			frames += 1
			local l = look
			if l ~= nil then
				local now = os.clock()
				if now >= l.from and now < l.to then
					cb:Invoke("CameraController", "AddLook", l.rate.X * dt, l.rate.Y * dt)
				end
			end
		end)
		conH = RunService.Heartbeat:Connect(function()
			if frames == lastRow then return end -- no render step since the last row
			lastRow = frames
			local dt = rsDt
			rsDt = 0
			if not recording then return end
			local camCF = cam.CFrame
			local rel = camCF:ToObjectSpace(rig:GetPivot())
			local rx, ry, rz = rel:ToOrientation()
			local m = mb:Invoke("State")
			local fov = cam.FieldOfView
			table.insert(rows, { t = os.clock(), dt = dt, v = rsVel, g = m.Grounded ~= false, cf = camCF, fov = fov, pg = rel:PointToWorldSpace(G) - hip(fov), rx = rx, ry = ry, rz = rz })
		end)
		local function segment(pre, action, total)
			rows = {}
			recording = true
			task.wait(pre)
			local mark = os.clock()
			action(mark)
			task.wait(total)
			recording = false
			look = nil
			local got = rows
			rows = {}
			return got, mark
		end
		local function replay(got, shift)
			VF.refresh()
			local st = VF.new()
			local input = { Dt = 0, Camera = CFrame.identity, Velocity = Vector3.zero, Grounded = true, Zoom = 0, Aiming = 0, TriggerDown = false, Reloading = false, Calm = false, Stride = 0, StrideK = 0, TopSpeed = TOP, Grip = Vector3.zero, FovScale = 1, Motion = 1, Solver = false, Pose = nil }
			local out = table.create(#got)
			for i, r in got do
				input.Dt, input.Camera, input.Velocity = r.dt, r.cf, r.v
				input.Grounded = got[math.max(1, i - shift)].g
				local o = VF.step(st, input)
				local rx, ry, rz = o.Turn:ToOrientation()
				out[i] = { o = o.Offset, rx = rx, ry = ry, rz = rz }
			end
			return out
		end

		local f0, c0 = frames, os.clock()
		task.wait(0.5)
		local fps = (frames - f0) / (os.clock() - c0)
		local s = dbg()
		say(string.format("first person %.2f, FOV %.1f, rig %s, weapon %s, G (%.3f, %.3f, %.3f), %.0f fps, clock paused %s, god %s, breath part %s",
			s.FirstPerson or -1, s.FieldOfView or -1, rig.Name, tostring(weaponId), G.X, G.Y, G.Z, fps, tostring(RS:GetAttribute("MatchClockPaused")), tostring(lp:GetAttribute("AdminGod")), tostring(VF.part("Breath"))))

		local INERTIA = FEEL.Inertia
		local function jumpSeg(name)
			local got, mark = segment(0.35, function() mb:Invoke("Jump", 1) end, 1.75)
			local nb, bp, brx = 0, Vector3.zero, 0
			for _, r in got do if r.t < mark then nb += 1 bp += r.pg brx += r.rx end end
			if nb == 0 then say(name .. ": no pre-roll frames") return end
			bp /= nb
			brx /= nb
			-- rows: dt (0.1 ms), the root's vertical velocity as the feel reads it (0.1 studs/s), the mover's ground flag,
			-- the grip's height and depth against the hip (0.1 milli-studs), the rig's pitch (0.01 deg), the field of view (0.1 deg)
			local parts = {}
			local fovMin, fovMax = math.huge, -math.huge
			for _, r in got do
				fovMin = math.min(fovMin, r.fov)
				fovMax = math.max(fovMax, r.fov)
				table.insert(parts, string.format("%d,%d,%d,%d,%d,%d,%d;", math.round(r.dt * 1e4), math.round(r.v.Y * 10), r.g and 1 or 0, math.round((r.pg.Y - bp.Y) * 1e4), math.round((r.pg.Z - bp.Z) * 1e4), math.round(math.deg(r.rx - brx) * 100), math.round(r.fov * 10)))
			end
			local firstAir, land
			for i, r in got do
				if r.t >= mark then
					if firstAir == nil and not r.g then firstAir = i end
					if firstAir ~= nil and land == nil and r.g then land = i end
				end
			end
			if firstAir == nil or land == nil then
				say(string.format("%s: no jump seen (air %s, land %s, %d frames)", name, tostring(firstAir), tostring(land), #got))
				dump(name, parts)
				return
			end
			local upMax, fallMax, sink, float = 0, 0, 0, 0
			for i = firstAir, land do
				upMax = math.max(upMax, got[i].v.Y)
				fallMax = math.max(fallMax, -got[i].v.Y)
			end
			for i = firstAir, land - 1 do
				local y = got[i].pg.Y - bp.Y
				sink = math.min(sink, y)
				float = math.max(float, y)
			end
			local tLand = got[land].t
			local dip, dipAt, pitch, pitchAt = 0, 0, 0, 0
			for i = land, #got do
				local y, p = got[i].pg.Y - bp.Y, math.deg(got[i].rx - brx)
				if y < dip then dip, dipAt = y, got[i].t - tLand end
				if p < pitch then pitch, pitchAt = p, got[i].t - tLand end
			end
			local home = 0
			for i = #got, land, -1 do
				if math.abs(got[i].pg.Y - bp.Y) >= 0.01 then home = got[math.min(i + 1, #got)].t - tLand break end
			end
			local kick = math.min(math.max(fallMax - INERTIA.LandFrom, 0) * INERTIA.Land, INERTIA.LandMax)
			say(string.format("%s: %d frames (%.0f fps), FOV %.1f..%.1f, in the air %.2fs, up %.1f, fall %.1f studs/s (kick by the numbers %.2f) | gun: sinks %.3f on the way up, floats %+.3f on the way down, dips %.3f studs %.2fs after touchdown, muzzle dips %.2f deg at %.2fs, within 0.01 of the hip %.2fs after touchdown",
				name, #got, #got / (got[#got].t - got[1].t), fovMin, fovMax, tLand - got[firstAir].t, upMax, fallMax, kick, sink, float, dip, dipAt, pitch, pitchAt, home))
			-- the same frames through the module; the feel's ground flag is the animator's, a few frames behind the mover's
			local best
			for n = 0, 14 do
				local out = replay(got, n)
				local sum, cnt, mx, sumP, mxP, pDip, pPitch = 0, 0, 0, 0, 0, 0, 0
				for i = firstAir, #got do
					local eY = (got[i].pg.Y - bp.Y) - out[i].o.Y
					local eP = math.deg((got[i].rx - brx) - out[i].rx)
					sum += eY * eY
					sumP += eP * eP
					cnt += 1
					mx = math.max(mx, math.abs(eY))
					mxP = math.max(mxP, math.abs(eP))
					if i >= land then
						pDip = math.min(pDip, out[i].o.Y)
						pPitch = math.min(pPitch, math.deg(out[i].rx))
					end
				end
				local rms = math.sqrt(sum / cnt)
				if best == nil or rms < best.rms then best = { n = n, rms = rms, mx = mx, rmsP = math.sqrt(sumP / cnt), mxP = mxP, dip = pDip, pitch = pPitch } end
			end
			say(string.format("%s against the module: best with the ground flag %d frames (%.0f ms) behind the mover's; height error rms %.4f, largest %.4f studs; pitch error rms %.3f, largest %.3f deg; the module's dip %.3f studs, muzzle %.2f deg",
				name, best.n, best.n * 1000 * (got[#got].t - got[1].t) / #got, best.rms, best.mx, best.rmsP, best.mxP, best.dip, best.pitch))
			dump(name, parts)
		end

		local SWAY = FEEL.Sway
		local function turnSeg(name, rate, dur)
			local yawTest = rate.X ~= 0
			local got, mark = segment(0.35, function(t) look = { rate = rate, from = t, to = t + dur } end, dur + 0.7)
			local nb, bp, brx, bry, brz = 0, Vector3.zero, 0, 0, 0
			for _, r in got do if r.t < mark then nb += 1 bp += r.pg brx += r.rx bry += r.ry brz += r.rz end end
			if nb == 0 then say(name .. ": no pre-roll frames") return end
			bp /= nb
			brx /= nb
			bry /= nb
			brz /= nb
			local out = replay(got, 0)
			local cp0, cy0 = got[1].cf:ToOrientation()
			local prevP, prevY = cp0, cy0
			local firstTurn, lastTurn, peakRate = nil, nil, 0
			local pk, pkI, predPk = 0, 1, 0
			local eYaw, ePitch, eX, eY, eRoll = 0, 0, 0, 0, 0
			local parts = {}
			for i, r in got do
				local cp, cy = r.cf:ToOrientation()
				local dY, dP = wrap(cy - prevY), cp - prevP
				prevP, prevY = cp, cy
				local d = if yawTest then dY else dP
				if math.abs(d) > 1e-5 then
					firstTurn = firstTurn or i
					lastTurn = i
					peakRate = math.max(peakRate, math.abs(d) / math.max(r.dt, 1e-3))
				end
				local lagYaw, lagPitch, roll = math.deg(wrap(r.ry - bry)), math.deg(r.rx - brx), math.deg(wrap(r.rz - brz))
				local lag = if yawTest then lagYaw else lagPitch
				if math.abs(lag) > math.abs(pk) then pk, pkI = lag, i end
				local o = out[i]
				local pl = if yawTest then math.deg(o.ry) else math.deg(o.rx)
				if math.abs(pl) > math.abs(predPk) then predPk = pl end
				eYaw = math.max(eYaw, math.abs(lagYaw - math.deg(o.ry)))
				ePitch = math.max(ePitch, math.abs(lagPitch - math.deg(o.rx)))
				eX = math.max(eX, math.abs((r.pg.X - bp.X) - o.o.X))
				eY = math.max(eY, math.abs((r.pg.Y - bp.Y) - o.o.Y))
				eRoll = math.max(eRoll, math.abs(roll - math.deg(o.rz)))
				-- rows: dt (0.1 ms), the view's yaw and pitch from the start (0.1 mrad), the rig's yaw and pitch behind the view
				-- (0.01 deg), the grip's side and height against the hip (0.1 milli-studs), the rig's roll (0.01 deg)
				table.insert(parts, string.format("%d,%d,%d,%d,%d,%d,%d,%d;", math.round(r.dt * 1e4), math.round(wrap(cy - cy0) * 1e4), math.round((cp - cp0) * 1e4), math.round(lagYaw * 100), math.round(lagPitch * 100), math.round((r.pg.X - bp.X) * 1e4), math.round((r.pg.Y - bp.Y) * 1e4), math.round(roll * 100)))
			end
			if lastTurn == nil then
				say(name .. ": the view did not turn")
				dump(name, parts)
				return
			end
			local cpE, cyE = got[#got].cf:ToOrientation()
			local turned = if yawTest then math.deg(wrap(cyE - cy0)) else math.deg(cpE - cp0)
			local home = -1
			for j = lastTurn + 1, #got do
				local lag = if yawTest then math.deg(wrap(got[j].ry - bry)) else math.deg(got[j].rx - brx)
				if math.abs(lag) < 0.2 then home = got[j].t - got[lastTurn].t break end
			end
			local at = got[pkI]
			say(string.format("%s: the view turns %+.1f deg in %.2fs (%d frames, peak %.0f deg/s) | the gun is behind by at most %+.2f deg (limit %.1f), there it sits %+.4f studs to the side, %+.4f up, rolled %+.2f deg; under 0.2 deg %.2fs after the turn ends | the module for the same frames: %+.2f deg; largest gaps: yaw %.3f deg, pitch %.3f deg, side %.4f, height %.4f studs, roll %.3f deg",
				name, turned, got[lastTurn].t - got[firstTurn].t + got[firstTurn].dt, lastTurn - firstTurn + 1, math.deg(peakRate), pk, SWAY.Max, at.pg.X - bp.X, at.pg.Y - bp.Y, math.deg(wrap(at.rz - brz)), home, predPk, eYaw, ePitch, eX, eY, eRoll))
			dump(name, parts)
		end

		-- as shipped (the breathing drift on): a jump and a flick
		jumpSeg("J1 jump, as shipped")
		task.wait(0.3)
		turnSeg("T1 flick left 6 rad/s, as shipped", Vector2.new(6, 0), 0.15)
		-- the breathing drift off for exact comparisons (this client only; cleared below)
		FEELCFG:SetAttribute("Breath", false)
		task.wait(0.6)
		jumpSeg("J2 jump, breath off")
		task.wait(0.3)
		turnSeg("T2 flick right 6 rad/s", Vector2.new(-6, 0), 0.15)
		task.wait(0.3)
		turnSeg("T3 steady left 2.5 rad/s", Vector2.new(2.5, 0), 0.5)
		task.wait(0.3)
		turnSeg("T4 slow right 0.6 rad/s", Vector2.new(-0.6, 0), 1.0)
		task.wait(0.3)
		local pitchNow = dbg().Pitch or 0
		turnSeg("T5 flick " .. (if pitchNow > 0 then "down" else "up") .. " 3 rad/s", Vector2.new(0, if pitchNow > 0 then -3 else 3), 0.12)
	end)
	if conR then conR:Disconnect() end
	if conH then conH:Disconnect() end
	pcall(function() FEELCFG:SetAttribute("Breath", nil) end)
	pcall(function() mb:Invoke("Clear") end)
	if not ok then say("ERROR " .. tostring(err)) end
	say("done")
end)
return "started " .. LABEL

local L = loadstring(game.ServerStorage.DevTools.TpsDraftLoader.Value)()(USE_DRAFTS)
local RS = game:GetService("ReplicatedStorage")
local Ch = RS.Shared.Characters
local PuppetAnimator = L:Require(Ch.PuppetAnimator)
local KidPoser = L:Require(Ch.KidPoser)
local RigSolver = L:Require(Ch.RigSolver)
local KidRig = L:Require(Ch.KidRig)
local CharacterState = L:Require(RS.Shared.Types.CharacterState)
local Controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers
local FollowRig = L:Require(Controllers.CameraController.FollowRig)
local ThirdFrame = L:Require(Controllers.CameraController.ThirdFrame)
local ID = CharacterState.Id
local DT = 1 / 60
local HALF = 2.9
local B = KidRig.BoneIndex
local out = {}
local function put(key, fmt, ...)
	table.insert(out, key .. " = " .. string.format(fmt, ...))
end
local function deg(x)
	return math.deg(x)
end
local function mk(state, feet, yaw, aimYaw, aimPitch)
	return {
		Dt = DT,
		HasRoot = true,
		RootCFrame = CFrame.new(feet + Vector3.new(0, HALF, 0)) * CFrame.Angles(0, yaw or 0, 0),
		FeetOffset = HALF,
		StateId = state,
		IsLocal = true,
		AimYaw = aimYaw,
		AimPitch = aimPitch,
	}
end
local pose = RigSolver.newPose(KidRig.BoneCount)
local rest = RigSolver.newPose(KidRig.BoneCount)

-- the arm's and body's pitch a shot adds: the same frame solved with and without the kick channels
local function kickOf(anim)
	local kid = anim.Kid
	KidPoser.solve(kid, pose)
	local saved = { kid.Recoil, kid.RecoilRise, kid.RecoilBack, kid.RecoilSide }
	kid.Recoil, kid.RecoilRise, kid.RecoilBack, kid.RecoilSide = 0, nil, nil, nil
	KidPoser.solve(kid, rest)
	kid.Recoil, kid.RecoilRise, kid.RecoilBack, kid.RecoilSide = saved[1], saved[2], saved[3], saved[4]
	local arm = (pose.P[B.ElbowR] - rest.P[B.ElbowR]) + (pose.P[B.ShoulderR] - rest.P[B.ShoulderR])
	local wrist = if kid.RecoilRise ~= nil then kid.RecoilRise * WRIST else 0
	local chest = pose.P[B.Chest] - rest.P[B.Chest]
	local back = (pose.TZ[B.ShoulderR] - rest.TZ[B.ShoulderR]) + (pose.TZ[B.Pelvis] - rest.TZ[B.Pelvis])
	return arm + wrist + chest, chest, back
end
local function shots(label, strength, rate, seconds)
	local anim = PuppetAnimator.new()
	anim:Reset(ID.KidGround)
	if strength ~= nil and (anim :: any).SetRecoilStrength ~= nil then
		anim:SetRecoilStrength(strength)
	end
	for _ = 1, 60 do
		anim:PlayAction("AimStart")
		anim:Step(mk(ID.KidGround, Vector3.zero, 0, 0, 0))
	end
	local every = if rate > 0 then math.max(1, math.floor(60 / rate + 0.5)) else math.huge
	local peak, peakAt, settleAt, chestPeak, backPeak = 0, 0, 0, 0, 0
	local lo, hi, sum, n = math.huge, -math.huge, 0, 0
	local frames = math.floor(seconds * 60)
	for frame = 1, frames do
		if frame == 1 or (frame - 1) % every == 0 then
			anim:PlayAction("Fire")
		end
		anim:Step(mk(ID.KidGround, Vector3.zero, 0, 0, 0))
		local muzzle, chest, back = kickOf(anim)
		if math.abs(muzzle) > math.abs(peak) then
			peak, peakAt = muzzle, frame * DT
		end
		chestPeak = math.max(chestPeak, math.abs(chest))
		backPeak = math.max(backPeak, math.abs(back))
		if math.abs(muzzle) > 0.05 * math.abs(peak) then
			settleAt = frame * DT
		end
		if frame > frames / 2 then
			lo, hi, sum, n = math.min(lo, muzzle), math.max(hi, muzzle), sum + muzzle, n + 1
		end
	end
	if rate > 0 then
		put(label, "muzzle rise mean %.2f deg, ripple %.2f deg, chest up to %.2f deg, pushed back up to %.2f studs", deg(sum / n), deg(hi - lo), deg(chestPeak), backPeak)
	else
		put(label, "muzzle rise %.2f deg at %.3f s, under 5%% after %.2f s, chest %.2f deg, pushed back %.2f studs", deg(peak), peakAt, settleAt, deg(chestPeak), backPeak)
	end
end
shots("shot.pistol_one", 0.35, 0, 1.5)
shots("shot.ak_auto_10_per_s", 0.3, 10, 2)
shots("shot.shotgun_one", 0.8, 0, 1.5)
shots("shot.sniper_one", 0.9, 0, 1.5)
shots("shot.rpg_one", 1.0, 0, 1.5)

local function move(label, velocity, aim)
	local anim = PuppetAnimator.new()
	anim:Reset(ID.KidGround)
	local feet = Vector3.zero
	local stat = { hipP = { math.huge, -math.huge }, hipR = { math.huge, -math.huge }, hipY = { math.huge, -math.huge }, knee = { math.huge, -math.huge }, bob = { math.huge, -math.huge } }
	local function note(pair, v)
		pair[1], pair[2] = math.min(pair[1], v), math.max(pair[2], v)
	end
	local phase0, phaseTravel = 0, 0
	local leanPeak = 0
	-- where the left foot is in the body's frame: its swing along and across the travel direction
	local along, across = { math.huge, -math.huge }, { math.huge, -math.huge }
	local speed = velocity.Magnitude
	local lastAlong, stepWith, stepTotal = nil, 0, 0
	local dirF, dirS = -velocity.Z / speed, velocity.X / speed
	for frame = 1, 240 do
		feet += velocity * DT
		if aim then
			anim:PlayAction("AimStart")
		end
		anim:Step(mk(ID.KidGround, feet, 0, 0, 0))
		leanPeak = math.max(leanPeak, math.abs(anim.Kid.LeanForward))
		if frame > 120 then
			KidPoser.solve(anim.Kid, pose)
			note(stat.hipP, pose.P[B.HipL])
			note(stat.hipR, pose.R[B.HipL])
			note(stat.hipY, pose.Y[B.HipL])
			note(stat.knee, pose.P[B.KneeL])
			note(stat.bob, pose.TY[B.Pelvis])
			-- the left leg as one straight limb from the hip: the foot's offset forward (-Z) and to the right (+X)
			local leg = CFrame.fromEulerAnglesYXZ(pose.P[B.HipL], pose.Y[B.HipL] + pose.Y[B.Pelvis], pose.R[B.HipL]) * Vector3.new(0, -1.5, 0)
			note(along, -leg.Z * dirF + leg.X * dirS)
			note(across, leg.Z * dirS + leg.X * dirF)
			local alongNow = -leg.Z * dirF + leg.X * dirS
			if lastAlong ~= nil then
				stepWith += (alongNow - lastAlong) * (if math.cos(2 * math.pi * anim.Kid.GaitPhase) > 0 then 1 else -1)
				stepTotal += math.abs(alongNow - lastAlong)
			end
			lastAlong = alongNow
			local d = anim.Kid.GaitPhase - phase0
			if d < -0.5 then
				d += 1
			end
			phaseTravel += d
		end
		phase0 = anim.Kid.GaitPhase
	end
	put(label, "lean %.1f deg (peak %.1f), bank %.1f deg, %.2f cycles/s, foot swings %.2f studs along the travel and %.2f across it, thigh pitch %.0f..%.0f deg, thigh roll %.0f..%.0f deg, leg yaw %.0f..%.0f deg, bob %.2f studs, the foot moves with the travel while it is lifted: %+.2f (1 = a real step, -1 = moonwalk)",
		deg(anim.Kid.LeanForward), deg(leanPeak), deg((anim :: any)._bank), phaseTravel / 2,
		along[2] - along[1], across[2] - across[1],
		deg(stat.hipP[1]), deg(stat.hipP[2]), deg(stat.hipR[1]), deg(stat.hipR[2]), deg(stat.hipY[1]), deg(stat.hipY[2]),
		stat.bob[2] - stat.bob[1], stepWith / math.max(stepTotal, 1e-6))
end
local RUN = 26.4
move("run.forward", Vector3.new(0, 0, -RUN), false)
move("run.forward_aiming", Vector3.new(0, 0, -RUN * 0.72), true)
move("run.strafe_right_aiming", Vector3.new(RUN * 0.72, 0, 0), true)
move("run.back_right_aiming", Vector3.new(RUN * 0.5, 0, RUN * 0.5), true)
move("run.backpedal_aiming", Vector3.new(0, 0, RUN * 0.72), true)
do
	-- a standing start and a dead stop: how far the body rocks
	local anim = PuppetAnimator.new()
	anim:Reset(ID.KidGround)
	local feet, v = Vector3.zero, 0
	local startPeak, stopLow = 0, 0
	for frame = 1, 240 do
		local want = if frame > 30 and frame <= 130 then RUN else 0
		v += math.clamp(want - v, -308 * DT, 308 * DT)
		feet += Vector3.new(0, 0, -v) * DT
		anim:Step(mk(ID.KidGround, feet, 0, 0, 0))
		if frame <= 130 then
			startPeak = math.max(startPeak, anim.Kid.LeanForward)
		else
			stopLow = math.min(stopLow, anim.Kid.LeanForward)
		end
	end
	put("run.start_stop", "leans %.1f deg into the start, rocks back to %.1f deg on the stop", deg(startPeak), deg(stopLow))
end

do
	local anim = PuppetAnimator.new()
	anim:Reset(ID.SquidSwimming)
	local feet, yaw = Vector3.zero, 0
	local speed, turn = 47.2, 2.5
	local rollLo, rollHi, sy = math.huge, -math.huge, 0
	for frame = 1, 240 do
		yaw += turn * DT
		local dir = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		feet += dir * speed * DT
		anim:Step(mk(ID.SquidSwimming, feet, yaw))
		if frame > 120 then
			local base = anim.SquidBase
			-- roll about the body's long axis: how far its right side dips (+ = the left side is down: into a left turn)
			local roll = math.asin(math.clamp(base.RightVector.Y, -1, 1))
			rollLo, rollHi = math.min(rollLo, roll), math.max(rollHi, roll)
			sy = anim.SquidScale.Y
		end
	end
	put("squid.swim_left_turn", "right side raised %.1f..%.1f deg at %.1f rad/s (0 = flat), stretch %.3f", deg(rollLo), deg(rollHi), turn, sy)
	local hop = PuppetAnimator.new()
	hop:Reset(ID.SquidDry)
	local f2 = Vector3.zero
	local tiltLo, tiltHi, hLo, hHi, sLo, sHi = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	for frame = 1, 240 do
		f2 += Vector3.new(0, 0, -11.6) * DT
		hop:Step(mk(ID.SquidDry, f2, 0))
		if frame > 120 then
			local up = hop.SquidBase.UpVector
			local tilt = math.atan2(-up.Z, up.Y)
			tiltLo, tiltHi = math.min(tiltLo, tilt), math.max(tiltHi, tilt)
			local h = hop.SquidBase.Position.Y - f2.Y
			hLo, hHi = math.min(hLo, h), math.max(hHi, h)
			sLo, sHi = math.min(sLo, hop.SquidScale.Y), math.max(sHi, hop.SquidScale.Y)
		end
	end
	put("squid.dry_hop", "nose tips %.1f..%.1f deg (+ = forward), height %.2f studs, scale %.2f..%.2f", deg(tiltLo), deg(tiltHi), hHi - hLo, sLo, sHi)
	local idle = PuppetAnimator.new()
	idle:Reset(ID.SquidDry)
	local iLo, iHi = math.huge, -math.huge
	for frame = 1, 240 do
		idle:Step(mk(ID.SquidDry, Vector3.zero, 0))
		if frame > 60 then
			iLo, iHi = math.min(iLo, idle.SquidScale.Y), math.max(iHi, idle.SquidScale.Y)
		end
	end
	put("squid.idle", "scale %.3f..%.3f", iLo, iHi)
	-- ink -> bare ground -> ink, one second each, then a 2-frame gap in the ink
	local function crossing(label, stateAt, frames)
		local cross = PuppetAnimator.new()
		cross:Reset(ID.SquidSwimming)
		local f3 = Vector3.zero
		local lastUp, lastY = nil, nil
		local maxTurn, maxStep, sMin, sMax, modes, lastMode = 0, 0, math.huge, -math.huge, 0, nil
		for frame = 1, frames do
			local state = stateAt(frame)
			local v = if state == ID.SquidSwimming then 47.2 else 11.6
			f3 += Vector3.new(0, 0, -v) * DT
			cross:Step(mk(state, f3, 0))
			local up = cross.SquidBase.UpVector
			local y = cross.SquidBase.Position.Y
			if lastUp ~= nil and frame > 30 then
				maxTurn = math.max(maxTurn, math.acos(math.clamp(up:Dot(lastUp), -1, 1)))
				maxStep = math.max(maxStep, math.abs(y - lastY))
				sMin, sMax = math.min(sMin, cross.SquidScale.Y), math.max(sMax, cross.SquidScale.Y)
				if cross.MoundVisible ~= lastMode then
					modes += 1
				end
			end
			lastMode = cross.MoundVisible
			lastUp, lastY = up, y
		end
		put(label, "largest turn %.1f deg/frame, largest height step %.3f studs/frame, scale %.2f..%.2f, the swim mound switched %d times", deg(maxTurn), maxStep, sMin, sMax, modes)
	end
	crossing("squid.ink_to_ground_to_ink", function(frame)
		return if frame <= 60 then ID.SquidSwimming elseif frame <= 120 then ID.SquidDry else ID.SquidSwimming
	end, 180)
	crossing("squid.two_frame_gap", function(frame)
		return if frame == 61 or frame == 62 then ID.SquidDry else ID.SquidSwimming
	end, 120)
end

do
	local function cast()
		return nil
	end
	local function run(script)
		local rig = FollowRig.new()
		local tf = ThirdFrame.new()
		local input = { Feet = Vector3.zero, Anchor = Vector3.new(0, 3, 0), Velocity = Vector3.zero, Grounded = true, Profile = "Kid", Flight = false, Yaw = 0, Pitch = math.rad(-10), RecoilKick = 0, BoomDelta = 0 }
		local samples = {}
		for frame = 1, math.floor(script.Length / DT) do
			local t = frame * DT
			local firing, profile = script.At(t)
			local fr = ThirdFrame.step(tf, DT, true, firing, t, profile)
			input.Profile = profile
			input.Shoulder, input.Lower, input.BoomDelta = fr.Shoulder, fr.Lower, fr.Boom
			local o = rig:Step(DT, input, cast)
			samples[frame] = { t, o.Boom }
		end
		return samples
	end
	local s = run({ Length = 9, At = function(t)
		return t >= 3 and t < 3.5, "Kid"
	end })
	local restBoom = s[math.floor(2.9 / DT)][2]
	local close = math.huge
	for _, row in s do
		close = math.min(close, row[2])
	end
	local in90, out90, vmax, amax = nil, nil, 0, 0
	local lastV = 0
	for i = 2, #s do
		local t, boom = s[i][1], s[i][2]
		local v = (boom - s[i - 1][2]) / DT
		vmax = math.max(vmax, math.abs(v))
		amax = math.max(amax, math.abs(v - lastV) / DT)
		lastV = v
		if in90 == nil and t >= 3 and boom <= restBoom - 0.9 * (restBoom - close) then
			in90 = t - 3
		end
		if in90 ~= nil and out90 == nil and t > 3.5 and boom >= restBoom - 0.1 * (restBoom - close) then
			out90 = t - 3.5
		end
	end
	put("camera.fire_view", "boom %.1f -> %.1f studs, 90%% in after %.2f s, 90%% back %.2f s after the trigger is let go, top dolly speed %.1f studs/s, top acceleration %.0f studs/s^2", restBoom, close, in90 or -1, out90 or -1, vmax, amax)
	local loop = run({ Length = 12, At = function(t)
		local u = t % 1.6
		if t < 3 then
			return false, "Kid"
		end
		if u < 0.5 then
			return true, "Kid"
		end
		return false, "Submerged"
	end })
	local lo, hi, travel = math.huge, -math.huge, 0
	for i = math.floor(7 / DT), #loop do
		lo, hi = math.min(lo, loop[i][2]), math.max(hi, loop[i][2])
		travel += math.abs(loop[i][2] - loop[i - 1][2])
	end
	put("camera.shoot_swim_loop", "boom swings %.1f..%.1f studs, %.1f studs of dolly travel per second (0.5 s firing, 1.1 s swimming)", lo, hi, travel / 5)
end
return table.concat(out, "\n")

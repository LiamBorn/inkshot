-- motion v2 polish 2: bit-for-bit comparison of two MapCamera modules (Old = polish2/before or polish/before, New =
-- polish2/work) loaded with the same attributes (LookTuning "V1" or LookStyle "Lean"). Every number and CFrame
-- component is compared with ==. MapController's look path per source: Old = the inline choice (Touch not slewed, Pad
-- Look.Pad), New = aimFor / lookFilter.
local C = {}

local STAGES = {
	{ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 },
	{ MinX = -68, MaxX = 68, MinZ = -100, MaxZ = 100, FloorY = 2, RoofY = 24 },
	{ MinX = -220, MaxX = 220, MinZ = -60, MaxZ = 60, FloorY = -4, RoofY = 30 },
}
local DOWNS = { Vector3.zAxis, -Vector3.zAxis, Vector3.xAxis, -Vector3.xAxis }
local ASPECTS = { 16 / 9, 4 / 3, 21 / 9 }
local CURSORS = { Vector2.zero, Vector2.new(0.8, 0), Vector2.new(-1, -1), Vector2.new(0.35, 0.9), Vector2.new(-0.6, 0.4), Vector2.new(1, 1), Vector2.new(0, -0.7) }

function C.run(Old, New, MapCursor)
	local count, diffs, first = 0, 0, nil
	local function same(a: any, b: any, what: string)
		count += 1
		if a ~= b and not (a ~= a and b ~= b) then
			diffs += 1
			if first == nil then
				first = string.format("%s: %s vs %s", what, tostring(a), tostring(b))
			end
		end
	end
	local function sameCF(a: CFrame, b: CFrame, what: string)
		local ca, cb = { a:GetComponents() }, { b:GetComponents() }
		for i = 1, 12 do
			same(ca[i], cb[i], what .. "[" .. i .. "]")
		end
	end
	local function sameLook(a: any, b: any, what: string)
		same(a.Yaw, b.Yaw, what .. ".Yaw")
		same(a.Bank, b.Bank, what .. ".Bank")
		same(a.Pitch, b.Pitch, what .. ".Pitch")
		same(a.Pan, b.Pan, what .. ".Pan")
		same(a.Scale, b.Scale, what .. ".Scale")
	end
	same(Old.Look.Tuning, New.Look.Tuning, "Tuning")
	same(Old.Look.Style, New.Look.Style, "Style")
	same(Old.Crane.MaxDt, New.Crane.MaxDt, "MaxDt")
	local gameplays = {}
	for i = 0, 7 do
		local h = math.rad(45 * i)
		local flat = Vector3.new(-math.sin(h), 0, -math.cos(h))
		local eye = Vector3.new(10, 9, 120) - flat * 11
		table.insert(gameplays, CFrame.lookAt(eye, eye + flat - Vector3.new(0, 0.2, 0)))
	end
	for s, stage in STAGES do
		task.wait()
		for d, down in DOWNS do
			for a, aspect in ASPECTS do
				task.wait()
				local where = string.format("s%d d%d a%d", s, d, a)
				local fitOld, fitNew = Old.fit(stage, down, aspect), New.fit(stage, down, aspect)
				same(fitOld.Distance, fitNew.Distance, where .. " Distance")
				same(fitOld.Shift, fitNew.Shift, where .. " Shift")
				local roomOld, roomNew = Old.lookRoom(fitOld, stage), New.lookRoom(fitNew, stage)
				same(roomOld.Turn, roomNew.Turn, where .. " Turn")
				same(roomOld.Pan, roomNew.Pan, where .. " Pan")
				for c, cursor in CURSORS do
					local w = where .. " c" .. c
					local gOld, gNew = Old.lookGoal(fitOld, cursor, roomOld), New.lookGoal(fitNew, cursor, roomNew)
					sameLook(gOld, gNew, w .. " goal")
					-- MapController's loop: (new) slewAim -> lookGoal -> stepLook(filter) -> lookPose -> blend(turn)
					for _, source in { "Mouse", "Pad", "Touch", "Dev" } do
					local sOld, sNew = Old.newLook(), New.newLook()
					local aim, aimOld = Vector2.zero, Vector2.zero
					local turn = nil
					local kOld, kNew = 0, 0
					for frame = 1, 40 do
						local dt = ({ 1 / 60, 1 / 144, 1 / 30, 0.05, 1 / 60, 0.3 })[frame % 6 + 1]
						local target = if frame < 25 then cursor else Vector2.zero
						-- (Lean's MapController branch never slews nor springs the look: compare the plain functions there)
						local lean = New.Look.Style == "Lean"
						local filterOld = if Old.lookFilter ~= nil then Old.lookFilter(source) elseif source == "Pad" then Old.Look.Pad else nil
						aimOld = if lean then target elseif Old.aimFor ~= nil then Old.aimFor(source, aimOld, target, dt) elseif source == "Touch" or Old.slewAim == nil then target else Old.slewAim(aimOld, target, dt)
						aim = if lean then target else New.aimFor(source, aim, target, dt)
						same(aim, aimOld, w .. " aim " .. source)
						local goalOld = Old.lookGoal(fitOld, aimOld, roomOld)
						local goalNew = New.lookGoal(fitNew, aim, roomNew)
						sOld = Old.stepLook(sOld, goalOld, dt, if lean then nil else filterOld)
						sNew = New.stepLook(sNew, goalNew, dt, if lean then nil else New.lookFilter(source))
						sameLook(sOld.Pose, sNew.Pose, w .. " pose")
						sameLook(sOld.Velocity, sNew.Velocity, w .. " velocity")
						kOld = MapCursor.stepOpen(kOld, frame < 30, Old.craneDt(dt, frame < 30))
						kNew = MapCursor.stepOpen(kNew, frame < 30, New.craneDt(dt, frame < 30))
						same(kOld, kNew, w .. " k")
						local orbit = Old.craneOrbit(kOld, if kOld >= 1 then frame * 0.01 else nil)
						same(orbit, New.craneOrbit(kNew, if kNew >= 1 then frame * 0.01 else nil), w .. " orbit")
						local pOld, lOld = Old.lookPose(fitOld, sOld.Pose, orbit)
						local pNew, lNew = New.lookPose(fitNew, sNew.Pose, orbit)
						sameCF(pOld, pNew, w .. " lookPose")
						same(lOld, lNew, w .. " lookPoint")
						local gameplay = gameplays[frame % #gameplays + 1]
						local bOld, fOld, tOld = Old.blend(gameplay, 70, pOld, lOld, MapCursor.ease(kOld), nil, turn)
						local bNew, fNew, tNew = New.blend(gameplay, 70, pNew, lNew, MapCursor.ease(kNew), nil, turn)
						turn = tNew
						same(tNew, tOld, w .. " turn")
						sameCF(bOld, bNew, w .. " blend")
						same(fOld, fNew, w .. " fov")
					end
					end
					-- the lean (Lean's MapController branch) and the blend over the whole crane from every facing
					local leanOld, leanAtOld = Old.pose(fitOld, cursor.X, cursor.Y)
					local leanNew, leanAtNew = New.pose(fitNew, cursor.X, cursor.Y)
					sameCF(leanOld, leanNew, w .. " pose")
					for g, gameplay in gameplays do
						for i = 0, 20 do
							local e = i / 20
							sameCF((Old.blend(gameplay, 70, leanOld, leanAtOld, e)), (New.blend(gameplay, 70, leanNew, leanAtNew, e)), w .. " leanBlend")
						end
					end
				end
				same(Old.groundUnder(fitOld, 0.3, 0.4), New.groundUnder(fitNew, 0.3, 0.4), where .. " groundUnder")
			end
		end
	end
	same(Old.Crane.Path, New.Crane.Path, "Path")
	for i = -10, 10 do
		same(Old.lookCurve(i / 7), New.lookCurve(i / 7), "lookCurve")
		if Old.craneWeight ~= nil then
			same(Old.craneWeight(i / 10), New.craneWeight(i / 10), "craneWeight")
		end
		same(Old.dragTarget(Vector2.new(500, 500), Vector2.new(500 + i * 37, 500 - i * 11), 14, 432), New.dragTarget(Vector2.new(500, 500), Vector2.new(500 + i * 37, 500 - i * 11), 14, 432), "dragTarget")
		same(Old.craneDt(i / 13, true), New.craneDt(i / 13, true), "craneDt")
		same(Old.leanTarget(Vector2.new(100 * i, 50 * i), Vector2.new(1920, 1080)), New.leanTarget(Vector2.new(100 * i, 50 * i), Vector2.new(1920, 1080)), "leanTarget")
		same(Old.stepLean(Vector2.new(0.1 * i, -0.05 * i), Vector2.new(1, 0.5), 1 / 60), New.stepLean(Vector2.new(0.1 * i, -0.05 * i), Vector2.new(1, 0.5), 1 / 60), "stepLean")
	end
	return count, diffs, first
end

return C

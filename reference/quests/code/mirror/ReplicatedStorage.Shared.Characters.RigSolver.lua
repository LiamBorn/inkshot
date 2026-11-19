--!strict
--!native
--[[
	RigSolver — forward kinematics for built rigs (pure CFrame maths, no Instance writes except
	optional SpecialMesh.Scale updates for squash/stretch).

	Owner: Chat 18. A Pose holds per-bone channels (radians / studs):
	  P = pitch about X, Y = yaw about Y, R = roll about Z (applied YXZ: yaw, then pitch, then roll)
	  TX/TY/TZ = translation, all relative to the bone's rest transform.
	solve():  boneForm[i] = boneForm[parent] * rest[i] * CFrame(T) * fromEulerAnglesYXZ(P, Y, R)
	          partForm[j] = boneForm[bone(j)] * partOffset[j]            (form space)
	place():  world[j] = base * S(partForm[j]) with S = non-uniform scale about the form origin
	          (squash/stretch/presence); positions are scaled and the part's SpecialMesh.Scale is
	          set to the stretch of its local axes, which is exact for axis-aligned parts and a
	          close approximation for rotated ones.
]]

local RigBuilder = require(script.Parent.RigBuilder)

type BuiltRig = RigBuilder.BuiltRig

export type Pose = {
	P: { number },
	Y: { number },
	R: { number },
	TX: { number },
	TY: { number },
	TZ: { number },
}

local RigSolver = {}

local ONE = Vector3.one

function RigSolver.newPose(boneCount: number): Pose
	local pose: Pose = { P = {}, Y = {}, R = {}, TX = {}, TY = {}, TZ = {} }
	for index = 1, boneCount do
		pose.P[index] = 0
		pose.Y[index] = 0
		pose.R[index] = 0
		pose.TX[index] = 0
		pose.TY[index] = 0
		pose.TZ[index] = 0
	end
	return pose
end

function RigSolver.resetPose(pose: Pose)
	local p, y, r, tx, ty, tz = pose.P, pose.Y, pose.R, pose.TX, pose.TY, pose.TZ
	for index = 1, #p do
		p[index] = 0
		y[index] = 0
		r[index] = 0
		tx[index] = 0
		ty[index] = 0
		tz[index] = 0
	end
end

-- Fills boneForm and partForm (form-space CFrames) from the pose.
function RigSolver.solve(built: BuiltRig, pose: Pose, boneForm: { CFrame }, partForm: { CFrame })
	local parents, rest = built.BoneParent, built.BoneRest
	local p, y, r, tx, ty, tz = pose.P, pose.Y, pose.R, pose.TX, pose.TY, pose.TZ
	for index = 1, #rest do
		local parentIndex = parents[index]
		local cf = if parentIndex > 0 then boneForm[parentIndex] * rest[index] else rest[index]
		local px, py, pr = p[index], y[index], r[index]
		local ox, oy, oz = tx[index], ty[index], tz[index]
		if ox ~= 0 or oy ~= 0 or oz ~= 0 then
			cf *= CFrame.new(ox, oy, oz)
		end
		if px ~= 0 or py ~= 0 or pr ~= 0 then
			cf *= CFrame.fromEulerAnglesYXZ(px, py, pr)
		end
		boneForm[index] = cf
	end
	local partBone, partOffset = built.PartBone, built.PartOffset
	for index = 1, #partBone do
		partForm[index] = boneForm[partBone[index]] * partOffset[index]
	end
end

local function axisStretch(axis: Vector3, sx: number, sy: number, sz: number): number
	local x, y, z = axis.X * sx, axis.Y * sy, axis.Z * sz
	return math.sqrt(x * x + y * y + z * z)
end

--[[
	Appends the world CFrames of the visible parts to (outParts, outCFrames) starting at `count`
	(returns the new count). `visible[j] == false` skips a part. `meshScales` caches the last
	SpecialMesh.Scale written per part so unchanged scales are never rewritten. `meshBase[j]`
	(optional) multiplies a part's mesh scale in its own axes (e.g. the ink column fill).
]]
function RigSolver.place(
	built: BuiltRig,
	partForm: { CFrame },
	base: CFrame,
	sx: number,
	sy: number,
	sz: number,
	visible: { boolean },
	meshScales: { Vector3 },
	meshBase: { [number]: Vector3 },
	outParts: { BasePart },
	outCFrames: { CFrame },
	count: number
): number
	local parts, meshes = built.Parts, built.Meshes
	local uniform = math.abs(sx - 1) < 1e-4 and math.abs(sy - 1) < 1e-4 and math.abs(sz - 1) < 1e-4
	for index = 1, #parts do
		if visible[index] == false then
			continue
		end
		local form = partForm[index]
		local extra: Vector3? = meshBase[index]
		if uniform and extra == nil then
			-- fast path: no squash and no per-part mesh scale
			if meshScales[index] ~= ONE then
				meshes[index].Scale = ONE
				meshScales[index] = ONE
			end
			count += 1
			outParts[count] = parts[index]
			outCFrames[count] = base * form
			continue
		end
		local world: CFrame
		local scale: Vector3
		if uniform then
			world = base * form
			scale = ONE
		else
			local position = form.Position
			local scaled = Vector3.new(position.X * sx, position.Y * sy, position.Z * sz)
			world = base * ((form - position) + scaled)
			scale = Vector3.new(
				axisStretch(form.RightVector, sx, sy, sz),
				axisStretch(form.UpVector, sx, sy, sz),
				axisStretch(form.LookVector, sx, sy, sz)
			)
		end
		if extra then
			scale *= extra
		end
		local last: Vector3? = meshScales[index]
		if last == nil or math.abs(last.X - scale.X) > 0.002 or math.abs(last.Y - scale.Y) > 0.002 or math.abs(last.Z - scale.Z) > 0.002 then
			meshes[index].Scale = scale
			meshScales[index] = scale
		end
		count += 1
		outParts[count] = parts[index]
		outCFrames[count] = world
	end
	return count
end

return table.freeze(RigSolver)

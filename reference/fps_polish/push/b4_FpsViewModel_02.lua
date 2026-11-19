local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["FpsViewModel"]
if stage == nil or stage.Step ~= 1 then return "FpsViewModel: group 2 out of order (step " .. tostring(stage and stage.Step) .. ")" end
local src = stage.Source
local H = {
{ [==[	self._stats.Shots += 1
	local shoot = rig.Tracks.Shoot]==], [==[	self._stats.Shots += 1
	local sound = type(kick) == "table"
	if sound then
		for _, field in { "Back", "Up", "Rise", "Side", "Roll", "GunOmega", "GunZeta" } do
			if type((kick :: any)[field]) ~= "number" then
				sound = false
				break
			end
		end
	end
	if sound then
		self._stats.Kicks += 1
	end
	ViewFeel.shot(self._feel, if sound then kick else nil) -- a round without a kick still holds the gun up (the carry)
	local shoot = rig.Tracks.Shoot]==] },
{ [==[end

--[[
	One first-person frame (right after the camera is written): draws / swaps the rig for the held gun, runs the]==], [==[end

-- (2026-11-11, first-person polish) How the run carry's spot scales at `fieldOfView`: it was set at
-- ViewFeelConfig.Carry.ReferenceFov and moves with the field of view the way the hip does (fovScale).
function FpsViewModel.carryScale(fieldOfView: number): number
	local reference = FpsViewModel.fovScale(ViewFeel.Config.Carry.ReferenceFov)
	return if reference > 0 then FpsViewModel.fovScale(fieldOfView) / reference else 1
end

--[[
	(2026-11-11, first-person polish) The run carry turns the gun across the body; a rig that turned as one piece would
	swing its two 4-stud arm blocks through the view. So, by `weight` (0..1, ViewFeel's Carry), each arm block's front
	end goes to its hand point on the gun (the grip; the support point under the handguard) and the block points back
	at its shoulder below the screen: the Showcase inspect's hand points, shoulders and armFrame. The joints' C0 are
	written after the rig stands in its place (the Animator owns Transform); _placeArms puts them back on the next
	frame without a carry.
]]
function FpsViewModel._carryArms(self: ViewModel, rig: Rig, input: StepInput, grip: CFrame, weight: number)
	local right, left = rig.RightArm, rig.LeftArm
	if right == nil or left == nil then
		return
	end
	local camera = input.Camera
	local weaponId = input.WeaponId
	local barrel = InspectShow.barrel(weaponId)
	local still = camera:ToObjectSpace(rig.Body.CFrame * grip) * barrel -- the gun's barrel frame at its Grip, camera space
	local scale = FpsViewModel.showScale(input.FieldOfView)
	local side = Vector3.new(InspectShow.barrelSide(weaponId), 0, 0)
	local center = barrel:PointToObjectSpace(input.Center or Vector3.zero)
	local up = Vector3.yAxis:Lerp(still.UpVector, SHOW.ArmRoll)
	local support = input.Support
	local onGun = if support ~= nil
		then barrel:PointToObjectSpace(support) - Vector3.new(0, SHOW.SupportDrop, 0)
		else Vector3.new(side.X, center.Y - 0.5, center.Z * 1.2)
	local k = smoothstep(weight)
	local function place(arm: ArmRig, hand: Vector3, shoulder: Vector3)
		local joint = arm.Joint
		local part0 = joint.Part0
		if part0 == nil then
			return
		end
		-- the block as the rig's own animation holds it, and as the solver wants it (camera space)
		local own = camera:ToObjectSpace(part0.CFrame * arm.C0 * joint.Transform * joint.C1:Inverse())
		local solved = FpsViewModel.armFrame(hand, shoulder * scale, up, arm.Part.Size.Z)
		joint.C0 = part0.CFrame:Inverse() * (camera * own:Lerp(solved, k)) * joint.C1 * joint.Transform:Inverse()
	end
	place(right, still:PointToWorldSpace(side + SHOW.GripHand), SHOW.ShoulderRight)
	place(left, still:PointToWorldSpace(onGun), SHOW.ShoulderLeft)
end

--[[
	One first-person frame (right after the camera is written): draws / swaps the rig for the held gun, runs the]==] },
{ [==[	if not self._shown or input.WeaponId ~= self._weaponId then
		self:_draw(rig) -- entering first person, a respawn, out of squid form, a gun swap: the template's equip
		self._shown = true]==], [==[	if not self._shown or input.WeaponId ~= self._weaponId then
		-- entering first person, a respawn, out of squid form, a gun swap: the template's equip
		-- (2026-11-11, first-person polish) out of squid form with the gun it went in with: the quick draw (MarkQuickDraw)
		local quick = not self._shown
			and input.WeaponId ~= nil
			and input.WeaponId == self._quickId
			and os.clock() <= self._quickUntil
			and ViewFeel.part("Draw")
		self:_draw(rig, quick)
		self._quickId = nil
		self._shown = true]==] },
{ [==[	self._stride, self._bobbing, bobOffset = FpsViewModel.bob(self._stride, self._bobbing, dt, speed)
	position += bobOffset * (1 - VIEW.BobZoomCut * smoothstep(self._zoom))
	local need = -(position.Z + gripRest.Position.Z) + input.Length + GUN.WallGap]==], [==[	self._stride, self._bobbing, bobOffset = FpsViewModel.bob(self._stride, self._bobbing, dt, speed)
	-- (2026-11-11, first-person polish) ViewFeel carries the walk on the eye's own stride clock; the template's bob
	-- (a second clock) stays for ViewFeelConfig.Enabled = false and as the Showcase inspect's walk share
	local feelOn = ViewFeel.enabled()
	if not feelOn then
		position += bobOffset * (1 - VIEW.BobZoomCut * smoothstep(self._zoom))
	end
	local need = -(position.Z + gripRest.Position.Z) + input.Length + GUN.WallGap]==] },
}
for i, pair in H do
	local a, z = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], z + 1, true) then return "FpsViewModel: group 2 hunk " .. i .. " not found once" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, z + 1)
end
if #src ~= 54494 or sum(src) ~= 579030156 then return "FpsViewModel: group 2 MISMATCH " .. #src .. " " .. sum(src) end
stage.Source, stage.Step = src, 2
return "FpsViewModel: group 2 of 3 ok " .. #src

local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["FpsViewModel"]
if stage == nil or stage.Step ~= 2 then return "FpsViewModel: group 3 out of order (step " .. tostring(stage and stage.Step) .. ")" end
local src = stage.Source
local H = {
{ [==[	local root = input.Camera * CFrame.new(position)
	self:_applyArmLook(rig, input.SkinColor, input.InkColor) -- (2026-11-10, weapon inspect build) ArmLook "Glove"]==], [==[	local root = input.Camera * CFrame.new(position)
	-- (2026-11-11, first-person polish) ViewFeel: the Grip moves by Offset and the rig turns about it by Turn
	local carried = 0
	if feelOn then
		local show = input.Show
		local trigger = false
		local isDown = self._options.IsTriggerDown
		if isDown ~= nil then
			local ok, down = pcall(isDown)
			trigger = ok and down == true
		end
		local feelInput = self._feelInput
		feelInput.Dt = dt
		feelInput.Camera = input.Camera
		feelInput.Velocity = input.Velocity
		feelInput.Grounded = input.Grounded ~= false
		feelInput.Zoom = smoothstep(self._zoom)
		feelInput.Aiming = input.Aiming or 0
		feelInput.TriggerDown = trigger
		feelInput.Reloading = self._reloading
		feelInput.Calm = input.Inspect ~= nil or (show ~= nil and show.Fade > 0)
		feelInput.Stride = input.Stride
		feelInput.StrideK = input.StrideK
		feelInput.TopSpeed = input.TopSpeed or FIRST.BobSpeed
		feelInput.Grip = position + gripRest.Position
		feelInput.FovScale = FpsViewModel.carryScale(input.FieldOfView)
		feelInput.Motion = input.Motion or 1
		feelInput.Solver = rig.RightArm ~= nil and rig.LeftArm ~= nil and FpsViewModel.armSolver()
		local feel = ViewFeel.step(self._feel, feelInput)
		carried = feel.Carry
		root = input.Camera * CFrame.new(position + gripRest.Position + feel.Offset) * feel.Turn * CFrame.new(-gripRest.Position)
	end
	self:_applyArmLook(rig, input.SkinColor, input.InkColor) -- (2026-11-10, weapon inspect build) ArmLook "Glove"]==] },
{ [==[	self:_placeArms(rig, input.Camera, shown ~= nil and self._showSolve)
	local gripWorld = rig.Body.CFrame * grip]==], [==[	self:_placeArms(rig, input.Camera, shown ~= nil and self._showSolve)
	if carried > 0 and shown == nil and inspect == nil then
		self:_carryArms(rig, input, grip, carried) -- (2026-11-11, first-person polish) the low carry: the arms follow the gun
	end
	local gripWorld = rig.Body.CFrame * grip]==] },
{ [==[		ArmLook = FpsViewModel.armLook(),
		Switches = FpsViewModel.switches(),]==], [==[		ArmLook = FpsViewModel.armLook(),
		Feel = ViewFeel.inspect(self._feel), -- (2026-11-11, first-person polish)
		Switches = FpsViewModel.switches(),]==] },
}
for i, pair in H do
	local a, z = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], z + 1, true) then return "FpsViewModel: group 3 hunk " .. i .. " not found once" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, z + 1)
end
if #src ~= 56069 or sum(src) ~= 1431226077 then return "FpsViewModel: group 3 MISMATCH " .. #src .. " " .. sum(src) end
stage.Source, stage.Step = src, 3
return "FpsViewModel: group 3 of 3 ok " .. #src

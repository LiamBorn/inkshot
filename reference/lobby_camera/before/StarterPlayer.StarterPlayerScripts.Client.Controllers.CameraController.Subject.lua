--!strict
--[[
	Subject — where a character's feet are, given its root part.

	The camera pivot, the aim-ray start and aim-assist capsules are all measured from the feet.
	* A root with an active Humanoid (EvaluateStateMachine) floats HipHeight above the ground (R15),
	  or stands on 2-stud legs (R6): feet = root centre - (half root height + that).
	* Otherwise (the custom controller, ARCHITECTURE §9, where the root collider itself rests on the
	  ground) feet = the bottom of the root part.
	CameraController:SetSubjectFeetOffset overrides the offset when neither rule fits.
	Owner: Chat 02 (private helper of CameraController).
]]

local Subject = {}

local R6_LEG_HEIGHT = 2 -- Roblox R6 legs are 2 studs tall; the root sits on top of them

function Subject.feetOffset(root: BasePart): number
	local half = root.Size.Y / 2
	local model = root.Parent
	local humanoid = if model ~= nil then model:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil and humanoid.EvaluateStateMachine then
		if humanoid.RigType == Enum.HumanoidRigType.R6 then
			return half + R6_LEG_HEIGHT
		end
		return half + humanoid.HipHeight
	end
	return half
end

function Subject.feetPosition(root: BasePart, offsetOverride: number?): Vector3
	local offset = if offsetOverride ~= nil then offsetOverride else Subject.feetOffset(root)
	return root.Position - Vector3.yAxis * offset
end

return Subject

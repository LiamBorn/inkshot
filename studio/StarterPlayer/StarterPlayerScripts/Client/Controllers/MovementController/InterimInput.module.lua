--!strict
--[[
	InterimInput — TEMPORARY minimal input adapter (WASD + Space only) used by MovementController
	until Chat 02's InputController implements GetMoveVector. MovementController bypasses it
	automatically as soon as InputController:GetMoveVector exists. REMOVE together with its use in
	MovementController once Chat 02 is merged.
	Owner: Chat 03.
]]

local UserInputService = game:GetService("UserInputService")

export type Adapter = {
	GetMoveVector: () -> Vector2, -- x = right, y = forward, magnitude <= 1
	ConsumeJumpPresses: () -> number,
	Destroy: () -> (),
}

local InterimInput = {}

local function typing(): boolean
	return UserInputService:GetFocusedTextBox() ~= nil
end

function InterimInput.new(): Adapter
	local jumpPresses = 0
	local connection = UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Space and not typing() then
			jumpPresses += 1
		end
	end)

	local function down(key: Enum.KeyCode): number
		return if UserInputService:IsKeyDown(key) then 1 else 0
	end

	return {
		GetMoveVector = function(): Vector2
			if typing() then
				return Vector2.zero
			end
			local x = down(Enum.KeyCode.D) - down(Enum.KeyCode.A)
			local y = down(Enum.KeyCode.W) - down(Enum.KeyCode.S)
			local vector = Vector2.new(x, y)
			return if vector.Magnitude > 1 then vector.Unit else vector
		end,
		ConsumeJumpPresses = function(): number
			local count = jumpPresses
			jumpPresses = 0
			return count
		end,
		Destroy = function()
			connection:Disconnect()
		end,
	}
end

return InterimInput

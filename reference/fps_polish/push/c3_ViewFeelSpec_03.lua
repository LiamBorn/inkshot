local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "ViewFeel.spec"
if 3 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 3 then return "ViewFeel.spec: piece 3 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[				local rightJoint = rig:FindFirstChild("RightArmJoint", true) :: Motor6D
				local leftJoint = rig:FindFirstChild("LeftArmJoint", true) :: Motor6D
				local rightRest, leftRest = rightJoint.C0, leftJoint.C0
				local hipX, hipY = screen((hip :: CFrame):PointToWorldSpace(TIPS.InkAK))
				t.expect(hipX).toBeGreaterThan(0.05) -- at the hip the muzzle is right of the crosshair
				local grip: CFrame = hip :: CFrame
				for _ = 1, 150 do
					grip = step(RUNNING) :: CFrame
				end
				t.expect(view:Inspect().Feel.Run).toBeGreaterThan(0.99)
				local tipX, tipY = screen(grip:PointToWorldSpace(TIPS.InkAK))
				local gripX, gripY = screen(grip.Position)
				print(string.format("[ViewFeel] AK carry on screen: muzzle (%.2f, %.2f), grip (%.2f, %.2f); hip muzzle (%.2f, %.2f)", tipX, tipY, gripX, gripY, hipX, hipY))
				t.expect(tipX).toBeLessThan(-0.2) -- the muzzle well left of the crosshair ...
				t.expect(tipX).toBeGreaterThan(-0.7) -- ... and on the screen
				t.expect(tipY).toBeGreaterThan(0.08) -- below it
				t.expect(tipY).toBeLessThan(0.4)
				t.expect(gripY).toBeGreaterThan(0.35) -- the grip down by the bottom edge
				t.expect(gripX).toBeGreaterThan(tipX + 0.3) -- the gun lies across, not along, the view
				local left = rig:FindFirstChild("LeftArm") :: BasePart
				local right = rig:FindFirstChild("RightArm") :: BasePart
				local leftX, leftY = screen((left.CFrame * CFrame.new(0, 0, -left.Size.Z / 2)).Position)
				t.expect(leftX).toBeLessThan(0.02) -- the left hand under the gun's front, left of the middle
				t.expect(leftX).toBeGreaterThan(-0.55)
				t.expect(leftY).toBeGreaterThan(0.2)
				t.expect(leftY).toBeLessThan(0.55)
				-- both blocks point back at shoulders below and behind the lens (not across the view)
				for _, arm in { left, right } do
					local back = CAMERA:PointToObjectSpace((arm.CFrame * CFrame.new(0, 0, arm.Size.Z / 2)).Position)
					t.expect(back.Y).toBeLessThan(-2)
					t.expect(back.Z).toBeGreaterThan(1)
				end
				t.expect(rightJoint.C0 == rightRest).toBe(false) -- the solver holds the joints during the carry
				for _ = 1, 40 do
					step(Vector3.zero)
				end
				t.expect(view:Inspect().Feel.Run).toBe(0)
				t.expect(rightJoint.C0).toBe(rightRest)
				t.expect(leftJoint.C0).toBe(leftRest)
			end)
		end)

		t.it("the trigger frame leaves a raised gun, a kick pulls the visible gun back, a quick draw skips the Equip", function()
			if not (ViewFeel.enabled() and FpsViewModel.switches().Enabled) then
				return
			end
			rigged(function(view, step, _folder, setTrigger)
				if step(Vector3.zero) == nil then
					return
				end
				for _ = 1, 150 do
					step(RUNNING)
				end
				setTrigger(true)
				step(RUNNING)
				if ViewFeel.part("Carry") then
					t.expect(view:Inspect().Feel.Run).toBeLessThanOrEqual(CARRY.FireSnap)
				end
				setTrigger(false)
				for _ = 1, 30 do
					step(Vector3.zero)
				end
				local before = CAMERA:PointToObjectSpace((step(Vector3.zero) :: CFrame).Position)
				view:OnShot(Recoil.shot(Recoil.get("InkShotgun") :: any, nil))
				local nearest = before.Z
				for _ = 1, 6 do
					nearest = math.max(nearest, CAMERA:PointToObjectSpace((step(Vector3.zero) :: CFrame).Position).Z)
				end
				if ViewFeel.part("Fire") then
					t.expect(nearest - before.Z).toBeGreaterThan(0.2) -- toward the eye
					t.expect(view:Inspect().Stats.Kicks).toBe(1)
				end
				view:OnShot(nil) -- a round without a kick (recoil profiles off) is still a round
				t.expect(view:Inspect().Stats.Shots).toBe(2)
				-- squid form and back with the same gun
				view:Hide()
				view:MarkQuickDraw("InkAK")
				step(Vector3.zero)
				local state = view:Inspect()
				if ViewFeel.part("Draw") then
					t.expect(state.Stats.QuickDraws).toBe(1)
					t.expect(state.Playing.Equip).toBe(false)
					t.expect(state.Feel.Draw).toBeGreaterThan(0.9)
				end
				t.expect(state.Playing.Idle).toBe(true)
				-- a real draw (no mark: a respawn, entering first person) plays the Equip
				view:Hide()
				step(Vector3.zero)
				t.expect(view:Inspect().Stats.QuickDraws).toBe(state.Stats.QuickDraws)
				t.expect(view:Inspect().Playing.Equip).toBe(true)
				-- a mark for another gun does not count
				view:Hide()
				view:MarkQuickDraw("InkSniper")
				step(Vector3.zero)
				t.expect(view:Inspect().Stats.QuickDraws).toBe(state.Stats.QuickDraws)
			end)
		end)

		t.it("CharacterVisualController feeds the feel and marks the quick draw", function()
			local source = readSource(Controllers.CharacterVisualController)
			if source == nil then
				return -- Source is readable in Edit-mode runs only
			end
			for _, line in {
				"local stridePhase, strideStrength = CameraController:GetFirstPersonStride()",
				"\t\tGrounded = kid.Grounded > 0.5,\n\t\tAiming = kid.AimBlend,\n\t\tStride = stridePhase,\n\t\tStrideK = strideStrength,",
				"TopSpeed = PlayerConfig.Movement.Run.TopSpeed,",
				"Motion = (require(script.ViewMotion) :: any).scale(),",
				"fpsView:MarkQuickDraw(puppet.WeaponModelId)",
				'return input:IsDown("Fire") == true and input:GetContext() == "Gameplay"',
			} do
				t.expect(string.find(source, line, 1, true)).never.toBeNil()
			end
			local view = readSource(Controllers.CharacterVisualController.FpsViewModel) :: string
			t.expect(string.find(view, "local feel = ViewFeel.step(self._feel, feelInput)", 1, true)).never.toBeNil()
			t.expect(string.find(view, "self:_carryArms(rig, input, grip, carried)", 1, true)).never.toBeNil()
		end)
	end)
end
]==]
if #piece ~= 5454 or sum(piece) ~= 968016764 then return "ViewFeel.spec: piece 3 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
local src = table.concat(parts)
if #src ~= 26419 or sum(src) ~= 1380886572 then return "ViewFeel.spec: WHOLE mismatch " .. #src .. " " .. sum(src) end
local fn, problem = loadstring(src)
if not fn then return "ViewFeel.spec: compile error: " .. tostring(problem) end
local parent = game.ServerStorage.Tests.InputCamera
local existing = parent:FindFirstChild("ViewFeel.spec")
if existing ~= nil then
	if not existing:IsA("ModuleScript") then return "ViewFeel.spec: a " .. existing.ClassName .. " is in the way" end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(existing, function() return src end)
else
	existing = Instance.new("ModuleScript")
	existing.Name = "ViewFeel.spec"
	existing.Source = src
	existing.Parent = parent
end
_G.FPP[key] = nil
return "ViewFeel.spec: written " .. #existing.Source .. " " .. sum(existing.Source)

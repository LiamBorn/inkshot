local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "Recoil.spec"
if 1 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 1 then return "Recoil.spec: piece 1 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[			t.expect(sights.Rise).toBeCloseTo(hip.Rise * RecoilConfig.Gun.ZoomScale, 1e-9)
			t.expect(Recoil.motionScale("Reduced")).toBe(RecoilConfig.Motion.Reduced)
			t.expect(Recoil.motionScale("Full")).toBe(1)
			t.expect(Recoil.motionScale(nil)).toBe(1) -- no such setting yet
			local reduced = Recoil.shot(profile, { Seed = 9, Motion = Recoil.motionScale("Reduced") })
			t.expect(reduced.Pitch).toBeCloseTo(hip.Pitch * RecoilConfig.Motion.Reduced, 1e-9)
			t.expect(reduced.Back).toBeCloseTo(hip.Back * RecoilConfig.Motion.Reduced, 1e-9)
			t.expect(reduced.Strength).toBeCloseTo(hip.Strength * RecoilConfig.Motion.Reduced, 1e-9)
		end)
	end)

	t.describe("the camera's kick", function()
		for _, id in GUNS do
			t.it(id .. ": one kick peaks at its profile's pitch, 1 / Omega s after the shot, and is home by itself", function()
				local profile = Recoil.get(id) :: any
				local kick = Recoil.shot(profile, { Seed = 3, Charge = 1 })
				local peak, at, yawPeak, last = single(kick, 1.2)
				local want = math.min(kick.Pitch, MAX_KICK)
				t.expect(peak).toBeGreaterThan(want * 0.985)
				t.expect(peak).toBeLessThanOrEqual(want * 1.001)
				t.expect(math.abs(at - 1 / profile.Omega)).toBeLessThan(0.012)
				t.expect(yawPeak).toBeLessThanOrEqual(math.rad(RecoilConfig.Camera.MaxYaw) + 1e-9)
				t.expect(yawPeak).toBeGreaterThan(math.abs(kick.Yaw) * 0.98)
				t.expect(last).toBeLessThan(want * 0.002) -- 1.2 s later nothing is left: nobody has to pull down
				print(string.format("[Recoil] %s: camera kick %.2f deg at %.0f ms, side %.2f deg", id, math.deg(peak), at * 1000, math.deg(yawPeak)))
			end)
		end

		t.it("holding the trigger settles on a small plateau instead of climbing, then comes all the way home", function()
			local profile = Recoil.get("InkAK") :: any
			local interval = WeaponConfig.Weapons.InkAK.FireInterval :: number
			local state = CameraEffects.newRecoil()
			local dt = 1 / RATE
			local every = math.floor(interval * RATE + 0.5)
			local second, third = 0, 0
			for index = 0, 3 * RATE - 1 do
				if index % every == 0 then
					local kick = Recoil.shot(profile, { Seed = index })
					CameraEffects.addKick(state, kick.Pitch, kick.Yaw, kick.Omega, kick.Fov)
				end
				local now = CameraEffects.stepRecoil(state, dt)
				if index >= RATE and index < 2 * RATE then
					second = math.max(second, now)
				elseif index >= 2 * RATE then
					third = math.max(third, now)
				end
			end
			local single = math.rad(profile.Pitch)
			t.expect(third).toBeCloseTo(second, single * 0.02) -- the third second is no higher than the second: a plateau
			t.expect(third).toBeGreaterThan(single * 0.8) -- the rounds do add up a little ...
			t.expect(third).toBeLessThan(single * 2.5) -- ... and stay small
			t.expect(third).toBeLessThan(MAX_KICK)
			print(string.format("[Recoil] InkAK held: plateau %.2f deg (one round %.2f)", math.deg(third), profile.Pitch))
			local left = 0
			for _ = 1, RATE / 2 do
				left = CameraEffects.stepRecoil(state, dt)
			end
			t.expect(left).toBeLessThan(single * 0.01)
			t.expect(math.abs(state.Yaw)).toBeLessThan(math.rad(0.01))
		end)

		t.it("a heavy shot's field-of-view punch is clamped and dies away", function()
			local state = CameraEffects.newRecoil()
			for _ = 1, 5 do
				local kick = Recoil.shot(Recoil.get("InkRPG") :: any, nil)
				CameraEffects.addKick(state, kick.Pitch, kick.Yaw, kick.Omega, kick.Fov)
			end
			t.expect(state.Fov).toBeLessThanOrEqual(RecoilConfig.Camera.MaxFov)
			t.expect(state.Fov).toBeGreaterThan(2)
			for _ = 1, RATE do
				CameraEffects.stepRecoil(state, 1 / RATE)
			end
			t.expect(state.Fov).toBe(0)
			local rifle = CameraEffects.newRecoil()
			local kick = Recoil.shot(Recoil.get("InkAK") :: any, nil)
			CameraEffects.addKick(rifle, kick.Pitch, kick.Yaw, kick.Omega, kick.Fov)
			t.expect(rifle.Fov).toBe(0) -- rifles do not pump the view
		end)

		t.it("the old INKWAVE units still kick as they did", function()
			local state = CameraEffects.newRecoil()
			CameraEffects.addRecoil(state, 0.012)
			local peak = 0
			for _ = 1, RATE do
				peak = math.max(peak, CameraEffects.stepRecoil(state, 1 / RATE))
			end
			local want = 0.012 * math.rad(CameraConfig.Recoil.ImpulseGain) / (CameraConfig.Recoil.Omega * math.exp(1))
			t.expect(peak).toBeCloseTo(want, want * 0.01)
			t.expect(state.Yaw).toBe(0)
			t.expect(state.Fov).toBe(0)
		end)
	end)

	t.describe("wiring", function()
		t.it("a local round asks for its kick once and hands it to the gun, the puppet, the camera and LocalRecoil", function()
			local weapon = readSource(Controllers.WeaponController)
			if weapon == nil then
				return -- Source is readable in Edit-mode runs only
			end
			t.expect(string.find(weapon, "local kick = ShotRecoil.kick(shot.WeaponId, shot.Charge, current:IsZoomed(), shot.Seed)", 1, true)).never.toBeNil()
			t.expect(string.find(weapon, 'CharacterVisualController:PlayAction(id, "Fire", if kick ~= nil then { Recoil = kick } else nil)', 1, true)).never.toBeNil()
			t.expect(string.find(weapon, "ShotRecoil.camera(CameraController, kick)", 1, true)).never.toBeNil()
			t.expect(string.find(weapon, "WeaponController.LocalRecoil:Fire(kick)", 1, true)).never.toBeNil()
			t.expect(string.find(weapon, "elseif recoil > 0 then\n\t\tCameraController:AddRecoil(recoil)", 1, true)).never.toBeNil() -- the rollback path
			local camera = readSource(Controllers.CameraController) :: string
			t.expect(string.find(camera, "function CameraController:AddRecoilKick(pitch: number, yaw: number?, omega: number?, fov: number?)", 1, true)).never.toBeNil()
			t.expect(string.find(camera, 'rawset(followInput :: any, "RecoilYaw", recoil.Yaw)', 1, true)).never.toBeNil()
			t.expect(string.find(camera, "yaw - recoil.Yaw, pitch, recoilKick, first, feel)", 1, true)).never.toBeNil()
			local visual = readSource(Controllers.CharacterVisualController) :: string
			t.expect(string.find(visual, "fpsView:OnShot(if data ~= nil then data.Recoil else nil)", 1, true)).never.toBeNil()
		end)

		t.it("ShotRecoil gives no kick for a gun without a profile, and a real one for a gun with one", function()
			local ShotRecoil = require(Controllers.WeaponController.ShotRecoil)
			t.expect(ShotRecoil.kick("SwellRoller", nil, false, 1)).toBeNil()
			t.expect(ShotRecoil.kick(nil, nil, false, nil)).toBeNil()
			local kick = ShotRecoil.kick("InkAK", nil, false, 5) :: any
			t.expect(kick).never.toBeNil()
			t.expect(kick.Pitch).toBeGreaterThan(0)
			t.expect(kick.Back).toBeGreaterThan(0)
		end)
	end)
end
]==]
if #piece ~= 6485 or sum(piece) ~= 3019170336 then return "Recoil.spec: piece 1 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
local src = table.concat(parts)
if #src ~= 13481 or sum(src) ~= 3520032087 then return "Recoil.spec: WHOLE mismatch " .. #src .. " " .. sum(src) end
local fn, problem = loadstring(src)
if not fn then return "Recoil.spec: compile error: " .. tostring(problem) end
local parent = game.ServerStorage.Tests.Weapons
local existing = parent:FindFirstChild("Recoil.spec")
if existing ~= nil then
	if not existing:IsA("ModuleScript") then return "Recoil.spec: a " .. existing.ClassName .. " is in the way" end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(existing, function() return src end)
else
	existing = Instance.new("ModuleScript")
	existing.Name = "Recoil.spec"
	existing.Source = src
	existing.Parent = parent
end
_G.FPP[key] = nil
return "Recoil.spec: written " .. #existing.Source .. " " .. sum(existing.Source)

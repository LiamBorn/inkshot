--!strict
--[[
	Characters/InspectShow (weapon inspect build, 2026-11-10; reference/weapon_inspect/PLAN.md §5), Edit mode: the
	SHOWCASE gun inspect's motion (Shared/Characters/InspectShow), pure.
	* the presets (Rifle, Long, Heavy, Pistol): keys in order from the hip hold back to the hip hold, the beats and the
	  clicks inside the motion, what the camera and the hold read from them;
	* SMOOTHNESS (the user: "make sure all the animations are smooth"): sampled at 240 Hz the gun never turns faster
	  than its limit, its turning speed never steps (no jolt), its centre never moves faster than its limit, and it
	  starts and ends exactly in the hip hold. The limits are the plan's measured numbers (PLAN §5: peaks 275 / 247 /
	  228 / 767 deg/s) with a little room;
	* the pose: the left hand lets go and comes back, the hold's sway, the shotgun's pump, the field-of-view scale;
	* third person: the chest hold's weight, the gun's turn in its Grip frame, the left hand;
	* which preset a gun plays, the Style switch (InspectConfig's attribute) and the Classic fallbacks.
	Small angles are measured from ToOrientation (ToAxisAngle loses them in single precision).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SHOW = InspectConfig.Showcase
local NAMES = { "Rifle", "Long", "Heavy", "Pistol" }
local RATE = 240
local HIP = Vector3.new(0.9, -1.2, -1.9) -- a hip hold (camera space), as FpsViewModel passes it

-- Turn: the fastest the gun may turn (deg/s). Step: the most its turning speed may change between two 240 Hz samples
-- (deg/s). Move: the fastest its centre may move (studs/s). MoveStep: the most that speed may change between samples.
local LIMITS: { [string]: { Turn: number, Step: number, Move: number, MoveStep: number } } = {
	Rifle = { Turn = 300, Step = 14, Move = 5.5, MoveStep = 0.35 },
	Long = { Turn = 270, Step = 12, Move = 5.5, MoveStep = 0.35 },
	Heavy = { Turn = 250, Step = 11, Move = 5.5, MoveStep = 0.35 },
	Pistol = { Turn = 800, Step = 60, Move = 5.5, MoveStep = 0.35 }, -- the finger spin
}

-- The angle of a small turn, degrees.
local function small(turn: CFrame): number
	local rx, ry, rz = turn:ToOrientation()
	return math.deg(math.sqrt(rx * rx + ry * ry + rz * rz))
end

local function between(a: CFrame, b: CFrame): number
	return small(a:ToObjectSpace(b))
end

return function(t: TestKit.Context)
	t.describe("presets", function()
		t.it("has the four presets, each from the hip hold back to the hip hold with its keys in order", function()
			local count = 0
			for _ in InspectShow.Presets do
				count += 1
			end
			t.expect(count).toBe(#NAMES)
			for _, name in NAMES do
				local p = InspectShow.Presets[name]
				t.expect(p.Id).toBe(name)
				t.expect(#p.Keys).toBeGreaterThanOrEqual(4)
				t.expect(#p.Times).toBe(#p.Keys)
				local first, last = p.Keys[1], p.Keys[#p.Keys]
				t.expect(first.T).toBe(0)
				t.expect(last.T).toBe(p.Duration)
				for _, key in { first, last } do
					t.expect(key.C).toBeNil() -- the hip hold
					t.expect(key.Yaw).toBe(0)
					t.expect(key.Pitch).toBe(0)
					t.expect(key.Tip).toBe(0)
					t.expect(key.Tilt).toBe(0)
				end
				for index = 2, #p.Keys do
					t.expect(p.Keys[index].T).toBeGreaterThan(p.Keys[index - 1].T)
					t.expect(p.Times[index]).toBe(p.Keys[index].T)
				end
				for index = 2, #p.Keys - 1 do
					t.expect(p.Keys[index].C).never.toBeNil() -- every key between has the gun up
				end
				t.expect(InspectShow.duration(name)).toBe(p.Duration)
			end
			t.expect(InspectShow.Presets.Rifle.Duration).toBe(4.8)
			t.expect(InspectShow.Presets.Long.Duration).toBe(5.0)
			t.expect(InspectShow.Presets.Heavy.Duration).toBe(5.4)
			t.expect(InspectShow.Presets.Pistol.Duration).toBe(4.2)
		end)

		t.it("keeps its beats, clicks and hand changes inside the motion; the camera and the hold read them", function()
			for _, name in NAMES do
				local p = InspectShow.Presets[name]
				for beat, at in p.Beats do
					t.expect(at).toBeGreaterThan(0)
					t.expect(at).toBeLessThanOrEqual(p.Duration)
					t.expect(type(beat)).toBe("string")
				end
				t.expect(p.Beats.Settle).toBe(p.Duration)
				t.expect(InspectShow.cameraUntil(name)).toBe(p.Beats.Return)
				t.expect(p.Beats.Return).toBeLessThan(p.Duration)
				t.expect(InspectShow.holdFrom(name)).toBe(p.Beats.LeftSide) -- a held key waits for the first side
				local clicks = InspectShow.clicks(name)
				t.expect(#clicks).toBe(2)
				t.expect(clicks[1].Beat).toBe("Flip")
				t.expect(clicks[2].Beat).toBe("Settle")
				t.expect(clicks[1].At).toBeGreaterThan(0)
				t.expect(clicks[2].At).toBeGreaterThan(clicks[1].At)
				t.expect(clicks[2].At).toBeLessThan(p.Duration)
				local lastAt = -1
				for _, entry in p.LeftAt do
					t.expect(entry[1]).toBeGreaterThan(lastAt)
					t.expect(entry[1]).toBeLessThan(p.Duration)
					t.expect(entry[2] == "Support" or entry[2] == "Under" or entry[2] == "Free").toBe(true)
					lastAt = entry[1]
				end
			end
		end)
	end)

	t.describe("smoothness", function()
		for _, name in NAMES do
			t.it(string.format("%s: never turns or moves faster than its limit, and never jolts (240 Hz)", name), function()
				local p = InspectShow.Presets[name]
				local limit = LIMITS[name]
				local dt = 1 / RATE
				local steps = math.floor(p.Duration * RATE)
				local turnPeak, turnStep, movePeak, moveStep, total = 0, 0, 0, 0, 0
				local lastTurn: number? = nil
				local lastMove: number? = nil
				local turn = InspectShow.turn(name, 0)
				local centre = InspectShow.sample(name, 0, HIP, 1).C
				for index = 1, steps do
					local at = index * dt
					local nextTurn = InspectShow.turn(name, at)
					local speed = between(turn, nextTurn) / dt
					total += speed * dt
					turnPeak = math.max(turnPeak, speed)
					if lastTurn ~= nil then
						turnStep = math.max(turnStep, math.abs(speed - lastTurn))
					end
					lastTurn = speed
					turn = nextTurn
					local nextCentre = InspectShow.sample(name, at, HIP, 1).C
					local move = (nextCentre - centre).Magnitude / dt
					movePeak = math.max(movePeak, move)
					if lastMove ~= nil then
						moveStep = math.max(moveStep, math.abs(move - lastMove))
					end
					lastMove = move
					centre = nextCentre
				end
				print(string.format(
					"[InspectShow] %s: turns %.0f deg in all, fastest %.1f deg/s (limit %d), speed step %.2f (limit %d); centre fastest %.2f studs/s, step %.3f",
					name, total, turnPeak, limit.Turn, turnStep, limit.Step, movePeak, moveStep
				))
				t.expect(turnPeak).toBeLessThanOrEqual(limit.Turn)
				t.expect(turnStep).toBeLessThanOrEqual(limit.Step)
				t.expect(movePeak).toBeLessThanOrEqual(limit.Move)
				t.expect(moveStep).toBeLessThanOrEqual(limit.MoveStep)
				t.expect(total).toBeGreaterThan(360) -- it really shows the gun: both sides, the top and the underside
			end)
		end

		t.it("starts and ends exactly in the hip hold, and stays there outside the motion", function()
			for _, name in NAMES do
				local p = InspectShow.Presets[name]
				for _, at in { 0, p.Duration, p.Duration + 5, -3, 0 / 0 } do
					local pose = InspectShow.sample(name, at, HIP, 1)
					t.expect((pose.C - HIP).Magnitude).toBeLessThan(1e-4)
					t.expect(small(pose.Rotation)).toBeLessThan(1e-3)
					t.expect(pose.Spin % 360).toBe(0)
					t.expect(pose.Engage).toBe(0)
					t.expect(pose.Pump).toBe(0)
					t.expect(small(InspectShow.turn(name, at))).toBeLessThan(1e-3)
				end
				-- the first and the last frames barely move: no pop out of, or into, the hold
				t.expect(between(InspectShow.turn(name, 0), InspectShow.turn(name, 1 / 60))).toBeLessThan(0.6)
				t.expect(between(InspectShow.turn(name, p.Duration - 1 / 60), InspectShow.turn(name, p.Duration))).toBeLessThan(0.6)
			end
		end)
	end)

	t.describe("pose", function()
		t.it("has the hands on their points through the middle, on and off within Engage", function()
			local p = InspectShow.Presets.Rifle
			t.expect(InspectShow.sample("Rifle", SHOW.Engage, HIP, 1).Engage).toBeCloseTo(1, 1e-6)
			t.expect(InspectShow.sample("Rifle", p.Duration / 2, HIP, 1).Engage).toBe(1)
			t.expect(InspectShow.sample("Rifle", p.Duration - SHOW.Engage, HIP, 1).Engage).toBeCloseTo(1, 1e-6)
			local half = InspectShow.sample("Rifle", SHOW.Engage / 2, HIP, 1).Engage
			t.expect(half).toBeGreaterThan(0)
			t.expect(half).toBeLessThan(1)
		end)

		t.it("lets the left hand go and brings it back (a rifle); a pistol is one-handed all the way", function()
			for _, name in { "Rifle", "Long", "Heavy" } do
				local p = InspectShow.Presets[name]
				local low, places = 1, {}
				for index = 0, math.floor(p.Duration * 60) do
					local pose = InspectShow.sample(name, index / 60, HIP, 1)
					t.expect(pose.Left).toBeGreaterThanOrEqual(0)
					t.expect(pose.Left).toBeLessThanOrEqual(1)
					low = math.min(low, pose.Left)
					places[pose.LeftAt] = true
				end
				t.expect(low).toBeLessThan(0.05) -- off the gun for the turn
				t.expect(InspectShow.sample(name, p.Beats.LeftLook, HIP, 1).Left).toBeCloseTo(1, 1e-6)
				t.expect(InspectShow.sample(name, p.Beats.RightLook, HIP, 1).Left).toBeCloseTo(1, 1e-6)
				t.expect(InspectShow.sample(name, 0, HIP, 1).LeftAt).toBe("Support")
				t.expect(InspectShow.sample(name, p.Beats.RightLook, HIP, 1).LeftAt).toBe("Under")
				t.expect(InspectShow.sample(name, p.Duration, HIP, 1).LeftAt).toBe("Support")
				t.expect(places.Support).toBe(true)
				t.expect(places.Under).toBe(true)
			end
			local pistol = InspectShow.Presets.Pistol
			for index = 0, math.floor(pistol.Duration * 60) do
				local pose = InspectShow.sample("Pistol", index / 60, HIP, 1)
				t.expect(pose.Left).toBe(0)
				t.expect(pose.LeftAt).toBe("Free")
			end
		end)

		t.it("spins only the pistol: one full forward turn between its Spin and Catch beats", function()
			for _, name in { "Rifle", "Long", "Heavy" } do
				local p = InspectShow.Presets[name]
				for index = 0, 20 do
					t.expect(InspectShow.sample(name, p.Duration * index / 20, HIP, 1).Spin).toBe(0)
				end
			end
			local p = InspectShow.Presets.Pistol
			t.expect(InspectShow.sample("Pistol", p.Beats.Spin, HIP, 1).Spin).toBeCloseTo(0, 1e-6)
			t.expect(InspectShow.sample("Pistol", p.Beats.Catch, HIP, 1).Spin).toBeCloseTo(360, 1e-6)
			local last = 0
			for index = 0, 60 do
				local at = p.Beats.Spin + (p.Beats.Catch - p.Beats.Spin) * index / 60
				local spin = InspectShow.sample("Pistol", at, HIP, 1).Spin
				t.expect(spin).toBeGreaterThanOrEqual(last - 1e-6) -- never backwards
				last = spin
			end
			t.expect(small(InspectShow.spinTurn(0))).toBe(0)
			t.expect(InspectShow.spinTurn(90).LookVector.Y).toBeCloseTo(-1, 1e-5) -- forward: the muzzle goes down first
		end)

		t.it("sways a little while it is held, and only then", function()
			local at = InspectShow.Presets.Rifle.Beats.LeftLook
			local still = InspectShow.sample("Rifle", at, HIP, 1)
			t.expect(between(still.Rotation, InspectShow.sample("Rifle", at, HIP, 1, 0, 3).Rotation)).toBeLessThan(1e-4)
			local most = 0
			for index = 0, 120 do
				local held = InspectShow.sample("Rifle", at, HIP, 1, 1, index / 12)
				most = math.max(most, between(still.Rotation, held.Rotation))
				t.expect((held.C - still.C).Magnitude).toBeLessThan(1e-6) -- the sway turns the gun, it does not carry it off
			end
			local hold = SHOW.Hold
			t.expect(most).toBeGreaterThan(1)
			t.expect(most).toBeLessThanOrEqual(hold.SwayYaw + hold.SwayTilt + hold.SwayTip + 1e-3)
			-- half held: half the sway
			local half = between(still.Rotation, InspectShow.sample("Rifle", at, HIP, 1, 0.5, 1.7).Rotation)
			local full = between(still.Rotation, InspectShow.sample("Rifle", at, HIP, 1, 1, 1.7).Rotation)
			t.expect(half).toBeLessThan(full)
		end)

		t.it("racks the pump only for a pump gun, only in its window before the right look", function()
			local p = InspectShow.Presets.Rifle
			local pump = SHOW.Pump
			local from = p.Beats.RightLook - pump.Before
			t.expect(InspectShow.sample("Rifle", from + pump.Time / 2, HIP, 1, 0, 0, true).Pump).toBeCloseTo(pump.Travel, 1e-6)
			t.expect(InspectShow.sample("Rifle", from + pump.Time / 2, HIP, 1, 0, 0, false).Pump).toBe(0)
			t.expect(InspectShow.sample("Rifle", from + pump.Time / 2, HIP, 1).Pump).toBe(0)
			t.expect(InspectShow.sample("Rifle", from - 0.01, HIP, 1, 0, 0, true).Pump).toBe(0)
			t.expect(InspectShow.sample("Rifle", from + pump.Time + 0.01, HIP, 1, 0, 0, true).Pump).toBe(0)
			-- the caller asks for it only for a pump gun (Showcase.Guns.<id>.Pump): the shotgun alone
			for id, gun in SHOW.Guns :: { [string]: any } do
				t.expect(gun.Pump == true).toBe(id == "InkShotgun")
			end
		end)

		t.it("scales the gun-up positions with the field of view, never the hip hold", function()
			local at = InspectShow.Presets.Rifle.Beats.LeftLook
			local key = InspectShow.Presets.Rifle.Keys[3].C :: Vector3
			t.expect((InspectShow.sample("Rifle", at, HIP, 1).C - key).Magnitude).toBeLessThan(1e-4)
			t.expect((InspectShow.sample("Rifle", at, HIP, 0.8).C - key * 0.8).Magnitude).toBeLessThan(1e-4)
			t.expect((InspectShow.sample("Rifle", 0, HIP, 0.8).C - HIP).Magnitude).toBeLessThan(1e-4)
			local other = Vector3.new(0.4, -0.9, -1.5)
			t.expect((InspectShow.sample("Rifle", 0, other, 1).C - other).Magnitude).toBeLessThan(1e-4)
			t.expect((InspectShow.sample("Rifle", at, other, 1).C - key).Magnitude).toBeLessThan(1e-4) -- a key is a key
		end)
	end)

	t.describe("third person", function()
		t.it("raises the gun to the chest hold and lowers it again: the weight goes 0, 1, 0", function()
			for _, name in NAMES do
				local p = InspectShow.Presets[name]
				local w0 = InspectShow.third(name, 0, "InkAK")
				t.expect(w0).toBe(0)
				local wEnd, gunEnd, leftEnd = InspectShow.third(name, p.Duration, "InkAK")
				t.expect(wEnd).toBe(0)
				t.expect(gunEnd).toBe(CFrame.identity)
				t.expect(leftEnd).toBe(0)
				t.expect((InspectShow.third(name, p.Duration / 2, "InkAK"))).toBe(1)
				t.expect((InspectShow.third(name, SHOW.Chest.In, "InkAK"))).toBeCloseTo(1, 1e-6)
				local last = 0
				for index = 0, 30 do
					local w = InspectShow.third(name, SHOW.Chest.In * index / 30, "InkAK")
					t.expect(w).toBeGreaterThanOrEqual(last - 1e-9) -- up without a dip
					t.expect(w).toBeLessThanOrEqual(1)
					last = w
				end
			end
		end)

		t.it("turns the gun in its Grip frame about the barrel's own axes, without moving it", function()
			local barrel = InspectShow.barrel("InkAK")
			local life = SHOW.Life.Tip + SHOW.Life.Tilt + SHOW.Life.Yaw
			for _, name in NAMES do
				local p = InspectShow.Presets[name]
				for index = 1, 23 do
					local at = p.Duration * index / 24
					local weight, gun, left = InspectShow.third(name, at, "InkAK")
					t.expect(weight).toBeGreaterThan(0)
					t.expect(gun.Position.Magnitude).toBeLessThan(1e-5)
					t.expect(left).toBeGreaterThanOrEqual(0)
					t.expect(left).toBeLessThanOrEqual(1)
					-- the same turn the first person plays, less the little drift only the first person has
					local inBarrel = barrel:Inverse() * gun * barrel
					t.expect(between(inBarrel, InspectShow.turn(name, at))).toBeLessThanOrEqual(life + 0.01)
					-- a gun with no measured barrel turns about its Grip's own axes
					local _, plain = InspectShow.third(name, at, "NoSuchGun")
					t.expect(between(plain, inBarrel)).toBeLessThan(1e-3)
				end
			end
			for index = 0, 20 do
				local _, _, left = InspectShow.third("Pistol", InspectShow.Presets.Pistol.Duration * index / 20, "InkPistol")
				t.expect(left).toBe(0)
			end
		end)

		t.it("knows each arsenal gun's barrel line", function()
			local yaw = ShotVfxConfig.MuzzleShot.GunYaw
			t.expect(InspectShow.GunYaw).toBe(yaw)
			for id in ShotVfxConfig.MuzzleShot.Tips :: { [string]: Vector3 } do
				t.expect(between(InspectShow.barrel(id), CFrame.Angles(0, yaw, 0))).toBeLessThan(1e-4)
				t.expect(math.abs(InspectShow.barrelSide(id))).toBeLessThan(1)
			end
			t.expect(InspectShow.barrel("NoSuchGun")).toBe(CFrame.identity)
			t.expect(InspectShow.barrel(nil)).toBe(CFrame.identity)
			t.expect(InspectShow.barrelSide("NoSuchGun")).toBe(0)
			t.expect(InspectShow.barrelSide(nil)).toBe(0)
		end)
	end)

	t.describe("which inspect a gun plays", function()
		local module = ReplicatedStorage.Shared.Config.InspectConfig

		-- Runs `body` with InspectConfig's Style attribute set to `value`, then puts the attribute back.
		local function withStyle(value: any, body: () -> ())
			local before = module:GetAttribute("Style")
			module:SetAttribute("Style", value)
			local ok, problem = pcall(body)
			module:SetAttribute("Style", before)
			if not ok then
				error(problem, 0)
			end
		end

		t.it("gives every gun in Showcase.Guns its preset, and any other gun the default", function()
			withStyle("Showcase", function()
				t.expect(InspectShow.style()).toBe("Showcase")
				t.expect(InspectShow.presetFor("InkAK")).toBe("Rifle")
				t.expect(InspectShow.presetFor("InkBurstRifle")).toBe("Rifle")
				t.expect(InspectShow.presetFor("InkShotgun")).toBe("Rifle")
				t.expect(InspectShow.presetFor("InkSniper")).toBe("Long")
				t.expect(InspectShow.presetFor("InkRPG")).toBe("Heavy")
				t.expect(InspectShow.presetFor("InkPistol")).toBe("Pistol")
				t.expect(InspectShow.presetFor("NoSuchGun")).toBe(SHOW.DefaultPreset)
				t.expect(InspectShow.presetFor(nil)).toBe(SHOW.DefaultPreset)
				t.expect(InspectShow.Presets[SHOW.DefaultPreset]).never.toBeNil()
				for id, gun in SHOW.Guns :: { [string]: any } do
					t.expect(InspectShow.Presets[gun.Preset]).never.toBeNil()
					t.expect(InspectShow.presetFor(id)).toBe(gun.Preset)
				end
			end)
		end)

		t.it("switches with InspectConfig's Style attribute: Classic plays the old 3 s motion (no preset)", function()
			withStyle("Classic", function()
				t.expect(InspectShow.style()).toBe("Classic")
				t.expect(InspectShow.presetFor("InkAK")).toBeNil()
				t.expect(InspectShow.presetFor("InkPistol")).toBeNil()
			end)
			withStyle("Showcase", function()
				t.expect(InspectShow.style()).toBe("Showcase")
				t.expect(InspectShow.presetFor("InkAK")).toBe("Rifle")
			end)
			withStyle("SomethingElse", function() -- not a style: the config's own
				t.expect(InspectShow.style()).toBe(InspectConfig.Style)
			end)
			withStyle(nil, function()
				t.expect(InspectShow.style()).toBe(InspectConfig.Style)
			end)
			t.expect(InspectConfig.Style).toBe("Showcase") -- the shipped default (the user's "Build with recommended picks")
		end)

		t.it("falls back to the Classic numbers without a preset", function()
			t.expect(InspectShow.duration(nil)).toBe(InspectConfig.Duration)
			t.expect(InspectShow.duration("NoSuchPreset")).toBe(InspectConfig.Duration)
			t.expect(InspectShow.cameraUntil(nil)).toBe(InspectConfig.Beats.Return)
			t.expect(InspectShow.holdFrom(nil)).toBe(math.huge) -- the Classic inspect has no hold
			local clicks = InspectShow.clicks(nil)
			t.expect(#clicks).toBe(2)
			t.expect(clicks[1]).toEqual({ Beat = "Flip", At = InspectConfig.Beats.Flip })
			t.expect(clicks[2]).toEqual({ Beat = "Settle", At = InspectConfig.Beats.Settle })
		end)
	end)
end

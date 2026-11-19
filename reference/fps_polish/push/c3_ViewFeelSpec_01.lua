local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "ViewFeel.spec"
if 1 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 1 then return "ViewFeel.spec: piece 1 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[			local state = ViewFeel.new()
			steps(state, input({ Velocity = RUNNING, Solver = false }), 1.5)
			t.expect(state.Run).toBeGreaterThan(0.99)
			t.expect(state.Out.Carry).toBe(0)
			t.expect(degrees(state.Out.Turn)).toBeLessThan(15)
			t.expect(state.Out.Offset.Magnitude).toBeLessThan(0.3)
		end)

		t.it("the trigger brings it up at once: FireSnap of it is left on that very frame, nothing a tenth of a second later", function()
			if not ViewFeel.part("Carry") then
				return
			end
			local state = ViewFeel.new()
			steps(state, input({ Velocity = RUNNING }), 1.5)
			local firing = input({ Velocity = RUNNING, TriggerDown = true })
			ViewFeel.step(state, firing)
			t.expect(state.Run).toBeLessThanOrEqual(CARRY.FireSnap)
			steps(state, firing, 0.1)
			t.expect(state.Run).toBeLessThan(0.03)
			steps(state, firing, 2)
			t.expect(state.Run).toBe(0) -- held: it stays up, at a run or not
			-- let go without a shot: down again after Delay
			local running = input({ Velocity = RUNNING })
			steps(state, running, CARRY.Delay - 2 / 60)
			t.expect(state.Run).toBe(0)
			steps(state, running, 0.5)
			t.expect(state.Run).toBeGreaterThan(0.9)
		end)

		t.it("a round, a held aim, the sights, a reload, an inspect and slowing down all keep or bring the gun up", function()
			if not ViewFeel.part("Carry") then
				return
			end
			local running = input({ Velocity = RUNNING })
			-- a round holds it up for FireHold, then Delay
			local shot = ViewFeel.new()
			steps(shot, running, 1.5)
			ViewFeel.shot(shot, nil)
			steps(shot, running, 0.15)
			t.expect(shot.Run).toBeLessThan(0.02)
			steps(shot, running, CARRY.FireHold + CARRY.Delay - 0.15 - 3 / 60)
			t.expect(shot.Run).toBeLessThan(0.02)
			steps(shot, running, 0.5)
			t.expect(shot.Run).toBeGreaterThan(0.9)
			for _, hold in { { Aiming = 1 }, { Zoom = 1 }, { Reloading = true }, { Calm = true } } do
				local state = ViewFeel.new()
				local held: { [string]: any } = { Velocity = RUNNING }
				for key, value in hold :: any do
					held[key] = value
				end
				steps(state, input(held), 2)
				t.expect(state.Run).toBe(0)
			end
			-- slowing under Leave of the top speed ends it within 0.15 s
			local slow = ViewFeel.new()
			steps(slow, running, 1.5)
			steps(slow, input({ Velocity = RUNNING * (CARRY.Leave - 0.05) }), 0.15)
			t.expect(slow.Run).toBeLessThan(0.05)
			-- between Leave and From it neither starts nor ends
			local between = ViewFeel.new()
			steps(between, input({ Velocity = RUNNING * ((CARRY.Leave + CARRY.From) / 2) }), 2)
			t.expect(between.Run).toBe(0)
		end)
	end)

	t.describe("smoothness (240 Hz)", function()
		t.it("a steady run in the carry: the gun pumps with the stride, never faster than its limits, and never jolts", function()
			if not (ViewFeel.part("Carry") and ViewFeel.part("Run")) then
				return
			end
			local state = ViewFeel.new()
			local running = input({ Dt = 1 / 240, Velocity = RUNNING, Stride = false, StrideK = false })
			steps(state, running, 2) -- into the carry, the bob at full strength
			local m = measure(state, running, 3)
			print(string.format("[ViewFeel] carry at a run: moves up to %.2f studs/s (step %.3f), turns up to %.1f deg/s (step %.2f)", m.Move, m.MoveStep, m.Turn, m.TurnStep))
			t.expect(m.Move).toBeGreaterThan(0.8) -- it really pumps
			t.expect(m.Move).toBeLessThan(2.6)
			t.expect(m.Turn).toBeLessThan(75)
			t.expect(m.MoveStep).toBeLessThan(0.2)
			t.expect(m.TurnStep).toBeLessThan(5)
		end)

		t.it("going down into the carry and walking at the hip stay inside their limits", function()
			if not (ViewFeel.part("Carry") and ViewFeel.part("Run")) then
				return
			end
			local state = ViewFeel.new()
			local running = input({ Dt = 1 / 240, Velocity = RUNNING, Stride = false, StrideK = false })
			local m = measure(state, running, 1.2)
			print(string.format("[ViewFeel] into the carry: moves up to %.2f studs/s (step %.3f), turns up to %.0f deg/s (step %.1f)", m.Move, m.MoveStep, m.Turn, m.TurnStep))
			t.expect(m.Turn).toBeLessThan(430) -- 64 degrees in about a quarter of a second
			t.expect(m.TurnStep).toBeLessThan(95)
			t.expect(m.Move).toBeLessThan(6)
			t.expect(m.MoveStep).toBeLessThan(1.2)
			-- at the hip (firing on the move): a small stride swing
			local hip = ViewFeel.new()
			local walking = input({ Dt = 1 / 240, Velocity = RUNNING, Aiming = 1, Stride = false, StrideK = false })
			steps(hip, walking, 1)
			local w = measure(hip, walking, 3)
			print(string.format("[ViewFeel] hip at a run: moves up to %.2f studs/s (step %.3f), turns up to %.1f deg/s (step %.2f)", w.Move, w.MoveStep, w.Turn, w.TurnStep))
			t.expect(w.Move).toBeGreaterThan(0.2)
			t.expect(w.Move).toBeLessThan(1)
			t.expect(w.Turn).toBeLessThan(30)
			t.expect(w.MoveStep).toBeLessThan(0.08)
			t.expect(w.TurnStep).toBeLessThan(2.5)
		end)
	end)

	t.describe("a round's kick", function()
		for _, id in GUNS do
			t.it(id .. ": back and up by its own numbers on a 60 Hz screen, home by itself, exactly at rest after", function()
				if not ViewFeel.part("Fire") then
					return
				end
				local profile = Recoil.get(id) :: any
				local kick = Recoil.shot(profile, { Seed = 11, Charge = 1 })
				local state = ViewFeel.new()
				local still = input()
				ViewFeel.step(state, still)
				ViewFeel.shot(state, kick)
				local back, rise, homeAt = 0, 0, nil :: number?
				steps(state, still, 1.5, function(out, index)
					back = math.max(back, state.KickMove.Z)
					rise = math.max(rise, state.KickTurn.X)
					if homeAt == nil and index > 2 and state.KickMove.Z < 0.1 * back then
						homeAt = index / 60
					end
				end)
				print(string.format("[ViewFeel] %s kick: back %.3f of %.3f studs, rise %.1f of %.1f deg, 90 %% home at %.2f s", id, back, kick.Back, math.deg(rise), math.deg(kick.Rise), homeAt or -1))
				t.expect(back).toBeGreaterThan(kick.Back * 0.7) -- the peak falls between two frames: most of it shows
				t.expect(back).toBeLessThanOrEqual(kick.Back * 1.03)
				t.expect(rise).toBeGreaterThan(kick.Rise * 0.7)
				t.expect(rise).toBeLessThanOrEqual(kick.Rise * 1.03)
				t.expect(homeAt).never.toBeNil()
				t.expect(homeAt :: number).toBeLessThan(6.5 / profile.GunOmega + 0.06)
				t.expect(state.KickMove).toBe(Vector3.zero)
				t.expect(state.KickTurn).toBe(Vector3.zero)
			end)
		end

		t.it("pulls the gun back along its barrel and tips the muzzle up; the side kick goes the way its sign says", function()
			if not ViewFeel.part("Fire") then
				return
			end
			local state = ViewFeel.new()
			local still = input()
			ViewFeel.step(state, still)
			local kick = table.clone(Recoil.shot(Recoil.get("InkShotgun") :: any, nil)) :: any
			kick.Side = math.rad(2)
			ViewFeel.shot(state, kick)
			steps(state, still, 3 / 60)
			local out = state.Out
			t.expect(out.Offset.Z).toBeGreaterThan(0.1) -- toward the eye
			local tip = out.Turn:VectorToWorldSpace(Vector3.new(0, 0, -2))
			t.expect(tip.Y).toBeGreaterThan(0.05) -- muzzle up
			t.expect(tip.X).toBeGreaterThan(0.01) -- Side + = muzzle to the right
]==]
if #piece ~= 7000 or sum(piece) ~= 262067468 then return "ViewFeel.spec: piece 1 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
return "ViewFeel.spec: piece 1 ok (" .. #parts .. " of 4)"

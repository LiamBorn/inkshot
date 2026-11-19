--!strict
-- Splat coin drop (FXController/CoinDrop, gameplay VFX polish 2026-10-07): the burst's launch fan, the
-- sprite spin, the homing steer, the pickup pitch run, and a coin's whole life (burst -> bounce -> hover
-- -> magnet / linger -> collected or faded) on DETACHED instances with a flat test floor and a fixed step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CoinDrop = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController.CoinDrop)

local CFG = FXConfig.CoinDrop
local DT = 1 / 60
local ORIGIN = Vector3.new(0, CFG.OriginLift, 0)

-- The plane y = 0 as the map.
local function flatGround(from: Vector3, to: Vector3): (Vector3?, Vector3?)
	if from.Y >= 0 and to.Y < 0 then
		local t = from.Y / (from.Y - to.Y)
		return from:Lerp(to, t), Vector3.yAxis
	end
	return nil, nil
end

type Collected = { Position: Vector3, Chain: number }
type Landed = { Position: Vector3, Normal: Vector3 }

local function newDrop(ground: CoinDrop.GroundCast?): (CoinDrop.CoinDrop, Folder, { Collected }, { Landed })
	local holder = Instance.new("Folder")
	local collected: { Collected } = {}
	local landed: { Landed } = {}
	local drop = CoinDrop.new({
		Parent = holder,
		Ground = ground,
		Random = Random.new(7),
		OnCollect = function(position: Vector3, chain: number)
			table.insert(collected, { Position = position, Chain = chain })
		end,
		OnLand = function(position: Vector3, normal: Vector3)
			table.insert(landed, { Position = position, Normal = normal })
		end,
	})
	return drop, holder, collected, landed
end

local function splatsIn(holder: Instance): { BasePart }
	local list = {}
	for _, child in holder:GetChildren() do
		if child.Name == "CoinSplat" and child:IsA("BasePart") then
			table.insert(list, child)
		end
	end
	return list
end

local function run(drop: CoinDrop.CoinDrop, seconds: number, target: Vector3?)
	for _ = 1, math.floor(seconds / DT + 0.5) do
		drop:Step(DT, target)
	end
end

local function horizontal(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

return function(t: TestKit.Context)
	t.describe("CoinDrop helpers", function()
		t.it("one piece per coin a splat pays, capped", function()
			t.expect(CoinDrop.pieces(ProgressionConfig.Currency.PerSplat)).toBe(
				math.clamp(math.floor(ProgressionConfig.Currency.PerSplat / CFG.CoinsPerPiece + 0.5), 1, CFG.MaxPieces)
			)
			-- (2026-10-08, user request: "add more coins") CoinsPerPiece 0.5: two pieces per coin earned
			t.expect(CFG.CoinsPerPiece).toBe(0.5)
			t.expect(CoinDrop.pieces(5)).toBe(10)
			t.expect(CoinDrop.pieces(3)).toBe(6)
			t.expect(CoinDrop.pieces(0)).toBe(0)
			t.expect(CoinDrop.pieces(-3)).toBe(0)
			t.expect(CoinDrop.pieces(0 / 0)).toBe(0)
			t.expect(CoinDrop.pieces(10000)).toBe(CFG.MaxPieces)
		end)

		t.it("the burst fans the coins out at even angles around the body, up and out", function()
			local count = 5
			local slot = 2 * math.pi / count
			local previous: number? = nil
			for index = 1, count do
				local v = CoinDrop.launchVelocity(index, count, 0, 0.5, 0.5, 0.5)
				local angle = math.atan2(v.Z, v.X) % (2 * math.pi)
				t.expect(angle).toBeCloseTo((index - 1) * slot, 1e-6)
				t.expect(v.Y).toBeCloseTo((CFG.Launch.Up[1] + CFG.Launch.Up[2]) / 2, 1e-6)
				t.expect(horizontal(v).Magnitude).toBeCloseTo((CFG.Launch.Out[1] + CFG.Launch.Out[2]) / 2, 1e-6)
				if previous then
					t.expect(angle).toBeGreaterThan(previous)
				end
				previous = angle
			end
			-- the extremes of the random picks stay inside the configured ranges and the coin's slot
			local low = CoinDrop.launchVelocity(1, count, 0, 0, 0, 0)
			local high = CoinDrop.launchVelocity(1, count, 0, 1, 1, 1)
			t.expect(low.Y).toBeCloseTo(CFG.Launch.Up[1], 1e-6)
			t.expect(high.Y).toBeCloseTo(CFG.Launch.Up[2], 1e-6)
			t.expect(horizontal(low).Magnitude).toBeCloseTo(CFG.Launch.Out[1], 1e-6)
			t.expect(horizontal(high).Magnitude).toBeCloseTo(CFG.Launch.Out[2], 1e-6)
			t.expect(math.abs(math.atan2(high.Z, high.X))).toBeLessThanOrEqual(CFG.Launch.Jitter * slot + 1e-6)
		end)

		t.it("the sprite turns: full width face-on, a sliver edge-on, the back half tinted", function()
			local width, back = CoinDrop.spinWidth(0)
			t.expect(width).toBeCloseTo(1, 1e-6)
			t.expect(back).toBe(false)
			width = CoinDrop.spinWidth(0.25)
			t.expect(width).toBeCloseTo(CFG.Spin.MinWidth, 1e-6)
			width, back = CoinDrop.spinWidth(0.5)
			t.expect(width).toBeCloseTo(1, 1e-6)
			t.expect(back).toBe(true)
		end)

		t.it("homing turns the velocity toward the target at the given speed", function()
			local v = Vector3.new(0, 9, 0)
			for _ = 1, 60 do
				v = CoinDrop.homeVelocity(Vector3.zero, v, Vector3.new(10, 0, 0), 50, DT, CFG.Home.Turn)
			end
			t.expect(v.Unit:Dot(Vector3.xAxis)).toBeGreaterThan(0.99)
			t.expect(v.Magnitude).toBeCloseTo(50, 0.5)
			t.expect(CoinDrop.homeVelocity(Vector3.zero, v, Vector3.zero, 50, DT, 12)).toBe(v)
		end)

		t.it("each coin of a quick run ticks higher, up to the cap", function()
			t.expect(CoinDrop.chainPitch(1)).toBe(1)
			t.expect(CoinDrop.chainPitch(2)).toBeCloseTo(1 + CFG.Sound.PitchStep, 1e-9)
			t.expect(CoinDrop.chainPitch(3)).toBeGreaterThan(CoinDrop.chainPitch(2))
			t.expect(CoinDrop.chainPitch(1000)).toBe(CFG.Sound.PitchMax)
			t.expect(CoinDrop.chainPitch(0)).toBe(1)
		end)
	end)

	t.describe("CoinDrop life cycle", function()
		t.it("bursts the coins out of the body: a flare, then staggered launches in arcs with trails", function()
			local drop, holder = newDrop(flatGround)
			t.expect(drop:Spawn(ORIGIN, 5, 0)).toBe(5)
			local state = drop:GetState()
			t.expect(state.Live).toBe(5)
			t.expect(state.Waiting).toBe(5)
			t.expect(state.Bursts).toBe(1)
			-- client-only sprites: nothing to collide with, query or touch
			for _, d in holder:GetDescendants() do
				if d:IsA("BasePart") then
					t.expect(d.Anchored).toBe(true)
					t.expect(d.CanCollide).toBe(false)
					t.expect(d.CanQuery).toBe(false)
					t.expect(d.CanTouch).toBe(false)
				end
			end
			drop:Step(DT, nil)
			state = drop:GetState()
			t.expect(state.Flying).toBe(1) -- the first one leaves at once, the rest one by one
			run(drop, CFG.Launch.Stagger * 5, nil)
			state = drop:GetState()
			t.expect(state.Flying).toBe(5)
			local trails = 0
			for _, d in holder:GetDescendants() do
				if d:IsA("Trail") and d.Enabled then
					trails += 1
				end
			end
			t.expect(trails).toBe(5)
			-- they climb first
			for _, coin in drop:GetCoins() do
				t.expect(coin.Position.Y).toBeGreaterThan(ORIGIN.Y)
			end
			holder:Destroy()
		end)

		t.it("lands, bounces and settles into a hover around the body; the flare is gone", function()
			local drop, holder = newDrop(flatGround)
			drop:Spawn(ORIGIN, 5, 0)
			run(drop, 2.5, nil)
			local state = drop:GetState()
			t.expect(state.Resting).toBe(5)
			t.expect(state.Bursts).toBe(0)
			local angles: { number } = {}
			for _, coin in drop:GetCoins() do
				t.expect(math.abs(coin.Position.Y - CFG.RestHeight)).toBeLessThan(CFG.Bob.Amplitude + 0.05)
				local spread = horizontal(coin.Position).Magnitude
				t.expect(spread).toBeGreaterThan(1.5)
				t.expect(spread).toBeLessThan(CFG.Launch.Out[2] * 1.6)
				table.insert(angles, math.atan2(coin.Position.Z, coin.Position.X))
			end
			-- all around the body, not in a clump
			table.sort(angles)
			local widest = angles[1] + 2 * math.pi - angles[#angles]
			for i = 2, #angles do
				widest = math.max(widest, angles[i] - angles[i - 1])
			end
			t.expect(widest).toBeLessThan(math.pi)
			-- resting coins drop their trails
			for _, d in holder:GetDescendants() do
				if d:IsA("Trail") then
					t.expect(d.Enabled).toBe(false)
				end
			end
			holder:Destroy()
		end)

		t.it("the killer coming near pulls every coin in, one after the other, ticking higher", function()
			local drop, holder, collected = newDrop(flatGround)
			drop:Spawn(ORIGIN, 5, 0)
			run(drop, 2, Vector3.new(60, 2.5, 0)) -- too far: they wait
			t.expect(drop:GetState().Resting).toBe(5)
			local target = Vector3.new(2, 2.5, 0) -- every coin within MagnetRadius
			run(drop, 0.15, target)
			t.expect(drop:GetState().Homing).toBe(5)
			local pops = 0
			for _ = 1, math.floor((CFG.Home.MaxTime + 0.5) / DT) do
				drop:Step(DT, target)
				for _, child in holder:GetChildren() do
					if child.Name == "CoinPop" then
						pops = math.max(pops, 1)
						t.expect((child :: BasePart).Position).toBe(target) -- the pickup flash sits on the body
					end
				end
			end
			t.expect(pops).toBe(1)
			local state = drop:GetState()
			t.expect(state.Live).toBe(0)
			t.expect(state.Collected).toBe(5)
			t.expect(#collected).toBe(5)
			for index, entry in collected do
				t.expect(entry.Chain).toBe(index)
				t.expect(entry.Position).toBe(target)
			end
			t.expect(#holder:GetChildren()).toBe(0)
			holder:Destroy()
		end)

		t.it("flies the coins in by the shortest way: each one arrives well before MaxTime", function()
			local drop, holder = newDrop(flatGround)
			drop:Spawn(ORIGIN, 1, 0)
			run(drop, 2, nil)
			local target = Vector3.new(4, 3, 3)
			local elapsed = 0
			while drop:GetState().Live > 0 and elapsed < 3 do
				drop:Step(DT, target)
				elapsed += DT
			end
			t.expect(drop:GetState().Collected).toBe(1)
			t.expect(elapsed).toBeLessThan(CFG.Home.MaxTime)
			holder:Destroy()
		end)

		t.it("does not pull coins out of the burst before PickupDelay", function()
			local drop, holder = newDrop(flatGround)
			drop:Spawn(ORIGIN, 3, 0)
			run(drop, CFG.PickupDelay * 0.5, ORIGIN)
			t.expect(drop:GetState().Homing).toBe(0)
			run(drop, CFG.PickupDelay, ORIGIN)
			t.expect(drop:GetState().Homing + drop:GetState().Collected).toBe(3)
			holder:Destroy()
		end)

		t.it("unfetched coins fly in by themselves after Linger, or fade with no killer to fly to", function()
			local far = Vector3.new(CFG.MagnetRadius + 30, 2.5, 0)
			local drop, holder = newDrop(flatGround)
			drop:Spawn(ORIGIN, 4, 0)
			run(drop, CFG.Linger - 0.2, far)
			t.expect(drop:GetState().Resting).toBe(4)
			run(drop, 2.5, far)
			t.expect(drop:GetState().Collected).toBe(4)
			holder:Destroy()

			local drop2, holder2 = newDrop(flatGround)
			drop2:Spawn(ORIGIN, 4, 0)
			run(drop2, CFG.Linger + CFG.FadeTime + 0.3, nil)
			local state = drop2:GetState()
			t.expect(state.Live).toBe(0)
			t.expect(state.Faded).toBe(4)
			t.expect(state.Collected).toBe(0)
			t.expect(#holder2:GetChildren()).toBe(0)
			holder2:Destroy()
		end)

		t.it("a killer who dies mid-flight leaves the coins to fade", function()
			local drop, holder = newDrop(flatGround)
			drop:Spawn(ORIGIN, 3, 0)
			run(drop, 1.5, nil)
			run(drop, 0.12, Vector3.new(0, 2.5, 0)) -- pulled in, still on the way
			t.expect(drop:GetState().Homing).toBe(3)
			run(drop, CFG.FadeTime + 0.2, nil)
			t.expect(drop:GetState().Homing).toBe(0)
			t.expect(drop:GetState().Faded).toBeGreaterThan(0)
			holder:Destroy()
		end)

		-- (2026-10-08, user request: "coins that splat on the ground")
		t.it("each coin's first landing splats gold flat on the ground, once; the splats pop in, hold and fade", function()
			local drop, holder, _, landed = newDrop(flatGround)
			drop:Spawn(ORIGIN, 5, 0)
			run(drop, 0.3, nil)
			t.expect(drop:GetState().Splats).toBe(0) -- still in the air
			run(drop, 1.7, nil) -- landed and bounced
			t.expect(drop:GetState().Splats).toBe(5)
			t.expect(#landed).toBe(5)
			local splats = splatsIn(holder)
			t.expect(#splats).toBe(5)
			for index, part in splats do
				local decal = part:FindFirstChildOfClass("Decal")
				t.expect(decal ~= nil).toBe(true)
				t.expect((decal :: Decal).Texture).toBe(CFG.Splat.Image)
				t.expect((decal :: Decal).Face).toBe(Enum.NormalId.Top)
				t.expect(part.CFrame.UpVector:Dot(Vector3.yAxis)).toBeGreaterThan(0.999) -- flat on the floor
				t.expect(part.Position.Y).toBeCloseTo(CFG.Splat.Lift, 1e-3)
				t.expect(part.Size.X).toBeGreaterThanOrEqual(CFG.Splat.Size[1] * 0.85)
				t.expect(part.Size.X).toBeLessThanOrEqual(CFG.Splat.Size[2] * 1.15)
				t.expect(part.CanCollide).toBe(false)
				t.expect(part.CanQuery).toBe(false)
				t.expect(part.CanTouch).toBe(false)
				t.expect(landed[index].Normal).toBe(Vector3.yAxis)
				t.expect(landed[index].Position.Y).toBeCloseTo(0, 1e-3)
			end
			-- a splat is under the coin that made it, not at the burst
			local near = 0
			for _, coin in drop:GetCoins() do
				for _, part in splats do
					if Vector3.new(part.Position.X - coin.Position.X, 0, part.Position.Z - coin.Position.Z).Magnitude < 4 then
						near += 1
						break
					end
				end
			end
			t.expect(near).toBe(5)
			run(drop, CFG.Splat.Grow + CFG.Splat.Hold + CFG.Splat.Fade, nil)
			t.expect(drop:GetState().Splats).toBe(0)
			t.expect(#splatsIn(holder)).toBe(0)
			t.expect(#landed).toBe(5) -- bounces and the rest never splat again
			holder:Destroy()
		end)

		-- (2026-10-08, user request: "bonus coins for headshot and dominating kills")
		t.it("a splat's bonus pieces leave as a second, higher fountain of bigger coins with their own flare", function()
			local drop, holder = newDrop(flatGround)
			local plain, extra = 10, 6
			t.expect(drop:Spawn(ORIGIN, plain + extra, 0, extra)).toBe(plain + extra)
			t.expect(drop:GetState().Bursts).toBe(2)
			local leave = CoinDrop.bonusDelay(plain)
			t.expect(leave).toBeCloseTo(plain * CFG.Launch.Stagger + CFG.Launch.Bonus.Delay, 1e-9)
			t.expect(CFG.Launch.Bonus.Delay).toBeGreaterThan(0)
			-- just before it leaves: the ordinary pieces are all out, the bonus ones wait, their flare is hidden
			run(drop, leave - 0.03, nil)
			local waiting = 0
			for _, coin in drop:GetCoins() do
				if coin.Bonus then
					if coin.Phase == "Waiting" then
						waiting += 1
					end
				else
					t.expect(coin.Phase).toBe("Flying")
				end
			end
			t.expect(waiting).toBe(extra)
			local second = holder:FindFirstChild("CoinBonusBurst")
			t.expect(second ~= nil).toBe(true)
			local flare = (second :: Instance):FindFirstChild("Flare", true) :: ImageLabel
			t.expect(flare.ImageTransparency).toBe(1)
			-- it leaves: the flare pops, the bonus coins fly, drawn bigger
			run(drop, 0.2, nil)
			t.expect(flare.ImageTransparency).toBeLessThan(1)
			local bigger = 0
			local k = CFG.Size / CFG.GlowSize
			for _, d in holder:GetDescendants() do
				if d.Name == "Art" and d:IsA("ImageLabel") and d.Size.Y.Scale > k * 1.1 then
					bigger += 1
				end
			end
			t.expect(bigger).toBe(extra)
			holder:Destroy()
			-- and higher: over the whole flight, the bonus fountain's average top beats the ordinary one's
			local drop2, holder2 = newDrop(flatGround)
			drop2:Spawn(ORIGIN, plain + extra, 0, extra)
			local tops: { number } = {}
			for _ = 1, 120 do
				drop2:Step(DT, nil)
				for index, coin in drop2:GetCoins() do
					tops[index] = math.max(tops[index] or -math.huge, coin.Position.Y)
				end
			end
			local plainTop, bonusTop = 0, 0
			for index, coin in drop2:GetCoins() do
				if coin.Bonus then
					bonusTop += tops[index] / extra
				else
					plainTop += tops[index] / plain
				end
			end
			t.expect(bonusTop).toBeGreaterThan(plainTop + 1)
			holder2:Destroy()
		end)

		t.it("bonus pieces are clamped to the drop and never come without a drop", function()
			local drop, holder = newDrop(flatGround)
			t.expect(drop:Spawn(ORIGIN, 4, 0, 10)).toBe(4) -- all four are bonus pieces
			local bonus = 0
			for _, coin in drop:GetCoins() do
				if coin.Bonus then
					bonus += 1
				end
			end
			t.expect(bonus).toBe(4)
			t.expect(drop:Spawn(ORIGIN, 0, 0, 5)).toBe(0)
			t.expect(drop:Spawn(ORIGIN, 3, 0, 0 / 0)).toBe(3) -- a bad bonus: none
			t.expect(drop:GetState().Bursts).toBe(3) -- 2 for the first drop (with its bonus flare), 1 for the last
			holder:Destroy()
		end)

		t.it("an impact squashes the coin wide and flat, then it springs back", function()
			local wide, flat = CoinDrop.squash(0)
			t.expect(wide).toBeCloseTo(1 + CFG.Squash.Wide, 1e-9)
			t.expect(flat).toBeCloseTo(1 - CFG.Squash.Flat, 1e-9)
			local midWide, midFlat = CoinDrop.squash(CFG.Squash.Time / 2)
			t.expect(midWide).toBeGreaterThan(1)
			t.expect(midWide).toBeLessThan(wide)
			t.expect(midFlat).toBeLessThan(1)
			t.expect(midFlat).toBeGreaterThan(flat)
			for _, age in { CFG.Squash.Time, 10, math.huge, -1, 0 / 0 } do
				local w, f = CoinDrop.squash(age)
				t.expect(w).toBe(1)
				t.expect(f).toBe(1)
			end
			-- on a real landing the coin's art is drawn squashed for a moment
			local drop, holder = newDrop(flatGround)
			drop:Spawn(ORIGIN, 1, 0)
			local squashed = false
			for _ = 1, 120 do
				drop:Step(DT, nil)
				for _, d in holder:GetDescendants() do
					if d.Name == "Art" and d:IsA("ImageLabel") and d.Position.Y.Scale > 0.5 + 1e-3 then
						squashed = true
					end
				end
			end
			t.expect(squashed).toBe(true)
			holder:Destroy()
		end)

		t.it("a splat over the sea (no ground): the coins hover just below the burst", function()
			local drop, holder = newDrop(nil)
			drop:Spawn(ORIGIN, 3, nil)
			run(drop, 2, nil)
			t.expect(drop:GetState().Resting).toBe(3)
			for _, coin in drop:GetCoins() do
				t.expect(math.abs(coin.Position.Y - (ORIGIN.Y - CFG.HoverDrop))).toBeLessThan(CFG.Bob.Amplitude + 0.05)
			end
			t.expect(drop:GetState().Splats).toBe(0) -- nothing to splat on
			holder:Destroy()
		end)

		t.it("coins falling off the map fly in, or fade, instead of falling forever", function()
			local function void(_from: Vector3, _to: Vector3): (Vector3?, Vector3?)
				return nil, nil
			end
			local drop, holder = newDrop(void)
			drop:Spawn(ORIGIN, 2, 0)
			run(drop, 4, nil)
			local state = drop:GetState()
			t.expect(state.Live).toBe(0)
			t.expect(state.Faded).toBe(2)
			holder:Destroy()
		end)

		t.it("walls send coins back", function()
			local function walled(from: Vector3, to: Vector3): (Vector3?, Vector3?)
				if from.X <= 2 and to.X > 2 then
					local t0 = (2 - from.X) / (to.X - from.X)
					return from:Lerp(to, t0), Vector3.new(-1, 0, 0)
				end
				return flatGround(from, to)
			end
			local drop, holder = newDrop(walled)
			drop:Spawn(ORIGIN, 6, 0)
			for _ = 1, 150 do
				drop:Step(DT, nil)
				for _, coin in drop:GetCoins() do
					t.expect(coin.Position.X).toBeLessThan(2 + 1e-3)
				end
			end
			holder:Destroy()
		end)

		t.it("too many coins about: the oldest fly in first; the round's end pulls everything in", function()
			local drop, holder = newDrop(flatGround)
			local target = Vector3.new(CFG.MagnetRadius + 40, 2.5, 0)
			local spawned = 0
			while spawned + CFG.MaxPieces <= CFG.MaxLive do
				spawned += drop:Spawn(ORIGIN, CFG.MaxPieces, 0)
			end
			run(drop, 2.5, target)
			t.expect(drop:GetState().Resting).toBe(spawned)
			drop:Spawn(ORIGIN + Vector3.new(0, 0, 20), CFG.MaxPieces, 0)
			drop:Step(DT, target)
			t.expect(drop:GetState().Homing).toBe(spawned + CFG.MaxPieces - CFG.MaxLive)
			drop:CollectAll()
			run(drop, 0.3, target)
			t.expect(drop:GetState().Resting).toBe(0)
			holder:Destroy()
		end)

		t.it("Clear removes everything; a destroyed drop spawns nothing; bad input spawns nothing", function()
			local drop, holder = newDrop(flatGround)
			drop:Spawn(ORIGIN, 5, 0)
			run(drop, 0.2, nil)
			run(drop, 1.5, nil) -- landed: splats on the ground
			t.expect(drop:GetState().Splats).toBeGreaterThan(0)
			drop:Clear()
			t.expect(drop:GetState().Live).toBe(0)
			t.expect(drop:GetState().Bursts).toBe(0)
			t.expect(drop:GetState().Splats).toBe(0)
			t.expect(#holder:GetChildren()).toBe(0)
			t.expect(drop:Spawn(Vector3.new(0 / 0, 0, 0), 5, 0)).toBe(0)
			t.expect(drop:Spawn(ORIGIN, 0, 0)).toBe(0)
			t.expect(drop:Spawn(ORIGIN, 0 / 0, 0)).toBe(0)
			drop:Destroy()
			t.expect(drop:Spawn(ORIGIN, 5, 0)).toBe(0)
			drop:Step(DT, nil)
			holder:Destroy()
		end)
	end)

	t.describe("CoinDrop config", function()
		t.it("(2026-10-08) a pickup plays the coin pickup cue: a short bright coin on the UI bus", function()
			local cue = (AudioConfig.Cues :: any)[CFG.Sound.Cue]
			t.expect(CFG.Sound.Cue).toBe("CoinPickup")
			t.expect(cue ~= nil).toBe(true)
			t.expect(cue.Bus).toBe("UI")
			t.expect(cue.Loop).toBeNil()
			t.expect(cue.Max).toBeGreaterThanOrEqual(4) -- a quick run of pickups overlaps
			local sample = (AudioConfig.Samples :: any)[cue.Sample]
			t.expect(sample ~= nil).toBe(true)
			t.expect(string.match(sample.Id, "^rbxassetid://%d+$")).toBeTruthy()
			t.expect(CFG.Sound.Volume).toBeGreaterThan(0)
		end)

		t.it("uses the uploaded coin art and fixed-gold particle styles for its recipes", function()
			t.expect(string.match(CFG.Image, "^rbxassetid://%d+$")).toBeTruthy()
			t.expect(string.match(CFG.GlowImage, "^rbxassetid://%d+$")).toBeTruthy()
			t.expect(string.match(CFG.Flare.Image, "^rbxassetid://%d+$")).toBeTruthy()
			local styles = FXConfig.Styles :: any
			local recipes = FXConfig.Recipes :: any
			t.expect(string.match(CFG.Splat.Image, "^rbxassetid://%d+$")).toBeTruthy()
			for _, name in { "CoinBurst", "CoinPickup", "CoinSplat" } do
				local recipe = recipes[name]
				t.expect(recipe).toBeTruthy()
				t.expect(recipe.Critical).toBe(true)
				for _, line in recipe.Lines do
					t.expect(styles[line.Style]).toBeTruthy()
					t.expect(styles[line.Style].FixedColor).toBeTruthy()
				end
			end
		end)
	end)
end

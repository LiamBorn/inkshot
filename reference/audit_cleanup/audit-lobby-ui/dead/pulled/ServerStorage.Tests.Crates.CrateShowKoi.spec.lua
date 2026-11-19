--!strict
-- Koi Crate opening (skin crates build, helper KC, 2026-10-12; build/KOI_CONTRACT.md, reference/skin_crates/PLAN.md
-- §14): CrateShow hands a KoiCrate show to Client.Crates.Styles.Koi. The template is cloned and scaled with its
-- hinges, the lid and latch sit shut at rest, swing to ~1.85 / ~-1.95 rad after Open, shut again after the Slam,
-- every instance is gone after End and none is created after play, Lite builds no Trails or emitters, a late
-- start skips the one-shots already past, a x10 Full show stays within 650 instances, every part is anchored and
-- collision-free, and Default crates never reach the style. Shows play in a non-Archivable Workspace folder,
-- stepped with a manual clock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Crates = StarterPlayer.StarterPlayerScripts.Client.Crates
local CrateShow = require(Crates.CrateShow)
local CrateModels = require(Crates.CrateModels)
local Koi = require(Crates.Styles.Koi)

local KOI = "KoiCrate"
local ORIGIN = Vector3.new(0, 950, 0) -- far above the place
local DT = 1 / 30
local VISUAL = "InkwaveVisual"

local function skinOf(crateId: string, tier: string): (string, string)
	local list = CrateConfig.skinsOf(crateId, tier)
	if #list == 0 then
		list = CrateConfig.skinsOf(crateId, "Legendary")
	end
	return list[1].SkinId, list[1].ItemId
end

local function fakeData(crateId: string, rarities: { string }, place: string?): CrateShow.Data
	local count = #rarities
	local order = CrateMath.dropOrder(count, crateId)
	local layout = CrateMath.layout(count, crateId)
	local items = {}
	for k = 1, count do
		local slot = order[k]
		local skinId, itemId = skinOf(crateId, rarities[k])
		local offset = layout[slot]
		items[k] = {
			Slot = slot,
			SkinId = skinId,
			ItemId = itemId,
			Rarity = rarities[k],
			-- Yaw 0: forward = -Z, right = +X
			Pos = if place == "Pedestal" then nil else ORIGIN + Vector3.new(offset.X, 0, -offset.Z),
			Seed = 700 + k * 17,
			Dupe = false,
			Refund = 0,
		}
	end
	return {
		SessionId = "SpecKoi_" .. crateId .. "_" .. count,
		UserId = 1,
		DisplayName = "Spec",
		CrateId = crateId,
		StartAt = 100,
		Place = place or "Plate",
		Origin = if place == "Pedestal" then nil else ORIGIN,
		Yaw = 0,
		Items = items,
	}
end

local function countClass(root: Instance, className: string): number
	local n = 0
	for _, item in root:GetDescendants() do
		if item:IsA(className) then
			n += 1
		end
	end
	return n
end

local function countNamed(root: Instance, name: string): number
	local n = 0
	for _, item in root:GetDescendants() do
		if item.Name == name then
			n += 1
		end
	end
	return n
end

-- the angle between two unit vectors (radians)
local function angleBetween(a: Vector3, b: Vector3): number
	return math.acos(math.clamp(a:Dot(b), -1, 1))
end

local function part(model: Instance, name: string): BasePart
	return model:FindFirstChild(name, true) :: BasePart
end

return function(t: TestKit.Context)
	local folders: { Instance } = {}
	local function newHolder(): Folder
		local folder = Instance.new("Folder")
		folder.Name = "CrateShowKoiSpec"
		folder.Archivable = false
		folder.Parent = Workspace
		table.insert(folders, folder)
		return folder
	end
	t.afterEach(function()
		for _, folder in folders do
			folder:Destroy()
		end
		table.clear(folders)
	end)

	t.describe("Koi model", function()
		t.it("clones ReplicatedStorage.CrateModels.KoiCrate, scaled, with the lid and latch hinges as their pivots", function()
			local template = ReplicatedStorage:FindFirstChild("CrateModels")
			template = if template ~= nil then template:FindFirstChild(KOI) else nil
			t.expect(template ~= nil and template:IsA("Model")).toBe(true)
			local source = template :: Model
			local sourceLid = source:FindFirstChild("Lid") :: BasePart
			local sourceLatch = source:FindFirstChild("Latch") :: BasePart
			local sourceBody = source:FindFirstChild("Body") :: BasePart
			local scale = CrateMath.scaleOf(KOI, 1)
			t.expect(CrateMath.styleOf(KOI)).toBe("Koi")
			local crate = CrateModels.build(KOI, CrateMath.footprint(KOI, 1))
			t.expect(crate.Built).toBe(false)
			t.expect(#crate.Lid).toBe(1)
			t.expect(#crate.Latch).toBe(1)
			t.expect(crate.Latch[1].Part.Name).toBe("Latch")
			t.expect(crate.Seam ~= nil).toBe(true)
			t.expect(crate.Inner).toBe(crate.Seam) -- a chest's Seam is its glowing inside: no extra part
			t.expect(part(crate.Model, "Body").Size.X).toBeCloseTo(sourceBody.Size.X * scale, 1e-3)
			local pivot = source:GetPivot()
			local lidHinge = pivot:PointToObjectSpace(sourceLid:GetPivot().Position) * scale
			local latchHinge = pivot:PointToObjectSpace(sourceLatch:GetPivot().Position) * scale
			t.expect((crate.LidHinge.Position - lidHinge).Magnitude < 0.01).toBe(true)
			t.expect(crate.LatchHinge ~= nil).toBe(true)
			t.expect(((crate.LatchHinge :: CFrame).Position - latchHinge).Magnitude < 0.01).toBe(true)
			-- the hinges sit where the contract says: the lid's at the back (+Z), the latch's at the front (-Z)
			t.expect(crate.LidHinge.Position.Z > 0).toBe(true)
			t.expect((crate.LatchHinge :: CFrame).Position.Z < 0).toBe(true)
			-- the template itself is untouched
			t.expect(sourceBody.Size.X).toBeCloseTo(8.26, 0.01)
			t.expect(source:GetScale()).toBeCloseTo(1, 1e-6)
			crate.Model:Destroy()
			-- Default placeholders: no latch, the lid's hinge = its pivot (nothing changes for them)
			local none = Instance.new("Folder")
			local street = CrateModels.build("StreetPaint", 3.4, none)
			t.expect(#street.Latch).toBe(0)
			t.expect(street.LatchHinge).toBeNil()
			t.expect((street.LidHinge.Position - street.LidRest.Position).Magnitude < 1e-6).toBe(true)
			street.Model:Destroy()
			none:Destroy()
		end)
	end)

	t.describe("Koi timeline", function()
		t.it("rests shut, swings open to ~1.85 / ~-1.95 rad, slams shut, sinks and cleans every instance", function()
			local parent = newHolder()
			local data = fakeData(KOI, { "Legendary" })
			local clock = data.StartAt - 0.05
			local opened: { number } = {}
			local ended = 0
			local handle = CrateShow.play(data, {
				Folder = parent,
				IsOpener = true,
				Lod = "Full",
				Clock = function(): number
					return clock
				end,
				OnOpen = function(best: number)
					table.insert(opened, best)
				end,
				OnEnd = function()
					ended += 1
				end,
				Camera = function(): Vector3?
					return ORIGIN + Vector3.new(3, 4, 2)
				end,
				OpenerPosition = function(): Vector3?
					return ORIGIN + Vector3.new(0, 3.4, 0)
				end,
			})
			local times = handle.Times
			t.expect(times.Unlock < times.Open).toBe(true) -- Koi timings (CrateMath.times with the crate id)
			t.expect(times.Slam ~= nil and times.Sink ~= nil).toBe(true)
			local scale = CrateMath.scaleOf(KOI, 1)
			local template = ReplicatedStorage.CrateModels:FindFirstChild(KOI) :: Model
			local restLid = (template:FindFirstChild("Body") :: BasePart).CFrame:ToObjectSpace((template:FindFirstChild("Lid") :: BasePart).CFrame)
			local model = handle.Folder:FindFirstChild("Crate1") :: Model
			local body, lid, latch = part(model, "Body"), part(model, "Lid"), part(model, "Latch")
			local built = #handle.Folder:GetDescendants()
			local most = built
			local marks = {
				Rest = times.Lands[1] + 0.5,
				Open = times.Open + 0.85,
				Shut = (times.Slam :: number) + CrateMath.Koi.Slam + 0.4,
			}
			local seen: { [string]: boolean } = {}
			local sawSeam: { [number]: boolean } = {}
			local sawCrack = 0
			local sawFish, sawTrail, sawGun, sawCard, sawSink = false, false, false, false, false
			local trailEarly = false
			while clock < data.StartAt + times.End + 0.2 do
				clock += DT
				handle:Step(clock)
				if handle:IsDone() then
					break
				end
				most = math.max(most, #handle.Folder:GetDescendants())
				local st = clock - data.StartAt
				local state = handle:GetState()
				local c = state.Crates[1]
				if c.SeamTier ~= nil then
					sawSeam[c.SeamTier] = true
				end
				if st > times.Charge and st < times.Unlock then
					sawCrack = math.max(sawCrack, c.LidAngle :: number)
				end
				sawGun = sawGun or c.Gun
				sawCard = sawCard or c.Card
				sawSink = sawSink or (c.Sink :: number) > 0.5
				for _, item in handle.Folder:GetDescendants() do
					if item:IsA("Trail") and item.Enabled then
						sawTrail = true
						trailEarly = trailEarly or st < times.Open
					elseif item.Name == "KoiHead" and (item :: BasePart).Position.Y > ORIGIN.Y then
						sawFish = true
					end
				end
				if not seen.Rest and st >= marks.Rest then
					seen.Rest = true
					t.expect(state.Phase).toBe("Settle")
					t.expect(c.LidAngle).toBeCloseTo(0, 1e-6)
					t.expect(c.LatchAngle).toBeCloseTo(0, 1e-6)
					t.expect(c.Sink).toBe(0)
					t.expect(c.LidOff).toBe(false)
					-- the lid sits on the body as in the template (scaled)
					local rel = body.CFrame:ToObjectSpace(lid.CFrame)
					t.expect((rel.Position - restLid.Position * scale).Magnitude < 0.03).toBe(true)
					t.expect(angleBetween(lid.CFrame.UpVector, body.CFrame.UpVector) < 0.01).toBe(true)
					t.expect(body.Position.Y - ORIGIN.Y < (template:FindFirstChild("Body") :: BasePart).Size.Y * scale).toBe(true)
					-- the front (latch side, -Z) faces the opener
					local toOpener = (ORIGIN - body.Position) * Vector3.new(1, 0, 1)
					t.expect(body.CFrame.LookVector:Dot(toOpener.Unit) > 0.95).toBe(true)
				end
				if not seen.Open and st >= marks.Open then
					seen.Open = true
					t.expect(state.Phase).toBe("Reveal")
					t.expect(c.LidAngle).toBeCloseTo(Koi.OpenAngle, 0.02)
					t.expect(c.LatchAngle).toBeCloseTo(Koi.LatchAngle, 0.02)
					t.expect(c.LidOff).toBe(true)
					-- the parts really turned about their hinges: the lid's top swung back, the latch forward and down
					t.expect(math.abs(angleBetween(lid.CFrame.UpVector, body.CFrame.UpVector) - 1.85) < 0.03).toBe(true)
					t.expect(math.abs(angleBetween(latch.CFrame.UpVector, body.CFrame.UpVector) - 1.95) < 0.03).toBe(true)
					t.expect(body.CFrame:PointToObjectSpace(lid.Position).Z > restLid.Position.Z * scale + 0.5).toBe(true)
					local restLatch = (template:FindFirstChild("Body") :: BasePart).CFrame:PointToObjectSpace((template:FindFirstChild("Latch") :: BasePart).Position) * scale
					local nowLatch = body.CFrame:PointToObjectSpace(latch.Position)
					t.expect(nowLatch.Z < restLatch.Z).toBe(true)
					t.expect(nowLatch.Y < restLatch.Y).toBe(true)
				end
				if not seen.Shut and st >= marks.Shut then
					seen.Shut = true
					t.expect(math.abs(c.LidAngle :: number) < 0.02).toBe(true)
					t.expect(math.abs(c.LatchAngle :: number) < 1e-3).toBe(true)
					t.expect(c.LidOff).toBe(false)
				end
			end
			t.expect(seen.Rest and seen.Open and seen.Shut).toBe(true)
			t.expect(handle:IsDone()).toBe(true)
			t.expect(most).toBe(built) -- nothing created after play
			t.expect(sawCrack).toBeCloseTo(Koi.Cracks[3], 0.01) -- the third thump cracks the lid 0.3 rad
			t.expect(sawSeam[1]).toBe(true) -- the leak climbs: Common, Rare, then the real tier
			t.expect(sawSeam[3]).toBe(true)
			t.expect(sawSeam[5]).toBe(true)
			t.expect(sawFish).toBe(true)
			t.expect(sawGun).toBe(true)
			t.expect(sawCard).toBe(true)
			t.expect(sawSink).toBe(true)
			-- the koi Trails switch on during the leap (a frame after the head is placed), never before Open
			t.expect(sawTrail).toBe(true)
			t.expect(trailEarly).toBe(false)
			t.expect(#opened).toBe(1)
			t.expect(opened[1]).toBe(5)
			t.expect(ended).toBe(1)
			local fired = handle:GetState().Fired
			for _, name in { "LandGlobs", "LatchSparks", "Open", "OpenGlobs", "Confetti", "Sparkles", "SinkSparkles" } do
				t.expect(fired[name]).toBe(1)
			end
			t.expect(handle.Folder.Parent).toBeNil()
			t.expect(#parent:GetChildren()).toBe(0)
			t.expect(handle:GetState().Instances).toBe(0)
		end)

		t.it("a late start at Open + 1 skips the one-shots already past but shows the open chests", function()
			local parent = newHolder()
			local data = fakeData(KOI, { "Rare", "Legendary" })
			local times = CrateMath.times(2, 5, KOI)
			local clock = data.StartAt + times.Open + 1
			local opened = 0
			local handle = CrateShow.play(data, {
				Folder = parent,
				Clock = function(): number
					return clock
				end,
				OnOpen = function()
					opened += 1
				end,
				Camera = function(): Vector3?
					return ORIGIN + Vector3.new(0, 8, 20)
				end,
			})
			t.expect(handle.Times.Open).toBeCloseTo(times.Open, 1e-9)
			local built = #handle.Folder:GetDescendants()
			for _ = 1, 6 do
				clock += DT
				handle:Step(clock)
			end
			local state = handle:GetState()
			t.expect(state.Phase).toBe("Reveal")
			for _, name in { "Open", "LandGlobs", "LatchSparks", "OpenGlobs", "Confetti", "Sparkles", "SinkSparkles" } do
				t.expect(state.Fired[name]).toBeNil()
			end
			t.expect(opened).toBe(0)
			for _, c in state.Crates do
				t.expect(c.Shown).toBe(true)
				t.expect(c.LidOff).toBe(true)
				t.expect(c.Gun).toBe(true)
				t.expect(c.LidAngle).toBeCloseTo(Koi.OpenAngle, 0.05)
				t.expect(c.LatchAngle).toBeCloseTo(Koi.LatchAngle, 0.05)
			end
			t.expect(#handle.Folder:GetDescendants()).toBe(built)
			handle:Stop()
			t.expect(handle:IsDone()).toBe(true)
			t.expect(#parent:GetChildren()).toBe(0)
		end)

		t.it("the opener's shake kicks on the landing, the unlock and the open, and is still during the charge", function()
			local parent = newHolder()
			local data = fakeData(KOI, { "Epic" })
			local handle = CrateShow.play(data, {
				Folder = parent,
				Clock = function(): number
					return data.StartAt
				end,
			})
			local times = handle.Times
			local at = function(st: number): number
				return handle:Shake(data.StartAt + st).Magnitude
			end
			t.expect(at(times.Lands[1] + 0.05) > 0).toBe(true)
			t.expect(at(times.Unlock + 0.1) > 0).toBe(true)
			t.expect(at(times.Open + 0.1) > at(times.Unlock + 0.1)).toBe(true)
			t.expect(at(times.Charge + 0.2)).toBe(0)
			t.expect(Koi.swing(0.85, 1.85, 0.2)).toBeCloseTo(1.85, 0.01)
			t.expect(Koi.swing(0.3, 1.85, 0.2) > 1.85).toBe(true) -- the overshoot
			t.expect(Koi.swing(0, 1.85, 0.2)).toBe(0)
			handle:Stop()
		end)
	end)

	t.describe("Koi LOD, budget and parts", function()
		t.it("Lite builds the chest, its beam and its card only: no Trails, emitters, ripples, gun or lights", function()
			local parent = newHolder()
			local data = fakeData(KOI, { "Epic", "Legendary", "Common" })
			local clock = data.StartAt
			local handle = CrateShow.play(data, {
				Folder = parent,
				Lod = "Lite",
				Clock = function(): number
					return clock
				end,
			})
			t.expect(countClass(handle.Folder, "Trail")).toBe(0)
			t.expect(countClass(handle.Folder, "ParticleEmitter")).toBe(0)
			t.expect(countNamed(handle.Folder, "KoiHead")).toBe(0)
			t.expect(countNamed(handle.Folder, "Rings")).toBe(0)
			t.expect(countNamed(handle.Folder, "Splat")).toBe(0)
			t.expect(countNamed(handle.Folder, "Glow")).toBe(0)
			t.expect(countNamed(handle.Folder, "RevealGun")).toBe(0)
			t.expect(countNamed(handle.Folder, "Beam")).toBe(2) -- Epic + Legendary
			t.expect(countNamed(handle.Folder, "Card")).toBe(3)
			t.expect(countNamed(handle.Folder, "Latch")).toBe(3)
			local lightsOn = 0
			for _, item in handle.Folder:GetDescendants() do
				if item:IsA("PointLight") and item.Enabled then
					lightsOn += 1
				end
			end
			t.expect(lightsOn).toBe(0)
			clock = data.StartAt + handle.Times.Reveal + 1
			handle:Step(clock)
			local state = handle:GetState()
			t.expect(state.Lod).toBe("Lite")
			for _, c in state.Crates do
				t.expect(c.Card).toBe(true)
				t.expect(c.Gun).toBe(false)
				t.expect(c.LidAngle).toBeCloseTo(Koi.OpenAngle, 0.05) -- the chest itself still opens
			end
			handle:Stop()
		end)

		t.it("a x10 Full Koi show stays within 650 instances, and every part is anchored and collision-free", function()
			local parent = newHolder()
			local rarities = { "Common", "Uncommon", "Common", "Rare", "Common", "Epic", "Uncommon", "Legendary", "Common", "Rare" }
			local data = fakeData(KOI, rarities)
			local clock = data.StartAt
			local handle = CrateShow.play(data, {
				Folder = parent,
				Clock = function(): number
					return clock
				end,
			})
			local count = #handle.Folder:GetDescendants()
			t.expect(count <= 650).toBe(true)
			t.expect(handle:GetState().Instances).toBe(count)
			t.expect(countClass(handle.Folder, "Trail")).toBe(20) -- two koi per crate
			-- step into the reveal so the guns and koi are placed, then check every part
			clock = data.StartAt + handle.Times.Open + 0.8
			handle:Step(clock)
			t.expect(#handle.Folder:GetDescendants()).toBe(count)
			local parts = 0
			for _, item in handle.Folder:GetDescendants() do
				if item:IsA("BasePart") then
					parts += 1
					t.expect(item.Anchored).toBe(true)
					t.expect(item.CanCollide).toBe(false)
					t.expect(item.CanQuery).toBe(false)
					t.expect(item.CanTouch).toBe(false)
					t.expect(item.CollisionGroup).toBe(VISUAL)
				end
			end
			t.expect(parts > 50).toBe(true)
			handle:Stop()
			t.expect(#parent:GetChildren()).toBe(0)
		end)

		t.it("Pedestal Koi shows use CrateMath.layout(count, KoiCrate); Default crates never reach the style", function()
			local parent = newHolder()
			local data = fakeData(KOI, { "Common", "Uncommon", "Rare", "Epic", "Legendary" }, "Pedestal")
			local frame = CFrame.new(40, 960, -20) * CFrame.Angles(0, math.rad(30), 0)
			local handle = CrateShow.play(data, {
				Folder = parent,
				OriginCFrame = frame,
				Lod = "Lite",
				Clock = function(): number
					return data.StartAt
				end,
			})
			local layout = CrateMath.layout(5, KOI)
			local state = handle:GetState()
			for k, c in state.Crates do
				local offset = layout[data.Items[k].Slot]
				local want = frame.Position + frame.RightVector * offset.X + frame.LookVector * offset.Z
				t.expect((c.Pos - want).Magnitude < 1e-3).toBe(true)
			end
			handle:Stop()
			local street = fakeData("StreetPaint", { "Rare" })
			local other = CrateShow.play(street, {
				Folder = parent,
				Clock = function(): number
					return street.StartAt + 1
				end,
			})
			local c = other:GetState().Crates[1]
			t.expect(c.LidAngle).toBeNil()
			t.expect(countNamed(other.Folder, "KoiHead")).toBe(0)
			t.expect(other.Times.Unlock).toBe(other.Times.Open) -- Default timings
			other:Stop()
		end)
	end)
end

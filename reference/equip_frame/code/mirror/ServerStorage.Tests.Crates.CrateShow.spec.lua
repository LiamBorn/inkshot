--!strict
-- Crate show renderer (skin crates build, helper C1, 2026-10-12; build/CONTRACT.md §4 and §5): the placeholder
-- crates carry the contract names, a template replaces them, a whole timeline builds once and cleans up every
-- instance, a late start skips the one-shots already past, Lite builds no particles, a x10 Full show stays within
-- the lead's instance budget, the Pedestal layout comes from OriginCFrame, and the reveal pose ends facing the viewer. Shows play in a non-Archivable Workspace folder,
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
local CrateReveal = require(Crates.CrateReveal)

local ORIGIN = Vector3.new(0, 900, 0) -- far above the place
local DT = 1 / 30

local function skinOf(crateId: string, tier: string): (string, string)
	local list = CrateConfig.skinsOf(crateId, tier)
	if #list == 0 then
		list = CrateConfig.skinsOf(crateId, "Legendary")
	end
	return list[1].SkinId, list[1].ItemId
end

local function fakeData(crateId: string, rarities: { string }, place: string?): CrateShow.Data
	local count = #rarities
	local order = CrateMath.dropOrder(count)
	local layout = CrateMath.layout(count)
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
			Seed = 500 + k * 13,
			Dupe = false,
			Refund = 0,
		}
	end
	return {
		SessionId = "Spec_" .. crateId .. "_" .. count,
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

local function holder(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "CrateShowSpec"
	folder.Archivable = false
	folder.Parent = Workspace
	return folder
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

local function near(a: Vector3, b: Vector3, eps: number): boolean
	return (a - b).Magnitude <= eps
end

return function(t: TestKit.Context)
	local folders: { Instance } = {}
	local function newHolder(): Folder
		local folder = holder()
		table.insert(folders, folder)
		return folder
	end
	t.afterEach(function()
		for _, folder in folders do
			folder:Destroy()
		end
		table.clear(folders)
	end)

	t.describe("CrateModels", function()
		t.it("every crate type builds a placeholder with Body, Lid, Seam and RevealAt", function()
			local none = Instance.new("Folder") -- no templates
			for _, def in CrateConfig.List do
				local crate = CrateModels.build(def.Id, 3.4, none)
				local model = crate.Model
				t.expect(crate.Built).toBe(true)
				local body = model:FindFirstChild("Body")
				t.expect(body ~= nil and body:IsA("BasePart")).toBe(true)
				t.expect(model.PrimaryPart).toBe(body)
				local lid = model:FindFirstChild("Lid")
				t.expect(lid ~= nil and lid:IsA("Model")).toBe(true)
				local seam = model:FindFirstChild("Seam")
				t.expect(seam ~= nil and seam:IsA("BasePart")).toBe(true)
				t.expect((seam :: BasePart).Material).toBe(Enum.Material.Neon)
				local revealAt = (body :: Instance):FindFirstChild("RevealAt")
				t.expect(revealAt ~= nil and revealAt:IsA("Attachment")).toBe(true)
				t.expect(crate.Height).toBeCloseTo(3.4 * CrateModels.HeightRatio, 1e-3)
				t.expect(#crate.Lid >= 2).toBe(true)
				t.expect(crate.Seam).toBe(seam)
				t.expect(crate.Inner ~= nil).toBe(true)
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") then
						t.expect(part.Anchored).toBe(true)
						t.expect(part.CanCollide).toBe(false)
						t.expect(part.CanQuery).toBe(false)
						t.expect(part.CanTouch).toBe(false)
						t.expect(part.Massless).toBe(true)
						t.expect(part.CollisionGroup).toBe("InkwaveVisual")
					end
				end
				model:Destroy()
			end
			none:Destroy()
		end)

		t.it("a ReplicatedStorage-style template replaces the placeholder, scaled to the show's size", function()
			local templates = Instance.new("Folder")
			local model = Instance.new("Model")
			model.Name = "StreetPaint"
			model:SetAttribute("Size", 3.4)
			local body = Instance.new("Part")
			body.Name = "Body"
			body.Size = Vector3.new(3.4, 2.8, 3.4)
			body.CFrame = CFrame.new(0, 1.4, 0)
			body.Parent = model
			local reveal = Instance.new("Attachment")
			reveal.Name = "RevealAt"
			reveal.Position = Vector3.new(0, 1.4, 0)
			reveal.Parent = body
			local lid = Instance.new("Part")
			lid.Name = "Lid"
			lid.Size = Vector3.new(3.6, 0.4, 3.6)
			lid.CFrame = CFrame.new(0, 3, 0)
			lid.Parent = model
			model.PrimaryPart = body
			body.PivotOffset = CFrame.new(0, -1.4, 0) -- the contract's pivot: the bottom centre
			model.Parent = templates
			local crate = CrateModels.build("StreetPaint", 2.9, templates)
			t.expect(crate.Built).toBe(false)
			t.expect(crate.Model:FindFirstChild("Body") ~= nil).toBe(true)
			t.expect((crate.Model:FindFirstChild("Body") :: BasePart).Size.X).toBeCloseTo(2.9, 1e-3)
			t.expect(crate.Height).toBeCloseTo(2.8 * 2.9 / 3.4, 1e-3)
			t.expect(#crate.Lid).toBe(1)
			t.expect(crate.Inner ~= nil).toBe(true) -- made for templates without one
			crate.Model:Destroy()
			templates:Destroy()
		end)
	end)

	t.describe("CrateShow timeline", function()
		t.it("play -> Step through the whole show builds once, opens, reveals and cleans every instance", function()
			local parent = newHolder()
			local data = fakeData("StreetPaint", { "Common", "Epic", "Legendary" })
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
					return ORIGIN + Vector3.new(0, 8, 20)
				end,
				OpenerPosition = function(): Vector3?
					return ORIGIN + Vector3.new(0, 3.4, 0)
				end,
			})
			local times = handle.Times
			t.expect(handle.Folder.Parent).toBe(parent)
			local built = #handle.Folder:GetDescendants()
			t.expect(built > 30).toBe(true)
			t.expect(countClass(handle.Folder, "ParticleEmitter") > 0).toBe(true)
			t.expect(countNamed(handle.Folder, "RevealGun")).toBe(3)
			local most = built
			local sawSeam: { [number]: boolean } = {}
			local sawGun, sawCard, sawFalling, sawLidOff = false, false, false, false
			local landedY: number? = nil
			while clock < data.StartAt + times.End + 0.2 do
				clock += DT
				handle:Step(clock)
				if handle:IsDone() then
					break
				end
				local count = #handle.Folder:GetDescendants()
				if count > most then
					most = count
				end
				local state = handle:GetState()
				local st = clock - data.StartAt
				local first = state.Crates[1]
				local body = (handle.Folder:FindFirstChild("Crate1") :: Model):FindFirstChild("Body") :: BasePart
				if st > times.Falls[1] + 0.05 and st < times.Lands[1] - 0.2 then
					sawFalling = sawFalling or body.Position.Y > ORIGIN.Y + 5
				end
				if st > times.Lands[1] + 0.55 and st < times.Charge then
					landedY = body.Position.Y
				end
				for _, c in state.Crates do
					if c.SeamTier ~= nil then
						sawSeam[c.SeamTier] = true
					end
					sawGun = sawGun or c.Gun
					sawCard = sawCard or c.Card
				end
				sawLidOff = sawLidOff or first.LidOff
				if st > times.Reveal + 1 and st < times.Collect - 0.2 then
					for _, c in state.Crates do
						t.expect(c.Gun).toBe(true)
						t.expect(c.Card).toBe(true)
						t.expect(c.LidOff).toBe(true)
					end
				end
			end
			t.expect(handle:IsDone()).toBe(true)
			t.expect(most).toBe(built) -- nothing created after play
			t.expect(sawFalling).toBe(true)
			t.expect(landedY ~= nil).toBe(true)
			t.expect(math.abs((landedY :: number) - (ORIGIN.Y + 3.2 * CrateModels.HeightRatio / 2)) < 0.15).toBe(true)
			t.expect(sawSeam[1]).toBe(true) -- thump 1: Common for all
			t.expect(sawSeam[3]).toBe(true) -- thump 2: up to Rare
			t.expect(sawSeam[4]).toBe(true) -- thump 3: the real tiers
			t.expect(sawSeam[5]).toBe(true)
			t.expect(sawGun).toBe(true)
			t.expect(sawCard).toBe(true)
			t.expect(sawLidOff).toBe(true)
			t.expect(#opened).toBe(1)
			t.expect(opened[1]).toBe(5)
			t.expect(ended).toBe(1)
			local fired = handle:GetState().Fired
			t.expect(fired.Open).toBe(1)
			t.expect(fired.Confetti).toBe(1) -- one Legendary
			t.expect(fired.Sparkles).toBe(2) -- the Epic and the Legendary
			t.expect(fired.LandGlobs).toBe(3)
			t.expect(fired.OpenGlobs).toBe(3)
			t.expect(handle.Folder.Parent).toBeNil()
			t.expect(#parent:GetChildren()).toBe(0)
			t.expect(handle:GetState().Instances).toBe(0)
			handle:Step(clock + 1) -- a Step after the end does nothing
			t.expect(ended).toBe(1)
		end)

		t.it("a late start at t = 5 skips the one-shots already past but shows the open crates", function()
			local parent = newHolder()
			local data = fakeData("NeonArcade", { "Rare", "Legendary" })
			local clock = data.StartAt + 5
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
			t.expect(5 > handle.Times.Open + 0.2).toBe(true)
			for _ = 1, 6 do
				clock += DT
				handle:Step(clock)
			end
			local state = handle:GetState()
			t.expect(state.Phase).toBe("Reveal")
			t.expect(state.Fired.Open).toBeNil()
			t.expect(state.Fired.Confetti).toBeNil()
			t.expect(state.Fired.Sparkles).toBeNil()
			t.expect(state.Fired.LandGlobs).toBeNil()
			t.expect(state.Fired.OpenGlobs).toBeNil()
			t.expect(opened).toBe(0)
			for _, c in state.Crates do
				t.expect(c.Shown).toBe(true)
				t.expect(c.LidOff).toBe(true)
				t.expect(c.Gun).toBe(true)
			end
			handle:Stop()
			t.expect(handle:IsDone()).toBe(true)
			t.expect(#parent:GetChildren()).toBe(0)
		end)

		t.it("a show already over at play builds nothing and ends", function()
			local parent = newHolder()
			local data = fakeData("CosmicVault", { "Common" })
			local ended = 0
			local handle = CrateShow.play(data, {
				Folder = parent,
				Clock = function(): number
					return data.StartAt + 60
				end,
				OnEnd = function()
					ended += 1
				end,
			})
			t.expect(handle:IsDone()).toBe(true)
			t.expect(#parent:GetChildren()).toBe(0)
			t.expect(ended).toBe(1)
		end)
	end)

	t.describe("CrateShow LOD and layout", function()
		t.it("Lite builds the crate, beam and card only: no particles, globs, splats or guns", function()
			local parent = newHolder()
			local data = fakeData("CosmicVault", { "Epic", "Legendary", "Common" })
			local clock = data.StartAt
			local handle = CrateShow.play(data, {
				Folder = parent,
				Lod = "Lite",
				Clock = function(): number
					return clock
				end,
			})
			t.expect(countClass(handle.Folder, "ParticleEmitter")).toBe(0)
			t.expect(countNamed(handle.Folder, "Glob")).toBe(0)
			t.expect(countNamed(handle.Folder, "Splat")).toBe(0)
			t.expect(countNamed(handle.Folder, "Rings")).toBe(0)
			t.expect(countNamed(handle.Folder, "Glow")).toBe(0)
			t.expect(countNamed(handle.Folder, "RevealGun")).toBe(0)
			t.expect(countClass(handle.Folder, "PointLight")).toBe(0)
			t.expect(countNamed(handle.Folder, "Beam")).toBe(2) -- Epic + Legendary
			t.expect(countNamed(handle.Folder, "Card")).toBe(3)
			t.expect(countNamed(handle.Folder, "Body")).toBe(3)
			clock = data.StartAt + handle.Times.Reveal + 1
			handle:Step(clock)
			local state = handle:GetState()
			t.expect(state.Lod).toBe("Lite")
			for _, c in state.Crates do
				t.expect(c.Card).toBe(true)
				t.expect(c.Gun).toBe(false)
			end
			handle:Stop()
		end)

		t.it("a x10 Full show stays within the instance budget (lead: <= ~600; Default-style crates)", function()
			local rarities = { "Common", "Uncommon", "Common", "Rare", "Common", "Epic", "Uncommon", "Legendary", "Common", "Rare" }
			for _, def in CrateConfig.List do
				if CrateMath.styleOf(def.Id) ~= "Default" then
					continue -- (KC, 2026-10-12) styled crates have their own budget (CrateShowKoi.spec: <= 650)
				end
				local parent = newHolder()
				local data = fakeData(def.Id, rarities)
				local handle = CrateShow.play(data, {
					Folder = parent,
					Clock = function(): number
						return data.StartAt
					end,
				})
				local count = #handle.Folder:GetDescendants()
				t.expect(count <= 600).toBe(true)
				t.expect(handle:GetState().Instances).toBe(count)
				handle:Stop()
			end
		end)

		t.it("Pedestal places the crates from opts.OriginCFrame + CrateMath.layout (X right, Z forward)", function()
			local parent = newHolder()
			local data = fakeData("StreetPaint", { "Common", "Uncommon", "Rare", "Epic", "Legendary" }, "Pedestal")
			local frame = CFrame.new(40, 910, -20) * CFrame.Angles(0, math.rad(30), 0)
			local handle = CrateShow.play(data, {
				Folder = parent,
				OriginCFrame = frame,
				Lod = "Lite",
				Clock = function(): number
					return data.StartAt
				end,
			})
			local layout = CrateMath.layout(5)
			local state = handle:GetState()
			t.expect(#state.Crates).toBe(5)
			for k, c in state.Crates do
				local offset = layout[data.Items[k].Slot]
				local want = frame.Position + frame.RightVector * offset.X + frame.LookVector * offset.Z
				t.expect(near(c.Pos, want, 1e-3)).toBe(true)
			end
			local points = CrateShow.positions(data, { OriginCFrame = frame })
			t.expect(near(points[1], state.Crates[1].Pos, 1e-6)).toBe(true)
			-- every crate faces the opener (front = -Z)
			handle:Step(data.StartAt + handle.Times.Lands[5] + 0.8)
			for k = 1, 5 do
				local body = (handle.Folder:FindFirstChild("Crate" .. k) :: Model):FindFirstChild("Body") :: BasePart
				local toOpener = (frame.Position - body.Position) * Vector3.new(1, 0, 1)
				t.expect(body.CFrame.LookVector:Dot(toOpener.Unit) > 0.95).toBe(true)
			end
			handle:Stop()
		end)

		t.it("Plate uses the payload's floor points", function()
			local data = fakeData("StreetPaint", { "Common", "Rare" })
			local points = CrateShow.positions(data)
			for k, item in data.Items do
				t.expect(points[k]).toBe(item.Pos)
			end
		end)
	end)

	t.describe("CrateReveal and shake", function()
		t.it("the gun rises over RevealAt and ends facing the viewer with its side", function()
			local base = Vector3.new(10, 5, 10)
			local camera = Vector3.new(30, 12, 25)
			local spec = { Reveal = 3, Collect = 7, Base = base, Camera = camera, Target = Vector3.new(0, 3, 0), GunHeight = 1.6 }
			local early = CrateReveal.pose(3.05, spec)
			local settled = CrateReveal.pose(6, spec)
			t.expect(early.Gun ~= nil).toBe(true)
			t.expect(early.GunScale < 0.6).toBe(true)
			t.expect(early.CardScale).toBe(0)
			t.expect(settled.GunScale).toBeCloseTo(1, 1e-6)
			t.expect(math.abs((settled.Gun :: CFrame).Position.Y - (base.Y + CrateReveal.Rise)) < 0.2).toBe(true)
			local toCamera = (camera - base) * Vector3.new(1, 0, 1)
			t.expect((settled.Gun :: CFrame).RightVector:Dot(toCamera.Unit) > 0.9).toBe(true)
			t.expect(settled.CardScale).toBeCloseTo(1, 1e-6)
			local gone = CrateReveal.pose(7.6, spec)
			t.expect(gone.Gun).toBeNil()
			t.expect(gone.CardFade).toBe(0)
		end)

		t.it("names read like the preview card", function()
			local weapon, skin = CrateReveal.label("InkAK", "InkAK_Wildstyle")
			t.expect(weapon).toBe("Ink AK")
			t.expect(skin).toBe("Wildstyle")
			local _, other = CrateReveal.label("InkRPG", "InkRPG_NotASkin")
			t.expect(other).toBe("NotASkin")
		end)

		t.it("the opener's shake kicks on landings and the open, and is still in between", function()
			local times = CrateMath.times(1, 5)
			t.expect(CrateShow.shakeAt(times, times.Lands[1] + 0.05, 5).Magnitude > 0).toBe(true)
			t.expect(CrateShow.shakeAt(times, times.Open + 0.1, 5).Magnitude > 0).toBe(true)
			t.expect(CrateShow.shakeAt(times, times.Charge + 0.5, 5).Magnitude).toBe(0)
		end)
	end)
end

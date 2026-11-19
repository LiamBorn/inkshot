--!strict
-- Crate VFX v2 (lead, 2026-10-12; reference/skin_crates/vfx_v2): Client.Crates.CrateInk draws a crate show with the
-- game's ink VFX through a recorded effects table. Each moment calls the ink API at its time and in its colour:
-- the Super Jump marker and flight while the crate comes in, the landing, a ring per thump, the goo fountain + body
-- burst on open, the geyser (Rare+), shimmer (Epic+) and fireworks (Legendary+) while it holds, the squid-dive
-- melt; a late start skips the moments already past; crowded (x5+) Commons stay small; the Koi latch sparks; and
-- CrateShow with opts.Effects drops the hand-made particles while keeping the crate, splats and card.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Crates = StarterPlayer.StarterPlayerScripts.Client.Crates
local CrateInk = require(Crates.CrateInk)
local CrateShow = require(Crates.CrateShow)

local DT = 1 / 30
local ACCENT = Color3.fromHex("#2EF2FF")
local RARE = Color3.fromRGB(90, 160, 255)
local LEGEND = Color3.fromRGB(232, 96, 104)

type Call = { Name: string, T: number, Args: { any } }

local function recorder(): (CrateInk.Effects, { Call }, { now: number })
	local calls: { Call } = {}
	local clock = { now = 0 }
	local function rec(name: string)
		return function(...: any)
			table.insert(calls, { Name = name, T = clock.now, Args = table.pack(...) })
		end
	end
	local effects: any = {
		Carry = rec("Carry"),
		Drop = rec("Drop"),
		Drip = rec("Drip"),
		Splat = rec("Splat"),
		Ring = rec("Ring"),
		Spray = rec("Spray"),
		Field = rec("Field"),
		Globs = rec("Globs"),
		Goo = rec("Goo"),
	}
	return effects :: CrateInk.Effects, calls, clock
end

local function spec(order: number, overrides: { [string]: any }?): CrateInk.Spec
	local times = CrateMath.times(1, order)
	local s: any = {
		Key = "Spec:1",
		Style = "Default",
		Floor = Vector3.new(0, 900, 0),
		Width = 3.4,
		Height = 2.8,
		Accent = ACCENT,
		Rarity = if order >= 5 then LEGEND else RARE,
		Order = order,
		Compact = false,
		Drop = times.Drops[1],
		Fall = times.Falls[1],
		Land = times.Lands[1],
		Thumps = times.Thumps,
		Open = times.Open,
		Collect = times.Collect,
		Melt = times.Melt,
		End = times.End,
		DropHeight = function(t: number): number
			local k = math.clamp((t - times.Falls[1]) / 0.55, 0, 1)
			return 36 * (1 - k * k)
		end,
		Shown = function(t: number): Color3
			return if t >= times.Thumps[3] then RARE else Color3.new(1, 1, 1)
		end,
		Opener = function(): Vector3?
			return Vector3.new(0, 903, 10)
		end,
	}
	for key, value in overrides or {} do
		s[key] = value
	end
	return s :: CrateInk.Spec
end

local function run(effects: CrateInk.Effects, clock: { now: number }, s: CrateInk.Spec, from: number?)
	local ink = CrateInk.crate(effects, s)
	local t = from or -0.1
	while t <= s.End + 0.2 do
		clock.now = t
		ink.Step(t, nil)
		t += DT
	end
end

local function named(calls: { Call }, name: string, arg: number?, value: any?): { Call }
	local out = {}
	for _, call in calls do
		if call.Name == name and (arg == nil or call.Args[arg :: number] == value) then
			table.insert(out, call)
		end
	end
	return out
end

local function skinOf(crateId: string, rarity: string): any
	for _, skin in CrateConfig.Skins do
		if skin.CrateId == crateId and skin.Rarity == rarity then
			return skin
		end
	end
	error("no " .. rarity .. " skin in " .. crateId)
end

return function(t: TestKit.Context)
	t.describe("presets", function()
		t.it("the crate goo bursts and geysers exist in ShotVfxConfig", function()
			for _, name in { "CrateOpen", "CrateFirework" } do
				local preset = ShotVfxConfig.GooBursts[name]
				t.expect(preset ~= nil).toBe(true)
				t.expect(preset.Strands > 0 and preset.Beads > 0).toBe(true)
				t.expect(preset.Trail).toBe("Goo")
			end
			for _, name in { "CrateGeyser", "CrateGeyserBig" } do
				local preset = ShotVfxConfig.Fields[name]
				t.expect(preset ~= nil).toBe(true)
				t.expect(#preset.Column.Beams).toBe(3)
			end
			t.expect(ShotVfxConfig.Fields.CrateGeyserBig.Column.Height > ShotVfxConfig.Fields.CrateGeyser.Column.Height).toBe(true)
		end)
	end)

	t.describe("one crate", function()
		t.it("comes in like a Super Jump: marker column while it falls, the flight trail, then the landing", function()
			local effects, calls, clock = recorder()
			local s = spec(3)
			run(effects, clock, s)
			local markers = named(calls, "Field", 5, "JumpMarker")
			t.expect(#markers > 5).toBe(true)
			for _, call in markers do
				t.expect(call.T >= s.Drop and call.T < s.Land).toBe(true)
				t.expect(call.Args[4]).toBe(ACCENT)
			end
			local carries = named(calls, "Carry")
			t.expect(#carries > 3).toBe(true)
			for _, call in carries do
				t.expect(call.Args[4]).toBe("SuperJump")
				t.expect(call.T >= s.Fall and call.T < s.Land).toBe(true)
			end
			local drops = named(calls, "Drop")
			t.expect(#drops).toBe(1)
			t.expect(drops[1].T >= s.Land).toBe(true)
			local landing = named(calls, "Ring")[1]
			t.expect(landing ~= nil).toBe(true)
			t.expect(landing.T >= s.Land and landing.T < s.Land + DT * 1.5).toBe(true)
			t.expect(#named(calls, "Spray", 4, "JumpTrail") > 0).toBe(true)
		end)

		t.it("rings off the lid on every thump in the tier the seam shows, and opens in a two-ink goo fountain", function()
			local effects, calls, clock = recorder()
			local s = spec(3)
			run(effects, clock, s)
			local ripples = named(calls, "Spray", 4, "DiveRipple")
			t.expect(#ripples >= 3).toBe(true)
			t.expect(ripples[3].Args[3]).toBe(RARE)
			local goo = named(calls, "Goo", 5, "CrateOpen")
			t.expect(#goo).toBe(1)
			t.expect(goo[1].T >= s.Open and goo[1].T < s.Open + DT * 1.5).toBe(true)
			t.expect(goo[1].Args[3]).toBe(RARE)
			t.expect(goo[1].Args[4]).toBe(ACCENT)
			t.expect(goo[1].Args[2]).toBe(Vector3.yAxis)
			local bodies = named(calls, "Splat", 5, true)
			t.expect(#bodies).toBe(1)
			t.expect(#named(calls, "Globs") >= 2).toBe(true) -- the open + the melt
		end)

		t.it("a Rare crate gets the geyser while it holds, no shimmer, no fireworks", function()
			local effects, calls, clock = recorder()
			local s = spec(3)
			run(effects, clock, s)
			local geyser = named(calls, "Field", 5, "CrateGeyser")
			t.expect(#geyser > 10).toBe(true)
			for _, call in geyser do
				t.expect(call.T >= s.Open and call.T < s.Collect).toBe(true)
			end
			t.expect(#named(calls, "Spray", 4, "Shimmer")).toBe(0)
			t.expect(#named(calls, "Goo", 5, "CrateFirework")).toBe(0)
		end)

		t.it("a Legendary gets the tall geyser, shimmer, a glint on the last thump and two goo fireworks", function()
			local effects, calls, clock = recorder()
			local s = spec(5)
			run(effects, clock, s)
			t.expect(#named(calls, "Field", 5, "CrateGeyserBig") > 10).toBe(true)
			t.expect(#named(calls, "Field", 5, "CrateGeyser")).toBe(0)
			t.expect(#named(calls, "Spray", 4, "Shimmer") > 3).toBe(true)
			t.expect(#named(calls, "Goo", 5, "CrateFirework")).toBe(2)
			local glints = named(calls, "Spray", 4, "Glint")
			t.expect(#glints >= 2).toBe(true) -- the last thump + the collect
		end)

		t.it("melts like a squid diving into its ink", function()
			local effects, calls, clock = recorder()
			local s = spec(2)
			run(effects, clock, s)
			local landing = named(calls, "Globs", 8, true)
			t.expect(#landing).toBe(1)
			t.expect(landing[1].T >= s.Melt).toBe(true)
			t.expect(#named(calls, "Spray", 4, "Bubbles")).toBe(1)
			t.expect(#named(calls, "Field", 5, "CrateGeyser")).toBe(0) -- Uncommon: no geyser
		end)

		t.it("a big crate (the Koi chest) keeps its splats and goo near a default crate's size; rings follow its width", function()
			local effects, calls, clock = recorder()
			local width = 6.44
			run(effects, clock, spec(5, { Width = width }))
			local cap = CrateInk.Tuning.EffectScale
			local goo = named(calls, "Goo", 5, "CrateOpen")[1]
			t.expect(goo.Args[6] <= (CrateInk.Tuning.OpenGooScale[1] + CrateInk.Tuning.OpenGooScale[2] * 5) * cap + 1e-6).toBe(true)
			local landing = named(calls, "Splat")[1]
			t.expect(landing.Args[4] <= CrateInk.Tuning.LandSplat * cap + 1e-6).toBe(true)
			local ring = named(calls, "Ring")[1]
			t.expect(math.abs(ring.Args[2] - CrateInk.Tuning.LandRing * width / 3.4) < 1e-4).toBe(true)
			local fireworks = named(calls, "Goo", 5, "CrateFirework")
			t.expect(#fireworks).toBe(2)
			for _, call in fireworks do
				t.expect(call.Args[4]).toBe(ACCENT) -- the crate's ink as the second strings, not white
			end
		end)

		t.it("a late start skips the moments already past", function()
			local effects, calls, clock = recorder()
			local s = spec(4)
			run(effects, clock, s, s.Open + 0.5)
			t.expect(#named(calls, "Goo", 5, "CrateOpen")).toBe(0)
			t.expect(#named(calls, "Ring")).toBe(0)
			t.expect(#named(calls, "Field", 5, "JumpMarker")).toBe(0)
			t.expect(#named(calls, "Field", 5, "CrateGeyser") > 0).toBe(true) -- the geyser just runs in its window
			t.expect(#named(calls, "Spray", 4, "Bubbles")).toBe(1) -- the melt is still ahead
		end)

		t.it("in a crowd (x5+), Commons and Uncommons skip the fountain and the geyser", function()
			local effects, calls, clock = recorder()
			run(effects, clock, spec(1, { Compact = true }))
			t.expect(#named(calls, "Goo")).toBe(0)
			t.expect(#named(calls, "Splat", 5, true)).toBe(1)
		end)

		t.it("a Koi crate sprays gold sparks off its latch when it unlocks", function()
			local effects, calls, clock = recorder()
			local times = CrateMath.times(1, 3, "KoiCrate")
			local latch = Vector3.new(0, 901, -1.5)
			run(effects, clock, spec(3, {
				Style = "Koi",
				Thumps = times.Thumps,
				Unlock = times.Unlock,
				Open = times.Open,
				Collect = times.Collect,
				Melt = times.Sink,
				End = times.End,
				Alt = Color3.fromHex("#FFF3E2"),
				Latch = function(): Vector3?
					return latch
				end,
				Forward = Vector3.new(0, 0, -1),
			}))
			local sparks = named(calls, "Spray", 4, "Sparks")
			t.expect(#sparks).toBe(1)
			t.expect(sparks[1].T >= times.Unlock and sparks[1].T < times.Unlock + DT * 1.5).toBe(true)
			t.expect(sparks[1].Args[1]).toBe(latch)
			t.expect(#named(calls, "Spray", 4, "DiveRipple") >= 5).toBe(true) -- 3 thumps + 2 sink rings
		end)

		t.it("a broken effect never stops the show", function()
			local effects: any = {}
			for _, name in { "Carry", "Drop", "Drip", "Splat", "Ring", "Spray", "Field", "Globs", "Goo" } do
				effects[name] = function()
					error("boom")
				end
			end
			local ok = pcall(run, effects, { now = 0 }, spec(5))
			t.expect(ok).toBe(true)
		end)
	end)

	t.describe("CrateShow with opts.Effects", function()
		t.it("draws with the ink and drops the hand-made particles, keeping the crate, splats and card", function()
			local holder = Instance.new("Folder")
			holder.Name = "CrateInkSpec"
			holder.Archivable = false
			holder.Parent = Workspace
			local effects, calls, clock = recorder()
			local crateId = "NeonArcade"
			local skin = skinOf(crateId, "Legendary")
			local data: any = {
				SessionId = "SpecInk",
				UserId = 1,
				DisplayName = "Spec",
				CrateId = crateId,
				StartAt = 100,
				Place = "Plate",
				Origin = Vector3.new(0, 900, 0),
				Yaw = 0,
				Items = { { Slot = 1, SkinId = skin.SkinId, ItemId = skin.ItemId, Rarity = "Legendary", Pos = Vector3.new(4, 900, -8), Seed = 11, Dupe = false, Refund = 0 } },
			}
			local now = 100
			local handle = CrateShow.play(data, {
				Folder = holder,
				IsOpener = true,
				Lod = "Full",
				Clock = function(): number
					return now
				end,
				Effects = effects,
			})
			local times = handle.Times
			while now < 100 + times.End + 0.2 do
				clock.now = now - 100
				handle:Step(now)
				now += DT
			end
			t.expect(#named(calls, "Goo", 5, "CrateOpen")).toBe(1)
			t.expect(#named(calls, "Goo", 5, "CrateFirework")).toBe(2)
			t.expect(#named(calls, "Field", 5, "CrateGeyserBig") > 0).toBe(true)
			t.expect(handle:IsDone()).toBe(true)
			holder:Destroy()
		end)

		t.it("without Effects the show is the hand-made one (no ink calls possible)", function()
			local holder = Instance.new("Folder")
			holder.Name = "CrateInkSpec2"
			holder.Archivable = false
			holder.Parent = Workspace
			local crateId = "StreetPaint"
			local skin = skinOf(crateId, "Rare")
			local now = 100
			local handle = CrateShow.play({
				SessionId = "SpecInk2",
				UserId = 1,
				DisplayName = "Spec",
				CrateId = crateId,
				StartAt = 100,
				Place = "Plate",
				Origin = Vector3.new(0, 900, 0),
				Yaw = 0,
				Items = { { Slot = 1, SkinId = skin.SkinId, ItemId = skin.ItemId, Rarity = "Rare", Pos = Vector3.new(4, 900, -8), Seed = 12, Dupe = false, Refund = 0 } },
			} :: any, {
				Folder = holder,
				IsOpener = true,
				Lod = "Full",
				Clock = function(): number
					return now
				end,
			})
			local sawEmitter = false
			while now < 100 + handle.Times.End + 0.2 do
				handle:Step(now)
				if handle.Folder ~= nil and handle.Folder.Parent ~= nil and not sawEmitter then
					for _, item in handle.Folder:GetDescendants() do
						if item:IsA("ParticleEmitter") then
							sawEmitter = true
							break
						end
					end
				end
				now += DT
			end
			t.expect(sawEmitter).toBe(true)
			t.expect(handle:IsDone()).toBe(true)
			holder:Destroy()
		end)
	end)
end

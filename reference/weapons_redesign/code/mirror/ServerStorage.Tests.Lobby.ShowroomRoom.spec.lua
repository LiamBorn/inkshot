--!strict
-- Lobby/ShowroomRoom (weapon showroom, 2026-10-08; reference/weapon_showroom/PLAN.md §§3-5, 7; stream D): the room's pure
-- parts — the TV-on / TV-off timeline, the procedural motions, the fire loop per archetype (auto, burst, pellets,
-- semi-auto, charge, rocket, magazine and reloads), the splat pool, the lighting restore, the aim point on the back
-- wall, the camera views and glide, the input keys, the turntable badge and the barrel tips — plus LobbyView's
-- Suspend / Resume bookkeeping. Edit mode, no instances in the Workspace.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local Room = Lobby.Showroom
local Camera = require(Room.Camera)
local Character = require(Room.Character)
local Gun = require(Room.Gun)
local Input = require(Room.Input)
local Motion = require(Room.Motion)
local Scene = require(Room.Scene)
local Splats = require(Room.Splats)
local Transition = require(Room.Transition)
local Turntable = require(Room.Turntable)
local LobbyView = require(Lobby.LobbyView)
local CameraMath = require(Controllers.CameraController.CameraMath)

local WEAPONS = WeaponConfig.Weapons
local FPS = 60

-- Runs a gun for `seconds` at FPS with the trigger as `down` decides (a function of the gun's time).
local function run(gun: Gun.Gun, seconds: number, down: ((number) -> boolean)?): ({ Gun.Shot }, { Gun.Event })
	local shots: { Gun.Shot } = {}
	local events: { Gun.Event } = {}
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		if down ~= nil then
			Gun.setTrigger(gun, down(gun.Time))
		end
		local s, e = Gun.step(gun, 1 / FPS)
		for _, shot in s do
			table.insert(shots, shot)
		end
		for _, event in e do
			table.insert(events, event)
		end
	end
	return shots, events
end

local function ready(definition: any): Gun.Gun
	local gun = Gun.new(definition, 7)
	gun.Ready = 0
	return gun
end

local function kinds(events: { Gun.Event }, kind: string): { Gun.Event }
	local found: { Gun.Event } = {}
	for _, event in events do
		if event.Kind == kind then
			table.insert(found, event)
		end
	end
	return found
end

local function angleOf(cframe: CFrame): number
	local _, angle = cframe:ToAxisAngle()
	return math.abs(angle)
end

return function(t: TestKit.Context)
	t.describe("Transition (TV on / TV off)", function()
		t.it("TV on: dims in 0.12 s, covers, draws the lines and the core, opens 0.33 -> 0.58", function()
			t.expect(Transition.coveredAt("In")).toBeCloseTo(0.12, 1e-9)
			t.expect(Transition.duration("In")).toBeCloseTo(0.58, 1e-9)
			local start = Transition.sample("In", 0)
			t.expect(start.Dim).toBeCloseTo(1, 1e-6)
			t.expect(start.Covered).toBe(false)
			t.expect(Transition.sample("In", 0.06).Dim < 0.5).toBe(true) -- Quad Out: most of the dark arrives early
			local covered = Transition.sample("In", 0.12)
			t.expect(covered.Covered).toBe(true)
			t.expect(covered.PanelsVisible).toBe(true)
			t.expect(covered.Panels).toBeCloseTo(0.5, 1e-9)
			t.expect(covered.DimVisible).toBe(false)
			t.expect(Transition.sample("In", 0.15).Line).toBeCloseTo(0, 1e-6)
			t.expect(Transition.sample("In", 0.185).Line < 0.25).toBe(true) -- Quad In: slow start
			t.expect(Transition.sample("In", 0.22).Line).toBeCloseTo(0.5, 1e-6)
			local core = Transition.sample("In", 0.3)
			t.expect(core.Core).toBeCloseTo(1, 1e-6)
			t.expect(core.CoreTransparency).toBeCloseTo(0, 1e-6)
			t.expect(Transition.sample("In", 0.22).CoreTransparency).toBeCloseTo(0.4, 1e-6)
			local opening = Transition.sample("In", 0.33 + 0.125)
			t.expect(opening.LineVisible).toBe(false)
			t.expect(opening.CoreVisible).toBe(false)
			t.expect(opening.Panels).toBeCloseTo(0.25, 1e-3) -- Sine InOut midpoint
			t.expect(opening.Edge).toBeCloseTo(0, 1e-9)
			t.expect(Transition.sample("In", 0.33 + 0.25 * 0.85).Edge).toBeCloseTo(0.5, 1e-3) -- fading in the last 30 %
			local done = Transition.sample("In", 0.58)
			t.expect(done.PanelsVisible or done.DimVisible or done.CoreVisible or done.LineVisible).toBe(false)
		end)

		t.it("TV off: the panels close in 0.2 s, the line collapses to a dot, covered at 0.3, clear at 0.45", function()
			t.expect(Transition.coveredAt("Out")).toBeCloseTo(0.3, 1e-9)
			t.expect(Transition.duration("Out")).toBeCloseTo(0.45, 1e-9)
			t.expect(Transition.sample("Out", 0).Panels).toBeCloseTo(0, 1e-9)
			t.expect(Transition.sample("Out", 0.1).Panels < 0.25).toBe(true) -- Quad In
			local closed = Transition.sample("Out", 0.2)
			t.expect(closed.Panels).toBeCloseTo(0.5, 1e-9)
			t.expect(closed.Covered).toBe(true)
			t.expect(closed.Core).toBeCloseTo(1, 1e-6)
			t.expect(Transition.sample("Out", 0.299).Core < 0.05).toBe(true)
			local covered = Transition.sample("Out", 0.3)
			t.expect(covered.DimVisible).toBe(true)
			t.expect(covered.Dim).toBeCloseTo(0, 1e-9)
			t.expect(covered.PanelsVisible).toBe(false)
			t.expect(Transition.sample("Out", 0.375).Dim > 0.5).toBe(true) -- Quad Out
			t.expect(Transition.sample("Out", 0.45).DimVisible).toBe(false)
		end)

		t.it("reduced motion is a plain fade through the dark", function()
			for _, kind in { "In", "Out" } :: { Transition.Kind } do
				t.expect(Transition.coveredAt(kind, true)).toBeCloseTo(0.12, 1e-9)
				for step = 0, 40 do
					local frame = Transition.sample(kind, step / 100, true)
					t.expect(frame.PanelsVisible or frame.LineVisible or frame.CoreVisible or frame.EdgesVisible).toBe(false)
				end
				t.expect(Transition.sample(kind, 0.12, true).Dim).toBeCloseTo(0, 1e-9)
			end
		end)

		t.it("lines are 2 px at 1080p, scaled, never below 1 px", function()
			t.expect(Transition.thickness(1080)).toBe(2)
			t.expect(Transition.thickness(2160)).toBe(4)
			t.expect(Transition.thickness(540)).toBe(1)
			t.expect(Transition.thickness(200)).toBe(1)
			t.expect(Transition.thickness(0 / 0)).toBe(2)
		end)

		t.it("the player covers once, holds the dark while the room loads (MaxHold at most), finishes once", function()
			local parent = Instance.new("Folder")
			local covered, finished, loaded = 0, 0, false
			local player = Transition.play(parent, "In", {
				OnCovered = function()
					covered += 1
				end,
				CanReveal = function(): boolean
					return loaded
				end,
				MaxHold = 0.6,
				OnFinished = function()
					finished += 1
				end,
			})
			t.expect(parent:FindFirstChild(Transition.GuiName)).never.toBeNil()
			local gui = parent:FindFirstChild(Transition.GuiName) :: ScreenGui
			t.expect(gui.DisplayOrder).toBe(71)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.None)
			for _ = 1, 9 do -- 0.15 s: covered, then held
				player:Step(1 / 60)
			end
			t.expect(covered).toBe(1)
			t.expect(player.Time).toBeCloseTo(0.12, 1e-6)
			loaded = true
			for _ = 1, 40 do
				player:Step(1 / 60)
			end
			t.expect(covered).toBe(1)
			t.expect(finished).toBe(1)
			t.expect(player:IsDone()).toBe(true)
			t.expect(parent:FindFirstChild(Transition.GuiName)).toBeNil()
			-- never loaded: the dark is held MaxHold at most
			local late = Transition.play(parent, "In", {
				CanReveal = function(): boolean
					return false
				end,
				MaxHold = 0.2,
			})
			for _ = 1, 60 do
				late:Step(1 / 60)
			end
			t.expect(late:IsDone()).toBe(true)
			parent:Destroy()
		end)
	end)

	t.describe("Motion (procedural draw / inspect / reload)", function()
		t.it("every motion ends at rest with the gun as the hand holds it", function()
			for _, kind in { "Draw", "Inspect", "Reload" } :: { Motion.Kind } do
				local finish = Motion.sample(kind, 1)
				t.expect(finish.Weight).toBeCloseTo(0, 1e-9)
				t.expect(finish.Gun).toBe(CFrame.identity)
				t.expect(finish.Hold).toBe(false)
				t.expect(finish.BodyYaw).toBeCloseTo(0, 1e-9)
			end
		end)

		t.it("draw starts low on the right with the gun pointing down; inspect and reload start at rest", function()
			local draw = Motion.sample("Draw", 0)
			t.expect(draw.Weight).toBeCloseTo(1, 1e-9)
			t.expect(draw.AimPitch < -0.5).toBe(true)
			t.expect(draw.AimYaw < 0).toBe(true) -- to the right (+ = left)
			t.expect(draw.Gun.LookVector.Y < -0.5).toBe(true) -- barrel toward the floor
			t.expect(Motion.sample("Inspect", 0).Weight).toBeCloseTo(0, 1e-9)
			t.expect(Motion.sample("Reload", 0).Weight).toBeCloseTo(0, 1e-9)
		end)

		t.it("inspect turns left to show the gun's side, then flips it over", function()
			local side = Motion.sample("Inspect", 0.3)
			t.expect(side.BodyYaw > 1).toBe(true)
			t.expect(side.Hold).toBe(true)
			local flipped = Motion.sample("Inspect", 0.6)
			t.expect(flipped.Gun.UpVector.Y < -0.9).toBe(true) -- upside down: the other side faces the camera
		end)

		t.it("durations: draw 0.6 s, inspect 3 s, reload stretched to the magazine's ReloadTime", function()
			t.expect(Motion.duration("Draw")).toBeCloseTo(0.6, 1e-9)
			t.expect(Motion.duration("Inspect")).toBeCloseTo(3, 1e-9)
			t.expect(Motion.duration("Reload", WEAPONS.InkAK.Magazine.ReloadTime)).toBeCloseTo(1.6, 1e-9)
			t.expect(Motion.duration("Reload", WEAPONS.InkSniper.Magazine.ReloadTime)).toBeCloseTo(2.4, 1e-9)
		end)

		t.it("is smooth: no jumps between 240 Hz samples", function()
			for _, kind in { "Draw", "Inspect", "Reload" } :: { Motion.Kind } do
				local previous = Motion.sample(kind, 0)
				local duration = Motion.duration(kind)
				local steps = math.floor(duration * 240)
				for index = 1, steps do
					local pose = Motion.sample(kind, index / steps)
					t.expect(math.abs(pose.AimPitch - previous.AimPitch) < 0.08).toBe(true)
					t.expect(math.abs(pose.BodyYaw - previous.BodyYaw) < 0.08).toBe(true)
					t.expect(angleOf(pose.Gun * previous.Gun:Inverse()) < 0.25).toBe(true)
					previous = pose
				end
			end
		end)

		t.it("blend fades a cancelled pose into the next", function()
			local a = Motion.sample("Inspect", 0.5)
			local b = Motion.rest()
			t.expect(Motion.blend(a, b, 0).Weight).toBeCloseTo(a.Weight, 1e-9)
			t.expect(Motion.blend(a, b, 1).Weight).toBeCloseTo(0, 1e-9)
			t.expect(Motion.blend(a, b, 1).Gun).toBe(CFrame.identity)
			t.expect(Motion.blend(a, b, 0.5).BodyYaw).toBeCloseTo(a.BodyYaw / 2, 1e-9)
		end)
	end)

	t.describe("Gun (client-only fire loop on WeaponConfig numbers)", function()
		t.it("classifies every arsenal weapon", function()
			t.expect(Gun.kind(WEAPONS.InkAK)).toBe("Auto")
			t.expect(Gun.kind(WEAPONS.InkBurstRifle)).toBe("Burst")
			t.expect(Gun.kind(WEAPONS.InkShotgun)).toBe("Pellets")
			t.expect(Gun.kind(WEAPONS.InkPistol)).toBe("Semi")
			t.expect(Gun.kind(WEAPONS.InkSniper)).toBe("Charge")
			t.expect(Gun.kind(WEAPONS.InkRPG)).toBe("Rocket")
			t.expect(Gun.kind(nil)).toBe("None")
		end)

		t.it("auto (Ink AK): one round every FireInterval while held, nothing stored on release", function()
			local gun = ready(WEAPONS.InkAK)
			local shots = run(gun, 1, function(): boolean
				return true
			end)
			t.expect(#shots >= 10 and #shots <= 11).toBe(true)
			for index = 2, #shots do
				t.expect(shots[index].Time - shots[index - 1].Time).toBeCloseTo(WEAPONS.InkAK.FireInterval, 1e-6)
			end
			t.expect(shots[1].Pellets).toBe(1)
			t.expect(shots[1].Cone).toBeCloseTo(WEAPONS.InkAK.Spread.Ground * WEAPONS.InkAK.Spread.FirstShotScale, 1e-6)
			t.expect(shots[5].Cone > shots[1].Cone).toBe(true) -- bloom
			Gun.setTrigger(gun, false)
			local idle = run(gun, 1)
			t.expect(#idle).toBe(0)
		end)

		t.it("a fresh gun (draw / switch) waits Slots.SwitchTime before it may fire", function()
			local gun = Gun.new(WEAPONS.InkAK, 1)
			local shots = run(gun, 0.25, function(): boolean
				return true
			end)
			t.expect(#shots).toBe(0)
			shots = run(gun, 0.2, function(): boolean
				return true
			end)
			t.expect(#shots >= 1).toBe(true)
		end)

		t.it("burst (Ink Burst Rifle): 3 rounds ShotInterval apart, FireInterval between bursts, a burst finishes", function()
			local definition = WEAPONS.InkBurstRifle
			local gun = ready(definition)
			local shots = run(gun, 1.1, function(): boolean
				return true
			end)
			t.expect(#shots >= 6).toBe(true)
			for index = 2, 6 do
				local gap = shots[index].Time - shots[index - 1].Time
				local expected = if (index - 1) % 3 == 0 then definition.FireInterval else definition.Burst.ShotInterval
				t.expect(gap).toBeCloseTo(expected, 1e-6)
			end
			-- a tap: the burst still fires all 3 rounds
			local tap = ready(definition)
			local tapShots = run(tap, 0.5, function(time: number): boolean
				return time < 0.02
			end)
			t.expect(#tapShots).toBe(3)
		end)

		t.it("pellets (Ink Shotgun): every shot carries Pellets.Count rounds", function()
			local gun = ready(WEAPONS.InkShotgun)
			local shots = run(gun, 0.1, function(): boolean
				return true
			end)
			t.expect(#shots).toBe(1)
			t.expect(shots[1].Pellets).toBe(WEAPONS.InkShotgun.Pellets.Count)
		end)

		t.it("semi-auto (Ink Pistol): one shot per press, a press during the cooldown waits (fire buffer)", function()
			local gun = ready(WEAPONS.InkPistol)
			local held = run(gun, 1, function(): boolean
				return true
			end)
			t.expect(#held).toBe(1)
			local clicks = ready(WEAPONS.InkPistol)
			-- presses at 0, 0.1 (inside the 0.15 s cooldown: buffered) and 0.5
			local shots = run(clicks, 0.8, function(time: number): boolean
				return time < 0.03 or (time > 0.1 and time < 0.13) or (time > 0.5 and time < 0.53)
			end)
			t.expect(#shots).toBe(3)
			t.expect(shots[2].Time - shots[1].Time).toBeCloseTo(WEAPONS.InkPistol.FireInterval, 1e-6)
		end)

		t.it("charge (Ink Sniper): charges while held, fires on release with max(MinCharge, charge)", function()
			local definition = WEAPONS.InkSniper
			local gun = ready(definition)
			local shots, events = run(gun, 1.0, function(time: number): boolean
				return time < 0.8
			end)
			t.expect(#kinds(events, "ChargeStart")).toBe(1)
			t.expect(#kinds(events, "ChargeFull")).toBe(1)
			t.expect(#kinds(events, "ChargeFull") > 0 and kinds(events, "ChargeFull")[1].Time <= definition.Charger.ChargeTime + 0.05).toBe(true)
			t.expect(#shots).toBe(1)
			t.expect(shots[1].Charge).toBeCloseTo(1, 1e-6)
			t.expect(shots[1].Time >= 0.8).toBe(true)
			local tap = ready(definition)
			local tapShots = run(tap, 0.5, function(time: number): boolean
				return time < 0.017
			end)
			t.expect(#tapShots).toBe(1)
			t.expect(tapShots[1].Charge).toBeCloseTo(definition.Charger.MinCharge, 1e-6)
		end)

		t.it("rocket (Ink RPG): its one round, the auto reload after AutoReloadDelay, then the next rocket", function()
			local definition = WEAPONS.InkRPG
			local gun = ready(definition)
			local shots, events = run(gun, 3, function(): boolean
				return true
			end)
			t.expect(#shots).toBe(2)
			local starts, ends = kinds(events, "ReloadStart"), kinds(events, "ReloadEnd")
			t.expect(#starts >= 1 and #ends >= 1).toBe(true)
			t.expect(starts[1].Time - shots[1].Time).toBeCloseTo(WeaponConfig.Framework.Magazine.AutoReloadDelay, 0.02)
			t.expect(ends[1].Time - starts[1].Time).toBeCloseTo(definition.Magazine.ReloadTime, 0.02)
			t.expect(shots[2].Time >= ends[1].Time - 1e-6).toBe(true)
		end)

		t.it("magazine (Ink AK): 30 rounds, then the reload, then firing again; R reloads a partial magazine", function()
			local definition = WEAPONS.InkAK
			local gun = ready(definition)
			local shots, events = run(gun, 3.2, function(): boolean
				return true
			end)
			t.expect(#shots).toBe(definition.Magazine.Size)
			t.expect(#kinds(events, "ReloadStart")).toBe(1)
			local more = run(gun, 2, function(): boolean
				return true
			end)
			t.expect(#more > 0).toBe(true)
			local partial = ready(definition)
			run(partial, 0.5, function(): boolean
				return true
			end)
			t.expect(partial.Ammo < definition.Magazine.Size).toBe(true)
			t.expect(Gun.reload(partial)).toBe(true)
			t.expect(Gun.reload(partial)).toBe(false) -- one at a time
			local during, reloadEvents = run(partial, definition.Magazine.ReloadTime - 0.05, function(): boolean
				return true
			end)
			t.expect(#during).toBe(0)
			t.expect(#kinds(reloadEvents, "ReloadStart")).toBe(1)
			Gun.setTrigger(partial, false)
			run(partial, 0.1)
			t.expect(partial.Ammo).toBe(definition.Magazine.Size)
			t.expect(Gun.reload(partial)).toBe(false) -- full
		end)

		t.it("an empty trigger clicks at most every EmptyClickInterval", function()
			local gun = ready(WEAPONS.InkPistol)
			gun.Ammo = 0
			local _, events = run(gun, 0.15, function(time: number): boolean
				return math.floor(time * 30) % 2 == 0 -- rapid clicks
			end)
			t.expect(#kinds(events, "Empty")).toBe(1)
		end)
	end)

	t.describe("Splats (pool, look, wall canvas)", function()
		t.it("keeps at most Max splats and reuses the oldest", function()
			local pool = Splats.newPool(30)
			local seen: { [number]: boolean } = {}
			for index = 1, 30 do
				local slot = Splats.take(pool, index * 0.01)
				t.expect(seen[slot]).toBeNil()
				seen[slot] = true
			end
			local first = pool.Entries[1].Slot
			local reused = Splats.take(pool, 1)
			t.expect(reused).toBe(first)
			t.expect(#pool.Entries).toBe(30)
		end)

		t.it("frees splats once they have faded", function()
			local pool = Splats.newPool(30)
			Splats.take(pool, 0)
			Splats.take(pool, 1)
			t.expect(#Splats.expire(pool, Splats.Life + Splats.FadeTime - 0.01)).toBe(0)
			t.expect(#Splats.expire(pool, Splats.Life + Splats.FadeTime)).toBe(1)
			t.expect(#pool.Entries).toBe(1)
			t.expect(#pool.Free).toBe(29)
		end)

		t.it("pops in, holds Life seconds, fades over FadeTime", function()
			local transparency, scale = Splats.look(0)
			t.expect(transparency).toBe(0)
			t.expect(scale).toBeCloseTo(Splats.PopFrom, 1e-9)
			transparency, scale = Splats.look(Splats.PopTime)
			t.expect(scale).toBeCloseTo(1, 1e-9)
			t.expect(Splats.look(Splats.Life - 0.01)).toBe(0)
			t.expect((Splats.look(Splats.Life + Splats.FadeTime / 2))).toBeCloseTo(0.5, 1e-6)
			t.expect((Splats.look(Splats.Life + Splats.FadeTime))).toBeCloseTo(1, 1e-9)
			t.expect(Splats.Life).toBeCloseTo(3, 1e-9)
		end)

		t.it("maps a hit on the back wall (turned to face the room) onto its canvas", function()
			local wall = CFrame.new(0, 12, -46.5) * CFrame.Angles(0, math.pi, 0)
			local size = Vector3.new(40, 24, 1)
			local centre = Splats.canvasPoint(wall, size, Vector3.new(0, 12, -46), 20)
			t.expect(centre).never.toBeNil()
			t.expect((centre :: Vector2).X).toBeCloseTo(400, 1e-3)
			t.expect((centre :: Vector2).Y).toBeCloseTo(240, 1e-3)
			-- the viewer's left (room -X) is the canvas' left, up is up
			local left = Splats.canvasPoint(wall, size, Vector3.new(-10, 18, -46), 20) :: Vector2
			t.expect(left.X).toBeCloseTo(200, 1e-3)
			t.expect(left.Y).toBeCloseTo(120, 1e-3)
			t.expect(Splats.canvasPoint(wall, size, Vector3.new(30, 12, -46), 20)).toBeNil() -- off the wall
			t.expect(Splats.canvasPoint(wall, size, Vector3.new(0, 12, -30), 20)).toBeNil() -- not on its face
		end)

		t.it("sizes splats from the weapon's paint (rocket blast, charger end splat)", function()
			t.expect(Splats.diameter(WEAPONS.InkAK)).toBeCloseTo(WEAPONS.InkAK.Paint.ImpactRadius * Splats.RadiusToDiameter, 1e-9)
			t.expect(Splats.diameter(WEAPONS.InkRPG, "Rocket")).toBeCloseTo(WEAPONS.InkRPG.Blaster.BurstPaintRadius * Splats.RadiusToDiameter, 1e-9)
			t.expect(Splats.diameter(WEAPONS.InkSniper, "Charge", 1)).toBeCloseTo(WEAPONS.InkSniper.Charger.EndSplatRadius * Splats.RadiusToDiameter, 1e-9)
		end)
	end)

	t.describe("Scene (lighting preset and restore, aim point)", function()
		t.it("reads the preset from the room's attributes, falling back on missing or mistyped ones", function()
			local preset = Scene.preset({ FogEnd = 150, FogStart = "near", Ambient = Color3.new(1, 0, 0) })
			t.expect(preset.FogEnd).toBe(150)
			t.expect(preset.FogStart).toBe(Scene.Defaults.FogStart)
			t.expect(preset.Ambient).toBe(Color3.new(1, 0, 0))
			t.expect(preset.GlobalShadows).toBe(false)
			t.expect(Scene.preset(nil).Brightness).toBe(Scene.Defaults.Brightness)
		end)

		t.it("restores exactly what the room changed, never what someone else changed meanwhile", function()
			local lighting: { [string]: any } = { FogEnd = 100000, FogStart = 0, Brightness = 3, GlobalShadows = true }
			local preset: { [string]: any } = { FogEnd = 200, FogStart = 20, Brightness = 0, GlobalShadows = false }
			local snapshot = Scene.capture(lighting, preset)
			for key, value in preset do
				lighting[key] = value
			end
			lighting.Brightness = 2 -- someone else, while the room was open
			local plan = Scene.restorePlan(snapshot, preset, Scene.capture(lighting, preset))
			t.expect(plan.FogEnd).toBe(100000)
			t.expect(plan.FogStart).toBe(0)
			t.expect(plan.GlobalShadows).toBe(true)
			t.expect(plan.Brightness).toBeNil()
		end)

		t.it("puts the aim point on the back wall's face, inside its border", function()
			local wall = CFrame.new(0, 12, -46.5) * CFrame.Angles(0, math.pi, 0)
			local size = Vector3.new(40, 24, 1)
			local camera = Vector3.new(2.2, 6, 0)
			local straight = Scene.wallPoint(camera, (Vector3.new(0, 12, -46) - camera).Unit, wall, size, 1)
			t.expect((straight - Vector3.new(0, 12, -46)).Magnitude < 1e-3).toBe(true)
			local wide = Scene.wallPoint(camera, Vector3.new(-1, 0, -0.2).Unit, wall, size, 1)
			t.expect(wide.X).toBeCloseTo(-19, 1e-3)
			t.expect(wide.Z).toBeCloseTo(-46, 1e-3)
			local away = Scene.wallPoint(camera, Vector3.new(0, 0, 1), wall, size, 1)
			t.expect((away - Vector3.new(0, 12, -46)).Magnitude < 1e-3).toBe(true)
		end)
	end)

	t.describe("Camera (views, FOV, glide)", function()
		t.it("opens in Front and cycles Front -> Shoulder -> Item -> Front", function()
			t.expect(Camera.OpenView).toBe("Front")
			t.expect(Camera.Views[1]).toBe(Camera.OpenView)
			t.expect(Camera.nextView("Front")).toBe("Shoulder")
			t.expect(Camera.nextView("Shoulder")).toBe("Item")
			t.expect(Camera.nextView("Item")).toBe("Front")
		end)

		t.it("uses the match camera's FOV conversion and a Quint Out glide", function()
			t.expect(Camera.matchFov(82)).toBeCloseTo(CameraMath.horizontalToVerticalFov(82, 16 / 9), 1e-6)
			t.expect(Camera.ease(0)).toBeCloseTo(0, 1e-9)
			t.expect(Camera.ease(1)).toBeCloseTo(1, 1e-9)
			t.expect(Camera.ease(0.5)).toBeCloseTo(1 - 0.5 ^ 5, 1e-3)
			t.expect(Camera.GlideTime).toBeCloseTo(0.6, 1e-9)
			local a, b = CFrame.new(0, 0, 0), CFrame.new(10, 0, 0)
			local start = Camera.glide(a, b, 0, 0.6)
			t.expect(start.Position.X).toBeCloseTo(0, 1e-6)
			local finish, done = Camera.glide(a, b, 0.6, 0.6)
			t.expect(finish.Position.X).toBeCloseTo(10, 1e-6)
			t.expect(done).toBe(true)
		end)

		t.it("the rig glides to a new view over GlideTime and cuts when asked", function()
			local frames = {
				Origin = CFrame.identity,
				Shoulder = CFrame.new(2.2, 6, 0),
				ShoulderLook = Vector3.new(0, 5, -46),
				Front = CFrame.new(-5, 5, -16),
				FrontLook = Vector3.new(0, 3.2, -8),
				Item = CFrame.new(0, 6, -22),
			}
			local input = { View = "Shoulder" :: Camera.View, Fov = 52, ItemDistance = 4 }
			local rig = Camera.newRig()
			local shoulder = rig:Step(1 / 60, frames, input)
			t.expect((shoulder.Position - Vector3.new(2.2, 6, 0)).Magnitude < 1e-3).toBe(true)
			rig:SetView("Item")
			local midway = shoulder
			for _ = 1, 18 do -- 0.3 s
				midway = rig:Step(1 / 60, frames, input)
			end
			local target = Camera.itemPose(frames, 4)
			t.expect((midway.Position - target.Position).Magnitude > 0.1).toBe(true)
			t.expect((midway.Position - shoulder.Position).Magnitude > 0.1).toBe(true)
			local arrived = midway
			for _ = 1, 19 do -- past 0.6 s
				arrived = rig:Step(1 / 60, frames, input)
			end
			t.expect((arrived.Position - target.Position).Magnitude < 1e-3).toBe(true)
			t.expect((target.Position - Vector3.new(0, 6, -18)).Magnitude < 1e-3).toBe(true) -- 4 studs toward the room's front
			rig:SetView("Shoulder", true)
			local cut = rig:Step(1 / 60, frames, input)
			t.expect((cut.Position - Vector3.new(2.2, 6, 0)).Magnitude < 1e-3).toBe(true)
		end)

		t.it("the front view orbits about its look point and keeps its distance", function()
			local frames = {
				Origin = CFrame.identity,
				Shoulder = CFrame.new(2.2, 6, 0),
				ShoulderLook = Vector3.new(0, 5, -46),
				Front = CFrame.new(-5, 5, -16),
				FrontLook = Vector3.new(0, 3.2, -8),
				Item = CFrame.new(0, 6, -22),
			}
			local base = Camera.frontPose(frames, 0, 0, 1)
			t.expect((base.Position - Vector3.new(-5, 5, -16)).Magnitude < 1e-3).toBe(true)
			local turned = Camera.frontPose(frames, 0.5, 0, 1)
			local radius = (Vector3.new(-5, 5, -16) - frames.FrontLook).Magnitude
			t.expect((turned.Position - frames.FrontLook).Magnitude).toBeCloseTo(radius, 1e-3)
			t.expect((turned.Position - base.Position).Magnitude > 1).toBe(true)
		end)
	end)

	t.describe("Input, badge, barrel tips, LobbyView suspension", function()
		t.it("binds the room's keys above the lobby's routing", function()
			t.expect(Input.actionOf(Enum.KeyCode.F)).toBe("Inspect")
			t.expect(Input.actionOf(Enum.KeyCode.ButtonY)).toBe("Inspect")
			t.expect(Input.actionOf(Enum.KeyCode.R)).toBe("Reload")
			t.expect(Input.actionOf(Enum.KeyCode.ButtonX)).toBe("Reload")
			t.expect(Input.actionOf(Enum.KeyCode.V)).toBe("View")
			t.expect(Input.actionOf(Enum.KeyCode.DPadUp)).toBe("View")
			-- (lead) with a GUI selection (the gift picker) keys go to the GUI, Exit stays the room's, a trigger still releases
			t.expect(Input.routeWhileSelected("View", true)).toBe("Gui")
			t.expect(Input.routeWhileSelected("Inspect", true)).toBe("Gui")
			t.expect(Input.routeWhileSelected("Exit", true)).toBe("Room")
			t.expect(Input.routeWhileSelected("Fire", true)).toBe("Gui")
			t.expect(Input.routeWhileSelected("Fire", false)).toBe("ReleaseAndGui")
			t.expect(Input.actionOf(Enum.KeyCode.Q)).toBe("Prev")
			t.expect(Input.actionOf(Enum.KeyCode.ButtonR1)).toBe("Next")
			t.expect(Input.actionOf(Enum.KeyCode.Escape)).toBe("Exit")
			t.expect(Input.actionOf(Enum.KeyCode.ButtonB)).toBe("Exit")
			t.expect(Input.actionOf(Enum.KeyCode.ButtonR2)).toBe("Fire")
			t.expect(Input.actionOf(Enum.KeyCode.W)).toBeNil()
			t.expect(Input.Priority > 3050 and Input.Priority < 3100).toBe(true)
		end)

		t.it("Item Only handles like the loadout's preview: a drag turns it, no play / pause, then an idle spin", function()
			local holder = Instance.new("Folder")
			local item = Turntable.new(holder, CFrame.new())
			t.expect((item :: any).TogglePause).toBeNil()
			t.expect((Turntable :: any).badgeAlpha).toBeNil()
			local start = item:GetState().Look
			item:Grab()
			item:Drag(120, 0, 0.1)
			item:Release()
			local dragged = item:GetState().Look
			t.expect(start:Dot(dragged) < 0.9).toBe(true) -- 120 px x 0.011 rad/px
			item:Step(0.1) -- the release speed carries on ...
			t.expect(item:GetState().Look:Dot(dragged) < 0.9999).toBe(true)
			for _ = 1, 58 do
				item:Step(0.05)
			end
			t.expect(item:GetState().Velocity.Magnitude).toBe(0) -- ... and decays to rest
			local rest = item:GetState().Look
			for _ = 1, 40 do
				item:Step(0.05)
			end
			t.expect(item:GetState().Look:Dot(rest) < 0.999).toBe(true) -- left alone: the slow idle spin
			-- the right stick turns it; no inertia step on top in the same frame, its rate carries on after
			local pad = Turntable.new(holder, CFrame.new())
			local before = pad:GetState().Look
			t.expect(pad:Stick(1, 0, 0.1)).toBe(true)
			local turned = pad:GetState().Look
			t.expect(turned:Dot(before) < 0.99).toBe(true)
			pad:Step(0.1)
			t.expect(pad:GetState().Look:Dot(turned) > 0.99999).toBe(true)
			pad:Step(0.1)
			t.expect(pad:GetState().Look:Dot(turned) < 0.9999).toBe(true)
			item:Destroy()
			pad:Destroy()
			holder:Destroy()
		end)

		t.it("measures drags from pointer positions like the loadout's preview (the engine Delta only when locked)", function()
			local moved = Input.pointerDelta(Vector3.new(110, 52, 0), Vector3.new(100, 40, 0), Vector3.new(1, 1, 0))
			t.expect(moved.X).toBeCloseTo(10, 1e-9)
			t.expect(moved.Y).toBeCloseTo(12, 1e-9)
			local locked = Input.pointerDelta(Vector3.new(960, 540, 0), Vector3.new(960, 540, 0), Vector3.new(3, -2, 0))
			t.expect(locked.X).toBeCloseTo(3, 1e-9)
			t.expect(locked.Y).toBeCloseTo(-2, 1e-9)
		end)

		t.it("Item Only fits the whole gun into the HUD's free area (left of the stats card)", function()
			local view = Vector2.new(1920, 1080)
			local tanV = math.tan(math.rad(52) / 2)
			local tanH = tanV * 1920 / 1080
			local full, still = Turntable.fit(2, 52, view, nil, 1)
			t.expect(full).toBeCloseTo(2 / tanV, 1e-6)
			t.expect(still.Magnitude).toBeCloseTo(0, 1e-9)
			-- the top-left quarter: the sphere fits its height, the pivot lands on its centre (NDC -0.5, +0.5)
			local distance, shift = Turntable.fit(2, 52, view, { Min = Vector2.zero, Max = Vector2.new(960, 540) }, 1)
			t.expect(distance).toBeCloseTo(2 / (0.5 * tanV), 1e-6)
			local frames = { Item = CFrame.new(0, 6, -22), Origin = CFrame.new() } :: any
			local seen = Camera.itemPose(frames, distance, shift):PointToObjectSpace(Vector3.new(0, 6, -22))
			t.expect(-seen.Z).toBeCloseTo(distance, 1e-4)
			t.expect(seen.X / (-seen.Z * tanH)).toBeCloseTo(-0.5, 1e-4)
			t.expect(seen.Y / (-seen.Z * tanV)).toBeCloseTo(0.5, 1e-4)
			-- a sliver of an area is ignored: the whole view
			local sliver, none = Turntable.fit(2, 52, view, { Min = Vector2.zero, Max = Vector2.new(100, 1080) }, 1)
			t.expect(sliver).toBeCloseTo(full, 1e-6)
			t.expect(none.Magnitude).toBeCloseTo(0, 1e-9)
		end)

		t.it("shots leave the measured barrel tip (or the Muzzle turned by the guns' 16 degree yaw)", function()
			t.expect(Character.tipOffset("InkAK", Vector3.zero, nil)).toBe(Character.MuzzleTips.InkAK)
			local pistol = ReplicatedStorage:FindFirstChild("WeaponModels")
			local model = if pistol ~= nil then pistol:FindFirstChild("InkPistol") else nil
			if model ~= nil and model:IsA("Model") and model.PrimaryPart ~= nil then
				local grip = model.PrimaryPart :: BasePart
				local muzzle = grip:FindFirstChild("Muzzle") :: Attachment
				local dark = model:FindFirstChild("Dark") :: BasePart
				local estimate = Character.tipOffset(nil, muzzle.Position, grip.CFrame:PointToObjectSpace(dark.Position))
				t.expect((estimate - Character.MuzzleTips.InkPistol).Magnitude < 0.1).toBe(true)
			end
		end)

		t.it("LobbyView: Suspend / Resume are idempotent and a Stop clears the suspension", function()
			local view = LobbyView.new({ CharacterVisualController = {}, CameraController = {} })
			view:Suspend()
			view:Suspend()
			t.expect(view:GetState().Suspended).toBe(true)
			t.expect(view:GetState().CameraBound).toBe(false)
			view:Resume()
			t.expect(view:GetState().Suspended).toBe(false)
			view:Suspend()
			view:Stop()
			t.expect(view:GetState().Suspended).toBe(false)
			view:Destroy()
		end)
	end)
end
